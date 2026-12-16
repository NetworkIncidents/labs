#!/usr/bin/env bash
# The release with the new cleanup job: edge's announcements reset to the saved config (all six), a fresh log, then
# the job starts. It asks the addressing API for ?pending_delete (no value), gets all six, and withdraws them. Waits until it has.
set -euo pipefail
L=clab-empty-flag
docker exec $L-edge pkill -f cleanup.py || true     # its own docker exec: pkill -f inside sh -c would kill that shell
docker exec $L-edge sh -c 'rm -f /var/log/cleanup.log; cp /lab/cleanup.py /root/cleanup.py'
docker exec $L-edge vtysh -f /etc/frr/frr.conf >/dev/null 2>&1
docker exec -d $L-edge python3 /root/cleanup.py
for i in $(seq 60); do
  n=$(docker exec $L-edge sh -c 'grep -c withdrew /var/log/cleanup.log 2>/dev/null || true')
  [ "${n:-0}" -ge 6 ] && exit 0
  sleep 1
done
echo "cleanup job didn't withdraw the prefixes" >&2; exit 1
