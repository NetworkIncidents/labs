#!/usr/bin/env bash
# Undo everything: the partial failure, the timeout, and the jobs shift (an empty target file means "its own region").
set -euo pipefail
docker exec clab-waiting-calls-sink-it-db iptables -F INPUT
docker exec clab-waiting-calls-sink-it-jobs-a sh -c 'echo 30 > /etc/jobs/db-timeout'
docker exec clab-waiting-calls-sink-it-client sh -c ': > /etc/jobs/jobs-a-target'
