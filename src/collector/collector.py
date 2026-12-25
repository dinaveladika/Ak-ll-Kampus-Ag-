"""MQTT mesajlarını alınma zamanıyla CSV'ye yazan toplayıcı (3. Kişi, Görev 5).

Sürekli çalışır ve abonedir; bu yüzden her deneyde yayıncılardan ÖNCE hazırdır.
Her deney kimliği kendi dosyasına gider:
  results/raw/mqtt_<deney>.csv    ölçüm koşuları
  results/live/mqtt_<deney>.csv   canlı yayın (canli) ve güvenlik testleri (test-...)
"""
import csv
import json
import os
import re
import sys
import time
from pathlib import Path

import paho.mqtt.client as mqtt

FIELDS = ["experiment_id", "repeat", "profile", "qos", "sensor_id", "seq",
          "sent_at", "received_at", "latency_ms", "value", "topic"]
RESULTS = Path("/results")
READY = Path("/tmp/abone")  # healthcheck bu dosyaya bakar; sensörler ancak ondan sonra başlar
GROUP = os.environ.get("GROUP", "g01")
SUBSCRIBE_QOS = 1  # yayın QoS'undan (0 veya 1) küçük olmamalı
SAFE_ID = re.compile(r"[A-Za-z0-9._-]{1,64}")  # deney kimliği dosya adına girer


def on_connect(client, userdata, flags, reason_code, properties):
    print(f"[collector] CONNACK: {reason_code}")
    if reason_code.is_failure:
        os._exit(1)
    client.subscribe(f"campus/{GROUP}/+/temperature", qos=SUBSCRIBE_QOS)


def on_subscribe(client, userdata, mid, reason_codes, properties):
    print(f"[collector] SUBACK: {[str(r) for r in reason_codes]}")
    if not any(r.is_failure for r in reason_codes):
        READY.touch()


def on_disconnect(client, userdata, flags, reason_code, properties):
    print(f"[collector] bağlantı koptu: {reason_code}")
    READY.unlink(missing_ok=True)


def on_message(client, userdata, msg):
    received_at = time.time_ns() // 1000 / 1000  # epoch milisaniye; ilk iş olarak alınır
    try:
        m = json.loads(msg.payload)
        experiment_id = m["experiment_id"]
        if not SAFE_ID.fullmatch(experiment_id):
            raise ValueError("geçersiz experiment_id")
        meta = dict(getattr(msg.properties, "UserProperty", []))
        row = {
            "experiment_id": experiment_id,
            "repeat": meta.get("repeat", ""),
            "profile": meta.get("profile", ""),
            "qos": msg.qos,
            "sensor_id": m["sensor_id"],
            "seq": m["seq"],
            "sent_at": f"{m['sent_at']:.3f}",
            "received_at": f"{received_at:.3f}",
            "latency_ms": f"{received_at - m['sent_at']:.3f}",
            "value": m["value"],
            "topic": msg.topic,
        }
    except (ValueError, KeyError, TypeError) as e:
        print(f"[collector] geçersiz mesaj atlandı ({msg.topic}): {e!r}", file=sys.stderr)
        return

    folder = "live" if experiment_id.startswith(("canli", "test-")) else "raw"
    path = RESULTS / folder / f"mqtt_{experiment_id}.csv"
    path.parent.mkdir(exist_ok=True)
    is_new = not path.exists()
    # Yinelenen mesajlar (QoS 1) silinmez; ayıklama ve sayma analiz betiğinin işidir.
    with path.open("a", newline="") as f:
        w = csv.DictWriter(f, FIELDS, lineterminator="\n")
        if is_new:
            w.writeheader()
        w.writerow(row)
    print(f"{row['experiment_id']} {row['sensor_id']} seq={row['seq']} "
          f"{row['value']}°C qos={row['qos']} {row['latency_ms']} ms")


READY.unlink(missing_ok=True)
client = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2, client_id="collector", protocol=mqtt.MQTTv5)
client.on_connect = on_connect
client.on_subscribe = on_subscribe
client.on_disconnect = on_disconnect
client.on_message = on_message
with open("/run/secrets/mqtt_pass") as f:
    client.username_pw_set(os.environ["MQTT_USER"], f.read().strip())
# CA verilince paho hem sertifika zincirini hem sunucu adını (broker) doğrular.
client.tls_set(ca_certs=os.environ.get("CA_FILE", "/certs/mqtt-ca.crt"))
client.connect_async(os.environ.get("MQTT_BROKER_HOST", "broker"),
                     int(os.environ.get("MQTT_PORT", "8883")), keepalive=60, clean_start=True)
client.loop_forever(retry_first_connection=True)
