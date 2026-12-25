# Homelab & Multi-Node Overview

## System Summary
- **Primary Domain**: `rohan.run.place` (managed via DNSExit; wildcard `*.rohan.run.place` -> `130.210.25.74`)
- **Cloud Provider & Region Network**: All 3 nodes sit in the Oracle Cloud (OCI) VCN private subnet `10.0.0.0/24` and are linked over an encrypted **Tailscale Mesh (`100.64.0.0/10`)**.
- **Reverse Proxy & TLS**: `authelia-nginx` on `a1` (`:80`/`:443`, Let's Encrypt `rohan-wildcard.crt`, Authelia SSO `2FA`/`1FA` forward-auth, client mTLS support).
- **Identity & SSO**: Authelia + LLDAP (`user.rohan.run.place`) + `browser-gateway` (Selkies auto-auth).

---

## Cluster Nodes (Compute, Network Interfaces & Workloads)

| Node | Arch / Compute | Disk | Public IP | OCI Private IP (`10.0.0.0/24`) | Tailscale IP (`tailscale0`) | Primary Workloads |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **`a1` (`a1-agent`)** | `aarch64` Neoverse-N1, **2 vCPU**, **11 GiB RAM** | `96 GB` (`/`) | `130.210.25.74` | `10.0.0.105` (`enp0s6`) | `100.72.142.64` | Core ingress (`authelia-nginx`), `authelia`, `lldap`, `authelia-redis` (256M LRU), `mailserver`, `snappymail`, `browser-gateway` (Docs API + MyApps), `squid`, `adguard`, Selkies (`ff-rohan`), `paperclip` AI orchestrator, `homelab-agent-mail-bridge`, `uptime-kuma`, `portainer`, `netdata`, `homelab-jobs`, host `opencode.service`, `ui.rohan.run.place` |
| **`micro-1`** | `x86_64`, **2 vCPU**, **951 MiB RAM** | `48 GB` (`/`) | `92.4.81.80` | `10.0.0.230` (`ens3`) | `100.100.224.19` | **Firm AI Gateway** (`ai-gateway-ai-gateway` `:4000`), **Mailpit** (`:8025` HTTP / `:1025` SMTP), `agent-docker-proxy` (`:2375`), local Nginx (`:80`/`:443`) |
| **`micro-2`** | `x86_64`, **2 vCPU**, **951 MiB RAM** | `48 GB` (`/`) | `137.23.46.40` | `10.0.0.203` (`ens3`) | `100.107.161.3` | **Koel Music** (`koel` `:8000`), `agent-docker-proxy` (`:2375`), **Frozen Audit Archive Vault** (`/home/ubuntu/Frozen-Archives/ai-gateway/`) |

*(Note: OCI drops raw public TCP port `25` across all three hosts; `openhands-app` on `a1` is decommissioned/stopped.)*

---

## Multi-Node Connection & Traffic Map

```
                           [Public Internet / Users / Agents]
                                    │  HTTPS (443) -> 130.210.25.74
                                    ▼
  ┌──────────────────────────────────────────────────────────────────────────────┐
  │  NODE 1: a1 (a1-agent)  │  Public 130.210.25.74  │  OCI 10.0.0.105           │
  │  Tailscale: 100.72.142.64 │  aarch64 · 2 vCPU · 11 GiB RAM · 96 GB Disk       │
  │                                                                              │
  │  [authelia-nginx :80/:443] (dual-homed: authelia_default 172.18.0.4 +        │
  │                             browser-net 172.30.0.2)                          │
  │    ├──► [authelia]       172.18.0.2:9091   (SSO policy & forward-auth)       │
  │    ├──► [lldap]          172.18.0.7:17170 / 3890 (Directory & Agent Personas)│
  │    ├──► [authelia-redis] 172.18.0.5:6379   (Session store)                   │
  │    ├──► [mailserver]     172.18.0.6:25/465/587/993 (Dovecot+Postfix)         │
  │    ├──► [snappymail]     172.18.0.8:8888   (Webmail UI)                      │
  │    ├──► [portainer]      172.18.0.10:9000  (Cluster container UI)            │
  │    ├──► [uptime-kuma]    172.18.0.11 / 172.30.0.6:3001 (Monitoring)          │
  │    ├──► [paperclip]      172.18.0.12 / 172.30.0.7:3100 (AI Orchestrator)     │
  │    └──► [browser-gateway]172.18.0.9  / 172.30.0.4:8080 (MyApps + Docs API)   │
  │           ├── [squid]    172.30.0.3:3128   (Workspace egress proxy)          │
  │           ├── [adguard]  172.30.0.5:53     (Workspace DNS filtering)         │
  │           ├── [netdata]  172.30.0.8:19999  (System telemetry)                │
  │           └── [ff-rohan] 172.30.0.11:3000  (Selkies + Workspace OpenCode)    │
  │                                                                              │
  │  Host Daemons on a1:                                                         │
  │    • homelab-agent-mail-bridge ──► Dovecot 127.0.0.1:993 ◄─► Paperclip :3100 │
  │    • firm-mail / firm-mail-host-send ──► Postfix SMTPS 127.0.0.1:465         │
  │    • homelab-jobs (:17172) & db-explorer (:17174) & opencode-paperclip ──► Firm AI GW     │
  └───────────────┬──────────────────────────────────────────┬───────────────────┘
                  │ Tailscale (100.64.0.0/10)                │ Tailscale (100.64.0.0/10)
                  │ & OCI VCN (10.0.0.0/24)                  │ & OCI VCN (10.0.0.0/24)
                  ▼                                          ▼
  ┌─────────────────────────────────────────┐  ┌─────────────────────────────────┐
  │ NODE 2: micro-1 (ai.rohan / mailpit)    │  │ NODE 3: micro-2 (koel / vault)  │
  │ Public 92.4.81.80 | OCI 10.0.0.230      │  │ Public 137.23.46.40 | 10.0.0.203│
  │ Tailscale: 100.100.224.19               │  │ Tailscale: 100.107.161.3        │
  │ x86_64 · 2 vCPU · 951 MiB RAM · 48 GB   │  │ x86_64 · 2 vCPU · 951 MiB · 48GB│
  │                                         │  │                                 │
  │ • ai-gateway      100.100.224.19:4000   │  │ • koel            0.0.0.0:8000  │
  │   (upstream proxies to Groq/OR/CF/Z.AI) │  │   (https://koel.rohan.run.place)│
  │ • mailpit         100.100.224.19:8025   │  │ • agent-docker-proxy     :2375  │
  │                   100.100.224.19:1025   │  │   (Portainer remote manage)     │
  │ • agent-docker-proxy             :2375  │  │ • /home/ubuntu/Frozen-Archives/ │
  │   (Portainer & log archive sync)        │  │   ai-gateway/ (Cold snapshots)  │
  └─────────────────────────────────────────┘  └─────────────────────────────────┘
```

### Cross-Node Traffic Flows
- **External Ingress -> Offloaded Services**: Internet HTTPS arrives at `a1` `authelia-nginx` (`130.210.25.74:443`), passes Authelia SSO, and proxies over Tailscale to `micro-1` (`100.100.224.19:4000` for `ai.rohan.run.place`, `100.100.224.19:8025` for `mailpit.rohan.run.place`) or `micro-2` (`100.107.161.3:8000` for `koel.rohan.run.place`).
- **AI Inference & Agent Sync**: `a1` host services (`opencode.service`, Paperclip runs via `opencode-paperclip`) and Selkies workspaces call the **Firm AI Gateway** directly over Tailscale at `http://100.100.224.19:4000/v1` (or externally via `https://ai.rohan.run.place/v1`).
- **Agent Mail <-> Paperclip Bridge**: `firm-mail` submits outbound corporate email over `127.0.0.1:465` (SMTPS on `a1`); `homelab-agent-mail-bridge.service` polls Dovecot IMAP (`127.0.0.1:993`) every 10s, saves attachments to `/home/paperclip/mail-attachments/`, and creates/updates Paperclip issues via `http://172.30.0.7:3100`.
- **Docker Remote Control**: `portainer` on `a1` manages `micro-1` and `micro-2` containers over Tailscale via `tecnativa/docker-socket-proxy` (json-file logging capped at 10m/3) on `100.100.224.19:2375` and `100.107.161.3:2375`.
- **Cold Log Archival**: Scheduled job `homelab-ai-gateway-log-archive` on `a1` exports aged AI Gateway logs from `micro-1` and archives compressed snapshots to `micro-2` (`/home/ubuntu/Frozen-Archives/ai-gateway/`).

---

## Key Subdomains (`https://<sub>.rohan.run.place`)
| Service | Domain | Backend | Auth / Access |
| :--- | :--- | :--- | :--- |
| Authelia Portal | `auth.rohan.run.place` | `authelia:9091` | Bypass / App Launcher Portal |
| User Directory | `user.rohan.run.place` / `users.rohan.run.place` | `lldap:17170` | Admin SSO |
| **Firm AI Gateway** | `ai.rohan.run.place` | `micro-1` (`100.100.224.19:4000`) | 2FA (`ai`, `ai-dev-core`, `admins`) + `/v1/*` Bearer keys |
| Paperclip Orchestrator | `paperclip.rohan.run.place` | `172.30.0.7:3100` | Admin SSO |
| Scheduled Jobs Control | `jobs.rohan.run.place` | `172.18.0.1:17172` | Internal + Admins (`homelab-jobs`) |
| **Firm DB Explorer** | `db.rohan.run.place` | `172.18.0.1:17174` | 2FA (`admins`, `dba`) — Multi-node DB autodiscovery & DBA console |
| Status Monitor | `status.rohan.run.place` | `uptime-kuma:3001` | Public Status + Email Alerts |
| Webmail (SnappyMail) | `mail.rohan.run.place` / `webmail.rohan.run.place` | `snappymail:8888` | 1FA (`@rohan.run.place` mailboxes) |
| Mailpit Inbox | `mailpit.rohan.run.place` | `micro-1` (`100.100.224.19:8025`) | Admins / `mailpit` |
| Cloud Browser / MyApps | `browser.rohan.run.place` / `myapps.rohan.run.place` | `browser-gateway:8080` | 1FA (Selkies desktops) |
| OpenCode Web (Workspace / Host) | `opencode.rohan.run.place` / `opencode-host.rohan.run.place` | Selkies `:4096` / host `:49375–49377` | SSO / Admins |
| OpenCode Mobile App | `opencode-mobile.rohan.run.place` | Host `opencode.service` `:4096` (`172.30.0.1`) | OpenCode Basic auth (no SSO/IP allowlist) |
| In-House DNS & Docs | `goto.rohan.run.place` / `internal.rohan.run.place` | `browser-gateway:8080` | Internal network (`/api/docs`) |
| Koel Music | `koel.rohan.run.place` | `micro-2` (`100.107.161.3:8000`) | 1FA (`koel`) |
| Cockpit / Portainer / Firewall | `cockpit.*`, `portainer.*`, `firewall.*` | Host / Docker / AdGuard | Admin SSO |
| RunUI Design System | `ui.rohan.run.place` | Nginx static (`/home/ubuntu/Workspace/run-ui`) | Public static CSS/JS |
| Repo Explorer (GitHub UI) | `repo.rohan.run.place` | `172.18.0.1:17178` (`homelab-repo-explorer`) | 2FA (`admins`, `ai-dev-core`, `apps-all`, `app-repo`) |

## Documentation References
- [`6-services/services-map.md`](../6-services/services-map.md) — Services, Docker bridge container IPs & routing map
- [`7-ai-agents/agent-instructions.md`](../7-ai-agents/agent-instructions.md) — Firm-wide AI agent instructions (Docs API, `firm-mail`, AI Gateway)
- [`email-and-smtp-guide.md`](../email-and-smtp-guide.md) — Mailserver, Mailpit on `micro-1`, `firm-mail` CLI & catch-all strategy
- [`Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md`](../Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md) — Firm AI Gateway & multi-node architecture
- [`6-services/ai-gateway/README.md`](../6-services/ai-gateway/README.md) — Firm AI Gateway modular runbook (OpenAI `/v1`, Parallel Search MCP, troubleshooting)
- [`7-ai-agents/ai-gateway-usage-and-api-guide.md`](../7-ai-agents/ai-gateway-usage-and-api-guide.md) — API quickstart, `web_search` examples & agent routing policy
- [`7-ai-agents/web-search-and-fetch-api.md`](../7-ai-agents/web-search-and-fetch-api.md) — Zero-key Web Search & Fetch API (Parallel Search MCP)
