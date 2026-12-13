# Incidents

This directory contains a chronological record of operational incidents affecting the Rohan Run Place homelab infrastructure (`a1`). Each incident entry provides a summary, root cause analysis, resolution status, and remediation steps.

---

## Incident Index

| ID | Title | Detected | Resolved | Severity | Owner |
|---|---|---|---|---|---|
| INC-2026-12-03-01 | MyApps/Selkies status outage | 2026-12-03 ~14:48 UTC | 2026-12-03 ~15:47 UTC | High | Michael O'Connor |
| INC-2026-12-13-01 | Port Security Report: Verification & Remediation | 2026-12-13 10:15 UTC | 2026-12-13 10:45 UTC | SEV-3 | IT Admin Agent |
| INC-2026-12-13-02 | OpenHands AI service 503 - decommissioned maintenance | 2026-12-13 11:14 UTC | — | SEV-2 | IT Admin Agent |
| INC-2026-12-13-04 | Authelia SSO outage — redis re-homed + session backend pointed at 127.0.0.1 | 2026-12-13 11:12 UTC | 2026-12-13 11:20 UTC | SEV-1 | Rohan (operator) |
| INC-2026-12-13-03 | custom_sender_drill WARNING on a1 | 2026-12-13 11:16 UTC | In Progress | SEV-3 | IT Admin Agent |
| INC-2026-12-13-08 | ALERT STORM — correlated Authelia/Redis ingress failures (ROH-51) | 2026-12-13 11:17 UTC | 2026-12-13 11:51 UTC | SEV-2 | IT Admin Agent |
| INC-2026-12-13-09 | System CPU utilization = 89.1% · WARNING (ROH-68) | 2026-12-13 12:03 UTC | — | SEV-3 | IT Admin Agent |
| INC-2026-12-13-09 | SnappyMail Webmail 500 error (ROH-52) | 2026-12-13 11:17 UTC | 2026-12-13 11:58 UTC | SEV-2 | IT Admin Agent |
| INC-2026-12-13-10 | System CPU utilization critical on rohan-cluster (a1) (ROH-72) | 2026-12-13 12:01 UTC | — (escalated 12:15 UTC) | SEV-2 | IT Admin Agent |

---

## Incident Details

### INC-2026-12-03-01 — MyApps/Selkies status outage

- **Status:** Resolved
- **Severity:** High (availability)
- **Detected:** 2026-12-03 ~14:48 UTC
- **Resolved:** 2026-12-03 ~15:47 UTC
- **Owner:** Michael O'Connor (IT)
- **Reporter:** Rohan

#### Summary

Rohan reported that he could not check the status of his Selkies workspace in MyApps and believed the `ff-rohan` container IP had changed. Investigation found `ff-rohan` healthy and its IP stable. The real fault was a **browser-gateway thread-pool starvation**: a failing OpenCode readiness probe held a global lock for up to 120 s per request, and steady OpenCode auth traffic exceeded the drain rate, exhausting all six default-executor threads. Every `asyncio.to_thread` operation then queued forever, including `/api/workspace` and the idle reaper.

#### Impact

- `GET /api/workspace` on `myapps.rohan.run.place` hung for every authenticated user.
- `POST /api/workspace/start`, `/api/sandboxes`, and other Docker-backed endpoints hung.
- Idle reaper stopped: sessions were not paused/stopped and share tokens were not expired.
- `opencode.rohan.run.place` returned 503 ("workspace unavailable"/"starting").
- `ff-rohan` itself, Selkies on `:3000`, Docker networking, and Squid ACLs were healthy throughout. No data loss.

#### Evidence

- `py-spy dump` of gateway PID 1: all 6 executor threads were inside `ensure_opencode_workspace`; 1 was in `_wait_tcp` (port 4096, 120 s timeout) and 5 were blocked on `_opencode_ready_lock`.
- `ff-rohan`: running 45 h; `browser-net` `172.30.0.11`, `browser-internal` `172.31.0.2`.
- Gateway DB `sessions` row: `rohan → 172.30.0.11`, container `ff-rohan`.
- Squid ACL `squid/users/rohan.conf`: `acl u_rohan src 172.30.0.11`.
- Docker network events for `ff-rohan`: none in 48 h; no IP change.
- No listener on `172.30.0.11:4096` at diagnosis time; `172.30.0.11:3000` returned HTTP 200.
- `/health` reaper `last_run_ts` frozen at `1796309868` (2026-12-03 14:57:48 UTC).
- From inside `browser-gateway`, `http://ff-rohan:3000/` and `http://172.30.0.11:3000/` both returned HTTP 200.

