# Double VPN Browser Isolation - Quick Reference Card

## 🚀 One-Liner Setup

```bash
# Start container (from WSL2)
docker run -it --rm --cap-add=NET_ADMIN --device=/dev/net/tun --name warp -e DISPLAY=$DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix ubuntu:24.04 bash
```

## 📋 Essential Commands

| Action | Command |
|--------|---------|
| Start WARP daemon | `nohup warp-svc > /tmp/warp-svc.log 2>&1 &` |
| Register | `warp-cli registration new` |
| Connect | `warp-cli connect` |
| Status | `warp-cli status` |
| Verify | `curl https://www.cloudflare.com/cdn-cgi/trace/ \| grep warp` |
| Set MTU | `ip link set dev eth0 mtu 1280` |
| Launch browser | `chromium --no-sandbox &` |

## 🔧 Quick Fixes

### DNS Broken
```bash
echo -e "nameserver 1.1.1.1\nnameserver 8.8.8.8" > /etc/resolv.conf
```

### High Packet Loss
```bash
ip link set dev eth0 mtu 1200
ip link set dev CloudflareWARP mtu 1200
```

### D-Bus Missing
```bash
mkdir -p /run/dbus /var/lib/dbus
dbus-uuidgen > /var/lib/dbus/machine-id
dbus-daemon --system --fork
```

### TUN Device Missing
```bash
mkdir -p /dev/net
mknod /dev/net/tun c 10 200
chmod 600 /dev/net/tun
```

## 🎯 Success Indicators

| Check | Expected |
|-------|----------|
| `warp-cli status` | `Connected` |
| `grep warp` trace | `warp=on` |
| `ping 1.1.1.1` | <10% loss |

## 🔄 If WARP Fails → Use wgcf

```bash
apt install -y wireguard-tools
curl -fsSL https://github.com/ViRb3/wgcf/releases/download/v2.2.22/wgcf_2.2.22_linux_amd64 -o /usr/local/bin/wgcf
chmod +x /usr/local/bin/wgcf
wgcf register && wgcf generate
sed -i 's/MTU = 1280/MTU = 1200/g' wgcf-profile.conf
wg-quick up ./wgcf-profile.conf
```
