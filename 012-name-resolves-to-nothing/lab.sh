#!/usr/bin/env bash
# A name that resolves to nothing - a Network Incidents lab (https://networkincidents.ca)
# Usage: ./lab.sh up | break | check | hint | fix | test | down | dashboard
# containerlab needs root unless your user can run it without sudo (containerlab's setup script sets that up).
set -euo pipefail
cd "$(dirname "$0")"
LAB=dns-race
why=""
HINTS=(
  'dig db.homelab.test: is it NXDOMAIN, a server that never answered, or something else? Read the status and the ANSWER count.'
  'On the dns node, dnsctl show lists each name'"'"'s plan and addresses.'
  'The DNS service logs every change: /var/log/r53.log on the dns node. Look at the last few lines.'
  'Each enactor logs to /var/log/enactor.log. What did enactor-a check, and when did it finally write?'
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
  out=$(timeout 20 docker exec clab-dns-race-client sh -c 'dig +short db.homelab.test' 2>&1) || { why='client: dig +short db.homelab.test'; return 1; }
  match "$out" '^10\.0\.20\.11$' || { why='client: dig +short db.homelab.test'; return 1; }
}

healthy() {
  out=$(timeout 20 docker exec clab-dns-race-client sh -c 'dig +short db.homelab.test' 2>&1) || { why='the name resolves to the load balancers'; return 1; }
  match "$out" '^10\.0\.20\.11$' || { why='the name resolves to the load balancers'; return 1; }
  out=$(timeout 20 docker exec clab-dns-race-dns sh -c 'dnsctl show' 2>&1) || { why='the DNS record is whole again'; return 1; }
  match "$out" 'addresses: 10\.0\.20\.11 10\.0\.20\.12' || { why='the DNS record is whole again'; return 1; }
  ! match "$out" 'NEEDS REPAIR' || { why='the DNS record is whole again'; return 1; }
}

# the fault: packetlab's inject steps for this incident (incidents/), or scripts/break.sh
do_break() {
  step dns 20 'p=r53; pkill -f '"'"'r5[3].py'"'"'; sleep 0.3; : > /var/log/r53.log; nohup python3 /opt/lab/$p.py >/dev/null 2>&1 &'
  step planner 20 'p=planner; pkill -f '"'"'planne[r].py'"'"'; sleep 0.3; nohup python3 /opt/lab/$p.py >/dev/null 2>&1 &'
  step enactor-a 20 'p=enactor; pkill -f '"'"'enacto[r].py'"'"'; sleep 0.3; : > /var/log/enactor.log; rm -f /etc/enactor/slow; nohup python3 /opt/lab/$p.py enactor-a >/dev/null 2>&1 &'
  step enactor-b 20 'p=enactor; pkill -f '"'"'enacto[r].py'"'"'; sleep 0.3; : > /var/log/enactor.log; rm -f /etc/enactor/slow; nohup python3 /opt/lab/$p.py enactor-b >/dev/null 2>&1 &'
  step dns 40 'until dnsctl show 2>/dev/null | grep -qE '"'"'plan (10[5-9]|1[1-9][0-9]|[2-9][0-9][0-9]) '"'"'; do sleep 0.2; done'
  step enactor-a 20 'enactorctl slow 3 4 >/dev/null'
  step dns 45 'until dnsctl show 2>/dev/null | grep -q '"'"'NEEDS REPAIR'"'"'; do sleep 0.2; done'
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
    echo "Broken. From the client, curl http://db.homelab.test can't resolve the name, but the load balancers (10.0.20.11, 10.0.20.12) answer by address."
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
