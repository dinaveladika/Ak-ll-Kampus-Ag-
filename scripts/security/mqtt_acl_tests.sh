#!/usr/bin/env bash
# Görev 5 güvenlik testleri: kimlik doğrulama, konu tabanlı ACL, TLS doğrulaması, ağ yalıtımı.
# Çıktılar: evidence/logs/mqtt-acl.txt, evidence/logs/broker.log
# Bütün servisler ayaktayken çalıştırılır; bir test beklenen sonucu vermezse çıkış kodu 1 olur.
set -uo pipefail
cd "$(dirname "$0")/../.."
mkdir -p evidence/logs
if [ -f .env ]; then set -a; . ./.env; set +a; fi

G="${GROUP_ID:-g01}"
T1="campus/$G/sensor1/temperature"
T2="campus/$G/sensor2/temperature"
RUN="test-$(date +%s)"
CSV="results/live/mqtt_${RUN}.csv"
SINCE=$(date -u +%Y-%m-%dT%H:%M:%SZ)
FAIL=0

probe() { local svc=$1; shift; docker compose exec -T "$svc" python - "$@" < scripts/security/mqtt_probe.py 2>&1; }
check() {  # açıklama, beklenen metin, gerçek çıktı
  echo "  sonuç   : $3"
  if [[ "$3" == *"$2"* ]]; then echo "  GEÇTİ   : $1"; else echo "  KALDI   : $1 (beklenen: $2)"; FAIL=1; fi
  echo
}
# value alanı her denemede farklıdır; collector CSV'sinde hangi denemenin ulaştığı buradan anlaşılır
msg() { echo "{\"sensor_id\":\"$1\",\"seq\":1,\"sent_at\":$(date +%s%3N),\"value\":$2,\"experiment_id\":\"$RUN\"}"; }
arrived() { grep -c ",$1,campus" "$CSV" 2>/dev/null || true; }

tests() {
  echo "##### Görev 5 - MQTT Güvenlik Testleri ($(date -Is)) #####"
  echo "Ortam: $(uname -sr) | Broker: $(docker compose exec -T broker mosquitto -h | head -n 1)"
  echo

  echo "### A) KİMLİK DOĞRULAMA"
  echo "[A1] sensor1, doğru parola"
  check "doğru parolayla bağlanıyor" "CONNACK=Success" "$(probe sensor1 connect)"
  echo "[A2] sensor1, yanlış parola"
  check "yanlış parola reddediliyor" "CONNACK=Not authorized" "$(probe sensor1 connect --wrong-password)"
  echo "[A3] Kullanıcı adı ve parola olmadan (anonim)"
  check "anonim bağlantı reddediliyor" "CONNACK=Not authorized" "$(probe sensor1 connect --anonymous)"

  echo "### B) KONU TABANLI YETKİLENDİRME (ACL)"
  echo "[B1] Kontrol: sensor1 -> kendi konusu ($T1), value=901"
  check "izinli konuya yazabiliyor" "PUBACK=Success" "$(probe sensor1 pub "$T1" "$(msg sensor1 901)")"
  echo "[B2] sensor1 -> sensor2'nin konusu ($T2), value=902"
  check "başka sensörün konusuna yazamıyor" "PUBACK=Not authorized" "$(probe sensor1 pub "$T2" "$(msg sensor2 902)")"
  echo "[B3] sensor2 -> sensor1'in konusu ($T1), value=903"
  check "ters yönde de yazamıyor" "PUBACK=Not authorized" "$(probe sensor2 pub "$T1" "$(msg sensor1 903)")"
  echo "[B4] collector -> $T1, value=904"
  check "collector yayın yapamıyor" "PUBACK=Not authorized" "$(probe collector pub "$T1" "$(msg sensor1 904)")"
  echo "[B5] sensor1, sensor2'nin konusunu 4 sn dinliyor (sensor2 bu sırada saniyede bir yayında)"
  check "sensör başka konuyu okuyamıyor" "alınan_mesaj=0" "$(probe sensor1 sub "$T2")"
  echo "[B6] Kontrol: collector aynı konuyu 4 sn dinliyor"
  local r; r=$(probe collector sub "$T2")
  if [[ "$r" =~ alınan_mesaj=[1-9] ]]; then check "collector izinli konuyu okuyor" "alınan_mesaj=" "$r"
  else check "collector izinli konuyu okuyor" "alınan_mesaj>0" "$r"; fi
  echo "[B7] Alıcı tarafı: collector CSV'sine hangi denemeler ulaştı?"
  sleep 1
  check "yalnız izinli mesaj (901) alıcıya ulaştı" "901:1 902:0 903:0 904:0" \
    "901:$(arrived 901) 902:$(arrived 902) 903:$(arrived 903) 904:$(arrived 904)"

  echo "### C) TLS DOĞRULAMASI (istemci sahte broker'ı ayırt edebiliyor mu?)"
  echo "[C1] Kampüs CA'sı yerine sistem CA'larıyla bağlanma"
  check "tanınmayan CA reddediliyor" "TLS=reddedildi" "$(probe sensor1 connect --system-ca)"
  echo "[C2] Sertifikadaki ad yerine IP ile bağlanma"
  check "sunucu adı uyuşmazlığı reddediliyor" "TLS=reddedildi" "$(probe sensor1 connect --host "${IP_BROKER_DEVICES:-10.77.20.10}")"

  echo "### D) AĞ YALITIMI (ACL'den farklı katman)"
  echo "client1 users ağındadır. Broker'a paketi hiç ulaşmaz; CONNACK veya ACL reddi bile oluşmaz."
  local ip
  for ip in "${IP_BROKER_DEVICES:-10.77.20.10}" "${IP_BROKER_BACKEND:-10.77.30.20}"; do
    echo "[D] client1 -> $ip:8883"
    check "users ağından broker'a TCP bağlantısı kurulamıyor" "curl: (28)" \
      "$(docker compose exec -T client1 curl -sS --connect-timeout 3 "https://$ip:8883" 2>&1)"
  done
  echo "Broker'ın ana makineye açtığı portlar:"
  check "ana makineye port açılmamış" "{}" "$(docker inspect -f '{{json .HostConfig.PortBindings}}' "$(docker compose ps -q broker)")"

  docker compose logs --no-log-prefix --since "$SINCE" broker > evidence/logs/broker.log 2>&1
  echo "### E) BROKER LOGUNDAN RET SATIRLARI (tamamı: evidence/logs/broker.log)"
  grep -E "Denied PUBLISH|not authori[sz]ed" evidence/logs/broker.log
  echo
  if [ "$FAIL" -eq 0 ]; then echo "SONUÇ: bütün testler geçti."; else echo "SONUÇ: BAŞARISIZ TEST VAR."; fi
  return "$FAIL"
}

tests | tee evidence/logs/mqtt-acl.txt
exit "${PIPESTATUS[0]}"
