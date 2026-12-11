#!/usr/bin/env bash
# The pool fills up and stays full: the router starts with its original config and an empty lease list, the phone and
# the TV take two addresses, then four guests' devices join (veth ports made on the switch, each with its own MAC
# and name) and leave again. Their week-long leases stay on the router's list. The new laptop then asks, gets no
# answer, and gives itself a 169.254.x.x address (its client script runs zcip on leasefail).
set -euo pipefail
L=clab-new-devices-cant-connect
docker exec $L-router sh -c 'pkill udhcpd; rm -f /var/lib/udhcpd/udhcpd.leases /root/udhcpd.log; mkdir -p /var/lib/udhcpd; touch /var/lib/udhcpd/udhcpd.leases; cp /lab/udhcpd.conf /etc/udhcpd.conf' || true
for n in phone tv laptop; do docker exec $L-$n sh -c 'pkill udhcpc; pkill zcip; ip -4 addr flush dev eth1; ip route flush dev eth1; : > /etc/resolv.conf' || true; done
docker exec -d $L-router sh -c "udhcpd -f /etc/udhcpd.conf > /root/udhcpd.log 2>&1"
sleep 1
docker exec $L-phone udhcpc -i eth1 -q -n -x hostname:phone >/dev/null 2>&1
docker exec $L-tv udhcpc -i eth1 -q -n -x hostname:tv >/dev/null 2>&1
i=0
for g in guest-phone guest-tablet guest-laptop guest-watch; do
  i=$((i+1))
  docker exec $L-sw sh -c "ip link del g$i 2>/dev/null; ip link add g$i type veth peer name g${i}p &&
    ip link set g$i address 02:00:00:00:10:5$i && ip link set g${i}p master br0 && ip link set g${i}p up &&
    ip link set g$i up && udhcpc -i g$i -q -n -t 5 -s /bin/true -x hostname:$g >/dev/null 2>&1; ip link del g$i"
done
docker exec $L-laptop udhcpc -i eth1 -n -t 3 -T 2 -x hostname:laptop >/dev/null 2>&1 || true
