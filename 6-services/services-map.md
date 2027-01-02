# Services Access Map

> **Quick inventory.** For deeper, modular runbooks see
> [service runbooks index](README.md): [AI Gateway](ai-gateway/README.md),
> [Authelia/SSO](authelia/README.md), [Mail](mail/README.md),
> [Monitoring](monitoring/README.md).
> Shared topology and failure signatures:
> [domain knowledge](../7-ai-agents/domain-knowledge/README.md).

## Web Services (HTTPS - Port 443)

| Subdomain | Backend Service | Upstream / Port | Auth Policy | Notes |
|---|---|---|---|---|
| `auth.rohan.run.place` | Authelia Portal & OIDC | `authelia:9091` | Bypass | Main login portal & tile launcher |
| `ai.rohan.run.place` | [Firm AI Gateway](ai-gateway/README.md) (`micro-1`) | `100.100.224.19:4000` | 2FA (`ai`, `ai-dev-core`, `admins`) + `/v1/*` Bearer | `/health`, `/v1`, `/v1/responses`, `/v1/tools/*` (Parallel Search MCP) |
| `paperclip.rohan.run.place` | Paperclip AI Orchestrator | `172.30.0.7:3100` | Admin / SSO | Uses `opencode-paperclip` -> `firm-gateway` | [Runbook](paperclip/README.md) |
| `mail.rohan.run.place` / `webmail.*` | SnappyMail Webmail | `snappymail:8888` | 1FA | Connected to LLDAP `mailserver` |
| `mailpit.rohan.run.place` | Mailpit Inbox (`micro-1`) | `100.100.224.19:8025` | Admins / `mailpit` | SMTP on `100.100.224.19:1025` |
| `browser.rohan.run.place` / `myapps.*` | Browser Gateway (Selkies) | `172.30.0.4:8080` | 1FA | Isolated Chrome/Firefox desktop workspaces |
| `opencode.rohan.run.place` | OpenCode Workspace Web | Per-user `49375–49377` / `ff-*` `:4096` | SSO | Inside Selkies desktop workspace |
| `opencode-host.rohan.run.place` | Host OpenCode IDE | `127.0.0.1:4096` | Admin SSO | `WorkingDirectory=/home/ubuntu/Workspace`, `snapshots: false` |
| `opencode-mobile.rohan.run.place` | OpenCode Mobile App | `172.30.0.1:4096` | OpenCode Basic auth (`opencode` + server password) | No Authelia, no IP allowlist; TLS only; see [OpenCode runbook](opencode/README.md) |
| `jobs.rohan.run.place` | Scheduled Jobs & Audit | `172.18.0.1:17172` | Internal + Admins | Controls systemd timers incl. `homelab-ai-gateway-log-archive` |
| `incidents.rohan.run.place` | Firm Incident Viewer | `172.18.0.1:17176` | Remote-User SSO | React+Vite+TS frontend, Python API unchanged; app.py serves dist/ |
| `myai.rohan.run.place` | MyAI Copilot | `172.18.0.1:17177` | Remote-User SSO | React+Vite+TS frontend, Python API unchanged; app.py serves dist/ |
| *(internal)* `172.30.0.1:17175` | Alert Ingest → IT Admin Agent | `homelab-alert-ingest.service` | Token (`X-Alert-Token`) | Kuma + Netdata webhooks → Paperclip `[ALERT]` tasks; see `7-ai-agents/alerting-and-incident-response.md` |
| `db.rohan.run.place` | Firm DB Explorer (DBA) | `172.18.0.1:17174` | 2FA (`admins`, `dba`) | Autodiscovers cluster SQLite/PG/Redis/BoltDB + audited SQL/CLI console |
| `status.rohan.run.place` | Uptime Kuma | `172.30.0.6:3001` | Public / Bypass | Email alerts via `Homelab Email Alerts` |
| `ui.rohan.run.place` | RunUI Design System | Static Nginx | Public static | `/home/ubuntu/Workspace/run-ui` (`run-ui.css`, `run-ui.js`, favicons) |
| `repo.rohan.run.place` | Homelab Repo Explorer | `172.18.0.1:17178` (`homelab-repo-explorer.service`) | 2FA (`admins`, `ai-dev-core`, `apps-all`, `app-repo`) | GitHub-style code/commit/blame browser, `firm-repo-sync`, GitHub uplink, **Actions workflow monitor** (`/actions`, `/repo/<id>/actions`) for `firm-doc-hook`, **Code Intelligence API** (`/api/intel/*`) and **MCP server** (`firm-code-intel-mcp`) |
| `koel.rohan.run.place` | Koel Music (`micro-2`) | `100.107.161.3:8000` | 1FA (`koel`) | Hosted on `micro-2` |
| `user.rohan.run.place` / `users.*` | LLDAP Admin | `lldap:17170` | Admin SSO | User & group directory |
| `cockpit.rohan.run.place` | Cockpit Server Admin | Host `:9090` | Admin SSO | Host system admin |
| `portainer.rohan.run.place` | Portainer CE | Docker UI | Admin SSO | Container management |
| `firewall.rohan.run.place` | AdGuard & Squid Inspector | `browser-gateway` / AdGuard | Internal + Admins | DNS blocking & ACLs |
| `goto.rohan.run.place` / `internal.*` | In-House DNS & Docs Hub | `172.30.0.4:8080` | Internal | `GET /api/docs` serves `/home/ubuntu/Memory` |
| `openhands.rohan.run.place` | OpenHands (Decommissioned) | `503` Maintenance | — | Container stopped to preserve `a1` CPU/RAM |

