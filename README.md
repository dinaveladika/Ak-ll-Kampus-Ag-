[README(1).md](https://github.com/user-attachments/files/36611848/README.1.md)
# Ak-ll-Kampus-Ag-# Akıllı Kampüs Ağı: Web, HTTPS ve Kesinti Deneyi

Bilgisayar Ağları dersi (2026-2027) projesinin **Görev 4** (HTTPS ve iki web örneği) ve **Görev 8** (kesinti ve otomatik hizmet devamı) bölümleri. Tek Linux makinesinde Docker Compose ile çalışır.

## Özellikler

- İki web uygulaması örneği (`app1`, `app2`); `/` örnek kimliğini, `/health` 200 döndürür
- Caddy ile yerel CA kullanan HTTPS ve `round_robin` yük dağıtımı
- Aktif sağlık kontrolü ile otomatik hizmet devamı
- Tekrarlanabilir kesinti deneyi (30. sn durdur, 60. sn başlat, 90. sn bitir, 3 tekrar)

## Mimari

| Ağ | Alt ağ | Üyeler |
|---|---|---|
| users | 10.77.10.0/24 | client1, proxy |
| backend (`internal: true`) | 10.77.30.0/24 | proxy, app1, app2 |

İstemci uygulamalara yalnız proxy üzerinden (HTTPS, 443) ulaşır. İstemci ile proxy arası TLS ile korunur; proxy ile uygulamalar arası trafik düz HTTP'dir.

## Gereksinimler

Linux (veya Linux sanal makinesi), Docker Engine, Docker Compose v2, python3, openssl, curl.

## Kurulum ve çalıştırma

```bash
cp .env.example .env            # PORTAL_HOST değerine kendi grup numaranızı yazın
set -a; source .env; set +a
export COMPOSE_FILE=compose.person2.yaml

docker compose build
docker compose up -d
docker compose ps

scripts/security/export_root_ca.sh
docker compose exec client1 curl -sS --http1.1 --cacert /certs/root.crt https://$PORTAL_HOST/
```

Komutu tekrarladıkça yanıt `app1` ve `app2` arasında dönüşümlü gelir.

## Testler

**HTTPS kanıtı** (çıktı: `evidence/logs/https.txt`):

```bash
scripts/security/https_check.sh
```

**Kesinti deneyi** (3 tekrar × 90 sn, yaklaşık 5-6 dakika):

```bash
EXP=outage-final scripts/failure/run_outage.sh
```

Kısa deneme için: `REPEATS=1 DURATION=30 STOP_AT=10 START_AT=20 EXP=deneme scripts/failure/run_outage.sh`

## Çıktılar

| Dosya | İçerik |
|---|---|
| `results/raw/outage_<deney>_r1..r3.csv` | Saniyelik istek sonuçları |
| `evidence/logs/outage_events_*.csv` | Durdurma ve başlatma zamanları |
| `evidence/logs/caddy.log` | Proxy logu |
| `evidence/logs/https.txt` | HTTPS doğrulama kanıtı |

## Proje yapısı

```
├── compose.person2.yaml
├── .env.example
├── src/app/              # web uygulaması
├── config/caddy/         # Caddyfile
├── scripts/security/     # root.crt aktarımı, HTTPS kanıtı
├── scripts/failure/      # kesinti deneyi
├── results/raw/
├── evidence/logs/
└── docs/
```

## Durdurma ve temizleme

```bash
docker compose down        # servisleri durdurur
docker compose down -v     # Caddy verisini de siler (yeni CA üretilir, export_root_ca.sh tekrar çalıştırılmalı)
```

## Güvenlik

- `.env` ve özel anahtarlar Git'e eklenmez.
- İstemciye yalnız CA kök sertifikası (`root.crt`) verilir; özel anahtar verilmez.
- Doğrulama `curl --cacert` ile yapılır, `curl -k` kullanılmaz.

## Yapay zekâ kullanımı

Kodun bir kısmı Claude (Anthropic) yardımıyla hazırlanmış, ekip üyesi tarafından çalıştırılıp test edilmiştir. Ayrıntılar `docs/ai-kullanimi.md` dosyasındadır.
