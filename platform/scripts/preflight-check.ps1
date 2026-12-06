# ==============================================================================
# Foundational CI/CD Platform — Preflight Readiness Check (PowerShell)
# Verifies Docker daemon, networks, .env, Jenkins/Portainer containers, and CLI tools.
# ==============================================================================

param(
    [string]$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
)

$ErrorActionPreference = "Continue"
$Failures = 0
$Warnings = 0

function Pass([string]$Msg) { Write-Host "[PASS] $Msg" -ForegroundColor Green }
function Warn([string]$Msg) { Write-Host "[WARN] $Msg" -ForegroundColor Yellow; $script:Warnings++ }
function Fail([string]$Msg) { Write-Host "[FAIL] $Msg" -ForegroundColor Red; $script:Failures++ }

Write-Host "=== Foundational CI/CD Platform Preflight Check ===" -ForegroundColor Cyan

# 1. Docker daemon
$null = docker info --format '{{.ServerVersion}}' 2>$null
if ($LASTEXITCODE -eq 0) {
    Pass "Docker daemon is reachable."
} else {
    Fail "Docker daemon is not running or not reachable."
}

# 2. Required Docker networks
foreach ($net in @("management-net", "app-net")) {
    $null = docker network inspect $net 2>$null
    if ($LASTEXITCODE -eq 0) {
        Pass "Docker network '$net' exists."
    } else {
        Fail "Docker network '$net' is missing. Run: .\platform\networks\create-networks.ps1"
    }
}

# 3. .env file & placeholder check
$envFile = Join-Path $RepoRoot ".env"
if (Test-Path $envFile) {
    Pass ".env file found at $envFile."
    $envText = Get-Content $envFile -Raw
    if ($envText -match "CHANGE_ME_") {
        Warn ".env still contains CHANGE_ME_ placeholder values. Update before starting services."
    }
} else {
    Warn ".env file not found. Copy .env.example to .env before starting Jenkins/Portainer."
}

# 4. Containers & health
foreach ($svc in @("platform-jenkins", "platform-portainer")) {
    $status = docker inspect --format '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' $svc 2>$null
    if ($LASTEXITCODE -eq 0 -and $status) {
        $parts = $status -split '\|'
        if ($parts[0] -eq "running" -and ($parts[1] -eq "healthy" -or $parts[1] -eq "none")) {
            Pass "Container '$svc' is running (health: $($parts[1]))."
        } else {
            Warn "Container '$svc' state=$($parts[0]), health=$($parts[1])."
        }
    } else {
        Warn "Container '$svc' is not started yet."
    }
}

# 5. CLI tools inside platform-jenkins (if running)
$jenkinsRunning = docker inspect --format '{{.State.Running}}' platform-jenkins 2>$null
if ($LASTEXITCODE -eq 0 -and $jenkinsRunning -eq "true") {
    foreach ($tool in @("docker", "jq", "curl")) {
        $null = docker exec platform-jenkins sh -c "command -v $tool >/dev/null 2>&1" 2>$null
        if ($LASTEXITCODE -eq 0) {
            Pass "CLI '$tool' is available inside platform-jenkins."
        } else {
            Fail "CLI '$tool' is missing inside platform-jenkins. Rebuild with: docker compose --env-file .env -f platform/jenkins/docker-compose.yml up -d --build"
        }
    }
    $null = docker exec platform-jenkins sh -c "command -v trivy >/dev/null 2>&1" 2>$null
    if ($LASTEXITCODE -eq 0) {
        Pass "Optional CLI 'trivy' is available inside platform-jenkins."
    } else {
        Warn "Optional CLI 'trivy' is not installed in platform-jenkins (ENABLE_TRIVY_SCAN must remain false)."
    }

    $null = docker exec platform-jenkins curl -fsSI --max-time 5 https://api.github.com 2>$null
    if ($LASTEXITCODE -eq 0) {
        Pass "platform-jenkins can reach https://api.github.com."
    } else {
        Warn "platform-jenkins cannot reach https://api.github.com (check container DNS/firewall/proxy)."
    }
}

# 6. Host GitHub HTTPS connectivity
try {
    $resp = Invoke-WebRequest -Uri "https://api.github.com" -Method Head -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
    if ($resp.StatusCode -ge 200 -and $resp.StatusCode -lt 400) {
        Pass "Host can reach https://api.github.com (HTTP $($resp.StatusCode))."
    } else {
        Warn "Host returned HTTP $($resp.StatusCode) for https://api.github.com."
    }
} catch {
    Warn "Host cannot reach https://api.github.com (check proxy/firewall/DNS)."
}

Write-Host "=== Summary: Failures=$Failures, Warnings=$Warnings ===" -ForegroundColor Cyan
if ($Failures -gt 0) {
    exit 1
}
exit 0
