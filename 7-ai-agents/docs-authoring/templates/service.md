# <Service name>

> **Owner:** <team/agent> · **Last reviewed:** YYYY-MM-DD · **Status:** current

## Purpose

What this service does and who depends on it.

## Runtime

| Item | Value |
|---|---|
| Container / unit | |
| Networks / address | |
| Host ports | |
| Config files | |
| Data / volumes | |
| Depends on | |

## Health checks

```bash
docker ps --filter name=<container>
curl -sk -o /dev/null -w '%{http_code}\n' <url>
```

## Common failures

| Symptom | Cause | Fix |
|---|---|---|

## Change procedure

1. `sudo firm-config-snapshot`
2. backup the file
3. edit, validate, apply one service
4. verify two signals
5. `firm-docs commit -m "..." --agent <slug>`

## Related

- [architecture](../../7-ai-agents/domain-knowledge/architecture-and-topology.md)
- [failure signatures](../../7-ai-agents/domain-knowledge/failure-signatures.md)
