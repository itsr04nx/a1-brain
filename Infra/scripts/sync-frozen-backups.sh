#!/usr/bin/env bash
# /usr/local/bin/sync-frozen-backups.sh
# Weekly offsite/frozen copy of the latest firm backups from a1 to micro-2.
# - Workspaces: latest archive per user -> micro-2:/home/ubuntu/Frozen-Archives/workspaces/<user>/
#   (remote keeps latest 2 per user, read-only 0444, checksum verified on both ends)
# - Paperclip: latest .sql.zst -> Frozen-Archives/paperclip/ (remote keeps 4)
# - Uptime Kuma: latest archive -> Frozen-Archives/uptime-kuma/ (remote keeps 4)
# - AI Gateway DB: latest archive pulled from micro-1 -> Frozen-Archives/ai-gateway-db/ (keeps 4)
set -euo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH

SSH_CONFIG="${SSH_CONFIG:-/home/ubuntu/.ssh/config}"
FREEZE_HOST="${FREEZE_HOST:-micro-2}"
ROOT="/home/ubuntu/Frozen-Archives"
LOG="/var/log/frozen-backup-sync.log"
STAGE=$(mktemp -d /tmp/frozen-sync.XXXXXX)
trap 'rm -rf "$STAGE"' EXIT

exec 9>/var/lock/frozen-backup-sync.lock
if ! flock -n 9; then
  echo "another frozen backup sync is already running; exiting" >&2
  exit 0
fi

mkdir -p /var/log
if [ -f "$LOG" ] && [ "$(stat -c%s "$LOG" 2>/dev/null || echo 0)" -gt 2097152 ]; then
  : > "$LOG"
fi
exec >>"$LOG" 2>&1

SSH=(ssh -F "$SSH_CONFIG" -o BatchMode=yes -o ConnectTimeout=15 -o ServerAliveInterval=30)
SCP=(scp -F "$SSH_CONFIG" -o BatchMode=yes -o ConnectTimeout=15 -q)

echo "=================================================="
echo "=== Frozen backup sync started: $(date -Is) ==="
echo "=================================================="

push_to_freeze() {
  local local_file="$1" remote_dir="$2" keep_n="$3" pattern="$4"
  local resolved base local_dir sha
  resolved=$(readlink -f "$local_file")
  [ -f "$resolved" ] || { echo "SKIP missing: $local_file"; return 0; }
  base=$(basename "$resolved")
  local_dir=$(dirname "$resolved")
  sha="${resolved}.sha256"
  if [ ! -f "$sha" ]; then
    echo "SKIP missing checksum: $sha"
    return 0
  fi
  ( cd "$local_dir" && sha256sum -c "$(basename "$sha")" >/dev/null )
  echo "Uploading $base -> ${FREEZE_HOST}:${remote_dir} (keep ${keep_n})"
  "${SSH[@]}" "$FREEZE_HOST" "mkdir -p '$remote_dir' && chmod 755 '$remote_dir'"
  local tmpbase=".incoming.${base}.$$"
  "${SCP[@]}" "$resolved" "${FREEZE_HOST}:${remote_dir}/${tmpbase}"
  "${SCP[@]}" "$sha" "${FREEZE_HOST}:${remote_dir}/${tmpbase}.sha256"
  "${SSH[@]}" "$FREEZE_HOST" "bash -s -- $(printf '%q ' "$remote_dir" "$base" "$tmpbase" "$keep_n" "$pattern")" <<'REMOTE'
set -euo pipefail
dir="$1"; base="$2"; tmpbase="$3"; keep_n="$4"; pattern="$5"
cd "$dir"
got=$(sha256sum -- "$tmpbase" | awk '{print $1}')
exp=$(awk '{print $1}' "${tmpbase}.sha256")
if [ "$got" != "$exp" ]; then
  echo "ERROR checksum mismatch for $base" >&2
  rm -f -- "$tmpbase" "${tmpbase}.sha256"
  exit 1
fi
mv -f -- "$tmpbase" "$base"
printf '%s  %s\n' "$got" "$base" > "${base}.sha256.tmp.$$"
rm -f -- "${tmpbase}.sha256"
chmod 444 -- "$base" "${base}.sha256.tmp.$$"
mv -f -- "${base}.sha256.tmp.$$" "${base}.sha256"
sha256sum -c "${base}.sha256"
# Prune older remote copies (unlock then delete) per keep_n.
{ ls -1 | grep -E "$pattern" || true; } | LC_ALL=C sort -r | tail -n +$((keep_n + 1)) | while read -r old; do
  chmod 644 -- "$old" "${old}.sha256" 2>/dev/null || true
  rm -f -- "$old" "${old}.sha256"
  echo "pruned remote $old"
done
REMOTE
}

# Workspaces latest per user (keep latest 2 remotely)
shopt -s nullglob
for latest in /home/ubuntu/Backups/user-workspaces/*_latest.tar.zst; do
  user=$(basename "$latest" _latest.tar.zst)
  push_to_freeze "$latest" "${ROOT}/workspaces/${user}" 2 "^${user}_[0-9]{8}_[0-9]{6}\\.tar\\.zst$"
done

# Paperclip latest zstd dump (keep latest 4 remotely)
latest_pc=$(ls -1 /home/ubuntu/Workspace/paperclip/data/.paperclip/instances/default/data/backups/paperclip-*.sql.zst 2>/dev/null | LC_ALL=C sort | tail -1 || true)
if [ -n "$latest_pc" ]; then
  push_to_freeze "$latest_pc" "${ROOT}/paperclip" 4 '^paperclip-[0-9]{8}-[0-9]{6}\.sql\.zst$'
else
  echo "SKIP no Paperclip .sql.zst archive yet"
fi

# Uptime Kuma latest (keep latest 4 remotely)
if [ -e /home/ubuntu/Backups/uptime-kuma/kuma_latest.tar.zst ]; then
  push_to_freeze /home/ubuntu/Backups/uptime-kuma/kuma_latest.tar.zst "${ROOT}/uptime-kuma" 4 '^kuma_[0-9]{8}T[0-9]{6}Z\.tar\.zst$'
else
  echo "SKIP no Uptime Kuma archive yet"
fi

# AI Gateway DB latest pulled from micro-1 (keep latest 4 remotely)
if "${SSH[@]}" -n micro-1 'test -e /home/ubuntu/Backups/ai-gateway/gateway_latest.tar.zst' 2>/dev/null; then
  src=$("${SSH[@]}" -n micro-1 'readlink -f /home/ubuntu/Backups/ai-gateway/gateway_latest.tar.zst')
  base=$(basename "$src")
  "${SCP[@]}" "micro-1:${src}" "${STAGE}/${base}"
  "${SCP[@]}" "micro-1:${src}.sha256" "${STAGE}/${base}.sha256"
  ( cd "$STAGE" && sha256sum -c "${base}.sha256" >/dev/null )
  push_to_freeze "${STAGE}/${base}" "${ROOT}/ai-gateway-db" 4 '^gateway_[0-9]{8}T[0-9]{6}Z\.tar\.zst$'
else
  echo "SKIP no remote AI Gateway DB archive on micro-1"
fi

echo "=== Frozen backup sync completed: $(date -Is) ==="
