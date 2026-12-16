#!/usr/bin/env python3
"""The new cleanup job (lab model): every 10 seconds, ask the addressing API which prefixes are pending deletion,
and stop announcing them (FRR: no network <prefix>). Logs to /var/log/cleanup.log. The release copies it to
/root/cleanup.py and starts it from there."""
import json, re, subprocess, time, urllib.request

URL = "http://addressing:8080/v1/prefixes?pending_delete"


def log(msg):
    with open("/var/log/cleanup.log", "a") as f:
        f.write(time.strftime("%H:%M:%S ") + msg + "\n")


def announced():
    conf = subprocess.run(["vtysh", "-c", "show running-config"], capture_output=True, text=True).stdout
    return set(re.findall(r"^  network (\S+)$", conf, re.M))


while True:
    try:
        todo = json.load(urllib.request.urlopen(URL, timeout=5))
        log(f"asked for prefixes pending delete: got {len(todo)}")
        live = announced()
        for p in todo:
            if p["prefix"] in live:
                subprocess.run(["vtysh", "-c", "configure", "-c", "router bgp 64496", "-c", "address-family ipv4 unicast",
                                "-c", f"no network {p['prefix']}"], capture_output=True)
                log(f"withdrew {p['prefix']} (customer {p['customer']})")
    except Exception as e:
        log(f"error: {e}")
    time.sleep(10)
