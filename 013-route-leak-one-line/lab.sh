#!/usr/bin/env bash
# One line out, routes leak - a Network Incidents lab (https://networkincidents.ca)
# Usage: ./lab.sh up | break | check | hint | fix | test | down | dashboard
# containerlab needs root unless your user can run it without sudo (containerlab's setup script sets that up).
set -euo pipefail
cd "$(dirname "$0")"
LAB=route-leak
why=""
HINTS=(
  'traceroute -n 198.51.100.10 from user: which networks does the traffic go through now?'
  'On transit, vtysh -c '"'"'show ip bgp 198.51.100.0/24'"'"': which paths does it have for peer'"'"'s network, and which AS path does it prefer?'
  'On edge, cat /var/log/policy-push.log shows the change that was pushed. What did it remove?'
  'vtysh -c '"'"'show running-config'"'"' on edge, route-map TO-TRANSIT: what does term 20 match now?'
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
  out=$(timeout 20 docker exec clab-route-leak-transit sh -c 'vtysh -c "show ip bgp 198.51.100.0/24"' 2>&1) || { why='transit: vtysh -c "show ip bgp 198.51.100.0/24"'; return 1; }
  match "$out" 'Paths: \(1 available' || { why='transit: vtysh -c "show ip bgp 198.51.100.0/24"'; return 1; }
  out=$(timeout 20 docker exec clab-route-leak-transit sh -c 'vtysh -c "show ip bgp 192.0.2.128/25"' 2>&1) || { why='transit: vtysh -c "show ip bgp 192.0.2.128/25"'; return 1; }
  match "$out" 64500 || { why='transit: vtysh -c "show ip bgp 192.0.2.128/25"'; return 1; }
  out=$(timeout 20 docker exec clab-route-leak-user sh -c 'ping -c 1 -W 1 198.51.100.10' 2>&1) || { why='user: ping -c 1 -W 1 198.51.100.10'; return 1; }
  match "$out" ' 0% packet loss' || { why='user: ping -c 1 -W 1 198.51.100.10'; return 1; }
}

healthy() {
  out=$(timeout 20 docker exec clab-route-leak-transit sh -c 'vtysh -c "show ip bgp 198.51.100.0/24"' 2>&1) || { why='transit: vtysh -c "show ip bgp 198.51.100.0/24"'; return 1; }
  match "$out" 'Paths: \(1 available' || { why='transit: vtysh -c "show ip bgp 198.51.100.0/24"'; return 1; }
  out=$(timeout 20 docker exec clab-route-leak-transit sh -c 'vtysh -c "show ip bgp 192.0.2.128/25"' 2>&1) || { why='transit: vtysh -c "show ip bgp 192.0.2.128/25"'; return 1; }
  match "$out" 64500 || { why='transit: vtysh -c "show ip bgp 192.0.2.128/25"'; return 1; }
  out=$(timeout 20 docker exec clab-route-leak-user sh -c 'ping -c 1 -W 1 198.51.100.10' 2>&1) || { why='user: ping -c 1 -W 1 198.51.100.10'; return 1; }
  match "$out" ' 0% packet loss' || { why='user: ping -c 1 -W 1 198.51.100.10'; return 1; }
}

# the fault: packetlab's inject steps for this incident (incidents/), or scripts/break.sh
do_break() {
  step edge 20 'printf '"'"'%s\n'"'"' '"'"'change 4127: stop announcing site B (192.0.2.128/25) to transit'"'"' '"'"'generated diff for edge:'"'"' '"'"'  route-map TO-TRANSIT permit 20'"'"' '"'"'-  match ip address prefix-list SITE-B'"'"' '"'"'pushed to edge: ok'"'"' > /var/log/policy-push.log && vtysh -c '"'"'conf t'"'"' -c '"'"'route-map TO-TRANSIT permit 20'"'"' -c '"'"'no match ip address prefix-list SITE-B'"'"' -c '"'"'end'"'"' >/dev/null'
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
    echo "Broken. After an automated policy change on edge, user can't reach peer's 198.51.100.10 any more: ping says the packets were filtered."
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
