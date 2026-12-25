# Yapay Zekâ Kullanım Kaydı

Proje şartnamesi gereği, yapay zekâ desteğiyle üretilen veya düzenlenen her dosya ve bölüm aşağıda açıkça belirtilir.

| Tarih | Kişi | Dosya / Bölüm | Kullanım Amacı |
|---|---|---|---|
| 2026-12-24 | 1. Kişi | `.gitignore`, `.gitattributes`, `.env.example` | Gizli dosya koruma kuralları, LF satır sonu standardı ve örnek ortam değişkenleri |
| 2026-12-24 | 1. Kişi | `compose.yaml`, `src/client/Dockerfile` | 3 izole ağ, sabit IP planı, `internal: true` backend ve `NET_ADMIN` kısıtlı istemci imajı |
| 2026-12-24 | 1. Kişi | `scripts/up.sh`, `scripts/down.sh`, `scripts/clean.sh` | Tek komutla kurulum, durdurma ve tam temizlik betikleri |
| 2026-12-24 | 1. Kişi | `scripts/security/collect_g1_evidence.sh`, `scripts/security/deny_tests.sh` | G1 sürüm/config ve G2 ağ yalıtımı/yasak erişim kanıt toplama betikleri |
| 2026-12-24 | 1. Kişi | `docs/topoloji.svg`, `docs/kararlar.md`, `contributions.md`, `README.md` | Topoloji diyagramı, arayüz sözleşmesi ve kurulum dokümantasyonu |
| 2026-12-25 | 1. Kişi | `docs/topoloji.png`, `evidence/logs/clean-redeploy.txt` | `topoloji.svg` dosyasının PNG'ye dönüştürülmesi ve temiz yeniden kurulum test kaydı |
| 2026-12-25 | 3. Kişi | `config/mosquitto/`, `compose.yaml` (broker, sensor1, sensor2, collector), `scripts/up.sh` (setup çağrısı), `.gitattributes`, `.gitignore`, `.env.example` | Mosquitto TLS/ACL yapılandırması ve servislerin ana Compose'a eklenmesi |
| 2026-12-25 | 3. Kişi | `src/sensor/`, `src/collector/` | Sentetik sera sensörleri ve CSV toplayıcı |
| 2026-12-25 | 3. Kişi | `scripts/security/setup_mqtt.sh`, `mqtt_acl_tests.sh`, `mqtt_probe.py`, `scripts/mqtt/run_sensors.sh` | Sertifika/kullanıcı üretimi, güvenlik testleri ve MQTT koşu betiği |
| 2026-12-25 | 3. Kişi | `docs/iot-mqtt.md`, `docs/kararlar.md` ve `README.md` içindeki MQTT bölümleri | Senaryo, veri dağılımı ve modül dokümantasyonu |
| 2026-12-25 | 3. Kişi | `docs/yapilacaklar.md` | MQTT modülü sonrası 1. kişinin yapacakları listesi |
