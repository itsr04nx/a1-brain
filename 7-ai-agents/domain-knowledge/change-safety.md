# Change Safety — the change-control ritual

> **Owner:** IT Operations · **Last reviewed:** 2026-12-24
> Derived from the 2026-12-14 incidents: a Redis bind change took SSO down for 37 min.

Critical config paths are also watched by `auditd` (`firm_critical_config`), and
commits touching them always trigger a Firm Doc Sync Hook review ticket regardless
of `[skip-doc]`. Check recent writes with `firm-config-audit recent --hours 24`
(see [Critical Config Audit & Identity](../../6-services/monitoring/critical-config-audit.md)).

## Hard stops

1. **No config edit without history.** Run `sudo firm-config-snapshot` first. It
   records the current file in `/var/lib/firm-config-history` (secrets redacted).
2. **No compose-wide action during an incident.** `docker compose up -d`,
   `restart`, `down`, `--remove-orphans` reconcile the whole project and can recreate
   healthy services with drifted config.
3. **No `docker compose restart nginx` because a probe returned 4xx.** 401/403/302 are
   normal Authelia answers.
4. **Never point a service at `127.0.0.1` to "fix" connection refused.** Inside a
   container that is the container itself.
5. **Never `docker run` a replacement.** It loses networks and volumes.
6. **Never vacuum journald during an incident.** Archive first:
   `firm-journal-archive --label INC-… --since … --until …`.
7. **One service per change.** Recreate exactly the container that must change.

## The ritual

```bash
# 1. record the before-state
sudo firm-config-snapshot
sudo cp <file> <file>.bak.$(date -u +%Y%m%dT%H%M%SZ)

# 2. make the smallest possible edit
$EDITOR <file>

# 3. validate before applying
docker compose config --quiet          # YAML/schema sanity
# (nginx) docker exec authelia-nginx nginx -t

# 4. apply to one service
docker compose up -d <service>         # never the whole project

# 5. verify with two independent signals
docker ps --filter name=<service>
curl -sk -o /dev/null -w '%{http_code}\n' https://auth.rohan.run.place/

# 6. record the after-state and the reasoning
sudo firm-config-snapshot
firm-change commit <repo> -m "<what changed and why>" --actor <your-slug>
firm-docs commit -m "document <change>" --agent <your-slug>
```

`<repo>` is the `firm-change` slug (e.g. `authelia-nginx`, `browser-gateway`,
`ai-gateway`). Commit from the same session that made the edit so the
`OpenCode-Session` (or Paperclip run) trailer is recorded. Drift Watch only
captures leftover uncommitted edits as `Unattributed Change`; it cannot identify
the editor.

If step 5 fails, **revert** from the backup, confirm the previous state, then escalate.
Do not iterate on production.

## Deliberate exceptions

Secrets, LDAP data, and mail account files are **read-only for agents**: changing them
requires a human. Everything else follows the ritual above.
