# Web App Registry — Classes and Labels

> **Owner:** IT Operations · **Updated:** 2027-01-02
> Every web UI in the firm, with its class and where the code lives.
> Class labels are also shown as badges in Repo Explorer (`repo.rohan.run.place`).

## Labels

| Label | Meaning |
|---|---|
| **Custom web app** | Our own code. Private repo. We own the UI and the data. |
| **Custom UI** | Small custom page or front-end that fronts other services. Private repo. |
| **AI agent tool** | Our own code, used by agents or people to run AI work. Private repo. |
| **Internal automation** | Our code with a small control UI or no UI. Private repo. |
| **Custom skin** | Vendor software with our CSS/JS on top. The vendor owns the app logic. |
| **Vendor app** | Third-party code. We only configure it. |

## Custom web apps (private code repos)

| App | URL | Host | Code | Loader |
|---|---|---|---|---|
| Scheduled Jobs & Audit | jobs.rohan.run.place | a1 `:17172` | `/home/ubuntu/Workspace/jobs` | Yes (transition) |
| Firm DB Explorer | db.rohan.run.place | a1 `:17174` | `/home/ubuntu/Workspace/db-explorer` | Yes (skeletons) |
| Incident Viewer | incidents.rohan.run.place | a1 `:17176` | `/home/ubuntu/Workspace/incident-viewer` | Yes (transition) |
| MyAI Copilot | myai.rohan.run.place | a1 `:17177` | `/home/ubuntu/Workspace/myai` | Yes (transition) |
| Repo Explorer | repo.rohan.run.place | a1 `:17178` | `/home/ubuntu/Workspace/repo-explorer` | Yes (transition) |
| Firm AI Gateway | ai.rohan.run.place | micro-1 `:4000` | `/home/ubuntu/ai-gateway` | Yes (skeletons) |
| Firm Site | firm.rohan.run.place | a1 `:17178` | /home/ubuntu/Workspace/firm-site | Yes (transition) |
| RunUI Design System | ui.rohan.run.place | authelia-nginx static | `/home/ubuntu/Workspace/run-ui` | Static (no wait) |
| MyApps / Docs hub | goto.rohan.run.place, internal.rohan.run.place | browser-gateway `:8080` | `/home/ubuntu/Workspace/browser/gateway` | Yes (both) |

## Site access control (internal-only toggle)

The home portal (`internal.rohan.run.place`) has two parts:

- **Internal only** section: tiles whose host uses the nginx rule
  `snippets/internal-only.conf`. That rule allows Docker, Tailscale, LAN and
  localhost, and denies every other network.
- **Site access control**: an admin-only table under the tiles. Each row has a
  switch. The switch writes or removes the `internal-only.conf` include for
  that host in `authelia/nginx/default.conf`, then runs `nginx -t` and reloads.

API: `GET /api/access` lists hosts and state. `POST /api/access` with
`{"host": "...", "internal": true|false}` changes one host. Only members of the
`admins` or `lldap_admin` group can post.

Safety: each change writes a copy to `browser/gateway/access-backups/`. If
`nginx -t` fails, the API puts the old file back and reloads. A host that shares
one server block with other names (for example autoconfig and autodiscover)
changes for all its names together. The nginx `default.conf` mount is `rw` in
`authelia/docker-compose.yml` for this feature.

## Custom skin on a vendor app

| App | URL | Vendor base | Our part | Loader |
|---|---|---|---|---|
| SSO portal (home) | auth.rohan.run.place | Authelia | `authelia/nginx/portal/portal.js`, `portal.css` | Yes (shared kit) |
| 2FA settings | auth.rohan.run.place/settings | Authelia | `portal.js` settings enhancements | Yes (shared kit) |
| Firewall inspector | firewall.rohan.run.place | AdGuard | `lldap_sso_bridge.py` | Vendor UI |

## Internal automation (little or no UI)

| Tool | What it does | Code |
|---|---|---|
| Alert ingest | Uptime Kuma + Netdata alerts to Paperclip tasks | `/usr/local/bin/homelab-alert-ingest` |
| Health API | `/health/*` probes for Kuma | `/usr/local/bin/homelab-health-api` |
| LLDAP SSO bridge | Auto-login for vendor tools | `authelia/lldap_sso_bridge.py` |
| RBAC sync | Authelia groups from LLDAP apps | `homelab-rbac-sync` |

## Vendor apps (third-party)

Authelia, LLDAP (admin UI), SnappyMail, Mailpit, Uptime Kuma, Netdata,
Portainer, AdGuard Home, Squid, Koel, OpenHands, OpenCode, Selkies desktops.

## Loader kit

One shared kit for custom apps:

```html
<link rel="stylesheet" href="https://ui.rohan.run.place/run-ui-loader.css?v=20261219">
<script src="https://ui.rohan.run.place/run-ui-loader.js?v=20261219" defer></script>
```

- Top bar shows on page changes and during first-load fetches.
- Ring overlay shows on page changes (140 ms delay).
- Skeleton classes: `rui-skel`, `rui-skel-line`, `rui-skel-card`, `rui-skel-pill`,
  `rui-skel-stack`, `rui-skel-grid`, `rui-skel-bubble`.

The SSO portal and 2FA settings get the same kit, but served from the same
origin (`/portal/run-ui-loader.css` and `/portal/run-ui-loader.js`), because the
Authelia Content-Security-Policy blocks other origins. Nginx `sub_filter` in
`authelia/nginx/default.conf` adds the two tags to the sign-in page.

Uptime Kuma (`status.rohan.run.place`) is a vendor app. It keeps its own
spinner and gets no loader.

## Feature Notes

- **Repo Explorer Actions Monitor** (added 2026-12-23, commit 0e22113): GitHub-Actions-style `/actions` workflow monitor for `firm-doc-hook` doc-sync pipeline. Routes: `/actions` (global), `/actions/<id>` (run detail with pipeline steps & console logs), `/repo/<id>/actions` (per-repo tab). POST endpoints: `/actions/dispatch`, `/actions/<id>/skip`, `/actions/<id>/requeue`. Reads from `/var/lib/firm-doc-hook/events.db`.
