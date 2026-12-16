# Firm AI Gateway — Architecture & Ingress

> **Owner:** IT Operations · **Last reviewed:** 2026-12-17  
> **Parent:** [README.md](README.md) · **Related:** [../authelia/ingress-nginx.md](../authelia/ingress-nginx.md) · [../../4-nginx/nginx-configuration.md](../../4-nginx/nginx-configuration.md)

## Runtime Placement

| Component | Host | Path / Address | Purpose |
|---|---|---|---|
| `ai-gateway` container | `micro-1` | `/home/ubuntu/ai-gateway/docker-compose.yml` (`100.100.224.19:4000`, `127.0.0.1:4000`) | FastAPI + Uvicorn router (`256m` RAM limit) |
| Application code | `micro-1` | `/home/ubuntu/ai-gateway/app/main.py` & `static/index.html` | Mounted at `/app` inside container |
| SQLite state & cache | `micro-1` | `/home/ubuntu/ai-gateway/data/gateway.db` (`/data/gateway.db`) | Providers, models, virtual keys, `request_logs`, `search_cache` |
| TLS ingress (`authelia-nginx`) | `a1` | `/home/ubuntu/Workspace/authelia/nginx/default.conf` | Public `https://ai.rohan.run.place/` proxy |
| Cold log archive | `micro-2` | `/home/ubuntu/Frozen-Archives/ai-gateway/` | Weekly `zstd` archive (`>30d` logs) via `homelab-ai-gateway-log-archive.timer` |

## Ingress & Authentication Boundaries

```text
External client ──HTTPS──> a1 authelia-nginx (ai.rohan.run.place)
                             ├─ /health, /v1, /v1/*, /api/guide, /favicon.* ──> http://100.100.224.19:4000
                             └─ / (RunUI Portal & /api/*) ──> Authelia 2FA (ai, ai-dev-core, admins) ──> :4000

Internal host/container ──Tailscale──> http://100.100.224.19:4000/v1/*
```

- **Nginx error pass-through:** `location = /v1` and `location /v1/` on `a1` set `proxy_intercept_errors off;` so API clients receive FastAPI JSON `401`/`429`/`502` responses rather than Authelia `302` redirects or HTML error pages.
- **API routes (`/v1/chat/completions`, `/v1/responses`, `/v1/models`):** Require `Authorization: Bearer sk-firm-...` (or Authelia `Remote-User`).
- **Tool routes (`/v1/tools/*`, `/v1/web_search`):** Keyless from internal networks (`127.0.0.0/8`, `10.0.0.0/8`, `172.16.0.0/12`, `192.168.0.0/16`, `100.64.0.0/10`, `::1/128`) when no non-internal `X-Forwarded-For`/`X-Real-IP` is present; require Bearer `sk-firm-*` or Authelia SSO externally.

## Dynamic Sync & Archival

- `opencode-cred-sync.timer` on `a1` runs `/usr/local/bin/ai-gateway-sync.sh` every 10 minutes to push OpenCode Console credentials (`/internal/sync-auth`), the provider/model catalog (`/internal/sync-catalog`), and Paperclip/LLDAP keys (`/internal/sync-identities`).
- See [../../Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md](../../Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md) for sync details and [../../7-ai-agents/domain-knowledge/dependency-order.md](../../7-ai-agents/domain-knowledge/dependency-order.md) for blast radius rules.
