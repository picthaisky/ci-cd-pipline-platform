#!/usr/bin/env bash
# ==============================================================================
# One-Time Harbor Config & Secret Generator (for Portainer Combined CI/CD Stack)
# Runs official goharbor/prepare container to generate /opt/harbor/common/config
# and /data/harbor/secret, then prints Portainer Environment variables to paste.
# ==============================================================================

set -euo pipefail

HARBOR_DIR="/opt/harbor"
DATA_DIR="/data/harbor"
HARBOR_VERSION="v2.11.1"
HARBOR_YML=""

usage() {
  cat <<'EOF'
Usage: sudo bash prepare-harbor.sh [options]
  --harbor-dir <path>   Host directory for Harbor configs (default: /opt/harbor)
  --data-dir <path>     Host directory for Harbor persistent data (default: /data/harbor)
  --version <tag>       Harbor version tag (default: v2.11.1)
  --harbor-yml <path>   Path to harbor.yml (default: <harbor-dir>/harbor.yml)
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --harbor-dir)
      HARBOR_DIR="$2"
      shift 2
      ;;
    --data-dir)
      DATA_DIR="$2"
      shift 2
      ;;
    --version)
      HARBOR_VERSION="$2"
      shift 2
      ;;
    --harbor-yml)
      HARBOR_YML="$2"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "ERROR: Unknown option: $1" >&2
      usage >&2
      exit 1
      ;;
  esac
done

if [[ -z "$HARBOR_YML" ]]; then
  HARBOR_YML="${HARBOR_DIR}/harbor.yml"
fi

if [[ ! -f "$HARBOR_YML" ]]; then
  echo "ERROR: '${HARBOR_YML}' not found." >&2
  echo "Copy platform/harbor/harbor.yml.example to '${HARBOR_YML}' and update hostname & passwords first." >&2
  exit 1
fi

if grep -q "CHANGE_ME_" "$HARBOR_YML"; then
  echo "ERROR: '${HARBOR_YML}' still contains CHANGE_ME_ placeholders. Please set real passwords first." >&2
  exit 1
fi

mkdir -p "${HARBOR_DIR}/common/config" "${DATA_DIR}"

echo "=== Running goharbor/prepare:${HARBOR_VERSION} ==="
docker run --rm \
  -v "${HARBOR_YML}:/input/harbor.yml" \
  -v "${DATA_DIR}:/data" \
  -v "${HARBOR_DIR}:/compose_location" \
  -v "${HARBOR_DIR}/common/config:/config" \
  -v /:/hostfs \
  "goharbor/prepare:${HARBOR_VERSION}" prepare

CORE_ENV="${HARBOR_DIR}/common/config/core/env"
if [[ ! -f "$CORE_ENV" ]]; then
  echo "ERROR: Expected generated file '${CORE_ENV}' was not created." >&2
  exit 1
fi

get_env_val() {
  local key="$1"
  grep -E "^${key}=" "$CORE_ENV" | head -n 1 | cut -d= -f2- || true
}

EXT_ENDPOINT="$(get_env_val EXT_ENDPOINT)"
HARBOR_ADMIN_PASS="$(get_env_val HARBOR_ADMIN_PASSWORD)"
HARBOR_DB_PASS="$(get_env_val POSTGRESQL_PASSWORD)"
HARBOR_CORE_SEC="$(get_env_val CORE_SECRET)"
HARBOR_JOB_SEC="$(get_env_val JOBSERVICE_SECRET)"
HARBOR_CSRF="$(get_env_val CSRF_KEY)"
HARBOR_REG_PASS="$(get_env_val REGISTRY_CREDENTIAL_PASSWORD)"

cat <<EOF

================================================================================
Harbor configs generated successfully!
  Config directory : ${HARBOR_DIR}/common/config
  Data directory   : ${DATA_DIR}

Paste the block below into Portainer CE UI:
  Stacks -> ci-cd-pipline-platform -> Environment variables -> Advanced mode
(Keep these secrets private — NEVER commit them to Git / platform/stack.env)
--------------------------------------------------------------------------------
JENKINS_ADMIN_PASSWORD=CHANGE_TO_YOUR_JENKINS_PASSWORD
HARBOR_EXT_ENDPOINT=${EXT_ENDPOINT}
HARBOR_ADMIN_PASSWORD=${HARBOR_ADMIN_PASS}
HARBOR_DB_PASSWORD=${HARBOR_DB_PASS}
HARBOR_CORE_SECRET=${HARBOR_CORE_SEC}
HARBOR_JOBSERVICE_SECRET=${HARBOR_JOB_SEC}
HARBOR_CSRF_KEY=${HARBOR_CSRF}
HARBOR_REGISTRY_PASSWORD=${HARBOR_REG_PASS}
================================================================================
EOF