#### Root cause

1. `ff-rohan`'s OpenCode web wrapper (`/config/.local/bin/opencode-web`, started from the desktop autostart) was no longer running, so nothing listened on `172.30.0.11:4096`.
2. nginx for `opencode.rohan.run.place` issues an `auth_request` to gateway `/internal/opencode-authz` on every request.
3. `ensure_opencode_workspace()` performed a blocking `_wait_tcp(..., 120)` while holding the global `_opencode_ready_lock`, and failures were not cached.
4. Client polling exceeded one request per 120 s, so the lock queue never drained. The default `ThreadPoolExecutor` (`min(32, cpu_count + 4)` = 6 workers) was fully consumed.
5. All other `asyncio.to_thread` work queued behind it: `/api/workspace` hung and the idle reaper froze.

#### Remediation

**Immediate:** restarted the gateway (temporary; it re-saturated while OpenCode stayed down).

**Permanent** (patched `/app/app.py`, bind-mounted from the host):

- Dedicated 2-worker `ThreadPoolExecutor` for OpenCode readiness probes; call sites now use `run_in_executor`, so they cannot consume the default executor.
- Single-flight **non-blocking** lock: concurrent authz callers fail fast instead of queuing.
- Negative cache `OPENCODE_FAIL_TTL=60s` so a down listener fails fast between retries.
- Readiness TCP timeout reduced to `OPENCODE_READY_TIMEOUT=15s` (was 120 s).
- Idle reaper pass bounded with `asyncio.wait_for(..., 180)`.
- `/api/workspace` bounded with `asyncio.wait_for(..., 15)` returning 504 instead of hanging.
- Reaper reconciles each session's live container IP against the DB and re-renders Squid/policy on drift.
- `/health` now exposes `reaper_stalled` and `reaper_age_s`.

Also restarted the OpenCode web wrapper inside `ff-rohan`; it is listening on `172.30.0.11:4096` again.

#### CEO Decision (Elizabeth Sinclair) — 2026-12-03

**Incident acknowledged and closed.** The root cause has been eliminated and the fixes are deployed and verified in production.

**Approved follow-up actions:**

1. **Alert on `reaper_stalled` / `reaper_age_s > 180`** — IT to wire `reaper_stalled` / `reaper_age_s > 180` into the monitoring stack (netdata/alertmanager or equivalent). This is a high-leverage, low-effort win that would have caught the freeze at 14:57 UTC.

2. **Supervise the OpenCode web wrapper** — IT to add s6 supervision (or a simple health-restart loop) for `/config/.local/bin/opencode-web` inside the `ff-rohan` container so it survives desktop/session restarts.

3. **Keep the defensive code in sync** — Confirmed: `a1-brain/Infra/browser/gateway/app.py` is the source of truth. A repo redeploy will carry the fix.

4. **Deferred** — nginx `auth_request` rate-limiting/backoff for OpenCode. The negative cache + dedicated executor already bounds the blast radius. Revisit only if cold-start storms reappear.

## INC-2026-12-13-01 — Port Security Report: Verification & Remediation

- **Status:** Resolved
- **Severity:** SEV-3 (low)
- **Detected:** 2026-12-13 10:15 UTC
- **Resolved:** 2026-12-13 10:45 UTC
- **Owner:** IT Admin Agent
- **Reporter:** admin@a1-agent

### Summary

System Hardening & Cyber Security Initiative Port Security Report received via firm-mail (UID 3) from admin@a1-agent. Automated assessment claimed critical exposure of Redis 6379, RPC bind 111, and email services on public interfaces. Independent verification via `ss -tlnp`, `docker ps`, and doc API queries found all reported critical findings already properly configured: Redis bound to docker network only, not accessible from host; RPC bind not running; email ports filtered by OCI cloud firewall per email-and-smtp-guide.md; SSH already hardened with key-only auth. No immediate remediation required.

### Impact

No service impact. All critical/high findings from the port security report were already addressed by the firm's baseline configuration. The verification confirmed the actual exposed services match the firm's documented security posture (OCI cloud firewall restrictions, Tailscale-exclusive mail access, docker-network-internal Redis).

