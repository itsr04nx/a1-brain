# Active Sessions Management (2FA & Security Settings)

> **Owner:** Platform Admin (`rohan`) · **Added:** 2026-12-19
> **Service:** `homelab-sessions.service` (`172.18.0.1:17179`) · **DB:** `/var/lib/authelia-sessions/sessions.db`

Users can view and revoke their active Authelia sessions directly inside **`https://auth.rohan.run.place/settings/two-factor-authentication`** and **`/settings/security`**.

## Architecture

- **Why a session index?** Authelia encrypts session payloads inside Redis (`authelia-session:*`, ~340k keys in DB 0). Scanning DB 0 would overload `a1` and still cannot expose metadata.
- **How tracking works:** Nginx mirrors authenticated hits on `auth.rohan.run.place` (`/` and `/portal-user.json`) to internal `POST /internal/session-tap` (non-blocking, `200ms` timeout). In-memory throttling skips repeat SQLite writes within 60s.
- **Security:** API never returns raw session cookies (uses `sha256(sid)[:24]`). All `/portal/api/sessions*` routes require `auth_request /internal/authelia/authz` (`Remote-User`). Cross-user revocation returns `404`.
- **Real revocation:** `DELETE /portal/api/sessions/<id>` and `POST /portal/api/sessions/revoke-others` send `DEL authelia-session:<sid>` directly to `authelia-redis` (`172.18.0.5:6379`) via RESP2, invalidating the session immediately across all apps.
- **Derived location:** Loopback (`Localhost`), `100.64.0.0/10` (`Tailscale Mesh · Internal`), RFC1918 (`Private LAN · Internal`), public IPs via cached `ip-api.com` lookup (7-day TTL in `ip_geo` table, async).
- **UI:** Injected in `Workspace/authelia/nginx/portal/portal.js` & `portal.css` (`?v=20261223_ocpicker`) with inline SVG device icons (`desktop`, `mobile`, `tablet`, `cli`, `unknown`), IP, location + country code, ISP tooltip, last active (relative + absolute), signed-in time, Redis TTL expiry, last app host, per-device **Revoke**, and **Sign out others** with inline confirm.

## Files & Backups

- Backend: `/home/ubuntu/Workspace/authelia/sessions/app.py`
- Unit: `/etc/systemd/system/homelab-sessions.service`
- Nginx: `/home/ubuntu/Workspace/authelia/nginx/default.conf` (routes `/portal/api/sessions`, `/internal/session-tap`)
- Portal: `/home/ubuntu/Workspace/authelia/nginx/portal/portal.js`, `portal.css`
- Backups: `/root/backups/sessions-20261219/`

## Verification

```bash
systemctl status homelab-sessions.service
curl -s http://172.18.0.1:17179/health
curl -i https://auth.rohan.run.place/portal/api/sessions   # expects 401 without cookie
```
