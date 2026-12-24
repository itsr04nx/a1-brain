# Firm-Wide AI Agent Instructions

## 1. Documentation First (Internal Docs API)
- Before guessing server paths, IPs, cluster nodes, DNS, RBAC, mail settings, or service configs, query the internal **Firm Documentation API** (backed by `/home/ubuntu/Memory`):
  - **Host & LAN / Selkies workspaces:** `http://internal/api/docs`
  - **Inside Docker containers on `browser-net`:** `http://172.30.0.4:8080/api/docs`
- **Available Endpoints:**
  - `GET /api/docs` or `GET /api/docs?path=7-ai-agents` — list directory contents
  - `GET /api/docs/tree` — recursive index of every documentation file
  - `GET /api/docs/read?path=<relative_path>` — read Markdown raw (`&format=json` for JSON)
  - `GET /api/docs/search?q=<query>` — full-text search across all docs
- Quickshell fallback snippet (works on both host & Docker):
  ```bash
  curl -fsS "http://internal/api/docs/search?q=mail" || curl -fsS "http://172.30.0.4:8080/api/docs/search?q=mail"
  ```
- **Key Docs Every Agent Should Know:**
  - `7-ai-agents/domain-knowledge/README.md` — **start here**: topology, dependency order, failure signatures, change safety, config history
  - `7-ai-agents/incident-response/README.md` — modular incident playbook (pipeline, authority, notification, records, lessons)
  - `0-overview/homelab-overview.md` & `6-services/services-map.md` — 3-node cluster (`a1`, `micro-1`, `micro-2`) compute, IPs, Tailscale/VCN/Docker bridges, and connection map
  - `6-services/README.md` — per-component runbooks: `authelia/`, `mail/`, `monitoring/`
  - `7-ai-agents/ai-gateway-usage-and-api-guide.md` — Firm AI Gateway endpoints, virtual keys & routing pools
  - `7-ai-agents/free-models-and-providers.md` — Free-tier models & provider status
  - `email-and-smtp-guide.md` — Corporate `@rohan.run.place` mail, Mailpit, and `firm-mail` standard

## 2. Standard Corporate Email Sending (`firm-mail`)
- **Always use `/usr/local/bin/firm-mail`** for sending or reading corporate `@rohan.run.place` emails — it works consistently across **both** Paperclip agents and host CLI / OpenCode sessions (`admin`, `rohan`, `ubuntu`).
- **Send an email (Host OpenCode & Paperclip Agents):**
  ```bash
  firm-mail whoami
  firm-mail send     --to it-admin-agent@rohan.run.place     --subject "Subject line"     --body "Message body"     --attach /path/to/report.md
  ```
- **Read & reply in-thread (Paperclip Agents via `paperclip` group):**
  ```bash
  firm-mail inbox --unread --limit 20
  firm-mail read <uid>
  firm-mail reply <uid> --body "Verified and resolved." [--attach /path/to/artifact]
  ```
- **Active Agent Mailboxes (`@rohan.run.place`):**
  - `ceo@rohan.run.place` — Elizabeth Sinclair (CEO)
  - `hr@rohan.run.place` — Jennifer Walters (Head of People)
  - `george@rohan.run.place` — George (Software Engineer)
  - `it@rohan.run.place` — Michael O'Connor (IT Administrator; alias: `it-agent@rohan.run.place`)
  - `it-lead@rohan.run.place` — Priya Raghavan (Senior IT Operations Lead — incident oversight; does not remediate)
  - `it-admin-agent@rohan.run.place` — IT Admin Agent (Security & Hardening)
  - `it-operations-agent@rohan.run.place` — IT Operations Agent (DevOps)
  - `infra-maintenance-agent@rohan.run.place` — Infra Maintenance Agent (Patching & Maintenance)
  - `user-onboarding-agent@rohan.run.place` — User Onboarding Agent (Accounts & Onboarding)
- **Professional Tone & Format:** Start with a salutation (`Hi <Name>,`), summarize outcome first, format details cleanly with Markdown headings & bullets (`firm-mail` auto-renders `multipart/alternative` corporate HTML + signature), never paste raw JSON dumps, and close politely.
- **Control Plane:** Multi-node DBA console runs at `https://db.rohan.run.place/` (`homelab-db-explorer.service` on `:17174`, LLDAP `admins`/`dba`).
- **DEPRECATED / DO NOT USE:**
  - **NEVER** use `/usr/bin/mailmail3` or `twisted.mail.scripts.mailmail` — it ignores `-s`/file paths, fails TLS on port `25`, and silently exits `0` without delivering mail.
  - **NEVER** read stale legacy Paperclip folders under `/home/rohan/.paperclip/`; live Paperclip runs from `/home/ubuntu/Workspace/paperclip/` (`http://172.30.0.7:3100`).

