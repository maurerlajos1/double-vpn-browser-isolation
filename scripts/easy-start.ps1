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

Write-Host "✅ Container is running." -ForegroundColor Green
Write-Host "To finish setup, run the 'easy-start.sh' inside the container or WSL bash."
Write-Host "Command: wsl -d Ubuntu -- docker exec -it $ContainerName bash" -ForegroundColor Yellow
