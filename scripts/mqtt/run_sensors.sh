#!/usr/bin/env bash
# Tek bir MQTT koşusu: iki sensör aynı anda COUNT mesaj üretir, collector CSV'ye yazar.
# Kullanım: ./scripts/mqtt/run_sensors.sh <deney_id> [qos] [count] [profil] [tekrar]
# Örnek   : ./scripts/mqtt/run_sensors.sh mqtt-P1-q1-r2 1 120 P1 2
# Çıktı   : results/raw/mqtt_<deney_id>.csv
# Collector sürekli abone olduğundan yayıncılardan önce hazırdır. Konteynerler yeniden
# başlatılmaz; önceden uygulanmış tc netem kuralı korunur.
set -euo pipefail
cd "$(dirname "$0")/../.."

EXP=${1:?deney kimliği gerekli}; QOS=${2:-1}; COUNT=${3:-120}; PROFILE=${4:-P0}; REPEAT=${5:-1}
DRAIN=${DRAIN:-15}   # yayın bittikten sonra gecikmiş mesajlar için bekleme (sn)
CSV="results/raw/mqtt_${EXP}.csv"

[[ "$EXP" =~ ^[A-Za-z0-9._-]{1,64}$ ]] || { echo "HATA: deney kimliğinde yalnız harf, rakam, . _ - olabilir."; exit 1; }
[ ! -e "$CSV" ] || { echo "HATA: $CSV zaten var. Her koşu yeni deney kimliği kullanmalı."; exit 1; }
docker compose exec -T collector test -f /tmp/abone || { echo "HATA: collector abone değil."; exit 1; }

PIDS=()
for s in sensor1 sensor2; do
  docker compose exec -T "$s" python sensor.py --experiment-id "$EXP" --qos "$QOS" \
    --count "$COUNT" --profile "$PROFILE" --repeat "$REPEAT" &
  PIDS+=($!)
done
for p in "${PIDS[@]}"; do wait "$p"; done
echo "Yayın bitti; $DRAIN sn bekleniyor..."
sleep "$DRAIN"

awk -F, -v n="$COUNT" 'NR>1 { rows[$5]++; if (!seen[$5","$6]++) uniq[$5]++ }
  END { for (i=1; i<=2; i++) { s="sensor" i
    printf "%s: üretilen=%d benzersiz=%d yinelenen=%d teslim=%%%.2f\n", s, n, uniq[s], rows[s]-uniq[s], 100*uniq[s]/n } }' "$CSV"
echo "Kaydedildi: $CSV"
