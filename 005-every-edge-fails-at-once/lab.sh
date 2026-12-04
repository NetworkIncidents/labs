#!/usr/bin/env bash
# Every edge fails at once - a Network Incidents lab (https://networkincidents.ca)
# Usage: ./lab.sh up | break | check | hint | fix | test | down | dashboard
# containerlab needs root unless your user can run it without sudo (containerlab's setup script sets that up).
set -euo pipefail
cd "$(dirname "$0")"
LAB=feature-limit
why=""
HINTS=(
  'Is the origin itself fine? Ask it from an edge: curl http://10.0.20.80'
  'Each edge keeps a log of the feature files it loads: /var/log/proxy.log. Look at the rhythm.'
  'How many features are in the file the edges have now (/etc/proxy/features.txt), and how many are different?'
  'The generator (node gen) logs which replica each file came from: /var/log/featuregen.log'
  'Read the generator'"'"'s query (/opt/featuregen/query.sql), then compare it with what the replica shows: dbq replica-a "SELECT database, count(*) FROM system_columns GROUP BY database"'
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
  out=$(timeout 20 docker exec clab-feature-limit-client sh -c 'curl -s -m 3 http://10.0.20.11' 2>&1) || { why='client: curl -s -m 3 http://10.0.20.11'; return 1; }
  match "$out" 'It works' || { why='client: curl -s -m 3 http://10.0.20.11'; return 1; }
  out=$(timeout 20 docker exec clab-feature-limit-gen sh -c 'cat /var/log/featuregen.log' 2>&1) || { why='gen: cat /var/log/featuregen.log'; return 1; }
  match "$out" ' v1 replica-a: 120 features, pushed' || { why='gen: cat /var/log/featuregen.log'; return 1; }
}

healthy() {
  out=$(timeout 20 docker exec clab-feature-limit-client sh -c 'curl -s -m 3 http://10.0.20.11' 2>&1) || { why='edge1 serves the page'; return 1; }
  match "$out" 'It works' || { why='edge1 serves the page'; return 1; }
  out=$(timeout 20 docker exec clab-feature-limit-client sh -c 'curl -s -m 3 http://10.0.20.12' 2>&1) || { why='edge2 serves the page'; return 1; }
  match "$out" 'It works' || { why='edge2 serves the page'; return 1; }
  out=$(timeout 20 docker exec clab-feature-limit-client sh -c 'curl -s -m 3 http://10.0.20.13' 2>&1) || { why='edge3 serves the page'; return 1; }
  match "$out" 'It works' || { why='edge3 serves the page'; return 1; }
  out=$(timeout 20 docker exec clab-feature-limit-gen sh -c '! (ps -o args | grep '"'"'[f]eaturegen run'"'"' | grep -qv -- --max-features)' 2>&1) || { why='the generator can'"'"'t push an oversized file to every edge again'; return 1; }
}

# the fault: packetlab's inject steps for this incident (incidents/), or scripts/break.sh
do_break() {
  step gen 20 'pkill -f '"'"'featuregen [r]un'"'"'; rm -rf /var/lib/featuregen /var/log/featuregen.log'
  step edge1 20 ': > /var/log/proxy.log'
  step edge2 20 ': > /var/log/proxy.log'
  step edge3 20 ': > /var/log/proxy.log'
  step gen 20 'featuregen start </dev/null >/dev/null 2>&1'
  step gen 80 'until grep -q '"'"' v2 '"'"' /var/log/featuregen.log 2>/dev/null; do sleep 0.2; done; python3 -c '"'"'import sqlite3; d = sqlite3.connect("/data/replica-b.db"); d.execute("INSERT INTO grants VALUES (?, ?)", ("featuregen", "r0")); d.commit()'"'"''
  step gen 120 'until grep -q '"'"' v6 '"'"' /var/log/featuregen.log; do sleep 0.2; done; python3 -c '"'"'import sqlite3; d = sqlite3.connect("/data/replica-a.db"); d.execute("INSERT INTO grants VALUES (?, ?)", ("featuregen", "r0")); d.commit()'"'"''
  step gen 100 'until grep -q '"'"' v9 '"'"' /var/log/featuregen.log; do sleep 0.2; done'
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
    echo "Breaking the lab (this can take up to 240 seconds)..."
    do_break
    wait_for broken 240 || { echo "The fault didn't show within 240 s: $why" >&2; exit 1; }
    rm -f .hint
    echo "Broken. From the client, all three edges (10.0.20.11-13) answer 500. Before that they failed and recovered in turn."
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
