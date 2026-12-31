# External offload Phase 1 — state and rollback runbook

> **Owner:** Muse (service account) · **Date:** 2026-12-31 · **Status:** Phase 1 live incl. B2/restic backups, one open security rotation (Brevo key, §4)
>
> Purpose: one place that records every external free service the Firm now
> depends on, exactly what was changed, how to verify it, and how to roll
> each piece back to the pre-Phase-1 state. Written at Rohan's request so
> rollback is easy and does not depend on chat history.
>
> **No secrets in this file.** Env var names and file paths only. API keys,
> ping URLs, passwords and tokens live only in the root-only env files named
> below and in the providers' dashboards. This repo (`itsr04nx/a1-brain`)
> is a **public** uplink mirror — treat everything here as public.

## 0. Ground rules that applied (and still apply)

- Identity: all Firm changes as Linux/LLDAP user `muse` over Tailscale
  (a1-agent 100.72.142.64, micro-1 100.100.224.19, micro-2 100.107.161.3),
  git author `Muse <muse@rohan.run.place>`, commits via
  `firm-change commit <repo> --actor muse`. `ubuntu` is break-glass only.
- Money: zero. No payments, no card on file, free plans only. If a service
  demands a card, stop and use the no-card alternative (that is why
  Backblaze B2 replaced Cloudflare R2).
- Accounts: Rohan's standing rule (2026-12-31) is **Continue with Google
  OAuth, `its.r04nx@gmail.com`, for all external accounts**. This superseded
  the earlier `rohan@rohan.run.place`-first rule the same day and is safer
  for domain-expiry lockout (§8). Exceptions, each approved by Rohan and
  logged in the register (§9): Healthchecks.io (no Google OAuth offered,
  Gmail magic link) and Backblaze B2 (no Google OAuth offered, Gmail email
  signup).
- DNS: CNAME delegation per service at DNSExit, **no nameserver move**
  (only the `rohan` subdomain of `run.place` is controlled, so a full
  Cloudflare zone move is not possible anyway).
- Fail-soft: every external dependency degrades back to the Firm or fails
  visibly; none is a new single point of failure for identity, workspaces,
  agent state or secrets, which stay on the Firm.
- **Never touch without a separate decision:** mail records (MX, SPF, DKIM,
  DMARC), Authelia/LLDAP SSO, `dnsexit-update` dynamic-DNS records, and the
  non-HTTP hostnames (mail, smtp, imap, ldap, vpn — never proxy these).

## 1. DNS baseline (authoritative, reconciled 2026-12-31)

Nameservers `ns10`–`ns13.dnsexit.com`. Authoritative answers were reconciled
against public resolvers before any change; an earlier DNSExit panel
reading (apex 216.24.57.252, Google MX, wildcard CNAME) did **not** match
authoritative DNS and is treated as a wrong-zone/misread — recheck in the
browser before trusting the panel record list. Operational truth:

| Record | Value | Notes |
|---|---|---|
| `rohan.run.place` A | `92.4.81.80` | apex, 301 to firm |
| `www` CNAME | apex | |
| Firm subdomains A | `130.210.25.74` | a1 public IP (auth, paperclip, mail, firm, api, …) |
| MX | `10 mail.rohan.run.place` | self-hosted docker-mailserver |
| SPF TXT | `v=spf1 mx a:mail.rohan.run.place -all` | do not relax |
| DKIM | `mail._domainkey` present | mailserver signing |
| DMARC TXT `_dmarc` | `v=DMARC1; p=quarantine; rua=mailto:admin@rohan.run.place; adkim=s; aspf=s` | strict alignment, do not weaken |

`dnsexit-update.timer` on a1 (every 5 min) maintains A records only for:
auth, mailpit, cockpit, user, users, openhands, opencode, mail, browser.
All other subdomains are static A records to the a1 IP. DNSExit API key is
at `/etc/dnsexit/api.key` on a1 (value never in docs/chat). **DNSExit API
TTL is in minutes** — TTL `5` = 300 seconds.

Verify anytime:

