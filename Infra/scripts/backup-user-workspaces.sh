#!/usr/bin/env bash
# /usr/local/bin/backup-user-workspaces.sh
# Smart bare-minimum backup for Selkies / Firefox user workspace volumes.
# Backs up only user-specific state (profiles, SSH, configs, downloads, workspace)
# and excludes re-downloadable app runtimes, browser/Electron caches, and telemetry.

set -uo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH

BACKUP_DIR="/home/ubuntu/Backups/user-workspaces"
LOG="/var/log/workspace-backup.log"
DATE=$(date +%Y%m%d_%H%M%S)
KEEP_PER_USER=2
MIN_FREE_KB=3145728 # 3 GB safety margin

mkdir -p "$BACKUP_DIR"
chown ubuntu:ubuntu "$BACKUP_DIR"
chmod 750 "$BACKUP_DIR"

if [ -f "$LOG" ] && [ "$(stat -c%s "$LOG" 2>/dev/null || echo 0)" -gt 2097152 ]; then
  : > "$LOG"
fi
exec >>"$LOG" 2>&1

echo "=================================================="
echo "=== Smart Workspace Backup Started: $(date -Is) ==="
echo "=================================================="

avail_kb=$(df --output=avail / | tail -1 | tr -d ' ')
if [ "${avail_kb:-0}" -lt "$MIN_FREE_KB" ]; then
  echo "ERROR: Less than 3 GB free on root disk (${avail_kb} KB available). Aborting."
  exit 1
fi

for vol_data in /var/lib/docker/volumes/ff-*-config/_data; do
  [ -d "$vol_data" ] || continue
  vol_name=$(basename "$(dirname "$vol_data")")
  u="${vol_name#ff-}"
  u="${u%-config}"
  [ "$u" = "idletest" ] && continue

  echo "--- Backing up bare-minimum workspace for user: $u ---"
  archive_file="${BACKUP_DIR}/${u}_${DATE}.tar.zst"
  latest_link="${BACKUP_DIR}/${u}_latest.tar.zst"

  tar -I "zstd -T0 -9" -cf "$archive_file" \
    -C "$vol_data" \
    --exclude="proot-apps" \
    --exclude=".cache" \
    --exclude="*.sock" \
    --exclude="tmp" \
    --exclude=".XDG" \
    --exclude=".dbus" \
    --exclude="Cache" \
    --exclude="CachedData" \
    --exclude="Code Cache" \
    --exclude="GPUCache" \
    --exclude="DawnGraphiteCache" \
    --exclude="DawnWebGPUCache" \
    --exclude="ShaderCache" \
    --exclude="GrShaderCache" \
    --exclude="component_crx_cache" \
    --exclude="WasmTtsEngine" \
    --exclude="WidevineCdm" \
    --exclude="OnDeviceHeadSuggestModel" \
    --exclude="CertificateRevocation" \
    --exclude="DeferredBrowserMetrics" \
    --exclude="ActorSafetyLists" \
    --exclude="hyphen-data" \
    --exclude="ZxcvbnData" \
    --exclude="Crash Reports" \
    --exclude="datareporting" \
    --exclude="startupCache" \
    --exclude="shader-cache" \
    --exclude="logs" \
    --exclude="antigravity-browser-profile" \
    --exclude="node_modules" \
    --exclude=".venv" \
    --exclude="storage/default" \
    --warning=no-file-changed \
    . || true

  if [ -f "$archive_file" ] && [ -s "$archive_file" ]; then
    ln -sf "$archive_file" "$latest_link"
    chown ubuntu:ubuntu "$archive_file" "$latest_link"
    chmod 640 "$archive_file"
    size=$(ls -lh "$archive_file" | awk '{print $5}')
    echo "SUCCESS: $u smart backup created ($size) -> $archive_file"
  else
    echo "WARNING: $u backup archive empty or missing!"
  fi

  # Keep only the latest KEEP_PER_USER archives for this user
  ls -1t "${BACKUP_DIR}/${u}_"[0-9]*".tar.zst" 2>/dev/null | tail -n +$((KEEP_PER_USER + 1)) | xargs -r rm -f
done

df -h / | tail -1
echo "=== Smart Workspace Backup Completed: $(date -Is) ==="
