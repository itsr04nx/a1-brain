# Firm AI Gateway — API & Agent Usage Guide

> **Owner:** IT Operations · **Last reviewed:** 2026-12-17  
> **Service Runbook:** [../6-services/ai-gateway/README.md](../6-services/ai-gateway/README.md) · **Web Search:** [web-search-and-fetch-api.md](web-search-and-fetch-api.md) · **Models:** [free-models-and-providers.md](free-models-and-providers.md)

The **Firm AI Gateway** is the firm-wide OpenAI-compatible AI router hosting free-tier
pools across multiple upstream providers with automatic failover, cooldown protection,
built-in `web_search` (via Parallel Search MCP), and per-request model auditing.

- **Web Portal & Live Audit UI:** `https://ai.rohan.run.place/` (SSO protected; LLDAP group `ai`, `ai-dev-core`, `admins`)
- **Public API Base URL (HTTPS, Virtual Key Auth):** `https://ai.rohan.run.place/v1`
- **Internal Tailscale URL (`a1` / `micro-1` / Docker):** `http://100.100.224.19:4000/v1`
- **Self-Describing API Reference:** `GET https://ai.rohan.run.place/v1` or `GET https://ai.rohan.run.place/api/guide`
- **Health Endpoint:** `GET https://ai.rohan.run.place/health` (no auth required)

## 1. Virtual API Keys

Every request to `/v1/*` uses a virtual Bearer token (`sk-firm-...`) — no browser SSO cookie is needed for API calls:

- **Personal keys (`user-<username>`):** Auto-provisioned for users in LLDAP groups `ai`, `ai-dev-core`, and `admins` (`120 RPM`). Copy your key from **Virtual Keys & Setup** at `https://ai.rohan.run.place/`.
- **Agent keys (`pc-*`):** Provisioned automatically for Paperclip agents (`60 RPM`) so every agent's traffic, errors, and token consumption are isolated in **Model Audit & Logs**.
- **Shared key (`firm-shared`):** Service fallback key for shared CLI/automation tooling.

## 2. Which Model Name Should I Send?

Use a **virtual routing pool (`firm/*`)** so errors, `429` rate limits, or `5xx` upstream timeouts automatically fail over to the next healthy free-tier provider:

| Model ID | Use Case | Cost Policy |
|---|---|---|
| `firm/fast` | Low-latency chat, classification, quick tool calls | **$0 Free Tier only** |
| `firm/coding` | Code generation, debugging, multi-file editing | **$0 Free Tier only** |
| `firm/reasoning` | Architecture, planning, deep synthesis | **$0 Free Tier only** |
| `firm/vision` | Image & multimodal understanding | **$0 Free Tier only** |
| `firm/auto` | Balanced general-purpose default | **$0 Free Tier only** |
| `<provider>/<model>` | Pin a specific model directly (falls back on failure if free) | Follows target model |
| `firm/paid` | Paid / credit-backed models (disabled by default) | Explicit opt-in only |

> **Cost Guardrail:** `firm/auto`, `firm/fast`, `firm/coding`, `firm/reasoning`, and `firm/vision` strictly enforce `is_free = 1`.

## 3. Ready-to-Use Code Examples

### Chat Completions (`curl`)

```bash
curl -sS https://ai.rohan.run.place/v1/chat/completions   -H "Content-Type: application/json"   -H "Authorization: Bearer sk-firm-YOUR_KEY"   -d '{
    "model": "firm/fast",
    "messages": [{"role": "user", "content": "Reply with OK"}],
    "max_tokens": 128
  }'
```

### Chat Completions with Live `web_search` (`curl` & Python `openai` SDK)

Passing `tools: [{"type": "web_search"}]` (or `web_search_options: {}`) executes live
web search via the free Parallel Search MCP and returns `url_citation` annotations:

```python
from openai import OpenAI

client = OpenAI(
    base_url="https://ai.rohan.run.place/v1",
    api_key="sk-firm-YOUR_KEY",
)

resp = client.chat.completions.create(
    model="firm/fast",
    tools=[{"type": "web_search"}],
    messages=[{"role": "user", "content": "What is the latest Python release? Cite URLs."}],
    max_tokens=512,
)
print(resp.choices[0].message.content)
```

### Responses API with `web_search` (`/v1/responses`)

```bash
curl -sS https://ai.rohan.run.place/v1/responses   -H "Content-Type: application/json"   -H "Authorization: Bearer sk-firm-YOUR_KEY"   -d '{
    "model": "firm/fast",
    "tools": [{"type": "web_search"}],
    "input": "What is the latest FastAPI release?",
    "max_output_tokens": 256
  }'
```

### OpenCode (`~/.config/opencode/opencode.json` — v2 schema)

```json
{
  "providers": {
    "firm-gateway": {
      "name": "Firm AI Gateway",
      "package": "aisdk:@ai-sdk/openai-compatible",
      "settings": {
        "baseURL": "http://100.100.224.19:4000/v1",
        "apiKey": "{env:FIRM_AI_KEY}"
      },
      "models": {
        "firm/auto": { "name": "Firm Auto (Free Failover)" },
        "firm/coding": { "name": "Firm Coding (Free Failover)" },
        "firm/fast": { "name": "Firm Fast (Free Failover)" },
        "firm/reasoning": { "name": "Firm Reasoning (Free Failover)" },
        "firm/vision": { "name": "Firm Vision (Free Failover)" }
      }
    }
  }
}
```

Outside the Tailscale/homelab host, set `"baseURL": "https://ai.rohan.run.place/v1"`.

## 4. Per-Request Model Auditing & Logs

Every gateway response includes headers identifying the exact upstream route used:

- `X-Firm-Request-Id` (`req-...` or `resp-...`)
- `X-Firm-Provider` (e.g. `console-groq`, `console-z-ai`)
- `X-Firm-Model` (e.g. `qwen/qwen3.8-27b`)
- `X-Firm-Fallbacks` (`0` if primary succeeded, `>0` on auto-failover)
- `X-Firm-Search-Provider` & `X-Firm-Search-Fallbacks` (`parallel-search` primary; rolls over to `deepseek` if rate-limited)

Hot logs stay queryable for **30 days** on `micro-1` (`GET /api/audit?hours=24&include_probes=0`
or `format=csv`); weekly job `homelab-ai-gateway-log-archive.timer` (`https://jobs.rohan.run.place/`)
archives older logs to `micro-2` (`/home/ubuntu/Frozen-Archives/ai-gateway/`).
See [../6-services/ai-gateway/troubleshooting.md](../6-services/ai-gateway/troubleshooting.md) for failure signatures.
