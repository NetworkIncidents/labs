# 105 · ip neigh, explained

Two small home networks joined by a router: a PC and a NAS on one side, a web server and a printer on the other. Every MAC address ends in something easy to read (the PC in 20, the NAS in 30, the router in 01). Open a shell on the PC, read its neighbour table with ip neigh, ping the NAS and watch it join the table, then reach the web server on the other network and see which MAC address your PC actually used to get there.

- Video: https://youtu.be/VOgZlYDrgV4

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
| pc | 10.0.10.20/24 | `docker exec -it clab-neigh-basics-pc bash` |
| sw | - | `docker exec -it clab-neigh-basics-sw bash` |
| nas | 10.0.10.30/24 | `docker exec -it clab-neigh-basics-nas bash` |
| router | 10.0.10.1/24, 10.0.20.1/24 | `docker exec -it clab-neigh-basics-router bash` |
| sw2 | - | `docker exec -it clab-neigh-basics-sw2 bash` |
| web | 10.0.20.80/24 | `docker exec -it clab-neigh-basics-web bash` |
| printer | 10.0.20.40/24 | `docker exec -it clab-neigh-basics-printer bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

## Try these

The commands from the video, in order (the first column is the device to run them on):

```
pc       ip neigh
pc       ping -c 1 10.0.10.30
pc       ip neigh
nas      ip link show eth1
pc       ping -c 1 10.0.20.80
pc       ip neigh
pc       ping -c 5 10.0.10.99
pc       ip neigh
```

## CompTIA Network+

N10-009 exam objectives this lab practises:

- 5.5 Command-line tools: ip neigh (the arp table)

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
