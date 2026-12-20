#!/usr/bin/env python3
"""Ham istek CSV'sine event sütununu (app1_stop / app1_start) ekler ve kısa özet basar.
Kullanım: merge_events.py <ham.csv> <events.csv> <çıktı.csv>
events.csv: event,ts_cmd_ms,ts_done_ms
"""
import csv
import sys

raw_p, ev_p, out_p = sys.argv[1:4]
rows = list(csv.DictReader(open(raw_p, newline="")))
events = list(csv.DictReader(open(ev_p, newline="")))
ev_ts = {e["event"]: int(e["ts_cmd_ms"]) for e in events}

for name, ts in ev_ts.items():
    cand = [r for r in rows if int(r["ts"]) <= ts]
    if cand:
        cand[-1]["event"] = name

with open(out_p, "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
    w.writeheader()
    w.writerows(rows)

# ---- özet (resmi analiz 5. kişidedir; bu yalnız hızlı kontrol) ----
n = len(rows)
fail = [r for r in rows if r["success"] != "1"]
stop_ts = ev_ts.get("app1_stop")
start_ts = ev_ts.get("app1_start")
print(f"  toplam istek={n} başarısız={len(fail)} "
      f"(zaman aşımı={sum(1 for r in fail if r['error'] == 'timeout')})")
by = {}
for r in rows:
    by[r["instance_id"] or "-"] = by.get(r["instance_id"] or "-", 0) + 1
print("  örnek dağılımı:", by)
if stop_ts:
    after = [r for r in rows if int(r["ts"]) >= stop_ts]
    during = [r for r in after if not start_ts or int(r["ts"]) < start_ts]
    print("  app1 kapalıyken (stop..start) gelen örnekler:",
          sorted({r["instance_id"] or "-" for r in during}))
    rec = None
    for i in range(len(after) - 4):
        if all(x["success"] == "1" for x in after[i:i + 5]):
            rec = (int(after[i]["ts"]) - stop_ts) / 1000
            break
    if not any(r["success"] != "1" for r in after):
        print("  toparlanma: ölçüm çözünürlüğünde kesinti gözlenmedi")
    else:
        print(f"  toparlanma (stop -> ilk 5 ardışık başarılı): {rec} sn")
if start_ts:
    back = [r for r in rows if int(r["ts"]) >= start_ts and r["instance_id"] == "app1"]
    if back:
        print(f"  app1 yeniden yanıt verdi: start komutundan {(int(back[0]['ts'])-start_ts)/1000:.1f} sn sonra")
    else:
        print("  UYARI: app1 geri dönüşte hiç yanıt vermedi!")