```bash
for ns in ns10 ns11 ns12 ns13; do dig +short @$ns.dnsexit.com offer.rohan.run.place; done
dig +short @1.1.1.1 MX rohan.run.place; dig +short @1.1.1.1 TXT rohan.run.place
dig +short @1.1.1.1 TXT _dmarc.rohan.run.place
curl -sI https://offer.rohan.run.place/ | head -5   # expect 200, server: cloudflare
curl -sI https://auth.rohan.run.place/ | head -3    # expect 200
curl -sI https://paperclip.rohan.run.place/ | head -3  # expect 302 to auth
```

## 2. Cloudflare Pages — offer page (DONE, cut over 2026-12-31)

- Account: pre-existing Cloudflare account on `its.r04nx@gmail.com`
  (Continue with Google, Rohan directed; account ID in dashboard URL
  `ba05c15563c9138ccc3f83e7724128b9`). No zones, no payment method.
  Pre-existing Workers `ninja` and `bazaar-ai` untouched.
- GitHub app "Cloudflare Workers and Pages" authorised by Rohan for
  GitHub user `itsr04nx`; Pages project **`firm-offer`** built from
  **`itsr04nx/offer-site`**, production branch `main`, framework None,
  no build command, output directory `/`.
- Preview: `https://firm-offer-f39.pages.dev` (verified 200, title
  "Your company, on free-tier infrastructure | The $0 Firm").
- Custom domain `offer.rohan.run.place` added in Pages (external DNS mode).
- DNS cutover via DNSExit API from a1 as `muse`:
  - Before: `offer A 130.210.25.74 TTL 300` (TTL first lowered 28800 → 300).
  - After: **`offer CNAME firm-offer-f39.pages.dev TTL 300`** on all four
    authoritative nameservers and on 1.1.1.1 / 8.8.8.8.
- Verified after cutover: `https://offer.rohan.run.place/` 200, 86,938
  bytes, correct title, `server: cloudflare`, cf-ray BOM, TLS cert
  CN/SAN `offer.rohan.run.place`, Let's Encrypt YE1, valid
  2026-12-31 → 2027-03-31. MX/auth/paperclip untouched (see §1 checks).
- The authelia-nginx vhost for offer on a1 is **kept as fallback**
  (local `--resolve` check returned 200). Source of truth for content is
  the `offer-site` repo; pushing to `main` redeploys Pages automatically.
  Manual copy into the nginx portal path is only needed to refresh the
  fallback copy.

### Rollback (offer back to a1 nginx)

1. DNSExit API (from a1, key `/etc/dnsexit/api.key`): delete the
   `offer` CNAME (the API requires the content field on delete), then add
   `offer A 130.210.25.74` with TTL `5` (minutes = 300s).
2. Verify: `dig +short @ns10.dnsexit.com offer.rohan.run.place` returns
   `130.210.25.74` on ns10–13 and 1.1.1.1; `curl -sI
   https://offer.rohan.run.place/` returns 200 from nginx (no
   `server: cloudflare`). Allow up to the 300s TTL for resolver caches.
3. Optional full exit: remove the custom domain and delete the
   `firm-offer` Pages project in Cloudflare, revoke the GitHub app.
   Nothing on the Firm depends on Cloudflare after step 1.

## 3. Resend — account created, sending domain REJECTED (dead end, recorded)

- Account: Google OAuth `its.r04nx@gmail.com`, Free plan, Owner. No API
  keys created, no payment method.
- Adding `rohan.run.place` (and `alerts.rohan.run.place`) as a sending
  domain was rejected verbatim: *"Domains from free public domain
  providers are not allowed. Please use a domain you own."* No DKIM/SPF/
  DMARC records were issued and **no DNS was changed** for Resend.
- Consequence: Resend cannot send from this domain unless Rohan registers
  an owned domain (then Resend becomes usable) or Resend support
  allowlists the name. Alert mail therefore uses Brevo (§4). The inert
  Resend-shaped egress code was rewired to Brevo; zero Resend references
  remain in the egress module.
- Rollback: nothing to roll back. The empty Resend account can be left or
  deleted in its dashboard; no Firm config references it.

## 4. Brevo — alert mail egress (DONE, test delivered; KEY ROTATION OPEN)

