# Architecture & Topology

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14 · **Status:** current

## Hosts

| Node | Tailscale | OCI/LAN | Role |
|---|---|---|---|
| `a1` | `100.72.142.64` | `10.0.0.105` | Ingress, Authelia, LLDAP, mail, Paperclip, docs API, Selkies. 2 vCPU / 11 GiB / 96 GB. |
| `micro-1` | `100.100.224.19` | `10.0.0.230` | Firm AI Gateway `:4000`, Mailpit `:1025/:8025`. 2 vCPU / 951 MiB. |
| `micro-2` | `100.107.161.3` | `10.0.0.203` | Koel `:8000`, frozen audit archive. 2 vCPU / 951 MiB. |

`a1` is the only node that matters for ingress and SSO. Do not run heavy builds or
local inference there.

## Docker networks (`a1`)

| Network | Subnet | Purpose |
|---|---|---|
| `authelia_default` | `172.18.0.0/16` | Ingress, SSO, mail, LLDAP, Kuma, Paperclip |
| `browser-net` | `172.30.0.0/24` | Browser gateway, Squid, service mesh for app containers |
| `egress-net` | `172.32.0.0/16` | Squid egress |
| `control-net` | `172.33.0.0/16` | Browser gateway control plane |

## Static container addresses (compose-pinned)

| Service | Address | Notes |
|---|---|---|
| `authelia` | `172.18.0.2` | SSO core |
| `mailpit` | `172.18.0.3` | test SMTP (profile `offloaded`) |
| `authelia-nginx` | `172.18.0.4` / `172.30.0.2` | TLS ingress; the only owner of host `:80/:443` |
| `authelia-redis` | `172.18.0.5` | Authelia session store |
| `mailserver` | `172.18.0.6` | docker-mailserver (25/587/993) |
| `lldap` | `172.18.0.7` | identity source of truth |
| `snappymail` | `172.18.0.8` | webmail |
| `browser-gateway` | `172.18.0.9` / `172.30.0.4` | browser automation + docs proxy |
| `uptime-kuma` | `172.18.0.11` / `172.30.0.6` | monitoring |
| `paperclip` | `172.18.0.12` / `172.30.0.7` | agent orchestrator (`:3100`) |

Host-published service ports used by monitors: `17171` LLDAP SSO bridge, `17172`
jobs, `17173` health, `17174` DB explorer, `17175` alert ingest, `17176` incident
viewer.

## The ingress path

```
user → DNS (AdGuard/Route53) → authelia-nginx :443
      → Authelia :9091 (auth decision) → app container
      → Authelia sessions in authelia-redis :6379
```

Everything user-facing depends on **nginx → authelia → redis**. LLDAP is a dependency
of Authelia. If any of the three is unhealthy, the correct symptom is a 502/500 at
`https://auth.rohan.run.place/`, not a reason to restart nginx.

## Where config lives

| Thing | Path |
|---|---|
| Compose stack | `/home/ubuntu/Workspace/authelia/docker-compose.yml` |
| Authelia config | `/home/ubuntu/Workspace/authelia/config/configuration.yml` |
| Nginx vhosts | `/home/ubuntu/Workspace/authelia/nginx/default.conf` |
| Mail accounts/aliases | `.../authelia/data/dms/config/postfix-*.cf` |
| Systemd units | `/etc/systemd/system/*.service|*.timer` |
| Host scripts | `/usr/local/bin`, `/usr/local/lib` |
| Code intelligence index | `/var/lib/firm-code-intel/index.db` (SQLite FTS5) |
| MCP servers | `/usr/local/bin/firm-code-intel-mcp` (stdio protocol) |
| AI gateway guard | `firm-ai-gateway-guard.service/timer` — synthetic completion probe + Brevo alert egress, runs every 15 min on a1 |
| Knowledge graph data | `/var/lib/firm-graphify/` (graph.json, graph.html, stage/) |
| GitHub backup state | `/var/lib/firm-github-backup/` (last-run.json) |
| Redacted mirrors | `/var/lib/firm-repo-mirrors/firm-config-history-public/` |
| Docs (this tree) | `/home/ubuntu/Memory` |
