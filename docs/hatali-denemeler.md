# Hatalı Denemeler ve Düzeltmeler

Proje raporunun zorunlu **"9. Hatalı deneme, düzeltme ve sınırlılıklar"** bölümü için geliştirme sırasında karşılaşılan gerçek sorunlar ve çözümleri buraya kaydedilir.

| Tarih | Sorumlu | Sorun / Belirti | Kök Neden | Düzeltme |
|---|---|---|---|---|
| 2026-12-24 | 1. Kişi | `p2/` içindeki shell betiklerinin Windows checkout sonrası CRLF (`\r\n`) satır sonuyla gelme riski | Git varsayılan `autocrlf` davranışı; Linux bash betikleri `\r` nedeniyle hata verebilir | Depo köküne `.gitattributes` eklenerek `*.sh`, `*.py`, `*.yaml`, `Dockerfile`, `Caddyfile` için `eol=lf` zorlandı |
| 2026-12-24 | 1. Kişi | `p2/evidence/logs/https.txt` içinde grup adının `portal.g01.test` olarak kalması | İlk denemede örnek grup numarası kullanılması | `docs/kararlar.md` ve `.env.example` içinde gerçek grup numarası `g13` (`portal.g13.test`) sabitlendi |
