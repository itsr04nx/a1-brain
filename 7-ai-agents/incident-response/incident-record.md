# Incident Records (`INC-…`)

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

Every real episode gets one file under `/home/ubuntu/Memory/incidents/` named
`INC-YYYY-MM-DD-NN.md`, plus one row in `incidents.md`.

## File structure

```markdown
# INCIDENT (SEV-x): <short title>

**Incident ID**: INC-YYYY-MM-DD-NN
**Issue ID**: ROH-nnn
**Start / End / Duration**: ...
**Detected by**: uptime-kuma monitor <name> | netdata alarm <name>

## Summary            (2–4 sentences: what broke, for whom)
## Timeline (UTC)     (table: time | event | evidence)
## Root Cause         (the mechanism, not the symptom)
## Impact Assessment  (users, services, duration)
## Actions Taken      (numbered; commands are fine)
## Verification       (two signals, with the exact output)
## Prevention         (what changed so this cannot recur)
```

## Rules

- One episode = one file, even if several alerts fired. Link re-fires in the timeline.
- Evidence is quoted output, not a claim ("netstat shows 0.0.0.0:6379").
- If the incident was caused by our own change, say so plainly and add a Prevention
  item; that is the most valuable record you can write.
- The index row is: `| INC-id | Summary | ROH-id | Detected | Status | Severity | Owner | Size |`
- Commit with `firm-docs commit -m "record INC-…" --agent <slug>`.
