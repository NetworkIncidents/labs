#!/usr/bin/env bash
# The partial failure, on the database's side of region A's link (GitHub's was "on our cloud provider's side"):
# about a quarter of jobs-a's connections (source port bits 1-2 both 0; bit 0 is always 0, Linux picks even ports
# for outgoing connections) get every packet silently
# dropped. The source port stays the same when TCP retries, so a broken connection stays broken: those calls get no
# answer at all and hang until their timeout instead of failing. (Dropping on jobs-a itself wouldn't do: Linux
# refuses a locally dropped connection at once.)
set -euo pipefail
docker exec clab-waiting-calls-sink-it-db iptables -A INPUT -i eth1 -p tcp --dport 80 \
  -m u32 --u32 "0>>22&0x3C@0>>17&0x3=0" -j DROP
