# Resolution — Project QuietOps

## Resolution — Project QuietOps (`QUIETOPS-2026-12`, 2026-12-19)

**Status:** Resolved under [Project QuietOps](/docs?path=7-ai-agents/project-quietops.md).

- Paperclip CPU limit reduced `1.20` -> `0.50` (`Workspace/paperclip/docker-compose.yml`).
- All 42 stale open/blocked/backlog Paperclip issues consolidated (`ROH-150` closed `done`; duplicates `cancelled`/`done` with `QUIETOPS-2026-12` notes).
- Fixed `it-lead@rohan.run.place` bounce (`550 5.1.1`) by aliasing to `admin@rohan.run.place`, and trimmed `it-alerts@` from 9 users to `admin@`, `rohan@`.
- Added 2/24h escalation cap in `firm-incident-mail`, pause-aware oversight in `firm-agent-supervisor` (heartbeat throttled 30m -> 4h), single webhook alert intake in `homelab-agent-mail-bridge`, and dependency suppression + 12h resource dedupe in `homelab-alert-ingest`.
- Replaced broken `/etc/cron.d/myai-health-check` with verified `myai-health-check.timer`.
