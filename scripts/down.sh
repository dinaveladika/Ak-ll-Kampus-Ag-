#!/usr/bin/env bash
# Akıllı Kampüs Ağı (g01) - Servisleri durdurma ve ağları kaldırma (Görev 1)
set -euo pipefail

cd "$(dirname "$0")/.."

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi

echo "=== Servisler durduruluyor (volume verileri korunur) ==="
docker compose down
echo "Tamam. Volume dahil tam temizlik için: ./scripts/clean.sh"
