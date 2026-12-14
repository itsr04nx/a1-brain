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

### Shared knowledge (read before acting)

- [`domain-knowledge/README.md`](domain-knowledge/README.md) — index of the shared brain: topology, dependency order, failure signatures, change safety, config history.
  - [`architecture-and-topology.md`](domain-knowledge/architecture-and-topology.md) — hosts, Docker networks, pinned container IPs, ingress path, where config lives.
  - [`dependency-order.md`](domain-knowledge/dependency-order.md) — start/recover order and blast radius of each service.
  - [`failure-signatures.md`](domain-knowledge/failure-signatures.md) — "this error → this cause → this safe fix".
  - [`change-safety.md`](domain-knowledge/change-safety.md) — the change-control ritual and hard stops.
  - [`history-and-tools.md`](domain-knowledge/history-and-tools.md) — `firm-config-history`, `firm-docs`, `firm-journal-archive`, `firm-agent-supervisor`.
- [`incident-response/README.md`](incident-response/README.md) — modular incident playbook: pipeline, authority matrix, human notification, incident records, lessons learned.
- [`docs-authoring/README.md`](docs-authoring/README.md) — how to write, structure, lint and commit firm documentation (style guide, templates, git workflow).
- [`skills/firm-docs/SKILL.md`](skills/firm-docs/SKILL.md) — the `firm-docs` skill definition registered for agents.

### Reference

- `free-models-and-providers.md` — Complete catalog of all 103 free / included-tier models across 6 providers in OpenCode Console, plus recommended models by use case.
- `agent-instructions.md` — Firm-wide operating rules, Docs API endpoints, `firm-mail` standard, tool/CLI conventions, and 3-node compute guardrails.
- `../email-and-smtp-guide.md` — Standard corporate email sending (`firm-mail`), active agent addresses/aliases, Mailpit, and SMTP troubleshooting.
- `../0-overview/homelab-overview.md` — Multi-node (`a1`, `micro-1`, `micro-2`) compute, IP, and network topology map.
- `../Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md` — Firm AI Gateway (`https://ai.rohan.run.place/`), virtual routing tiers (`firm/auto`, `firm/coding`, `firm/fast`, `firm/reasoning`, `firm/vision`), and Paperclip integration.
- [Firm AI Gateway API & Agent Usage Guide](./ai-gateway-usage-and-api-guide.md) — Endpoint URLs, virtual keys, tier routing, `curl`/Python examples, and audit headers.
- [Agent API Access & SSO Gateway](./agent-api-access-and-sso-gateway.md) — Internal Docs API & gateway authentication details.
- [Internal Web Search & Fetch API](./web-search-and-fetch-api.md) — Keyless firm-wide web search (`http://internal/api/search`, `firm-search`) & URL Markdown fetch (`http://internal/api/fetch`, `firm-fetch`) backed by DeepSeek Search.
