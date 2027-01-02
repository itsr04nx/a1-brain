# Firm AI Gateway & Internal/External Service Framework

> **Service URL (Firm-Wide):** <https://ai.rohan.run.place/>  
> **Internal Short-Name:** `https://ai/` (`browser-gateway` DNS & gotos)  
> **Public OpenAI Base URL:** `https://ai.rohan.run.place/v1` (virtual Bearer key auth + native `web_search`)  
> **Modular Service Runbook:** [../6-services/ai-gateway/README.md](../6-services/ai-gateway/README.md) · [../7-ai-agents/web-search-and-fetch-api.md](../7-ai-agents/web-search-and-fetch-api.md)  
> **Internal Mesh API:** `http://100.100.224.19:4000/v1` (Tailscale `micro-1`)  
> **In-API Quickstart:** `GET https://ai.rohan.run.place/v1` or `GET https://ai.rohan.run.place/api/guide`  
> **Host:** `micro-1` (`100.100.224.19`, `x86_64`, container `ai-gateway`, `256m` RAM limit, `15m x 3` log cap)  
> **UI System:** RunUI (<https://ui.rohan.run.place/>)

---

## 1. Framework for Hosting Internal & External Services

To keep `a1` (`2 vCPU Neoverse-N1`, `11 GiB RAM`) dedicated to stateful core services (`authelia`, `lldap`, `mailserver`, `paperclip`, and Selkies `ff-*` desktops), lightweight or stateless services are distributed across `micro-1` (`100.100.224.19`, `x86_64`) and `micro-2` (`100.107.161.3`, `x86_64`) over Tailscale:

| Service | Host | Internal Upstream / Path | Firm / Public URL | Auth Layer |
| :--- | :--- | :--- | :--- | :--- |
| **Firm AI Gateway** | `micro-1` | `100.100.224.19:4000` | `https://ai.rohan.run.place/` | Authelia 2FA (`/` UI) + Virtual Bearer Keys (`/v1/*`) + Public `/health`, `/v1`, `/api/guide`, `/favicon.*` |
| **Mailpit** | `micro-1` | `100.100.224.19:8025` / `:1025` | `https://mailpit.rohan.run.place/` | Authelia (`admins`, `mailpit`) |
| **Koel Music** | `micro-2` | `100.107.161.3:8000` | `https://koel.rohan.run.place/` | Authelia 1FA (`koel`, `apps-all`) |
| **Frozen AI Audit Vault** | `micro-2` | `/home/ubuntu/Frozen-Archives/ai-gateway/` | Managed via `https://jobs.rohan.run.place/` | Tailscale SSH + read-only `chmod 444` `.tar.zst` |

### Standard Exposure Pattern
1. **TLS Termination (`authelia-nginx` on `a1`):** Terminates `*.rohan.run.place` (`rohan-wildcard.crt`) and proxies to worker nodes over Tailscale.
2. **SSO & Selkies Auto-Auth:** Human UI routes (`/`) use `auth_request /internal/authelia/authz` (`browser-gateway:8080` -> Selkies IP auto-auth, client cert mTLS, or Authelia).
3. **Headless API & Static Assets:** `/v1/*`, `/v1`, `/api/guide`, `/health`, `/favicon.ico`, and `/favicon.svg` bypass browser cookies at nginx; `/v1/*` authenticates via per-caller `sk-firm-...` Bearer tokens inside `ai-gateway`.
4. **In-House DNS & Portal:** Registered in `PUBLIC_HOSTS`, `DEFAULT_SHORT_NAMES`, and `DEFAULT_GOTOS` in `/home/ubuntu/Workspace/browser/gateway/gateway/config.py`, and listed in `/home/ubuntu/Workspace/authelia/nginx/portal/portal.js`.

---

## 2. LLDAP Permissions & Authelia Access Control

- **LLDAP Group:** `ai` (`group_id = 36`; initial members: `admin`, `rohan`, `jatin`, `svc-paperclip`).
- **Authelia Rule (`/home/ubuntu/Workspace/authelia/config/configuration.yml`):**
  - `ai.rohan.run.place` requires `two_factor` for `group:admins`, `group:ai`, `group:ai-dev-core`, `group:service-accounts`, `group:agents`, and `group:apps-all`.

---

## 3. Free-Tier Routing, Paid Guardrails & Upstream Compatibility

### Virtual Pools & Wallet Safeguards
- **Free Auto-Failover Tiers (`is_free = 1` strictly enforced in `pick_candidates()`):**
  - `firm/auto`: Balanced general default
  - `firm/fast`: Low-latency chat & heartbeats
  - `firm/coding`: Code generation & tool calling
  - `firm/reasoning`: Deep reasoning & planning
  - `firm/vision`: Multimodal & image tasks
- **Paid / Explicit Tier (`firm/paid`, `enabled = 0` by default):**
  - Displays all connected paid/trial OpenCode Console providers (`console-google`, `console-deepseek`, `console-cerebras`, `console-ollama-cloud-1`, `console-ollama-cloud-2-its-r04nx`) plus paid models from mixed providers (`console-openrouter` non-`:free`, `console-z-ai` flagship/`*flashx*`, `opencode` non-free) with `$in/$out` USD per 1M token pricing from `models-dev:v2:catalog`.
  - Free `firm/*` auto-routing **never** selects `is_free = 0` routes even if a mixed/paid provider is toggled on for direct `provider/model` use.

### Failover, Quota Protection & Model Curation
- **Zero Background Credit Drain:** `PROBE_INTERVAL_SEC = 0` (`_probe_task = None`) disables automatic 15-minute `/chat/completions` health probes so idle time consumes **zero** daily free RPD/Neurons from in-gateway probes. Manual **Probe All** / **Probe Now** buttons remain available in the UI. Note: since commit `c8c86d0`, `firm-ai-gateway-guard` runs one real `firm/fast` synthetic completion every 15 minutes (external guard, not `PROBE_INTERVAL_SEC`), which consumes a small free-tier allowance; see [../6-services/incident-ai-gateway-console-401-2027-01-02.md](../6-services/incident-ai-gateway-console-401-2027-01-02.md).
- **Model Filtering (`/usr/local/bin/ai-gateway-sync.sh`):**
  - Keeps only strong Nemotron variants (`*ultra*`, `*super*`, `*lightning*`); disables `*nano*` and `*super-vl*`.
  - Excludes non-chat guard/classifier models (`*prompt-guard*`, `*safeguard*`), incompatible free-tier SKUs (`@cf/deepseek-ai/deepseek-v4.1-flash-1017`, `@cf/thinkingmachines/inkling-2-small`, `@cf/meta/llama-3.2-11b-vision-instruct`, `@cf/cloudflare/clairic-flash`, `glm-5.3-flash`, `glm-4.6v-flashx`), and classifies Z.AI `*-flashx*` as paid rather than free.
  - Note: OpenCode Zen (`opencode`) built-in `*-free` models return `429 FreeUsageLimitError` outside official OpenCode CLI sessions (`enabled = 0` in gateway).
- **Compatibility Middleware (`app/main.py`):**
  - **Groq Token Cap Clamp:** Clamps `max_tokens` / `max_completion_tokens` to `<= 16384` on `console-groq` (and auto-retries at `<= 8192` on `400` token-cap errors). Does not place healthy models into cooldown on `400` validation errors.
  - **Cloudflare SSE Stream Sanitizer:** `_sanitize_sse_line()` normalizes Cloudflare Workers AI's `"delta": {"content": 0}` on usage chunks into valid JSON strings so `@ai-sdk/openai-compatible` (used by Paperclip and OpenCode v2) streams cleanly.
- **Failover Cooldowns:** `429` (`30s` on Z.AI concurrency, `60s–600s` exponential elsewhere), `402` (`1800s`), `404`/`410` (`3600s`), `401`/`403` triggers whole-console failure-domain circuit-breaker pause (`30 min`, rescue rows sort last; see commit `f878b23`), `5xx` (`30s–300s`).

---

## 4. Dynamic Sync, Model Audit, Favicons & Frozen Archive

- **Dynamic Sync (`/usr/local/bin/ai-gateway-sync.sh`, triggered by `opencode-cred-sync.timer` every 10m):**
  1. Pushes fresh OpenCode Console OAuth `access` token & `orgID` to `/internal/sync-auth`.
  2. Syncs all 10 Console providers (`680+` models, free + paid + pricing) via `opencode debug config` + `models-dev:v2:catalog` -> `/internal/sync-catalog`.
  3. Syncs all Paperclip agents + LLDAP `ai`/`ai-dev-core`/`admins` users via `/internal/sync-identities` (deduplicated by `(owner, role)` to prevent stale duplicates).
- **Per-Request Audit & Export:**
  - Every `/v1/chat/completions` request generates `request_id` (`req-...`), records `client_ip`, `is_stream`, `attempt_index`, `fallback_count`, latency, and token usage (`request_logs`), and returns `X-Firm-Request-Id`, `X-Firm-Provider`, `X-Firm-Model`, and `X-Firm-Fallbacks` headers.
  - Query via `GET /api/audit?hours=24&include_probes=0` or download `format=csv`.
- **RunUI Portal (`https://ai.rohan.run.place/`):**
  - Light RunUI fluid layout (`max-width: none`) with pagination (`RunUI.paginate` / `RunUI.renderPagination`), multi-criteria filters (billing Free/Paid, provider, status, tier), clickable model cards + More Info modal, **Model Audit & Logs** distribution table + trail + CSV export, **Virtual Keys & API Quickstart**, and same-origin `/api/favicon` proxy + `/favicon.ico`/`/favicon.svg`.
- **Automated Cold Log Compression & Freeze (`https://jobs.rohan.run.place/`):**
  - Controlled by `homelab-ai-gateway-log-archive.timer` (weekly Sunday `03:30 UTC`) running `/usr/local/bin/ai-gateway-log-archive.sh` (config `/etc/default/ai-gateway-archive`).
  - Exports logs older than `HOT_RETENTION_DAYS=30` (`events.csv`, `events.jsonl`, `summary.json`, container log tail) via `/internal/archive-export`, compresses with `zstd -T0 -19` (`tar.zst` + `.sha256`), ships to `micro-2:/home/ubuntu/Frozen-Archives/ai-gateway/` (`chmod 444` read-only), verifies remote SHA-256, and only then prunes + `VACUUM`s via `/internal/archive-prune`.

---

## 5. Paperclip & OpenCode Integration

- **`opencode-paperclip` (`/usr/local/bin/opencode-paperclip` on `a1`):** Ensures Paperclip-synced `xdgConfig` sandboxes always carry OpenCode v2 `providers.firm-gateway` (`package: aisdk:@ai-sdk/openai-compatible`, `baseURL: http://100.100.224.19:4000/v1`, `apiKey: {env:FIRM_AI_KEY}`).
- **Source configs updated:** `/home/ubuntu/Workspace/paperclip/data/.config/opencode/opencode.json`, `data/.config/opencode-v2/opencode/opencode.json`, `/home/paperclip/.config/opencode/opencode.json`, host user `opencode.json` files, and `ff-rohan` `/config/.config/opencode/opencode.json` (`user-rohan` virtual key).
- **Paperclip Agents & Keys:**
  - `Elizabeth Sinclair` (CEO, `pc-ceo`): `firm-gateway/firm/reasoning`
  - `George` (Software Engineer, `pc-george`): `firm-gateway/firm/coding`
  - `Jennifer Walters` (Head of People, `pc-hr`): `firm-gateway/firm/fast`
  - `Michael O'Connor` (IT Administrator, `pc-michael`): `firm-gateway/firm/fast`

---

## 6. Monitoring & Email Alerts

- **Uptime Kuma Monitor ID `37`:** `Firm AI Gateway` (`http://100.100.224.19:4000/health`, 60s interval; queries local SQLite only — `0` LLM credits spent).
- **Status Page Group:** Group `3` (`Development & Workspaces`) on <https://status.rohan.run.place/>.
- **Alert Channel:** Linked to `Homelab Email Alerts` (`monitor_notification` ID `1`).

---

## 7. Known Optimization Opportunities (Observed from Multi-Agent Audit)

Real multi-agent runs (`3.34M` tokens across 1h) surfaced three follow-up tunings when ready:
1. Strip `reasoning_content` from assistant history messages when forwarding to `console-groq` (prevents multi-turn `400` rejections).
2. Remove or normalize message content for non-chat/strict-string models (`perplexity/pplx-decider-flash-v1.3:free`, `@cf/cloudflare/clef-flash`, and Cloudflare `@cf/openai/gpt-oss-*` / `@cf/aisingapore/gemma-sea-lion-v4-27b-it`).
3. Purge any legacy pre-filter `console-z-ai/*flashx*` rows still sitting in free `firm/*` tiers in `gateway.db`.
