# 015 · Waiting calls sink it

Two regions, each with a job service: jobs-a has 8 workers, jobs-b has 2, sized for its own load. Every job asks the database (db) for a runner over its region's own link, and waits up to /etc/jobs/db-timeout seconds (30) for the answer. The client sends region A six jobs a second and region B three; send-jobs on the client sends a burst and counts how many start within 5 seconds. A job's region is set in /etc/jobs/jobs-a-target on the client (empty: its own region).

> Incident replay: a lab model of the failure pattern in GitHub's availability report for 5 October 2026 (https://github.blog/news-insights/company-news/github-availability-report-october-2026/), not GitHub's systems. The numbers (workers, timeouts, 5 seconds to start) are the lab's.

- Video: https://youtu.be/wutnbboI2sI
- Write-up: https://networkincidents.ca/incidents/github-2026-10-05/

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
| client | 10.0.10.10/24 | `docker exec -it clab-waiting-calls-sink-it-client bash` |
| core | 10.0.10.1/24, 10.0.21.1/24, 10.0.22.1/24 | `docker exec -it clab-waiting-calls-sink-it-core bash` |
| jobs-a | 10.0.21.10/24, 10.0.31.10/24 | `docker exec -it clab-waiting-calls-sink-it-jobs-a bash` |
| jobs-b | 10.0.22.10/24, 10.0.32.10/24 | `docker exec -it clab-waiting-calls-sink-it-jobs-b bash` |
| db | 10.0.31.30/24, 10.0.32.30/24 | `docker exec -it clab-waiting-calls-sink-it-db bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

<details>
<summary>Spoiler: the commands used in the episode, in order</summary>

```
client   send-jobs jobs-a 20
client   curl -s jobs-a/status
jobs-a   for i in $(seq 12); do curl -s -m 2 -o /dev/null -w '%{http_code} ' db/runner; done; echo
client   echo jobs-b > /etc/jobs/jobs-a-target
client   send-jobs jobs-b 20
client   curl -s jobs-b/status
jobs-a   cat /etc/jobs/db-timeout
jobs-a   echo 1 > /etc/jobs/db-timeout
client   echo jobs-a > /etc/jobs/jobs-a-target
client   curl -s jobs-a/status
client   send-jobs jobs-a 20
client   curl -s jobs-b/status
jobs-a   for i in $(seq 12); do curl -s -m 2 -o /dev/null -w '%{http_code} ' db/runner; done; echo
```

`scripts/break.sh` is what broke it; `scripts/fix.sh` is the fix.
</details>

## CompTIA Network+

N10-009 exam objectives this lab practises:

- 5.1 Troubleshooting methodology
- 1.4 Protocols and ports: HTTP (80)

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
