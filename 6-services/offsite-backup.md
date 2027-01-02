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
caps hit after repeated check/stats; cap-aware fix below. See external-offload-phase1-rollback.md section 7.

## B2 daily caps + cap-aware deferral (2026-12-31, Muse)

Root cause of jobs `/api/health` 503: B2 free caps (2,500 Class B +
1 GB downloads/day, reset 00:00 GMT) were burned by repeated
check/stats plus cache-less restic runs (systemd had no HOME, so every
invocation re-downloaded index/parent trees). Restic then retried each
blob for hours; the killed daily unit sat `failed`, and jobs' 15-min
grace cannot help a daily timer, so health stayed 503 until next run.

Fix, both hosts, verified 2026-12-31: script streams restic output and
stops it on the first cap error (both the full "cap exceeded" text and
the bare `b2_download_file_by_name: 403:` Stat/Delete shape), exiting
75. Unit declares `SuccessExitStatus=75`; jobs treats declared
SuccessExitStatus codes as `degraded` (health 200 + `degraded_timers`),
never failed/503. Real errors still fail the unit. Transaction diet:
HOME/XDG cache always on, one `cat config` preflight before staging
(no snapshots probe/listing, never re-init an initialised repo),
16 MiB packs, `restic check` weekly via `/var/lib/firm-offsite-backup/
last-check` marker (hosts seeded 3 days apart; cap-deferred check
retries next day), timers staggered micro-1 04:15 / a1 04:45 UTC.
State markers in `/var/lib/firm-offsite-backup/`: `repo-initialised`,
`cap-deferred` (next run clears stale locks), `last-check`,
`last-success`. Verified: manual a1 run on the capped day deferred in
~3 s, Result=success exit 75, zero failed units, jobs health 200
degraded. Next runs 2027-01-01 after the 00:00 GMT cap reset.
Config backups: `/root/backups/firm-offsite-cap-fix-*/` on both hosts.

Healthchecks: drop-ins installed
(`firm-offsite-backup.service.d/healthchecks.conf`) pinging success
only when `EXIT_STATUS=0`, so a cap-deferred run never pings success
and a persistently capped backup dead-man alerts. Checks created and
keys installed 2026-12-31: `HC_FIRM_OFFSITE_BACKUP` (a1) /
`HC_FIRM_OFFSITE_BACKUP_MICRO1` (micro-1) in
`/etc/firm-healthchecks.env` (root:root 600, via stdin; URLs never in
docs/chat). Test ping from each host: HTTP 200.

## Installed (a1-agent, micro-1, micro-2)

- `restic` + `sqlite3` via apt (a1: restic 0.16.4, micro-1: restic 0.18.1).
- `/usr/local/bin/firm-offsite-backup.sh` — staging + backup + retention.
- `/etc/systemd/system/firm-offsite-backup.{service,timer}` — daily,
  micro-1 04:15 UTC / a1 04:45 UTC (+ up to 10 min jitter), after the
  on-host backup jobs. Timer **enabled** 2026-12-31 on both hosts.
- `/root/firm-offsite-backup.env` (root-only, 600) — live credentials (root:root 600).
  The script refuses to run while any value still starts with `CHANGE_ME`.

## Scope

a1 profile: consistent `sqlite3 .backup` copies of LLDAP `users.db`,
Authelia `authelia.db`, Uptime Kuma `kuma.db`; newest hourly Paperclip SQL
dump; Paperclip instance config/secrets/companies/projects/skills/
workspaces/storage; Authelia config; mail data/state/config
(`authelia/data/dms`, logs excluded); nginx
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

micro2 profile (added 2027-01-02, Muse): SnappyMail relocated from a1
to micro-2 (`/opt/snappymail`, data bind `/opt/snappymail/snappymail`);
a1 profile no longer backs up the stale `authelia/data/snappymail`
copy. micro-2 runs the same script with FIRM_PROFILE=micro2, repo
`b2:<bucket>:micro2`, timer 05:15 UTC staggered after a1, restic
0.18.1 via apt, env root-only 600. First run 2027-01-02: snapshot
`8bef10e8`, 181 files, 12.860 MiB, `restic check` clean. No
Healthchecks dead-man check for micro2 yet (create
firm-offsite-backup-micro2 + drop-in, mirroring a1/micro1).
Rollback: disable micro-2 timer; re-add snappymail path to a1 profile
only if SnappyMail moves back.

Retention: core `--keep-daily 7 --keep-weekly 4 --keep-monthly 3 --prune`, workspaces `--keep-last 3 --prune`,
then weekly `restic check` (see caps section). Scoped raw set is roughly 0.6G on a1 and 35M on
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


## a1-autoresume disabled + connect_proxy fix (2027-01-02, Muse)

micro-1 `a1-autoresume.timer` (30s poll, SSH wake to a1 ubuntu when
OpenHands upstream :3000 non-200) disabled and stopped after OpenHands
removal; verified disabled/inactive, no wake SSH processes, no journal
entries after disable. Units/script left in place for rollback
(systemctl enable --now a1-autoresume.timer).

Muse workspace `scripts/connect_proxy.py` relay rewritten: previous
select loop had 60s idle timeout (killed idle/long SSH), partial
os.write bulk corruption risk, sendall on non-blocking socket. Now two
blocking copy threads, write-all, 256KiB buffers. Verified 64MiB
download + 32MiB upload sha256 match, 70s idle session OK.
