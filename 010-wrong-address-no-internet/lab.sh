#!/usr/bin/env bash
# A strange address, and no internet - a Network Incidents lab (https://networkincidents.ca)
# Usage: ./lab.sh up | break | check | hint | fix | test | down | dashboard
# containerlab needs root unless your user can run it without sudo (containerlab's setup script sets that up).
set -euo pipefail
cd "$(dirname "$0")"
LAB=rogue-dhcp
why=""
HINTS=(
  'On the laptop, ip -br addr show eth1 and ip route. Is 192.168.1.x this network? Then who gave the laptop that address and gateway?'
  'On the home router, dumpleases: does it know about the laptop at all? Then ping the laptop'"'"'s gateway and read ip neigh on the laptop: whose MAC address answers?'
  'The switch knows which port every MAC address is on: on sw, bridge fdb show br0. Which port has that MAC, and what'"'"'s plugged in there?'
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
  out=$(timeout 20 docker exec clab-rogue-dhcp-nas sh -c 'ip -br addr show eth1' 2>&1) || { why='nas: ip -br addr show eth1'; return 1; }
  match "$out" '10\.0\.10\.20/24' || { why='nas: ip -br addr show eth1'; return 1; }
  out=$(timeout 20 docker exec clab-rogue-dhcp-phone sh -c 'ip -br addr show eth1' 2>&1) || { why='phone: ip -br addr show eth1'; return 1; }
  match "$out" '10\.0\.10\.\d+/24' || { why='phone: ip -br addr show eth1'; return 1; }
  out=$(timeout 20 docker exec clab-rogue-dhcp-laptop sh -c 'ip -br addr show eth1' 2>&1) || { why='laptop: ip -br addr show eth1'; return 1; }
  match "$out" '10\.0\.10\.\d+/24' || { why='laptop: ip -br addr show eth1'; return 1; }
}

healthy() {
  out=$(timeout 20 docker exec clab-rogue-dhcp-laptop sh -c 'ip -br addr show eth1' 2>&1) || { why='the laptop has a 10.0.10 address'; return 1; }
  match "$out" '10\.0\.10\.\d+/24' || { why='the laptop has a 10.0.10 address'; return 1; }
  out=$(timeout 20 docker exec clab-rogue-dhcp-laptop sh -c 'ping -c 2 -W 1 10.0.10.20' 2>&1) || { why='the laptop reaches the NAS'; return 1; }
  match "$out" ' 0% packet loss' || { why='the laptop reaches the NAS'; return 1; }
  out=$(timeout 20 docker exec clab-rogue-dhcp-router sh -c dumpleases 2>&1) || { why='the home router leased the laptop its address'; return 1; }
  match "$out" '\blaptop\b' || { why='the home router leased the laptop its address'; return 1; }
  out=$(timeout 20 docker exec clab-rogue-dhcp-phone sh -c 'udhcpc -i eth1 -n -q -t 3 -T 2 -s /bin/true 2>&1' 2>&1) || { why='the next device gets its address from the home router'; return 1; }
  match "$out" 'obtained from 10\.0\.10\.1\b' || { why='the next device gets its address from the home router'; return 1; }
}

# the fault: packetlab's inject steps for this incident (incidents/), or scripts/break.sh
do_break() {
  step router 20 'pkill udhcpd; while pgrep udhcpd >/dev/null; do sleep 0.2; done; rm -f /var/lib/udhcpd/udhcpd.leases /root/udhcpd.log; mkdir -p /var/lib/udhcpd; touch /var/lib/udhcpd/udhcpd.leases; true'
  step travel 20 'pkill udhcpd; while pgrep udhcpd >/dev/null; do sleep 0.2; done; rm -f /var/lib/udhcpd/udhcpd.leases /root/udhcpd.log; mkdir -p /var/lib/udhcpd; touch /var/lib/udhcpd/udhcpd.leases; true'
  step phone 20 'pkill -f '"'"'[s]leep 4; udhcpc'"'"'; pkill udhcpc; pkill zcip; ip -4 addr flush dev eth1; ip route flush dev eth1; true'
  step laptop 20 'pkill -f '"'"'[s]leep 4; udhcpc'"'"'; pkill udhcpc; pkill zcip; ip -4 addr flush dev eth1; ip route flush dev eth1; true'
  step sw 20 'ip link set eth5 up; ip link set br0 type bridge fdb_flush; true'
  step router 20 'setsid udhcpd -f /etc/udhcpd.conf > /root/udhcpd.log 2>&1 < /dev/null &'
  step phone 30 'sleep 1; udhcpc -i eth1 -q -n -x hostname:phone'
  step travel 20 'setsid udhcpd -f -a 0 /etc/udhcpd.conf > /root/udhcpd.log 2>&1 < /dev/null &'
  step laptop 30 'sleep 1; udhcpc -i eth1 -q -n -x hostname:laptop; ip neigh flush dev eth1; true'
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
    echo "Breaking the lab (this can take up to 90 seconds)..."
    do_break
    wait_for broken 90 || { echo "The fault didn't show within 90 s: $why" >&2; exit 1; }
    rm -f .hint
    echo "Broken. The laptop has a 192.168.1.x address and can't reach the NAS. The phone has a 10.0.10.x address and works."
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
