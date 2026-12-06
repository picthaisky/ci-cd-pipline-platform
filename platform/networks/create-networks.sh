#!/usr/bin/env bash
# ==============================================================================
# Foundational CI/CD Platform — Network Provisioning Script (Bash)
# Creates 2 isolated Docker bridge networks: management-net & app-net
# ==============================================================================

set -euo pipefail

NETWORKS=(
  "management-net:172.28.10.0/24"
  "app-net:172.28.20.0/24"
)

echo "=== Provisioning Foundational CI/CD Networks ==="

for item in "${NETWORKS[@]}"; do
  NET_NAME="${item%%:*}"
  SUBNET="${item##*:}"

  if docker network inspect "$NET_NAME" >/dev/null 2>&1; then
    echo "[OK] Network '$NET_NAME' already exists."
  else
    echo "[CREATE] Creating '$NET_NAME' ($SUBNET)..."
    docker network create \
      --driver bridge \
      --subnet "$SUBNET" \
      --opt "com.docker.network.bridge.name=br-$NET_NAME" \
      "$NET_NAME"
    echo "[SUCCESS] Network '$NET_NAME' created."
  fi
done

echo "=== Network Verification ==="
docker network ls --filter "name=-net"
