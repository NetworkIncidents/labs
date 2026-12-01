#!/usr/bin/env bash
# The NAS's static address, typed in with the wrong mask: /25 instead of /24 (no gateway, as before). Neighbour
# tables are cleared so every device starts from nothing.
set -euo pipefail
L=clab-wrong-mask
docker exec $L-nas ip addr del 10.0.10.60/24 dev eth1
docker exec $L-nas ip addr add 10.0.10.60/25 dev eth1
for n in pc nas printer tv; do docker exec $L-$n ip neigh flush dev eth1; done
