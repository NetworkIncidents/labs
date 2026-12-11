#!/usr/bin/env bash
# New devices can't connect - a Network Incidents lab (https://networkincidents.ca)
# Usage: ./lab.sh up | break | check | hint | fix | test | down | dashboard
# containerlab needs root unless your user can run it without sudo (containerlab's setup script sets that up).
set -euo pipefail
cd "$(dirname "$0")"
LAB=new-devices-cant-connect
why=""
HINTS=(
  'On the laptop, ip -br addr show eth1. Where does a 169.254.x.x address come from: did anyone give it to the laptop?'
  'Ask for an address by hand on the laptop: udhcpc -i eth1 -n -t 3 -T 2. Does anything answer?'
  'The router is the DHCP server. Read its log (tail /root/udhcpd.log), its lease list (dumpleases) and its settings (/etc/udhcpd.conf). How many addresses can it hand out, and who holds them right now?'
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
  out=$(timeout 20 docker exec clab-new-devices-cant-connect-router sh -c 'ip -br addr show eth1' 2>&1) || { why='router: ip -br addr show eth1'; return 1; }
  match "$out" '10\.0\.10\.1/24' || { why='router: ip -br addr show eth1'; return 1; }
}

healthy() {
  out=$(timeout 20 docker exec clab-new-devices-cant-connect-laptop sh -c 'ip -br addr show eth1' 2>&1) || { why='the laptop has a 10.0.10 address'; return 1; }
  match "$out" '10\.0\.10\.\d+/24' || { why='the laptop has a 10.0.10 address'; return 1; }
  out=$(timeout 20 docker exec clab-new-devices-cant-connect-laptop sh -c 'ping -c 2 -W 1 10.0.10.1' 2>&1) || { why='the laptop reaches the router'; return 1; }
  match "$out" ' 0% packet loss' || { why='the laptop reaches the router'; return 1; }
  out=$(timeout 20 docker exec clab-new-devices-cant-connect-phone sh -c 'ping -c 2 -W 1 10.0.10.1' 2>&1) || { why='the phone reaches the router'; return 1; }
  match "$out" ' 0% packet loss' || { why='the phone reaches the router'; return 1; }
  out=$(timeout 20 docker exec clab-new-devices-cant-connect-router sh -c dumpleases 2>&1) || { why='the router leased the laptop its address'; return 1; }
  match "$out" '\blaptop\b' || { why='the router leased the laptop its address'; return 1; }
}

# the fault: packetlab's inject steps for this incident (incidents/), or scripts/break.sh
do_break() {
  step router 20 'pkill udhcpd; rm -f /var/lib/udhcpd/udhcpd.leases /root/udhcpd.log; mkdir -p /var/lib/udhcpd; touch /var/lib/udhcpd/udhcpd.leases; cp /lab/udhcpd.conf /etc/udhcpd.conf; true'
  step phone 20 'pkill udhcpc; pkill zcip; ip -4 addr flush dev eth1; ip route flush dev eth1; true'
  step tv 20 'pkill udhcpc; pkill zcip; ip -4 addr flush dev eth1; ip route flush dev eth1; true'
  step laptop 20 'pkill udhcpc; pkill zcip; ip -4 addr flush dev eth1; ip route flush dev eth1; true'
  step router 20 'setsid udhcpd -f /etc/udhcpd.conf > /root/udhcpd.log 2>&1 < /dev/null &'
  step phone 30 'udhcpc -i eth1 -q -n -x hostname:phone'
  step tv 30 'udhcpc -i eth1 -q -n -x hostname:tv'
  step sw 90 'i=0; for g in guest-phone guest-tablet guest-laptop guest-watch; do i=$((i+1)); ip link del g$i 2>/dev/null; ip link add g$i type veth peer name g${i}p && ip link set g$i address 02:00:00:00:10:5$i && ip link set g${i}p master br0 && ip link set g${i}p up && ip link set g$i up && udhcpc -i g$i -q -n -t 5 -s /bin/true -x hostname:$g; ip link del g$i; done; true'
  step laptop 45 'udhcpc -i eth1 -n -t 3 -T 2 -x hostname:laptop; true'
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
    echo "Breaking the lab (this can take up to 120 seconds)..."
    do_break
    wait_for broken 120 || { echo "The fault didn't show within 120 s: $why" >&2; exit 1; }
    rm -f .hint
    echo "Broken. The laptop has a 169.254.x.x address and reaches nothing, not even the router. The phone and the TV still work."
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
