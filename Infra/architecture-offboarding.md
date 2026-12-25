# User Offboarding & Network Policy

#### Workspace controls (Pause / Stop / Restart)
- The MyApps tile on `auth.rohan.run.place` is the **only** place with controls: Pause, Stop and Restart. They are rendered by `authelia/nginx/portal/portal.js` and styled by `portal.css`; the streaming page itself has no controls.
- Requests go to `https://auth.rohan.run.place/portal/api/workspace[/{action}]`. nginx gates that location with `auth_request /internal/authelia/authz` and forwards it to `browser-gateway` with a `Remote-User` header. The gateway only ever acts on `ff-<Remote-User>`, so a user cannot control another user's workspace.
- Semantics: **Pause** = `docker pause` (freezes CPU, keeps memory and the live desktop); **Resume** = `docker unpause` (same container, same tabs); **Stop** = `docker stop -t 15` (frees memory, keeps the `ff-<user>-config` volume and files); **Start** = resume a paused session in place, or `docker start` an exited one, plus health wait; **Restart** = recreate the container, giving a fresh labwc/Firefox session while keeping the volume and IP.
- Docker refuses `stop`/`kill` on a paused container, so Stop unpauses first; Restart recreates it.
- Unauthenticated calls return `401 {"detail":"unauthenticated"}` via the `@ws_unauth` location instead of an HTML redirect, so the card can show a clear failure.
- The card reflects Docker state: `Running`, `Paused`, `Stopped` or `Not started`. A paused session shows **Resume** in place of Pause.
- Bump `portal.js?v=` / `portal.css?v=` in `nginx/default.conf` whenever the portal assets change, or browsers keep the old bundle.

#### Idle standby (automatic pause, then stop)
- Two stages, both driven by `idle_reap_once()` in `browser/gateway/gateway/sessions.py` every 60 s:
  - `IDLE_PAUSE_MINUTES=20` (default): `docker pause`. The desktop, Firefox tabs and apps stay in RAM; only CPU is freed. This is the standby state.
  - `IDLE_STOP_MINUTES=1440` (24 h, default): `docker stop -t 20`. RAM is freed too. `0` disables the stage.
- `last_seen` is refreshed by every authenticated request and by the viewer probe, so an open/connected Selkies stream keeps a session awake. A session pauses only after the stream is disconnected (tab closed or network gone) and 20 idle minutes pass.
- Paused sessions **count toward `MAX_SESSIONS`**: they still own their slot and RAM. Resuming a paused session therefore never hits the capacity check; it unpauses in place (or recreates first if the container is stale). Starting a *stopped* session at capacity still returns `429`.
- Paused containers cannot `exec`, so the viewer probe runs only for `running` containers. Stopping a paused session unpauses it first, then stops it.
- Manual Pause/Resume/Stop refresh `last_seen`, so a deliberate pause gets a fresh 24 h clock instead of being stopped moments later.
- The MyApps card shows `Paused` and swaps Pause for **Resume**; opening MyApps also calls `ensure_session()`, which wakes the paused session automatically.
- Operational note: `ff-sadik` was paused manually before this feature; it will be stopped automatically once its `last_seen` passes 24 h.

#### Desktop resilience (Firefox relaunch)
- `selkies-desktop` is the foreground session process. If it exits, `startwm_wayland.sh` kills labwc and the whole desktop ends, which looks like a "missing desktop".
- Closing the last Firefox window leaves no taskbar entry, which looked like "Firefox won't reopen".
- `seed_desktop()` in the gateway now seeds every new session (and existing ones idempotently):
  - `~/.config/selkies-desktop/config` with `launchers = firefox.desktop` and `favorites = firefox.desktop`, giving a quick-launch button beside the start button and a pinned start-menu entry;
  - `~/Desktop/Firefox.desktop`, a double-click desktop icon;
  - `touch ~/.config/panel-reload` so the running panel rescans immediately.
- Firefox tolerates a stale `.parentlock` after an unclean stop, so Restart reliably brings the browser back.

#### Screen sharing broker (secure per-share links)
- **Dedicated share subdomain**: `https://<32-hex-id>.share.rohan.run.place/` (wildcard DNS resolves to the host IP).
- **Bearer token credential**: the URL fragment `#token=<token>` carries a per-share token with a role (`viewer`, `controller`, `take`).
- **Broker endpoint**: `/api/workspace/share` handles creation, listing and revocation.
- **Secure mode**: all shares use Selkies secure mode (`SELKIES_ENABLE_BASIC_AUTH=false`, `SELKIES_ENABLE_COLLAB=true`).
- **Owner token delivery**: `/owner/connect` returns `/?token=<owner-token>` for MyApps access.
- **Token sync**: `sync_selkies_tokens()` synchronizes the owner token and active share tokens with the running Selkies container.
- **Revocation**: `revoke_workspace_share()` sets `revoked_at`, invalidates the token table and disconnects clients immediately.
- **Take-control**: `mk_control=true` gives a guest full keyboard/mouse control while the owner watches.
- **TTL**: shares expire after a configurable 15 m–24 h window and are revoked automatically.
- **Email notification**: share creation calls `_share_audit()` and `send_share_email()` to the owner's inbox.