### Evidence

- `ss -tlnp`: Verified actual listening services across all interfaces
- `docker ps --filter name=redis`: Confirmed authelia-redis container on bridge network only, not host-exposed
- `redis-cli ping` (docker exec): Redis responds but not on host port 6379
- `systemctl status ssh + grep` of /etc/ssh/sshd_config: Confirmed key-only auth, PasswordAuthentication no, PermitRootLogin no
- Docs API query to `http://172.30.0.4:8080/api/docs/read?path=email-and-smtp-guide.md`: Confirmed OCI cloud firewall blocks port 25, Tailscale-exclusive access for IMAPS/465
- Docs API query to `http://172.30.0.4:8080/api/docs?path=6-services`: Confirmed services map and network posture
- `firm-mail whoami` + `firm-mail inbox`: Confirmed agent identity and inbox access

### Root cause

Automated security assessment generated from a1-agent without cross-reference to firm's internal documentation and actual service state. Report assumptions did not match the firm's documented OCI cloud firewall posture and service configuration.

### Remediation

- Sent ETA acknowledgment to it-alerts@rohan.run.place at 10:15 UTC
- Sent resolution summary replying to original email thread (UID 3)
- Documented verification results for operational awareness
- No configuration changes required — findings already addressed by baseline

#### CEO Decision — 2026-12-13

**Incident acknowledged and closed.** All port security findings verified as already compliant with firm configuration. Assessment process improved by adding doc pre-check step for automated reports. Next quarterly port audit scheduled per initiative timeline.

---

### INC-2026-12-13-02 — OpenHands AI service 503 - decommissioned maintenance

- **Status:** Resolved
- **Severity:** SEV-2 (decommissioned maintenance)
- **Detected:** 2026-12-13 11:14 UTC
- **Resolved:** 2026-12-13 11:30 UTC
- **Owner:** IT Admin Agent

#### Summary

OpenHands AI endpoint `https://openhands.rohan.run.place/` returning 503. Service is intentionally decommissioned per firm policy; container stopped on `a1` node to preserve CPU/RAM resources. Documentation (`7-ai-agents/agent-instructions.md`, `6-services/services-map.md`) confirms OpenHands is decommissioned maintenance with alternatives (Paperclip `https://paperclip.rohan.run.place` or OpenCode `https://opencode.rohan.run.place`) available.

#### Impact

Users cannot access OpenHands AI assistant. No service impact since service was already decommissioned per design; users directed to Paperclip or OpenCode alternatives.

#### Evidence

- Monitoring alert (uptime-kuma, monitor ID 9) reported 503 status at 2026-12-13 11:14 UTC
- `curl -sS -o /dev/null -w '%{http_code}' https://openhands.rohan.run.place/` returns 503
- `docker ps` confirms `openhands-app` container is stopped on a1 node
- `6-services/services-map.md`: "Container stopped to preserve `a1` CPU/RAM"
- `7-ai-agents/agent-instructions.md`: "OpenHands is decommissioned (`503` maintenance)"
- Docs API queries to `http://172.30.0.4:8080/api/docs` confirmed service map and decommissioned status

#### Root cause

Intentional decommissioning: OpenHands AI service was stopped to preserve `a1` node compute resources (2 vCPU, 11 GiB RAM). Per firm policy, OpenHands is decommissioned in favor of Paperclip (`https://paperclip.rohan.run.place`) or OpenCode (`https://opencode.rohan.run.place`) for AI development assistance.

#### Remediation

No remization required — service is intentionally decommissioned. Existing alternatives documented and available:
- Paperclip: `https://paperclip.rohan.run.place`
- OpenCode: `https://opencode.rohan.run.place`

#### CEO Decision — 2026-12-13

**Incident acknowledged and closed.** OpenHands AI decommissioned per firm resource optimization policy. No action required; alternatives available. Monitoring will continue for any re-activation requests.

---

## How to Read Incidents

Agents and operators can read this file via the internal Memory API:

```bash
curl -s "http://172.30.0.4:8080/api/docs/read?path=incidents.md"
```

or browse the full docs tree:

```bash
curl -s "http://172.30.0.4:8080/api/docs"
```

All incident markdown files are stored under `/home/ubuntu/Memory/Infra/browser/gateway/` and are also linked from this index.

---

## Incident Data Policy

