# OpenAI-Compatible API & Native `web_search`

> **Owner:** IT Operations · **Last reviewed:** 2026-12-17  
> **Parent:** [README.md](README.md) · **Driver:** [web-search-mcp.md](web-search-mcp.md) · **Client guide:** [../../7-ai-agents/ai-gateway-usage-and-api-guide.md](../../7-ai-agents/ai-gateway-usage-and-api-guide.md)

## Supported OpenAI Endpoints

| Endpoint | Methods | Purpose |
|---|---|---|
| `/v1` or `/api/guide` | `GET` | Self-describing endpoint, auth, and `web_search` JSON guide |
| `/v1/models` | `GET` | Lists virtual `firm/*` tiers and enabled `<provider>/<model>` routes |
| `/v1/chat/completions` | `POST` | Chat completions (JSON & SSE `stream: true`) with failover and built-in `web_search` |
| `/v1/responses` | `POST` | OpenAI Responses API adapter (`input`, `instructions`, `tools`, JSON & SSE streaming) |

## Routing Tiers & Candidate Selection

- Virtual tiers (`firm/auto`, `firm/fast`, `firm/coding`, `firm/reasoning`, `firm/vision`) strictly enforce `is_free = 1`; `firm/paid` is explicit opt-in only.
- `pick_candidates()` ranks healthy routes using `_adaptive_score()` (priority + EWMA success + failure count + EWMA latency) with score-band round-robin.
- `has_tools`: when `tools` is empty, `pick_candidates()` deprioritizes `*toolcall*`-only models when alternatives exist.
- `has_image`: `_payload_has_images()` detects `image_url` / `input_image` / `image` parts, injects enabled free `firm/vision` models, and orders vision-capable models ahead of text-only fallbacks.
- `_estimate_payload_tokens()` normalizes large `data:...;base64,...` blobs before token estimation so base64 images do not falsely exclude low-ITPM models.

## Built-In `web_search` Tool Loop

`_extract_web_search_request()` activates server-side search when any of the following is sent:

- `tools` contains `type` in `web_search`, `web_search_preview`, `web_search_preview_2025_03_11`, or `web_search_2025_08_26`
- `web_search_options` (object or `true`), `enable_web_search: true`, `web_search: true` / `{...}`, or `use_web_search: true`
- Request header `X-Firm-Web-Search: true` (or `1` / `yes`)

Execution flow (`_run_chat_with_web_search()`):

1. Preserves any client-side `type: "function"` tools in `user_tools` (aliasing internal tools to `__firm_web_search` / `__firm_web_fetch` only on name collision).
2. Attaches `web_search` and `web_fetch` function schemas (backed by Parallel Search MCP primary with automatic DeepSeek Tools failover) plus `user_location` hint (if provided in `web_search_options`).
3. Runs up to `max_rounds = 4` tool-calling turns via `_call_upstream_chat_once()`, executing MCP calls concurrently via `asyncio.gather()`.
4. Trims returned search results (top 5 results, 2 excerpts x 450 chars, 8000-char tool payload cap) so follow-up turns stay within tight ITPM limits (e.g. Groq 7000 ITPM).
5. Attaches OpenAI `url_citation` annotations on `choices[0].message.annotations`, `x_firm_search` (`provider`, `fallbacks`), `x_firm_gateway`, and `X-Firm-Search-Provider` / `X-Firm-Search-Fallbacks` headers (emitting SSE chunks via `_stream_synthetic_chat_completion()` if `stream: true`).

## Provider Schema Compatibility Middleware

- `_sanitize_upstream_payload()` clamps Groq `max_tokens`/`max_completion_tokens` to `16384`, strips `reasoning*` keys for strict providers, converts `input_text`/`output_text` parts to `text`, flattens Cloudflare Workers AI content to plain strings, and converts image parts to `[image attachment]` on text-only Z.AI models.
- `_adapt_payload_from_400()` retries once on reversible `400` schema rejections (`max_tokens`, `reasoning_content`, `messages.content.type is invalid`, strict-string `content`) without cooling down the model.
