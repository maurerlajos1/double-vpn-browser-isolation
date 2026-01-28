#!/bin/bash
# Docker entrypoint - configure system on container start

# Create TUN device
mkdir -p /dev/net
mknod /dev/net/tun c 10 200 2>/dev/null || true
chmod 600 /dev/net/tun

# Setup DNS
cp /etc/resolv.conf.default /etc/resolv.conf 2>/dev/null || true

# Start D-Bus
mkdir -p /run/dbus /var/lib/dbus
dbus-uuidgen > /var/lib/dbus/machine-id 2>/dev/null || true
dbus-daemon --system --fork 2>/dev/null || true

# Set MTU
ip link set dev eth0 mtu 1280 2>/dev/null || true

# Disable IPv6
sysctl -w net.ipv6.conf.all.disable_ipv6=1 >/dev/null 2>&1 || true
sysctl -w net.ipv6.conf.default.disable_ipv6=1 >/dev/null 2>&1 || true

echo "Container ready. Run 'start-warp.sh' to start WARP."

exec "$@"
