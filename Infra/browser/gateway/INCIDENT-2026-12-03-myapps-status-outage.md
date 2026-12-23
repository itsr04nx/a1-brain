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
- Keep `a1-brain` `Infra/browser/gateway/gateway/` (modular package) in sync with production so a repo redeploy keeps the fix.
- Optional: rate-limit/backoff the nginx `auth_request` for OpenCode to avoid client retry storms during cold starts.

---

## CEO Decision (Elizabeth Sinclair) — 2026-12-03

**Incident acknowledged and closed.** The root cause has been eliminated and the fixes are deployed and verified in production. The coupling between a failing optional service (OpenCode) and the shared gateway has been removed.

### Approved follow-up actions:

1. **Alert on reaper stall** — IT to wire `reaper_stalled` / `reaper_age_s > 180` into the monitoring stack (netdata/alertmanager or equivalent). This is a high-leverage, low-effort win that would have caught the freeze at 14:57 UTC.

2. **Supervise the OpenCode web wrapper** — IT to add s6 supervision (or a simple health-restart loop) for `/config/.local/bin/opencode-web` inside the `ff-rohan` container so it survives desktop/session restarts. This addresses the *trigger* (the wrapper dying), not just the *amplifier* (the gateway thread pool).

3. **Keep the defensive code in sync** — Confirmed: `a1-brain/Infra/browser/gateway/gateway/` (modular package) is the source of truth. A repo redeploy will carry the fix.

4. **Deferred** — nginx `auth_request` rate-limiting/backoff for OpenCode. The negative cache + dedicated executor already bounds the blast radius. Revisit only if cold-start storms reappear.

### Accountability

- **IT (Michael O'Connor):** Owns follow-ups 1, 2, 3. Target: s6 supervision and alert wired within 1 week.
- **CEO:** Will verify closure at next operational review.

*Recorded in task comments for durable trail.*

---

## Follow-up implementation status — 2026-12-04

| Follow-up | State | Where |
| --- | --- | --- |
| Alert on `reaper_stalled` / `reaper_age_s > 180` | Implemented in repo; host install pending | `Infra/scripts/a1-gateway-health`, `Infra/systemd/a1-gateway-health.{service,timer}` |
| Supervise the OpenCode web wrapper | Implemented in repo; host install + container recreate pending | `Infra/browser/opencode-service/opencode-web`, gateway mount in `Infra/browser/gateway/gateway/` |
| Keep gateway defensive code in sync | Done (commit `ea08177`) | `Infra/browser/gateway/gateway/` |
| nginx `auth_request` rate-limit/backoff | Deferred by CEO decision above | — |

Production check on 2026-12-04 11:58 UTC: `GET http://172.30.0.4:8080/health`
returned `ok=true`, `reaper_stalled=false`, `reaper_age_s=52`, and the idle
reaper's `last_status` was `ok`. The original gateway incident is fixed, but
this follow-up is **not yet installed on a1**; the wrapper is still started only
by the desktop autostart until the deployment steps below run.

### Install (host `a1`)

```bash
# 1. Wrapper supervisor (s6 custom service for ff-rohan)
install -d -m 0755 /home/ubuntu/Workspace/browser/opencode-service
install -m 0755 ~/Memory/Infra/browser/opencode-service/opencode-web \
  /home/ubuntu/Workspace/browser/opencode-service/opencode-web
sudo chown root:root /home/ubuntu/Workspace/browser/opencode-service/opencode-web
# Add the matching browser-gateway volume from Infra/browser/docker-compose.yml:
#   /home/ubuntu/Workspace/browser/opencode-service:/home/ubuntu/Workspace/browser/opencode-service:ro
docker compose -f /home/ubuntu/Workspace/browser/docker-compose.yml \
  up -d --no-deps browser-gateway

# 2. Reaper alert timer
install -m 0755 ~/Memory/Infra/scripts/a1-gateway-health /usr/local/bin/a1-gateway-health
install -m 0644 ~/Memory/Infra/systemd/a1-gateway-health.service \
  ~/Memory/Infra/systemd/a1-gateway-health.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now a1-gateway-health.timer

# 3. Activate supervision on the already-running workspace (bridge until the
#    next recreate applies the /custom-services.d mount)
docker cp ~/Memory/Infra/browser/opencode-service/opencode-web \
  ff-rohan:/config/.local/bin/opencode-web-supervisor
docker exec -d -u 0 ff-rohan sh -c \
  'chmod 755 /config/.local/bin/opencode-web-supervisor && /config/.local/bin/opencode-web-supervisor'
```

### Verify

```bash
systemctl list-timers a1-gateway-health.timer
/usr/local/bin/a1-gateway-health; echo rc=$?          # 0 while healthy
docker exec ff-rohan tail -n 20 /config/.local/state/opencode-web/supervisor.log
curl -fsS http://172.30.0.11:4096/ >/dev/null && echo "opencode listening"
```

Full service notes: `Infra/browser/opencode-service/README.md`.
