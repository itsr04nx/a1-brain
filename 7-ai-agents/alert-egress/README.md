# Firm external monitoring + Brevo alert egress (Phase 1 items 3+4)

Prepared 2026-12-31 by Muse; egress rewired Resend -> Brevo 2026-12-31
(Resend rejected rohan.run.place: free public domain providers not
allowed). Brevo domain authenticated, sender alerts@rohan.run.place
verified, Free 300/day. Egress is inert until Rohan pastes the Brevo API
key "firm-alerts" into the env file. See
`~/workspace/firm-offload-audit.md` §3/§6 (local) for the audit context.

## 1. Alert-ingest inventory (as found)

- Service: `homelab-alert-ingest.service` on a1-agent, User=paperclip,
  ExecStart `/usr/local/bin/homelab-alert-ingest` (650-line Python,
  root-owned). **It is not in any firm-change tracked repo** — the binary
  in /usr/local/bin is the only copy, which is why the egress module and
  the ingest patch live here in the memory repo.
- Listens 172.30.0.1:17175; `POST /hooks/kuma`, `POST /hooks/netdata`,
  `GET /health`, `GET /alerts`. Token auth via `X-Alert-Token`.
- Config: `/etc/homelab-alert-ingest/config.json` (root:paperclip 640),
  keys: `paperclip_url, company_id, assignee_agent_id, origin_user,
  token_file, listen_host, listen_port, email_fallback, email_to`.
  Token file alongside it. State: `/var/lib/homelab-alert-ingest/alerts.db`.
- Normal path: creates/updates a Paperclip issue for the IT Admin agent
  and wakes it. **Email is only a fallback** when Paperclip handling
  raises: `fallback_email()` -> `firm_mail_lib.send_and_record_email()`
  -> SMTP_SSL 127.0.0.1:465 (docker-mailserver on a1, config
  `/etc/firm-mail/config.json`, keys incl. `smtp_host/smtp_port/smtp_user/
  smtp_pass/imap_*`) to `email_to` (it-admin-agent@rohan.run.place).
  Note: despite the audit shorthand, this path is **not Mailpit**;
  Mailpit is the dev/alert sink container on micro-1 and is not in the
  alert-ingest send path.
- Dedupe/guards already present: dedupe key `source:target_id`, 6h window
  (12h for cpu/ram/disk resource targets), identical DOWN <3min ignored,
  duplicate recovery <1h ignored, wake cooldown 30min (60min resource),
  storm guard >8 new issues/10min collapses to one ALERT STORM task,
  core-parent (authelia/redis/nginx/lldap) downstream collapse.
- Telegram: **no bot token / telegram config found** in systemd units,
  /usr/local/bin, /usr/local/lib, alert-ingest or firm-mail config on a1,
  nor systemd//usr/local/bin on micro-1 (existence check only).

## 2. Brevo egress (ready-to-enable, deployed inert)

- Module `/usr/local/lib/firm_alert_egress.py` (source:
  `firm_alert_egress.py` here), imported by alert-ingest.
- Config via environment or `/etc/homelab-alert-ingest/alert-egress.env`
  (root:paperclip 640, template `alert-egress.env.example`):
  `BREVO_API_KEY` (empty = inert), `ALERT_FROM` default
  `Rohan Alerts <alerts@rohan.run.place>`, `ALERT_TO` preset to
  its.r04nx@gmail.com, optional `BREVO_DAILY_LIMIT` (default 90, under
  Brevo free 300/day), `ALERT_COOLDOWN_SEC` (default 3600),
  `BREVO_API_URL` (test override).
- Behaviour: key absent -> existing local SMTP fallback, unchanged.
  Key present -> Brevo `POST https://api.brevo.com/v3/smtp/email`
  (`api-key` header, sender/to/subject/textContent); on Brevo error ->
  local SMTP fallback. New SEV-1 (and ALERT STORM) issues also send an
  external paging copy via Brevo only (no local copy, so nothing
  changes until the key exists).
- Rate guard (persisted `/var/lib/homelab-alert-ingest/egress-state.json`):
  token bucket burst 10, refill = daily-limit/day; hard cap 90/day UTC;
  per-dedupe-key cooldown 1h. Suppressed sends are not rerouted locally.
- Tests: `test_firm_alert_egress.py` — 10 mock tests (Brevo send shape,
  default sender, no-key fallback/skip, cooldown, daily cap, burst
  bucket, Brevo-error fallback). No real key, no real email.
- Enable: paste key after `BREVO_API_KEY=` in the env file (Rohan does
  this himself; never commit/chat the key), then
  `sudo systemctl restart homelab-alert-ingest`, watch
  `journalctl -u homelab-alert-ingest` for `external notify brevo-sent`
  / `fallback email egress ...`. Rollback: empty the key + restart.
- Test send after enabling (one real email to ALERT_TO):
  `sudo -u paperclip python3 -c "import sys; sys.path.insert(0,'/usr/local/lib'); import firm_alert_egress as e; print(e.send_alert_email('[TEST] Firm Brevo egress','Brevo alert egress test from a1.',dedupe_key='manual-test'))"`

## 3. Healthchecks.io readiness

