#!/usr/bin/env bash
# MQTT için yerel CA, broker sertifikası, test kullanıcıları ve ACL üretir (3. Kişi, Görev 5).
# up.sh tarafından otomatik çağrılır. Tekrar çalıştırmak güvenlidir.
#   ./scripts/security/setup_mqtt.sh            eksik olanı üretir
#   ./scripts/security/setup_mqtt.sh --force    sertifikaları da yeniden üretir
#
# Üretilenler (hiçbiri Git'e girmez):
#   .env                            CHANGE_ME parolaları rastgele değerlerle değiştirilir
#   config/certs/mqtt-ca.crt        istemcilere verilen CA SERTİFİKASI (gizli değildir)
#   secrets/mqtt/broker/            server.crt, server.key, passwd (hash'li), acl
# CA ÖZEL ANAHTARI yalnız imzalama sırasında geçici klasörde bulunur, sonra silinir.
set -euo pipefail
cd "$(dirname "$0")/../.."

[ -f .env ] || { echo "HATA: önce 'cp .env.example .env' çalıştırın."; exit 1; }
BROKER_DIR=secrets/mqtt/broker
CA_CRT=config/certs/mqtt-ca.crt
IMAGE=$(sed -n 's/^ *image: *\(eclipse-mosquitto:[^ ]*\).*/\1/p' compose.yaml)

env_get() { sed -n "s/^$1=//p" .env | tail -n 1 | tr -d '\r'; }
env_set() {
  if grep -q "^$1=" .env; then sed -i "s|^$1=.*|$1=$2|" .env; else echo "$1=$2" >> .env; fi
}

# 1) Parolalar: örnek değer duruyorsa bu makineye özel rastgele parola üret
chmod 600 .env
for v in MQTT_SENSOR1_PASS MQTT_SENSOR2_PASS MQTT_COLLECTOR_PASS; do
  case "$(env_get $v)" in
    ""|CHANGE_ME*) env_set "$v" "$(openssl rand -hex 16)"; echo "$v: rastgele üretildi (.env)" ;;
  esac
done
# collector, results/ klasörüne bu kullanıcının kimliğiyle yazar
[ -n "$(env_get HOST_UID)" ] || env_set HOST_UID "$(id -u)"
[ -n "$(env_get HOST_GID)" ] || env_set HOST_GID "$(id -g)"

GROUP=$(env_get GROUP_ID); GROUP=${GROUP:-g01}
HOST=$(env_get MQTT_BROKER_HOST); HOST=${HOST:-broker}
S1=$(env_get MQTT_SENSOR1_USER); S1=${S1:-sensor1}
S2=$(env_get MQTT_SENSOR2_USER); S2=${S2:-sensor2}
COL=$(env_get MQTT_COLLECTOR_USER); COL=${COL:-collector}

mkdir -p "$BROKER_DIR"
chmod 700 secrets   # dosyalara ana makinede yalnız klasör sahibi ulaşabilir

# 2) CA ve broker sertifikası (sertifikadaki ad = istemcinin bağlandığı servis adı)
NEW_CERT=0
if [ "${1:-}" = "--force" ] || [ ! -f "$CA_CRT" ] || [ ! -f "$BROKER_DIR/server.key" ] ||
   ! openssl verify -CAfile "$CA_CRT" -verify_hostname "$HOST" "$BROKER_DIR/server.crt" >/dev/null 2>&1; then
  NEW_CERT=1
  TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
  printf '%s\n' '[req]' 'distinguished_name=dn' 'x509_extensions=v3' 'prompt=no' \
    '[dn]' 'CN=Kampus MQTT Yerel CA' \
    '[v3]' 'basicConstraints=critical,CA:TRUE' 'keyUsage=critical,keyCertSign,cRLSign' \
    'subjectKeyIdentifier=hash' > "$TMP/ca.cnf"
  printf '%s\n' '[req]' 'distinguished_name=dn' 'prompt=no' '[dn]' "CN=$HOST" > "$TMP/server.cnf"
  printf '%s\n' "subjectAltName=DNS:$HOST" 'basicConstraints=critical,CA:FALSE' \
    'keyUsage=critical,digitalSignature' 'extendedKeyUsage=serverAuth' \
    'authorityKeyIdentifier=keyid' > "$TMP/server.ext"
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 365 \
    -config "$TMP/ca.cnf" -keyout "$TMP/ca.key" -out "$TMP/ca.crt" 2>/dev/null
  openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes \
    -config "$TMP/server.cnf" -keyout "$TMP/server.key" -out "$TMP/server.csr" 2>/dev/null
  openssl x509 -req -in "$TMP/server.csr" -CA "$TMP/ca.crt" -CAkey "$TMP/ca.key" -CAcreateserial \
    -days 365 -extfile "$TMP/server.ext" -out "$TMP/server.crt" 2>/dev/null
  rm -f "$BROKER_DIR/server.key" "$BROKER_DIR/server.crt"
  cp "$TMP/server.key" "$TMP/server.crt" "$BROKER_DIR/"
  # Yerine yazılır (silinmez): çalışan konteynerlere bağlı dosya aynı kalsın
  cat "$TMP/ca.crt" > "$CA_CRT"; chmod 644 "$CA_CRT"
  echo "Sertifikalar üretildi (sunucu adı: $HOST); CA özel anahtarı silindi."
fi

# 3) ACL (şablondan)
rm -f "$BROKER_DIR/acl"
sed -e "s|@GROUP@|$GROUP|g" -e "s|@SENSOR1_USER@|$S1|g" -e "s|@SENSOR2_USER@|$S2|g" \
    -e "s|@COLLECTOR_USER@|$COL|g" config/mosquitto/acl.template > "$BROKER_DIR/acl"

# 4) Kullanıcılar: parolalar stdin'den verilir, diske yalnız hash'leri yazılır.
#    Dosyalar broker'ın kullanıcısına (uid 1883) ve yalnız ona okunur yapılır.
printf '%s:%s\n' "$S1" "$(env_get MQTT_SENSOR1_PASS)" "$S2" "$(env_get MQTT_SENSOR2_PASS)" \
                 "$COL" "$(env_get MQTT_COLLECTOR_PASS)" |
docker run --rm -i --network none --entrypoint sh -v "$PWD/$BROKER_DIR:/out" "$IMAGE" -c '
  set -e; umask 077
  cat > /tmp/passwd; mosquitto_passwd -U /tmp/passwd; cat /tmp/passwd > /out/passwd
  cd /out; chown 1883:1883 passwd acl server.key server.crt
  chmod 600 passwd acl server.key; chmod 644 server.crt'

# 5) Broker zaten çalışıyorsa yeni dosyaları okusun
if [ -n "$(docker compose ps -q broker 2>/dev/null)" ]; then
  if [ "$NEW_CERT" -eq 1 ]; then docker compose restart broker; else docker compose --progress quiet kill -s HUP broker; fi
fi
echo "OK: MQTT sertifika, kullanıcı ve ACL dosyaları hazır."
