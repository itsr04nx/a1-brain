# Domain Configuration

## Primary Domain: `rohan.run.place`

Managed via **DNSExit** API with API key configured in `~/Workspace/utils/DNSExit/cli.py`.

### DNS Records
The domain `rohan.run.place` resolves to the host's public IP dynamic IP address via DNSExit DDNS dynamic updates.

### Subdomain Configuration
| Subdomain | Service | Type | Notes |
|-----------|---------|------|-------|
| `auth.rohan.run.place` | Authelia SSO Portal | A/HTTPS | Main authentication endpoint |
| `cockpit.rohan.run.place` | Cockpit (system dashboard) | A/HTTPS | Behind Authelia SSO |
| `openhands.rohan.run.place` | OpenHands AI assistant | A/HTTPS | Behind Authelia SSO |
| `opencode.rohan.run.place` | OpenCode editor | A/HTTPS | Behind Authelia SSO |
| `opencode-host.rohan.run.place` | Host OpenCode (A1) | A/HTTPS | Behind Authelia SSO (admins) |
| `opencode-mobile.rohan.run.place` | OpenCode mobile app endpoint | A/HTTPS | No Authelia/IP allowlist; OpenCode Basic auth only |
| `mail.rohan.run.place` | Mail service | A/HTTPS | Behind Authelia SSO |
| `webmail.rohan.run.place` | SnappyMail webmail | A/HTTPS | Behind Authelia SSO |
| `koel.rohan.run.place` | Koel Music Server (micro-2) | A/HTTPS | Native Auth / API |
| `browser.rohan.run.place` | Browser Session Gateway | A/HTTPS | SSO-Gated per-user Firefox session |
| `mailpit.rohan.run.place` | Mailpit Inbox (`micro-1:8025`) | A/HTTPS | Offloaded to `micro-1` behind Authelia |
| `ai.rohan.run.place` | Firm AI Gateway (`micro-1:4000`) | A/HTTPS | Free-tier AI router, audit & Portal (LLDAP `ai`) |
| `jobs.rohan.run.place` | Scheduled Jobs Control (`17172`) | A/HTTPS | Internal + Admin control plane |
| `status.rohan.run.place` | Uptime Kuma (`3001`) | A/HTTPS | Live service health & email alerts |
| `paperclip.rohan.run.place` | Paperclip Agent Orchestrator | A/HTTPS | Multi-agent control plane |
| `ui.rohan.run.place` | RunUI Design System | A/HTTPS | Shared CSS/JS components & favicons |

### DNSExit CLI Configuration
- **Default API Key**: `__REDACTED__`
- **Default Domain**: `rohan.run.place`
- **CLI Location**: `/home/ubuntu/Workspace/utils/DNSExit/cli.py`
- **Common Commands**:
  - Add record: `dnsexit add --record-type A --name auth --content <IP>
`
  - Dynamic update: `dnsexit dynamic --host auth`
  - Delete record: `dnsexit delete --record-type A --name auth`

### Nginx Server Name Matching
All HTTPS servers in `nginx/default.conf` use `server_name` directives matching the above subdomains exactly.

---
*Generated on: Sun Nov 01 2026*