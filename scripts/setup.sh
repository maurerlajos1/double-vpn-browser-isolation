#!/bin/bash
# Double VPN Browser Isolation - Automated Setup Script
# Run this inside Docker container

set -e

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║  Double VPN Browser Isolation System - Setup Script          ║"
echo "╚══════════════════════════════════════════════════════════════╝"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Check if running in container
if [ ! -f /proc/1/cgroup ] || ! grep -q docker /proc/1/cgroup 2>/dev/null; then
    log_warn "Not running in Docker container. Some features may not work."
fi

# Step 1: Create TUN device
log_info "Creating TUN device..."
mkdir -p /dev/net
mknod /dev/net/tun c 10 200 2>/dev/null || log_warn "TUN device already exists"
chmod 600 /dev/net/tun

# Step 2: Install dependencies
log_info "Installing dependencies..."
apt update -qq
apt install -y -qq \
    curl gnupg dbus iproute2 iputils-ping \
    dnsutils net-tools ca-certificates wget

# Step 3: Install Chromium
log_info "Installing Chromium browser..."
apt install -y -qq chromium-browser || apt install -y -qq chromium

# Step 4: Install Cloudflare WARP
log_info "Installing Cloudflare WARP..."
curl -fsSL https://pkg.cloudflareclient.com/pubkey.gpg | \
    gpg --yes --dearmor --output /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg

echo "deb [arch=amd64 signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] https://pkg.cloudflareclient.com/ noble main" > \
    /etc/apt/sources.list.d/cloudflare-client.list

apt update -qq && apt install -y -qq cloudflare-warp

# Step 5: Configure DNS
log_info "Configuring DNS..."
cat > /etc/resolv.conf << 'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF

# Step 6: Start D-Bus
log_info "Starting D-Bus..."
mkdir -p /run/dbus /var/lib/dbus
dbus-uuidgen > /var/lib/dbus/machine-id 2>/dev/null || true
dbus-daemon --system --fork 2>/dev/null || true

# Step 7: Set MTU
log_info "Setting MTU to 1280..."
ip link set dev eth0 mtu 1280

# Step 8: Disable IPv6
log_info "Disabling IPv6..."
sysctl -w net.ipv6.conf.all.disable_ipv6=1 >/dev/null
sysctl -w net.ipv6.conf.default.disable_ipv6=1 >/dev/null

echo ""
log_info "Setup complete! Run ./start-warp.sh to start WARP."
