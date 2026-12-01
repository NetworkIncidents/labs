#!/usr/bin/env bash
# The fix: the NAS gets the same mask as everything else on the network, /24.
set -euo pipefail
L=clab-wrong-mask
docker exec $L-nas ip addr del 10.0.10.60/25 dev eth1
docker exec $L-nas ip addr add 10.0.10.60/24 dev eth1
