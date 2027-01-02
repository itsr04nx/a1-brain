# OpenCode Host & Mobile App

> **Owner:** IT Operations · **Last reviewed:** 2026-12-24
> **Related:** [Services map](../services-map.md), [Nginx configuration](../../4-nginx/nginx-configuration.md), [Uptime Kuma](../monitoring/uptime-kuma.md)

## Purpose

Runbook for the A1 host OpenCode API (`opencode.service`, port `4096`) and the
mobile app ingress at `https://opencode-mobile.rohan.run.place`. Covers the
authentication model, nginx route, monitoring and verification for on-call.

## Endpoints

| Endpoint | Backend | Auth | Notes |
|---|---|---|---|
| `https://opencode-host.rohan.run.place` | `http://172.30.0.1:4096` | Authelia `two_factor` (`admins`) | Web UI; nginx injects the server Basic auth header |
| `https://opencode-mobile.rohan.run.place` | `http://172.30.0.1:4096` | OpenCode Basic auth only | Mobile app; no Authelia, no IP allowlist, no injected `Authorization` |
| `http://172.30.0.1:4096` | `opencode.service` | OpenCode Basic auth | Host systemd service (`WorkingDirectory=/home/ubuntu/Workspace`) |

## Mobile nginx vhost

- Live config: `/home/ubuntu/Workspace/authelia/nginx/default.conf` (blocks named
  `opencode-mobile.rohan.run.place`).
- HTTP `80` returns `301` to HTTPS; HTTPS proxies to `http://172.30.0.1:4096`
  with WebSocket/SSE upgrade headers and `86400s` read/send timeouts.
- TLS uses the wildcard cert `/etc/nginx/ssl/rohan-wildcard.crt` + `.key`.
- **Do not add Authelia `auth_request`**: the mobile app cannot complete an SSO
  redirect. Auth is enforced directly by OpenCode.
- **Do not add `include /etc/nginx/snippets/error-pages.conf`**: its `error_page`
  rules redirect upstream `401` responses to the Authelia portal instead of
  returning OpenCode's JSON `401`.
- Do not inject `Authorization` here; the app sends its own Basic auth header.
- Logs: `/var/log/nginx/opencode-mobile.access.log` and
  `/var/log/nginx/opencode-mobile.error.log` inside `authelia-nginx`.
- Reload: `docker exec authelia-nginx nginx -t && docker exec authelia-nginx nginx -s reload`.

## Authentication

- Basic auth username is always `opencode`. The password is the server password
  in `/home/ubuntu/.config/opencode/service.json`; read it without printing it
  with `opencode service get password`. Do not commit it to docs or shell history.
- Mobile app setup: **Add Server Manually** → Server name e.g. `A1 OpenCode`,
  Server address `https://opencode-mobile.rohan.run.place`, Password = server
  password. No pairing link is required.
- Optional pairing: `opencode pair --url https://opencode-mobile.rohan.run.place`
  creates a single-use code valid 5 minutes. The redeemed session token is
  HMAC-signed with the server password and remains valid until the password is
  rotated (about 400 days).
- Rotating the server password invalidates paired tokens and also requires
  updating the injected `Authorization` Basic headers in the SSO-protected
  nginx server blocks.

## Verification

```bash
# No credentials must return 401 (not a 302 Authelia redirect)
curl -sS -o /dev/null -w '%{http_code}\n' https://opencode-mobile.rohan.run.place/api/info

# Correct password must return 200
PW=$(opencode service get password)
curl -sS -o /dev/null -w '%{http_code}\n' -u "opencode:$PW" https://opencode-mobile.rohan.run.place/api/info
```

Expected: `401`, then `200`. The root path `/` serves the public OpenCode SPA
shell (`200`), which is what the Uptime Kuma monitor probes.

## Monitoring, config tracking and housekeeping

- Uptime Kuma monitor **#44 `OpenCode Mobile (A1)`** probes
  `https://opencode-mobile.rohan.run.place/` every 60 s (2 retries, 30 s retry
  interval) in the **Development & Workspaces** group, with email (`Homelab
  Email Alerts`) and Alert Ingest webhook notifications. The definition is kept
  in `Infra/scripts/kuma-add-health-monitors.py`.
- Live nginx config is versioned in the local git repo
  `/home/ubuntu/Workspace/authelia/nginx` (`default.conf` on `main`). Commit
  edits with `firm-change commit authelia-nginx -m "..." --actor <slug>` so the
  `OpenCode-Session` / actor trailers are recorded. If left uncommitted, the
  Drift Watch fallback commits as `Unattributed Change` with
  `Attribution: unverified`; it cannot identify who edited the file.
- Secret-redacted config history is mirrored to `/var/lib/firm-config-history`
  by `firm-config-snapshot` every 10 minutes. Check with
  `firm-config-history log authelia/nginx/default.conf`.
- Secret-bearing configs are preserved in the age-encrypted backup bundle from
  `sudo /home/ubuntu/Memory/Infra/scripts/backup.sh`; never commit plaintext
  nginx configs to the public docs repo.
- Session housekeeping: `opencode-session-purge.timer` runs daily at 04:15 UTC
  and deletes archived sessions older than 10 days via
  `/usr/local/bin/opencode-session-purge`.

## Credential sync

- Credential sync: `/usr/local/bin/opencode-cred-sync.sh` (selector fixed 2027-01-02:
  `active=1 order by time_updated desc limit 1` on the `opencode` table,
  so the latest active credential row is picked instead of an arbitrary row).
  Runs via `opencode-cred-sync.timer` every 10 minutes; syncs credentials
  from OpenCode Console (`opencode.ai`) to the a1 agent store and the
  `paperclip` container store. The selector change resolves the incident where
  an inactive `opencode` Personal row caused gateway 401s after console
  re-login (see `incident-ai-gateway-console-401-2027-01-02.md`).
- `firm-cred-sync-failure.service` — oneshot unit that runs
  `/usr/local/bin/firm-ai-gateway-guard cred-check --sync-failed`, fired when
  `opencode-cred-sync.service` fails.
- `firm-ai-gateway-guard.service/timer` — synthetic completion probe +
  cred-sync health check, every 15 min on a1; alerts once per incident via
  Brevo egress (`firm_alert_egress`).

## Change history

- 2026-12-24: Added `opencode-mobile.rohan.run.place` vhost, removed IP
  allowlist in favor of OpenCode password auth, added Uptime Kuma monitor #44,
  and documented the setup.
- 2027-01-02: Credential sync selector fixed to `active=1 order by time_updated
  desc limit 1`; `firm-ai-gateway-guard` service/timer and
  `firm-cred-sync-failure.service` added (see guard rollout in architecture).
