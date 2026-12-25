# IoT / MQTT Modülü (3. Kişi — G5, G9 senaryo)

## 1. Kullanım senaryosu: kampüs serası
Kampüs serasının iki bölmesinin sıcaklığı izlenir. `sensor1` güneş alan, `sensor2` gölgede kalan bölmededir. Fiziksel sensör yoktur; ölçümler `src/sensor/sensor.py` içinde üretilir.

`sıcaklık(t) = ortalama + genlik · sin(2π · (t − gecikme) / 120) + N(0, σ)`

| Parametre | `sensor1` (güneş) | `sensor2` (gölge) | Gerekçe |
|---|---|---|---|
| Ortalama | 26 °C | 21 °C | Güneş alan bölme daha sıcaktır |
| Genlik | 4 °C | 1,5 °C | Gölgede gün içi değişim azdır |
| Gürültü (σ) | 0,30 °C | 0,10 °C | Doğrudan güneşte ölçüm daha oynaktır |
| Gecikme | 0 sn | 10 sn | Gölge bölme daha geç ısınır |

Bir gün 120 saniyeye sıkıştırılmıştır (5 sn = 1 saat). Böylece 120 mesajlık bir deney koşusu tam bir günü kapsar. Rastgele üretecin tohumu `sensör/deney kimliği` olduğundan aynı deney kimliği aynı sıcaklık dizisini üretir.

## 2. Veri akışı
```text
sensor1, sensor2 --(devices ağı, 8883/TLS)--> broker --(backend ağı, 8883/TLS)--> collector --> CSV
```
- **JSON:** `sensor_id`, `seq`, `sent_at`, `value` ve ek alan `experiment_id`.
- `profile` ve `repeat`, MQTT 5.0 *user property* olarak taşınır; JSON sözleşmedeki gibi kalır.
- **Zaman:** `sent_at` ve `received_at` epoch milisaniyedir ve **ondalıklıdır** (ör. `1798211234567.123`). P0'da gecikme 1–2 ms olduğundan tam sayıya yuvarlamak ölçümü bozardı.
- **Oturum ayarları (bütün koşularda sabit):** MQTT 5.0, `clean_start=True`, oturum süresi 0, keepalive 60 sn, retain kapalı, collector aboneliği QoS 1. `qos` sütunu mesajın yayın QoS'udur.
- Collector yinelenen mesajları silmez; hepsini yazar.

## 3. Güvenlik tasarımı
| Katman | Soru | Nasıl | Kanıt (`evidence/logs/mqtt-acl.txt`) |
|---|---|---|---|
| Ağ yalıtımı | Paket broker'a ulaşabilir mi? | Ayrı Docker ağları, ana makineye port yok | D |
| TLS | Karşıdaki gerçekten bizim broker mı? | Yerel CA + sunucu adı (`broker`) doğrulaması | C1, C2 |
| Kimlik doğrulama | Bağlanan kim? | `password_file`, `allow_anonymous false` | A1–A3 |
| Yetkilendirme | Hangi konuya yazabilir/okuyabilir? | `acl_file` | B1–B7 |

**Ağ yalıtımı ≠ konu tabanlı ACL.** `client1`, broker'a TCP bağlantısı bile kuramaz (zaman aşımı); karar ağ katmanındadır. `sensor1` ise broker'a bağlanır ve kimliği doğrulanır, ama `sensor2` konusuna yazdığı mesajı broker geri çevirir (PUBACK 0x87 *Not authorized*); karar uygulama katmanındadır. Biri diğerinin yerini tutmaz: ağ yalıtımı, aynı ağdaki iki sensörü birbirinden koruyamaz.

**ACL yöntemi.** Mosquitto 2.0.22'nin yerleşik `acl_file` yöntemi kullanılır (`config/mosquitto/acl.template`). Dosyada izin verilmeyen her erişim reddedilir. Bilinmesi gereken iki davranış:
- Bu yöntemde yetkisiz **abonelik isteği** reddedilmez, SUBACK başarılı görünür; ama mesajlar o istemciye **teslim edilmez** (test B5).
- Yetkisiz yayın QoS 1'de PUBACK ile bildirilir. QoS 0'da PUBACK olmadığından mesaj sessizce düşer; testler bu yüzden QoS 1 kullanır.

**Gizli bilgiler.** `scripts/security/setup_mqtt.sh` parolaları rastgele üretip yalnız `.env`'e yazar; broker'a hash'leri gider. CA özel anahtarı yalnız imzalama sırasında vardır, sonra silinir. Parolalar konteynerlere Compose *secret* olarak verilir, çünkü `environment` ile verilselerdi `docker compose config` çıktısıyla (`evidence/logs/compose-config.txt`) depoya girerlerdi.

## 4. Çalıştırma
`up.sh` sertifikaları, kullanıcıları ve sensörleri kendiliğinden hazırlar. Sensörler canlı yayına başlar; canlı veri `results/live/` altına gider ve Git'e girmez.

```bash
docker compose logs -f collector              # canlı akışı izle
./scripts/security/mqtt_acl_tests.sh          # güvenlik testleri (yaklaşık 25 sn)
./scripts/mqtt/run_sensors.sh ornek2 1 120    # yeni örnek veri (yaklaşık 135 sn)
./scripts/security/setup_mqtt.sh --force      # sertifikaları yenile
```

Broker'ın servis adı değişirse `compose.yaml` ile `.env` içindeki `MQTT_BROKER_HOST` birlikte değiştirilir; `up.sh` yeni ada sertifika üretir.

## 5. 4. ve 5. kişi için
```bash
./scripts/mqtt/run_sensors.sh <deney_id> <qos> <count> <profil> <tekrar>
./scripts/mqtt/run_sensors.sh mqtt-P1-q1-r2 1 120 P1 2     # -> results/raw/mqtt_mqtt-P1-q1-r2.csv
```
- Betik iki sensörü aynı anda başlatır, bitince 15 sn bekler ve özet yazar. Collector zaten abonedir; ayrıca başlatmayın.
- Koşu, çalışan konteynerin içinde yapılır; **önceden uygulanan `tc netem` kuralı silinmez**. Sıra: netem temizle/uygula → `run_sensors.sh`.
- Koşu sırasında canlı yayın kendiliğinden susar, bitince sürer.
- `profil` yalnız CSV'ye yazılan etikettir; netem kuralını betik uygulamaz.
- Aynı deney kimliği ikinci kez kullanılamaz. `test-` ve `canli` ile başlayan kimlikler `results/raw/` yerine `results/live/` altına yazılır.
- `results/raw/mqtt_ornek.csv` örnek veridir; 18 koşuluk analize katmayın.
