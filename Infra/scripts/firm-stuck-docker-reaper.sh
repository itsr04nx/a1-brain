#!/bin/bash
# Reap stuck agent docker streaming clients (stats/events/logs) older than threshold.
# Incident 2027-01-02: a 3-day `docker stats` child of a firm-mail bash (backticks in
# mail body) buffered the endless stream, 1.25G RSS + 2.7G swap, load ~19 on 2 vCPU.
set -u
THRESHOLD=${FIRM_STUCK_DOCKER_SEC:-1800}
DRY=0; [ "${1:-}" = "--dry-run" ] && DRY=1
ps -eo pid=,etimes=,user=,args= | while read -r pid etimes user args; do
  [ "$user" = "root" ] && continue
  case "$args" in
    "docker stats"*|"docker events"*|"docker logs"*) ;;
    *) continue ;;
  esac
  case "$args" in *"--no-stream"*) continue ;; esac
  if [ "$etimes" -gt "$THRESHOLD" ]; then
    logger -t firm-stuck-docker-reaper "reaping pid=$pid user=$user age=${etimes}s cmd=$args" 2>/dev/null || true
    echo "reap pid=$pid user=$user age=${etimes}s cmd=$args"
    [ "$DRY" = 0 ] && kill -TERM "$pid" 2>/dev/null || true
  fi
done
exit 0
