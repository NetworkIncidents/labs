#!/usr/bin/env bash
# Waiting calls sink it - a Network Incidents lab (https://networkincidents.ca)
# Usage: ./lab.sh up | break | check | hint | fix | test | down | dashboard
# containerlab needs root unless your user can run it without sudo (containerlab's setup script sets that up).
set -euo pipefail
cd "$(dirname "$0")"
LAB=waiting-calls-sink-it
why=""
HINTS=(
  'On the client, curl -s jobs-a/status: how many workers are busy, and what are they doing?'
  'From jobs-a, ask the database a few times: for i in $(seq 12); do curl -s -m 2 -o /dev/null -w '"'"'%{http_code} '"'"' db/runner; done. Do all the calls fail, or only some?'
  'Moving region A'"'"'s jobs to region B (echo jobs-b > /etc/jobs/jobs-a-target on the client) looks like a fix. Try it, then curl -s jobs-b/status. Put them back with echo jobs-a.'
  'A call that never answers holds a worker for the whole timeout. cat /etc/jobs/db-timeout on jobs-a: how long is that?'
  'Fail fast and retry: echo 1 > /etc/jobs/db-timeout on jobs-a, give the queue a minute to drain, then send-jobs jobs-a 20 again. The link is still partly broken.'
)

healthy() {
  docker exec clab-waiting-calls-sink-it-client send-jobs jobs-a 20 2>&1 | grep -qP '20 started within 5 s' || { why='client: send-jobs jobs-a 20'; return 1; }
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
    echo "Broken. On the client, send-jobs jobs-a 20: almost none of the jobs start within 5 seconds."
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
