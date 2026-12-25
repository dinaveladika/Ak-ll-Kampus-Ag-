# Hatalı Denemeler ve Düzeltmeler

Proje raporunun zorunlu **"9. Hatalı deneme, düzeltme ve sınırlılıklar"** bölümü için geliştirme sırasında karşılaşılan gerçek sorunlar ve çözümleri buraya kaydedilir.

| Tarih | Sorumlu | Sorun / Belirti | Kök Neden | Düzeltme |
|---|---|---|---|---|
| 2026-12-24 | 1. Kişi | `p2/` içindeki shell betiklerinin Windows checkout sonrası CRLF (`\r\n`) satır sonuyla gelme riski | Git varsayılan `autocrlf` davranışı; Linux bash betikleri `\r` nedeniyle hata verebilir | Depo köküne `.gitattributes` eklenerek `*.sh`, `*.py`, `*.yaml`, `Dockerfile`, `Caddyfile` için `eol=lf` zorlandı |
| 2026-12-24 | 1. Kişi | `p2/` ile grup numarası uyuşmazlığı riski (`g01` vs farklı grup no) | İlk entegrasyonda modüller arasında tutarlılık ihtiyacı | Tüm ana yapılandırma geçici olarak 2. kişiyle uyumlu `g01` (`portal.g01.test`) olarak hizalandı; finalde ekip tek seferde güncelleyebilir |
| 2026-12-25 | 1. Kişi | `deny_tests.sh` kontrolünde `proxy` içinde `net.ipv4.ip_forward = 1` çıkması | Docker Engine 29.x, konteyner ağ ad alanında ana makinenin `ip_forward=1` değerini miras alabiliyor | `compose.yaml` içinde `proxy` servisine (ve 3. kişinin `broker` şablonuna) açıkça `sysctls: ["net.ipv4.ip_forward=0"]` eklendi ve yeniden doğrulandı |
| 2026-12-25 | 1. Kişi | VirtualBox VM kurulum sonrası uyku/askı dönüşü konsolun donması (`Guest seems to be unresponsive`) | Windows uyku/askı geçişinde VirtualBox + Hyper-V NEM modunda sanal makine saat/kesme durması | VM temiz kapatılıp kurulum ISO'su çıkarılarak diskten yeniden başlatıldı ve OpenSSH üzerinden sorunsuz erişim sağlandı |
| 2026-12-25 | 3. Kişi | `up.sh`, `./.env: line 3: $'\r': command not found` hatasıyla durdu | `.env.example` `.gitattributes` kurallarında yoktu; Windows'ta CRLF ile indi ve `.env`'e öyle kopyalandı | `.gitattributes` dosyasına `.env.example` ve `*.template` için `eol=lf` eklendi; temiz kurulum yeniden denendi ve servisler açıldı |
