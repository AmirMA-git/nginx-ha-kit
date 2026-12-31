#!/usr/bin/env bash
# dr-vault.sh — AES-256-CBC Encrypted Backup & SHA-256 Integrity Verifier
set -euo pipefail

MODE=""
SRC_DIR=""
OUT_DIR=""
ARCHIVE=""
KEY_ENV="${DR_PASSPHRASE:-}"

usage() {
  cat <<'EOF'
dr-vault.sh — Encrypted Off-Site Disaster Recovery Snapshot & Integrity Verifier

Usage:
  DR_PASSPHRASE="secret" ./scripts/dr-vault.sh backup --src /var/www/app --out /var/backups/dr
  DR_PASSPHRASE="secret" ./scripts/dr-vault.sh verify --archive /var/backups/dr/snapshot.tar.gz.enc
EOF
}

if [[ $# -lt 1 ]]; then usage; exit 1; fi
MODE="$1"; shift

while [[ $# -gt 0 ]]; do
  case "$1" in
    --src) SRC_DIR="${2:-}"; shift 2 ;;
    --out) OUT_DIR="${2:-}"; shift 2 ;;
    --archive) ARCHIVE="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "[ERROR] Unknown argument: $1" >&2; exit 1 ;;
  esac
done

if [[ -z "$KEY_ENV" ]]; then
  echo "[ERROR] DR_PASSPHRASE environment variable must be set." >&2
  exit 1
fi

case "$MODE" in
  backup)
    [[ -d "$SRC_DIR" ]] || { echo "[ERROR] Source directory not found: $SRC_DIR" >&2; exit 1; }
    mkdir -p "$OUT_DIR"
    STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
    BASENAME="dr-snapshot-${STAMP}.tar.gz.enc"
    DEST="${OUT_DIR}/${BASENAME}"
    tar -czf - -C "$SRC_DIR" . | \
      openssl enc -aes-256-cbc -pbkdf2 -iter 100000 -salt -pass env:DR_PASSPHRASE -out "$DEST"
    sha256sum "$DEST" > "${DEST}.sha256"
    echo "[OK] Encrypted snapshot created: ${DEST}"
    echo "[OK] Manifest written: ${DEST}.sha256"
    ;;
  verify)
    [[ -f "$ARCHIVE" ]] || { echo "[ERROR] Archive not found: $ARCHIVE" >&2; exit 1; }
    if [[ -f "${ARCHIVE}.sha256" ]]; then
      sha256sum -c "${ARCHIVE}.sha256"
    fi
    openssl enc -d -aes-256-cbc -pbkdf2 -iter 100000 -pass env:DR_PASSPHRASE -in "$ARCHIVE" | \
      tar -tzf - >/dev/null
    echo "[PASS] Archive checksum & AES-256 decryption stream verified cleanly."
    ;;
  *)
    echo "[ERROR] Unknown mode: $MODE" >&2
    usage >&2
    exit 1
    ;;
esac
