# Firm AI Gateway & Web Search — Index

> **Owner:** IT Operations · **Last reviewed:** 2027-01-02  
> **Endpoint:** `https://ai.rohan.run.place/v1` (external) · `http://100.100.224.19:4000/v1` (Tailscale)

OpenAI-compatible firm-wide LLM router on `micro-1` (`100.100.224.19:4000`) with
automatic free-tier failover across OpenCode Console providers plus direct Free.ai
self-hosted models, per-caller audit logging, and native `web_search` /
`web_fetch` powered by the free Parallel Search MCP (`https://search.parallel.ai/mcp`).

| Topic | File | Covers |
|---|---|---|
| Architecture & ingress | [architecture.md](architecture.md) | `micro-1` container, `a1` nginx `/v1` proxy, auth modes, sync & archival |
| OpenAI API & `web_search` | [openai-api-and-tools.md](openai-api-and-tools.md) | `/v1/chat/completions`, `/v1/responses`, tiers, tool loop, multimodal handling |
| Parallel Search MCP | [web-search-mcp.md](web-search-mcp.md) | MCP session lifecycle, REST `/v1/tools/*`, cache, rate limits, consumers |
| Troubleshooting | [troubleshooting.md](troubleshooting.md) | `502`/`401`/`413`/`429` signatures, cooldowns, live verification |

## Related Documentation

- Agent API quickstart & SDK examples: [../../7-ai-agents/ai-gateway-usage-and-api-guide.md](../../7-ai-agents/ai-gateway-usage-and-api-guide.md)
- Zero-key internal search CLI & endpoints: [../../7-ai-agents/web-search-and-fetch-api.md](../../7-ai-agents/web-search-and-fetch-api.md)
- Free-tier model catalog: [../../7-ai-agents/free-models-and-providers.md](../../7-ai-agents/free-models-and-providers.md)
- Framework & deployment overview: [../../Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md](../../Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md)
- Cluster topology & service map: [../services-map.md](../services-map.md) · [../../7-ai-agents/domain-knowledge/architecture-and-topology.md](../../7-ai-agents/domain-knowledge/architecture-and-topology.md)

```bash
curl -fsS https://ai.rohan.run.place/health
curl -fsS http://100.100.224.19:4000/v1 | head -c 400
```
