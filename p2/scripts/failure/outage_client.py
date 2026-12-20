#!/usr/bin/env python3
"""Kesinti deneyi istemcisi (client konteynerinin İÇİNDE çalışır).

Saniyede 1 HTTPS isteği, 1 sn timeout, HTTP/1.1, CA doğrulaması AÇIK (curl -k eşdeğeri YOK).
İstek k'nın zamanı = start_epoch + k (kayma birikmez). CSV'yi stdout'a yazar.
"""
import argparse
import csv
import http.client
import socket
import ssl
import sys
import time

FIELDS = ["experiment_id", "repeat", "t_sec", "ts", "success", "status_code",
          "instance_id", "event", "duration_ms", "http_version", "timeout_s", "error"]
VERSIONS = {10: "HTTP/1.0", 11: "HTTP/1.1"}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--exp", required=True)
    ap.add_argument("--repeat", type=int, required=True)
    ap.add_argument("--start-epoch", type=float, required=True)
    ap.add_argument("--duration", type=int, default=90)
    ap.add_argument("--host", required=True)
    ap.add_argument("--cacert", default="/certs/root.crt")
    ap.add_argument("--port", type=int, default=443)
    ap.add_argument("--path", default="/")
    ap.add_argument("--timeout", type=float, default=1.0)
    ap.add_argument("--keepalive", action="store_true",
                    help="bağlantıyı yeniden kullan (varsayılan: her istekte yeni bağlantı)")
    a = ap.parse_args()

    ctx = ssl.create_default_context(cafile=a.cacert)  # sertifika + sunucu adı doğrulaması açık
    w = csv.DictWriter(sys.stdout, fieldnames=FIELDS)
    w.writeheader()
    sys.stdout.flush()
    conn = None

    for k in range(a.duration):
        target = a.start_epoch + k
        delay = target - time.time()
        if delay > 0:
            time.sleep(delay)
        ts_ms = int(time.time() * 1000)
        t0 = time.perf_counter()
        status, inst, ver, err = "", "", "", ""
        ok = False
        try:
            if conn is None or not a.keepalive:
                if conn:
                    conn.close()
                conn = http.client.HTTPSConnection(a.host, a.port, timeout=a.timeout, context=ctx)
            conn.request("GET", a.path, headers={
                "Connection": "keep-alive" if a.keepalive else "close"})
            r = conn.getresponse()
            r.read()
            status = r.status
            inst = r.getheader("X-Instance-Id", "")
            ver = VERSIONS.get(r.version, str(r.version))
            dur = (time.perf_counter() - t0) * 1000
            ok = (status == 200) and dur <= a.timeout * 1000
            if status == 200 and not ok:
                err = "slower_than_timeout"
        except (socket.timeout, TimeoutError):
            err = "timeout"
            conn = None
        except Exception as e:  # bağlantı reddi, TLS hatası vb. SESSİZCE ATILMAZ, kayda geçer
            err = f"{type(e).__name__}: {e}"[:120]
            conn = None
        dur = (time.perf_counter() - t0) * 1000
        w.writerow({"experiment_id": a.exp, "repeat": a.repeat, "t_sec": k, "ts": ts_ms,
                    "success": int(ok), "status_code": status, "instance_id": inst,
                    "event": "", "duration_ms": round(dur, 2), "http_version": ver,
                    "timeout_s": a.timeout, "error": err})
        sys.stdout.flush()


if __name__ == "__main__":
    main()
