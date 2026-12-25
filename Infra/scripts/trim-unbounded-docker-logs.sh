#!/usr/bin/env bash
# /usr/local/bin/trim-unbounded-docker-logs.sh
# Interim safety net for legacy Docker containers created without json-file
# max-size limits. Containers with explicit max-size are skipped. Logs larger
# than MAX_BYTES (default 50 MiB) are truncated in place (no restart).
set -uo pipefail
export PATH=/usr/bin:/bin:/usr/sbin:/sbin:$PATH
MAX_BYTES="${MAX_BYTES:-52428800}"
LOG=/var/log/docker-log-trim.log
if [ -f "$LOG" ] && [ "$(stat -c%s "$LOG" 2>/dev/null || echo 0)" -gt 1048576 ]; then
  : > "$LOG"
fi
exec >>"$LOG" 2>&1
echo "=== $(date -Is) check ==="
for cid in $(docker ps -q 2>/dev/null); do
  opts=$(docker inspect -f '{{json .HostConfig.LogConfig.Config}}' "$cid" 2>/dev/null || echo '{}')
  case "$opts" in
    *max-size*) continue ;;
  esac
  logp=$(docker inspect -f '{{.LogPath}}' "$cid" 2>/dev/null || true)
  [ -n "$logp" ] && [ -f "$logp" ] || continue
  size=$(stat -c%s "$logp" 2>/dev/null || echo 0)
  if [ "$size" -gt "$MAX_BYTES" ]; then
    name=$(docker inspect -f '{{.Name}}' "$cid" 2>/dev/null || echo "$cid")
    echo "$(date -Is) TRUNCATE ${name} ${size} bytes (limit ${MAX_BYTES}) ${logp}"
    truncate -s 0 "$logp" || true
  fi
done
