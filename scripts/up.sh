#!/usr/bin/env bash
# Akıllı Kampüs Ağı (g01) - Tek komutla kurulum ve başlatma (Görev 1)
# Not: İlk imaj indirme ve paket kurulumu internet bağlantısı gerektirebilir.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f .env ]; then
  echo "HATA: .env dosyası bulunamadı. Önce şunu çalıştırın:"
  echo "  cp .env.example .env"
  exit 1
fi

# 3. Kişi (G5): MQTT sertifika/kullanıcı/ACL dosyaları. .env'e rastgele parola yazabildiği
# için .env yüklenmeden ÖNCE çalışmalıdır.
bash scripts/security/setup_mqtt.sh

set -a
# shellcheck disable=SC1091
. ./.env
set +a

echo "=== 1/4 Compose yapılandırması doğrulanıyor ==="
docker compose config --quiet
echo "OK: compose.yaml geçerli."

echo "=== 2/4 İmajlar derleniyor ve servisler başlatılıyor ==="
docker compose build
docker compose up -d

echo "=== 3/4 Servis sağlık durumları bekleniyor ==="
for i in $(seq 1 30); do
  APP1_HEALTH=$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q app1)" 2>/dev/null || echo "starting")
  APP2_HEALTH=$(docker inspect -f '{{.State.Health.Status}}' "$(docker compose ps -q app2)" 2>/dev/null || echo "starting")
  if [ "$APP1_HEALTH" = "healthy" ] && [ "$APP2_HEALTH" = "healthy" ]; then
    break
  fi
  sleep 1
done

echo "=== 4/4 Çalışan servisler ==="
docker compose ps

echo
echo "Sonraki adım (ilk kurulum veya clean sonrası): Caddy kök sertifikasını dışa aktar:"
echo "  ./scripts/security/export_root_ca.sh"
