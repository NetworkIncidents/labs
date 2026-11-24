#!/usr/bin/env bash
set -euo pipefail
N=clab-ospf-exstart-r2
docker exec $N ip link set eth1 mtu 1500
docker exec $N ip link set eth1 down
docker exec $N ip link set eth1 up
