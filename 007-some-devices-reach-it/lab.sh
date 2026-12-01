#!/usr/bin/env bash
# Some devices reach the NAS, some can't - a Network Incidents lab (https://networkincidents.ca)
# Usage: ./lab.sh up | break | check | hint | fix | test | down | dashboard
# containerlab needs root unless your user can run it without sudo (containerlab's setup script sets that up).
set -euo pipefail
cd "$(dirname "$0")"
LAB=wrong-mask
why=""
HINTS=(
  'Which devices fail, and what do their addresses have in common?'
  'From the printer, ping the NAS, then read the printer'"'"'s neighbour table (ip neigh). Did it learn the NAS'"'"'s MAC address? Then the switch and the cables are fine.'
  'Now look from the NAS'"'"'s side: ip -br addr, then ip route get 10.0.10.140. Where would its reply go?'
  'Compare the NAS'"'"'s mask with everyone else'"'"'s. Write both as bits: which bit decides whether .140 is on its network?'
  'The fix: give the NAS the same mask as everything else (ip addr del, then ip addr add with /24), and ping again from the printer and the TV.'
)

healthy() {
  docker exec clab-wrong-mask-pc ping -c1 -W1 10.0.10.60 2>&1 | grep -qP '1 received' || { why='pc: ping -c1 -W1 10.0.10.60'; return 1; }
  docker exec clab-wrong-mask-printer ping -c1 -W1 10.0.10.60 2>&1 | grep -qP '1 received' || { why='printer: ping -c1 -W1 10.0.10.60'; return 1; }
  docker exec clab-wrong-mask-tv ping -c1 -W1 10.0.10.60 2>&1 | grep -qP '1 received' || { why='tv: ping -c1 -W1 10.0.10.60'; return 1; }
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
    echo "Broken. The PC still reaches the NAS. The printer and the TV can't: their pings to 10.0.10.60 get no reply."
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
