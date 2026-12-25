# Ortak Kararlar ve Arayüz Sözleşmesi (Akıllı Kampüs Ağı)

> **Not:** Hipotezler ve kullanım senaryosu deneylerden **önce** bu dosyaya yazılıp commit edilir.

## 1. Grup ve İsimlendirme
| Alan | Değer | Durum |
|---|---|---|
| Grup numarası | `g01` | Geçici (2. kişiyle uyumlu; finalde güncellenebilir) |
| DNS takma adı (`users` ağı) | `portal.g01.test` | Geçici sabitlendi |
| MQTT konu öneki | `campus/g01/...` | Geçici sabitlendi |
| Teslim ZIP adı | `BA_2026_2027_g01.zip` | Finalde gerçek grup no ile güncellenecek |
| Compose proje adı | `kampus-g01` | Geçici sabitlendi |

> **Ekip senkronizasyon notu:** 2. kişinin `p2/` paketi `g01` ile hazırlandığı için entegrasyon kolaylığı amacıyla tüm ana yapılandırma şimdilik `g01` (`portal.g01.test`) olarak hizalanmıştır. Final teslim öncesi ekip tek seferde nihai grup numarasına geçebilir.

## 2. Ağ ve IP Planı
Mevcut yerel ağlarla çakışma kontrolü final Linux VM üzerinde yeniden doğrulanacaktır.

| Ağ | Alt Ağ | Ağ Geçidi | Özellik | Üyeler |
|---|---|---|---|---|
| `users` | `10.77.10.0/24` | `10.77.10.1` | bridge | `client1` (`.11`), `client2` (`.12`), `proxy` (`.10`) |
| `devices` | `10.77.20.0/24` | `10.77.20.1` | bridge | `sensor1` (`.11`), `sensor2` (`.12`), `broker` (`.10`) |
| `backend` | `10.77.30.0/24` | `10.77.30.1` | bridge, `internal: true` | `proxy` (`.10`), `app1` (`.11`), `app2` (`.12`), `broker` (`.20`), `collector` (`.30`) |

- Ek ortak varsayılan ağ **kullanılmaz**.
- `app1`, `app2` ve `broker` ana makineye port **açmaz**.
- `proxy` ve `broker` IP yönlendiricisi değildir (`net.ipv4.ip_forward = 0`).
- Çok ağa bağlı konteynerlerde `eth0`/`eth1` sırası garanti değildir (ör. `proxy` üzerinde `eth0=backend`, `eth1=users` gözlendi); `tc netem` arayüzü daima IP adresinden belirlenmelidir.
- `NET_ADMIN` yetkisi **yalnız** `client1`, `sensor1` ve `sensor2`'ye verilir.

## 3. Sabitlenmiş İmaj Sürümleri (`latest` yok)
| Bileşen | İmaj | Not |
|---|---|---|
| `proxy` | `caddy:2.8.4@sha256:226d1f059b75399fe19182893c7184591c07b97afc8dfcf44eeb80c9a77a530f` | Digest sabitlendi; `sysctls: [net.ipv4.ip_forward=0]` |
| `app1`, `app2` taban | `python:3.12.7-slim-bookworm@sha256:60d9996b6a8a3689d36db740b49f4327be3be09a21122bd02fb8895abb38b50d` | `kampus-app:1.0` olarak derlenir |
| `client1`, `client2` taban | `alpine:3.20.3@sha256:1e42bbe2508154c9126d48c2b8a75420c3544343bf86fd041fb7527e017a4b4a` | `kampus-client:1.0` olarak derlenir |
| `broker` | `eclipse-mosquitto:2.0.22@sha256:81a6193ae693942a3231cd3ac52875b02b7e3a19da671b2fb4b55cc874c5b279` | Digest sabitlendi; `sysctls: [net.ipv4.ip_forward=0]`; uid 1883 ile çalışır |
| `sensor1`, `sensor2`, `collector` taban | `app` ile aynı `python:3.12.7-slim-bookworm` digest'i | `paho-mqtt==2.1.0`; `kampus-sensor:1.0` ve `kampus-collector:1.0` olarak derlenir |

## 4. Kullanım Senaryosu ve Hipotezler (3. ve 5. Kişi Onaylayacak)
- **Kullanım senaryosu (G9):** Kampüs serasının sıcaklık izlemesi. `sensor1` güneş alan bölme (ort. 26 °C, genlik 4 °C, σ 0,30), `sensor2` gölge bölme (ort. 21 °C, genlik 1,5 °C, σ 0,10, 10 sn gecikmeli). Ayrıntı: [iot-mqtt.md](iot-mqtt.md) *(3. kişinin önerisi; ekip onayı bekleniyor)*
- **Hipotez 1 (H1):** *(5. kişi testlerden önce dolduracak)*
- **Hipotez 2 (H2):** *(5. kişi testlerden önce dolduracak)*
- **HTTP/1.1 keep-alive seçimi:** *(2. ve 5. kişi tüm profillerde sabit olarak yazacak)*

### MQTT sözleşmesi (3. Kişi)
- Collector sürekli abonedir (QoS 1) ve her deney kimliğini ayrı dosyaya yazar: `results/raw/mqtt_<deney>.csv`. Koşu başına yeniden başlatılmaz.
- Deney koşusu: `scripts/mqtt/run_sensors.sh <deney_id> <qos> <count> <profil> <tekrar>`; netem kuralı korunur.
- `sent_at`, `received_at` ve `latency_ms` milisaniyedir ve ondalıklıdır; analizde `float` okunmalıdır.
- Konu öneki `GROUP_ID`'den türetilir (`campus/<GROUP_ID>/...`); `.env.example` içindeki `MQTT_TOPIC_PREFIX` bu yüzden kaldırıldı.

## 5. Git ve Branch Kuralları
- **Depo uyarısı:** Depo şu an `public` durumdadır; `.env`, parola, `*.key` ve `passwd` dosyaları **asla** commit edilmez.
- `compose.yaml` dosyasının tek sahibi 1. kişidir.
- Herkes kendi branch'inde çalışır (ör. `p1/altyapi-ve-yalitim`); `main` dalına PR ile birleştirilir.
- Windows/Linux satır sonu uyumsuzluklarını önlemek için `.gitattributes` ile betik ve yapılandırma dosyaları `LF` olarak zorlanır.
