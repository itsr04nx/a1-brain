#!/usr/bin/env bash
# /usr/local/bin/backup-ai-gateway-db.sh (runs on micro-1, home of ai-gateway)
# Standardised SQLite backup for the AI Gateway database:
#   - consistent online snapshot via Python sqlite3 backup API (WAL-safe)
#   - PRAGMA quick_check on the snapshot before archiving
#   - tar.zst (zstd -T0 -9) + adjacent .sha256, atomic rename, 0640 perms
#   - retains latest KEEP (default 14) archives + latest symlink
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH

DB="${GATEWAY_DB:-/home/ubuntu/ai-gateway/data/gateway.db}"
BACKUP_DIR="${GATEWAY_BACKUP_DIR:-/home/ubuntu/Backups/ai-gateway}"
LOG="/var/log/ai-gateway-db-backup.log"
KEEP="${KEEP:-14}"
STAMP=$(date -u +%Y%m%dT%H%M%SZ)

mkdir -p "$BACKUP_DIR"
chmod 750 "$BACKUP_DIR"
chown ubuntu:ubuntu "$BACKUP_DIR" 2>/dev/null || true
if [ -f "$LOG" ] && [ "$(stat -c%s "$LOG" 2>/dev/null || echo 0)" -gt 2097152 ]; then
  : > "$LOG"
fi
exec >>"$LOG" 2>&1

echo "=================================================="
echo "=== AI Gateway DB backup started: $(date -Is) ==="
echo "=================================================="

if [ ! -f "$DB" ]; then
  echo "ERROR: database not found: $DB"
  exit 1
fi

TMPDIR=$(mktemp -d /tmp/ai-gateway-db-backup.XXXXXX)
trap 'rm -rf "$TMPDIR"' EXIT
SNAP="$TMPDIR/gateway.db"

python3 - "$DB" "$SNAP" <<'PY'
import sqlite3, sys
src_path, dst_path = sys.argv[1], sys.argv[2]
src = sqlite3.connect(f"file:{src_path}?mode=ro", uri=True, timeout=30)
dst = sqlite3.connect(dst_path)
try:
    with dst:
        src.backup(dst, pages=1000, sleep=0.05)
finally:
    src.close()
try:
    check = dst.execute("PRAGMA quick_check").fetchall()
finally:
    dst.close()
if check != [("ok",)]:
    raise SystemExit(f"quick_check failed: {check[:5]}")
PY

ARCHIVE="$BACKUP_DIR/gateway_${STAMP}.tar.zst"
BASE=$(basename "$ARCHIVE")
TMP_ARCHIVE="$BACKUP_DIR/.${BASE}.tmp.$$"
rm -f "$TMP_ARCHIVE"
tar -C "$TMPDIR" -I "zstd -T0 -9" -cf "$TMP_ARCHIVE" gateway.db

if ! zstd -t -q "$TMP_ARCHIVE" >/dev/null 2>&1; then
  echo "ERROR: archive integrity test failed; leaving no partial archive"
  rm -f "$TMP_ARCHIVE"
  exit 1
fi
mv -f "$TMP_ARCHIVE" "$ARCHIVE"
( cd "$BACKUP_DIR" && sha256sum "$BASE" > "${BASE}.sha256" )
chmod 640 "$ARCHIVE" "${ARCHIVE}.sha256"
chown ubuntu:ubuntu "$ARCHIVE" "${ARCHIVE}.sha256" 2>/dev/null || true
ln -sfn "$ARCHIVE" "$BACKUP_DIR/gateway_latest.tar.zst"
chown -h ubuntu:ubuntu "$BACKUP_DIR/gateway_latest.tar.zst" 2>/dev/null || true
( cd "$BACKUP_DIR" && sha256sum -c "${BASE}.sha256" )
echo "SUCCESS: created $ARCHIVE ($(stat -c%s "$ARCHIVE") bytes) + sha256"

ls -1t "$BACKUP_DIR"/gateway_[0-9]*T[0-9]*Z.tar.zst 2>/dev/null | tail -n +$((KEEP + 1)) | while read -r old; do
  rm -f "$old" "${old}.sha256"
  echo "Pruned old AI Gateway DB backup: $old"
done
find "$BACKUP_DIR" -maxdepth 1 -name '.*.tar.zst.tmp.*' -mmin +60 -delete 2>/dev/null || true

echo "=== AI Gateway DB backup completed: $(date -Is) ==="
