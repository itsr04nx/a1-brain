# Firm-Wide AI Providers & Free Models Reference

All agents, CLI users, and scripts should call the **Firm AI Gateway** (`https://ai.rohan.run.place/v1` externally or `http://100.100.224.19:4000/v1` over Tailscale) using a **`firm-gateway/firm/*` pool ID** so upstream errors, `429` rate limits, and daily quota exhaustion automatically fail over. See [ai-gateway-usage-and-api-guide.md](./ai-gateway-usage-and-api-guide.md) for quickstart code.

---

## 1. Recommended Gateway Routing Pools ($0 Free Only)

`pick_candidates()` strictly enforces `is_free = 1` on these pools — paid providers/models are never touched automatically:

| Gateway Model ID | Purpose | Primary Healthy Backends |
| :--- | :--- | :--- |
| `firm-gateway/firm/fast` | Low-latency chat, triage, heartbeats | Groq (`qwen3.8-27b`, `llama-3.3-70b-versatile`, `gpt-oss-*`), OpenRouter (`openrouter/free`, `nvidia/nemotron-3.5-lightning:free`), Cloudflare Workers AI, Z.AI Flash, Free.ai (`auto-fast`, `qwen7b`) |
| `firm-gateway/firm/coding` | Code generation, tool calling, PRs | Cloudflare (`@cf/qwen/qwen2.5-coder-32b-instruct`, `@cf/qwen/qwen3.8-27b`, `@cf/zai-org/glm-4.7-flash`), OpenRouter (`openrouter/free`), Z.AI (`glm-4.7-flash`), Free.ai (`auto-coding`, `qwen-coder`, `qwen3-coder`) |
| `firm-gateway/firm/reasoning` | Deep analysis & architecture | OpenRouter (`nvidia/nemotron-3-ultra-550b-a55b:free`), Groq `llama-3.3-70b-versatile`, Cloudflare high-parameter models, Free.ai (`auto-reasoning`, `deepseek-r1`, `deepseek-r1-7b`) |
| `firm-gateway/firm/vision` | Image & multimodal understanding | Z.AI (`glm-4.6v-flash`), Cloudflare Vision models *(excluding `super-vl`)*, Free.ai (`qwen-vl`, `qwen25-vl`) |
| `firm-gateway/firm/auto` | General-purpose balanced default | Rotates across all enabled free pools (including Free.ai `auto`, `qwen3-8b`, `mistral`, `auto-chat`) |

*(Note: For reasoning models, pass `"max_tokens": 128` or higher so reasoning tokens do not truncate the final message content.)*

---

## 2. Live Status of Connected Providers (11 Total: 10 Console + 1 Direct)

### Active Free / Mixed Providers in Gateway
1. **`console-groq` (Free tier: 30 RPM / 1,000 RPD)**
   - **Active chat models (`4`):** `qwen/qwen3.8-27b`, `llama-3.3-70b-versatile`, `openai/gpt-oss-120b`, `openai/gpt-oss-20b`.
   - **Filtered out:** Classifier/guardrail & 2k-TPM models (`llama-prompt-guard-2-22m`, `llama-prompt-guard-2-86m`, `gpt-oss-safeguard-20b`).
   - Gateway automatically clamps `max_tokens`/`max_completion_tokens` to `<= 16384`.
2. **`console-cloudflare-workers-ai` (Free tier: 10,000 Neurons/day, resets 00:00 UTC)**
   - Active chat/coding models include `@cf/qwen/qwen2.5-coder-32b-instruct`, `@cf/qwen/qwen3.8-27b`, `@cf/zai-org/glm-4.7-flash`, `@cf/google/gemma-4-26b-a4b-it`, `@cf/meta/llama-3.3-70b-instruct-fp8-fast`, `@cf/mistralai/mistral-small-3.1-24b-instruct`, etc.
   - Gateway normalizes Cloudflare SSE chunks (`"delta": {"content": 0}`) for OpenCode/Paperclip compatibility.
   - Excluded: Paid-only or license-gated SKUs (`@cf/deepseek-ai/deepseek-v4.1-flash-1017`, `@cf/thinkingmachines/inkling-2-small`, `@cf/meta/llama-3.2-11b-vision-instruct`, `@cf/cloudflare/clairic-flash`).
