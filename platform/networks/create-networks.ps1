# ==============================================================================
# Foundational CI/CD Platform — Network Provisioning Script (PowerShell)
# Creates 2 isolated Docker bridge networks: management-net & app-net
# ==============================================================================

$ErrorActionPreference = "Stop"

$Networks = @(
    @{ Name = "management-net"; Subnet = "172.28.10.0/24" },
    @{ Name = "app-net";        Subnet = "172.28.20.0/24" }
)

Write-Host "=== Provisioning Foundational CI/CD Networks ===" -ForegroundColor Cyan

foreach ($net in $Networks) {
    $name = $net.Name
    $subnet = $net.Subnet

    $null = docker network inspect $name 2>$null
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] Network '$name' already exists." -ForegroundColor Green
    } else {
        Write-Host "[CREATE] Creating '$name' ($subnet)..." -ForegroundColor Yellow
        docker network create `
            --driver bridge `
            --subnet $subnet `
            $name
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to create Docker network '$name'."
        }
        Write-Host "[SUCCESS] Network '$name' created." -ForegroundColor Green
    }
}

Write-Host "=== Network Verification ===" -ForegroundColor Cyan
docker network ls --filter "name=-net"
