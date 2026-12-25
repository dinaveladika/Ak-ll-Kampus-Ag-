#!/usr/bin/env bash
# Görev 2 kanıt toplama ve ağ yalıtımı doğrulama betiği
# Çıktılar:
#   evidence/logs/network-inspect.json
#   evidence/logs/ip-<servis>.txt
#   evidence/logs/deny-tests.txt
set -uo pipefail

cd "$(dirname "$0")/../.."
mkdir -p evidence/logs

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi

PROJECT="${COMPOSE_PROJECT_NAME:-kampus-g01}"
PORTAL="${PORTAL_HOST:-portal.g01.test}"
APP1_IP="${IP_APP1:-10.77.30.11}"
APP2_IP="${IP_APP2:-10.77.30.12}"

USERS_NET="${PROJECT}_users"
DEVICES_NET="${PROJECT}_devices"
BACKEND_NET="${PROJECT}_backend"
SUBNET_DEVICES="${SUBNET_DEVICES:-10.77.20.0/24}"
TEMP_DEVICES_NET=0

cleanup() {
  if [ "$TEMP_DEVICES_NET" -eq 1 ]; then
    docker network rm "$DEVICES_NET" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT

if ! docker network inspect "$DEVICES_NET" >/dev/null 2>&1; then
  echo "Not: $DEVICES_NET henüz 3. kişi servisi olmadığı için Compose tarafından oluşturulmamış; negatif test için geçici olarak oluşturuluyor."
  docker network create --driver bridge --subnet "$SUBNET_DEVICES" --gateway 10.77.20.1 "$DEVICES_NET" >/dev/null
  TEMP_DEVICES_NET=1
fi

echo "=== 1/3 docker network inspect -> evidence/logs/network-inspect.json ==="
docker network inspect "$USERS_NET" "$DEVICES_NET" "$BACKEND_NET" > evidence/logs/network-inspect.json

echo "=== 2/3 Her çalışan serviste ip addr / ip route / ip_forward ==="
SERVICES=$(docker compose ps --services --status running)
for svc in $SERVICES; do
  OUT="evidence/logs/ip-${svc}.txt"
  CID=$(docker compose ps -q "$svc")
  {
    echo "### Servis: $svc ($(date -Is)) ###"
    if docker compose exec -T "$svc" sh -c 'command -v ip >/dev/null 2>&1'; then
      echo "--- ip addr ---"
      docker compose exec -T "$svc" ip addr 2>&1
      echo "--- ip route ---"
      docker compose exec -T "$svc" ip route 2>&1
    else
      echo "(imajda 'ip' yok; kampus-client:1.0 aynı ağ ad alanına bağlanarak okundu)"
      echo "--- ip addr ---"
      docker run --rm --network "container:$CID" kampus-client:1.0 ip addr 2>&1
      echo "--- ip route ---"
      docker run --rm --network "container:$CID" kampus-client:1.0 ip route 2>&1
    fi
    echo "--- net.ipv4.ip_forward ---"
    docker compose exec -T "$svc" cat /proc/sys/net/ipv4/ip_forward 2>&1
    echo "--- CapEff (yetkiler) ---"
    docker compose exec -T "$svc" grep CapEff /proc/self/status 2>&1
  } > "$OUT"
  echo "  kaydedildi: $OUT"
done

echo "=== 3/3 Doğrudan erişim yasağı testleri -> evidence/logs/deny-tests.txt ==="
{
  echo "##### Görev 2 - Ağ Yalıtımı ve Yasak Erişim Testleri ($(date -Is)) #####"
  echo
  echo "### A) Ağların internal bayrakları ve alt ağları"
  docker network inspect -f '{{.Name}} | internal={{.Internal}} | subnets={{range .IPAM.Config}}{{.Subnet}} (gw={{.Gateway}}){{end}}' \
    "$USERS_NET" "$DEVICES_NET" "$BACKEND_NET"

  echo
  echo "### B) Konteyner ağ üyelikleri ve host port eşlemeleri (app/broker port açmamalı)"
  for svc in $SERVICES; do
    CID=$(docker compose ps -q "$svc")
    echo "--- $svc ---"
    docker inspect -f '  ağlar: {{range $k,$v := .NetworkSettings.Networks}}{{$k}}={{$v.IPAddress}} {{end}}' "$CID"
    docker inspect -f '  ports: {{json .HostConfig.PortBindings}}' "$CID"
  done

  echo
  echo "### C) Hedefin ayakta olduğunun kanıtı (proxy üzerinden HTTPS)"
  if docker compose exec -T client1 test -f /certs/root.crt; then
    docker compose exec -T client1 curl -sS --max-time 3 --http1.1 --cacert /certs/root.crt -i "https://${PORTAL}/health"
    echo
  else
    echo "UYARI: config/certs/root.crt yok. Önce ./scripts/security/export_root_ca.sh çalıştırın."
  fi
  docker compose ps app1 app2

  echo
  echo "### D) Negatif Test 1: client1 (users) -> app1 (${APP1_IP}:8080) ve app2 (${APP2_IP}:8080)"
  echo "Beklenen: bağlantı BAŞARISIZ (timeout / unreachable)"
  echo "--- client1 -> ${APP1_IP}:8080 ---"
  docker compose exec -T client1 curl -v --connect-timeout 3 --max-time 4 "http://${APP1_IP}:8080/health" 2>&1 || echo "DOĞRULANDI: erişim engellendi (çıkış kodu: $?)"
  echo "--- client1 -> ${APP2_IP}:8080 ---"
  docker compose exec -T client1 curl -v --connect-timeout 3 --max-time 4 "http://${APP2_IP}:8080/health" 2>&1 || echo "DOĞRULANDI: erişim engellendi (çıkış kodu: $?)"

  echo
  echo "### E) Negatif Test 2: devices ağı (sensor1 varsa onunla, yoksa geçici probe ile) -> app1/app2"
  echo "Beklenen: bağlantı BAŞARISIZ (timeout / unreachable)"
  if docker compose ps -q sensor1 >/dev/null 2>&1 && [ -n "$(docker compose ps -q sensor1)" ]; then
    echo "(sensor1 konteynerinden test ediliyor)"
    docker compose exec -T sensor1 sh -c "curl -v --connect-timeout 3 --max-time 4 http://${APP1_IP}:8080/health 2>&1 || echo \"DOĞRULANDI: erişim engellendi (çıkış kodu: \$?)\""
    docker compose exec -T sensor1 sh -c "curl -v --connect-timeout 3 --max-time 4 http://${APP2_IP}:8080/health 2>&1 || echo \"DOĞRULANDI: erişim engellendi (çıkış kodu: \$?)\""
  else
    echo "(sensor1 henüz entegre değil; devices ağında geçici probe konteyneri kullanılıyor)"
    docker run --rm --network "$DEVICES_NET" --ip 10.77.20.99 kampus-client:1.0 \
      sh -c "echo '--- devices-probe -> ${APP1_IP}:8080 ---'; curl -v --connect-timeout 3 --max-time 4 http://${APP1_IP}:8080/health 2>&1 || echo \"DOĞRULANDI: erişim engellendi (çıkış kodu: \$?)\"; echo '--- devices-probe -> ${APP2_IP}:8080 ---'; curl -v --connect-timeout 3 --max-time 4 http://${APP2_IP}:8080/health 2>&1 || echo \"DOĞRULANDI: erişim engellendi (çıkış kodu: \$?)\""
  fi

  echo
  echo "### F) proxy ve broker yönlendirici mi? (net.ipv4.ip_forward = 0 olmalı)"
  echo -n "proxy ip_forward: "
  docker compose exec -T proxy cat /proc/sys/net/ipv4/ip_forward
  if docker compose ps -q broker >/dev/null 2>&1 && [ -n "$(docker compose ps -q broker)" ]; then
    echo -n "broker ip_forward: "
    docker compose exec -T broker cat /proc/sys/net/ipv4/ip_forward
  else
    echo "broker: henüz entegre edilmedi (3. kişi PR sonrası yeniden çalıştırılacak)"
  fi
} 2>&1 | tee evidence/logs/deny-tests.txt

echo "Tamam: G2 kanıtları evidence/logs/ altına kaydedildi."