3. **`console-openrouter` (Mixed: `:free` + `openrouter/free` free; others in `firm/paid`)**
   - Top free models: `openrouter/free`, `nvidia/nemotron-3.5-lightning:free`, `nvidia/nemotron-3-ultra-550b-a55b:free`, `google/gemma-4-26b-a4b-it:free`, `google/gemma-4-31b-it:free`.
4. **`console-z-ai` (Mixed: Flash free; flagship/`*flashx*` paid)**
   - Free models: `glm-4.6v-flash`, `glm-4.7-flash`, `glm-4.5-flash` (deprioritized to `priority=80` due to frequent `15s` latency).
   - Paid/excluded: `glm-5.3-flash`, `*flashx*` (`429 code 1113`).

### CLI-Only Free Provider
5. **`opencode` (OpenCode Zen)**
   - Native OpenCode CLI free models (e.g., `opencode/deepseek-v4.1-flash-free`, `opencode/nemotron-3.5-lightning-free`) work directly inside official `opencode` CLI sessions, but return `429 FreeUsageLimitError` when relayed through external HTTP gateway proxies (`enabled = 0` in gateway).

### Direct Non-Console Free Provider
6. **`freeai` (Free.ai self-hosted, direct API; free plan 30,000 tokens/day)**
   - Endpoint `https://api.free.ai/v1`; gateway credential `FREEAI_API_KEY` lives only in `/home/ubuntu/ai-gateway/.env` on `micro-1` (mode `600`). Provider row uses `manual_override=1`, `is_free=1`, `billing_mode=free`.
   - 14 enabled `$0` direct routes: `freeai/auto`, `freeai/auto-fast`, `freeai/auto-chat`, `freeai/auto-coding`, `freeai/auto-reasoning`, `freeai/qwen7b`, `freeai/qwen3-8b`, `freeai/mistral`, `freeai/qwen-coder`, `freeai/qwen3-coder`, `freeai/qwen-vl`, `freeai/qwen25-vl`, `freeai/deepseek-r1`, `freeai/deepseek-r1-7b`.
   - Pool placement: `firm/fast` (`auto-fast` 45, `qwen7b` 55); `firm/coding` (`auto-coding` 45, `qwen-coder` 55, `qwen3-coder` 65); `firm/reasoning` (`auto-reasoning` 55, `deepseek-r1` 60, `deepseek-r1-7b` 70); `firm/vision` (`qwen-vl` 35, `qwen25-vl` 45); `firm/auto` (`auto` 55, `qwen3-8b` 60, `mistral` 65, `auto-chat` 70). These sit behind existing primary Console routes at lower priority numbers.
   - Catalog sync preserves the provider and models because `manual_override=1`; check with `curl -fsS http://100.100.224.19:4000/api/overview`.
   - Free.ai MCP (`https://free.ai/mcp`; 6 tools: `chat`, `generate_image`, `text_to_speech`, `get_job`, `get_account`, `list_models`) is a separate Streamable HTTP endpoint and is not exposed by the gateway.

### Visible Paid / Opt-In Providers (`enabled = 0` by default, `firm/paid`)
7. **`console-google`** (Gemini API; `gemini-3.5-flash-lite` / `gemini-3-flash-preview` active on Console key)
8. **`console-deepseek`** (DeepSeek API; `deepseek-flash`, `deepseek-v4-pro`)
9. **`console-cerebras`** (Cerebras API; `qwen-3.8-27b`, `gpt-oss-120b`)
10. **`console-ollama-cloud-1`** & **`console-ollama-cloud-2-its-r04nx`** (require Ollama Cloud paid usage credits; currently returning `HTTP 402`)

### Nemotron Quality Policy
- Kept: `nemotron-3-ultra*`, `nemotron-3-super*`, `nemotron-3.5-lightning*`.
- Disabled across configs: `nemotron-3-nano*`, `nemotron-3.5-super-vl*`.
