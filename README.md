# Double VPN Browser Isolation System

> Privacy-focused browsing with nested VPN tunneling (Windscribe + Cloudflare WARP) inside Docker

[![Platform](https://img.shields.io/badge/Platform-Windows%2011%20%2B%20WSL2-blue)](https://docs.microsoft.com/en-us/windows/wsl/)
[![Docker](https://img.shields.io/badge/Docker-Ubuntu%2024.04-2496ED)](https://www.docker.com/)
[![VPN](https://img.shields.io/badge/VPN-Windscribe%20%2B%20WARP-green)](https://www.cloudflare.com/products/warp/)

## 🎯 Overview

This project enables running a Chromium/Chrome browser inside a Docker container with **double VPN protection**:
- **Outer Layer**: Windscribe VPN on Windows host
- **Inner Layer**: Cloudflare WARP inside Docker container

### System Resources
- **RAM**: 10 GB (Optimized for browsing)
- **CPU**: 5 Cores (Smooth performance)
- **Shared Memory**: 2 GB (Prevents browser crashes)
- **Container**: Ubuntu 24.04

### Network Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                        INTERNET                                  │
└─────────────────────────────────────────────────────────────────┘
                              ▲
                              │ WARP Tunnel (QUIC/Masque)
                              │ ~60-80 bytes overhead
┌─────────────────────────────────────────────────────────────────┐
│  DOCKER CONTAINER (Ubuntu 24.04)                                │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │  Chromium Browser ◄──► Cloudflare WARP Daemon               ││
│  │                        CloudflareWARP interface (tun)        ││
│  └─────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────┘
                              ▲
                              │ Docker Bridge Network
                              │ ~20-40 bytes overhead
┌─────────────────────────────────────────────────────────────────┐
│  WSL2 (Ubuntu)                                                  │
│  Docker Engine                                                   │
└─────────────────────────────────────────────────────────────────┘
                              ▲
                              │ WSL2 Virtual Network
┌─────────────────────────────────────────────────────────────────┐
│  WINDOWS 11 HOST                                                │
│  ┌─────────────────────────────────────────────────────────────┐│
│  │  Windscribe VPN (UDP Tunnel)                                ││
│  │  ~60-80 bytes overhead                                       ││
│  └─────────────────────────────────────────────────────────────┘│
└─────────────────────────────────────────────────────────────────┘
```

## 📋 Table of Contents

- [Quick Start](#-quick-start)
- [Prerequisites](#-prerequisites)
- [Technical Challenges](#-technical-challenges)
- [Complete Setup Guide](#-complete-setup-guide)
- [Troubleshooting](#-troubleshooting)
- [Alternative: wgcf Method](#-alternative-wgcf-method)
- [Performance Considerations](#-performance-considerations)
- [Windscribe Configuration](#-windscribe-configuration)

## 🚀 Quick Start

### For Windows Users (PowerShell)
```bash
# Run the automated Windows setup
./scripts/easy-start.ps1
```

### For Linux/WSL Users (Bash)
```bash
# Run the automated WSL setup
chmod +x scripts/easy-start.sh
./scripts/easy-start.sh
```

### Inside the Container
Once the container is ready, start the tunnel and browser:
```bash
wg-quick up wgcf-profile.conf
google-chrome-stable --no-sandbox &
```

## ✅ Prerequisites

| Component | Requirement |
|-----------|-------------|
| **Host OS** | Windows 11 with WSL2 enabled |
| **WSL2 Distro** | Ubuntu 24.04 LTS |
| **Docker** | Docker Engine installed in WSL2 |
| **Windows VPN** | Windscribe VPN connected |
| **Display** | X11 server (VcXsrv or WSLg) |

### Verify Prerequisites

```powershell
# Windows PowerShell - Check WSL2
wsl --list --verbose
# Should show Ubuntu with VERSION 2

# Check Windscribe is connected
# Verify in Windscribe app or:
curl https://checkip.amazonaws.com
```

```bash
# WSL2 Ubuntu - Check Docker
docker --version
docker run hello-world
```

## 🔥 Technical Challenges

### Challenge 1: MTU Fragmentation

**Problem**: Nested VPN tunnels reduce effective MTU significantly.

| Layer | MTU Overhead |
|-------|--------------|
| Standard Ethernet | 1500 bytes |
| Windscribe VPN | -60-80 bytes |
| Docker Bridge | -20-40 bytes |
| WARP Tunnel | -60-80 bytes |
| **Effective MTU** | **~1280-1340 bytes** |

**Symptoms**:
- SSL/TLS handshake failures
- 30-35% packet loss
- Websites partially loading
- `curl` timeouts

**Solution**: Set MTU to 1200-1280 across all interfaces.

```bash
# Docker daemon configuration
echo '{"mtu": 1280, "dns": ["1.1.1.1", "8.8.8.8"]}' | sudo tee /etc/docker/daemon.json
sudo systemctl restart docker

# Runtime MTU adjustment inside container
ip link set dev eth0 mtu 1280
ip link set dev CloudflareWARP mtu 1280
```

---

### Challenge 2: WARP Connectivity Check Failures

**Problem**: WARP performs internal connectivity verification that fails in nested VPN.

```
WARP Connectivity Flow:
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
1. Establish QUIC tunnel          → ✓ Success
2. Create CloudflareWARP interface → ✓ Success  
3. Configure routing tables        → ✓ Success
4. Setup DNS proxy (127.0.2.2/3)  → ✓ Success
5. Test OUTSIDE tunnel            → ✓ Success (warp=off)
6. Test INSIDE tunnel             → ✗ TIMEOUT (packet loss)
7. Rollback configuration         → Status: "Unable"
━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
```

**Solutions** (in priority order):

1. **Reduce MTU Further**
   ```bash
   ip link set dev eth0 mtu 1200
   ip link set dev CloudflareWARP mtu 1200
   ```

2. **Disable IPv6**
   ```bash
   sysctl -w net.ipv6.conf.all.disable_ipv6=1
   sysctl -w net.ipv6.conf.default.disable_ipv6=1
   ```

3. **Use wgcf Alternative** (bypasses connectivity checks entirely)
   See [Alternative: wgcf Method](#-alternative-wgcf-method)

---

### Challenge 3: DNS Resolution Failures

**Problem**: WARP sets DNS to local proxy (127.0.2.2/3). When WARP fails, DNS breaks completely.

**Solution**: Pre-configure fallback DNS servers.

```bash
cat > /etc/resolv.conf << 'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
nameserver 127.0.2.2
nameserver 127.0.2.3
EOF
```

---

### Challenge 4: D-Bus Dependency

**Problem**: WARP daemon requires D-Bus for system integration.

**Solution**:
```bash
apt install -y dbus
mkdir -p /run/dbus /var/lib/dbus
dbus-uuidgen > /var/lib/dbus/machine-id
dbus-daemon --system --fork
```

---

### Challenge 5: TUN Device in Docker

**Problem**: Docker containers cannot create TUN devices by default.

**Solution**:
```bash
# Docker run flags
docker run --cap-add=NET_ADMIN --device=/dev/net/tun ...

# Inside container (if needed)
mkdir -p /dev/net
mknod /dev/net/tun c 10 200
chmod 600 /dev/net/tun
```

## 📖 Complete Setup Guide

### Step 1: Configure Windscribe (Windows)

Recommended Windscribe settings for better compatibility:

| Setting | Recommended Value | Reason |
|---------|-------------------|--------|
| **Protocol** | WireGuard or IKEv2 | Lower overhead than OpenVPN |
| **Port** | 443 (TCP) or Auto | Bypass firewalls |
| **Packet Size** | Small (if available) | Reduces fragmentation |
| **Kill Switch** | Enabled | Prevents leaks |
| **Firewall Mode** | Automatic | Balance security/compat |

### Step 2: Configure Docker MTU (WSL2)

```bash
# Create/update Docker daemon config
sudo mkdir -p /etc/docker
sudo tee /etc/docker/daemon.json << 'EOF'
{
  "mtu": 1280,
  "dns": ["1.1.1.1", "8.8.8.8"]
}
EOF

# Restart Docker
sudo systemctl restart docker
```

### Step 3: Create Docker Container

```bash
docker run -it --rm \
  --cap-add=NET_ADMIN \
  --device=/dev/net/tun \
  --name warp-browser \
  -e DISPLAY=$DISPLAY \
  -v /tmp/.X11-unix:/tmp/.X11-unix \
  ubuntu:24.04 bash
```

### Step 4: Install Dependencies (Inside Container)

```bash
apt update && apt install -y \
  curl \
  gnupg \
  dbus \
  iproute2 \
  iputils-ping \
  dnsutils \
  net-tools \
  chromium-browser \
  ca-certificates \
  wget
```

### Step 5: Install Cloudflare WARP

```bash
# Add Cloudflare GPG key
curl -fsSL https://pkg.cloudflareclient.com/pubkey.gpg | \
  gpg --yes --dearmor --output /usr/share/keyrings/cloudflare-warp-archive-keyring.gpg

# Add repository
echo "deb [arch=amd64 signed-by=/usr/share/keyrings/cloudflare-warp-archive-keyring.gpg] \
  https://pkg.cloudflareclient.com/ noble main" > \
  /etc/apt/sources.list.d/cloudflare-client.list

# Install WARP
apt update && apt install -y cloudflare-warp
```

### Step 6: Configure System

```bash
#!/bin/bash
# configure-system.sh

# Create TUN device
mkdir -p /dev/net
mknod /dev/net/tun c 10 200 2>/dev/null || true
chmod 600 /dev/net/tun

# Configure DNS with fallback
cat > /etc/resolv.conf << 'EOF'
nameserver 1.1.1.1
nameserver 8.8.8.8
EOF

# Start D-Bus
mkdir -p /run/dbus /var/lib/dbus
dbus-uuidgen > /var/lib/dbus/machine-id 2>/dev/null || true
dbus-daemon --system --fork 2>/dev/null || true

# Set MTU
ip link set dev eth0 mtu 1280

# Disable IPv6 (reduces overhead)
sysctl -w net.ipv6.conf.all.disable_ipv6=1
sysctl -w net.ipv6.conf.default.disable_ipv6=1

echo "✓ System configured"
```

### Step 7: Start WARP

```bash
#!/bin/bash
# start-warp.sh

# Start daemon in background
nohup warp-svc > /tmp/warp-svc.log 2>&1 &
echo "Waiting for daemon to initialize..."
sleep 10

# Register (first time only)
warp-cli registration new 2>/dev/null || echo "Already registered"

# Set mode and connect
warp-cli set-mode warp
warp-cli connect

echo "Waiting for connection (this may take 2-5 minutes)..."
sleep 180

# Set WARP interface MTU
ip link set dev CloudflareWARP mtu 1280 2>/dev/null || true

# Verify connection
echo "=== Connection Status ==="
warp-cli status
echo ""
echo "=== WARP Trace ==="
curl -s https://www.cloudflare.com/cdn-cgi/trace/ | grep warp
```

### Step 8: Launch Browser

```bash
# Launch Chromium
chromium --no-sandbox --disable-gpu &

# Or with specific flags for better compatibility
chromium \
  --no-sandbox \
  --disable-gpu \
  --disable-software-rasterizer \
  --disable-dev-shm-usage \
  &
```

## 🔧 Troubleshooting

### Quick Diagnostic Script

```bash
#!/bin/bash
# diagnose.sh

echo "=== MTU Check ==="
ip link show | grep -E "eth0|CloudflareWARP" | grep mtu

echo ""
echo "=== DNS Configuration ==="
cat /etc/resolv.conf

echo ""
echo "=== WARP Status ==="
warp-cli status 2>/dev/null || echo "WARP not running"

echo ""
echo "=== WARP Trace ==="
timeout 10 curl -s https://www.cloudflare.com/cdn-cgi/trace/ | grep -E "warp|ip" || echo "Timeout or no connection"

echo ""
echo "=== DNS Resolution Test ==="
nslookup google.com 2>/dev/null | head -5 || echo "DNS failed"

echo ""
echo "=== Recent WARP Errors ==="
tail -20 /tmp/warp-svc.log 2>/dev/null | grep -i error | tail -5 || echo "No log file"
```

### Common Issues

| Issue | Symptom | Solution |
|-------|---------|----------|
| **Connectivity check failed** | Status: "Unable" | Lower MTU to 1200, disable IPv6 |
| **Could not resolve host** | DNS timeout | Reset `/etc/resolv.conf` to 1.1.1.1 |
| **SSL handshake failure** | Partial page loads | Reduce MTU further |
| **WARP daemon not starting** | No warp-svc process | Check D-Bus, restart daemon |
| **Permission denied: /dev/net/tun** | VPN cannot start | Run container with `--device=/dev/net/tun` |

### WARP Log Analysis

```bash
# Watch real-time logs
tail -f /tmp/warp-svc.log | grep -E "error|warning|rtt_ms|loss_percent"

# Check for specific issues
grep -i "connectivity" /tmp/warp-svc.log | tail -10
grep -i "mtu" /tmp/warp-svc.log | tail -10
```

## 🔄 Alternative: wgcf Method

If the official WARP client fails, use `wgcf` to generate a WireGuard configuration that bypasses connectivity checks.

### Setup wgcf

```bash
# Install WireGuard
apt install -y wireguard-tools

# Download wgcf
WGCF_VERSION="2.2.22"
curl -fsSL "https://github.com/ViRb3/wgcf/releases/download/v${WGCF_VERSION}/wgcf_${WGCF_VERSION}_linux_amd64" \
  -o /usr/local/bin/wgcf
chmod +x /usr/local/bin/wgcf

# Register and generate config
wgcf register
wgcf generate

# Adjust MTU in config
sed -i 's/MTU = 1280/MTU = 1200/g' wgcf-profile.conf

# Start tunnel
wg-quick up ./wgcf-profile.conf

# Verify
curl https://www.cloudflare.com/cdn-cgi/trace/ | grep warp
```

### wgcf vs Official Client

| Feature | Official WARP | wgcf |
|---------|---------------|------|
| Connectivity checks | Yes | No |
| Auto-reconnect | Yes | Manual |
| Protocol | QUIC/Masque | WireGuard |
| Nested VPN compat | Poor | Better |
| Setup complexity | Medium | Simple |

## 📊 Performance Considerations

### Expected Metrics

| Metric | Normal Range | Warning | Critical |
|--------|--------------|---------|----------|
| Latency increase | +20-40ms | +60ms | +100ms |
| Packet loss | <5% | 10-20% | >30% |
| Throughput reduction | 10-20% | 30% | >50% |

### Monitoring Commands

```bash
# Continuous connection test
watch -n 5 'curl -s -w "Time: %{time_total}s\n" \
  https://www.cloudflare.com/cdn-cgi/trace/ | grep -E "warp|ip"'

# Packet loss test
ping -c 100 1.1.1.1 | tail -3

# Throughput test (if speedtest-cli installed)
speedtest-cli --simple
```

## ⚙️ Windscribe Configuration

Adjust these settings in Windscribe for better compatibility with nested tunneling:

### Windows App Settings

1. **Connection** tab:
   - Protocol: **WireGuard** (preferred) or IKEv2
   - Port: **443** or Auto

2. **Preferences** → **Connection**:
   - Enable "Allow LAN Traffic" if needed
   - Packet Size: If available, set to "Small"

3. **Firewall** tab:
   - Mode: Automatic
   - Enable on login: Optional

### Performance Tuning

If experiencing issues:

1. Try different Windscribe servers (closer = less latency)
2. Switch protocols: WireGuard → IKEv2 → OpenVPN
3. Avoid congested ports (try 443, 80, or random)

## ✅ Success Criteria

Your setup is working correctly when:

- [ ] `warp-cli status` shows "Connected"
- [ ] `curl https://www.cloudflare.com/cdn-cgi/trace/` shows `warp=on`
- [ ] DNS resolution works: `nslookup google.com`
- [ ] Browser can load HTTPS sites
- [ ] Packet loss < 10%
- [ ] IP shows WARP/Cloudflare location

## 📚 References

- [Cloudflare WARP Client Docs](https://developers.cloudflare.com/warp-client/)
- [wgcf GitHub](https://github.com/ViRb3/wgcf)
- [Docker MTU Configuration](https://docs.docker.com/network/)
- [WSL2 Networking](https://docs.microsoft.com/en-us/windows/wsl/networking)

## 📄 License

MIT License - See [LICENSE](LICENSE) for details.

---

**Note**: This configuration is for privacy research and legitimate use cases only. Always comply with terms of service for all software involved.
