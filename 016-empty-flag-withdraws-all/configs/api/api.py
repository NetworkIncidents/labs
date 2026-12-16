#!/usr/bin/env python3
"""The addressing API (lab model): the list of customer prefixes and which ones are waiting to be deleted.

GET /v1/prefixes                       every prefix
GET /v1/prefixes?pending_delete=true   only the ones pending deletion

The check is the one in Cloudflare's post-mortem of 20 Feb 2026: only a non-empty pending_delete value means
"pending only". A flag with no value (?pending_delete) reads as empty, so it gets every prefix.
"""
import json
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

PREFIXES = json.load(open("/lab/prefixes.json"))


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        url = urlsplit(self.path)
        if url.path != "/v1/prefixes":
            return self.send_error(404)
        q = parse_qs(url.query, keep_blank_values=True)
        if q.get("pending_delete", [""])[0] != "":          # if v := Query().Get("pending_delete"); v != ""
            out = [p for p in PREFIXES if p["pending_delete"]]
        else:
            out = PREFIXES
        body = ("[\n" + ",\n".join(" " + json.dumps(p) for p in out) + "\n]\n").encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *a):
        pass


ThreadingHTTPServer(("", 8080), Handler).serve_forever()