## 3. Model Selection, AI Gateway & Cost Policy
- **Route via Firm AI Gateway (`https://ai.rohan.run.place/v1` / `http://100.100.224.19:4000/v1`)** so errors and rate limits automatically fail over across free providers (full guide: [ai-gateway-usage-and-api-guide.md](ai-gateway-usage-and-api-guide.md), runbook: [../6-services/ai-gateway/README.md](../6-services/ai-gateway/README.md), live JSON ref: `GET http://100.100.224.19:4000/api/guide`):
  - **Coding:** `firm-gateway/firm/coding`
  - **Fast / Triage / Heartbeats:** `firm-gateway/firm/fast`
  - **Reasoning / Architecture:** `firm-gateway/firm/reasoning`
  - **Vision / Multimodal:** `firm-gateway/firm/vision`
  - **Balanced Default:** `firm-gateway/firm/auto`
- Every `firm/*` tier strictly uses `$0` free-tier routes (`is_free=1`) across Groq, OpenRouter `:free`, Cloudflare Workers AI, and Z.AI Flash.
- Paid / credit-backed providers (`console-google/*`, `console-deepseek/*`, `console-cerebras/*`, `console-ollama-cloud-*`, paid `console-openrouter/*`) are disabled by default and reserved for explicit opt-in use only.

## 4. Cloudflare Tooling
- When interacting with Cloudflare, use the `cf` CLI (`/home/ubuntu/.local/node/bin/cf`) unless the project has a Wrangler configuration file (`wrangler.toml` / `wrangler.jsonc`).
- In OpenCode, the `cloudflare` MCP server (`https://mcp.cloudflare.com/mcp`) is also available and authenticated.

## 5. Available Harnesses on `a1` (`linux-arm64`)
- `opencode` (`/opt/opencode/bin/opencode` / `/usr/local/bin/opencode`, service on `:4096`)
- `agy` (`/home/ubuntu/.local/bin/agy`)
- `claude` (`/home/ubuntu/.local/bin/claude`)
- `droid` (`/home/ubuntu/.local/bin/droid`)
- `codex` (`/home/ubuntu/.local/node/bin/codex`)
- `gemini` (`/home/ubuntu/.local/bin/gemini`)
- `pi` (`/home/ubuntu/.local/bin/pi`)
- `node` / `npm` / `npx` v22.14.0 (`/home/ubuntu/.local/node/bin`)

## 6. Authentication & Identity
- If a CLI OAuth login redirects to `http://127.0.0.1:<port>/callback?...`, paste the redirect URL into the **OAuth Callback Forwarder** on `http://internal/` (`POST /api/oauth-callback`).
- Corporate mail accounts and service identities live in LLDAP (`user.rohan.run.place`) under `@rohan.run.place`.

## 7. Compute & Storage Guardrails (3-Node Cluster)
- **`a1` (`100.72.142.64` / `10.0.0.105`):** 2 vCPUs (`Neoverse-N1`, `aarch64`), 11 GiB RAM, 96 GB disk. Avoid heavy local builds (e.g., Electron/Chromium or local LLM inference) on `a1`.
- **`micro-1` (`100.100.224.19` / `10.0.0.230`):** 2 vCPUs (`x86_64`), 951 MiB RAM, 48 GB disk — hosts **Firm AI Gateway** (`:4000`) and **Mailpit** (`:1025/:8025`).
- **`micro-2` (`100.107.161.3` / `10.0.0.203`):** 2 vCPUs (`x86_64`), 951 MiB RAM, 48 GB disk — hosts **Koel** (`:8000`) and **Frozen Audit Archives** (`/home/ubuntu/Frozen-Archives/ai-gateway/`).
- OpenHands is decommissioned (`503` maintenance); use Paperclip (`https://paperclip.rohan.run.place`) or OpenCode (`https://opencode.rohan.run.place`).

## 8. Incident Emails & Monitoring Alerts (`firm-incident-mail`)
- Uptime Kuma + Netdata alerts are delivered to `homelab-alert-ingest` (`http://172.30.0.1:17175`), which opens a Paperclip `[ALERT]` task for the **IT Admin Agent**.
- Human administrators are notified through the distribution alias **`it-alerts@rohan.run.place`**.
- Use **`/usr/local/bin/firm-incident-mail <eta|update|escalation|resolved>`** for every ETA, status, escalation and resolution email — it renders the corporate HTML template (`firm_incident_template.py`), writes the Sent copy and the threading record:
  ```bash
  firm-incident-mail eta --incident ROH-142 --title "Authelia SSO unavailable" \
    --severity SEV-1 --detected "2026-12-13 10:42 UTC" --eta "11:15 UTC" \
    --summary "..." --impact "..." --action "10:44 UTC — ..." \
    --issue-url "https://paperclip.rohan.run.place/issues/ROH-142"
  ```
  Add `--preview /tmp/mail.html --dry-run` to inspect without sending.
