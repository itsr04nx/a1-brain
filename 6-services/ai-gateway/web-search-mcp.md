# Parallel Search MCP Integration

> **Owner:** IT Operations · **Last reviewed:** 2026-12-17  
> **Parent:** [README.md](README.md) · **Consumer guide:** [../../7-ai-agents/web-search-and-fetch-api.md](../../7-ai-agents/web-search-and-fetch-api.md)

All Firm AI Gateway search and page-extraction tools use the free **Parallel Search MCP**
server (`https://search.parallel.ai/mcp`) over Streamable HTTP JSON-RPC (`2024-11-05`).
No search API key is required.

## MCP Session & Call Lifecycle

1. `_parallel_init_session()` serializes `initialize` under `_PARALLEL_SESSION_LOCK`, caches the returned `Mcp-Session-Id` for `_PARALLEL_SESSION_TTL_SEC` (`1200s`), and refreshes automatically if an upstream `tools/call` returns `400`/`401`/`404` or a session error.
2. `_parallel_mcp_call()` accepts both `application/json` and `text/event-stream` MCP responses (`_parse_mcp_jsonrpc()`).
3. `_parallel_session_id_for()` derives a deterministic daily 32-char hex `session_id` per caller (`firm-gw:<key_id>:<YYYY-MM-DD>`) unless an explicit `session_id` is passed.

## Caching, Rate Limits & Auditing

- **SQLite cache (`search_cache`):** Caches normalized search and fetch JSON by SHA-256 of `(kind, args, meta)` for `SEARCH_CACHE_TTL_SEC` (`900s`). Cache hits return `X-Firm-Cache: HIT` and `latency_ms: 1`.
- **Rate limit:** `min(key_rpm, 60)` RPM per caller (`tool:<key_id>`).
- **Audit logging (`request_logs`):** Logs live calls under `provider_id = "parallel-search"`, `requested_model = "firm/search"` or `"firm/fetch"`, and `upstream_model = "parallel-mcp-web_search"` or `"parallel-mcp-web_fetch"`.

## Gateway REST Endpoints

| Endpoint | Methods | Accepted Parameters |
|---|---|---|
| `/v1/tools/search`, `/v1/tools/web_search`, `/v1/web_search` | `GET`, `POST` | `query` / `q`, `search_queries[]`, `objective` / `ori_question`, `count` (`1–50`), `need_content`, `session_id`, `model_name` |
| `/v1/tools/fetch`, `/v1/tools/web_fetch` | `GET`, `POST` | `url`, `urls[]` (up to 20), `objective`, `full_content` (default `true`), `allow_live_fetch`, `search_queries[]`, `session_id` |

## Downstream Firm Consumers on `a1`

- CLI: `/usr/local/bin/firm-search` (`web-search`) and `/usr/local/bin/firm-fetch` (`web-fetch`)
- Docker & Internal Hub (`browser-gateway`): `http://172.30.0.4:8080/api/search`, `/api/fetch`, `http://internal/api/search`, `/api/fetch`
- Copilot (`myai.rohan.run.place`): `web_search` and `web_fetch` tools via `browser-gateway`
