# 010 · A strange address, and no internet

A home network on one switch. The home router (10.0.10.1) hands out addresses by DHCP; the NAS has a fixed address, 10.0.10.20. The phone and the laptop get theirs when they join.

- Video: https://youtu.be/IYeL-f-THcE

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
| laptop | - | `docker exec -it clab-rogue-dhcp-laptop bash` |
| sw | - | `docker exec -it clab-rogue-dhcp-sw bash` |
| router | 10.0.10.1/24 | `docker exec -it clab-rogue-dhcp-router bash` |
| nas | 10.0.10.20/24 | `docker exec -it clab-rogue-dhcp-nas bash` |
| phone | - | `docker exec -it clab-rogue-dhcp-phone bash` |
| travel | 192.168.1.1/24 | `docker exec -it clab-rogue-dhcp-travel bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

<details>
<summary>Spoiler: the commands used in the episode, in order</summary>

```
laptop   ip -br addr show eth1
laptop   ip route
laptop   ping -c 2 -W 1 10.0.10.20
phone    ip -br addr show eth1
phone    ping -c 2 10.0.10.20
router   dumpleases
laptop   ping -c 2 -W 1 192.168.1.1
laptop   ip neigh
sw       bridge fdb show br br0 dynamic
sw       ip link set eth5 down
sw       ip -br link show eth5
laptop   udhcpc -i eth1 -q -x hostname:laptop
laptop   ping -c 2 10.0.10.20
```

`scripts/break.sh` is what broke it; `scripts/fix.sh` is the fix.
</details>

## CompTIA Network+

N10-009 exam objectives this lab practices:

- 5.1 Troubleshooting methodology
- 4.2 Rogue devices and services: DHCP
- 3.4 Dynamic addressing: DHCP
- 5.5 Command-line tools: ip, ping
- 5.5 Device commands: show mac-address-table (the switch's MAC table)

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
