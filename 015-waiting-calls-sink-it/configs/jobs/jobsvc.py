#!/usr/bin/env python3
"""The lab's job service ("jobs-a", "jobs-b"): takes a job, asks the database for a runner, answers.
It has WORKERS workers; a job waits in the queue until one is free. Each database call has a timeout read from
/etc/jobs/db-timeout (seconds; default 30). With a short timeout (under 5 s) a call that doesn't answer is
retried on a new connection until the job's 4-second budget runs out: fail fast, try again.

    jobsvc.py <name> <workers>       GET /job  -> "started on runner-N" (200) or "no runner" (503)
                                     GET /status -> workers busy, calls waiting on the database, jobs queued
"""
import http.server, sys, threading, time, urllib.request

NAME, WORKERS = sys.argv[1], int(sys.argv[2])
slots = threading.Semaphore(WORKERS)
lock = threading.Lock()
stats = {"busy": 0, "waiting": 0, "queued": 0}


def add(k, n):
    with lock:
        stats[k] += n


def db_timeout():
    try:
        return float(open("/etc/jobs/db-timeout").read())
    except (OSError, ValueError):
        return 30.0


def ask_db(t):
    add("waiting", 1)
    try:
        with urllib.request.urlopen("http://db/runner", timeout=t) as r:
            return r.read().decode().strip()
    finally:
        add("waiting", -1)


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def reply(self, code, text):
        body = (text + "\n").encode()
        self.send_response(code)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/status":
            s = dict(stats)
            return self.reply(200, f"{NAME}: workers busy {s['busy']}/{WORKERS}, waiting on the database "
                                   f"{s['waiting']}, jobs queued {s['queued']}")
        if not self.path.startswith("/job"):
            return self.reply(404, "no such page")
        add("queued", 1)
        slots.acquire()
        add("queued", -1)
        add("busy", 1)
        try:
            t, runner = db_timeout(), None
            deadline = time.time() + (4.0 if t < 5 else t)
            while runner is None and time.time() < deadline:
                try:
                    runner = ask_db(min(t, max(0.1, deadline - time.time())))
                except Exception:
                    if t >= 5:                       # long timeout: no retry, the job fails
                        break
            self.reply(200, f"started on {runner}") if runner else self.reply(503, "no runner")
        finally:
            add("busy", -1)
            slots.release()


http.server.ThreadingHTTPServer.daemon_threads = True
http.server.ThreadingHTTPServer.request_queue_size = 512
http.server.ThreadingHTTPServer(("", 80), Handler).serve_forever()
