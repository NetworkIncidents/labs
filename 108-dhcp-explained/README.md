# 108 · DHCP, explained

A home network on one switch: the router (10.0.10.1) is the DHCP server, with a pool of three addresses (10.0.10.100 to 10.0.10.102). The laptop, phone, TV and games console start with no address. Ask for one from a device's shell (udhcpc -i eth1 -q), see who has what on the router (dumpleases), and capture the four messages with tcpdump on the router (tcpdump -i eth1 -w /root/dhcp.pcap udp port 67 or udp port 68, then tshark -r /root/dhcp.pcap). Bring all four devices online and see what the fourth one gets once the pool is full.

- Video: https://youtu.be/zGzZokjH_qM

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
| laptop | - | `docker exec -it clab-dhcp-explained-laptop bash` |
| sw | - | `docker exec -it clab-dhcp-explained-sw bash` |
| router | 10.0.10.1/24 | `docker exec -it clab-dhcp-explained-router bash` |
| phone | - | `docker exec -it clab-dhcp-explained-phone bash` |
| tv | - | `docker exec -it clab-dhcp-explained-tv bash` |
| console | - | `docker exec -it clab-dhcp-explained-console bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

## Try these

The commands from the video, in order (the first column is the device to run them on):

```
laptop   ip -br addr show eth1
laptop   ip route
laptop   udhcpc -i eth1 -q -x hostname:laptop
router   tshark -r dhcp.pcap
router   tshark -r dhcp.pcap -Tfields -e eth.src -e eth.dst -e ip.src -e udp.srcport -e ip.dst -e udp.dstport
```

## CompTIA Network+

N10-009 exam objectives this lab practices:

- 3.4 Dynamic addressing: DHCP lease time, options
- 5.5 Protocol analyzer

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