- Helper `/usr/local/bin/firm-hc-ping` installed on a1 + micro-1
  (source `firm-hc-ping` here). Reads ping URLs from root-only
  `/etc/firm-healthchecks.env` (600; template
  `firm-healthchecks.env.example`, installed empty/commented).
  Missing file/key = silent exit 0, so drop-ins are safe to install
  before checks exist. All candidate services run as root (no User=),
  so the root-only env file is readable from ExecStopPost.
- **Installed 2026-12-31.** Healthchecks.io account via Gmail magic
  link (its.r04nx@gmail.com; no Google OAuth offered, Rohan approved
  the exception), Hobbyist free plan (20 checks). 6 checks created
  (daily period/grace): workspace-backup, paperclip-backup-rotate,
  firm-github-uplink-backup, firm-stale-sweep, certbot (a1) and
  ai-gateway-db-backup (micro-1). Ping URLs live only in
  /etc/firm-healthchecks.env (root:root 600) on each host; never in
  repo/docs/chat. Drop-ins
  /etc/systemd/system/<unit>.service.d/healthchecks.conf run an
  ExecStopPost shell test on SERVICE_RESULT=success, then
  firm-hc-ping <check-name> --success (success-only ping; failure =
  missing ping = Healthchecks alert). daemon-reload done both hosts;
  one test ping per check returned HTTP 200 OK 2026-12-31. Note
  certbot check covers a1 certbot.timer only; micro-1 certbot is not
  pinged. uptime-kuma-backup not wired (not in created check set).

Candidate checks (start with daily/backup; schedules UTC as configured):

| Host | Unit | Schedule | Suggested HC period / grace |
|---|---|---|---|
| a1 | workspace-backup.service | 03:00 + 15:00 daily | 12h / 2h |
| a1 | paperclip-backup-rotate.service | hourly :00 | 1h / 30m |
| a1 | firm-github-uplink-backup.service | 22:00 UTC daily | 1d / 2h |
| a1 | uptime-kuma-backup.service | 03:40 daily | 1d / 2h |
| a1 | firm-stale-sweep.service | 03:30 UTC daily | 1d / 2h |
| micro-1 | ai-gateway-db-backup.service | 03:45 daily | 1d / 2h |

Later/optional (higher frequency, alert-fatigue risk): dnsexit-update
(5m), firm-config-snapshot (10m), firm-repo-sync (15m), certbot (12h,
both hosts). Recommend adding dnsexit-update only after the daily set
has run quiet for a week; period 5m / grace 10m.

## 4. External probe spec (UptimeRobot or equivalent)

Verified from a1 with `curl -I` 2026-12-31 ~02:10 IST. Caveat: from a1,
public DNS resolves to a1's own public IP (130.210.25.74; apex
92.4.81.80), so this proves vhost semantics, not external reachability —
the external monitor itself is the real test. Do not follow redirects
for the 301/302 checks, and never probe with credentials.

| Monitor | URL | Expect | Keyword |
|---|---|---|---|
| offer | https://offer.rohan.run.place/ | 200 | `The $0 Firm` |
| auth | https://auth.rohan.run.place/ | 200 | `Sign In` |
| apex | https://rohan.run.place/ | 301, Location https://firm.rohan.run.place/ | — |
| paperclip | https://paperclip.rohan.run.place/ | 302 to auth.rohan.run.place (nginx+Authelia alive) | — |
| mailpit (optional) | https://mailpit.rohan.run.place/ | 302 to auth | — |
| firm (optional) | https://firm.rohan.run.place/ | 200 | — |

Suggested: 5-min interval, alert after 2 consecutive failures, notify
an external mailbox (and Telegram if Rohan creates a bot — none exists
today). Note offer/auth/paperclip share a1, so correlated down alerts
are expected; apex is a different host and helps distinguish DNS/apex
vs a1 failure.

## 5. Account-side steps for Rohan/parent (browser work, not done here)

Account rule (Rohan, 2026-12-31): Continue with Google OAuth for all external accounts;
add Gmail as recovery/secondary wherever allowed (domain-expiry risk).

Brevo (done 2026-12-31, except key):
1. Account via Google OAuth its.r04nx@gmail.com, Free 300/day, org
   ObseraSEC. Domain rohan.run.place authenticated (brevo-code TXT +
   brevo1/brevo2 DKIM CNAMEs at DNSExit, TTL 300); existing strict
   DMARC p=quarantine adkim=s aspf=s kept, Brevo p=none not added.
   Sender alerts@rohan.run.place verified.
2. Rohan creates API key "firm-alerts" and pastes it into
   `/etc/homelab-alert-ingest/alert-egress.env` himself, restarts
   homelab-alert-ingest, runs the §2 test send, confirms delivery +
   journal `brevo-sent`. Guard caps at 90/day by default.
   (Resend account exists but is unusable: it rejects free public
   domain providers as sending domains.)

Healthchecks.io: DONE 2026-12-31 (see section 3). Gmail magic-link
account, Hobbyist free, 6 checks, URLs in root-only env,
success-only drop-ins installed, test pings HTTP 200.

UptimeRobot (or Better Stack / Uptime Kuma external):
1. Create account; add the monitors in §4 exactly as specified
   (keyword check for offer/auth, status-code checks, no redirect
   following for apex/paperclip).
2. Alert contacts: external email (+ Telegram if created); 2-failure
   threshold to avoid flap noise.
