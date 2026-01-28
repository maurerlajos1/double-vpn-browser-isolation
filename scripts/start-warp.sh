#!/bin/bash
# Start Cloudflare WARP and verify connection

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info() { echo -e "${GREEN}[INFO]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_status() { echo -e "${CYAN}[STATUS]${NC} $1"; }

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║               Starting Cloudflare WARP                        ║"
echo "╚══════════════════════════════════════════════════════════════╝"

# Kill existing daemon if running
pkill warp-svc 2>/dev/null || true
sleep 2

# Start daemon
log_info "Starting WARP daemon..."
nohup warp-svc > /tmp/warp-svc.log 2>&1 &
sleep 10

# Check daemon is running
if ! pgrep warp-svc > /dev/null; then
    log_warn "Daemon failed to start. Check /tmp/warp-svc.log"
    exit 1
fi

# Register if needed
log_info "Registering..."
warp-cli registration new 2>/dev/null || log_info "Already registered"

# Set mode
log_info "Setting WARP mode..."
warp-cli set-mode warp

# Connect
log_info "Connecting..."
warp-cli connect

# Wait with progress
log_status "Waiting for tunnel establishment (this takes 2-5 minutes)..."
for i in {1..36}; do
    sleep 5
    STATUS=$(warp-cli status 2>/dev/null | grep "Status:" | awk '{print $2}' || echo "Unknown")
    echo -ne "\r  Progress: $((i*5))/180s - Status: $STATUS          "
    if [ "$STATUS" = "Connected" ]; then
        echo ""
        break
    fi
done

# Set WARP interface MTU if it exists
ip link set dev CloudflareWARP mtu 1280 2>/dev/null || true

echo ""
echo "════════════════════════════════════════════════════════════════"
log_status "Final Status Check:"
echo "════════════════════════════════════════════════════════════════"

warp-cli status

echo ""
log_status "WARP Trace:"
TRACE=$(curl -s --max-time 10 https://www.cloudflare.com/cdn-cgi/trace/ 2>/dev/null)
if echo "$TRACE" | grep -q "warp=on"; then
    echo -e "${GREEN}✓ WARP is ACTIVE${NC}"
    echo "$TRACE" | grep -E "ip|warp|loc"
else
    echo -e "${YELLOW}⚠ WARP may not be fully connected${NC}"
    echo "$TRACE" | grep -E "ip|warp|loc" || echo "Could not get trace"
fi

echo ""
echo "════════════════════════════════════════════════════════════════"
echo "Run: chromium --no-sandbox & to start browser"
