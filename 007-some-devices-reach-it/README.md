# 007 · Some devices reach the NAS, some can't

A home network on one switch, no router in the way: a PC (10.0.10.20), a NAS (10.0.10.60), a printer (10.0.10.140) and a TV (10.0.10.200). Everything worked until the NAS got its address typed in by hand.

- Video: https://youtu.be/GHnEIYSB8rs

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
| pc | 10.0.10.20/24 | `docker exec -it clab-wrong-mask-pc bash` |
| sw | - | `docker exec -it clab-wrong-mask-sw bash` |
| nas | 10.0.10.60/24 | `docker exec -it clab-wrong-mask-nas bash` |
| printer | 10.0.10.140/24 | `docker exec -it clab-wrong-mask-printer bash` |
| tv | 10.0.10.200/24 | `docker exec -it clab-wrong-mask-tv bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

<details>
<summary>Spoiler: the commands used in the episode, in order</summary>

```
pc       ping -c 2 10.0.10.60
printer  ping -c 2 -W 1 10.0.10.60
tv       ping -c 2 -W 1 10.0.10.60
printer  ip neigh
nas      ip neigh
nas      ip route get 10.0.10.140
nas      ip -br addr show eth1
nas      ip route
nas      ip addr del 10.0.10.60/25 dev eth1
nas      ip addr add 10.0.10.60/24 dev eth1
nas      ip route get 10.0.10.140
printer  ping -c 2 10.0.10.60
tv       ping -c 2 10.0.10.60
```

`scripts/break.sh` is what broke it; `scripts/fix.sh` is the fix.
</details>

## CompTIA Network+

N10-009 exam objectives this lab practises:

- 5.1 Troubleshooting methodology
- 5.3 Incorrect subnet mask
- 1.7 IPv4 addressing: subnetting
- 5.5 Command-line tools: ip, ping

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
