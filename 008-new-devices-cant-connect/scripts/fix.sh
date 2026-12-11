#!/usr/bin/env bash
# The on-screen fix: a bigger pool (.100-.199) and day-long leases, the DHCP server restarted (it keeps its lease
# list), then the laptop asks again.
set -euo pipefail
L=clab-new-devices-cant-connect
docker exec $L-router sh -c "sed -i 's/^end .*/end 10.0.10.199/; s/^opt lease .*/opt lease 86400/' /etc/udhcpd.conf"
docker exec $L-router pkill udhcpd || true
sleep 1
docker exec -d $L-router sh -c "udhcpd -f /etc/udhcpd.conf >> /root/udhcpd.log 2>&1"
sleep 1
docker exec $L-laptop udhcpc -i eth1 -q -n -x hostname:laptop
