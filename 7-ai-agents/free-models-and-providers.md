# Firm-Wide Free Tier & Free Models Reference

All models below are available through **OpenCode CLI** (`/home/ubuntu/.opencode/bin/opencode`) and **OpenCode API Server** (`opencode.service` on port `4096`), authenticated via **OpenCode Console (`Personal`)**.

Total free / included-tier models: **128** across **8** providers.

---

## Recommended Picks by Use Case

| Use Case | Recommended Model ID(s) |
| :--- | :--- |
| **General coding & tool use** | `console-ollama-cloud-1/kimi-k2.7-code`, `console-cloudflare-workers-ai/@cf/qwen/qwen2.5-coder-32b-instruct`, `console-ollama-cloud-1/qwen3.8` / `console-ollama-cloud-1/glm-5.3` |
| **Fast / low-latency tasks** | `opencode/deepseek-v4.1-flash-free`, `console-cloudflare-workers-ai/@cf/deepseek-ai/deepseek-v4.1-flash-1017`, `console-groq/qwen/qwen3.8-27b` |
| **Deep reasoning / large context** | `console-ollama-cloud-1/deepseek-v4-pro`, `console-ollama-cloud-1/mistral-large-4`, `console-openrouter/nvidia/nemotron-3-ultra-550b-a55b:free` |
| **Vision / multimodal** | `opencode/nemotron-3.5-super-vl-free`, `console-cloudflare-workers-ai/@cf/meta/llama-3.2-11b-vision-instruct`, `console-cloudflare-workers-ai/@cf/moondream/moondream3.1-9B-A2B` |
| **Safety / prompt guardrails** | `console-cloudflare-workers-ai/@cf/meta/llama-guard-3-8b`, `console-groq/meta-llama/llama-prompt-guard-2-86m`, `console-groq/openai/gpt-oss-safeguard-20b` |

---

## 1. `opencode` Free Models (10)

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

## 2. `console-openrouter` `:free` Models (11)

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

## 3. `console-cloudflare-workers-ai` (19 Models — Workers AI Free Tier)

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

## 4. `console-groq` (7 Models — Groq Free Tier)

- `console-groq/allam-2-7b`
- `console-groq/meta-llama/llama-prompt-guard-2-22m`
- `console-groq/meta-llama/llama-prompt-guard-2-86m`
- `console-groq/openai/gpt-oss-120b`
- `console-groq/openai/gpt-oss-20b`
- `console-groq/openai/gpt-oss-safeguard-20b`
- `console-groq/qwen/qwen3.8-27b`

## 5. `console-ollama-cloud-1` (28 Models) & 6. `console-ollama-cloud-2-its-r04nx` (28 Models)

Two Ollama Cloud accounts are configured for redundancy/rate-limit distribution. Prefix any model below with `console-ollama-cloud-1/` or `console-ollama-cloud-2-its-r04nx/`:

- `beam`
- `deepseek-v4-pro`, `deepseek-v4-pro:0813`, `deepseek-v4.1-flash`, `deepseek-v4.1-flash:1017`
- `gemma4:31b`
- `glm-5.2`, `glm-5.3`, `glm-5.3-flash`
- `gpt-oss:120b`, `gpt-oss:20b`
- `hy4`
- `inkling-2-small`
- `kimi-k2.6`, `kimi-k2.7-code`, `kimi-k3`, `kimi-k3.1-pro`
- `mimo-v2.6-flash`, `mimo-v2.6-pro`
- `minimax-m2.7`, `minimax-m3`, `minimax-m3.1-flash`
- `mistral-large-3:675b`, `mistral-large-4`
- `muse-spark-open`
- `nemotron-3-nano:30b`, `nemotron-3-super`, `nemotron-3-ultra`

## 7. `console-cerebras` (2 Models — Cerebras Free Tier)

- `console-cerebras/gpt-oss-120b`
- `console-cerebras/qwen-3.8-27b`

## 8. `console-z-ai` (23 Models — Z.AI)

- `console-z-ai/glm-4-32b-0414-128k`
- `console-z-ai/glm-4.5`
- `console-z-ai/glm-4.5-air`
- `console-z-ai/glm-4.5-airx`
- `console-z-ai/glm-4.5-flash`
- `console-z-ai/glm-4.5-x`
- `console-z-ai/glm-4.5v`
- `console-z-ai/glm-4.6`
- `console-z-ai/glm-4.6v`
- `console-z-ai/glm-4.6v-flash`
- `console-z-ai/glm-4.6v-flashx`
- `console-z-ai/glm-4.7`
- `console-z-ai/glm-4.7-flash`
- `console-z-ai/glm-4.7-flashx`
- `console-z-ai/glm-5`
- `console-z-ai/glm-5-turbo`
- `console-z-ai/glm-5.1`
- `console-z-ai/glm-5.2`
- `console-z-ai/glm-5.3`
- `console-z-ai/glm-5.3-flash`
- `console-z-ai/glm-5.3-flashx`
- `console-z-ai/glm-5.3-flashx-legal`
- `console-z-ai/glm-5v-turbo`