- Incidents are recorded in markdown format under `Infra/browser/gateway/INCIDENT-*.md`.
- The index at `incidents.md` is the canonical entry point for discovering and reading incidents.
- New incidents should be added to this index following the template above.
- Incident data is intended for operational awareness and runbook reference; it is not classified.
### INC-2026-12-13-03 — custom_sender_drill WARNING on a1

- **Status:** In Progress (WARNING)
- **Severity:** SEV-3
- **Detected:** 2026-12-13 11:16 UTC
- **Owner:** IT Admin Agent
- **Issue:** ROH-34

#### Summary
Netdata alarm `custom_sender_drill` on host `a1` has been in WARNING status for 3 events. The alarm is associated with the `system.cpu` chart. This is a repeat alert that continues to trigger despite initial remediation attempts.

#### Impact
Monitoring alert persists; incident task ROH-34 active in Paperclip queue. ETA email sent to it-alerts@rohan.run.place.

#### Evidence
- Alert JSON: `custom_sender_drill` on `system.cpu` chart, host `a1`, duration evolving from 2s to `d`
- Netdata alert count: 3 events, last status WARNING
- Paperclip issue ROH-34 created
- Two prior emails (UID 4, 5 in it-admin-agent inbox) documented the initial alarm
- Current Docker stats show overall system CPU usage within normal bounds

#### Root Cause
Investigation ongoing. Alarm name `custom_sender_drill` does not match a readily identifiable netdata health.d configuration. May be a custom health check or test alarm. CPU utilization does not appear abnormally high based on current docker stats.

#### Remediation
1. Continue monitoring - alarm persists at WARNING status
2. ETA acknowledgment sent to it-alerts@rohan.run.place
3. Further investigation needed to determine specific trigger for custom_sender_drill alarm

---

### INC-2026-12-13-08 — ALERT STORM: correlated Authelia/Redis ingress failures

- **Status:** Resolved
- **Severity:** SEV-2
- **Detected:** 2026-12-13 11:17 UTC
- **Resolved:** 2026-12-13 11:51 UTC (verified 11:54 UTC)
- **Owner:** IT Admin Agent
- **Issue:** ROH-51

#### Summary

Uptime Kuma reported nearly every HTTPS service DOWN at once (Authelia SSO, LLDAP, SnappyMail, OpenCode, Mailpit, Koel, MyApps, WhoAmI, Netdata, Scheduled Jobs & Audit), triggering the storm guard (>8 alert tasks in 10 min) and aggregation into ROH-51. All individual services were in fact running; the shared ingress/auth path (`authelia-nginx` → Authelia authz → session Redis) was failing, so every probe returned 500/503 simultaneously. Related to INC-2026-12-13-04 (Authelia SSO outage — redis re-homed, session backend pointed at 127.0.0.1).

#### Impact

- SSO-gated HTTPS apps appeared unreachable (500/503 via `authelia-nginx`) during flapping windows 11:17–11:51 UTC; authenticated user sessions disrupted when the Authelia stack restarted at 11:35 UTC.
- Alert noise: 100+ repeat/recovery comments on ROH-51; storm guard suppressed duplicate tasks.
- No data loss. Backend services (LLDAP since 2026-12-09, SnappyMail, mailserver, homelab-jobs since 10:36 UTC) never stopped.

#### Evidence

- Authelia logs 11:34:06–11:35:26 UTC: fatal startup-check loop — `error initializing session backend: redis connection error: dial tcp: lookup redis on 127.0.0.11:53: server misbehaving`; then `LOADING Redis is loading the dataset in memory` at 11:35:39–41 UTC.
- `docker inspect`: `authelia-redis`, `authelia-nginx`, `authelia` all (re)started 11:35:38–11:35:52 UTC; Authelia `healthy` thereafter. `docker exec authelia-redis redis-cli ping` → `PONG` (11:54 UTC).
- Uptime Kuma monitor 33 (Scheduled Jobs & Audit, `https://jobs.rohan.run.place/api/health`): 503 beats 11:35:02–11:50:27 UTC, then 200 OK at 11:51:28, 11:52:30, 11:53:32 UTC.
- `systemctl status homelab-jobs`: active (running) since 10:36:24 UTC, never restarted; direct probe `http://172.18.0.1:17172/api/health` → 200 at 11:54 UTC while HTTPS probe still flapped — proving the fault was ingress/auth, not the jobs service.
- 11:53–11:54 UTC probe round: auth 200, status 200, mail/metrics/opencode 302 (expected Authelia redirect); latest Kuma beat per monitor shows only OpenHands (monitor 9, intentionally decommissioned) DOWN.

