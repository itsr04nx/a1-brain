#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# sync-configs.sh - mirror non-secret live configs into the repository.
#
# The repository is PUBLIC. Secret-bearing files (nginx default.conf,
# Authelia/lldap compose files, the LDAP SSO bridge, DNSExit API key, .env,
# TLS keys, databases) are NEVER copied here. They live in the age-encrypted
# bundle refreshed by Infra/scripts/backup.sh.
#
# Usage:
#   sync-configs.sh            copy live -> repo
#   sync-configs.sh --check    report drift; exit 1 when out of sync
# ---------------------------------------------------------------------------
set -euo pipefail

INFRA_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LIVE_ROOT="${LIVE_ROOT:-/home/ubuntu/Workspace}"
MODE="${1:-sync}"

# Never copy a file whose path looks like credential material, even if it is
# listed below by mistake.
SECRET_RE='(^|/)(default\.conf|\.env|msmtprc|lldap_sso_bridge\.py|cli\.py|config\.json)$|\.(key|pem|p12|pfx|db|sql|sqlite)$|(^|/)ssl/'

# type | live path (relative to LIVE_ROOT) | repo path (relative to Infra)
MANIFEST=$(cat <<'EOI'
DIR|authelia/nginx/portal|authelia/nginx/portal
DIR|authelia/nginx/error-pages|authelia/nginx/error-pages
DIR|authelia/nginx/snippets|authelia/nginx/snippets
DIR|authelia/nginx/portal|config/nginx/portal
DIR|authelia/nginx/error-pages|config/nginx/error-pages
DIR|authelia/nginx/snippets|config/nginx/snippets
DIR|browser/squid/categories|browser/squid/categories
DIR|browser/squid/errors|browser/squid/errors
DIR|browser/squid/users|browser/squid/users
FILE|browser/00-proxy.sh|browser/00-proxy.sh
FILE|browser/apply-workspace-isolation.sh|browser/apply-workspace-isolation.sh
FILE|browser/docker-compose.yml|browser/docker-compose.yml
FILE|browser/gateway/Dockerfile|browser/gateway/Dockerfile
DIR|browser/gateway/gateway|browser/gateway/gateway
DIR|browser/gateway/templates|browser/gateway/templates
FILE|browser/gateway/requirements.txt|browser/gateway/requirements.txt
FILE|browser/netdata/health_alarm_notify.conf|browser/netdata/health_alarm_notify.conf
FILE|browser/netdata/netdata.conf|browser/netdata/netdata.conf
FILE|browser/profiles/admin/policies.json|browser/profiles/admin/policies.json
FILE|browser/profiles/rohan/policies.json|browser/profiles/rohan/policies.json
FILE|browser/profiles/sadik/policies.json|browser/profiles/sadik/policies.json
FILE|browser/profiles/soham/policies.json|browser/profiles/soham/policies.json
FILE|browser/squid/blocked_domains.txt|browser/squid/blocked_domains.txt
FILE|browser/squid/squid.conf|browser/squid/squid.conf
FILE|uptime-kuma/docker-compose.yml|uptime-kuma/docker-compose.yml
EOI
)

drift=0
copied=0

copy_one() {
    local src=$1 dst=$2
    if [[ "$src" =~ $SECRET_RE ]]; then
        echo "  SKIP (secret): $src" >&2
        return
    fi
    if [ ! -f "$src" ]; then return; fi
    if cmp -s "$src" "$dst"; then return; fi
    drift=$((drift + 1))
    if [ "$MODE" = "--check" ]; then
        echo "  DIFF $dst"
    else
        mkdir -p "$(dirname "$dst")"
        cp -p "$src" "$dst"
        echo "  synced $dst"
        copied=$((copied + 1))
    fi
}

while IFS='|' read -r kind live_rel repo_rel; do
    [ -n "${kind:-}" ] || continue
    live="$LIVE_ROOT/$live_rel"
    repo="$INFRA_DIR/$repo_rel"
    case "$kind" in
        FILE)
            [ -e "$live" ] || { echo "  MISSING live: $live" >&2; continue; }
            copy_one "$live" "$repo"
            ;;
        DIR)
            [ -d "$live" ] || { echo "  MISSING live dir: $live" >&2; continue; }
            while IFS= read -r -d '' f; do
                rel="${f#"$live"/}"
                case "$rel" in
                    optional-off/*|*/optional-off/*) continue ;;
                    *.bak|*.bak.*|*.bak_*|*.orig|*.rej|*.tmp|*.log|*.swp) continue ;;
                esac
                copy_one "$f" "$repo/$rel"
            done < <(find "$live" -type f -print0 | sort -z)
            ;;
    esac
done <<< "$MANIFEST"

if [ "$MODE" = "--check" ]; then
    if [ "$drift" -gt 0 ]; then
        echo "out of sync: $drift file(s) differ (run sync-configs.sh)" >&2
        exit 1
    fi
    echo "configs in sync"
else
    echo "sync complete: $copied file(s) updated"
fi