#### Share email notifications
- **Sender**: `myapps@rohan.run.place` (MyApps Workspaces); **Reply-To**: `admin@rohan.run.place`.
- **Subject**: `[MyApps] {mode_label} link created for your workspace`.
- **Body**: greeting with display name, mode description, expiry, creation attribution (who/when/IP), share link with copy button, role description, security reminder, signature.
- **Delivery**: SMTP to `mailserver:587` with STARTTLS, login `admin@rohan.run.place`; verified by delivering to `rohan@rohan.run.place`.

#### Share integration points
- **Gateway**: `/api/workspace/share` (create/list/revoke), `/share/authorize`, `/share/ping`.
- **Portal**: Share button on the workspace card plus the share dialog modal.
- **nginx**: share server block with `share.crt`/`share.key`, the `share_noquery` log format and a `no-referrer` Referrer-Policy.
- **Selkies**: secure mode (`SELKIES_MASTER_TOKEN`, `POST /api/tokens`) enforces per-share roles.
- **Token lifecycle**: owner token stable, share token short-lived, token sync TTL 3 s.

#### OpenCode web UI (workspace-backed)
- **Route**: `https://opencode.rohan.run.place/` proxies to the OpenCode v2.4.3 instance inside `ff-rohan` (`172.30.0.11:4096`), launched by `/config/.local/bin/opencode-web` from `labwc` autostart.
- **Shared instance**: the workspace IDE and the web UI share `HOME=/config`, `opencode.db` and the provider login; the IDE service stays on `127.0.0.1:49374`.
- **SSO**: nginx requires an Authelia `two_factor` session (`admins`, `opencode`, `ai-dev-core`, `service-accounts`, `agents`, `apps-all`) and injects the upstream Basic header itself, so the browser never sees the service password.
- **Start on demand**: `/internal/opencode-authz` in `browser-gateway` authenticates the request, starts or unpauses `ff-rohan`, waits for port 4096 and refreshes `last_seen`; a 15 s ready-cache avoids repeated waits and `@oc_starting` renders a holding page while the instance boots.
- **Idle standby**: covered by the MyApps idle policy; an open stream refreshes `last_seen`, so the instance pauses only after the stream disconnects.
- **Assets**: `_assets`/`icons` and `site.webmanifest` skip the auth subrequest but still proxy to the workspace instance.

#### OpenCode on the A1 host (admin-only)
- **Purpose**: `https://opencode-host.rohan.run.place/` exposes the host's own `opencode.service` (v2.2.5, systemd, `opencode serve --service --port 4096 --hostname 0.0.0.0`) for debugging and IT operations.
- **Reachability**: nginx reaches it at `172.30.0.1:4096` over `browser-net`. ufw allows 4096 only from `172.16.0.0/12`; it is never public.
- **Admin gate (external)**: Authelia rule `opencode-host.rohan.run.place` -> `two_factor`, subject `group:admins`; everyone else hits `default_policy: deny`.
- **Admin gate (in-container)**: sessions reaching nginx from `172.30.0.x` bypass Authelia by IP, so `browser-gateway` also enforces the admin-only host list (`firewall`, `metrics`, `jobs`, `opencode-host`). Non-admins get `403 Admins only`.
- **TLS**: dedicated Let's Encrypt certificate `opencode-host.rohan.run.place` (webroot, expires 2027-03-04) with a deploy hook that copies `fullchain.pem`/`privkey.pem` into `authelia/nginx/ssl/opencode-host.{crt,key}` and reloads nginx.
- **Credential**: the host service password lives in `/home/ubuntu/.config/opencode/service.json`; nginx injects the matching Basic header, so admins never handle it.
- **Mobile app endpoint**: `https://opencode-mobile.rohan.run.place/` proxies to the same `172.30.0.1:4096` instance with **no Authelia and no IP allowlist**; OpenCode Basic auth (`opencode` + server password or paired session token) is the gate, nginx does not inject an Authorization header, and Kuma monitor `#44` checks it. See [../6-services/opencode/README.md](../6-services/opencode/README.md).
- **Portal**: admins additionally see the **OpenCode (A1 Host)** card; the workspace card stays the shared `ff-rohan` instance.
- **Verification**: `rohan`/`admin` -> `200` on `/`, `/api/config`, `/api/session`; unauthenticated -> `302` to `auth.rohan.run.place`; `jack`/`sohamp` -> `403` at the gateway and `deny` in Authelia.

### 6. User Offboarding & Network Policy (Phase 1)

Deleting a user in LLDAP is **not** an offboarding action. LLDAP deletion only stops new
password logins; the Authelia session in Redis, the `ff-<user>` container, the
`ff-<user>-config` volume, the profile, the Squid ACL, the AdGuard client, the mailbox and
the stored `authelia_cookie` all survive. Offboarding is therefore an explicit,
admin-driven workflow with a reversible first step.