- Account: Google OAuth `its.r04nx@gmail.com`, Free plan **300 emails/day**,
  organisation shown as `ObseraSEC`, no card. SMTP relay shown in
  dashboard: `smtp-relay.brevo.com:587` (login in dashboard; the API path
  below is what the Firm uses, no SMTP key created).
- Domain `rohan.run.place` **authenticated** in Brevo; sender
  **`Rohan Alerts <alerts@rohan.run.place>` verified**, DKIM signature
  `rohan.run.place`, shared IP, "DMARC is configured".
- DNS records added via DNSExit API from a1 as `muse`, TTL 300
  (API TTL `5`), verified on ns10–13 and 1.1.1.1. Names are relative to
  the `run.place` zone:

  | Type | Name | Value |
  |---|---|---|
  | TXT | `rohan` (apex) | `brevo-code:3e0d5e0e08dbfe0620d1c229ec05ef41` |
  | CNAME | `brevo1._domainkey.rohan` | `b1.rohan-run-place.dkim.brevo.com` |
  | CNAME | `brevo2._domainkey.rohan` | `b2.rohan-run-place.dkim.brevo.com` |

  The brevo-code TXT was added alongside the existing SPF TXT with
  `overwrite=false`; SPF is intact (DNSExit normalised the apex TXT set
  to TTL 300 for both values). Brevo's suggested DMARC
  (`p=none; rua=mailto:rua@dmarc.brevo.com`) was **deliberately not
  added** — the existing strict DMARC (§1) was kept and Brevo accepted
  it: all four dashboard record checks reported Success.
- Egress code: `/usr/local/lib/firm_alert_egress.py` on a1, called by
  `homelab-alert-ingest`. Sends via `POST
  https://api.brevo.com/v3/smtp/email` with `api-key` header, payload
  `sender`/`to`/`subject`/`textContent`. Guardrails kept from the inert
  version: **90/day cap** (under Brevo's 300/day), burst bucket 10,
  1-hour per-dedupe-key cooldown, SMTP fallback via the local
  docker-mailserver on Brevo error, external copy only for SEV-1/storm
  when a key exists. No key = `skipped-no-brevo-config` / SMTP path,
  exactly the pre-Phase-1 behaviour. 10/10 mock tests passed on a1.
- Env: `/etc/homelab-alert-ingest/alert-egress.env` on a1,
  `root:paperclip 640`. Variables: `BREVO_API_KEY`, `BREVO_MCP_API_KEY`,
  `ALERT_FROM` (preset `alerts@rohan.run.place`), `ALERT_TO` (preset
  `its.r04nx@gmail.com`). Backups of the pre-Brevo state:
  `/root/backups/brevo-egress-20261231T044305Z/` on a1.
- Key: Rohan generated API key **`firm-alerts`** (Full access, no fixed
  expiry; expires after 90 days of inactivity) on 2026-12-31 and
  installed it as `BREVO_API_KEY` (via stdin, not shell history).
  `BREVO_MCP_API_KEY` in the same file is the base64
  `{"api_key": …}` MCP wrapper of **the same key** — not a second
  secret; `homelab-alert-ingest` does not read it. Service restarted,
  active, `/health` ok.
- End-to-end test 2026-12-31 ~10:25 IST: `send_alert_email('[TEST] Firm
  Brevo egress', dedupe_key='manual-test-20261231')` → status
  `brevo-sent`, messageId
  `<202612310455.70429203968@smtp-relay.mailin.fr>`, delivery verified
  in Rohan's Gmail from `Rohan Alerts <alerts@rohan.run.place>`.
  Retest command (1h cooldown per dedupe key; change the key to repeat):

  ```bash
  sudo -u paperclip python3 -c "import sys; sys.path.insert(0,'/usr/local/lib'); import firm_alert_egress as e; print(e.send_alert_email('[TEST] Firm Brevo egress','Brevo alert egress test from a1.',dedupe_key='manual-test'))"
  ```

### Exposed-key note — closed 2026-12-31

During creation the `firm-alerts` key was pasted into a public
FlemNotes page. Rohan removed it 2026-12-31 and told Muse to mark
the exposed-key item done.

### Rollback (alert mail back to local SMTP only)

1. Blank the key: set `BREVO_API_KEY=` (and remove `BREVO_MCP_API_KEY`)
   in `/etc/homelab-alert-ingest/alert-egress.env`, then
   `sudo systemctl restart homelab-alert-ingest`. Egress falls back to
   local SMTP / skip exactly as pre-Phase-1; verify `/health` ok and a
   no-key send returns `skipped-no-brevo-config`.
2. Revoke the key(s) in the Brevo dashboard.
3. Optional DNS cleanup via DNSExit API: delete the brevo-code TXT and
   the two `brevo*._domainkey` CNAMEs. **Do not delete the SPF TXT in
   the same apex set, and do not touch DMARC/MX/DKIM mail records.**
   Verify with the §1 dig checks afterwards.

## 5. UptimeRobot — external uptime probes (DONE 2026-12-31)

- Account: Google OAuth `its.r04nx@gmail.com`, Free, no card.
  4 of 50 monitors used, HTTP, **5-minute interval** (free minimum),
  alert contact email `its.r04nx@gmail.com` on every monitor.
  All four Up, 100% at creation, 0 incidents.

  | Monitor URL | ID | Expected semantics |
  |---|---|---|
  | `https://offer.rohan.run.place/` | 805222626 | 200 (Cloudflare Pages) |
  | `https://auth.rohan.run.place/` | 805222628 | 200 (Authelia login) |
  | `https://rohan.run.place/` | 805222629 | redirect followed, Up |
  | `https://paperclip.rohan.run.place/` | 805222632 | 302 to auth counts as Up |

  Dashboard: `https://dashboard.uptimerobot.com/monitors`.
- This is the outside-in watcher: it pages Rohan's Gmail even if a1 (and
  therefore Netdata/Uptime Kuma/alert-ingest) is down.
