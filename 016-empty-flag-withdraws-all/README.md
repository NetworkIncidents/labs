# 016 · One empty flag

A provider's edge router (edge, AS64496) announces six customers' address blocks to upstream (AS64500, the Internet in this lab) over BGP. A user sits beyond upstream; customer a's web server (web, 198.51.100.10) is behind edge. The addressing API (api, reached from edge as addressing:8080) keeps the list of customer blocks and which ones are due for removal: only customer f's is. A new cleanup job on edge (/root/cleanup.py, log /var/log/cleanup.log) is meant to stop announcing blocks that are due for removal.

> Incident replay: a lab model of the failure pattern in Cloudflare's post-mortem of its 20 February 2026 BYOIP outage, not Cloudflare's systems. The addresses, AS numbers and the job are the lab's.

- Video: https://youtu.be/-bqSVs-a7Y0
- Write-up: https://networkincidents.ca/incidents/cloudflare-2026-02-20/

## Run it

You need Docker, containerlab and Python 3 on Linux (or WSL2, or a Linux VM): see https://networkincidents.ca/run-the-labs/ for the install
steps. Then, from this folder:

```bash
./lab.sh up       # build the lab and wait until it works
./lab.sh break    # break it the way the episode does
./lab.sh hint     # one hint at a time, if you want one
./lab.sh check    # healthy or broken?
./lab.sh fix      # the fix, if you give up (scripts/fix.sh)
./lab.sh down     # remove the lab
```

If containerlab needs root on your machine, run them with `sudo`. The first `up` downloads the device images.

### Optional: the live dashboard

The dashboard from the videos, in your browser: the lab's map with traffic on each link, interfaces, ping
probes, the health checks turning red and green, and an event log. In a second terminal, from this folder:

```bash
./lab.sh dashboard    # then open http://localhost:8090 (Ctrl-C to stop)
```

It needs Python 3 (already on Ubuntu and WSL) and nothing else. It only listens on your own computer; add
`--port 8091` if 8090 is taken.

## The lab

| Node | Address | Shell |
|---|---|---|
| user | 10.0.1.10/24 | `docker exec -it clab-empty-flag-user bash` |
| upstream | 10.0.1.1/24, 10.0.12.1/30 | `docker exec -it clab-empty-flag-upstream vtysh` (or `bash`) |
| edge | 10.0.12.2/30, 198.51.100.1/26, 10.0.30.1/24 | `docker exec -it clab-empty-flag-edge vtysh` (or `bash`) |
| web | 198.51.100.10/26 | `docker exec -it clab-empty-flag-web bash` |
| api | 10.0.30.10/24 | `docker exec -it clab-empty-flag-api bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

<details>
<summary>Spoiler: the commands used in the episode, in order</summary>

```
user     curl -sS -m 5 http://198.51.100.10
upstream show ip bgp
edge     show ip bgp
edge     head -n 7 /var/log/cleanup.log
edge     wget -qO- 'http://addressing:8080/v1/prefixes?pending_delete'
edge     wget -qO- 'http://addressing:8080/v1/prefixes?pending_delete=true'
edge     pkill -f cleanup.py
edge     vtysh -f /etc/frr/frr.conf
edge     sed -i 's/?pending_delete"/?pending_delete=true"/' /root/cleanup.py
edge     grep '^URL' /root/cleanup.py
edge     nohup python3 /root/cleanup.py >/dev/null 2>&1 &
edge     tail -n 2 /var/log/cleanup.log
upstream show ip bgp
user     curl -sS -m 5 http://198.51.100.10
```

`scripts/break.sh` is what broke it; `scripts/fix.sh` is the fix.
</details>

## CompTIA Network+

N10-009 exam objectives this lab practices:

- 5.1 Troubleshooting methodology
- 2.1 Routing technologies: BGP
- 3.1 Change management

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16, quay.io/frrouting/frr:10.7.1. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
