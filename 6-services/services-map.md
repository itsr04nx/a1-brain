# Services Access Map

## Web Services (HTTPS - Port 443)

| Subdomain | Backend Service | Upstream / Port | Auth Policy | Notes |
|---|---|---|---|---|
| `auth.rohan.run.place` | Authelia Portal & OIDC | `authelia:9091` | Bypass | Main login portal & tile launcher |
| `ai.rohan.run.place` | Firm AI Gateway (`micro-1`) | `100.100.224.19:4000` | 2FA (`ai`, `ai-dev-core`, `admins`) + `/v1/*` Bearer | `/health`, `/v1`, `/api/guide`, `/favicon.*` public |
| `paperclip.rohan.run.place` | Paperclip AI Orchestrator | `172.30.0.7:3100` | Admin / SSO | Uses `opencode-paperclip` -> `firm-gateway` |
| `mail.rohan.run.place` / `webmail.*` | SnappyMail Webmail | `snappymail:8888` | 1FA | Connected to LLDAP `mailserver` |
| `mailpit.rohan.run.place` | Mailpit Inbox (`micro-1`) | `100.100.224.19:8025` | Admins / `mailpit` | SMTP on `100.100.224.19:1025` |
| `browser.rohan.run.place` / `myapps.*` | Browser Gateway (Selkies) | `172.30.0.4:8080` | 1FA | Isolated Chrome/Firefox desktop workspaces |
| `opencode.rohan.run.place` | OpenCode Workspace Web | Per-user `49375–49377` / `ff-*` `:4096` | SSO | Inside Selkies desktop workspace |
| `opencode-host.rohan.run.place` | Host OpenCode IDE | `127.0.0.1:4096` | Admin SSO | `WorkingDirectory=/home/ubuntu/Workspace`, `snapshots: false` |
| `jobs.rohan.run.place` | Scheduled Jobs & Audit | `172.18.0.1:17172` | Internal + Admins | Controls systemd timers incl. `homelab-ai-gateway-log-archive` |
| `status.rohan.run.place` | Uptime Kuma | `172.30.0.6:3001` | Public / Bypass | Email alerts via `Homelab Email Alerts` |
| `ui.rohan.run.place` | RunUI Design System | Static Nginx | Public static | `/home/ubuntu/Workspace/run-ui` (`run-ui.css`, `run-ui.js`, favicons) |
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

*For SMTP, port 25 restrictions, and catch-all subdomain architecture, see [email-and-smtp-guide.md](file:///home/ubuntu/Memory/email-and-smtp-guide.md).*
