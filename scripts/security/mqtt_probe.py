"""mqtt_acl_tests.sh için tek adımlık MQTT denemesi. Konteyner içinde stdin'den çalıştırılır:
  docker compose exec -T sensor1 python - pub <konu> <json> < scripts/security/mqtt_probe.py
Kullanıcı adı ve parola konteynerin kendi kimliğidir; çıktıya parola yazılmaz.
"""
import argparse
import os
import ssl
import threading

import paho.mqtt.client as mqtt

p = argparse.ArgumentParser()
p.add_argument("action", choices=("connect", "pub", "sub"))
p.add_argument("topic", nargs="?")
p.add_argument("payload", nargs="?")
p.add_argument("--anonymous", action="store_true")
p.add_argument("--wrong-password", action="store_true")
p.add_argument("--system-ca", action="store_true", help="kampüs CA'sı yerine sistem CA'ları")
p.add_argument("--host", default=os.environ["MQTT_BROKER_HOST"])
p.add_argument("--seconds", type=float, default=4, help="sub: dinleme süresi")
a = p.parse_args()

done = threading.Event()
result = {}
received = []


def on_connect(c, u, flags, rc, props):
    result["CONNACK"] = str(rc)
    done.set()


def on_publish(c, u, mid, rc, props):
    result["PUBACK"] = str(rc)
    done.set()


c = mqtt.Client(mqtt.CallbackAPIVersion.VERSION2, client_id=f"probe-{os.getpid()}-{os.uname().nodename}",
                protocol=mqtt.MQTTv5)
c.on_connect, c.on_publish = on_connect, on_publish
c.on_message = lambda c, u, m: received.append(m.topic)
if not a.anonymous:
    with open("/run/secrets/mqtt_pass") as f:
        c.username_pw_set(os.environ["MQTT_USER"], "yanlis-parola" if a.wrong_password else f.read().strip())
c.tls_set(ca_certs=None if a.system_ca else os.environ["CA_FILE"])
try:
    c.connect(a.host, int(os.environ["MQTT_PORT"]))
except ssl.SSLCertVerificationError as e:
    print(f"TLS=reddedildi ({e.verify_message})")
    raise SystemExit
c.loop_start()
if not done.wait(10):
    raise SystemExit("ZAMAN AŞIMI: CONNACK gelmedi")
if a.action != "connect" and result["CONNACK"] == "Success":
    done.clear()
    if a.action == "pub":
        c.publish(a.topic, a.payload, qos=1)
        done.wait(10)
    else:
        c.subscribe(a.topic, qos=1)
        done.wait(a.seconds)  # yalnız süre dolsun diye
        result["alınan_mesaj"] = len(received)
c.disconnect()
c.loop_stop()
print(" ".join(f"{k}={v}" for k, v in result.items()))
