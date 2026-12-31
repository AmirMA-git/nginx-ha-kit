#!/usr/bin/env bash
# ha-switch.sh — Zero-Downtime Blue/Green Nginx Upstream Cutover with Health Gate & Rollback
set -euo pipefail

UPSTREAM_DIR="${HA_UPSTREAM_DIR:-/etc/nginx/upstreams}"
ACTIVE_LINK="${UPSTREAM_DIR}/active.conf"
HEALTH_PATH="${HA_HEALTH_PATH:-/healthz}"
DRY_RUN=0
TARGET=""
PROBE_URL=""

usage() {
  cat <<'EOF'
ha-switch.sh — Atomic Blue/Green Cutover CLI for High-Availability Linux Nodes

Usage:
  ./scripts/ha-switch.sh --target <blue|green> --probe-url <http://127.0.0.1:8081/healthz> [--dry-run]
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --target) TARGET="${2:-}"; shift 2 ;;
    --probe-url) PROBE_URL="${2:-}"; shift 2 ;;
    --upstream-dir) UPSTREAM_DIR="${2:-}"; ACTIVE_LINK="${UPSTREAM_DIR}/active.conf"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[ERROR] Unknown argument: $1" >&2; usage >&2; exit 1 ;;
  esac
done

if [[ "$TARGET" != "blue" && "$TARGET" != "green" ]]; then
  echo "[ERROR] --target must be 'blue' or 'green'." >&2
  exit 1
fi

CANDIDATE_CONF="${UPSTREAM_DIR}/${TARGET}.conf"
if [[ ! -f "$CANDIDATE_CONF" ]]; then
  echo "[ERROR] Candidate upstream config missing: $CANDIDATE_CONF" >&2
  exit 1
fi

if [[ -n "$PROBE_URL" ]]; then
  echo "[PROBE] Verifying candidate health at ${PROBE_URL}..."
  if ! curl -fsS --max-time 5 "$PROBE_URL" >/dev/null; then
    echo "[ABORT] Candidate health check failed. Active traffic untouched." >&2
    exit 2
  fi
  echo "[PROBE] Candidate healthy."
fi

PREV_TARGET=""
if [[ -L "$ACTIVE_LINK" ]]; then
  PREV_TARGET="$(readlink "$ACTIVE_LINK")"
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  echo "[DRY-RUN] Would atomically link ${ACTIVE_LINK} -> ${CANDIDATE_CONF} and reload nginx."
  exit 0
fi

ln -sfn "$CANDIDATE_CONF" "${ACTIVE_LINK}.next"
mv -Tf "${ACTIVE_LINK}.next" "$ACTIVE_LINK"

if command -v nginx >/dev/null 2>&1; then
  if ! nginx -t >/dev/null 2>&1; then
    echo "[ROLLBACK] nginx -t failed; reverting active symlink." >&2
    if [[ -n "$PREV_TARGET" ]]; then
      ln -sfn "$PREV_TARGET" "$ACTIVE_LINK"
    fi
    exit 3
  fi
  nginx -s reload
  echo "[OK] Reloaded nginx -> active slot is now '${TARGET}'."
else
  echo "[OK] Updated symlink ${ACTIVE_LINK} -> ${CANDIDATE_CONF} (nginx binary not present)."
fi
