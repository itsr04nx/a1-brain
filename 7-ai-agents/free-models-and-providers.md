# Firm-Wide AI Providers & Free Models Reference

All agents, CLI users, and scripts should call the **Firm AI Gateway** (`https://ai.rohan.run.place/v1` externally or `http://100.100.224.19:4000/v1` over Tailscale) using a **`firm-gateway/firm/*` pool ID** so upstream errors, `429` rate limits, and daily quota exhaustion automatically fail over. See [ai-gateway-usage-and-api-guide.md](./ai-gateway-usage-and-api-guide.md) for quickstart code.

---

## 1. Recommended Gateway Routing Pools ($0 Free Only)

`pick_candidates()` strictly enforces `is_free = 1` on these pools — paid providers/models are never touched automatically:

| Gateway Model ID | Purpose | Primary Healthy Backends |
| :--- | :--- | :--- |
| `firm-gateway/firm/fast` | Low-latency chat, triage, heartbeats | Groq (`qwen3.8-27b`, `llama-3.3-70b-versatile`, `gpt-oss-*`), OpenRouter (`openrouter/free`, `nvidia/nemotron-3.5-lightning:free`), Cloudflare Workers AI, Z.AI Flash |
| `firm-gateway/firm/coding` | Code generation, tool calling, PRs | Cloudflare (`@cf/qwen/qwen2.5-coder-32b-instruct`, `@cf/qwen/qwen3.8-27b`, `@cf/zai-org/glm-4.7-flash`), OpenRouter (`openrouter/free`), Z.AI (`glm-4.7-flash`) |
| `firm-gateway/firm/reasoning` | Deep analysis & architecture | OpenRouter (`nvidia/nemotron-3-ultra-550b-a55b:free`), Groq `llama-3.3-70b-versatile`, Cloudflare high-parameter models |
| `firm-gateway/firm/vision` | Image & multimodal understanding | Z.AI (`glm-4.6v-flash`), Cloudflare Vision models *(excluding `super-vl`)* |
| `firm-gateway/firm/auto` | General-purpose balanced default | Rotates across all enabled free pools |

*(Note: For reasoning models, pass `"max_tokens": 128` or higher so reasoning tokens do not truncate the final message content.)*

---

## 2. Live Status of Connected OpenCode Console Providers (10 Total)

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

### Visible Paid / Opt-In Providers (`enabled = 0` by default, `firm/paid`)
6. **`console-google`** (Gemini API; `gemini-3.5-flash-lite` / `gemini-3-flash-preview` active on Console key)
7. **`console-deepseek`** (DeepSeek API; `deepseek-flash`, `deepseek-v4-pro`)
8. **`console-cerebras`** (Cerebras API; `qwen-3.8-27b`, `gpt-oss-120b`)
9. **`console-ollama-cloud-1`** & **`console-ollama-cloud-2-its-r04nx`** (require Ollama Cloud paid usage credits; currently returning `HTTP 402`)

### Nemotron Quality Policy
- Kept: `nemotron-3-ultra*`, `nemotron-3-super*`, `nemotron-3.5-lightning*`.
- Disabled across configs: `nemotron-3-nano*`, `nemotron-3.5-super-vl*`.
