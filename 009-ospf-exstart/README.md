# 009 · OSPF stuck in Exchange

Two routers, r1 and r2, share one link and run OSPF (FRR) across it. Host h1 sits behind r1 and h2 behind r2. When OSPF works, each router learns the network behind the other and h1 can reach h2.

- Video: https://youtu.be/QgCYu0Gz1CQ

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
| r1 | 10.0.12.1/30, 10.0.1.1/24, 10.255.0.1/32 | `docker exec -it clab-ospf-exstart-r1 vtysh` (or `bash`) |
| r2 | 10.0.12.2/30, 10.0.2.1/24, 10.255.0.2/32 | `docker exec -it clab-ospf-exstart-r2 vtysh` (or `bash`) |
| h1 | 10.0.1.10/24 | `docker exec -it clab-ospf-exstart-h1 bash` |
| h2 | 10.0.2.10/24 | `docker exec -it clab-ospf-exstart-h2 bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

<details>
<summary>Spoiler: the commands used in the episode, in order</summary>

```
h1       ping -c 3 -W 1 10.0.2.10
r1       show ip ospf neighbor
r1       show ip route ospf
r1       show interface eth1
r2       show interface eth1
r2       tshark -i eth1 -a duration:11 -Y "ospf.msg == 2" -T fields -e ospf.srcrouter -e ospf.db.interface_mtu
r2       ip link show eth1
r2       ip link set dev eth1 mtu 1500
r2       ip link show eth1
r1       show ip ospf neighbor
r1       show ip route ospf
h1       ping -c 3 10.0.2.10
```

`scripts/break.sh` is what broke it; `scripts/fix.sh` is the fix.
</details>

## CompTIA Network+

N10-009 exam objectives this lab practises:

- 2.1 Dynamic routing: OSPF
- 2.2 Maximum transmission unit (MTU)
- 5.5 Protocol analyzer

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16, quay.io/frrouting/frr:10.7.1. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
