#!/usr/bin/env python3
"""Akıllı Kampüs Ağı - basit web uygulaması (app1/app2 aynı kod, farklı INSTANCE_ID)."""
import json
import os
import signal
import socket
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

INSTANCE_ID = os.environ.get("INSTANCE_ID", "app-unknown")
PORT = int(os.environ.get("PORT", "8080"))
STARTED = time.time()


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "CampusApp/1.0"

    def _send(self, code, body, ctype):
        data = body.encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(data)))
        self.send_header("X-Instance-Id", INSTANCE_ID)  # istemci kimliği buradan da okuyabilir
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(data)

    def do_GET(self):
        path = self.path.split("?")[0]
        if path == "/health":
            self._send(200, json.dumps({"status": "ok", "instance_id": INSTANCE_ID}),
                       "application/json")
        elif path == "/":
            html = (
                "<!doctype html><html lang='tr'><meta charset='utf-8'>"
                "<title>Akıllı Kampüs Portalı</title>"
                f"<h1>Akıllı Kampüs Portalı</h1><p>Yanıtlayan örnek: <b>{INSTANCE_ID}</b></p>"
                f"<p>Konteyner adı: {socket.gethostname()}</p></html>"
            )
            self._send(200, html, "text/html; charset=utf-8")
        elif path == "/api/whoami":
            self._send(200, json.dumps({
                "instance_id": INSTANCE_ID,
                "hostname": socket.gethostname(),
                "uptime_s": round(time.time() - STARTED, 1),
            }), "application/json")
        else:
            self._send(404, json.dumps({"error": "not found"}), "application/json")

    do_HEAD = do_GET

    def log_message(self, fmt, *args):
        print(f"[{INSTANCE_ID}] {self.client_address[0]} {fmt % args}", flush=True)


def main():
    server = ThreadingHTTPServer(("0.0.0.0", PORT), Handler)
    server.daemon_threads = True

    def stop(*_):
        # PID 1 olarak SIGTERM'e yanıt vermezsek 'docker compose stop' 10 sn bekler.
        threading.Thread(target=server.shutdown, daemon=True).start()

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    print(f"[{INSTANCE_ID}] dinliyor: 0.0.0.0:{PORT}", flush=True)
    server.serve_forever()
    print(f"[{INSTANCE_ID}] kapandı", flush=True)


if __name__ == "__main__":
    main()
