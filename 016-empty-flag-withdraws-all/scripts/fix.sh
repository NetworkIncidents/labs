#!/usr/bin/env bash
# The on-screen fix: stop the job, put the announcements back from the saved config, fix the query
# (?pending_delete=true), start the job again: it withdraws only customer f's prefix.
set -euo pipefail
L=clab-empty-flag
docker exec $L-edge pkill -f cleanup.py || true
docker exec $L-edge vtysh -f /etc/frr/frr.conf
docker exec $L-edge sed -i 's/?pending_delete"/?pending_delete=true"/' /root/cleanup.py
docker exec -d $L-edge python3 /root/cleanup.py
