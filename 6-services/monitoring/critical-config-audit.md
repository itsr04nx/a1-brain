# Critical Config Audit & Identity

> **Owner:** IT Operations · **Last reviewed:** 2026-12-24
> **Related:** [Uptime Kuma](uptime-kuma.md), [History & Tools](../../7-ai-agents/domain-knowledge/history-and-tools.md), [Change Safety](../../7-ai-agents/domain-knowledge/change-safety.md), [OpenCode Host & Mobile App](../opencode/README.md)

This runbook covers the host-level audit trail for edits to critical configs and
explains how much identity that trail can prove.

## Layers of evidence

| Layer | What it records | What it answers | Limitation |
|---|---|---|---|
| `auditd` rules (`firm_critical_config`) | Every write/attribute change on watched paths, with uid/euid/auid, pid/ppid, comm, exe, syscall, proctitle | **Which process** touched a file and when, even if uncommitted | Does not know OpenCode session/HTTP identity; shared Unix users blur humans |
| `firm-change` / `firm-docs` commits | `Actor`, `Actor-Slug`, `Source`, `OpenCode-Session`, `OS-User`, `OS-Uid` trailers | Who **claimed** the change at commit time; exact OpenCode/Paperclip run | Self-declared actor; only exists when committed through the wrapper |
| `firm-change snapshot` (Drift Watch) | `Unattributed Change`, `Detected-By: Drift Watch`, `Attribution: unverified` | That an uncommitted edit was preserved | Cannot identify the editor |
| `firm-doc-hook` | Paperclip Doc Sync ticket for every commit touching critical paths | That docs review was requested | A ticket is not proof docs were updated; check ticket status |
| LLDAP / Authelia | Directory users, groups, SSO identity | Mapping an authenticated username/email to a person/dept | Not automatically attached to OS file writes or the shared OpenCode password |

## Watched critical paths

Rule file: `/etc/audit/rules.d/firm-critical-config.rules` (key `firm_critical_config`,
loaded by `augenrules --load` and persisted across reboot).

Watched with `-p wa` (write + attribute/ownership change):

- `authelia/nginx/default.conf`, `authelia/config/*.yml`, `authelia/docker-compose.yml`
- `browser/docker-compose.yml`, `browser/squid/squid.conf`, Netdata configs
- `paperclip/`, `ai-gateway/`, `uptime-kuma/`, `portainer/` compose files
- `/etc/systemd/system`, `/usr/local/bin`, `/etc/docker/daemon.json`
- `/etc/sudoers`, `/etc/sudoers.d`, `/etc/audit/auditd.conf`, `/etc/audit/rules.d`
- `/home/ubuntu/.config/opencode/service.json`

`firm-config-snapshot` also mirrors the audit/sudoers/Docker and `usr/local/bin`
configs into `/var/lib/firm-config-history` so changes appear in config history.

## Inspecting events

The wrapper re-execs via `sudo -n` when run by an admin user:

```bash
firm-config-audit recent --hours 24
firm-config-audit recent --hours 24 --path default.conf
firm-config-audit who /home/ubuntu/Workspace/authelia/nginx/default.conf
firm-config-audit rules
firm-config-audit recent --hours 24 --json
```

Equivalent raw query:

```bash
sudo ausearch -k firm_critical_config -i --start recent
```

Example output:

```text
2026-12-24T18:23:38Z | uid=root(0) lldap=not-in-LLDAP auid=unset | comm=touch exe=/usr/bin/touch pid=2596997 ppid=2596996 | syscall=56 success=yes | /home/ubuntu/Workspace/authelia/nginx/default.conf
  cmd: touch /home/ubuntu/.config/opencode/service.json /home/ubuntu/Workspace/authelia/nginx/default.conf
```

Audit retention (`/etc/audit/auditd.conf`): `max_log_file = 64` MiB, `num_logs = 20`
(about 1.28 GiB max), `space_left = 512` MiB, `admin_space_left = 256` MiB.
Logs live in `/var/log/audit/audit.log`. Snapshot or archive them before any
disk-cleanup work.

