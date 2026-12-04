#!/usr/bin/env bash
# OSPF stuck in Exchange - a Network Incidents lab (https://networkincidents.ca)
# Usage: ./lab.sh up | break | check | hint | fix | test | down | dashboard
# containerlab needs root unless your user can run it without sudo (containerlab's setup script sets that up).
set -euo pipefail
cd "$(dirname "$0")"
LAB=ospf-exstart
why=""
HINTS=(
  'On r1, vtysh -c '"'"'show ip ospf neighbor'"'"': does r1 see r2? What state is the neighbor in, and is it Full?'
  'vtysh -c '"'"'show ip route ospf'"'"' on r1: has it learned any routes from r2?'
  'Neighbors that stop partway through the database exchange disagree about something on their link. Capture the r1-r2 link and compare the Interface MTU in each router'"'"'s Database Description packets, or compare vtysh -c '"'"'show interface eth1'"'"' on r1 and on r2.'
)

match() {
  python3 -c 'import re,sys; sys.exit(0 if re.search(sys.argv[2], sys.argv[1], re.M | re.S) else 1)' "$1" "$2"
}

# step NODE TIMEOUT CMD: one inject step, as packetlab runs it (retried up to 10 times, 2 s apart)
step() {
  local i
  for i in 1 2 3 4 5 6 7 8 9 10; do
    timeout "$2" docker exec "clab-$LAB-$1" sh -c "$3" >/dev/null 2>&1 && return 0
    sleep 2
  done
  echo "break step failed on $1: $3" >&2; return 1
}

# power NODE stop|start: turn a device off or on (only devices without cables of their own, like packetlab)
power() {
  if [[ $2 == stop ]]; then docker stop -t 3 "clab-$LAB-$1" >/dev/null; else docker start "clab-$LAB-$1" >/dev/null; fi
}

# ready: the lab has come up (packetlab's lab.yml ready). healthy: the fault is fixed (packetlab's incident check)
ready() {
  out=$(timeout 20 docker exec clab-ospf-exstart-r1 sh -c 'vtysh -c "show ip ospf neighbor"' 2>&1) || { why='r1: vtysh -c "show ip ospf neighbor"'; return 1; }
  match "$out" Full || { why='r1: vtysh -c "show ip ospf neighbor"'; return 1; }
  out=$(timeout 20 docker exec clab-ospf-exstart-r1 sh -c 'vtysh -c "show ip route ospf"' 2>&1) || { why='r1: vtysh -c "show ip route ospf"'; return 1; }
  match "$out" '10\.0\.2\.0/24' || { why='r1: vtysh -c "show ip route ospf"'; return 1; }
  out=$(timeout 20 docker exec clab-ospf-exstart-h1 sh -c 'ping -c 1 -W 1 10.0.2.10' 2>&1) || { why='h1: ping -c 1 -W 1 10.0.2.10'; return 1; }
  match "$out" ' 0% packet loss' || { why='h1: ping -c 1 -W 1 10.0.2.10'; return 1; }
}

healthy() {
  out=$(timeout 20 docker exec clab-ospf-exstart-r1 sh -c 'vtysh -c "show ip ospf neighbor"' 2>&1) || { why='r1 and r2 are full OSPF neighbors'; return 1; }
  match "$out" Full || { why='r1 and r2 are full OSPF neighbors'; return 1; }
  out=$(timeout 20 docker exec clab-ospf-exstart-r1 sh -c 'vtysh -c "show ip route ospf"' 2>&1) || { why='r1 learned h2'"'"'s network'; return 1; }
  match "$out" '10\.0\.2\.0/24' || { why='r1 learned h2'"'"'s network'; return 1; }
  out=$(timeout 20 docker exec clab-ospf-exstart-h1 sh -c 'ping -c 2 -W 1 10.0.2.10' 2>&1) || { why='h1 reaches h2'; return 1; }
  match "$out" ' 0% packet loss' || { why='h1 reaches h2'; return 1; }
  out=$(timeout 20 docker exec clab-ospf-exstart-h1 sh -c 'ping -c 2 -W 1 -M probe -s 1472 10.0.2.10' 2>&1) || { why='full-size packets (1500 bytes) get from h1 to h2'; return 1; }
  match "$out" ' 0% packet loss' || { why='full-size packets (1500 bytes) get from h1 to h2'; return 1; }
}

# the fault: packetlab's inject steps for this incident (incidents/), or scripts/break.sh
do_break() {
  step r2 20 'ip link set eth1 mtu 1400 && ip link set eth1 down && ip link set eth1 up'
}

wait_ready() {
  local deadline=$((SECONDS + $1))
  until ready; do (( SECONDS < deadline )) || return 1; sleep 2; done
}

# wait_for healthy|broken SECONDS: poll until the lab is in that state, or give up
wait_for() {
  local deadline=$((SECONDS + $2))
  while :; do
    if healthy; then [[ $1 == healthy ]] && return 0; else [[ $1 == broken ]] && return 0; fi
    (( SECONDS < deadline )) || return 1
    sleep 1
  done
}

case "${1:-}" in
  up)
    containerlab deploy -t topology.clab.yml --reconfigure
    echo "Waiting for the lab to come up..."
    wait_ready 180 && echo "Lab is up. Next: ./lab.sh break" \
      || { echo "Lab came up but isn't ready yet ($why). Try ./lab.sh up again in a minute." >&2; exit 1; }
    rm -f .hint ;;
  break)
    echo "Breaking the lab (this can take up to 60 seconds)..."
    do_break
    wait_for broken 60 || { echo "The fault didn't show within 60 s: $why" >&2; exit 1; }
    rm -f .hint
    echo "Broken. From h1, ping -c 3 -W 1 10.0.2.10 gets no replies: h2 is unreachable."
    echo "Find out why. ./lab.sh hint gives one hint at a time; ./lab.sh check tells you when it's fixed." ;;
  check)
    if healthy; then echo "Healthy: everything works."; else echo "Broken: $why"; exit 1; fi ;;
  hint)
    n=$(cat .hint 2>/dev/null || echo 0)
    if (( n >= ${#HINTS[@]} )); then echo "No more hints. ./lab.sh fix shows the fix (see scripts/fix.sh)."; exit 0; fi
    echo "Hint $((n + 1)) of ${#HINTS[@]}: ${HINTS[$n]}"
    echo $((n + 1)) > .hint ;;
  dashboard)   # optional: the live dashboard from the videos, at http://localhost:8090
    exec python3 ../dashboard/netviz_lab.py dashboard.json "${@:2}" ;;
  fix)
    ./scripts/fix.sh
    wait_for healthy 60 && echo "Fixed: everything works." || { echo "Still broken: $why" >&2; exit 1; } ;;
  test)   # what CI runs: up, break, broken, fix, healthy, down (./lab.sh: we're in the lab's folder now)
    ./lab.sh up
    ./lab.sh break
    wait_for broken 60 || { echo "FAIL: break didn't break it" >&2; exit 1; }
    ./lab.sh fix
    ./lab.sh down
    echo "PASS: $LAB" ;;
  down)
    containerlab destroy -t topology.clab.yml --cleanup
    rm -f .hint ;;
  *)
    sed -n '2,4p' "$0"; exit 2 ;;
esac
