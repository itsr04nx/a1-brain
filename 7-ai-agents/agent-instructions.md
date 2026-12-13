# Firm-Wide AI Agent Instructions

## 1. Documentation First
- Before guessing server paths, DNS, RBAC, or service configs, query the internal Docs API:
  - `GET http://internal/api/docs` (list root)
  - `GET http://internal/api/docs/tree` (recursive tree)
  - `GET http://internal/api/docs/read?path=<relative_path>` (read file)
  - `GET http://internal/api/docs/search?q=<query>` (full-text search)
- From inside Docker containers on `browser-net`, you can also reach `http://172.30.0.4:8080/api/docs`.

## 2. Model Selection, AI Gateway & Cost Policy
- **Route via Firm AI Gateway (`https://ai.rohan.run.place/v1` / `http://100.100.224.19:4000/v1`)** so errors and rate limits automatically fail over across free providers (full guide: `7-ai-agents/ai-gateway-usage-and-api-guide.md`, live JSON ref: `GET http://100.100.224.19:4000/api/guide`):
  - **Coding:** `firm-gateway/firm/coding`
  - **Fast / Triage / Heartbeats:** `firm-gateway/firm/fast`
  - **Reasoning / Architecture:** `firm-gateway/firm/reasoning`
  - **Vision / Multimodal:** `firm-gateway/firm/vision`
  - **Balanced Default:** `firm-gateway/firm/auto`
- Every `firm/*` tier strictly uses `$0` free-tier routes (`is_free=1`) across Groq, OpenRouter `:free`, Cloudflare Workers AI, and Z.AI Flash.
- Paid / credit-backed providers (`console-google/*`, `console-deepseek/*`, `console-cerebras/*`, `console-ollama-cloud-*`, paid `console-openrouter/*`) are disabled by default and reserved for explicit opt-in use only.

## 3. Cloudflare Tooling
- When interacting with Cloudflare, use the `cf` CLI (`/home/ubuntu/.local/node/bin/cf`) unless the project has a Wrangler configuration file (`wrangler.toml` / `wrangler.jsonc`).
- In OpenCode, the `cloudflare` MCP server (`https://mcp.cloudflare.com/mcp`) is also available and authenticated.

## 4. Available Harnesses on `a1` (`linux-arm64`)
- `opencode` (`/home/ubuntu/.opencode/bin/opencode`, service on `:4096`)
- `agy` (`/home/ubuntu/.local/bin/agy`)
- `claude` (`/home/ubuntu/.local/bin/claude`)
- `droid` (`/home/ubuntu/.local/bin/droid`)
- `codex` (`/home/ubuntu/.local/node/bin/codex`)
- `gemini` (`/home/ubuntu/.local/node/bin/gemini`)
- `pi` (`/home/ubuntu/.local/node/bin/pi`)
- `node` / `npm` / `npx` v22.14.0 (`/home/ubuntu/.local/node/bin`)

## 5. Authentication & Identity
- If a CLI OAuth login redirects to `http://127.0.0.1:<port>/callback?...`, paste the redirect URL into the **OAuth Callback Forwarder** on `http://internal/` (`POST /api/oauth-callback`).
- Service accounts in LLDAP: `svc-paperclip`, `svc-agent-dev`, `svc-agent-ops`, `svc-agent-qa` (`@rohan.run.place`).

## 6. Compute & Storage Guardrails (`a1`)
- Host specs: **2 vCPUs (`Neoverse-N1`, `aarch64`)**, **11 GiB RAM**, **96 GiB disk**.
- Avoid heavy local builds (e.g., Electron/Chromium or local LLM inference) on `a1`.
- OpenHands is decommissioned (`503` maintenance); use Paperclip (`https://paperclip.rohan.run.place`) or OpenCode (`https://opencode.rohan.run.place`).
