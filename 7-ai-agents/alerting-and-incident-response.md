# Monitoring Alerts → IT Admin Agent → Human Incident Emails

> **Modular playbook:** this file is the full reference; day-to-day rules are split into
> [incident-response/README.md](incident-response/README.md) — [pipeline](incident-response/pipeline.md),
> [authority matrix](incident-response/authority-matrix.md),
> [human notification](incident-response/human-notification.md),
> [incident records](incident-response/incident-record.md) and
> [lessons learned](incident-response/lessons-learned.md).
> **Status:** live (2026-12-13)
> **Owner:** IT Admin Agent (`it-admin-agent@rohan.run.place`)
> **Humans notified:** `it-alerts@rohan.run.place` (distribution alias)

This document describes the automated incident-response pipeline: how monitoring alerts reach
the IT Admin Agent, what the agent is allowed to do without asking, how incidents are recorded,
and which corporate HTML email template is used for ETA / update / escalation / resolution mails.

---

## 1. Pipeline

```
Uptime Kuma (webhook, all monitors)  ─┐
                                     ├─►  homelab-alert-ingest (a1, 172.30.0.1:17175)
Netdata (custom_sender → webhook)   ─┘        │  normalise · dedupe · storm-guard · serialise
                                              ▼
                                   Paperclip task `[ALERT] SEV-x · <target> · <status>`
                                   assignee = IT Admin Agent, priority high/medium/low
                                              │  (heartbeat invoked immediately)
                                              ▼
                                        IT Admin Agent run
                         verify → remediate (authority matrix) → rename `INCIDENT (...)`
                             → ETA mail → incidents.md → resolution + RCA mail → close
```

**Why a webhook and not only email:** Kuma and Netdata run on the same host as the mailserver, so
an email-only path goes blind exactly when `a1`, `mailserver` or `authelia` is the thing that broke.
`homelab-alert-ingest` calls the Paperclip API directly over `browser-net`; email remains a fallback
(Netdata falls back to `msmtp` → `it-admin-agent@`, and the ingest falls back to `firm-mail` if
Paperclip is unreachable).

---

## 2. Components

| Component | Location | Notes |
|---|---|---|
| Ingest service | `homelab-alert-ingest.service` → `/usr/local/bin/homelab-alert-ingest` | `172.30.0.1:17175`, runs as `paperclip`, hardened unit |
| Ingest config | `/etc/homelab-alert-ingest/config.json` | company id, assignee agent id, port |
| Ingest token | `/etc/homelab-alert-ingest/token` (0640 `root:paperclip`) | required header `X-Alert-Token` |
| Ingest state | `/var/lib/homelab-alert-ingest/alerts.db` | `alerts` (dedupe keys) + `events` (audit trail) |
| Kuma notification | `IT Admin Agent (Alert Ingest)` (`notification.id=2`) | bound to every active monitor |
| Kuma self-monitor | `Alert Ingest (Agent Pipeline)` (monitor 39) | `http://172.30.0.1:17175/health` |
| Netdata config | `/home/ubuntu/Workspace/browser/netdata/health_alarm_notify.conf` | `custom_sender()` posts to the ingest |
| HTML mail CLI | `/usr/local/bin/firm-incident-mail` | renders the corporate template, sends via `firm-mail` |
| Template | `/usr/local/lib/firm_incident_template.py` | table-based, inline CSS, Gmail/Outlook/SnappyMail safe |
| Agent runbook | Paperclip `it-admin-agent` → `instructions/AGENTS.md` §5 | authority matrix, hard stops, drill handling |

### Endpoints

| Method | Path | Purpose |
|---|---|---|
| `POST` | `/hooks/kuma` | Uptime Kuma webhook payload (`monitor`, `heartbeat`, `msg`) |
| `POST` | `/hooks/netdata` | Netdata form payload (`host`, `alarm`, `status`, `chart`, `info`, …) |
| `GET` | `/health` | liveness + open alert count |
| `GET` | `/alerts` | last 50 alert records (debug) |

All write paths require `X-Alert-Token`; unauthenticated requests get `401`.

---

## 3. Alert handling semantics

| Situation | Behaviour |
|---|---|
| First DOWN / WARNING / CRITICAL for a target | New Paperclip task, agent heartbeat invoked |
| Repeat for the same target within 6 h | Comment on the existing task, **no** new task; agent re-wake throttled to every 30 min (60 min for CPU/load/RAM/disk) |
| Recovery (`UP` / `CLEAR`) | Comment "recovery detected" + heartbeat; agent verifies and closes |
| `PENDING` / `MAINTENANCE` | Ignored (transitional noise) |
| > 8 new tasks in 10 min | One `ALERT STORM` task; further alerts are suppressed with a comment |

Severity mapping: `SEV-1` for auth/identity/mail/DNS/resource-critical targets and Netdata
`CRITICAL`; `SEV-2` for a general monitor DOWN; `SEV-3` for Netdata `WARNING`.

Dedupe key = `<source>:<target id>` (Kuma monitor id, or `chart|alarm` for Netdata).

---

## 4. Authority matrix (summary — full version in the agent runbook)

