# Firm offsite backup (restic to Backblaze B2) — LIVE 2026-12-31

Prepared and enabled 2026-12-31 by Muse (Phase 1 item 6). B2 bucket
`firm-restic-backups` (private, SSE-B2, s3.us-east-005), bucket-scoped
key + generated restic password in root-only env files only. First
backups: a1 snapshot `f26306ae`, micro-1 snapshot `c58a32c2`, both
`restic check` clean, total stored approx 230 MiB of 10 GB free.
Restore test from B2 passed (sha256 match + sqlite integrity ok).
Timers enabled both hosts, daily 04:15 UTC + jitter.
RESTIC_PASSWORD emailed to rohan@rohan.run.place 2026-12-31;
Rohan to move to password manager and delete email. Include-all
enabled same day: INCLUDE_WORKSPACES=1 both hosts, a1 snapshot
9facc654 incl. 7 workspace tarballs (2.463 GiB restore, check
clean), micro-1 ef664e26, bucket ~2.23 GiB of 10 GB free. Split
retention: core 7d/4w/3m, workspaces keep-last 3. B2 403 daily
caps hit after repeated check/stats; verify next run after reset. See external-offload-phase1-rollback.md section 7.

## Installed (a1-agent and micro-1)

- `restic` + `sqlite3` via apt (a1: restic 0.16.4, micro-1: restic 0.18.1).
- `/usr/local/bin/firm-offsite-backup.sh` — staging + backup + retention.
- `/etc/systemd/system/firm-offsite-backup.{service,timer}` — daily
  04:15 UTC (+ up to 10 min jitter), after the on-host backup jobs.
  Timer **enabled** 2026-12-31 on both hosts.
- `/root/firm-offsite-backup.env` (root-only, 600) — live credentials (root:root 600).
  The script refuses to run while any value still starts with `CHANGE_ME`.

## Scope

a1 profile: consistent `sqlite3 .backup` copies of LLDAP `users.db`,
Authelia `authelia.db`, Uptime Kuma `kuma.db`; newest hourly Paperclip SQL
dump; Paperclip instance config/secrets/companies/projects/skills/
workspaces/storage; Authelia config; mail data/state/config
(`authelia/data/dms`, logs excluded); SnappyMail; nginx
default.conf/snippets/ssl/portal/avatars; Portainer data; `~/Memory`;
`/var/lib/firm-config-history`; `/etc/systemd/system`.
Excluded: caches, `*.bak*`, run-logs, mail-logs, Redis session dump,
live Paperclip embedded-Postgres dir, WAL/SHM sidecars.
User-workspace tarballs included (INCLUDE_WORKSPACES=1, Rohan
2026-12-31); script resolves *_latest symlinks to real files and
backs them up as separate firm-workspaces snapshot, keep-last 3.

micro1 profile: `sqlite3 .backup` of `gateway.db` and `mailpit.db`,
`rf_router.json`, gateway compose file, `/etc/systemd/system`.
Separate restic repo path in the same bucket (`b2:<bucket>:micro1`).

Retention: core `--keep-daily 7 --keep-weekly 4 --keep-monthly 3 --prune`, workspaces `--keep-last 3 --prune`,
then `restic check`. Scoped raw set is roughly 0.6G on a1 and 35M on
micro-1, so the first compressed/deduped snapshot should be a few
hundred MB — well inside B2's 10GB free tier.

## Local restore test (2026-12-31, a1)

Throwaway local restic repo in `/tmp`: backed up sqlite backups of LLDAP
and Authelia DBs plus Memory README/incidents and nginx default.conf
(5 files, 1.248 MiB, snapshot `948ca293`), `restic check` clean,
restored to a temp dir, all 5 sha256 hashes matched, both restored DBs
passed `PRAGMA integrity_check`. Scratch repo and restore deleted.

## Rollback

`sudo systemctl disable --now firm-offsite-backup.timer` on both hosts
returns to on-host backups only; B2 repo stays intact for restore.
Deleting the bucket / revoking the key is a separate decision.
