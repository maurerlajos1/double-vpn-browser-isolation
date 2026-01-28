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
    
    # Clean locks and install tools
    killall -9 apt apt-get dpkg chromium chrome firefox 2>/dev/null || true
    rm -rf /var/lib/apt/lists/lock /var/cache/apt/archives/lock /var/lib/dpkg/lock-frontend /var/lib/dpkg/lock 2>/dev/null || true
    apt update && apt install -y wireguard-tools curl resolvconf
    
    # Automated wgcf setup
    if [ ! -f /usr/local/bin/wgcf ]; then
        curl -fsSL https://github.com/ViRb3/wgcf/releases/download/v2.2.22/wgcf_2.2.22_linux_amd64 -o /usr/local/bin/wgcf
        chmod +x /usr/local/bin/wgcf
    fi
    
    cd /root
    if [ ! -f wgcf-profile.conf ]; then
        wgcf register --accept-tos
        wgcf generate
        sed -i '/Address = .*:/d' wgcf-profile.conf
        sed -i '/AllowedIPs = .*:/d' wgcf-profile.conf
        sed -i '/DNS = /d' wgcf-profile.conf
        sed -i 's/MTU = 1280/MTU = 1200/g' wgcf-profile.conf
    fi
    
    # Activate Tunnel
    wg-quick down wgcf-profile 2>/dev/null || true
    wg-quick up ./wgcf-profile.conf && echo 'Tunnel Protected: warp=on'
    
    # Cleanup browser locks
    rm -rf /root/.config/google-chrome/SingletonLock
"

# 4. Launch Primary Browser
echo "Launching Google Chrome with 10GB RAM optimization..."
docker exec -d $CONTAINER_NAME bash -c "export DISPLAY=:0 && google-chrome-stable --no-sandbox --user-data-dir=/root/chrome-temp --disable-gpu"

# 4. Prompt for tunnel start
echo "✅ System Ready!"
echo "To start the WARP tunnel and Browser, run:"
echo "docker exec -it $CONTAINER_NAME bash -c 'wg-quick up wgcf-profile.conf && google-chrome-stable --no-sandbox'"
