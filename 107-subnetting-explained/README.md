# 107 · Subnetting, explained

One switch: a PC (10.0.10.20), a NAS (10.0.10.50) and a printer (10.0.10.130), all on a /24. Open a shell on the PC, read its address and routes, and let ipcalc show the network and broadcast addresses. Then change the PC's mask from /24 to /25 (ip addr del, then ip addr add with /25) and try the printer and the NAS again: one of them is now on another street. Put the /24 back to undo it.

- Video: https://youtu.be/jlJwVhE4WSI

## Run it

You need Docker, containerlab and Python 3 on Linux (or WSL2, or a Linux VM): see https://networkincidents.ca/run-the-labs/ for the install
steps. Then, from this folder:

```bash
./lab.sh up       # build the lab and wait until it's ready
./lab.sh down     # remove the lab when you're done
```

Nothing is broken in this one: it's a small network to try the commands from the video on.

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
| pc | 10.0.10.20/24 | `docker exec -it clab-subnetting-pc bash` |
| sw | - | `docker exec -it clab-subnetting-sw bash` |
| nas | 10.0.10.50/24 | `docker exec -it clab-subnetting-nas bash` |
| printer | 10.0.10.130/24 | `docker exec -it clab-subnetting-printer bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

## Try these

The commands from the video, in order (the first column is the device to run them on):

```
pc       ip -br addr show eth1
pc       ip route
pc       ipcalc -nbm 10.0.10.20/24
pc       ip route get 10.0.10.130
pc       ping -c 2 10.0.10.130
pc       ip addr del 10.0.10.20/24 dev eth1
pc       ip addr add 10.0.10.20/25 dev eth1
pc       ipcalc -nbm 10.0.10.20/25
pc       ip route get 10.0.10.130
pc       ping -c 2 10.0.10.130
pc       ip route get 10.0.10.50
```

## CompTIA Network+

N10-009 exam objectives this lab practises:

- 1.7 IPv4 addressing: subnetting, CIDR
- 5.5 Command-line tools: ip

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
