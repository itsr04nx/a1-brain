# Project QuietOps (`QUIETOPS-2026-12`)

> **Name:** Project QuietOps · **Ref:** `QUIETOPS-2026-12` · **Date:** 2026-12-19
> **Owner:** Platform Admin (`rohan`) · **Backups:** `/root/backups/quietops-20261219/`

Standardization and hardening pass to stop AI-agent self-amplification, duplicate alert storms,
broken/unverified deployments, and escalation loops discovered during the Dec 13–19, 2026 review.

## Why This Was Needed

1. **2-vCPU self-saturation on `a1`:** Paperclip + concurrent agent harnesses drove load to 6–16, triggering CPU alerts, API 401/409/503s, and swap churn.
2. **Dual alert intake:** Netdata/Kuma emails (`firm-mail-bridge`) and webhooks (`homelab-alert-ingest`) opened duplicate issues for the same alarm.
3. **Blind oversight loop:** 7 responder agents paused on Dec 16, yet Priya Raghavan kept sending `--force` escalations every ~1h to 9 mailboxes on `it-alerts@`.
4. **Silent reply bounce:** `it-lead@rohan.run.place` had no mailbox/alias, so Rohan's Dec 17 `"Approved"` reply bounced (`550 5.1.1`).
5. **Unverified "done" claims:** `/etc/cron.d/myai-health-check` lacked the username field and trailing newline and never ran once.

## Exact Changes Made

| Area | File / Resource | Change | Rollback Backup |
|---|---|---|---|
| **Mail alias fix** | `Workspace/authelia/data/dms/config/postfix-virtual.cf` | Added `it-lead@rohan.run.place -> admin@rohan.run.place`; reloaded Postfix (`postmap` + `postfix reload`). | `postfix-virtual.cf.bak_quietops_20261219` |
| **Alert blast radius** | `postfix-virtual.cf` | Trimmed `it-alerts@rohan.run.place` from 9 users down to `admin@rohan.run.place rohan@rohan.run.place`. | same |
| **MyAI health check** | `/etc/cron.d/myai-health-check` -> `myai-health-check.{service,timer}` | Removed broken cron; replaced with systemd timer (2 min). Script now polls `http://100.100.224.19:4000/health`, parses JSON via `python3`, logs to `/var/log/homelab-jobs/myai-health.log`, and sends Kuma `status: 0` (DOWN) / `1` (UP) instead of `2` (PENDING). | `/root/backups/quietops-20261219/` |
| **Escalation cap** | `/usr/local/bin/firm-incident-mail` | Hard cap: max **2 escalation emails per incident per 24h** (even with `--force`), unless `QUIETOPS_ALLOW_FORCE_ESCALATION=1`. | `/root/backups/quietops-20261219/firm-incident-mail` |
| **Pause-aware oversight** | `/usr/local/bin/firm-agent-supervisor` | Reads `/api/companies/{id}/agents` and emits a single `paused-responders` finding when responder agents are paused. | `/root/backups/quietops-20261219/firm-agent-supervisor` |
| **Single alert intake** | `/usr/local/bin/homelab-agent-mail-bridge` | Ignores raw Netdata/Kuma alert emails (`ignored-monitor`), blocks new agent-to-agent email tasks (`ignored-agent-new`), and skips waking `paused` agents. | `/root/backups/quietops-20261219/homelab-agent-mail-bridge` |
| **Dedupe & correlation** | `/usr/local/bin/homelab-alert-ingest` | Resource alert dedupe window extended 6h -> **12h**; collapses downstream Kuma DOWNs onto an open core parent (`authelia`, `redis`, `nginx`, `lldap`); skips waking `paused` assignees. | `/root/backups/quietops-20261219/homelab-alert-ingest` |
| **Paperclip cadence** | Agent `Priya Raghavan` | Heartbeat `intervalSec`: `1800` -> **`14400` (4h)**, `cooldownSec`: `30` -> **`300`**, `skipTimerWhenNoActionableWork`: **`true`**. Other 7 agents remain paused. | Paperclip UI / API |
| **Stale ticket cleanup** | Paperclip `ROH-33`, `ROH-144..187` | Reconciled all **42** stale open/blocked/backlog issues (`17` marked `done`, `25` duplicates/stale `cancelled`) with `QUIETOPS-2026-12` notes. | Paperclip comments |
| **Post-check verifier** | `/usr/local/bin/firm-quietops-verify` | Deterministic checker for systemd units, HTTP health, Postfix aliases, MyAI log freshness, and plaintext secret hygiene. | N/A (new tool) |
| **Secret extraction** | `Workspace/paperclip/{docker-compose.yml,.env}` | Extracted `BETTER_AUTH_SECRET` and `PAPERCLIP_TOOL_ACTION_SIGNING_SECRET` into `chmod 600 .env` (same values; zero session loss). | `/root/backups/quietops-20261219/docker-compose.yml` |

## Operating Rules Going Forward

1. **Single alert path:** Monitoring webhooks (`homelab-alert-ingest`) are the only ticket creator. Raw monitoring emails go to archive/Mailpit only.
2. **No agent-to-agent email delegation:** Use Paperclip issue state/comments for internal handoffs. Email is for human <-> firm communication.
3. **Oversight checks state first:** Never force-escalate when responders are paused; report once to the board and stop.
4. **3-role model (when re-enabling agents):** On-call Triage (read-only), Builder/Fix (on-demand PRs), Human Approver (`rohan`). Run sequentially (`maxConcurrentRuns: 1`).
5. **No "done" without a deterministic check:** Run `firm-quietops-verify` after changes. Prefer systemd timers over `/etc/cron.d/`.

## Verification & Troubleshooting

```bash
# Full deterministic health & guardrail check
sudo firm-quietops-verify

# Check MyAI direct health timer & log
systemctl status myai-health-check.timer
tail -n 20 /var/log/homelab-jobs/myai-health.log

# Check mail aliases inside mailserver
docker exec mailserver postmap -q it-lead@rohan.run.place hash:/etc/postfix/virtual
docker exec mailserver postmap -q it-alerts@rohan.run.place hash:/etc/postfix/virtual

# Check hardened daemons
systemctl status homelab-alert-ingest.service homelab-agent-mail-bridge.service
curl -s http://172.30.0.1:17175/health

# Snapshot config history
sudo firm-config-snapshot --check
```

## Remaining Human-Approved Items

1. **Secret rotation (Phase 0-A prerequisite before any open-sourcing):**
   - Rotate `BETTER_AUTH_SECRET` and `PAPERCLIP_TOOL_ACTION_SIGNING_SECRET` in `Workspace/paperclip/.env`, then `docker compose up -d` (logs out active Paperclip sessions).
   - Rotate the `authelia-redis` password in `Workspace/authelia/docker-compose.yml` and `Workspace/authelia/config/configuration.yml` (move to `.env`), and scrub the `.bak.*` copies holding the old password.
   - Run `gitleaks` against full git history of `a1-brain` and any repos before `ROH-136` Jan 9, 2027 review.
2. **Phase 2 architecture (offload Paperclip off `a1`):**
   - `micro-1` and `micro-2` only have 951 MiB RAM (too small for Paperclip's ~1.3 GiB). When dedicated compute (>=4 GiB RAM, 2+ vCPU) is added, move Paperclip and agent runners off `a1` so agent workloads can never impact SSO/ingress/mail.
