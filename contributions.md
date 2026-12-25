# Katkı Dökümü (`g01` — finalde ekip grup no ile güncellenecek)

**Video bağlantısı:** *(Aşama 4 sonunda eklenecek)*

| Üye | Rol | Görevler | Başlıca Çıktılar | Durum |
|---|---|---|---|---|
| **1. Kişi (ONUR ÖKTEN)** | Altyapı, Compose ve Ağ Yalıtımı | G1, G2, G10 (README/katkı) | `compose.yaml`, `.gitignore`, `.gitattributes`, `.env.example`, `src/client/`, `scripts/up.sh`/`down.sh`/`clean.sh`, `scripts/security/collect_g1_evidence.sh`, `scripts/security/deny_tests.sh`, `docs/topoloji.png`, `docs/topoloji.svg`, `docs/kararlar.md`, `README.md`, `evidence/logs/` (9 servisli G1+G2 kanıtları ve `clean-redeploy.txt`) | Tamamlandı — Ubuntu 24.04.5 VM üzerinde 9 servisle doğrulandı |
| **2. Kişi** | Web, Caddy HTTPS ve Kesinti Deneyi | G4, G8 | `p2/` (`src/app/`, `config/caddy/Caddyfile`, `scripts/security/`, `scripts/failure/`, ham kesinti verileri ve loglar) | `main` branch'inde mevcut (`g01` ile uyumlu) |
| **3. Kişi** | IoT, MQTT TLS/ACL ve Senaryo | G5, G9 (senaryo) | `config/mosquitto/`, `src/sensor/`, `src/collector/`, `scripts/security/setup_mqtt.sh`, `scripts/security/mqtt_acl_tests.sh`, `scripts/mqtt/run_sensors.sh`, `docs/iot-mqtt.md`, `evidence/logs/mqtt-acl.txt`, `evidence/logs/broker.log`, `results/raw/mqtt_ornek.csv` | Tamamlandı — `main`'e merge edildi; Ubuntu 24.04.5 VM üzerinde 15/15 test ve 120 sn örnek veri doğrulandı |
| **4. Kişi** | DNS, PCAP ve Ağ Bozulma (`netem`) | G3, G7 | `dig` kanıtı, ARP/TCP/TLS/DNS PCAP'ler, `scripts/network/netem.sh`, `qdisc`/ping kayıtları | Bekleniyor |
| **5. Kişi** | Ölçüm, Analiz, Grafik ve Teslim | G6, G9 (hipotez), G10 | HTTP/MQTT ölçüm & analiz betikleri, ≥3 grafik, hipotez testi, video montaj, `BA_2026_2027_g01.zip` | Bekleniyor |
