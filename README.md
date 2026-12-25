# Akıllı Kampüs Ağı (Grup g01)

Bilgisayar Ağları dersi (2026–2027) projesi: tek bir Linux makinesi / Linux sanal makinesi üzerinde Docker Compose ile ağları birbirinden yalıtılmış kampüs web hizmeti ve IoT sensör ortamı.

> **Önemli not:** 2. kişinin ilk bağımsız paketi `p2/` klasöründe korunmaktadır. Ana entegre altyapı proje kökündeki `compose.yaml` üzerinden yürütülür (`GROUP_ID=g01`, `PORTAL_HOST=portal.g01.test`). Finalde ekip kararıyla tek seferde gerçek grup numarasına güncellenebilir.

## Gereksinimler

- Linux ortamı (önerilen: Ubuntu 24.04 LTS sanal makinesi — 4 vCPU, 6 GB RAM, 20+ GB boş disk)
- Docker Engine + Docker Compose v2
- `bash`, `curl`, `openssl`, `python3`, `git`
- **İnternet bağlantısı:** İlk kurulumda imaj indirme ve paket kurulumları internet gerektirebilir.

## Ağ Mimarisi

| Ağ | Alt Ağ | Ağ Geçidi | Üyeler | Özellik |
|---|---|---|---|---|
| `users` | `10.77.10.0/24` | `10.77.10.1` | `client1` (`.11`), `client2` (`.12`), `proxy` (`.10`) | bridge |
| `devices` | `10.77.20.0/24` | `10.77.20.1` | `sensor1` (`.11`), `sensor2` (`.12`), `broker` (`.10`) | bridge |
| `backend` | `10.77.30.0/24` | `10.77.30.1` | `proxy` (`.10`), `app1` (`.11`), `app2` (`.12`), `broker` (`.20`), `collector` (`.30`) | `internal: true` |

Açık işler (1. kişi): [docs/yapilacaklar.md](docs/yapilacaklar.md)

Topoloji diyagramı: [docs/topoloji.png](docs/topoloji.png) ([SVG kaynak](docs/topoloji.svg))

## Kurulum ve Çalıştırma (Tek Komut)

```bash
cp .env.example .env
chmod +x scripts/*.sh scripts/security/*.sh scripts/mqtt/*.sh
./scripts/up.sh
```

İlk kurulumdan veya tam temizlikten (`clean.sh`) sonra Caddy kök sertifikasını istemciye güvenilir olarak aktarın (yalnız `root.crt`, özel anahtar `root.key` asla kopyalanmaz):

```bash
./scripts/security/export_root_ca.sh
```

Hızlı HTTPS doğrulaması (`curl -k` kullanılmaz):

```bash
docker compose exec client1 curl -sS --http1.1 --cacert /certs/root.crt -i https://portal.g01.test/
docker compose exec client1 curl -sS --http1.1 --cacert /certs/root.crt -i https://portal.g01.test/health
```

## IoT / MQTT (G5)

`up.sh`, `scripts/security/setup_mqtt.sh` betiğini çağırarak MQTT sertifikalarını, rastgele parolaları ve ACL dosyasını yerel olarak üretir; elle parola girmek gerekmez.

```bash
docker compose logs -f collector              # canlı sensör verisi
./scripts/security/mqtt_acl_tests.sh          # mqtt-acl.txt, broker.log
./scripts/mqtt/run_sensors.sh ornek2 1 120    # results/raw/mqtt_ornek2.csv
```

Senaryo, güvenlik tasarımı ve deney kullanımı: [docs/iot-mqtt.md](docs/iot-mqtt.md)

## Kanıt Toplama (G1 ve G2)

```bash
./scripts/security/collect_g1_evidence.sh   # versions.txt, compose-config.txt, compose-ps.txt
./scripts/security/deny_tests.sh            # network-inspect.json, ip-*.txt, deny-tests.txt
# Temiz başlangıç testi kaydı: evidence/logs/clean-redeploy.txt
```

## Durdurma ve Temizleme

```bash
./scripts/down.sh            # Servisleri ve ağları kaldırır (Caddy CA volume'u korunur)
./scripts/clean.sh           # Konteyner, ağ, volume ve config/certs/root.crt dosyasını siler
./scripts/clean.sh --yes     # Onay sormadan tam temizlik
```

`clean.sh`, yerel MQTT sertifika ve parolalarını (`secrets/`, `config/certs/mqtt-ca.crt`, `.env`) silmez; sonraki `up.sh` bunları yeniden kullanır. Sertifikaları yenilemek için: `./scripts/security/setup_mqtt.sh --force`

## Proje Yapısı

```text
├── README.md
├── compose.yaml            # Ana Compose (sahibi: 1. kişi)
├── .env.example            # Örnek ortam değişkenleri (.env Git'e girmez)
├── .gitignore
├── .gitattributes          # LF satır sonu kuralı
├── contributions.md
├── config/
│   ├── caddy/              # Caddyfile
│   ├── mosquitto/          # mosquitto.conf, acl.template
│   └── certs/              # Yalnız betik ve root.crt (root.key ASLA yok)
├── src/
│   ├── app/                # Python stdlib HTTP web uygulaması (app1/app2)
│   ├── client/             # Deney istemcisi (curl, dig, tc, tcpdump, python3)
│   ├── sensor/             # Sentetik sera sensörü (sensor1/sensor2)
│   └── collector/          # MQTT -> CSV toplayıcı
├── scripts/
│   ├── up.sh  down.sh  clean.sh
│   ├── security/           # export_root_ca.sh, collect_g1_evidence.sh, deny_tests.sh, setup_mqtt.sh, mqtt_acl_tests.sh
│   ├── network/            # (4. kişi PR: netem.sh)
│   ├── http/               # (5. kişi PR)
│   ├── mqtt/               # run_sensors.sh (3. kişi); 18 koşu otomasyonu (5. kişi PR)
│   ├── failure/            # (2. kişi)
│   └── analysis/           # (5. kişi PR)
├── results/  raw/  figures/
├── evidence/ pcap/ logs/ screenshots/
├── docs/     kararlar.md  topoloji.png  topoloji.svg  iot-mqtt.md  yapilacaklar.md  ai-kullanimi.md  hatali-denemeler.md
└── p2/       # 2. kişinin bağımsız ilk yüklemesi
```

## Güvenlik Kuralları

- `.env`, parola, özel anahtar (`*.key`) ve `passwd` dosyaları depoya ve teslim paketine **girmez**.
- İstemcilere yalnız `root.crt` salt okunur (`:ro`) bağlanır.
- `app1`, `app2` ve `broker` ana makineye port açmaz.
- `NET_ADMIN` yalnız `client1`, `sensor1` ve `sensor2`'ye verilir (`client2`'de yoktur).
- İmajlarda `latest` etiketi kullanılmaz.
