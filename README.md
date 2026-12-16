# Homelab Knowledge Base, System Memory & Infrastructure Archive

Welcome to the central memory, operations, and infrastructure repository for server **`a1`** (`rohan.run.place`).

---

## 📁 Repository Index

### 1. 🚀 Production Infrastructure & Disaster Recovery
- **[`/Infra`](Infra/)**: Complete infrastructure definitions, configurations, SSL certificates, database snapshots, and automated restoration scripts.
  - **[`Infra/README.md`](Infra/README.md)**: Master infrastructure overview and quickstart.
  - **[`Infra/DISASTER_RECOVERY.md`](Infra/DISASTER_RECOVERY.md)**: Automated & manual step-by-step recovery runbook.
  - **[`Infra/ARCHITECTURE.md`](Infra/ARCHITECTURE.md)**: Architectural diagrams, network flow, and service boundaries.
  - **[`Infra/CREDENTIALS_AND_SECRETS_MAP.md`](Infra/CREDENTIALS_AND_SECRETS_MAP.md)**: Passwords, tokens, keys, and endpoint port mapping.
  - **[`Infra/docker-compose.yml`](Infra/docker-compose.yml)**: The production 7-service stack definition.
  - **[`Infra/scripts/restore.sh`](Infra/scripts/restore.sh)**: Executable one-command disaster recovery engine.

### 2. 📖 Guides & Knowledge Base
- **[`incidents.md`](incidents.md)** & **[`incidents/`](incidents/)**: Incident Index linking individual incident runbooks & RCA files (`incidents/INC-YYYY-MM-DD-NN.md`).
- **[`email-and-smtp-guide.md`](email-and-smtp-guide.md)**: End-to-end email architecture, Thunderbird setup, and app SMTP integration.
- **[`user-management-and-onboarding.md`](user-management-and-onboarding.md)**: LLDAP user directory provisioning, SSO group matrix, and verification.
- **[`0-overview/homelab-overview.md`](0-overview/homelab-overview.md)**: Server specs, IPs, domain architecture, and core stack summary.
- **[`1-docker/docker-services.md`](1-docker/docker-services.md)**: Container inventory, volumes, environment flags, and restart policies.
- **[`2-domains/domains-configuration.md`](2-domains/domains-configuration.md)**: Let's Encrypt SAN certs, subdomain list, and DNS Exit bindings.
- **[`3-authelia/authelia-configuration.md`](3-authelia/authelia-configuration.md)**: Authentication backend, session cookies, and access control policies.
- **[`4-nginx/nginx-configuration.md`](4-nginx/nginx-configuration.md)**: Reverse proxy routing, auth_request subrequests, and client mTLS.
- **[`5-dns/dns-management.md`](5-dns/dns-management.md)**: Dynamic DNS update workflow and DNSExit API reference.
- **[`6-services/`](6-services/README.md)**: Modular service runbooks ([`ai-gateway/`](6-services/ai-gateway/README.md), [`authelia/`](6-services/authelia/README.md), [`mail/`](6-services/mail/README.md), [`monitoring/`](6-services/monitoring/README.md)) and quick inventory [`services-map.md`](6-services/services-map.md).
- **[`7-ai-agents/`](7-ai-agents/README.md)**: AI agent instructions, Firm AI Gateway usage & OpenAI `web_search` quickstart ([`ai-gateway-usage-and-api-guide.md`](7-ai-agents/ai-gateway-usage-and-api-guide.md)), Console provider policy ([`free-models-and-providers.md`](7-ai-agents/free-models-and-providers.md)), and Parallel Search MCP Web Search & Fetch ([`web-search-and-fetch-api.md`](7-ai-agents/web-search-and-fetch-api.md)).
  - **[`7-ai-agents/domain-knowledge/`](7-ai-agents/domain-knowledge/README.md)**: Shared topology, dependency order, failure signatures and change-safety rules for every agent.
  - **[`7-ai-agents/incident-response/`](7-ai-agents/incident-response/README.md)**: Modular incident playbook (pipeline, authority matrix, notifications, records, lessons learned).
  - **[`7-ai-agents/docs-authoring/`](7-ai-agents/docs-authoring/README.md)**: How this documentation is written, structured and committed (`firm-docs`, agent attribution, templates).
- **[`Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md`](Infra/AI_GATEWAY_AND_SERVICE_FRAMEWORK.md)**: Firm AI Gateway (`ai.rohan.run.place`), multi-node service placement (`micro-1`/`micro-2`), Paperclip orchestration, RBAC, and frozen audit archiving.

---

## ✍️ Documentation Workflow (Modular Docs + Agent Attribution)

The tree is modular: one topic per file, a `README.md` index per folder, and deeper
folders for components (`6-services/authelia/`, `6-services/mail/`,
`6-services/monitoring/`, `7-ai-agents/domain-knowledge/`,
`7-ai-agents/incident-response/`). Rules and templates:
[`7-ai-agents/docs-authoring/README.md`](7-ai-agents/docs-authoring/README.md).

Agents commit docs as themselves with `firm-docs` (identity + run/task trailers, lock
against concurrent commits):

```bash
firm-docs new 6-services/authelia/redis-session-store.md --title "Redis session store"
firm-docs check
firm-docs commit -m "document redis bind failure" --agent it-admin-agent
firm-docs log -n 10 --path 6-services/authelia
```

Config files (compose, nginx, Authelia, systemd, host scripts) are versioned separately
with redacted secrets by `firm-config-snapshot` every 10 minutes in
`/var/lib/firm-config-history` — inspect with `firm-config-history log|diff|search`.

---

## ⚡ Quick Disaster Recovery Command

```bash
cd ~/Memory/Infra/scripts && ./restore.sh
```
