#!/usr/bin/env bash
# Caddy yerel CA'sının YALNIZ kök SERTİFİKASINI (root.crt) istemcilerin gördüğü klasöre kopyalar.
# CA özel anahtarı (root.key) ASLA kopyalanmaz.
set -euo pipefail
cd "$(dirname "$0")/../.."
DEST=config/certs
SRC=/data/caddy/pki/authorities/local/root.crt
for i in $(seq 1 30); do
  if docker compose exec -T proxy test -f "$SRC"; then break; fi
  echo "Caddy kök sertifikayı henüz üretmedi, bekleniyor ($i/30)..."; sleep 1
done
docker compose cp "proxy:$SRC" "$DEST/root.crt"
chmod 644 "$DEST/root.crt"
echo "--- root.crt bilgisi ---"
openssl x509 -in "$DEST/root.crt" -noout -subject -issuer -dates -fingerprint -sha256
if ls "$DEST" | grep -qi '\.key$'; then echo "HATA: $DEST içinde .key var!"; exit 1; fi
echo "Tamam: $DEST yalnız şunları içeriyor:"; ls -l "$DEST"
