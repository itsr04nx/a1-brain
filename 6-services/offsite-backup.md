# Firm offsite backup (restic to Backblaze B2) — prepared, not yet enabled

Prepared 2026-12-31 by Muse (Phase 1 item 6). Hosts are ready; only B2
credentials are missing. No account was created and the timer is disabled.

## Installed (a1-agent and micro-1)

- `restic` + `sqlite3` via apt (a1: restic 0.16.4, micro-1: restic 0.18.1).
- `/usr/local/bin/firm-offsite-backup.sh` — staging + backup + retention.
- `/etc/systemd/system/firm-offsite-backup.{service,timer}` — daily
  04:15 UTC (+ up to 10 min jitter), after the on-host backup jobs.
  Timer is **disabled** until credentials exist.
- `/root/firm-offsite-backup.env` (root-only, 600) — placeholder template.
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
User-workspace tarballs (3.8G, churn-heavy) are excluded by default;
set `INCLUDE_WORKSPACES=1` in the env file to add the `*_latest` set.

micro1 profile: `sqlite3 .backup` of `gateway.db` and `mailpit.db`,
`rf_router.json`, gateway compose file, `/etc/systemd/system`.
Separate restic repo path in the same bucket (`b2:<bucket>:micro1`).

Retention: `--keep-daily 7 --keep-weekly 4 --keep-monthly 3 --prune`,
then `restic check`. Scoped raw set is roughly 0.6G on a1 and 35M on
micro-1, so the first compressed/deduped snapshot should be a few
hundred MB — well inside B2's 10GB free tier.

## Local restore test (2026-12-31, a1)

Throwaway local restic repo in `/tmp`: backed up sqlite backups of LLDAP
and Authelia DBs plus Memory README/incidents and nginx default.conf
(5 files, 1.248 MiB, snapshot `948ca293`), `restic check` clean,
restored to a temp dir, all 5 sha256 hashes matched, both restored DBs
passed `PRAGMA integrity_check`. Scratch repo and restore deleted.

## To enable (after B2 signup)

1. Create a private B2 bucket (e.g. `firm-offsite-backup`) and an
   application key scoped to that bucket (read/write).
2. On a1 and micro-1, fill `/root/firm-offsite-backup.env`:
   `B2_ACCOUNT_ID` = keyID, `B2_ACCOUNT_KEY` = applicationKey,
   `RESTIC_REPOSITORY=b2:<bucket>:a1` (micro-1: `...:micro1`),
   `RESTIC_PASSWORD` = a long random password. Store the restic
   password offline as well; without it the backups are unrecoverable.
3. First run manually and watch it: `systemctl start firm-offsite-backup`
   then `journalctl -u firm-offsite-backup -f`. The script initialises
   the encrypted repo on first run.
4. Enable the schedule: `systemctl enable --now firm-offsite-backup.timer`
   on both hosts.
5. Restore-test from B2 into a scratch dir once, and set a B2
   usage/cost alert so the free tier cannot silently overflow.
