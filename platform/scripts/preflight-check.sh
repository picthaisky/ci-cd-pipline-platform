#!/usr/bin/env bash
# ==============================================================================
# Foundational CI/CD Platform — Preflight Readiness Check (Bash)
# Verifies Docker daemon, networks, .env, Jenkins/Portainer containers, and CLIs.
# ==============================================================================

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"

FAILURES=0
WARNINGS=0

pass() { printf '[PASS] %s\n' "$1"; }
warn() { printf '[WARN] %s\n' "$1"; WARNINGS=$((WARNINGS + 1)); }
fail() { printf '[FAIL] %s\n' "$1"; FAILURES=$((FAILURES + 1)); }

echo "=== Foundational CI/CD Platform Preflight Check ==="

# 1. Docker daemon
if docker info --format '{{.ServerVersion}}' >/dev/null 2>&1; then
  pass "Docker daemon is reachable."
else
  fail "Docker daemon is not running or not reachable."
fi

# 2. Required Docker networks
for net in management-net app-net; do
  if docker network inspect "$net" >/dev/null 2>&1; then
    pass "Docker network '${net}' exists."
  else
    fail "Docker network '${net}' is missing. Run: ./platform/networks/create-networks.sh"
  fi
done

# 3. .env file & placeholder check
if [[ -f "${REPO_ROOT}/.env" ]]; then
  pass ".env file found at ${REPO_ROOT}/.env."
  if grep -q "CHANGE_ME_" "${REPO_ROOT}/.env"; then
    warn ".env still contains CHANGE_ME_ placeholder values. Update before starting services."
  fi
else
  warn ".env file not found. Copy .env.example to .env before starting Jenkins/Portainer."
fi

# 4. Containers & health
for svc in platform-jenkins platform-portainer; do
  if status="$(docker inspect --format '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$svc" 2>/dev/null)"; then
    state="${status%%|*}"
    health="${status##*|}"
    if [[ "$state" == "running" && ( "$health" == "healthy" || "$health" == "none" ) ]]; then
      pass "Container '${svc}' is running (health: ${health})."
    else
      warn "Container '${svc}' state=${state}, health=${health}."
    fi
  else
    warn "Container '${svc}' is not started yet."
  fi
done

# 5. CLI tools inside platform-jenkins (if running)
if [[ "$(docker inspect --format '{{.State.Running}}' platform-jenkins 2>/dev/null || echo false)" == "true" ]]; then
  for tool in docker jq curl; do
    if docker exec platform-jenkins sh -c "command -v ${tool} >/dev/null 2>&1" >/dev/null 2>&1; then
      pass "CLI '${tool}' is available inside platform-jenkins."
    else
      fail "CLI '${tool}' is missing inside platform-jenkins. Rebuild with: docker compose --env-file .env -f platform/jenkins/docker-compose.yml up -d --build"
    fi
  done
  if docker exec platform-jenkins sh -c "command -v trivy >/dev/null 2>&1" >/dev/null 2>&1; then
    pass "Optional CLI 'trivy' is available inside platform-jenkins."
  else
    warn "Optional CLI 'trivy' is not installed in platform-jenkins (ENABLE_TRIVY_SCAN must remain false)."
  fi
  if docker exec platform-jenkins curl -fsSI --max-time 5 https://api.github.com >/dev/null 2>&1; then
    pass "platform-jenkins can reach https://api.github.com."
  else
    warn "platform-jenkins cannot reach https://api.github.com (check container DNS/firewall/proxy)."
  fi
fi

# 6. Host GitHub HTTPS connectivity
if curl -fsSI --max-time 5 https://api.github.com >/dev/null 2>&1; then
  pass "Host can reach https://api.github.com."
else
  warn "Host cannot reach https://api.github.com (check proxy/firewall/DNS)."
fi

echo "=== Summary: Failures=${FAILURES}, Warnings=${WARNINGS} ==="
if (( FAILURES > 0 )); then
  exit 1
fi
exit 0
