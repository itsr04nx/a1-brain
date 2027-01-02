# AI gateway console 401 incident — 2027-01-02

## Symptom
Agents dying; gateway `POST /v1/chat/completions` 502 for `firm/fast`.
129/129 chat completions since GHCR deploy (2027-01-01 19:12 UTC) failed;
642 upstream attempts in 24h, all HTTP 401.

## Root cause
All console-proxied providers (console-groq, console-openrouter,
console-cloudflare-workers-ai, console-z-ai, opencode zen) route via
opencode.ai with the synced OpenCode Console credential. Upstream rejects
it: `{"error":{"type":"authentication_error","message":"Invalid credential"}}`
(verified direct against https://opencode.ai/zen/v1/models).
Credential sync itself is healthy: opencode-cred-sync every 10 min, sync-auth
200, expiry in DB 2027-01-30, but the access credential is invalid upstream
(revoked/rotated server-side). Last successful gateway completion before
incident: 2026-12-31 06:50 UTC. GHCR image bd586ad is not the cause;
container 0 restarts, no OOM, health ok.
`firm/fast` had no non-console provider, so all 5 attempts (one per provider,
auth failures skip provider) failed. `firm/auto` already fell through to
freeai and worked.

## Fix applied
Added freeai rescue models (auto, auto-chat, mistral, qwen3-8b) to
`firm/fast` tier in gateway.db (priority 90+, manual_override=1), DB backup
`/data/gateway.db.bak_rescue_*` on micro-1. Verified firm/fast, firm/auto,
firm/coding, firm/reasoning 200 via freeai; streaming + tool_calls on
firm/fast 200. No restart needed.

## Remaining
Re-login OpenCode Console on a1 (ubuntu opencode auth login, device flow,
Rohan approval) to restore console providers; cred-sync will propagate.
Until then agents run on freeai (Qwen3-30B etc.), lower quality than console
pool. Consider keeping freeai in firm/fast permanently as rescue.

## Resolution — 2027-01-02 00:04 UTC
Rohan approved Google OAuth console sign-in and the a1 device login
(`opencode auth login` as ubuntu, tmux `opencode-auth`): pane showed
"Connected to OpenCode / Done", AUTH_EXIT:0.
Manual `opencode-cred-sync` run: Paperclip container store and host
`paperclip` store synced 6 credentials (was 5) / 12 catalog rows;
ai-gateway auth sync 200; sync-catalog providers 10, models 760.

Second bug found during verification: the credential table now holds two
`opencode` Personal rows (old inactive, new active). The gateway sync query
in `/usr/local/bin/opencode-cred-sync.sh` selected an arbitrary row and sent
the inactive credential, so console providers still returned 401 after the
re-login. Fixed selector to `active=1 order by time_updated desc limit 1`
(backup `opencode-cred-sync.sh.bak_20270102`), re-ran sync (auth sync 200).

Verified real completions after fix:
- console-groq/openai/gpt-oss-20b 200 from console-groq upstream.
- console-openrouter/openrouter/free 200 from console-openrouter upstream.
- console-z-ai/glm-4.7-flash: upstream 429 overloaded (not 401), freeai
  fallback 200.
- opencode/deepseek-v4.1-flash-free: upstream 429 free usage limit (not
  401), freeai fallback 200, provider paused 6h by gateway.
- firm/fast, firm/coding, firm/reasoning 200; firm/fast tool_calls and
  streaming 200.
- Gateway health ok, auth_synced true. a1 load ~0.9, 0 failed units,
  Paperclip up, auth 200, paperclip/myapps 302.

Freeai rescue stays in firm/fast permanently as a different failure domain.
Lesson: when multiple credential rows exist for one integration, sync must
select the active row explicitly; a healthy sync job does not prove the
upstream accepts the synced value — test a real completion per provider.

## Timeline (IST, 2027-01-02 unless stated)
- 2026-12-31 06:50 UTC: last successful gateway completion before incident.
- 2027-01-01 19:12 UTC: GHCR deploy; every completion after it failed
  (129/129, 502) until the rescue, but the image was not the cause.
- ~04:12 IST: Rohan reported gateway errors / agents dying.
- After diagnosis: freeai rescue added to `firm/fast`, verified real
  streaming + tool_calls completions; agents working again at lower quality.
- ~05:31 IST: Rohan approved Google OAuth console login and device
  approval QSKJ-XKNZ; a1 `opencode auth login` completed.
- Then: second bug found (cred-sync selected the inactive credential row),
  selector fixed to active latest, sync re-run.
- 00:04 UTC (05:34 IST): resolved and verified (below).

## Verification addendum
- Console Groq, OpenRouter and Cloudflare verified with real completions
  returning 200 from their console upstreams (z-ai / zen returned 429,
  not 401, with freeai fallback 200).
- Gateway 61/62 models healthy, health ok, auth_synced true.
- GitHub uplink after the resolution commit: 16 ok / 0 errors.
- Incident-viewer record: INC-2027-01-02-03
  (https://incidents.rohan.run.place, file incidents/INC-2027-01-02-03.md).
  Same-night related records: INC-2027-01-02-01 (stuck docker stats
  overload) and INC-2027-01-02-02 (a1 disk cleanup, ff volumes to B2).

## Guardrails
Done in this incident:
- Freeai rescue stays in `firm/fast` permanently: every tier needs at
  least one provider outside its dominant credential domain, so a single
  revoked credential cannot take all attempts down with it.
- Cred-sync selector explicitly picks the active credential row
  (`active=1 order by time_updated desc limit 1`).
Implemented 2027-01-02 (guardrail follow-up, verified):
- Every tier has a non-console rescue: all 7 tiers now carry agy plus
  paid freeai/auto rescue rows at priority 110 (manual_override), so no
  tier's providers all share the console credential domain; a single
  revoked credential cannot take every attempt in any tier down.
- 401 failure-domain circuit breaker in ai-gateway (commit f878b23,
  deployed as pinned GHCR image f878b23): an upstream 401 pauses the
  whole console failure domain for 30 minutes instead of burning every
  attempt on the same dead credential, and rescue rows sort last.
  Tests: 10 pass. Verified after deploy: real completions on all tiers
  returned 200.
- Synthetic real-completion probe (commit c8c86d0): firm-ai-gateway-guard
  runs a real firm/fast completion every 15 minutes, so a healthy health
  endpoint, model list or successful sync is no longer taken as proof
  the upstream accepts the credential. Failures alert via Brevo with
  dedupe (once per incident) and a recovery notice, quiet enough to
  avoid alert fatigue.
- Cred-sync guardrails (commit c8c86d0): selector regression fixture
  pinning the active-row selection, plus alerts on credential-row
  ambiguity and on auth-sync failure, so the inactive-row bug cannot
  silently recur.
- Healthchecks.io dead-man switch for the probe: installed
  2027-01-02 as HC_AI_GATEWAY_PROBE in /etc/firm-healthchecks.env
  (root:root 600, value never in docs/chat). Verified: guard service
  run exit 0, real firm/fast completion http=200, ExecStopPost ping
  success, direct ping check http=200. A silently dead probe timer
  now pages via Healthchecks.

## Follow-up — probe dead-man DOWN 2027-01-02 06:15 IST (false alarm)
Healthchecks firm-ai-gateway-probe flapped 05:59 IST and went DOWN
06:15 IST with "received a failure signal", while every guard probe
was OK (firm/fast 200, cred-sync OK, breaker closed, no 401/429).
Root cause: firm-hc-ping bare mode read systemd EXIT_CODE as numeric;
systemd sets EXIT_CODE=exited and EXIT_STATUS=0, so every guard run
pinged /fail. Other checks use explicit --success and were unaffected.
Fix: firm-hc-ping now keys on EXIT_STATUS + SERVICE_RESULT (backup
firm-hc-ping.bak_20270102), logs chosen mode to journal, guard timer
tightened 15m to 10m for margin vs the 15m Healthchecks period.
Verified: simulated success/failure/signal envs, guard run probe OK
http=200, journal "firm-hc-ping ai-gateway-probe --success",
Healthchecks UP email 08:48 IST, all checks up. Real completions
firm/fast, firm/coding, firm/reasoning, firm/auto all 200.
