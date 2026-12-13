# Homelab & Multi-Node Overview

## System Summary
- **Primary Domain**: `rohan.run.place` (managed via DNSExit; wildcard `*.rohan.run.place` -> `130.210.25.74`)
- **Mesh Network**: Tailscale (`a1` `100.72.142.64`, `micro-1` `100.100.224.19`, `micro-2` `100.107.161.3`)
- **Reverse Proxy**: Nginx (`authelia-nginx` on `a1`, Let's Encrypt `rohan-wildcard.crt`, client mTLS support)
- **Authentication / SSO**: Authelia + LLDAP + `browser-gateway` (Selkies auto-auth)

## Cluster Nodes
| Node | Public IP | Tailscale IP | Arch / Specs | Primary Workload |
| :--- | :--- | :--- | :--- | :--- |
| **`a1`** | `130.210.25.74` | `100.72.142.64` | `aarch64` (2 vCPU, 11 GiB RAM, 96G disk) | `authelia`, `lldap`, `authelia-redis` (256M LRU), `authelia-nginx`, `mailserver`, `snappymail`, `browser-gateway`, `squid`, Selkies (`ff-*`), `paperclip`, `uptime-kuma`, `homelab-jobs`, host `opencode.service` (`4096`), `ui.rohan.run.place` |
| **`micro-1`** | `92.4.81.80` | `100.100.224.19` | `x86_64` (2 vCPU, 951 MiB RAM, 48G disk) | **Firm AI Gateway** (`ai-gateway` `:4000`), **Mailpit** (`:8025` / `:1025`), `agent-docker-proxy` |
| **`micro-2`** | `137.23.46.40` | `100.107.161.3` | `x86_64` (2 vCPU, 951 MiB RAM, 48G disk) | **Koel Music** (`:8000`), **Frozen Audit Archive Vault** (`/home/ubuntu/Frozen-Archives/ai-gateway/`) |

*(Note: All three OCI hosts drop raw public TCP port `25` at the cloud network layer. `openhands-app` on `a1` is decommissioned/stopped.)*

## Key Subdomains (`https://<sub >.rohan.run.place`)
| Service | Domain | Backend | Auth / Access |
| :--- | :--- | :--- | :--- |
| Authelia Portal | `auth.rohan.run.place` | `authelia:9091` | Bypass / App Launcher Portal |
| User Directory | `user.rohan.run.place` / `users.rohan.run.place` | `lldap:17170` | Admin SSO |
| **Firm AI Gateway** | `ai.rohan.run.place` | `micro-1` (`100.100.224.19:4000`) | 2FA (`ai`, `ai-dev-core`, `admins`) + `/v1/*` Bearer keys |
| Paperclip Orchestrator | `paperclip.rohan.run.place` | `paperclip:3100` | SSO / Admins |
| Scheduled Jobs Control | `jobs.rohan.run.place` | `172.18.0.1:17172` | Internal + Admins (`homelab-jobs`) |
| Status Monitor | `status.rohan.run.place` | `uptime-kuma:3001` | Public Status + Email Alerts |
| Webmail (SnappyMail) | `mail.rohan.run.place` / `webmail.rohan.run.place` | `snappymail:8888` | 1FA (`@rohan.run.place` mailboxes) |
| Mailpit Inbox | `mailpit.rohan.run.place` | `micro-1` (`100.100.224.19:8025`) | Admins / `mailpit` |
| Cloud Browser / MyApps | `browser.rohan.run.place` / `myapps.rohan.run.place` | `browser-gateway:8080` | 1FA (Selkies desktops) |
| OpenCode Web (Workspace / Host) | `opencode.rohan.run.place` / `opencode-host.rohan.run.place` | Selkies `:4096` / host `:49375–49377` | SSO / Admins |
| In-House DNS & Docs | `goto.rohan.run.place` / `internal.rohan.run.place` | `browser-gateway:8080` | Internal network |
| Koel Music | `koel.rohan.run.place` | `micro-2` (`100.107.161.3:8000`) | 1FA |
| Cockpit / Portainer / Firewall | `cockpit.*`, `portainer.*`, `firewall.*` | Host / Docker / AdGuard | Admin SSO |
| RunUI Design System | `ui.rohan.run.place` | Nginx static (`/home/ubuntu/Workspace/run-ui`) | Public static CSS/JS |

## Documentation References
- [`email-and-smtp-guide.md`](../email-and-smtp-guide.md) — Mailserver, Mailpit on `micro-1`, OCI port 25 constraints, and catch-all email options
- [`6-services/services-map.md`](../6-services/services-map.md) — Services, routing & network map
- [`Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md`](../Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md) — Firm AI Gateway & multi-node architecture
- [`7-ai-agents/ai-gateway-usage-and-api-guide.md`](../7-ai-agents/ai-gateway-usage-and-api-guide.md) — API quickstart & agent routing policy
