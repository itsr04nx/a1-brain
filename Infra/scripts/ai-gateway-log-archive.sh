#!/usr/bin/env bash
set -euo pipefail

[ -r /etc/default/ai-gateway-archive ] && . /etc/default/ai-gateway-archive

GW_URL="${GW_URL:-http://100.100.224.19:4000}"
SECRET_FILE="${SECRET_FILE:-/etc/opencode-gateway-sync.secret}"
HOT_RETENTION_DAYS="${HOT_RETENTION_DAYS:-30}"
SNAPSHOT_IF_EMPTY="${SNAPSHOT_IF_EMPTY:-1}"
FREEZE_HOST="${FREEZE_HOST:-micro-2}"
FREEZE_SSH_CONFIG="${FREEZE_SSH_CONFIG:-/home/ubuntu/.ssh/config}"
FREEZE_BASE_DIR="${FREEZE_BASE_DIR:-/home/ubuntu/Frozen-Archives/ai-gateway}"
KEEP_SNAPSHOTS="${KEEP_SNAPSHOTS:-4}"

SEC=$(tr -d "[:space:]" < "$SECRET_FILE")
STAMP=$(date -u +%Y%m%d_%H%M%SZ)
YM=$(date -u +%Y-%m)
STAGE=$(mktemp -d /tmp/ai-gw-archive.XXXXXX)
trap 'rm -rf "$STAGE"' EXIT

echo "[$(date -Is)] Exporting ai-gateway logs (older_than_days=${HOT_RETENTION_DAYS}, snapshot_if_empty=${SNAPSHOT_IF_EMPTY})..."

META=$(python3 - "$GW_URL" "$SEC" "$HOT_RETENTION_DAYS" "$SNAPSHOT_IF_EMPTY" "$STAGE" <<'PY'
import json, os, sys, urllib.request

gw_url, sec, days, snap, stage = sys.argv[1], sys.argv[2], int(sys.argv[3]), bool(int(sys.argv[4])), sys.argv[5]
req = urllib.request.Request(
    f"{gw_url}/internal/archive-export",
    data=json.dumps({"older_than_days": days, "snapshot_if_empty": snap}).encode(),
    headers={"Content-Type": "application/json", "X-Sync-Secret": sec},
)
with urllib.request.urlopen(req, timeout=60) as r:
    res = json.loads(r.read())

if not res.get("ok"):
    raise RuntimeError(f"archive-export failed: {res}")

with open(os.path.join(stage, "events.csv"), "w") as f:
    f.write(res.get("events_csv", ""))
with open(os.path.join(stage, "events.jsonl"), "w") as f:
    f.write(res.get("events_jsonl", ""))
with open(os.path.join(stage, "summary.json"), "w") as f:
    json.dump(res.get("summary", {}), f, indent=2)

print(json.dumps({
    "mode": res["mode"],
    "exported_count": res["exported_count"],
    "prunable_count": res["prunable_count"],
    "max_prunable_id": res["max_prunable_id"],
    "cutoff_ts": res["cutoff_ts"],
    "db_size_bytes": res["db_size_bytes"],
}))
PY
)

MODE=$(python3 -c "import json,sys; print(json.loads(sys.argv[1])['mode'])" "$META")
EXPORTED=$(python3 -c "import json,sys; print(json.loads(sys.argv[1])['exported_count'])" "$META")
PRUNABLE=$(python3 -c "import json,sys; print(json.loads(sys.argv[1])['prunable_count'])" "$META")
MAX_ID=$(python3 -c "import json,sys; print(json.loads(sys.argv[1])['max_prunable_id'])" "$META")
CUTOFF_TS=$(python3 -c "import json,sys; print(json.loads(sys.argv[1])['cutoff_ts'])" "$META")

if [ "$EXPORTED" -eq 0 ] && [ "$PRUNABLE" -eq 0 ]; then
  echo "[$(date -Is)] Nothing to archive (0 exported rows). Done."
  exit 0
fi

