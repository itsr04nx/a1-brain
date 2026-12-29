#!/usr/bin/env bash
# Keep DNSExit A records pointed at this instance current public IP.
set -uo pipefail
KEYFILE=/etc/dnsexit/api.key
DOMAIN=rohan.run.place
NAMES="auth mailpit cockpit user users openhands opencode mail browser"
NS=ns10.dnsexit.com
TTL=1
log() { logger -t dnsexit-update "$*"; echo "$*"; }

[ -r "$KEYFILE" ] || { log "WARN: no API key at $KEYFILE; skipping DNS update"; exit 0; }
KEY=""

IP=""
for u in https://api.ipify.org https://ifconfig.me/ip https://icanhazip.com; do
  IP=$(curl -fsS --max-time 8 "$u" 2>/dev/null | tr -d "[:space:]")
  case "$IP" in
    *[!0-9.]*|"") IP="" ;;
    *) break ;;
  esac
done
[ -n "$IP" ] || { log "ERROR: could not determine public IP"; exit 1; }

changed=""
for n in $NAMES; do
  cur=""
  for attempt in 1 2 3; do
    cur=$(dig +short +time=4 +tries=2 A "$n.$DOMAIN" "@$NS" 2>/dev/null | head -1)
    [ -n "$cur" ] && break
    sleep 2
  done
  if [ -z "$cur" ]; then
    # Empty answer = lookup failure, not proof the record is wrong.
    # Treating it as "changed" caused spurious updates and SEV-1 flaps.
    log "WARN: could not resolve $n.$DOMAIN via $NS; skipping this run"
  elif [ "$cur" != "$IP" ]; then
    changed="$changed $n"
  fi
done

if [ -z "$changed" ]; then
  log "ok: all records already point at $IP"
  exit 0
fi

log "updating:$changed -> $IP"
payload=$(python3 - "$IP" "$DOMAIN" "$TTL" $changed <<PY
import json,sys
ip, domain, ttl = sys.argv[1], sys.argv[2], int(sys.argv[3])
names = sys.argv[4:]
recs = [{"type":"A","name":n,"content":ip,"ttl":ttl,"overwrite":True} for n in names]
print(json.dumps({"domain": domain, "add": recs}))
PY
)

post() { curl -sS --max-time 20 -H "Content-Type: application/json" -H "apikey: $KEY" --data "$1" https://api.dnsexit.com/dns/ 2>/dev/null; }
codep() { printf "%s" "$1" | python3 -c "import json,sys; print(json.load(sys.stdin).get(\"code\",\"?\"))" 2>/dev/null; }

reply=$(post "$payload")
code=$(codep "$reply")

if [ "$code" != "0" ]; then
  log "add returned code=$code, retrying as update"
  payload=$(printf "%s" "$payload" | python3 -c "import json,sys; d=json.load(sys.stdin); d[\"update\"]=d.pop(\"add\"); print(json.dumps(d))")
  reply=$(post "$payload")
  code=$(codep "$reply")
fi

if [ "$code" != "0" ]; then
  log "ERROR: DNSExit rejected the update: $reply"
  exit 1
fi

# DNSExit accepted the update (code=0). Poll briefly for visibility, but
# propagation lag is not a failure: the next timer run re-checks in 5 min.
# Exiting 1 here flipped jobs /api/health to 503 and paged a SEV-1.
bad="$changed"
for attempt in 1 2 3 4 5 6; do
  sleep 5
  bad=""
  for n in $changed; do
    cur=$(dig +short +time=4 +tries=2 A "$n.$DOMAIN" "@$NS" 2>/dev/null | head -1)
    [ "$cur" = "$IP" ] || bad="$bad $n"
  done
  [ -z "$bad" ] && break
done
if [ -n "$bad" ]; then
  log "WARN: update accepted but not visible yet:$bad (will re-check next run)"
  exit 0
fi
log "ok: updated$changed -> $IP"
exit 0