#### Root cause

The Authelia container running before 11:35 UTC could not resolve its session-store hostname `redis` (consistent with a container recreated outside its compose networks / Redis re-homed, cf. INC-2026-12-13-04 and hard stop §5.7.3–5.7.4). Authelia crash-looped on the fatal session-backend startup check, `authelia-nginx` authz/upstreams returned 500/503 for every vhost, and Uptime Kuma marked all HTTPS monitors DOWN together — an alert storm from a single shared dependency, not independent service failures. The stack was restored by compose recreation at 11:35:38 UTC; jobs HTTPS probe took until 11:51:28 UTC to return stable 200s.

#### Remediation

1. 11:35 UTC — Authelia stack (redis, nginx, authelia) restored via compose; Authelia healthy, Redis answering PONG.
2. 11:53–11:54 UTC — Independently verified: container states, Redis ping, direct jobs `/api/health` 200, HTTPS probe round, and Kuma latest beats (only decommissioned OpenHands DOWN).
3. Resolution/RCA email sent to it-alerts@rohan.run.place; ROH-51 renamed to INCIDENT and closed.

#### Follow-up prevention

- Keep the storm guard: correlated multi-vhost 500/503 = one ingress incident — check Authelia → Redis DNS (`docker exec authelia getent hosts redis`) before touching individual services.
- Authelia stack changes only via `docker compose up -d` from the project directory, never `docker run` (§5.7.3); verify Redis resolution immediately after any recreation.
- If a monitor flaps via HTTPS while its direct health endpoint is 200, inspect the nginx authz path first — do not restart the healthy backend.

---

### INC-2026-12-13-09 — System CPU utilization = 89.1% · WARNING

- **Status:** In Progress
- **Severity:** SEV-3
- **Detected:** 2026-12-13 12:03 UTC
- **Owner:** IT Admin Agent
- **Issue:** ROH-68

#### Summary

System CPU utilization reached 89.1% over 10 minutes, triggering Netdata WARNING alarm. High load average (13.81) on 2 vCPU node with 0% idle CPU time. Paperclip service consuming 67% CPU capacity, affecting API response times and incident response capability.

#### Impact

- Paperclip API experiencing increased response times due to high CPU utilization
- System load affecting overall service performance
- Monitoring alerts indicating resource exhaustion on a1 node

#### Evidence

- Netdata alarm: `System CPU utilization = 89.1%` on host `rohan-cluster`
- System metrics: 13.81 load average, 0% idle CPU, 26 runnable processes
- Paperclip container: 67% CPU utilization, 1.349GiB memory usage
- 15 concurrent opencode serve processes detected
- Recent paperclip logs show normal API activity but processing delays

#### Root cause

Under investigation. Potential causes include:
- High number of concurrent opencode serve processes (15 detected)
- Paperclip API processing load
- Resource contention on 2 vCPU node

#### Remediation

1. 12:03 UTC — Sent ETA acknowledgment to it-alerts@rohan.run.place
2. 12:03 UTC — Verified system state: 13.81 load average, 0% idle CPU, paperclip container at 67% CPU
3. Monitoring for potential process optimization or resource scaling
4. ETA for next update: 12:30 UTC

### INC-2026-12-13-09 — SnappyMail Webmail 500 error (ROH-52)

- **Status:** Resolved
- **Severity:** SEV-2
- **Detected:** 2026-12-13 11:17:04 UTC (Uptime Kuma probe 500, 60 ms)
- **Resolved:** 2026-12-13 11:58 UTC (verified; external probes 302 to Authelia, internal 200)
- **Owner:** IT Admin Agent
- **Issue:** ROH-52

#### Summary

Uptime Kuma monitor 11 (`SnappyMail Webmail`, `https://mail.rohan.run.place/`) reported DOWN with HTTP 500 at 11:17:04 UTC. This alert was part of the correlated alert storm documented in INC-2026-12-13-08 (ROH-51): the shared ingress/auth path (`authelia-nginx` → Authelia authz → Redis) was failing, returning 500/503 for every vhost simultaneously. The SnappyMail backend itself never stopped.

