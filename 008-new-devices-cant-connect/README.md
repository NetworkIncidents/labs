# 008 · New devices can't connect

A home network on one switch. The router (10.0.10.1) is also the DHCP server: it hands out addresses to the phone, the TV and the laptop when they join.

- Video: https://youtu.be/3qHZXKZ8h3k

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
| laptop | - | `docker exec -it clab-new-devices-cant-connect-laptop bash` |
| sw | - | `docker exec -it clab-new-devices-cant-connect-sw bash` |
| router | 10.0.10.1/24 | `docker exec -it clab-new-devices-cant-connect-router bash` |
| phone | - | `docker exec -it clab-new-devices-cant-connect-phone bash` |
| tv | - | `docker exec -it clab-new-devices-cant-connect-tv bash` |

`topology.clab.yml` is the whole lab: the devices, their cables and their settings. `configs/` holds the files
it loads.

<details>
<summary>Spoiler: the commands used in the episode, in order</summary>

```
laptop   ip -br addr show eth1
laptop   ping -c 2 -W 1 10.0.10.1
phone    ip -br addr show eth1
phone    ping -c 2 10.0.10.1
laptop   udhcpc -i eth1 -n -t 3 -T 2 -x hostname:laptop
router   tail -n 4 udhcpd.log
router   grep -E '^(start|end|opt lease)' /etc/udhcpd.conf
router   dumpleases
router   fping -r 0 -g 10.0.10.100 10.0.10.105
router   sed -i 's/^end .*/end 10.0.10.199/' /etc/udhcpd.conf
router   sed -i 's/^opt lease .*/opt lease 86400/' /etc/udhcpd.conf
router   grep -E '^(start|end|opt lease)' /etc/udhcpd.conf
router   pkill udhcpd
router   udhcpd /etc/udhcpd.conf
router   pgrep -l udhcpd
laptop   udhcpc -i eth1 -q -x hostname:laptop
laptop   ping -c 2 10.0.10.1
router   dumpleases
```

`scripts/break.sh` is what broke it; `scripts/fix.sh` is the fix.
</details>

## CompTIA Network+

N10-009 exam objectives this lab practices:

- 5.1 Troubleshooting methodology
- 5.3 Address pool exhaustion
- 3.4 Dynamic addressing: DHCP scope, lease time
- 1.7 Public vs. private: Automatic Private IP Addressing (APIPA)
- 5.5 Command-line tools: ip, ping

Not affiliated with or endorsed by CompTIA.

---
Images: nicolaka/netshoot:v0.16. Tested on Ubuntu with Docker and containerlab
by this repo's GitHub Actions workflow.
