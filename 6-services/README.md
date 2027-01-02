# Service Runbooks (Modular Index)

> **Owner:** IT Operations · **Last reviewed:** 2026-12-17

Each critical component has a folder with an index, architecture notes and a
troubleshooting page. The flat [services-map.md](services-map.md) remains as the quick inventory.

| Component | Index | What it covers |
|---|---|---|
| Firm AI Gateway & Web Search | [ai-gateway/README.md](ai-gateway/README.md) | `micro-1:4000`, `ai.rohan.run.place/v1`, OpenAI `web_search` tool, Parallel Search MCP |
| Authelia / ingress / SSO | [authelia/README.md](authelia/README.md) | nginx, Authelia, Redis sessions, LLDAP dependency |
| Mail | [mail/README.md](mail/README.md) | docker-mailserver, SnappyMail, firm-mail bridge, aliases |
| Monitoring | [monitoring/README.md](monitoring/README.md) | Uptime Kuma, Netdata, alert routing, severity |
| OpenCode Host & Mobile App | [opencode/README.md](opencode/README.md) | `opencode.service` on `a1`, `opencode-mobile.rohan.run.place`, password auth, Kuma monitor #44, opencode-cred-sync credential sync |
| Firm offsite backup | [offsite-backup.md](offsite-backup.md) | restic to Backblaze B2, daily 04:15 UTC + jitter, B2 daily caps + cap-aware deferral, Healthchecks dead-man ping (2026-12-31) |
| Firm stuck docker reaper | [incident-stuck-docker-stats-2027-01-02.md](incident-stuck-docker-stats-2027-01-02.md) | reaps stuck `docker stats|events|logs` clients >30 min, every 15 min timer (2027-01-02) |
| Firm AI gateway guard | [incident-ai-gateway-console-401-2027-01-02.md](incident-ai-gateway-console-401-2027-01-02.md) | synthetic `firm/fast` completion probe + cred-sync check every 15 min on a1, Brevo alert egress (2027-01-02) |
| Firm cred-sync failure | [incident-ai-gateway-console-401-2027-01-02.md](incident-ai-gateway-console-401-2027-01-02.md) | `firm-cred-sync-failure.service` oneshot, runs guard cred-check --sync-failed when opencode-cred-sync fails (2027-01-02) |
| External offload Phase 1 | [external-offload-phase1-rollback.md](external-offload-phase1-rollback.md) | Cloudflare Pages, Brevo, UptimeRobot, Healthchecks, B2/restic state + rollback runbook (2026-12-31) |
| External offload Phase 2 | [external-offload-phase2-plan.md](external-offload-phase2-plan.md) | Failover maintenance page, Actions/GHCR, Upstash audit/design (2026-12-31) |
| Selkies exclusion | [selkies-exclusion.md](selkies-exclusion.md) | no-selkies-workspace group for service/agent accounts (2026-12-30) |
| Firm docs RAG | [firm-docs-rag.md](firm-docs-rag.md) | Vectorized Memory search on micro-2, Tailscale-only API + CLI (2026-12-31) |
| OCI CLI & Tenancy Control | [oci/README.md](oci/README.md) | Native `oci` CLI on `a1`, Always Free limits, security posture, and operational guardrails |

Cross-cutting knowledge lives in
[7-ai-agents/domain-knowledge](../7-ai-agents/domain-knowledge/README.md) and
[7-ai-agents/README.md](../7-ai-agents/README.md).
| GHCR rollback | [ghcr-rollback.md](ghcr-rollback.md) | browser-gateway/ai-gateway GHCR SHA-tag rollback (2026-12-31) |
| Paperclip optimisation | [paperclip-optimisation.md](paperclip-optimisation.md) | Gate 4 to 2, cooldowns, idle daemons, memory 5.3 to 4.2GB (2026-12-29) |
| Stuck docker stats incident | [incident-stuck-docker-stats-2027-01-02.md](incident-stuck-docker-stats-2027-01-02.md) | 3-day agent docker stats overloaded a1; killed, reaper timer guardrail (2027-01-02) |
| Disk cleanup ff volumes | [disk-cleanup-ff-volumes-2027-01-02.md](disk-cleanup-ff-volumes-2027-01-02.md) | Inactive ff volumes archived to B2 snapshot eb0ca4b5 and deleted; disk 89% to 80% (2027-01-02) |
