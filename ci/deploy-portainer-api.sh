#!/usr/bin/env bash
# ==============================================================================
# Deploy / Update a Portainer CE Stack via HTTP API (Immutable IMAGE_REF)
# Supports saving previous IMAGE_REF for automated rollback on health failure.
# ==============================================================================

set -euo pipefail

PORTAINER_URL="${PORTAINER_URL:-}"
PORTAINER_API_KEY="${PORTAINER_API_KEY:-}"
ENDPOINT_ID="${PORTAINER_ENDPOINT_ID:-}"
STACK_ID="${PORTAINER_STACK_ID:-}"
IMAGE_REF="${IMAGE_REF:-}"
SAVE_PREV_FILE=""
INSECURE_FLAG=""

usage() {
  cat <<'EOF'
Usage: deploy-portainer-api.sh [options]
  --portainer-url <url>     Portainer base URL (or env PORTAINER_URL)
  --api-key <key>           Portainer API key (prefer env PORTAINER_API_KEY)
  --endpoint-id <id>        Portainer endpoint ID (or env PORTAINER_ENDPOINT_ID)
  --stack-id <id>           Portainer stack ID (or env PORTAINER_STACK_ID)
  --image-ref <ref>         Full image reference with tag or @sha256 digest (or env IMAGE_REF)
  --save-prev-file <path>   Optional path to save previous IMAGE_REF before update
  --insecure                Pass -k to curl for self-signed lab TLS certificates
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --portainer-url)
      PORTAINER_URL="$2"
      shift 2
      ;;
    --api-key)
      PORTAINER_API_KEY="$2"
      shift 2
      ;;
    --endpoint-id)
      ENDPOINT_ID="$2"
      shift 2
      ;;
    --stack-id)
      STACK_ID="$2"
      shift 2
      ;;
    --image-ref)
      IMAGE_REF="$2"
      shift 2
      ;;
    --save-prev-file)
      SAVE_PREV_FILE="$2"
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

for cmd in curl jq; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "ERROR: Required CLI tool '$cmd' is not installed on the Jenkins agent." >&2
    exit 1
  fi
done

if [[ -z "$PORTAINER_URL" || -z "$PORTAINER_API_KEY" || -z "$ENDPOINT_ID" || -z "$STACK_ID" || -z "$IMAGE_REF" ]]; then
  echo "ERROR: Missing required arguments/environment variables (PORTAINER_URL, PORTAINER_API_KEY, ENDPOINT_ID, STACK_ID, IMAGE_REF)." >&2
  exit 1
fi

PORTAINER_URL="${PORTAINER_URL%/}"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

CURL_COMMON=(-sS)
if [[ -n "$INSECURE_FLAG" ]]; then
  CURL_COMMON+=(-k)
fi

echo "Fetching current Portainer stack metadata (stackId=${STACK_ID}, endpointId=${ENDPOINT_ID})..."
STACK_RESP_FILE="${TMP_DIR}/stack.json"
STACK_HTTP="$(curl "${CURL_COMMON[@]}" -o "$STACK_RESP_FILE" -w "%{http_code}" \
  -H "X-API-Key: ${PORTAINER_API_KEY}" \
  "${PORTAINER_URL}/api/stacks/${STACK_ID}")"

if [[ "$STACK_HTTP" -lt 200 || "$STACK_HTTP" -ge 300 ]]; then
  echo "ERROR: Failed to fetch stack metadata (HTTP ${STACK_HTTP})." >&2
  cat "$STACK_RESP_FILE" >&2 || true
  exit 1
fi

if [[ -n "$SAVE_PREV_FILE" ]]; then
  PREV_IMAGE_REF="$(jq -r '(.Env // []) | map(select(.name == "IMAGE_REF")) | .[0].value // empty' "$STACK_RESP_FILE")"
  if [[ -n "$PREV_IMAGE_REF" ]]; then
    printf '%s\n' "$PREV_IMAGE_REF" > "$SAVE_PREV_FILE"
    echo "Saved previous IMAGE_REF for rollback: ${PREV_IMAGE_REF}"
  else
    echo "Note: No existing IMAGE_REF found in Portainer stack env."
  fi
fi

echo "Fetching stack compose file content..."
FILE_RESP_FILE="${TMP_DIR}/stack-file.json"
FILE_HTTP="$(curl "${CURL_COMMON[@]}" -o "$FILE_RESP_FILE" -w "%{http_code}" \
  -H "X-API-Key: ${PORTAINER_API_KEY}" \
  "${PORTAINER_URL}/api/stacks/${STACK_ID}/file")"

if [[ "$FILE_HTTP" -lt 200 || "$FILE_HTTP" -ge 300 ]]; then
  echo "ERROR: Failed to fetch stack file content (HTTP ${FILE_HTTP})." >&2
  cat "$FILE_RESP_FILE" >&2 || true
  exit 1
fi

PAYLOAD_FILE="${TMP_DIR}/update-payload.json"
jq -n \
  --slurpfile stack "$STACK_RESP_FILE" \
  --slurpfile file "$FILE_RESP_FILE" \
  --arg image_ref "$IMAGE_REF" \
  '{
    stackFileContent: ($file[0].StackFileContent // ""),
    env: (
      (($stack[0].Env // []) | map(select(.name != "IMAGE_REF")))
      + [{ name: "IMAGE_REF", value: $image_ref }]
    ),
    prune: false,
    pullImage: true
  }' > "$PAYLOAD_FILE"

echo "Updating Portainer stack ${STACK_ID} with IMAGE_REF=${IMAGE_REF}..."
PUT_RESP_FILE="${TMP_DIR}/put-response.json"
PUT_HTTP="$(curl "${CURL_COMMON[@]}" -o "$PUT_RESP_FILE" -w "%{http_code}" \
  -X PUT \
  -H "X-API-Key: ${PORTAINER_API_KEY}" \
  -H "Content-Type: application/json" \
  -d "@${PAYLOAD_FILE}" \
  "${PORTAINER_URL}/api/stacks/${STACK_ID}?endpointId=${ENDPOINT_ID}")"

if [[ "$PUT_HTTP" -ne 200 && "$PUT_HTTP" -ne 204 ]]; then
  echo "ERROR: Portainer stack update failed (HTTP ${PUT_HTTP})." >&2
  cat "$PUT_RESP_FILE" >&2 || true
  exit 1
fi

echo "Portainer stack ${STACK_ID} updated successfully (HTTP ${PUT_HTTP})."
