# Alert Routing, Severity & Dedupe

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

```
Kuma / Netdata → homelab-alert-ingest :17175 → Paperclip [ALERT] task → IT Admin Agent
                                             → INC record + firm-incident-mail
```

## Severity

| Level | Definition | Notification |
|---|---|---|
| SEV-1 | ingress/SSO/mail fully down, data at risk, security exposure | ETA within 5 min, updates, resolution |
| SEV-2 | degraded for many users or a critical dependency down | ETA + resolution |
| SEV-3 | one service/monitor, warning, capacity trend | record; mail only if user-visible |
| SEV-4 | noise/cosmetic | record or dismiss |

## Dedupe

- One open issue per target. A re-fire **comments** on the existing `ROH-…`.
- One incident record per episode; re-fires are timeline entries.
- One mail per phase; the thread ledger suppresses repeats (exit 0 is success).
- A monitor whose target IP changed is a monitor bug, not a new incident.

## Tuning the pipeline

- Ingest health: `curl -sS http://172.30.0.1:17175/health`
- Do not add a second ingest or a second auto-remediation loop.
- Any new "keep the stack converged" job must be read-only or `docker start` only.
