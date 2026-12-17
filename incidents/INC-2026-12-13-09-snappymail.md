[← Back to Incident Index](/docs?path=incidents.md) · File: `incidents/INC-2026-12-13-09-snappymail.md`

# INC-2026-12-13-09 — SnappyMail Webmail 500 error (ROH-52)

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
