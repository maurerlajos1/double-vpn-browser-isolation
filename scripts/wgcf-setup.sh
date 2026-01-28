#!/bin/bash
# Alternative: Use wgcf (WireGuard config) instead of official WARP client

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║         wgcf Alternative - WireGuard for WARP                ║"
echo "╚══════════════════════════════════════════════════════════════╝"

# Install WireGuard
log_info "Installing WireGuard tools..."
apt update -qq
apt install -y -qq wireguard-tools

# Download wgcf
WGCF_VERSION="2.2.22"
log_info "Downloading wgcf v${WGCF_VERSION}..."
curl -fsSL "https://github.com/ViRb3/wgcf/releases/download/v${WGCF_VERSION}/wgcf_${WGCF_VERSION}_linux_amd64" \
    -o /usr/local/bin/wgcf
chmod +x /usr/local/bin/wgcf

# Register with Cloudflare
log_info "Registering with Cloudflare..."
cd /root
wgcf register --accept-tos

# Generate config
log_info "Generating WireGuard config..."
wgcf generate

# Adjust MTU for nested VPN
log_info "Adjusting MTU to 1200 for nested VPN..."
sed -i 's/MTU = 1280/MTU = 1200/g' wgcf-profile.conf

# Show config
echo ""
echo "════════════════════════════════════════════════════════════════"
echo "Generated config (wgcf-profile.conf):"
cat wgcf-profile.conf
echo "════════════════════════════════════════════════════════════════"

# Start tunnel
log_info "Starting WireGuard tunnel..."
wg-quick up ./wgcf-profile.conf

# Verify
echo ""
log_info "Verifying connection..."
sleep 3
TRACE=$(curl -s https://www.cloudflare.com/cdn-cgi/trace/)
echo "$TRACE" | grep -E "ip|warp|loc"

if echo "$TRACE" | grep -q "warp=on\|warp=plus"; then
    echo -e "\n${GREEN}✓ WARP tunnel is active!${NC}"
else
    echo -e "\n${YELLOW}⚠ WARP may not be fully connected${NC}"
fi

echo ""
echo "To stop: wg-quick down ./wgcf-profile.conf"
