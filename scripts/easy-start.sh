#!/bin/bash
# Easy Start Script for Double VPN Browser Isolation (WSL/Linux side)

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONTAINER_NAME="warp-browser"

echo "🚀 Starting Double VPN Browser Isolation System..."

# 1. Stop existing container if any
if docker ps -a --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "Stopping existing container..."
    docker rm -f $CONTAINER_NAME > /dev/null
fi

# 2. Start container with resource limits
echo "Allocating 10GB RAM and 5 CPU cores..."
docker run -d \
    --cap-add=NET_ADMIN \
    --device=/dev/net/tun \
    --name $CONTAINER_NAME \
    --cpus="5" \
    --memory="10g" \
    --shm-size="2g" \
    -e DISPLAY=$DISPLAY \
    -v /tmp/.X11-unix:/tmp/.X11-unix \
    -v warp-data:/root \
    ubuntu:24.04 sleep infinity

echo "Container started. Configuring network..."

# 3. Setup system environment
docker exec $CONTAINER_NAME bash -c "
    mkdir -p /dev/net && mknod /dev/net/tun c 10 200 2>/dev/null || true
    echo 'nameserver 1.1.1.1' > /etc/resolv.conf
    ip link set dev eth0 mtu 1200
    apt update && apt install -y wireguard-tools curl google-chrome-stable
"

# 4. Prompt for tunnel start
echo "✅ System Ready!"
echo "To start the WARP tunnel and Browser, run:"
echo "docker exec -it $CONTAINER_NAME bash -c 'wg-quick up wgcf-profile.conf && google-chrome-stable --no-sandbox'"
