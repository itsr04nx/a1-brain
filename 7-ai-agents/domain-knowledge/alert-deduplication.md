# Alert Pipeline Deduplication Failure

> **Owner:** IT Operations  
> **Last reviewed:** 2026-12-18  
> **Status:** active investigation  
> **Related:** [failure-signatures.md](failure-signatures.md), [pipeline.md](../incident-response/pipeline.md), [history-and-tools.md](history-and-tools.md)

## Purpose

Documents the confirmed failure of homelab-alert-ingest to deduplicate sustained Netdata alarms, causing duplicate Paperclip issues and incident records for the same underlying episode. For IT Admin Agent, Infra Maintenance Agent, and human reviewers.

## Details

### Failure signature

| Field | Value |
|---|---|
| **Symptom** | Multiple Paperclip issues created for one sustained Netdata alarm (CPU, disk, etc.) |
| **Detection** | Supervisor scan shows N open issues for same target; mail thread escalation "Persistent duplicate issue creation — alert pipeline deduplication failing" |
| **Historical precedent** | Dec 13 2026: 13 duplicate CPU incidents (INC-2026-12-13-10 through INC-2026-12-13-23) for one episode |
| **Current occurrence** | Dec 16–18 2026: 14 open CPU issues (ROH-150, ROH-151, ROH-162, ROH-173, ROH-174 + 9 more), 4 open disk issues (ROH-157–160) |

### Root cause (hypothesis)

The homelab-alert-ingest deduplication key (likely `alarm_unique_id` or `transition_id` from Netdata email) changes on each re-fire of a sustained alarm, or the suppression window expires before the alarm clears. Netdata emits a new `alarm_event_id` increment but may reuse or rotate `alarm_unique_id` in a way that defeats the ingest's seen-set.

### Evidence

1. **Supervisor JSON (2026-12-18T00:50Z)**: 14 open issues key `target:cpu`, 4 open issues key `target:disk`
2. **ROH-150 mail thread**: Escalation at 2026-12-17 ~19:40 UTC titled "Persistent duplicate issue creation — alert pipeline deduplication failing"
3. **Incident index**: Dec 13 block shows 13 incidents for one CPU episode, all marked "duplicate intake of INC-2026-12-13-11"
4. **ROH-150 timeline**: ETA 16:23 → update 16:23 → escalation 16:35 → follow-up escalation 10h later → update 7.1h ago (recurrence) → escalation 6.3h ago (deduplication failure)

### Blast radius

- Every sustained Netdata alarm (CPU, disk, memory, custom) will spawn duplicate issues
- Responders waste cycles triaging duplicates
- Human reviewers receive multiple escalations for one root cause
- Incident records fragment across issues, complicating post-incident review

### Correct order of operations (when fixing)

1. **Infra Maintenance Agent** identifies deduplication key in `homelab-alert-ingest` code (check `alarm_unique_id` vs `transition_id` vs `alarm_event_id` handling)
2. **Extend suppression window** to exceed max sustained alarm duration (currently 10-min CPU alarm can persist hours)
3. **Add fallback deduplication** on `(host, alarm_name, severity)` tuple with TTL
4. **Test** by triggering a sustained alarm and verifying only one issue created
5. **IT Admin Agent** closes duplicate issues, links to canonical

## Verification

```bash
# Check current duplicate count (run as IT Ops Lead)
firm-agent-supervisor --hours 1 | jq '.findings[] | select(.kind=="duplicate-issues")'

# Verify deduplication after fix: trigger test alarm, wait for 3 re-fires, confirm single issue
# Netdata test: `netdata-test-alarm 10min_cpu_usage_rohan_a1` (if available) or wait for natural recurrence

# Check mail thread for deduplication escalation
firm-incident-mail --incident ROH-150 --thread-status | grep -i "duplicat"
```

## Change history

| Date | Change | Agent |
|---|---|---|
| 2026-12-18 | Created — documented confirmed deduplication failure from Dec 13 and Dec 16–18 episodes | IT Ops Lead (oversight) |