| Allowed alone | Needs human approval | Never |
|---|---|---|
| Read logs/metrics/state; restart a single non-auth service; `compose up -d` for a stopped service; log/image cleanup; `certbot renew` | Restarting `mailserver`/`authelia`/`lldap`/`authelia-nginx`; firewall, DNS, OCI, TLS or access-control changes; anything under `/home/ubuntu/Workspace/authelia` | Data deletion, volume removal, `docker system prune`, manual `docker run` of managed services, editing auth/mail config, muting own monitors |

Escalate to a human on the second failed attempt or any approval-gated change.

---

## 5. Human notification

- **Recipient**: `it-alerts@rohan.run.place` → `admin@`, `rohan@`, `jatin@`, `nargis@`, `sadik@`,
  `soham@`, `sohamp@`, `rohanp@`, `jack.r@`, `it@` (Michael O'Connor). Defined in
  `/home/ubuntu/Workspace/authelia/data/dms/config/postfix-virtual.cf`.
- **Command**: `/usr/local/bin/firm-incident-mail <eta|update|escalation|resolved> …`
- **Template**: **light theme** (white card, RunUI palette — `#2563eb` primary, `#dc2626` /
  `#ea580c` / `#ca8a04` severity accents) with a severity-striped header carrying the incident
  title + ID, colour-coded status strip (severity pill), a bordered key-facts table (incident,
  severity, status, detected, acknowledged, ETA, environment, detected-by), then Summary / Impact /
  Actions taken (numbered timeline with mono UTC column) / Root cause / Verification evidence /
  Next steps, a Paperclip CTA button, and the agent signature. IBM Plex Sans/Mono with
  Arial/Consolas fallbacks. A plain-text alternative is generated alongside.

### Example

```bash
firm-incident-mail eta \
  --incident ROH-142 \
  --title "Authelia SSO unavailable — login blocked for all users" \
  --severity SEV-1 --status investigating \
  --detected "2026-12-13 10:42 UTC" --eta "11:15 UTC" \
  --summary "Authelia returned 502 after the container OOM-restarted." \
  --impact "New logins to all SSO apps fail" \
  --action "10:44 UTC — Confirmed exit code 137 via docker inspect" \
  --evidence "auth.rohan.run.place/api/health returns OK" \
  --next-step "Pin the container memory limit" \
  --issue-url "https://paperclip.rohan.run.place/issues/ROH-142"
```

Preview without sending: add `--preview /tmp/mail.html`, `--dry-run`.

### Threading and duplicate suppression

Every mail used to start a new top-level thread, so one incident produced a wall of separate
messages (2026-12-14: 72 agent mails for ~3 real faults — ROH-111 was sent 4 resolution mails,
ROH-42 5, Cloud Browser 3). `firm-incident-mail` now keeps a ledger at
`/var/lib/firm-incident-mail/threads.db` (module `/usr/local/lib/firm_incident_threads.py`):

| Behaviour | Detail |
|---|---|
| One thread per incident | First mail records its `Message-ID` as the root; later mails go out with `In-Reply-To` + `References` and a `Re:` subject, so they collapse into one conversation |
| ROH ↔ INC linking | The ticket and its `INC-YYYY-MM-DD-NN` record resolve to the same thread automatically, read from the `Memory/incidents.md` index (`--thread-alias` for anything else) |
| Repeat suppression | Same kind inside a cooldown: `resolved` 6 h, `eta` 90 min, `escalation` 60 min, `update` 30 min. Identical content 24 h. No `eta`/`update` after a `resolved` |
| Exit code | A suppressed send exits **0** with `suppressed: <reason>` — it means the humans already have the mail, not that delivery failed |
| Overrides | `--force` (send anyway, still threaded), `--cooldown-minutes N`, `--no-thread` |
| Inspection | `firm-incident-mail --incident ROH-xxx --thread-status`, `firm-incident-mail --list-threads` |

---

## 6. Verification (smoke test)

```bash
# service up?
curl -sS http://172.30.0.1:17175/health

# synthetic Kuma alert (creates a DRILL task, safe)
TOKEN=$(sudo cat /etc/homelab-alert-ingest/token)
curl -sS -X POST http://172.30.0.1:17175/hooks/kuma \
  -H "Content-Type: application/json" -H "X-Alert-Token: $TOKEN" \
  -d '{"heartbeat":{"monitorID":999,"status":0,"msg":"DRILL","important":true},
       "monitor":{"id":999,"name":"Z Alert Pipeline Drill (DRILL)","url":"http://127.0.0.1:1","type":"http"},
       "msg":"[DRILL] pipeline test"}'
```

Drills always carry the `DRILL` marker; the agent verifies the path and does not remediate.

---

## 7. Known lessons (2026-12-13)

- Kuma monitors must target **DNS names**, not container IPs. `Authelia Redis Session Store` pointed
  at `172.18.0.5`; after the redis container was recreated the probe failed with `EHOSTUNREACH`,
  producing a false outage. Target is now `authelia-redis`.
- Only 5 of 38 monitors were bound to a notification before this rollout — 33 services were monitored
  but silent. All active monitors are now bound to the ingest webhook.
- A first-generation agent run "fixed" the false redis alert by editing
  `authelia/config/configuration.yml` (`host: 127.0.0.1` + a redis password) and recreating the
  container with `docker run`, which took SSO down for ~10 minutes. That is why §5.7 "Hard Stops"
  exists in the agent runbook.
- `OpenHands AI` is decommissioned but its monitor expected `200`; it now returns `503` maintenance
  from nginx. Monitor paused instead of alerting forever.