# Capture container stdout logs tail alongside DB audit export
ssh -F "$FREEZE_SSH_CONFIG" -n micro-1 'sudo docker logs --tail 2000 ai-gateway 2>&1' > "${STAGE}/ai-gateway-container.log" || true

BUNDLE_NAME="ai-gateway-logs_${MODE}_${STAMP}.tar.zst"
BUNDLE_PATH="${STAGE}/${BUNDLE_NAME}"
SHA_NAME="${BUNDLE_NAME}.sha256"
SHA_PATH="${STAGE}/${SHA_NAME}"

tar -C "$STAGE" -I "zstd -T0 -19" -cf "$BUNDLE_PATH" events.csv events.jsonl summary.json ai-gateway-container.log
(cd "$STAGE" && sha256sum "$BUNDLE_NAME" > "$SHA_NAME")
BUNDLE_BYTES=$(stat -c%s "$BUNDLE_PATH")

if [ "$MODE" = "cold" ]; then
  REMOTE_SUBDIR="${FREEZE_BASE_DIR}/cold/${YM}"
else
  REMOTE_SUBDIR="${FREEZE_BASE_DIR}/snapshots"
fi

echo "[$(date -Is)] Freezing ${BUNDLE_NAME} (${BUNDLE_BYTES} bytes, mode=${MODE}, rows=${EXPORTED}) -> ${FREEZE_HOST}:${REMOTE_SUBDIR}..."

ssh -F "$FREEZE_SSH_CONFIG" -n "$FREEZE_HOST" "mkdir -p '${REMOTE_SUBDIR}'"
scp -F "$FREEZE_SSH_CONFIG" -q "$BUNDLE_PATH" "$SHA_PATH" "${FREEZE_HOST}:${REMOTE_SUBDIR}/"

# Verify remote checksum and lock frozen archive read-only (chmod 444)
ssh -F "$FREEZE_SSH_CONFIG" -n "$FREEZE_HOST" "
  set -euo pipefail
  cd '${REMOTE_SUBDIR}'
  sha256sum -c '${SHA_NAME}'
  chmod 444 '${BUNDLE_NAME}' '${SHA_NAME}'
"

# Rotate old rolling snapshots ONLY (never delete cold immutable archives!)
if [ "$MODE" = "snapshot" ]; then
  ssh -F "$FREEZE_SSH_CONFIG" -n "$FREEZE_HOST" "
    cd '${REMOTE_SUBDIR}'
    ls -1t ai-gateway-logs_snapshot_*.tar.zst 2>/dev/null | tail -n +$((KEEP_SNAPSHOTS + 1)) | while read -r oldf; do
      chmod 644 \"\$oldf\" \"\${oldf}.sha256\" 2>/dev/null || true
      rm -f \"\$oldf\" \"\${oldf}.sha256\"
    done
  "
fi

if [ "$PRUNABLE" -gt 0 ] && [ "$MAX_ID" -gt 0 ]; then
  echo "[$(date -Is)] Remote SHA-256 verified! Pruning ${PRUNABLE} archived rows (id <= ${MAX_ID}) from hot DB..."
  PRUNE_RES=$(python3 - "$GW_URL" "$SEC" "$MAX_ID" "$CUTOFF_TS" <<'PY'
import json, sys, urllib.request
gw_url, sec, max_id, cutoff = sys.argv[1], sys.argv[2], int(sys.argv[3]), float(sys.argv[4])
req = urllib.request.Request(
    f"{gw_url}/internal/archive-prune",
    data=json.dumps({"max_id": max_id, "cutoff_ts": cutoff, "vacuum": True}).encode(),
    headers={"Content-Type": "application/json", "X-Sync-Secret": sec},
)
with urllib.request.urlopen(req, timeout=60) as r:
    print(r.read().decode())
PY
  )
  echo "[$(date -Is)] Prune result: ${PRUNE_RES}"
else
  echo "[$(date -Is)] Snapshot frozen (${EXPORTED} hot rows kept in DB since all are < ${HOT_RETENTION_DAYS}d old)."
fi

echo "[$(date -Is)] Completed archive job successfully."