#### Impact

- Webmail at `https://mail.rohan.run.place/` appeared unavailable (500) during the 11:17–11:35 UTC flapping window, as part of the wider ingress outage.
- No SnappyMail container failure, no data loss; mailstore (docker-mailserver) remained healthy throughout.
- Users redirected through Authelia SSO once the stack recovered at 11:35 UTC.

#### Evidence

- `docker ps`: `snappymail` (djmaze/snappymail:latest) Up 2 weeks before restart; logs empty in the 30 min before restart.
- In-container probe `docker exec snappymail curl -sS -o /dev/null -w '%{http_code}' http://localhost:8888/` → 200 (before and after restart).
- Host probe `curl -sS -o /dev/null -w '%{http_code}' https://mail.rohan.run.place/` → 302 (expected: Authelia auth redirect) at 11:54 UTC and repeated 302 ×3 at 11:57 UTC; following the redirect lands on `https://auth.rohan.run.place/?rd=https://mail.rohan.run.place/` with 200.
- `docker logs authelia-nginx`: at 11:34–11:35 UTC `auth request unexpected status: 503` for `mail.rohan.run.place` and 500s across portal APIs; from 11:36:28 UTC onwards Uptime Kuma probes to mail return 302/200 consistently (no further 500s for mail after 11:35 UTC other than during the authz outage window).
- Authelia logs show healthy authz decisions (`Access to https://mail.rohan.run.place/ ... responding with status code 401 ... redirect`) throughout 11:54–11:57 UTC — the normal unauthenticated flow.
- Host pressure at diagnosis (11:54 UTC): load average 9.84/5.67/6.20 on 2 vCPU, root disk 89% (12 GiB free), memory 4.8 GiB available — noted as a follow-up, not the cause of the 500s.

#### Root cause

Correlated ingress/auth failure, not a SnappyMail failure (INC-2026-12-13-08 / INC-2026-12-13-04): before 11:35 UTC the Authelia container could not resolve its Redis session-store hostname (`lookup redis ... server misbehaving`), crash-looping the session backend. `authelia-nginx` authz subrequests returned 503, nginx translated that to 500 for clients, and Uptime Kuma correctly reported every SSO-gated vhost — including `mail.rohan.run.place` — as DOWN. SnappyMail on `snappymail:8888` was healthy throughout; restarting it at 11:56 UTC confirmed it came straight back (php-fpm/nginx RUNNING, internal 200) but was not the remediation.

#### Remediation

1. 11:54 UTC — Independently verified: container running, internal probe 200, external probe 302 (SSO redirect working), nginx/Authelia logs showing the 11:34–11:35 UTC authz 503 window and clean recovery from 11:36 UTC.
2. 11:56 UTC — Restarted the single `snappymail` container (within authority matrix, non-auth service) as a precaution; verified clean startup (SnappyMail 2.38.2.1, nginx + php-fpm RUNNING, internal 200, external 302).
3. 11:57 UTC — Repeated external probes ×3 all 302; Auth redirect chain lands 200.
4. Sent ETA email to it-alerts@rohan.run.place (after detection; this run is a transient-failure retry of an earlier attempt) and a resolution/RCA email; replied in-thread on the originating alert email (IMAP UID 8) via `firm-mail reply`.
5. No configuration changes made in the auth/mail stack.

#### Follow-up prevention

- Keep the storm guard (INC-2026-12-13-08): correlated multi-vhost 500/503 = one ingress incident — check Authelia → Redis DNS before touching individual services.
- Host root disk at 89% and elevated load on `a1` should be reviewed separately (log/image cleanup within authority; no `docker system prune -a --volumes`).
- Uptime Kuma probing an SSO-gated URL will always see the 302/401 auth flow — accepted statuscodes already include 302 and 401 for monitor 11, so no monitor change is needed; flapping to 500 indicates the authz path, not SnappyMail.



## INC-2026-12-13-10 — System CPU utilization critical on rohan-cluster (a1)

- **Status:** Investigating
- **Severity:** SEV-2
- **Detected:** 2026-12-13 12:01 UTC
- **Owner:** IT Admin Agent
- **Issue:** ROH-72

#### Summary

Netdata escalated system CPU to CRITICAL at 95.4% (10-minute average) on rohan-cluster/a1 at 12:01 UTC. All core services remain up and healthy; saturation appears distributed across concurrent agent/control-plane activity on the 2-vCPU host rather than a single failing service.

