#!/usr/bin/env bash
# Görev 8 - app1 kesinti deneyi. Ana makinede (Linux VM) proje kökünden çalıştırılır.
# Kullanım:  scripts/failure/run_outage.sh            (3 tekrar, 90 sn)
#            REPEATS=1 scripts/failure/run_outage.sh  (kısa deneme)
# Tek başına test için:  export COMPOSE_FILE=compose.person2.yaml
set -euo pipefail
cd "$(dirname "$0")/../.."
[ -f .env ] && set -a && . ./.env && set +a
: "${PORTAL_HOST:?PORTAL_HOST .env içinde tanımlı olmalı}"

CLIENT="${CLIENT:-client1}"
REPEATS="${REPEATS:-3}"
DURATION="${DURATION:-90}"
STOP_AT="${STOP_AT:-30}"
START_AT="${START_AT:-60}"
EXP="${EXP:-outage-$(date +%Y%m%d-%H%M%S)}"
RAW=results/raw; LOGS=evidence/logs
mkdir -p "$RAW" "$LOGS"

now_ms() { date +%s%3N; }
sleep_until() {   # $1 = epoch saniye
  local diff=$(( $1 * 1000000000 - $(date +%s%N) ))
  if [ "$diff" -gt 0 ]; then sleep "$(awk -v d="$diff" 'BEGIN{printf "%.3f", d/1e9}')"; fi
}

echo "== Ön kontrol: iki örnek de yanıt veriyor mu? =="
docker compose up -d app1 app2 proxy >/dev/null
sleep 3
docker compose exec -T "$CLIENT" sh -c '
  for i in $(seq 1 10); do curl -s --http1.1 --cacert /certs/root.crt -o /dev/null -D - https://'"$PORTAL_HOST"'/ | tr -d "\r" | grep -i "^x-instance-id"; sleep 0.3; done' \
  | sort | uniq -c
echo

for r in $(seq 1 "$REPEATS"); do
  echo "=== Tekrar $r/$REPEATS ($EXP) ==="
  docker compose up -d app1 >/dev/null     # app1 açık olsun
  sleep 6                                   # Caddy aktif kontrolü app1'i sağlıklı görsün

  T0=$(( $(date +%s) + 3 ))
  SINCE=$(date -u -d "@$((T0-5))" +%Y-%m-%dT%H:%M:%SZ)
  RAWF="$RAW/outage_raw_${EXP}_r${r}.csv"
  EVF="$LOGS/outage_events_${EXP}_r${r}.csv"
  echo "event,ts_cmd_ms,ts_done_ms" > "$EVF"

  docker compose exec -T "$CLIENT" python3 /scripts/outage_client.py \
      --exp "$EXP" --repeat "$r" --start-epoch "$T0" --duration "$DURATION" \
      --host "$PORTAL_HOST" --cacert /certs/root.crt --timeout 1 > "$RAWF" &
  CPID=$!

  sleep_until $((T0 + STOP_AT))
  a=$(now_ms); docker compose stop -t 2 app1 >/dev/null; b=$(now_ms)
  echo "app1_stop,$a,$b" >> "$EVF";  echo "  [t=$STOP_AT] app1 durduruldu"

  sleep_until $((T0 + START_AT))
  a=$(now_ms); docker compose start app1 >/dev/null; b=$(now_ms)
  echo "app1_start,$a,$b" >> "$EVF"; echo "  [t=$START_AT] app1 başlatıldı"

  wait "$CPID"
  docker compose logs --no-color --timestamps --since "$SINCE" proxy > "$LOGS/caddy_${EXP}_r${r}.log" 2>&1 || true
  python3 scripts/failure/merge_events.py "$RAWF" "$EVF" "$RAW/outage_${EXP}_r${r}.csv"
done

cat "$LOGS"/caddy_"${EXP}"_r*.log > "$LOGS/caddy.log"
docker compose up -d app1 >/dev/null
echo
echo "Bitti. Ham veri : $RAW/outage_${EXP}_r*.csv   (5. kişiye verin)"
echo "Proxy logu      : $LOGS/caddy.log"
echo "Olay zamanları  : $LOGS/outage_events_${EXP}_r*.csv"
