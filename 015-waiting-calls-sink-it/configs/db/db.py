#!/usr/bin/env python3
"""The lab's database: answers GET /runner with a free runner's name after 0.3 s of "work"."""
import http.server, itertools, time

n = itertools.count(1)


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a):
        pass

    def do_GET(self):
        time.sleep(0.3)
        body = f"runner-{next(n) % 50 + 1}\n".encode()
        self.send_response(200)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


http.server.ThreadingHTTPServer.daemon_threads = True
http.server.ThreadingHTTPServer(("", 80), Handler).serve_forever()
