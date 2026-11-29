# Firm-Wide Free Tier & Free Models Reference ($0 Verified)

All models listed below are verified **$0 / Free Tier** (no recurring subscription or paid token billing) and are configured in **OpenCode** (`/home/ubuntu/.config/opencode/opencode.json`).

Total strictly free / $0-tier models: **50** across **5** providers.

> **Disabled paid / trial-only providers:** `console-google`, `console-deepseek`, `console-cerebras` (one-time $5/30-day trial only), `console-ollama-cloud-1`, and `console-ollama-cloud-2-its-r04nx` (pay-as-you-go credits, no permanent free tier).

---

## Recommended $0 Picks by Use Case

| Use Case | Recommended Model ID(s) |
| :--- | :--- |
| **Coding & tool use** | `console-cloudflare-workers-ai/@cf/qwen/qwen2.5-coder-32b-instruct`, `console-cloudflare-workers-ai/@cf/qwen/qwen3.8-27b`, `console-z-ai/glm-4.7-flash` |
| **Fast / low-latency** | `opencode/deepseek-v4.1-flash-free` (default), `console-groq/qwen/qwen3.8-27b`, `console-z-ai/glm-4.5-flash` |
| **Deep reasoning** | `console-openrouter/nvidia/nemotron-3-ultra-550b-a55b:free`, `console-openrouter/nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free` |
| **Vision / multimodal** | `opencode/nemotron-3.5-super-vl-free`, `console-z-ai/glm-4.6v-flash`, `console-cloudflare-workers-ai/@cf/meta/llama-3.2-11b-vision-instruct` |
| **Safety / guardrails** | `console-cloudflare-workers-ai/@cf/meta/llama-guard-3-8b`, `console-groq/meta-llama/llama-prompt-guard-2-86m`, `console-groq/openai/gpt-oss-safeguard-20b` |

---

## 1. `opencode` Free Models (10 — $0)

Whitelisted in `opencode.json`:
- `opencode/beam-free`
- `opencode/deepseek-v4.1-flash-free`
- `opencode/flint-40b-free`
- `opencode/hy4-flash-free`
- `opencode/iceman-free`
- `opencode/mimo-v2.6-flash-free`
- `opencode/nemotron-3.5-lightning-free`
- `opencode/nemotron-3.5-super-vl-free`
- `opencode/seaglass-alpha-free`
- `opencode/tidepool-alpha-free`

## 2. `console-openrouter` `:free` Models (11 — $0)

Whitelisted in `opencode.json`:
- `console-openrouter/baidu/ernie-5.5-flash-preview:free`
- `console-openrouter/google/gemma-4-26b-a4b-it:free`
- `console-openrouter/google/gemma-4-31b-it:free`
- `console-openrouter/liquid/lfm-3-1.7b:free`
- `console-openrouter/nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free`
- `console-openrouter/nvidia/nemotron-3-ultra-550b-a55b:free`
- `console-openrouter/nvidia/nemotron-3.5-lightning:free`
- `console-openrouter/nvidia/nemotron-3.5-super-vl:free`
- `console-openrouter/openrouter/free`
- `console-openrouter/particle-ai/particle-1:free`
- `console-openrouter/recursive/flint-v1.0:free`

## 3. `console-cloudflare-workers-ai` (19 — Free Tier: 10,000 Neurons/day)

Resets daily at `00:00 UTC`. On the Workers Free plan, requests fail cleanly once 10,000 Neurons/day are reached.
- `console-cloudflare-workers-ai/@cf/aisingapore/gemma-sea-lion-v4-27b-it`
- `console-cloudflare-workers-ai/@cf/cloudflare/clairic-flash`
- `console-cloudflare-workers-ai/@cf/daily-co/phonellm-mini-alpha-2`
- `console-cloudflare-workers-ai/@cf/deepseek-ai/deepseek-v4.1-flash-1017`
- `console-cloudflare-workers-ai/@cf/google/gemma-4-26b-a4b-it`
- `console-cloudflare-workers-ai/@cf/ibm-granite/granite-4.0-h-micro`
- `console-cloudflare-workers-ai/@cf/meta/llama-3.2-11b-vision-instruct`
- `console-cloudflare-workers-ai/@cf/meta/llama-3.3-70b-instruct-fp8-fast`
- `console-cloudflare-workers-ai/@cf/meta/llama-4-scout-17b-16e-instruct`
- `console-cloudflare-workers-ai/@cf/meta/llama-guard-3-8b`
- `console-cloudflare-workers-ai/@cf/mistralai/mistral-small-3.1-24b-instruct`
- `console-cloudflare-workers-ai/@cf/moondream/moondream3.1-9B-A2B`
- `console-cloudflare-workers-ai/@cf/openai/gpt-oss-120b`
- `console-cloudflare-workers-ai/@cf/openai/gpt-oss-20b`
- `console-cloudflare-workers-ai/@cf/qwen/qwen2.5-coder-32b-instruct`
- `console-cloudflare-workers-ai/@cf/qwen/qwen3.8-27b`
- `console-cloudflare-workers-ai/@cf/thinkingmachines/inkling-2-small`
- `console-cloudflare-workers-ai/@cf/zai-org/glm-4.7-flash`
- `console-cloudflare-workers-ai/@cf/zai-org/glm-5.3`

## 4. `console-groq` (7 — Free Plan: No Credit Card)

Rate-limited free tier: `30 RPM` / `1,000 RPD` / `8k–30k TPM` / `200K TPD`.
- `console-groq/allam-2-7b`
- `console-groq/meta-llama/llama-prompt-guard-2-22m`
- `console-groq/meta-llama/llama-prompt-guard-2-86m`
- `console-groq/openai/gpt-oss-120b`
- `console-groq/openai/gpt-oss-20b`
- `console-groq/openai/gpt-oss-safeguard-20b`
- `console-groq/qwen/qwen3.8-27b`

## 5. `console-z-ai` Free Models (3 — $0 API Access)

Whitelisted in `opencode.json` (all other Z.AI `glm-5*` / `glm-4.7` / `glm-4.6` / `glm-4.5` models are paid and excluded):
- `console-z-ai/glm-4.5-flash`
- `console-z-ai/glm-4.6v-flash`
- `console-z-ai/glm-4.7-flash`
