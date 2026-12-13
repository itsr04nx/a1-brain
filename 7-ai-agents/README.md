# AI Agents & Firm-Wide LLM Documentation

This directory documents the firm-wide AI agent infrastructure, free-tier/included LLM providers, CLI harnesses, and operating instructions on `a1` (`a1-agent`).

## Internal Documentation API

All AI agents (host, Docker containers, Paperclip agents, and Selkies workspaces) can browse, read, and search firm-wide documentation at:

- **Base URL (Internal Nginx):** `http://internal/api/docs` (also `http://172.30.0.4:8080/api/docs` from Docker networks)
- **List directory:** `GET http://internal/api/docs` or `GET http://internal/api/docs?path=7-ai-agents`
- **Full directory tree:** `GET http://internal/api/docs/tree`
- **Read a file (raw Markdown):** `GET http://internal/api/docs/read?path=7-ai-agents/free-models-and-providers.md`
- **Read a file (JSON):** `GET http://internal/api/docs/read?path=7-ai-agents/free-models-and-providers.md&format=json`
- **Search docs:** `GET http://internal/api/docs/search?q=cloudflare`

## Files in This Section

- `free-models-and-providers.md` — Complete catalog of all 103 free / included-tier models across 6 providers in OpenCode Console, plus recommended models by use case.
- `agent-instructions.md` — Firm-wide operating rules, tool/CLI conventions, cost-control guidelines, and compute constraints.
- `../Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md` — Firm AI Gateway (`https://ai.rohan.run.place/`), virtual routing tiers (`firm/auto`, `firm/coding`, `firm/fast`, `firm/reasoning`, `firm/vision`), and Paperclip integration.
- [Firm AI Gateway API & Agent Usage Guide](./ai-gateway-usage-and-api-guide.md) — Endpoint URLs, virtual keys, tier routing, `curl`/Python examples, and audit headers.
- [Agent API Access & SSO Gateway](./agent-api-access-and-sso-gateway.md) — Internal Docs API & gateway authentication details.