- Rollback: pause or delete the four monitors in the dashboard, or delete
  the account. Nothing on the Firm references UptimeRobot; no Firm change
  needed. If the domain is not renewed (§8), update monitor URLs to the
  new domain instead of deleting.

### Public status page — status.rohan.run.place externalised (2026-12-31)

Rohan approved moving the public status page external; internal
Uptime Kuma stays running/private on the Firm (not stopped, local
vhost still 200 via --resolve to 127.0.0.1).

- UptimeRobot public status: https://stats.uptimerobot.com/mpDHQ4OGRF
  (custom domain is a paid UptimeRobot feature, so a redirect
  workaround is used instead — no card).
- Cloudflare Pages project firm-status (https://firm-status.pages.dev)
  serves a redirect page (meta refresh + JS) to the stats URL.
  Custom domain status.rohan.run.place added in Pages.
- DNS cutover via DNSExit API from a1 as muse (key /etc/dnsexit/api.key,
  TTL in minutes): before status A 130.210.25.74 TTL 28800 on
  ns10-13.dnsexit.com; TTL lowered to 5, A deleted (content field
  required), CNAME status -> firm-status.pages.dev TTL 5 (=300s).
- Verified: CNAME TTL 300 on ns10-13 and public 1.1.1.1/8.8.8.8
  (caches holding the old 8h TTL may lag). https://status.rohan.run.place/
  200, server: cloudflare, cf-ray BOM, redirect page to the stats
  URL, cert CN/SAN status.rohan.run.place, Let's Encrypt YE2,
  valid 2026-12-31 to 2027-03-31, ssl_verify=0.
- Untouched: offer 200, auth 200, paperclip 302 to auth,
  MX 10 mail.rohan.run.place, auth A 130.210.25.74.
- Rollback: DNSExit API delete CNAME status (content
  firm-status.pages.dev), restore A status 130.210.25.74 TTL 5;
  verify dig @ns10.dnsexit.com + curl 200 from nginx/Kuma vhost.
  Optionally remove the custom domain / Pages project firm-status
  and the UptimeRobot public status page.

## 6. Healthchecks.io — cron dead-man switches (DONE 2026-12-31)

- Account: **Gmail magic-link exception** (Healthchecks offers no Google
  OAuth; Rohan approved 2026-12-31), `its.r04nx@gmail.com`, **Hobbyist
  free plan, 20 checks**, no card, no SMS/calls. Alert integration:
  email to `its.r04nx@gmail.com`. Default "My First Check" deleted.
- Eight checks, tagged `firm` (six original + firm-offsite-backup on
  a1 and firm-offsite-backup-micro1 on micro-1, added 2026-12-31). Ping URLs are secrets: they exist only in
  the env files below and the dashboard — never in docs/chat/commits.

  | Check | Host | Period | Grace | Env var |
  |---|---|---|---|---|
  | workspace-backup | a1 | 1 day | 6 h | `HC_WORKSPACE_BACKUP` |
  | paperclip-backup-rotate | a1 | **1 hour** | **2 h** | `HC_PAPERCLIP_BACKUP_ROTATE` |
  | firm-github-uplink-backup | a1 | 1 day | 6 h | `HC_FIRM_GITHUB_UPLINK_BACKUP` |
  | firm-stale-sweep | a1 | 1 day | 6 h | `HC_FIRM_STALE_SWEEP` |
  | certbot | a1 | 1 day | 12 h | `HC_CERTBOT` |
  | ai-gateway-db-backup | micro-1 | 1 day | 6 h | `HC_AI_GATEWAY_DB_BACKUP` (micro-1 env) |
  | firm-offsite-backup | a1 | 1 day | 12 h | `HC_FIRM_OFFSITE_BACKUP` |
  | firm-offsite-backup-micro1 | micro-1 | 1 day | 12 h | `HC_FIRM_OFFSITE_BACKUP_MICRO1` (micro-1 env) |

  `paperclip-backup-rotate` runs hourly; its check period was tightened
  from 1 day to **1 hour period / 2 hours grace** on 2026-12-31 (status
  Up, last ping minutes before the edit), so a stall now alerts in
  ~1–3 h instead of ~1 day + grace.
- Wiring: helper `/usr/local/bin/firm-hc-ping` on a1 and micro-1; ping
  URLs in `/etc/firm-healthchecks.env` (**root:root 600**; 6 keys on a1,
  2 on micro-1; pre-install template backed up as
  `/root/firm-healthchecks.env.bak-20261231` on each host). Success-only
  systemd drop-ins `/etc/systemd/system/<unit>.service.d/healthchecks.conf`
  (`ExecStopPost` shell test `SERVICE_RESULT=success`, then
  `firm-hc-ping <check> --success`) on all eight real units (offsite drop-ins additionally require
  `EXIT_STATUS=0`, so exit-75 cap-deferred runs never ping); failure =
  missing ping = Healthchecks alert (no `/fail` ping, by design).
  `daemon-reload` done on both hosts; timers enabled, last
  `Result=success`. One test ping per check from its own host:
  **HTTP 200 OK × 8**.
- Caveats: the certbot check covers **a1 `certbot.timer` only** —
  micro-1 certbot runs unpinged (pinging the same URL from micro-1 would
  mask an a1 failure; add another check if wanted, 12 free checks remain).
  `uptime-kuma-backup` is not wired (not in the created set).

### Rollback (remove dead-man switches)

```bash
# on a1 (6 units) and micro-1 (ai-gateway-db-backup, firm-offsite-backup):
sudo rm /etc/systemd/system/<unit>.service.d/healthchecks.conf
sudo systemctl daemon-reload
sudo rm /etc/firm-healthchecks.env   # or restore the .bak-20261231 template
```

Then pause/delete the checks in the Healthchecks dashboard so missing
pings do not alert. Jobs themselves are untouched by the drop-ins, so
removal cannot break the underlying timers. Verify:
`systemctl list-timers` shows the jobs still scheduled and
`systemctl show <unit> -p ExecStopPost` no longer lists the ping.

## 7. Backblaze B2 + restic offsite backups (DONE 2026-12-31)

- Why B2: Cloudflare R2 requires a payment method on file; Rohan's bound
  is no card, so B2 free 10 GB is the offsite target.
- Account: Gmail email-signup exception (Backblaze offers no Google
  OAuth; Rohan approved `its.r04nx@gmail.com` signup 2026-12-31; no card).
  Bucket `firm-restic-backups`, **private, SSE-B2**, endpoint
  `s3.us-east-005.backblazeb2.com`, bucket-scoped application key
  installed only in the root-only env files below (never in docs/chat).
- Installed on a1 and micro-1 (see also
  [offsite-backup.md](offsite-backup.md)):
  - `restic` (a1 0.16.4, micro-1 0.18.1) + `sqlite3`.
  - `/usr/local/bin/firm-offsite-backup.sh` (staging + backup + retention
    `--keep-daily 7 --keep-weekly 4 --keep-monthly 3 --prune`, then
    `restic check`).
  - `/etc/systemd/system/firm-offsite-backup.{service,timer}`, daily
    04:15 UTC + up to 10 min jitter, **timer enabled** on both hosts
    2026-12-31 (next runs 2027-01-01 ~04:19-04:25 UTC).
  - `/root/firm-offsite-backup.env` (root:root 600) on both hosts with
    `B2_ACCOUNT_ID`, `B2_ACCOUNT_KEY`, `RESTIC_REPOSITORY`
    (`b2:firm-restic-backups:a1` / `:micro1`), `RESTIC_PASSWORD`
    (generated 2026-12-31, same password both repos), `FIRM_PROFILE`,
    `INCLUDE_WORKSPACES=1` (Rohan 2026-12-31: include all backups).
  - `RESTIC_PASSWORD` emailed to rohan@rohan.run.place from
    admin@rohan.run.place 2026-12-31; Rohan to move it to his
    password manager and delete the email. Without it B2 backups are
    unrecoverable.
- First backups watched 2026-12-31:
  - a1 snapshot `f26306ae` (05:07 UTC), 8,936 files, restore size
    525.606 MiB, stored raw-data 211.429 MiB, `restic check` clean.
  - micro-1 snapshot `c58a32c2` (05:09 UTC), 183 files, restore size
    34.525 MiB, stored raw-data 18.157 MiB, `restic check` clean.
  - Total stored ≈230 MiB of B2 free 10 GB.
- Restore test **from B2** passed 2026-12-31 (a1): restored
  `lldap-users.db` staging copy + this runbook from snapshot
  `f26306ae`; both sha256 hashes matched the live files and the
  restored DB passed sqlite `PRAGMA integrity_check` (ok). Scratch
  restore deleted.
- Scope: scoped set ≈0.6 GB on a1 (LLDAP/Authelia/Kuma sqlite `.backup`
  copies, newest Paperclip SQL dump, Paperclip config, mail data,
  nginx, SnappyMail, Portainer, `~/Memory`, config history, systemd
  units) + ≈35 MB on micro-1 (gateway.db, mailpit.db, router config).
  User-workspace tarballs included 2026-12-31 per Rohan (all
  backups): watched a1 snapshot `9facc654` incl. 7 latest tarballs
  (symlinks resolved in script), restore 2.463 GiB, added 2.003 GiB
  stored, check clean; micro-1 `ef664e26` check clean. Bucket raw
  total ~2.23 GiB of 10 GB free. Split retention in script: core
  `firm-offsite` 7d/4w/3m, tarballs separate `firm-workspaces`
  keep-last 3 (bounds churn inside free tier), HOME=/root cache fix.
  After repeated no-cache check/stats, B2 returned 403 config
  download both repos (free daily download/transaction caps likely
  exhausted); split-retention verification run pending cap reset /
  next timer. Tarball restore sample also pending cap reset. Separate restic repo paths in one
  bucket (`b2:<bucket>:a1`, `b2:<bucket>:micro1`).

### Remaining follow-ups

- Rohan moves `RESTIC_PASSWORD` from email to password manager, deletes email.
- Set a B2 usage alert so the free tier cannot silently overflow.
- Add a Healthchecks check for `firm-offsite-backup` (free checks remain).
- Verify split-retention backup run after B2 daily cap reset.

### Rollback

```bash
sudo systemctl disable --now firm-offsite-backup.timer   # both hosts
```

That fully returns to the pre-Phase-1 state (on-host backups only);
the script/env can stay inert or be removed. Revoke the bucket-scoped
application key in B2 if abandoning the service. Note: disabling the
timer after backups exist leaves the B2 repo intact for restore —
deleting the bucket is a separate, destructive decision for Rohan.

## 8. Domain tenure — rohan.run.place expiry and lockout prevention

- `rohan.run.place` is a **free second-level name** under DNSExit's
  `run.place`. Rohan does not own it and cannot transfer it to another
  registrar. DNSExit account: `its.r04nx@gmail.com` (Google sign-in),
  all 3 free names used (`rohan.run.place`, `code2earn.run.place`,
  `api.rohan.run.place`), no payment method, DNSExit 2FA off, no
  recovery email.
- Registered **2026-10-25**, **expires 2027-10-25**. Renewal is free
  annually from the domain details page. **Auto-renew is OFF by Rohan's
  decision** (2026-12-31): enabling it requires a valid credit card
  expiring after 2027-10-25 on file, even though renewal costs $0.
  Renew manually for free before expiry. No grace period is stated;
  an unrenewed name is removed and can go to someone else.
- Reminders set for **90 / 60 / 30 / 7 days** before expiry
  (27 Jul, 26 Aug, 25 Sep and 18 Oct 2027, mornings IST), each with a renew-or-migrate checklist:
  renew free in DNSExit, or migrate DNS, every external account email,
  SSO/OIDC redirect URIs, mail records (SPF/DKIM/DMARC), certificates
  and client-facing links to the new domain.
- Lockout posture after Phase 1: every external account below is on
  `its.r04nx@gmail.com` (Google OAuth or Gmail-based), so **none of them
  can lock Rohan out if the domain lapses**. What would break is the
  domain-bound configuration: Pages custom domain, Brevo sending domain
  + DKIM records, UptimeRobot monitor URLs, and all Firm hostnames/mail.
  Migration = re-point those at a new domain using §§2/4/5 above;
  Healthchecks ping URLs and B2/restic repos are domain-independent.

## 9. External account migration register (Phase 1 final state)

| Service | Account | Auth | Plan / cost | State | If domain not renewed |
|---|---|---|---|---|---|
| DNSExit | its.r04nx@gmail.com | Google sign-in | free | domain expires 2027-10-25, auto-renew off | renew free manually or migrate DNS |
| Cloudflare | its.r04nx@gmail.com | Google OAuth | free, no card | Pages `firm-offer` live, offer CNAME cut over | move custom domain to new domain |
| Resend | its.r04nx@gmail.com | Google OAuth | free, no card | domain rejected (free public domain), unused | usable only with an owned domain |
| Brevo | its.r04nx@gmail.com | Google OAuth | free 300/day, no card | domain authenticated, sender verified, egress live, **key rotation open** | re-verify new domain + DKIM records |
| UptimeRobot | its.r04nx@gmail.com | Google OAuth | free, no card | 4 monitors, 5 min, all Up | update monitor URLs |
| Healthchecks.io | its.r04nx@gmail.com | Gmail magic link (exception) | Hobbyist free, 20 checks | 8 checks wired, pings HTTP 200 | nothing (domain-independent) |
| Backblaze B2 | its.r04nx@gmail.com | Gmail email signup (exception) | free 10 GB, no card | bucket firm-restic-backups live, timers enabled, first snapshots f26306ae/c58a32c2 | nothing (domain-independent) |
| GitHub `itsr04nx` | existing | existing | free | mirrors below | n/a |

## 10. GitHub mirrors and the uplink (decision open)

- `firm-change` crash as `muse` fixed 2026-12-31 (traverse-only ACL
  `user:muse:--x` on `/home/ubuntu`; may not survive reprovisioning).
  `firm-change repos` / `status` exit 0, all tracked repos clean.
- Daily uplink `firm-github-uplink-backup.timer` (22:00 UTC) pushes
  registry repos to `github.com/itsr04nx/<repo>` with secret scanning.
  **All 16 existing uplink mirrors are PUBLIC and the uplink script
  force-flips registry repos to public** (it flipped `offer-site` public
  on 2026-12-29). This Memory repo itself (`itsr04nx/a1-brain`) is a
  public uplink mirror. **Decision 2026-12-31: Rohan said keep
  GitHub mirrors Public.** No secrets in any registry repo, ever.
- New **private** mirrors created 2026-12-31, visibility verified
  PRIVATE, deliberately **not** in the uplink registry (adding them
  would force-flip them public): `itsr04nx/browser-infra`,
  `itsr04nx/paperclip`, `itsr04nx/authelia-nginx`. Uplink remotes added
  locally. Do not add these three to the registry without patching the
  force-public behaviour first.
- ai-gateway divergence merged and pushed 2026-12-31 (merge `47e0109`,
  secret scan clean). Known leftovers: `run-ui` origin still stale
  public `r04nx/run-ui`; agent-driver dirty files unbacked.
- Push reality for `muse`: no GitHub credentials for `muse`/root on a1,
  so direct `git push` from a `muse` session fails; Memory commits ride
  the daily uplink (22:00 UTC) to `itsr04nx/a1-brain`. Verify with
  `/var/lib/firm-github-backup/last-run.json` (counts ok/error) and the
  GitHub repo page. Triggering the uplink manually
  (`sudo systemctl start firm-github-uplink-backup`) pushes **all**
  registry repos and re-asserts public visibility — only with Rohan's
  approval, never as a side effect of a docs commit.
- Rollback: mirrors are copies; deleting a GitHub mirror does not affect
  the Firm. Privatising is a dashboard/`gh` visibility change plus the
  script patch above, in that order (patch first, or the next uplink
  flips them back).

## 11. Quick wins shipped with Phase 1

- logrotate fixed on micro-1 and micro-2 (stray `.bak` moved to
  `/var/backups/firm-logrotate-disabled/`); service SUCCESS both.
- browser-gateway healthy again (healthcheck timeout 3s→8s/10s, commit
  `c911d1a`, in private browser-infra mirror); ff-rohan untouched;
  offer/auth/paperclip/myapps verified. Follow-up: cache/async Docker
  list in `/health`.
- Probe baselines recorded: offer 200, auth 200, apex 301, paperclip
  302, mailpit 302.

## 12. Full rollback checklist (undo Phase 1 entirely, in order)

1. Brevo: blank `BREVO_API_KEY`, restart `homelab-alert-ingest`, revoke
   key in dashboard, delete brevo-code TXT + 2 DKIM CNAMEs (§4).
2. Offer: DNSExit delete offer CNAME, restore `offer A 130.210.25.74`
   TTL 300, verify nginx 200 (§2).
3. Healthchecks: remove 6 drop-ins + env files, daemon-reload, delete
   checks in dashboard (§6).
4. UptimeRobot: restore status A 130.210.25.74 (delete status CNAME), delete monitors/account in dashboard (§5).
5. B2/restic: `systemctl disable --now firm-offsite-backup.timer` on
   both hosts; revoke B2 app key if created (§7).
6. Cloudflare/Resend/Brevo accounts: delete in dashboards if desired;
   nothing on the Firm references them after steps 1–2.
7. Final verification: §1 dig/curl checks all green, MX/SPF/DMARC
   unchanged, auth 200, paperclip 302, alert-ingest `/health` ok,
   `firm-change status` clean.

## 13. Open items after Phase 1

1. ~~Brevo exposed-key note~~ removed by Rohan 2026-12-31, done.
2. B2 include-all live (§7); verify split-retention run + tarball
   restore sample after B2 daily cap reset; Rohan move
   RESTIC_PASSWORD email to password manager and delete email.
3. ~~GitHub mirrors decision~~ keep Public (Rohan 2026-12-31).
4. DNSExit panel discrepancy recheck (§1); consider DNSExit 2FA +
   recovery email.
5. Owned domain decision: would unlock Resend, remove expiry risk, and
   make Brevo/Cloudflare configuration permanent (§§3, 8).
6. certbot micro-1 check, uptime-kuma-backup check (14 free checks left).
7. run-ui origin repoint; agent-driver dirty files backup.

## Related docs

- [offsite-backup.md](offsite-backup.md) — restic/B2 preparation detail
- [firm-github-uplink-backup.md](firm-github-uplink-backup.md) — uplink mechanics
- [monitoring/](monitoring/README.md) — Kuma/Netdata/alert routing
- [../5-dns/dns-management.md](../5-dns/dns-management.md) — DNSExit/DDNS
- Muse workspace (not in this repo): `firm-offload-plan.md` (plan +
  register), `firm-offload-audit.md`, `firm-offload-phase1-report.md`
