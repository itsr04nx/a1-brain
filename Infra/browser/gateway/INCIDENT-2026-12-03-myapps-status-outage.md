# Incident INC-2026-12-03-01 — MyApps/Selkies status outage

- **Status:** Resolved
- **Severity:** High (availability)
- **Detected:** 2026-12-03 ~14:48 UTC
- **Resolved:** 2026-12-03 ~15:47 UTC
- **Owner:** Michael O'Connor (IT)
- **Reporter:** Rohan
- **Related task:** ROH-6 — Restore Rohan's MyApps/Selkies workspace and prevent container IP drift

## Summary

Rohan reported that he could not check the status of his Selkies workspace in MyApps and believed the `ff-rohan` container IP had changed. Investigation found `ff-rohan` healthy and its IP stable. The real fault was a **browser-gateway thread-pool starvation**: a failing OpenCode readiness probe held a global lock for up to 120 s per request, and steady OpenCode auth traffic exceeded the drain rate, exhausting all six default-executor threads. Every `asyncio.to_thread` operation then queued forever, including `/api/workspace` and the idle reaper.

## Impact

- `GET /api/workspace` on `myapps.rohan.run.place` hung for every authenticated user.
- `POST /api/workspace/start`, `/api/sandboxes`, and other Docker-backed endpoints hung.
- Idle reaper stopped: sessions were not paused/stopped and share tokens were not expired.
- `opencode.rohan.run.place` returned 503 ("workspace unavailable"/"starting").
- `ff-rohan` itself, Selkies on `:3000`, Docker networking, and Squid ACLs were healthy throughout. No data loss.

## Evidence

- `py-spy dump` of gateway PID 1: all 6 executor threads were inside `ensure_opencode_workspace`; 1 was in `_wait_tcp` (port 4096, 120 s timeout) and 5 were blocked on `_opencode_ready_lock`.
- `ff-rohan`: running 45 h; `browser-net` `172.30.0.11`, `browser-internal` `172.31.0.2`.
- Gateway DB `sessions` row: `rohan → 172.30.0.11`, container `ff-rohan`.
- Squid ACL `squid/users/rohan.conf`: `acl u_rohan src 172.30.0.11`.
- Docker network events for `ff-rohan`: none in 48 h; no IP change.
- No listener on `172.30.0.11:4096` at diagnosis time; `172.30.0.11:3000` returned HTTP 200.
- `/health` reaper `last_run_ts` frozen at `1796309868` (2026-12-03 14:57:48 UTC).
- From inside `browser-gateway`, `http://ff-rohan:3000/` and `http://172.30.0.11:3000/` both returned HTTP 200.

## Root cause

1. `ff-rohan`'s OpenCode web wrapper (`/config/.local/bin/opencode-web`, started from the desktop autostart) was no longer running, so nothing listened on `172.30.0.11:4096`.
2. nginx for `opencode.rohan.run.place` issues an `auth_request` to gateway `/internal/opencode-authz` on every request.
3. `ensure_opencode_workspace()` performed a blocking `_wait_tcp(..., 120)` while holding the global `_opencode_ready_lock`, and failures were not cached.
4. Client polling exceeded one request per 120 s, so the lock queue never drained. The default `ThreadPoolExecutor` (`min(32, cpu_count + 4)` = 6 workers) was fully consumed.
5. All other `asyncio.to_thread` work queued behind it: `/api/workspace` hung and the idle reaper froze.

## Remediation

Immediate: restarted the gateway (temporary; it re-saturated while OpenCode stayed down).

Permanent (patched `/app/app.py`, bind-mounted from the host):

- Dedicated 2-worker `ThreadPoolExecutor` for OpenCode readiness probes; call sites now use `run_in_executor`, so they cannot consume the default executor.
- Single-flight **non-blocking** lock: concurrent authz callers fail fast instead of queuing.
- Negative cache `OPENCODE_FAIL_TTL=60s` so a down listener fails fast between retries.
- Readiness TCP timeout reduced to `OPENCODE_READY_TIMEOUT=15s` (was 120 s).
- Idle reaper pass bounded with `asyncio.wait_for(..., 180)`.
- `/api/workspace` bounded with `asyncio.wait_for(..., 15)` returning 504 instead of hanging.
- Reaper reconciles each session's live container IP against the DB and re-renders Squid/policy on drift.
- `/health` now exposes `reaper_stalled` and `reaper_age_s`.

Also restarted the OpenCode web wrapper inside `ff-rohan`; it is listening on `172.30.0.11:4096` again.

## Verification (2026-12-03 15:49 UTC)

- `/health`: `ok`, reaper `last_run_ts` advancing (`age 7 s`, `status ok`, `stalled false`).
- `GET /api/workspace` (rohan): 200 in 0.02 s → `{"user":"rohan","state":"running"}`.
- `POST /api/workspace/start` (rohan): 200 in 0.02 s → `upstream ff-rohan:3000`.
- `/internal/opencode-authz` (`X-Real-IP: 172.30.0.11`): 200, `Remote-User: rohan`.
- `ff-rohan` still at `172.30.0.11`; DB and Squid ACL match.
- Failure path validated while OpenCode was down: `/api/workspace` stayed 200 and the reaper kept advancing while `opencode-authz` fast-failed 503.

## IP-change claim

No evidence of an IP change. `ff-rohan` held `172.30.0.11` continuously since creation on 2026-12-01 18:38 UTC; Docker DNS, the gateway DB, and the Squid ACL all agreed. The reported symptom was the gateway hang. The gateway now self-heals any future IP drift.

## Prevention / follow-ups

- Alert on `/health` `reaper_stalled=true` or `reaper_age_s > 180`.
- Supervise the OpenCode web wrapper (s6 or a health-restart loop) so it survives desktop/session restarts.
- Keep the dedicated executor + negative cache: a broken OpenCode workspace can no longer take down MyApps.
- Keep `a1-brain` `Infra/browser/gateway/app.py` in sync with production so a repo redeploy keeps the fix.
- Optional: rate-limit/backoff the nginx `auth_request` for OpenCode to avoid client retry storms during cold starts.
