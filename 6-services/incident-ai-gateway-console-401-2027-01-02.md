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
