#!/usr/bin/env python3
"""Each region's normal traffic: RATE jobs a second to the job service named in /etc/jobs/<region>-target (so a
failover is one write to that file). Fire and forget; runs for the whole lab."""
import sys, threading, time, urllib.request

REGION, RATE = sys.argv[1], float(sys.argv[2])


def send(target):
    try:
        urllib.request.urlopen(f"http://{target}/job", timeout=60).read()
    except Exception:
        pass


while True:
    try:
        target = open(f"/etc/jobs/{REGION}-target").read().strip() or REGION
    except OSError:
        target = REGION
    threading.Thread(target=send, args=(target,), daemon=True).start()
    time.sleep(1 / RATE)
