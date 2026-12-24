#!/usr/bin/env bash
# Akıllı Kampüs Ağı (g01) - Tam temizlik (konteyner, ağ ve volume verileri) (Görev 1)
set -euo pipefail

cd "$(dirname "$0")/.."

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi

FORCE=0
if [ "${1:-}" = "--yes" ] || [ "${1:-}" = "-y" ]; then
  FORCE=1
fi

if [ "$FORCE" -ne 1 ]; then
  read -r -p "UYARI: Volume verileri (Caddy yerel CA dahil) silinecek. Devam edilsin mi? [e/H] " ans
  case "$ans" in
    e|E|y|Y) ;;
    *) echo "İptal edildi."; exit 0 ;;
  esac
fi

echo "=== Konteynerler, ağlar ve volume verileri siliniyor ==="
docker compose down -v --remove-orphans

if [ -f config/certs/root.crt ]; then
  rm -f config/certs/root.crt
  echo "Eski config/certs/root.crt silindi (sonraki up.sh sonrası yeniden dışa aktarılmalı)."
fi

echo "Temizlik tamamlandı."