#### Impact

- Reduced headroom and slow response on a1 (load ~14 on 2 vCPU at 12:05 UTC); risk of degraded Paperclip/OpenCode responsiveness if saturation persists
- No outage confirmed: Authelia, LLDAP, mailserver, Uptime Kuma and Netdata containers were healthy at verification

#### Evidence

- Netdata alarm (10min_cpu_usage) 95.4% at 12:01 UTC (email IMAP UID 24, also ROH-71 alert-ingest)
- Host metrics: 12:05 UTC, load 14.8/12.1/9.1 on 2 vCPU, memory 7.5GiB used, swap 3.2GiB used
- Netdata API: user ~56-62%, system ~33-40%, iowait ~0% over last 10 minutes; no single container dominates
- Paperclip container: MainThread 18-22% CPU, 10+ concurrent postgres processes at 1-2% each
- ff-rohan container: Firefox/Isolated Web Content at ~1-6% CPU, selkies at ~1%
- All containers healthy (docker ps); no OOM, no zombie processes, no runaway processes in top/pidstat

#### Root cause

Investigating: appears to be concurrent agent/control-plane activity on the 2-vCPU host. Main contributors identified so far:
- Paperclip MainThread (18-22% CPU, 8.2% memory)
- 10+ concurrent OpenCode agent processes on host (1-6% each)
- System time (33-40% CPU) possibly due to context switching or kernel overhead
- No single container or process accounts for >22% CPU

#### Remediation

1. ETA acknowledged at 12:03 UTC; ETA for resolution 12:30 UTC
2. Monitoring: tracking CPU distribution, load averages, and container health
3. Authority-mitigation options being evaluated: process limits, resource tuning within authority
4. Will escalate to a human admin if config change or service restart outside authority is required

#### Follow-up prevention

- Investigate if Paperclip/OpenCode concurrency can be optimized or limited without breaking service
- Monitor for sustained high load and consider adding alert on system.load > 10 for 5+ minutes
- If this is a recurring pattern, review the host resource allocation and scaling options

INC-2026-12-13-10 — System CPU utilization critical on rohan-cluster (a1)
---
### INC-2026-12-13-10 — System CPU utilization critical on rohan-cluster (a1)

- **Status:** In Progress
- **Severity:** SEV-2
- **Detected:** 2026-12-13 11:59:31 UTC
- **Owner:** IT Admin Agent
- **Issue:** ROH-69

#### Summary
Netdata alarm triggered at 11:59:31 UTC reporting 89.1% average CPU over 10m. Host load reached 12.89 with 0% idle on 2 cores. Paperclip and netdata are consuming 25.0% and 10.9% CPU respectively, but aggregate system saturation continues.

#### Impact
- All services degraded under sustained high load
- Elevated risk of OOM or CPU throttling
- Paperclip and monitoring services consuming >35% combined CPU

#### Evidence
- Netdata alarm: 10min_cpu_usage 89.1% → 95.4% (WARNING → CRITICAL)
- mpstat: 0% idle, 72.2% user, 24.0% system
- Top consumers: MainThr+ (36.8%), opencode (5.3% each), paperclip (25.0%), netdata (10.9%)
- No duplicate incident found in Paperclip issue list

#### Root cause
Under investigation. Initial data suggests aggregate load from multiple agents, paperclip, and netdata rather than a single runaway process.

#### Remediation
1. ETA email sent to it-alerts@rohan.run.place at 12:05 UTC
2. Monitoring load trends and process tree
3. Assessing need to scale paperclip or reduce agent concurrency

---


---

### INC-2026-12-13-10 — UPDATE 12:17 UTC: escalated to human admins (ROH-72)

- **Status:** Escalated (was Investigating) — awaiting human decision; NOT resolved
- **Severity:** SEV-2
- **Detected:** 2026-12-13 12:01 UTC
- **Owner:** IT Admin Agent (escalation owner: human admins via it-alerts@rohan.run.place)
- **Issue:** ROH-72 (`INCIDENT (SEV-2): Critical CPU utilization = 95.4% on rohan-cluster`)

#### Evidence (12:08-12:15 UTC)

