FROM ubuntu:24.04

LABEL maintainer="Double VPN Browser Isolation"
LABEL description="Privacy-focused browser with Cloudflare WARP"

ENV DEBIAN_FRONTEND=noninteractive

# Install base dependencies
RUN apt-get update && apt-get install -y \
    curl \
    gnupg \
    dbus \
    iproute2 \
    iputils-ping \
    dnsutils \
    net-tools \
    ca-certificates \
    wget \
    && rm -rf /var/lib/apt/lists/*

# Install Chromium
RUN apt-get update && apt-get install -y \
    chromium-browser \
    && rm -rf /var/lib/apt/lists/*

# Install Cloudflare WARP
RUN curl -fsSL https://pkg.cloudflareclient.com/pubkey.gpg | \
    gpg --yes --dearmor --output /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg && \
    echo "deb [arch=amd64 signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ noble main" > \
    /etc/apt/sources.list.d/cloudflare-client.list && \
    apt-get update && apt-get install -y cloudflare-warp && \
    rm -rf /var/lib/apt/lists/*

# Copy scripts
COPY scripts/setup.sh scripts/start-warp.sh scripts/diagnose.sh /usr/local/bin/
RUN chmod +x /usr/local/bin/*.sh

# Configure DNS fallback
RUN echo "nameserver 1.1.1.1\nnameserver 8.8.8.8" > /etc/resolv.conf.default

# Entrypoint script
COPY docker-entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

ENTRYPOINT ["/entrypoint.sh"]
CMD ["bash"]
