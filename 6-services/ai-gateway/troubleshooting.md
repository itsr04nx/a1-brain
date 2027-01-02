# Firm AI Gateway — Troubleshooting

> **Owner:** IT Operations · **Last reviewed:** 2027-01-02  
> **Parent:** [README.md](README.md) · **Related:** [../../7-ai-agents/domain-knowledge/failure-signatures.md](../../7-ai-agents/domain-knowledge/failure-signatures.md) · [incident-ai-gateway-console-401-2027-01-02.md](../incident-ai-gateway-console-401-2027-01-02.md)

## Signature Table

| Signature | Cause | Safe Fix / Verification |
|---|---|---|
| `HTTP 502` + nginx `connect() failed (111: Connection refused)` | `ai-gateway` container on `micro-1` restarting (`~3s` window) | Wait 5s and retry; verify `sudo docker ps` on `micro-1` and `curl -fsS http://100.100.224.19:4000/health` |
| `HTTP 502` `"All upstream free models failed"` with `400 messages.content.type is invalid` or `404 support image input` | Multimodal/non-standard `content` parts hit text-only fallback after vision models rate-limited | Check `request_logs` on `micro-1`; verify `firm/vision` pool health and that `main.py` includes `_payload_has_images()` + `input_text` normalization |
| `HTTP 302` to `auth.rohan.run.place` on `/v1/*` | Nginx `proxy_intercept_errors on` intercepting FastAPI `401` | Verify `proxy_intercept_errors off;` is present in `location = /v1` and `location /v1/` on `a1`, then `nginx -t && nginx -s reload` |
| `HTTP 413` on `console-groq` during Round 1 of `web_search` | Tool result payload exceeded Groq ITPM cap (`5950–6800` tokens) | Gateway auto-learns `max_input_tokens` (`0.85x` limit) and fails over; ensure `_execute_internal_parallel_tool()` keeps excerpts capped |
| `HTTP 503` `"OpenCode Console auth not synced yet"` | `settings` table missing fresh `access` / `org_id` | On `a1`, run `sudo /usr/local/bin/ai-gateway-sync.sh` and check `/health` (`"auth_synced": true`) |
| `HTTP 502` + `"401 auth circuit breaker"` | Upstream 401 triggers whole-console failure-domain pause (30 min); `rescue rows sort last` per circuit breaker `f878b23` | Wait 30 min for auto-unpause; verify `sudo docker logs ai-gateway` shows breaker closed; add `freeai` rescue rows at priority 90+ if console still down; refer to [incident-ai-gateway-console-401-2027-01-02.md](../incident-ai-gateway-console-401-2027-01-02.md) for full details |
| `Parallel MCP ... failed` (`429`/`502`/`504`) | Rate limit or transient `search.parallel.ai` error | Automatically cools down Parallel (`120s–600s` on `429`) and rolls over to DeepSeek Tools; check `DEEPSEEK_API_KEY` in `/home/ubuntu/ai-gateway/.env` if rollover fails |
| `IncompleteRead` / `"Response content shorter than Content-Length"` on `/v1/responses` | Stale `Content-Length` copied from intermediate response | Ensure `/v1/responses` only copies `x-firm-*` headers, never `content-length` |

## Inspection Commands

```bash
# On micro-1: container logs and recent gateway/search audit rows
sudo docker logs --tail 50 ai-gateway
python3 -c 'import sqlite3; c=sqlite3.connect("/home/ubuntu/ai-gateway/data/gateway.db"); c.row_factory=sqlite3.Row; [print(dict(r)) for r in c.execute("SELECT id, datetime(ts,\x27unixepoch\x27,\x27localtime\x27) dt, caller_name, requested_model, provider_id, upstream_model, status_code, latency_ms, substr(error_detail,1,120) err FROM request_logs ORDER BY id DESC LIMIT 15")]'

# On a1: nginx errors for ai.rohan.run.place
sudo docker logs --since 10m authelia-nginx 2>&1 | grep -E "ai\.rohan|/v1/|100\.100\.224\.19:4000" | tail -n 30
```