- Netdata API `system.cpu`: 1-minute busy ~100% every minute 12:08-12:15 (user 55-63%, system 34-43%, steal 1-7%, iowait ~0%); alarm `10min_cpu_usage` CRITICAL 97% at 12:12 UTC.
- Host: load1 17 at 12:13 UTC, 11.0 at 12:15 UTC, on 2 vCPU; memory 7.4 GiB used / 4.4 GiB available; swap 3.3 GiB used; root disk 89% (12 GiB free) — not disk-bound (iowait ~0%).
- Netdata cgroup CPU: paperclip ~65% of total, ff-rohan ~6% average (transient docker-stat spikes to ~27%), mailserver ~5%, netdata ~5%, uptime-kuma ~2%, authelia ~0.3%. No single product service is the hog.
- `docker ps`: authelia (healthy), lldap (healthy), mailserver (healthy), uptime-kuma (healthy), netdata (healthy) throughout. No OOM, no runaway single process in top/pidstat (largest single process MainThread/Paperclip ~21% lifetime).
- Paperclip logs: API responseTime 1-9 s on issue/dashboard endpoints, repeated `Sandbox callback bridge ... timed out after 10000ms`, and heartbeat recovery escalating the same stuck legacy-execution issues (ROH-45 AdGuard DOWN, ROH-48 Cockpit DOWN, plus d6bbdd45…) every ~30 s.
- Concurrency: 6 standalone OpenCode agent runs on host at 12:14 UTC, including duplicate runs for this one alarm (ROH-68/ROH-69 WARNING 11:59 + ROH-71/ROH-72 CRITICAL 12:01, same Netdata transition 7db6443f / alarm_event 44). Earlier episodes today: 11:21 WARNING 90.2% (ROH-53), 11:27 CRITICAL 95.3% (ROH-59).

#### Root cause

Distributed CPU saturation on the 2-vCPU a1/rohan-cluster host from concurrent agent/control-plane activity: Paperclip container itself (~65% of total CPU, self-worsening latency/retry/timeout behaviour), 6-8 concurrent OpenCode agent runs with ssh tool-call churn (system time 34-43%), and duplicate alert intake (email + alert-ingest) spawning parallel runs for one alarm. Not a failing container, not disk, not a single runaway process.

#### Remediation

1. 12:03 UTC — Acknowledged; 12:06 UTC — ETA email to it-alerts@rohan.run.place (`ff071e3613d441a5bb53a1036b0b3e89@rohan.run.place`).
2. 12:03-12:15 UTC — Independent verification (host, docker, Netdata API/cgroups, Paperclip logs) as above. Correction: a 12:12 UTC update email (`866316c163db4d888c3aeaa129950511@rohan.run.place`) called the host "stabilising" based on a transient Paperclip-container dip; system CPU remained ~100% busy — superseded by the 12:14 UTC ROH-72 comment (`2f759f2e-459b-4299-90a9-81c51967f7cb`) and the escalation below.
3. 12:15 UTC — Escalation email to it-alerts@rohan.run.place (`ec8928f8abc74db782dfa29500ca86ed@rohan.run.place`) requesting: (1) cap concurrent agent runs on a1, (2) close ROH-68/69/71 as duplicates of ROH-72 and reconcile stuck ROH-45/ROH-48, (3) approve a maintenance-window Paperclip restart only if needed. No autonomous restart performed: restarting the control plane would drop 6-8 active runs and risk a recovery storm; auth/mail stack untouched per hard stops.
4. 12:16 UTC — Replied in-thread to the originating Netdata email (IMAP UID 24) via `firm-mail reply` (`1ce0777522714332aa83fe5efcdc5739@rohan.run.place`).
5. ROH-72 to be marked blocked pending human decision; resolution email to follow once 1-minute busy CPU is sustainably below the 85% CRITICAL threshold and the Netdata alarm clears.

#### Follow-up prevention

- Dedupe alert intake: one Netdata transition should create ONE incident task/run (email XOR alert-ingest), not two agents racing on a saturated 2-vCPU host.
- Cap Paperclip/OpenCode concurrency on a1 to fit 2 vCPU; alert on Paperclip API latency / sandbox-bridge timeouts, not only on CPU after the fact.
- Reconcile stuck legacy-execution issues (ROH-45/ROH-48) so heartbeat recovery stops re-escalating them every ~30 s.
- Deferred (do not run during saturation): journal vacuum / docker image prune for the 89% root disk; review a1 sizing if agent workload grows.
