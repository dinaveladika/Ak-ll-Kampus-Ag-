FROM alpine:3.20.3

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
