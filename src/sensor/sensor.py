"""Sentetik sera sıcaklığı sensörü (3. Kişi, Görev 5 ve 9).

COUNT=0 : canlı mod. Konteyner açık kaldıkça her INTERVAL saniyede bir mesaj yayınlar.
COUNT>0 : deney modu. Tam COUNT mesaj üretir, özet yazar ve çıkar.

Deney, çalışan konteynerin İÇİNDE başlatılır (docker compose exec); böylece konteynere
uygulanmış tc netem kuralı silinmez. Deney sürerken canlı yayın kendiliğinden susar.
"""
import argparse
import fcntl
import json
import math
import os
import random
import sys
import threading
import time

import paho.mqtt.client as mqtt
from paho.mqtt.packettypes import PacketTypes
from paho.mqtt.properties import Properties

# Sera senaryosu. Bir "gün" 120 saniyeye sıkıştırılmıştır; 120 mesajlık koşu tam bir günü kapsar.
DAY_SECONDS = 120
GREENHOUSE = {
    # güneş alan bölme: sıcak, gün içinde çok değişir, ölçümü daha gürültülüdür
    "sensor1": {"mean": 26.0, "amplitude": 4.0, "noise": 0.30, "delay": 0},
    # gölge bölme: serin, az değişir, ısınması 10 sn (sıkıştırılmış günde 2 saat) gecikir
    "sensor2": {"mean": 21.0, "amplitude": 1.5, "noise": 0.10, "delay": 10},
}
LOCK_FILE = "/tmp/deney.lock"


def parse_args():
    env = os.environ.get
    p = argparse.ArgumentParser(description="Sera sıcaklığı sensörü")
    p.add_argument("--sensor-id", default=env("SENSOR_ID", "sensor1"), choices=GREENHOUSE)
    p.add_argument("--group", default=env("GROUP", "g01"))
    p.add_argument("--qos", type=int, choices=(0, 1), default=int(env("QOS", "1")))
    p.add_argument("--count", type=int, default=int(env("COUNT", "0")), help="0 = sürekli")
    p.add_argument("--interval", type=float, default=float(env("INTERVAL", "1")))
    p.add_argument("--experiment-id", default=env("EXPERIMENT_ID", "canli"))
    p.add_argument("--profile", default=env("PROFILE", ""), help="P0 / P1 / P2")
    p.add_argument("--repeat", default=env("REPEAT", ""))
    p.add_argument("--ca-file", default=env("CA_FILE", "/certs/mqtt-ca.crt"))
    return p.parse_args()


def temperature(sensor_id, t, rng):
    """Günlük sinüs + Gauss gürültüsü (°C)."""
    g = GREENHOUSE[sensor_id]
    wave = math.sin(2 * math.pi * (t - g["delay"]) / DAY_SECONDS)
    return round(g["mean"] + g["amplitude"] * wave + rng.gauss(0, g["noise"]), 2)


def acquire_experiment_lock(lock):
    """Canlı yayını susturur. Kilit, süreç bitince işletim sistemi tarafından bırakılır."""
    for _ in range(20):
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return
        except BlockingIOError:
            time.sleep(0.1)
    sys.exit("HATA: bu sensörde başka bir deney zaten çalışıyor.")


def live_may_publish(lock):
    try:
        fcntl.flock(lock, fcntl.LOCK_SH | fcntl.LOCK_NB)
    except BlockingIOError:
        return False
    fcntl.flock(lock, fcntl.LOCK_UN)
    return True


def main():
    a = parse_args()
    live = a.count == 0
    topic = f"campus/{a.group}/{a.sensor_id}/temperature"
    lock = open(LOCK_FILE, "w")
    if not live:
        acquire_experiment_lock(lock)

    connected = threading.Event()
    refused = []

    def on_connect(client, userdata, flags, reason_code, properties):
        if reason_code.is_failure:
            refused.append(str(reason_code))
        connected.set()
        print(f"[{a.sensor_id}] CONNACK: {reason_code}", file=sys.stderr)

    client = mqtt.Client(
        mqtt.CallbackAPIVersion.VERSION2,
        client_id=f"{a.sensor_id}-{a.experiment_id}",
        protocol=mqtt.MQTTv5,
    )
    client.on_connect = on_connect
    with open("/run/secrets/mqtt_pass") as f:
        client.username_pw_set(os.environ["MQTT_USER"], f.read().strip())
    # CA verilince paho hem sertifika zincirini hem sunucu adını (broker) doğrular.
    client.tls_set(ca_certs=a.ca_file)
    client.connect_async(
        os.environ.get("MQTT_BROKER_HOST", "broker"),
        int(os.environ.get("MQTT_PORT", "8883")),
        keepalive=60,
        clean_start=True,
    )
    client.loop_start()
    if not connected.wait(timeout=30) or refused:
        sys.exit(f"HATA: broker bağlantısı kurulamadı: {refused or 'zaman aşımı'}")

    # Deney bilgisi MQTT 5.0 "user property" olarak taşınır; JSON sözleşmedeki gibi kalır.
    props = Properties(PacketTypes.PUBLISH)
    props.UserProperty = [("profile", a.profile), ("repeat", a.repeat)]

    rng = random.Random(f"{a.sensor_id}/{a.experiment_id}")  # aynı deney kimliği = aynı veri
    pending = []
    seq = 0
    tick = 0
    start = time.monotonic()
    while live or seq < a.count:
        # Uyku sapması birikmesin diye her mesajın zamanı başlangıca göre hesaplanır.
        time.sleep(max(0.0, start + tick * a.interval - time.monotonic()))
        elapsed = tick * a.interval
        tick += 1
        if live and not live_may_publish(lock):
            continue
        seq += 1
        payload = {
            "sensor_id": a.sensor_id,
            "seq": seq,
            "sent_at": time.time_ns() // 1000 / 1000,  # epoch milisaniye
            "value": temperature(a.sensor_id, elapsed, rng),
            "experiment_id": a.experiment_id,
        }
        info = client.publish(topic, json.dumps(payload), qos=a.qos, retain=False, properties=props)
        if not live:
            pending.append(info)

    # Deney sonu: QoS 1'de PUBACK'leri, QoS 0'da soketin boşalmasını bekle.
    deadline = time.monotonic() + 10
    unsent = 0
    for info in pending:
        try:
            info.wait_for_publish(timeout=max(0.0, deadline - time.monotonic()))
            unsent += not info.is_published()
        except (RuntimeError, ValueError):  # bağlantı yokken üretilen mesaj
            unsent += 1
    client.disconnect()
    client.loop_stop()
    print(json.dumps({"sensor_id": a.sensor_id, "experiment_id": a.experiment_id,
                      "qos": a.qos, "produced": seq, "unsent": unsent}))


if __name__ == "__main__":
    main()
