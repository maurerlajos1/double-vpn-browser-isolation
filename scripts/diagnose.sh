#!/bin/bash
# Diagnostic script for troubleshooting

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

echo "╔══════════════════════════════════════════════════════════════╗"
echo "║          Double VPN System - Diagnostics                      ║"
echo "╚══════════════════════════════════════════════════════════════╝"

echo -e "\n${CYAN}[1/7] MTU Configuration${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
ip link show 2>/dev/null | grep -E "eth0|CloudflareWARP|wg" | while read line; do
    MTU=$(echo "$line" | grep -oP 'mtu \K[0-9]+')
    DEV=$(echo "$line" | grep -oP '^\d+: \K[^:@]+')
    if [ "$MTU" -lt 1300 ]; then
        echo -e "${GREEN}✓${NC} $DEV: MTU $MTU"
    else
        echo -e "${YELLOW}⚠${NC} $DEV: MTU $MTU (consider lowering)"
    fi
done

echo -e "\n${CYAN}[2/7] DNS Configuration${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
cat /etc/resolv.conf

echo -e "\n${CYAN}[3/7] DNS Resolution Test${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if nslookup google.com >/dev/null 2>&1; then
    echo -e "${GREEN}✓${NC} DNS resolution working"
else
    echo -e "${RED}✗${NC} DNS resolution FAILED"
fi

echo -e "\n${CYAN}[4/7] WARP Daemon Status${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if pgrep warp-svc > /dev/null; then
    echo -e "${GREEN}✓${NC} warp-svc is running (PID: $(pgrep warp-svc))"
else
    echo -e "${RED}✗${NC} warp-svc is NOT running"
fi

echo -e "\n${CYAN}[5/7] WARP Client Status${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
warp-cli status 2>/dev/null || echo -e "${RED}✗${NC} Cannot get status"

echo -e "\n${CYAN}[6/7] WARP Trace (External Verification)${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
TRACE=$(timeout 10 curl -s https://www.cloudflare.com/cdn-cgi/trace/ 2>/dev/null)
if [ -n "$TRACE" ]; then
    WARP_STATUS=$(echo "$TRACE" | grep "warp=" | cut -d= -f2)
    if [ "$WARP_STATUS" = "on" ]; then
        echo -e "${GREEN}✓${NC} warp=on"
    elif [ "$WARP_STATUS" = "plus" ]; then
        echo -e "${GREEN}✓${NC} warp=plus (WARP+)"
    else
        echo -e "${YELLOW}⚠${NC} warp=$WARP_STATUS"
    fi
    echo "$TRACE" | grep -E "ip|loc|colo"
else
    echo -e "${RED}✗${NC} Could not reach Cloudflare"
fi

echo -e "\n${CYAN}[7/7] Recent Errors in WARP Log${NC}"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
if [ -f /tmp/warp-svc.log ]; then
    ERRORS=$(grep -i "error\|fail\|unable" /tmp/warp-svc.log 2>/dev/null | tail -5)
    if [ -n "$ERRORS" ]; then
        echo -e "${YELLOW}Recent errors:${NC}"
        echo "$ERRORS"
    else
        echo -e "${GREEN}✓${NC} No recent errors"
    fi
else
    echo "No log file found at /tmp/warp-svc.log"
fi

echo ""
echo "════════════════════════════════════════════════════════════════"
