#!/usr/bin/env bash
# Görev 1 kanıt toplama betiği
# Çıktılar:
#   evidence/logs/versions.txt
#   evidence/logs/compose-config.txt
#   evidence/logs/compose-ps.txt
set -euo pipefail

cd "$(dirname "$0")/../.."
mkdir -p evidence/logs

if [ -f .env ]; then
  set -a
  # shellcheck disable=SC1091
  . ./.env
  set +a
fi

{
  echo "##### Görev 1 - Ortam ve Sürümler ($(date -Is)) #####"
  echo
  echo "### Sistem / Çekirdek"
  uname -a
  if [ -f /etc/os-release ]; then
    cat /etc/os-release
  fi
  echo
  echo "### Docker & Compose"
  docker --version
  docker compose version
  docker info --format 'ServerVersion={{.ServerVersion}} Kernel={{.KernelVersion}} OS={{.OperatingSystem}} CPUs={{.NCPU}} MemBytes={{.MemTotal}}'
  echo
  echo "### İmajlar ve Digest Değerleri"
  docker images --digests --format 'table {{.Repository}}\t{{.Tag}}\t{{.Digest}}\t{{.ID}}\t{{.Size}}'
  echo
  echo "### Çalışan Konteyner Araç Sürümleri"
  if docker compose ps -q proxy >/dev/null 2>&1 && [ -n "$(docker compose ps -q proxy)" ]; then
    echo -n "caddy: "
    docker compose exec -T proxy caddy version
  fi
  if docker compose ps -q app1 >/dev/null 2>&1 && [ -n "$(docker compose ps -q app1)" ]; then
    echo -n "app1 python: "
    docker compose exec -T app1 python --version
  fi
  if docker compose ps -q client1 >/dev/null 2>&1 && [ -n "$(docker compose ps -q client1)" ]; then
    echo -n "client1 curl: "
    docker compose exec -T client1 curl --version | sed -n '1p'
    echo -n "client1 dig: "
    docker compose exec -T client1 dig -v 2>&1 | sed -n '1p'
    echo -n "client1 tc: "
    docker compose exec -T client1 tc -V
    echo -n "client1 tcpdump: "
    docker compose exec -T client1 tcpdump --version 2>&1 | sed -n '1p'
  fi
  if docker compose ps -q broker >/dev/null 2>&1 && [ -n "$(docker compose ps -q broker)" ]; then
    echo -n "broker mosquitto: "
    docker compose exec -T broker sh -c 'mosquitto -h 2>&1 | head -n 1' || true
  fi
  if docker compose ps -q sensor1 >/dev/null 2>&1 && [ -n "$(docker compose ps -q sensor1)" ]; then
    echo -n "sensor1 python / paho-mqtt: "
    docker compose exec -T sensor1 python -c "import sys, paho.mqtt; print(sys.version.split()[0], 'paho-mqtt', paho.mqtt.__version__)"
    echo -n "sensor1 tc: "
    docker compose exec -T sensor1 tc -V
  fi
  if docker compose ps -q collector >/dev/null 2>&1 && [ -n "$(docker compose ps -q collector)" ]; then
    echo -n "collector python / paho-mqtt: "
    docker compose exec -T collector python -c "import sys, paho.mqtt; print(sys.version.split()[0], 'paho-mqtt', paho.mqtt.__version__)"
  fi
} | tee evidence/logs/versions.txt

echo "=== compose-config.txt oluşturuluyor ==="
docker compose config | tee evidence/logs/compose-config.txt >/dev/null

echo "=== compose-ps.txt oluşturuluyor ==="
docker compose ps -a | tee evidence/logs/compose-ps.txt

echo "Tamam: G1 kanıtları evidence/logs/ altına kaydedildi."
