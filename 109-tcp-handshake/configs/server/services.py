#!/usr/bin/env python3
"""The server's two services (explainer 109): a web page on TCP 80, and a tiny UDP service on 5000 that answers each
datagram with one line. Each sends its whole answer in one write, so it's one packet in the capture."""
import socket, threading
from http.server import BaseHTTPRequestHandler, HTTPServer


class Web(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"

    def do_GET(self):
        body = b"hello from the server\n"
        self.wfile.write(b"HTTP/1.0 200 OK\r\nContent-Type: text/plain\r\nContent-Length: %d\r\n\r\n" % len(body) + body)

    def log_message(self, *a):
        pass


def udp():
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.bind(("", 5000))
    while True:
        data, addr = s.recvfrom(1500)
        s.sendto(b"got it: " + data, addr)


threading.Thread(target=udp, daemon=True).start()
HTTPServer(("", 80), Web).serve_forever()