- Full pipeline, authority matrix and hard stops: `7-ai-agents/alerting-and-incident-response.md` and the modular `7-ai-agents/incident-response/` folder.
- **4xx is not an outage.** `401`/`403`/`302` from `https://auth.rohan.run.place/` is a normal login challenge — never treat it as a stale upstream and never restart nginx because of it.
- **One incident = one issue, one thread, one record.** Re-fires comment on the existing issue; the mail ledger suppresses repeat ETA/resolution mails (`suppressed: …` exits 0 = success).

## 9. Change Control, Config History & Evidence

**Config history (local-only git mirror of config, secrets redacted):**

```bash
firm-config-history log                        # recent snapshots (every 10 min)
firm-config-history log authelia/docker-compose.yml
firm-config-history diff HEAD~1
firm-config-history search "--bind 127.0.0.1"  # when did this appear?
firm-config-history status                     # uncommitted drift
sudo firm-config-snapshot                      # record now, before/after a change
```

**Before any config change:**

1. `sudo firm-config-snapshot` and copy the file (`<file>.bak.$(date -u +%Y%m%dT%H%M%SZ)`).
2. Make the smallest edit; validate (`docker compose config --quiet`, `nginx -t`).
3. Apply to **one service** (`docker compose up -d <service>`), never the whole project.
4. Verify with two independent signals, then snapshot again.
5. If it fails, **revert from the backup before escalating**.

**Hard rules:** never `docker compose up/restart/down` on the whole project during an
incident; never `docker run` a replacement; never point a peer at `127.0.0.1`; never
vacuum journald — archive first with
`firm-journal-archive --label INC-… --since "…" --until "…"`.

**JWTs/secrets/LDAP data/mail account files are human-only.** Everything else follows the
ritual above (full detail: `7-ai-agents/domain-knowledge/change-safety.md`).

**Commit infra edits with your actor identity — do not leave them for Drift Watch:**

```bash
firm-change commit authelia-nginx -m "what changed and why" --actor <your-agent-slug>
firm-change log authelia-nginx
```

`firm-change` records `Actor`, `Actor-Slug`, `Source`, and (in OpenCode) the
`OpenCode-Session` trailer. The 15-minute Drift Watch timer is a preservation
fallback only: it cannot see who edited a file, so it now commits as
`Unattributed Change` with `Attribution: unverified` and `Detected-By: Drift
Watch`. Never rely on a drift-snapshot commit for attribution; commit directly
from the session that made the edit.

## 10. Documentation Authoring (`firm-docs`)

The docs tree is modular — one topic per file, a `README.md` per folder. Read
`7-ai-agents/docs-authoring/README.md` before writing, and commit as yourself:

```bash
firm-docs new 6-services/authelia/redis-session-store.md --title "Redis session store"
firm-docs check
firm-docs commit -m "document redis bind failure" --agent it-admin-agent
firm-docs log -n 10 --path 6-services/authelia
```

`firm-docs` sets `Agent:`, `Agent-Slug:`, `Authored-At:` and (inside Paperclip or
OpenCode) `Run-Id:` / `Task-Id:` / `OpenCode-Session:` trailers, so any doc change is
traceable to the exact agent run. Never duplicate a whole document — link to it.
Record incidents with `firm-docs commit -m "record INC-…"`.

## 11. Agent Supervision & Loop Prevention

`firm-agent-supervisor` reviews the last N hours for loops, duplicated work, repeat
mails and stalled issues:

```bash
firm-agent-supervisor --hours 12          # report
firm-agent-supervisor --json              # machine-readable
```

The **IT Ops Lead** oversight agent runs it on heartbeat and may post one corrective
comment per issue. Responders: read it, do not run `--notify` against yourself, and do
not treat an oversight comment as a new incident. **If a run would repeat work already
recorded, stop and comment the new evidence instead of re-running.** One run should
leave an issue in a named state (investigating / blocked+ask / fixed+verified / closed).

## 12. Web Search & Web Fetch (Parallel Search MCP, Free Firm-Wide)
- Do **not** ask for search API keys or scrape sites blindly with `curl`. Use the gateway's zero-key search/fetch endpoints backed by **Parallel Search MCP** (primary `$0`) with automatic **DeepSeek Tools** failover ([web-search-and-fetch-api.md](web-search-and-fetch-api.md), runbook: [../6-services/ai-gateway/web-search-mcp.md](../6-services/ai-gateway/web-search-mcp.md)):
  - **CLI (on `a1`):** `firm-search "query" [-n 5] [--content] [--json]` and `firm-fetch "https://..."`
  - **HTTP (Host/Selkies):** `http://internal/api/search?q=...` / `http://internal/api/fetch?url=...`
  - **HTTP (Docker `browser-net`):** `http://172.30.0.4:8080/api/search` / `http://172.30.0.4:8080/api/fetch`
  - **HTTP (Tailscale):** `http://100.100.224.19:4000/v1/tools/search` / `/v1/tools/fetch`
  - **Public OpenAI API (`ai.rohan.run.place/v1`):** pass `tools: [{"type": "web_search"}]` to `/v1/chat/completions` or `/v1/responses`, or call `/v1/tools/web_search` with a `sk-firm-*` Bearer token.
