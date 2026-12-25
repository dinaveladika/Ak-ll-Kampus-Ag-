FROM python:3.12.7-slim-bookworm@sha256:60d9996b6a8a3689d36db740b49f4327be3be09a21122bd02fb8895abb38b50d
ENV PYTHONUNBUFFERED=1
# iproute2: ip addr / ip route kanıtı için. backend ağı internal olduğundan her şey derlemede kurulur.
RUN apt-get update \
 && apt-get install -y --no-install-recommends iproute2 \
 && rm -rf /var/lib/apt/lists/*
RUN pip install --no-cache-dir paho-mqtt==2.1.0
WORKDIR /app
COPY collector.py .
CMD ["python", "collector.py"]
