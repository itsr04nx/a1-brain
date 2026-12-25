# History & Tools — who changed what

> **Owner:** IT Operations · **Last reviewed:** 2026-12-24

## Critical config write audit (`firm-config-audit`)

`auditd` watches critical host configs (nginx/Authelia, compose files, systemd,
`/usr/local/bin`, sudoers, audit rules, Docker daemon, OpenCode service creds)
with key `firm_critical_config`. This records **process-level** evidence even for
edits that never reach git:

```bash
firm-config-audit recent --hours 24
firm-config-audit who /home/ubuntu/Workspace/authelia/nginx/default.conf
firm-config-audit rules
```

It resolves local Unix users to LLDAP labels when a matching account exists, but
`ubuntu` (shared OpenCode host user) and `root` are not per-person identities. See
[Critical Config Audit & Identity](../../6-services/monitoring/critical-config-audit.md)
for the full identity model and LDAP limitations.

## Config history (`firm-config-history`)

A local-only git mirror of compose files, nginx config, Authelia config, systemd units
and host scripts. Secrets are redacted. A timer snapshots every 10 minutes.

```bash
firm-config-history log                                  # recent snapshots
firm-config-history log authelia/docker-compose.yml      # one file's history
firm-config-history diff HEAD~1                          # what changed last snapshot
firm-config-history diff HEAD~3 authelia/docker-compose.yml
firm-config-history search "--bind 127.0.0.1"            # when did this appear?
firm-config-history changes mailstack-reconcile.sh
firm-config-history status                               # live drift vs last snapshot
sudo firm-config-snapshot                                 # record now
```

Repo: `/var/lib/firm-config-history` (readable by the `paperclip` group). Commit
messages list changed files; the tree mirrors absolute paths without the leading `/`.

## Code intelligence MCP (`firm-code-intel-mcp`)

Stdio MCP server exposing Firm Sourcegraph + Graphify (graphifyy) granular AI tools.
Provides cross-repo code search, symbol finding, reference tracking, and entity correlation.

```bash
# Test the MCP server
curl -X POST http://127.0.0.1:17178/mcp \
  -H "Content-Type: application/json" \
  -d '{"jsonrpc":"2.0","method":"tools/list","params":{},"id":1}'
```

**Note**: Updated 2026-12-25 with enhanced tool definitions and improved timeout handling (20s default).

## Code & infra repo history (`firm-change`)

Repos tracked by `firm-change` (including `authelia-nginx`, `browser-gateway`,
`ai-gateway`) should be committed by the actor that made the edit:

```bash
firm-change status
firm-change commit authelia-nginx -m "what changed and why" --actor <your-slug>
firm-change log authelia-nginx
```

Every `firm-change commit` records `Actor`, `Actor-Slug`, `Source`,
`Change-Repo`, `OS-User`, `OS-Uid` and, when run from OpenCode,
`OpenCode-Session` trailers.
`resolve_actor()` maps an OpenCode session without an explicit `--actor` to
`OpenCode Runner` rather than the shared Unix user `ubuntu`.

The 15-minute `firm-change-watch.timer` (`firm-change snapshot`) is a
preservation fallback, **not an attribution source**. It commits leftover
working-tree edits as `Unattributed Change <unattributed@rohan.run.place>` with:

```text
Detected-By: Drift Watch <drift-watch@rohan.run.place>
Attribution: unverified
Source: auto-drift-unverified
```

Its body records only the file's Unix owner and mtime (normally `ubuntu` for
every local agent), which cannot identify the editor. If you find such a commit,
treat the editor as unknown and correlate it with OpenCode session logs,
Paperclip runs, and shell history before drawing conclusions.

## Documentation history (`firm-docs`)

Docs live in `/home/ubuntu/Memory` and are served by the internal docs API. Every
commit is attributed to an agent and carries trailers for the run.

```bash
firm-docs whoami
firm-docs new 6-services/authelia/redis-session-store.md --title "Redis session store"
firm-docs commit -m "document redis bind failure" --agent it-admin-agent
firm-docs log -n 10 --path 6-services/authelia
firm-docs check
```

`git log --format='%h %an %s%n%b'` shows `Agent:`, `Agent-Slug:`, `Run-Id:` and
`Task-Id:` so an entry can be traced back to the exact agent run.

## Evidence (`firm-journal-archive`)

```bash
firm-journal-archive --label INC-2026-12-14-13 \
  --since "2026-12-14 05:30" --until "2026-12-14 06:40"
# → /var/lib/firm-journal-evidence/INC-….log.gz (root:paperclip 0640)
```

Run this **before** any `journalctl --vacuum-*`, disk cleanup, or reboot.

## Supervision (`firm-agent-supervisor`)

```bash
firm-agent-supervisor --hours 12           # report
firm-agent-supervisor --json               # machine-readable
firm-agent-supervisor --notify             # post one corrective comment per finding
```

Detects run loops, duplicate comments, duplicate open issues, repeat incident mails
and stalled issues. The IT Ops Lead agent runs it on heartbeat; responders may read it
too, but must not use `--notify` against themselves.
