# Lessons Learned (2026-12-14)

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

These are real, host-verified causes. They are the reason several hard stops exist.

| Time | Incident | Cause | Lesson |
|---|---|---|---|
| 01:45 | Ingress down 44 min | `mailstack-reconcile.timer` ran `docker compose up -d --remove-orphans` every 120 s and restarted nginx whenever auth ≠ 200; Authelia's normal **403** was read as stale | A watchdog may observe and `docker start` a stopped container — never reconcile the project, never restart ingress on a 4xx. Fixed 2026-12-14. |
| 05:56 | SSO 500s, 37 min | compose had `--bind 127.0.0.1` for Redis; a recreate applied it | Config drift without history is an outage. Snapshot + backup before edits; verify `0.0.0.0:6379`. |
| 08:32 | Disk 91% | 39 GB browser profiles + 22 GB images | Capacity hygiene is weekly, not once it is critical. |
| all day | CPU saturation | agent fleet concurrency on 2 vCPU | Cap concurrency; batch runs; do not restart Paperclip mid-incident. |
| morning | Evidence lost | `journalctl --vacuum-*` during cleanup | Archive the journal before any cleanup; retention is now 2 GB / 30 days. |

## Derived rules

1. Prefer `docker start` over `docker restart` over `compose up` — in that order.
2. A monitor returning 401/403 is healthy.
3. One issue per target; comment on re-fires.
4. One mail per phase; suppression is success.
5. A config change without a snapshot is an unrecorded incident waiting to happen.
