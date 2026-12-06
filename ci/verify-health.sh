#!/usr/bin/env bash
# ==============================================================================
# Post-Deployment Service Health Verification Script
# Exits 0 on HTTP 2xx within retry window; exits 1 on failure (triggers rollback).
# ==============================================================================

set -euo pipefail

HEALTH_URL="${HEALTH_URL:-}"
RETRIES="${RETRIES:-12}"
INTERVAL="${INTERVAL:-5}"
TIMEOUT="${TIMEOUT:-5}"
INSECURE_FLAG=""

usage() {
  cat <<'EOF'
Usage: verify-health.sh --url <health_url> [--retries 12] [--interval 5] [--timeout 5] [--insecure]
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --url)
      HEALTH_URL="$2"
      shift 2
      ;;
    --retries)
      RETRIES="$2"
      shift 2
      ;;
    --interval)
      INTERVAL="$2"
      shift 2
      ;;
    --timeout)
      TIMEOUT="$2"
      shift 2
      ;;
    --insecure)
      INSECURE_FLAG="-k"
      shift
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

if [[ -z "$HEALTH_URL" ]]; then
  echo "ERROR: --url is required." >&2
  exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
  echo "ERROR: Required CLI tool 'curl' is not installed." >&2
  exit 1
fi

CURL_ARGS=(-s -o /dev/null -w "%{http_code}" --max-time "$TIMEOUT")
if [[ -n "$INSECURE_FLAG" ]]; then
  CURL_ARGS+=(-k)
fi

echo "Verifying service health at: ${HEALTH_URL} (max ${RETRIES} attempts, ${INTERVAL}s interval)"

for ((i = 1; i <= RETRIES; i++)); do
  HTTP_CODE="$(curl "${CURL_ARGS[@]}" "$HEALTH_URL" || echo "000")"
  if [[ "$HTTP_CODE" =~ ^2[0-9]{2}$ ]]; then
    echo "[SUCCESS] Service is healthy (HTTP ${HTTP_CODE}) on attempt ${i}/${RETRIES}."
    exit 0
  fi
  echo "[WAIT] Attempt ${i}/${RETRIES}: HTTP ${HTTP_CODE}. Retrying in ${INTERVAL}s..."
  if (( i < RETRIES )); then
    sleep "$INTERVAL"
  fi
done

echo "[ERROR] Service failed health verification at ${HEALTH_URL} after ${RETRIES} attempts." >&2
exit 1
