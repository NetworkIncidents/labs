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
  'Neighbors that stop partway through the database exchange disagree about something on their link. Compare vtysh -c '"'"'show interface eth1'"'"' on r1 and on r2: look at the mtu.'
  'On r2: ip link set dev eth1 mtu 1500. Then check the neighbor state and the routes on r1 again, and ping from h1.'
)

healthy() {
  docker exec clab-ospf-exstart-r1 vtysh -c 'show ip ospf neighbor' 2>&1 | grep -qP Full || { why='r1: vtysh -c "show ip ospf neighbor"'; return 1; }
  docker exec clab-ospf-exstart-r1 vtysh -c 'show ip route ospf' 2>&1 | grep -qP '10\.0\.2\.0/24' || { why='r1: vtysh -c "show ip route ospf"'; return 1; }
  docker exec clab-ospf-exstart-h1 ping -c 1 -W 1 10.0.2.10 2>&1 | grep -qP ' 0% packet loss' || { why='h1: ping -c 1 -W 1 10.0.2.10'; return 1; }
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
    wait_for healthy 120 && echo "Lab is up and healthy. Next: ./lab.sh break" \
      || { echo "Lab came up but isn't healthy yet ($why). Try ./lab.sh check in a minute." >&2; exit 1; }
    rm -f .hint ;;
  break)
    echo "Breaking the lab (this can take up to 60 seconds)..."
    ./scripts/break.sh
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
