# 1. Kişinin Yapacakları (MQTT modülü sonrası)

Bu liste `p3/iot-mqtt` PR'ı ile birlikte gelir. Biten maddeyi `[x]` yapın.

## A) PR'ı incele ve birleştir
MQTT modülü, 1. kişinin sorumlu olduğu şu dosyalara da dokunur:

- [ ] `compose.yaml`: `broker`, `collector`, `sensor1`, `sensor2` ve `secrets` eklendi. IP'ler sözleşmedeki gibidir, ana makineye port açılmaz, `broker` için `ip_forward=0` vardır.
- [ ] `scripts/up.sh`: `.env` yüklenmeden önce `scripts/security/setup_mqtt.sh` çağrılır.
- [ ] `.env.example`: `MQTT_TOPIC_PREFIX` kaldırıldı; konu `GROUP_ID`'den türetilir.
- [ ] `.gitattributes`, `.gitignore`: LF kuralları ve `results/live/` eklendi.
- [ ] Uygunsa PR'ı `main` dalına birleştir.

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

- [ ] `compose-ps.txt` içinde 9 servis var (`proxy`, `app1`, `app2`, `client1`, `client2`, `broker`, `collector`, `sensor1`, `sensor2`).
- [ ] `deny-tests.txt` E bölümünde "sensor1 konteynerinden test ediliyor", F bölümünde `broker ip_forward: 0` yazıyor.
- [ ] `ip-broker.txt`, `ip-collector.txt`, `ip-sensor1.txt`, `ip-sensor2.txt` oluştu.
- [ ] `clean-redeploy.txt` (temiz kurulum kaydı) yeni servislerle yenilendi.
- [ ] Yeni kanıtlar commit edildi. `.env` ve `secrets/` commit edilmez (`.gitignore` engeller).

## C) Mevcut kanıtta bulunan eksik
- [ ] `ip-app1.txt` ve `ip-app2.txt` içinde IP/rota bilgisi yok, `ip: not found` yazıyor; uygulama imajında `ip` komutu bulunmuyor. İmajı değiştirmeden almak için:

```bash
for s in app1 app2; do
  docker run --rm --network "container:$(docker compose ps -q $s)" kampus-client:1.0 \
    sh -c 'ip addr; ip route' > evidence/logs/ip-$s.txt
done
```

Bu komut `deny_tests.sh`'tan **sonra** çalıştırılmalıdır, çünkü o betik aynı dosyaların üzerine yazar.
