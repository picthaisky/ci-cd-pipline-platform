<#
.SYNOPSIS
    Scaffolds a Foundational CI/CD pipeline (no SonarQube) into a target project repository.
.DESCRIPTION
    Generates Jenkinsfile (UTF-8 without BOM), docker-compose.yml, stack.env.example,
    and .dockerignore for GitHub -> Jenkins -> Harbor -> Portainer CE.
.PARAMETER TargetRepoPath
    Absolute path to the target project directory.
.PARAMETER AppName
    Application/image name in Harbor (e.g., 'fastapi-demo').
.PARAMETER AppDir
    Subdirectory containing application code (defaults to '.').
.PARAMETER HarborHost
    Harbor registry hostname (defaults to 'harbor.example.local').
.PARAMETER HarborProject
    Harbor project name (defaults to 'apps').
.PARAMETER AppPort
    Published host port (defaults to 8000).
.PARAMETER ContainerPort
    Internal container listening port (defaults to 8000).
.EXAMPLE
    .\init-basic-project.ps1 -TargetRepoPath "D:\GitHub\my-api" -AppName "my-api" -AppPort 8000
#>

param(
    [Parameter(Mandatory = $true)]
    [string]$TargetRepoPath,

    [Parameter(Mandatory = $true)]
    [string]$AppName,

    [string]$AppDir = ".",
    [string]$HarborHost = "harbor.example.local",
    [string]$HarborProject = "apps",
    [int]$AppPort = 8000,
    [int]$ContainerPort = 8000
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $TargetRepoPath)) {
    throw "Target repository path '$TargetRepoPath' does not exist."
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Definition
$Utf8NoBom = New-Object System.Text.UTF8Encoding $false

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "Foundational CI/CD Scaffolder (No SonarQube)" -ForegroundColor Cyan
Write-Host "Target Path    : $TargetRepoPath" -ForegroundColor Yellow
Write-Host "App Name       : $AppName" -ForegroundColor Yellow
Write-Host "Harbor Target  : $HarborHost/$HarborProject/$AppName" -ForegroundColor Yellow
Write-Host "Ports          : ${AppPort}:${ContainerPort}" -ForegroundColor Yellow
Write-Host "==========================================================" -ForegroundColor Cyan

# 1. Jenkinsfile (UTF-8 without BOM)
$jf = [System.IO.File]::ReadAllText((Join-Path $ScriptDir "Jenkinsfile.basic"), [System.Text.Encoding]::UTF8)
$jf = $jf.Replace("{{APP_NAME}}", $AppName)
$jf = $jf.Replace("{{APP_DIR}}", $AppDir)
$jf = $jf.Replace("{{HARBOR_HOST}}", $HarborHost)
$jf = $jf.Replace("{{HARBOR_PROJECT}}", $HarborProject)
$jf = $jf.Replace("{{APP_PORT}}", "$AppPort")
$jf = $jf.Replace("{{CONTAINER_PORT}}", "$ContainerPort")
[System.IO.File]::WriteAllText((Join-Path $TargetRepoPath "Jenkinsfile"), $jf, $Utf8NoBom)
Write-Host "[OK] Created Jenkinsfile (UTF-8 No BOM)" -ForegroundColor Green

# 2. docker-compose.yml
$dc = [System.IO.File]::ReadAllText((Join-Path $ScriptDir "docker-compose.app.yml"), [System.Text.Encoding]::UTF8)
[System.IO.File]::WriteAllText((Join-Path $TargetRepoPath "docker-compose.yml"), $dc, $Utf8NoBom)
Write-Host "[OK] Created docker-compose.yml" -ForegroundColor Green

# 3. stack.env.example
$se = [System.IO.File]::ReadAllText((Join-Path $ScriptDir "stack.env.example"), [System.Text.Encoding]::UTF8)
$se = $se.Replace("my-app", $AppName)
$se = $se.Replace("harbor.example.local", $HarborHost)
$se = $se.Replace("/apps/", "/$HarborProject/")
$se = $se.Replace("APP_PORT=8000", "APP_PORT=$AppPort")
$se = $se.Replace("CONTAINER_PORT=8000", "CONTAINER_PORT=$ContainerPort")
[System.IO.File]::WriteAllText((Join-Path $TargetRepoPath "stack.env.example"), $se, $Utf8NoBom)
Write-Host "[OK] Created stack.env.example" -ForegroundColor Green

# 4. .dockerignore
$di = [System.IO.File]::ReadAllText((Join-Path $ScriptDir ".dockerignore"), [System.Text.Encoding]::UTF8)
[System.IO.File]::WriteAllText((Join-Path $TargetRepoPath ".dockerignore"), $di, $Utf8NoBom)
Write-Host "[OK] Created .dockerignore" -ForegroundColor Green

Write-Host "Done! Note: Ensure ci/deploy-portainer-api.sh and ci/verify-health.sh are accessible in your repo." -ForegroundColor Cyan
