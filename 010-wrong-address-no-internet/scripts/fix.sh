#!/usr/bin/env bash
# The on-screen fix: unplug travel (its switch port down), then the laptop asks again and gets the real router's offer.
set -euo pipefail
L=clab-rogue-dhcp
docker exec $L-sw ip link set eth5 down
docker exec $L-laptop udhcpc -i eth1 -q -n -x hostname:laptop
