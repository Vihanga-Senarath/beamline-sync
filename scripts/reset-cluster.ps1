Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

docker compose -f deploy/docker-compose.yml down -v --remove-orphans
docker compose -f deploy/docker-compose.yml up -d
Write-Host "Cluster reset and restarted." -ForegroundColor Green