## Mail & Telemetry Services

| Service | Host | Ports | Purpose |
|---|---|---|---|
| **Docker-Mailserver** | `a1` | `25`, `465`, `587`, `993` (Tailscale) | Private LLDAP mail (`@rohan.run.place`) with `reject_unlisted_recipient` |
| **Mailpit** | `micro-1` (`100.100.224.19`) | `1025` (SMTP), `8025` (UI) | Alert/dev SMTP sink & catch-all web inbox |
| **SnappyMail** | `a1` | `8888` | Webmail frontend client |

## Internal Services (Systemd)

| Service | Host | Ports | Purpose |
|---|---|---|---|
| **Firm Graphify** | `a1` | `127.0.0.1:17179` | Knowledge Graph Query Server - AST analysis, cross-repo entity correlation, community clustering |
| **Firm Graphify Rebuild** | `a1` | (timer-triggered) | Incremental AST knowledge graph rebuild via `firm-graphify-build` |
| **Firm GitHub Uplink Backup** | `a1` | (timer-triggered) | Daily secret-redacted backup of all 15 firm repos to public GitHub (`itsr04nx/*`) |

*For SMTP, port 25 restrictions, and catch-all subdomain architecture, see [email-and-smtp-guide.md](../email-and-smtp-guide.md).*

---

## Cluster Compute & Cross-Node Network Topology

All three Oracle Cloud hosts communicate via both the **OCI VCN private LAN (`10.0.0.0/24`)** and the **Tailscale mesh (`100.64.0.0/10`)**:

| Node | Public IP | OCI VCN IP | Tailscale IP | Hardware | Key Exposed Ports (Internal / Tailscale) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`a1` (`a1-agent`)** | `130.210.25.74` | `10.0.0.105` (`enp0s6`) | `100.72.142.64` | `aarch64`, 2 vCPU, 11 GiB RAM, 96 GB | `80/443` Nginx, `25/465/587/993` Mail, `172.30.0.7:3100` Paperclip, `172.30.0.4:8080` Docs API, `172.18.0.1:17172` Jobs |
| **`micro-1`** | `92.4.81.80` | `10.0.0.230` (`ens3`) | `100.100.224.19` | `x86_64`, 2 vCPU, 951 MiB RAM, 48 GB | `100.100.224.19:4000` AI Gateway, `:1025/:8025` Mailpit, `:2375` Docker Proxy |
| **`micro-2`** | `137.23.46.40` | `10.0.0.203` (`ens3`) | `100.107.161.3` | `x86_64`, 2 vCPU, 951 MiB RAM, 48 GB | `:8000` Koel Music, `100.107.161.3:2375` Docker Proxy, `/home/ubuntu/Frozen-Archives/ai-gateway/` |

### Docker Bridge IP Allocations on `a1`

- **`browser-net` (`172.30.0.0/24`, gw `172.30.0.1`)**:
  - `172.30.0.2` `authelia-nginx`
  - `172.30.0.3` `squid` (`:3128`)
  - `172.30.0.4` `browser-gateway` (`:8080` — Docs API & MyApps)
  - `172.30.0.5` `adguard` (`:53`)
  - `172.30.0.6` `uptime-kuma` (`:3001`)
  - `172.30.0.7` `paperclip` (`:3100`)
  - `172.30.0.8` `netdata` (`:19999`)
  - `172.30.0.11` `ff-rohan` (`:3000/:3001`)
- **`authelia_default` (`172.18.0.0/16`, gw `172.18.0.1`)**:
  - `172.18.0.2` `authelia` (`:9091`)
  - `172.18.0.4` `authelia-nginx` (`:80/:443`)
  - `172.18.0.5` `authelia-redis` (`:6379`)
  - `172.18.0.6` `mailserver` (`:25/:465/:587/:993`)
  - `172.18.0.7` `lldap` (`:3890/:17170`)
  - `172.18.0.8` `snappymail` (`:8888`)
  - `172.18.0.9` `browser-gateway`
  - `172.18.0.10` `portainer` (`:9000`)
  - `172.18.0.11` `uptime-kuma`
  - `172.18.0.12` `paperclip`

For full topology diagram & cross-node data flows, see [0-overview/homelab-overview.md](../0-overview/homelab-overview.md).

**Service runbooks:** [Authelia / ingress / SSO](authelia/README.md) · [Mail stack](mail/README.md) · [Monitoring](monitoring/README.md).

**Alerting & incident mail:** Uptime Kuma (all monitors) and Netdata post to `homelab-alert-ingest`
(`172.30.0.1:17175`), which opens an `[ALERT]` task for the IT Admin Agent. Human administrators
are notified via the alias **`it-alerts@rohan.run.place`** → `admin@`, `rohan@`, `jatin@`, `nargis@`,
`sadik@`, `soham@`, `sohamp@`, `rohanp@`, `jack.r@`, `it@`.
