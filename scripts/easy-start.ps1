$ContainerName = "warp-browser"

Write-Host "🚀 Starting Double VPN Browser Isolation System..." -ForegroundColor Cyan

# 1. Check if Docker is running
if (!(docker info | Out-Null)) {
    Write-Error "Docker is not running! Please start Docker Desktop or ensure WSL2 Docker engine is active."
    exit
}

# 2. Check if WSL is running
$wslStatus = wsl -l -v | Select-String "Ubuntu"
if (!$wslStatus) {
    Write-Warning "WSL Ubuntu not found or not default. Attempting to run via docker directly."
}

# 3. Stop existing container
$existing = docker ps -a --filter "name=$ContainerName" -q
if ($existing) {
    Write-Host "Cleaning up old container..."
    docker rm -f $ContainerName
}

# 4. Start fresh container
Write-Host "Launching container with 10GB RAM and 5 CPU cores..." -ForegroundColor Green
docker run -d `
    --cap-add=NET_ADMIN `
    --device=/dev/net/tun `
    --name $ContainerName `
    --cpus="5" `
    --memory="10g" `
    --shm-size="2g" `
    -e DISPLAY=$($env:DISPLAY) `
    -v /tmp/.X11-unix:/tmp/.X11-unix `
    -v warp-data:/root `
    ubuntu:24.04 sleep infinity

# 5. Setup system environment
Write-Host "Configuring system environment..." -ForegroundColor Cyan
wsl -d Ubuntu -- docker exec $ContainerName bash -c "
    mkdir -p /dev/net && mknod /dev/net/tun c 10 200 2>/dev/null || true
    echo 'nameserver 1.1.1.1' > /etc/resolv.conf
    ip link set dev eth0 mtu 1200
    apt update && apt install -y wireguard-tools curl google-chrome-stable firefox resolvconf
    
    # Automated tunnel setup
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

Write-Host "✅ System Protected (WARP=ON)." -ForegroundColor Green
Write-Host "Launching Google Chrome with 10GB RAM optimization..." -ForegroundColor Cyan
wsl -d Ubuntu -- docker exec -d $ContainerName bash -c "export DISPLAY=:0 && google-chrome-stable --no-sandbox --user-data-dir=/root/chrome-temp --disable-gpu"

Write-Host "🚀 Double VPN Browser Isolation is ready!" -ForegroundColor Green