#### Phase 1 scope (implemented)
Phase 1 is **Disable / Enable only**. It never deletes user data. Encrypted export and
permanent purge are Phase 2.

- **Admin page**: `https://auth.rohan.run.place/admin/offboarding`, also reachable from the
  admin-only **User Administration** card in the MyApps portal. nginx gates the page and
  `/admin/offboarding/api/` with `auth_request` and forwards `Remote-User` /
  `Remote-Groups`; the gateway enforces `admins` / `lldap_admin` membership.
- **Disable** (reversible) does all of the following in one call:
  1. records the user in the `offboarding` table (`state=disabled`, actor, reason,
     `retention_days`, `legal_hold`);
  2. stops `ff-<user>` (unpausing first if needed) but keeps the container and volume;
  3. clears `sessions.authelia_cookie` and revokes the SSO session;
  4. quarantines the user's IP in `released_ips` so `allocate_ip()` cannot hand it to
     another user during the retention window (or indefinitely under legal hold);
  5. re-renders the IP-based Squid ACLs and removes the user from AdGuard clients;
  6. writes an `offboarding_audit` row.
- **Enable** restores `state=active`, clears the IP quarantine and re-renders policy.
- **Legal hold / retention** are per user: default **30 days**, overridable per user, and
  `legal_hold=1` pins the IP and blocks future purge indefinitely.
- **Reconcile report**: every 10 minutes, and on demand at
  `GET /admin/offboarding/api/reconcile`, the gateway compares LLDAP with `sessions`,
  `ff-*` containers, `ff-*-config` volumes, `profiles/`, and `squid/users/`. Orphans are
  reported and logged; nothing is deleted automatically.
- **Gateway enforcement**: `internal_authz` rejects a disabled or LLDAP-deleted user with
  `403 Account disabled or removed.` even if Authelia still holds a valid session.
  `ensure_session()` and the workspace-control API refuse the same users, so a deleted
  account cannot restart or reach its workspace.

#### Policy is keyed by username, not IP
Container IPs are recycled. Storing admin bandwidth or adult/safe-search exemptions
against an address lets the next user inherit them.

- The gateway stores policy in `network_policy` (per username) and `offboarding`
  (per username), then **renders** the address lists on every change:
  - `squid/users/admin_ips.txt` — unlimited-bandwidth pool, from live `admins` /
    `lldap_admin` users;
  - `squid/users/adult_exempt_ips.txt` — adult-content exception, from
    `network_policy.adult_exempt`.
- Disabled and LLDAP-deleted users are excluded from both files, so a released address
  loses its privileges immediately.
- `squid.conf` uses `acl admin_users src "/etc/squid/users/admin_ips.txt"` and
  `acl adult_exempt src "/etc/squid/users/adult_exempt_ips.txt"` with
  `http_access deny blocked_adult !adult_exempt`. Never hardcode an IP in `squid.conf`.
- `sync_adguard_clients()` keeps AdGuard clients aligned with the same username→IP map and
  deletes the client of a disabled user. Per-user **safe-search exemption** maps to
  `use_global_settings=false` for that client.
- **Global safe search** is a single switch for everyone. It is exposed as the *Global
  filtering → Safe search* checkbox at the top of the admin page
  (`GET/POST /admin/offboarding/api/filtering`), and it is the same setting as AdGuard
  Home → *Settings → General → Safe search*. Per-client overrides remain under
  *Settings → Clients*.
- AdGuard's API has **two body-less endpoints**: `POST /control/safesearch/enable` and
  `POST /control/safesearch/disable`. The request body is ignored, so posting
  `{"enabled": false}` to `/enable` still **enables** it. Always choose the endpoint by the
  desired state.
- `sync_lldap_groups()` no longer re-grants a hardcoded admin list on every call, which
  previously survived user deletion and could re-create orphan memberships.

#### Operational notes
- Disable is the correct response to a departure. Delete from LLDAP only after the user is
  disabled and the retention window has passed.
- `request_identity()` trusts `Remote-User` only from nginx, loopback, `172.18.0.x`, or a
  non-session `172.30.0.x` peer; a browser session cannot spoof another user.
- `internal_authz` reads `X-Real-IP` (set by nginx), never client-supplied
  `X-Forwarded-For`.
- Backup before changing policy files: each change is small and auditable, and the
  `offboarding_audit` table is the record of who did what.

#### Phase 2 (planned, not implemented)
Export → Purge, with explicit approval:

1. `tar` the volume + profile + maildir; `age`-encrypt with the existing `a1-brain` key;
   upload to a dedicated OCI bucket; record object path and SHA-256.
2. Purge only after retention expires and no legal hold is set; require two-person
   approval.
3. Remove container, volume, profile, Squid `.conf`, AdGuard client, `sessions` row, mail
   account + maildir, and any orphan group memberships; append a JSONL audit entry.
