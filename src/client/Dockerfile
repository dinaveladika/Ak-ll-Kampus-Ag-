FROM alpine:3.20.3@sha256:1e42bbe2508154c9126d48c2b8a75420c3544343bf86fd041fb7527e017a4b4a

# Ağ inceleme, DNS, HTTPS/TLS, paket yakalama ve tc netem araçları
# Not: NET_ADMIN yetkisi yalnız compose.yaml içinde client1 (ve sensor1/sensor2) servisine verilir.
RUN apk add --no-cache \
    bash \
    bind-tools \
    curl \
    iproute2 \
    iputils \
    jq \
    openssl \
    python3 \
    tcpdump

CMD ["sleep", "infinity"]
