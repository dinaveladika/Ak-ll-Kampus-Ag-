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
| `broker` (3. kişi) | PR ile eklenecek | Eclipse Mosquitto sabit sürüm + `net.ipv4.ip_forward=0` |

## 4. Kullanım Senaryosu ve Hipotezler (3. ve 5. Kişi Onaylayacak)
- **Kullanım senaryosu (G9):** *(3. kişi dolduracak — öneri: sera sıcaklığı)*
- **Hipotez 1 (H1):** *(5. kişi testlerden önce dolduracak)*
- **Hipotez 2 (H2):** *(5. kişi testlerden önce dolduracak)*
- **HTTP/1.1 keep-alive seçimi:** *(2. ve 5. kişi tüm profillerde sabit olarak yazacak)*

## 5. Git ve Branch Kuralları
- **Depo uyarısı:** Depo şu an `public` durumdadır; `.env`, parola, `*.key` ve `passwd` dosyaları **asla** commit edilmez.
- `compose.yaml` dosyasının tek sahibi 1. kişidir.
- Herkes kendi branch'inde çalışır (ör. `p1/altyapi-ve-yalitim`); `main` dalına PR ile birleştirilir.
- Windows/Linux satır sonu uyumsuzluklarını önlemek için `.gitattributes` ile betik ve yapılandırma dosyaları `LF` olarak zorlanır.
