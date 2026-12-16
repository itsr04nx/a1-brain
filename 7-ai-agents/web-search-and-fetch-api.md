# Web Search & Web Fetch API (Parallel Search MCP)

> **Owner:** IT Operations · **Last reviewed:** 2026-12-17  
> **Runbook:** [../6-services/ai-gateway/web-search-mcp.md](../6-services/ai-gateway/web-search-mcp.md) · **OpenAI API:** [ai-gateway-usage-and-api-guide.md](ai-gateway-usage-and-api-guide.md)

All firm users, Selkies workspaces, containers, and external API clients can search the
live web and extract clean page content **with zero search API keys required**, backed
by the Firm AI Gateway's **Parallel Search MCP** integration (`https://search.parallel.ai/mcp`,
`$0` free tier primary) with **automatic failover to DeepSeek Tools API** (`https://api.deepseek.com/v1/tools`)
when Parallel is rate-limited (`429`) or unavailable, plus a 15-minute SQLite response cache and 60 RPM rate-limit protection.

## 1. Endpoints

| Access Context | Search Endpoint (`GET` / `POST`) | Fetch Endpoint (`GET` / `POST`) | Auth Required |
|---|---|---|---|
| **OpenAI Chat / Responses** | `https://ai.rohan.run.place/v1/chat/completions` & `/v1/responses` | Automatic (`tools: [{"type": "web_search"}]`) | `Bearer sk-firm-*` |
| **Public HTTPS REST** | `https://ai.rohan.run.place/v1/tools/search`, `/v1/tools/web_search`, `/v1/web_search` | `https://ai.rohan.run.place/v1/tools/fetch`, `/v1/tools/web_fetch` | `Bearer sk-firm-*` or Authelia SSO |
| **Tailscale / Micro-1 Direct** | `http://100.100.224.19:4000/v1/tools/search` | `http://100.100.224.19:4000/v1/tools/fetch` | **None** from internal/Tailscale |
| **Docker (`browser-net`)** | `http://172.30.0.4:8080/api/search` | `http://172.30.0.4:8080/api/fetch` | **None** |
| **Internal Hub / LAN / Selkies** | `http://internal/api/search` (`https://internal.rohan.run.place/api/search`) | `http://internal/api/fetch` (`https://internal.rohan.run.place/api/fetch`) | **None** (`internal-only` allowlist) |

## 2. Quick CLI Usage (`firm-search` / `firm-fetch`)

Zero-configuration CLIs are pre-installed on host `a1` (`/usr/local/bin/firm-search`,
`/usr/local/bin/firm-fetch`, plus aliases `web-search` / `web-fetch`):

```bash
firm-search "Python 3.15 latest release"
firm-search "kubernetes ingress site:kubernetes.io" --count 5 --content
firm-search "fastapi streaming sse" --count 5 --json
firm-fetch "https://fastapi.tiangolo.com/release-notes/"
```

## 3. OpenAI-Compatible `web_search` Tool Usage

External and internal OpenAI SDK clients can pass `tools: [{"type": "web_search"}]` (or
`web_search_options: {}`) to `https://ai.rohan.run.place/v1/chat/completions` or
`/v1/responses`. See [ai-gateway-usage-and-api-guide.md](ai-gateway-usage-and-api-guide.md)
and [../6-services/ai-gateway/openai-api-and-tools.md](../6-services/ai-gateway/openai-api-and-tools.md).

```bash
curl -sS https://ai.rohan.run.place/v1/chat/completions   -H "Content-Type: application/json"   -H "Authorization: Bearer sk-firm-YOUR_KEY"   -d '{
    "model": "firm/fast",
    "tools": [{"type": "web_search"}],
    "messages": [{"role": "user", "content": "What is the latest stable FastAPI version?"}],
    "max_tokens": 256
  }'
```

## 4. Direct REST Search & Fetch Examples

```bash
# Internal search (no auth)
curl -sS "http://internal/api/search?q=Paperclip+agents&count=5"

# External REST search (Bearer virtual key)
curl -sS -X POST https://ai.rohan.run.place/v1/tools/web_search   -H "Content-Type: application/json"   -H "Authorization: Bearer sk-firm-YOUR_KEY"   -d '{"objective":"Find FastAPI release notes","search_queries":["fastapi release notes"],"count":5}'

# External or internal URL fetch
curl -sS -X POST https://ai.rohan.run.place/v1/tools/fetch   -H "Content-Type: application/json"   -H "Authorization: Bearer sk-firm-YOUR_KEY"   -d '{"url":"https://fastapi.tiangolo.com/release-notes/","full_content":true}'
```

## 5. Parameters & Response Fields

- **Search inputs:** `query` / `q` (string), `search_queries` (list of up to 5 concise queries), `objective` / `ori_question` (string), `count` (`1–50`, default `10`), `need_content` (bool), `session_id` (optional 32+ char hex).
- **Search response (`200 OK`):** `search_id`, `results[]` (`title`, `url`, `site_name`, `publish_date`, `rerank_score`, `snippet`, `summary`, `excerpts`, `content`), and `x_firm_search` (`cached`, `provider`: `"parallel-search"` or `"deepseek"`, `fallback`, `latency_ms`, `caller`).
- **Fetch response (`200 OK`):** `url`, `title`, `publish_date`, `content`, `excerpts`, `extract_id`, `results[]`, and `x_firm_search`.
