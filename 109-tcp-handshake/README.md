# 109 · The TCP handshake, captured

A laptop (10.0.10.30) and a web server (10.0.10.80) on one switch, with readable MAC addresses. Start a capture on the server (tcpdump -i eth1 -w /root/all.pcap host 10.0.10.30), fetch the page from the laptop (curl -s http://10.0.10.80/), stop the capture and read it with tshark -r /root/all.pcap. Find the SYN, the SYN-ACK and the ACK, then watch the Seq and Ack numbers count the bytes of the request and the page.

- Video: https://youtu.be/4B2khJ_2EU8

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
| laptop | 10.0.10.30/24 | `docker exec -it clab-tcp-handshake-laptop bash` |
| sw | - | `docker exec -it clab-tcp-handshake-sw bash` |
| server | 10.0.10.80/24 | `docker exec -it clab-tcp-handshake-server bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

## Try these

The commands from the video, in order (the first column is the device to run them on):

```
laptop   curl -s http://10.0.10.80/
server   tshark -r all.pcap
```

## CompTIA Network+

N10-009 exam objectives this lab practices:

- 1.4 Transmission protocols: TCP
- 1.4 Protocols and ports: HTTP (80)
- 5.5 Protocol analyzer

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
