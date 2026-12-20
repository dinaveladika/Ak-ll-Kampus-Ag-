#!/usr/bin/env bash
# Görev 4 kanıtı -> evidence/logs/https.txt  (curl -k KULLANILMAZ)
set -uo pipefail
cd "$(dirname "$0")/../.."
[ -f .env ] && set -a && . ./.env && set +a
CLIENT="${CLIENT:-client1}"; H="$PORTAL_HOST"; OUT=evidence/logs/https.txt
mkdir -p evidence/logs
X() { docker compose exec -T "$CLIENT" sh -c "$1"; }
{
echo "##### Görev 4 - HTTPS kanıtı: $(date -Is) #####"
echo; echo "### 1) Sürümler"
docker compose version; docker --version; docker compose exec -T proxy caddy version
echo; echo "### 2) DNS: $H -> proxy'nin gerçek users ağı adresi"
X "dig +short $H"
docker inspect -f '{{range $k,$v := .NetworkSettings.Networks}}{{$k}}={{$v.IPAddress}} {{end}}' "$(docker compose ps -q proxy)"
echo; echo "### 3) İstemcide yalnız CA sertifikası var, özel anahtar yok"
X "ls -l /certs; echo '--- .key arama ---'; find / -xdev \( -name '*.key' -o -name 'root.key' \) 2>/dev/null | head; echo '(boşsa özel anahtar yok)'"
echo; echo "### 4) curl --cacert ile doğrulanmış HTTPS (HTTP/1.1)"
X "curl -sS -v --http1.1 --cacert /certs/root.crt https://$H/ -o /dev/null 2>&1 | grep -E 'TLSv|subject:|issuer:|SSL certificate verify|HTTP/1.1 |x-instance-id|expire'"
echo; echo "### 5) Aynı istek, durum kodu + örnek kimliği (8 istek, round robin)"
X "for i in 1 2 3 4 5 6 7 8; do curl -sS --http1.1 --cacert /certs/root.crt -o /dev/null -D - -w 'HTTP=%{http_code} sürüm=%{http_version}\n' https://$H/ | tr -d '\r' | grep -iE '^x-instance-id|^HTTP='; echo ---; done"
echo; echo "### 6) /health"
X "curl -sS --http1.1 --cacert /certs/root.crt -i https://$H/health"
echo; echo "### 7) Negatif test: CA verilmezse doğrulama BAŞARISIZ olmalı (curl çıkış kodu 60)"
X "curl -sS --http1.1 https://$H/ -o /dev/null; echo \"curl çıkış kodu: \$?\""
echo; echo "### 8) openssl ile zincir doğrulaması"
X "echo | openssl s_client -connect $H:443 -servername $H -CAfile /certs/root.crt 2>/dev/null | grep -E 'subject=|issuer=|Verification|Protocol|Cipher'"
echo; echo "### 9) Not: Dış bağlantı (client->proxy) TLS ile korunur; proxy->app1/app2 trafiği düz HTTP'dir (backend ağı içinde, şifresiz)."
} 2>&1 | tee "$OUT"
