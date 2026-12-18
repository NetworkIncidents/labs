#!/usr/bin/env bash
# The scene: the home router's DHCP server running, the phone with its lease from it; then the old travel router is
# plugged in with its DHCP server on (answers without the 2-second ARP check, -a 0, so it's always first), and the
# laptop, joining after that, takes its offer.
set -euo pipefail
L=clab-rogue-dhcp
for n in router travel; do
  docker exec $L-$n pkill udhcpd || true
  docker exec $L-$n rm -f /var/lib/udhcpd/udhcpd.leases /root/udhcpd.log
  docker exec $L-$n mkdir -p /var/lib/udhcpd
  docker exec $L-$n touch /var/lib/udhcpd/udhcpd.leases
done
for n in phone laptop; do
  docker exec $L-$n pkill udhcpc || true
  docker exec $L-$n pkill zcip || true
  docker exec $L-$n ip -4 addr flush dev eth1
  docker exec $L-$n ip route flush dev eth1
done
docker exec $L-sw ip link set eth5 up
docker exec $L-sw ip link set br0 type bridge fdb_flush    # forget MACs from before exec set the readable ones
docker exec -d $L-router sh -c "udhcpd -f /etc/udhcpd.conf > /root/udhcpd.log 2>&1"
sleep 1
docker exec $L-phone udhcpc -i eth1 -q -n -x hostname:phone >/dev/null 2>&1
docker exec -d $L-travel sh -c "udhcpd -f -a 0 /etc/udhcpd.conf > /root/udhcpd.log 2>&1"
sleep 1
docker exec $L-laptop udhcpc -i eth1 -q -n -x hostname:laptop >/dev/null 2>&1
for n in laptop phone nas router travel; do docker exec $L-$n ip neigh flush dev eth1; done
