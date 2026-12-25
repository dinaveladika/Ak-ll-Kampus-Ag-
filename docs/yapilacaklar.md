# 1. Kişinin Yapacakları (MQTT modülü sonrası)

Bu liste `p3/iot-mqtt` PR'ı ile birlikte gelir. Biten maddeyi `[x]` yapın.

## A) PR'ı incele ve birleştir
MQTT modülü, 1. kişinin sorumlu olduğu şu dosyalara da dokunur:

- [x] `compose.yaml`: `broker`, `collector`, `sensor1`, `sensor2` ve `secrets` eklendi. IP'ler sözleşmedeki gibidir, ana makineye port açılmaz, `broker` için `ip_forward=0` vardır.
- [x] `scripts/up.sh`: `.env` yüklenmeden önce `scripts/security/setup_mqtt.sh` çağrılır.
- [x] `.env.example`: `MQTT_TOPIC_PREFIX` kaldırıldı; konu `GROUP_ID`'den türetilir.
- [x] `.gitattributes`, `.gitignore`: LF kuralları ve `results/live/` eklendi.
- [x] Uygunsa PR'ı `main` dalına birleştir.

## B) Final Linux VM'de kanıtları yeniden al
`evidence/logs/` içindeki G1/G2 kanıtları broker ve sensörler yokken alınmıştı (ör. `deny-tests.txt` içinde "sensor1 henüz entegre değil" yazıyor). MQTT kanıtları ise WSL2'de alındı. Hepsi final VM'de yenilenmelidir:

```bash
git switch main && git pull
./scripts/up.sh                              # eski .env kalabilir; CHANGE_ME parolaları kendiliğinden değişir
./scripts/security/export_root_ca.sh
./scripts/security/collect_g1_evidence.sh    # versions, compose-config, compose-ps
./scripts/security/deny_tests.sh             # network-inspect, ip-*, deny-tests
./scripts/security/mqtt_acl_tests.sh         # mqtt-acl, broker.log; sonda "bütün testler geçti" yazmalı
rm results/raw/mqtt_ornek.csv
./scripts/mqtt/run_sensors.sh ornek          # yaklaşık 135 sn
```

- [x] `compose-ps.txt` içinde 9 servis var (`proxy`, `app1`, `app2`, `client1`, `client2`, `broker`, `collector`, `sensor1`, `sensor2`).
- [x] `deny-tests.txt` E bölümünde "sensor1 konteynerinden test ediliyor", F bölümünde `broker ip_forward: 0` yazıyor.
- [x] `ip-broker.txt`, `ip-collector.txt`, `ip-sensor1.txt`, `ip-sensor2.txt` oluştu.
- [x] `clean-redeploy.txt` (temiz kurulum kaydı) yeni servislerle yenilendi.
- [x] Yeni kanıtlar commit edildi. `.env` ve `secrets/` commit edilmez (`.gitignore` engeller).

## C) Mevcut kanıtta bulunan eksik
- [x] `ip-app1.txt` ve `ip-app2.txt` içinde IP/rota bilgisi yok, `ip: not found` yazıyor; uygulama imajında `ip` komutu bulunmuyor. İmajı değiştirmeden almak için `scripts/security/deny_tests.sh` içine `kampus-client:1.0` (`--network container:<CID>`) desteği eklendi ve yeniden üretildi.