## How identity is resolved

`firm-config-audit` prints the kernel `uid`, `euid`, and `auid` from the audit
record, maps the local Unix username to a display label, and best-effort resolves
the local username against LLDAP's `users` table
(`/home/ubuntu/Workspace/authelia/data/lldap/users.db`):

| Local Unix user | Source | LLDAP mapping | Meaning |
|---|---|---|---|
| `rohan` | Local account / login | Rohan `<rohan@rohan.run.place>` | Named human account |
| `admin` | Shared admin account | Administrator `<admin@rohan.run.place>` | Generic admin, **not proof of one person** |
| `paperclip` | Paperclip runtime | `svc-paperclip` | Orchestrator service; per-agent identity only via `Paperclip-Run-Id` / task trailers |
| `ubuntu` | OpenCode host service, automation | not in LLDAP | **Shared service account**; cannot distinguish humans or sessions by UID alone |
| `root` | systemd/sudo actions | not in LLDAP | Process may lack a useful `auid`; check `proctitle`, parent/command, and timestamps |

**What LDAP does and does not do:**

- LLDAP is the directory of record for people, emails, and groups. It is what
  Authelia uses for web SSO. Mapping a verified Authelia username/email to an
  LLDAP entry is reliable.
- LDAP does **not** intercept filesystem writes. `auditd` sees local kernel
  uids/processes, not LDAP web sessions.
- The mobile OpenCode endpoint uses one shared server password (or paired
  session token) with username `opencode`; it has no per-person LDAP identity.
  A mobile edit can be tied to a session ID/time/IP, not inherently to a person.
- For true human attribution, use an authenticated identity at edit time:
  per-person Linux accounts or per-person/device OpenCode tokens mapped to
  LLDAP users (or forward Authelia `Remote-User` per OpenCode session). Until
  then, treat auditd as **process evidence** and commit trailers as **declared
  actor/session evidence**, not proof of a human.

## Drift Watch and Doc Sync hooks

- Every managed repo has a `post-commit` hook that enqueues commits into
  `firm-doc-hook` (SQLite `/var/lib/firm-doc-hook/events.db`).
- `firm-doc-hook-dispatch.timer` debounces bursts per repo for 300 s and opens a
  Paperclip Doc Sync ticket routed by repo (e.g. `authelia-nginx` ->
  Infra Maintenance Agent, `firm-config-history` -> Infra Maintenance Agent,
  with fallback to active agents).
- Changes touching critical config paths always queue a review ticket, even if
  the commit has `[skip-doc]` or a `docs:` subject. Non-critical commits can be
  skipped by marker, docs-only subject, or "no doc-relevant files".
- Drift Watch commits are authored as `Unattributed Change` with
  `Attribution: unverified` so they are never mistaken for a person/agent.
  They still trigger the Doc Sync hook because the repo hook runs on commit.
- Root-only `/var/lib/firm-config-history` makes `firm-doc-hook status` show
  `??` for that repo as a normal user; run `sudo firm-doc-hook status` for full
  assertion. Failed dispatches remain as `error` events in `events.db`.

## Verification

```bash
# Audit service active and rules loaded
systemctl is-active auditd
sudo auditctl -l | grep -c firm_critical_config   # expected 19

# Trigger + inspect a harmless metadata change
sudo touch /home/ubuntu/.config/opencode/service.json
firm-config-audit recent --hours 1 --path service.json

# Confirm config history snapshot mirrors audit rules
sudo firm-config-snapshot --check || true
sudo git -C /var/lib/firm-config-history log -1 --oneline

# Confirm Doc Sync hook sees critical changes
firm-doc-hook queue -n 5
```

## Change history

- 2026-12-24: Installed `auditd`, added `firm_critical_config` watches, added
  `firm-config-audit`, extended `firm-config-snapshot` to mirror audit/Docker/
  sudoers config, made critical config commits doc-hook mandatory, and
  documented the LDAP/identity limitations.
