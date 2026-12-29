# Muse Service Account

Created 2026-12-29 at Rohan's request so every change by Muse (Rohan's
personal AI assistant) is audited and traceable to Muse, not to Rohan/ubuntu.

## Identity
- Linux user `muse` on a1-agent (uid 1005), micro-1 and micro-2 (uid 1002)
  - SSH key-only login (Muse's key, comment `muse-service`)
  - Groups: sudo (NOPASSWD via /etc/sudoers.d/muse), docker, adm, lxd,
    systemd-journal, admin, opc, netdev, users (+ paperclip on a1-agent)
  - Git identity: Muse <muse@rohan.run.place>
  - Timestamped append-as-you-go shell history
- LLDAP user `muse` / muse@rohan.run.place, display name
  "Muse (service account)"
  - Groups: ALL 63 LLDAP groups (full access, Rohan's instruction
    2026-12-29), including admins and lldap_admin
  - Avatar: Muse avatar (Jolly) set in LLDAP
  - Password: generated 2026-12-29, stored root-only on a1-agent at
    /root/muse-service-account.txt (never in chat/repo)
- Paperclip API identity: remote-user muse, muse@rohan.run.place

## Audit trail
- auditd on all three hosts: execve rule `-F auid=<muse uid> -k muse_exec`
  (/etc/audit/rules.d/muse.rules). Query: `ausearch -k muse_exec`
- sudo commands in journal (authpriv): `journalctl | grep muse`
- Repo changes via firm-change with actor Muse; commits authored
  Muse <muse@rohan.run.place>

## Rule
Muse always connects as muse@<host> and uses the muse identity for any
Firm change. ubuntu is break-glass only.

## Changes made by Muse on 2026-12-29 (before/around account creation)
Originally applied via ubuntu, recorded here for attribution:
- dnsexit-update.sh: empty dig = skip with retries; propagation lag exits 0
  (root cause of ROH-231/234 SEV-1 flaps). Backup /root/backups.
- Moved stray /etc/logrotate.d/*.bak to /root/backups (logrotate failing).
- /etc/firm-doc-hook/notify.json: doc-sync mail only succeeded/blocked/failed.
- Paperclip: cancelled 12 stale doc-syncs, closed ROH-234, agent wake
  cooldown 10s -> 300s for all 9 agents.
- jobs health grace (repo commit b13539c, re-authored from drift-watch
  unattributed snapshot 583540f).
- homelab-alert-ingest: duplicate DOWN/recovery guards; Netdata dedupe key
  strips live value percent.
- firm-stale-sweep daily timer (03:30 UTC): cancels doc-syncs untouched
  >72h, moves logrotate .bak strays.
- opencode-paperclip concurrency gate 4 -> 2 slots.
- Stopped/disabled idle ubuntu OpenCode daemon (:4096, 970MB); killed stale
  rohan/admin OpenCode daemons.
- Removed ff-test and OpenHands containers + OpenHands image.
- Created this service account (Linux + LLDAP + auditd).
