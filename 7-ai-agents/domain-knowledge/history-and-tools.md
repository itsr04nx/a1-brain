# History & Tools — who changed what

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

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
