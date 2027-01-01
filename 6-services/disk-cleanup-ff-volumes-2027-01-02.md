# a1 disk cleanup: inactive ff volumes (2027-01-02)

Rohan approved cleaning inactive ff volumes and disk on a1-agent.
Executed as muse. Disk before: 85G/96G used, 89%, 11G free.
Disk after: 77G/96G used, 80%, 20G free.

## Deleted volumes (no container attached, verified before delete)

| Volume | Size on disk | Archive (tar.zst) |
|---|---|---|
| ff-sadik-config | 6.8G (5.7G proot-apps) | 2.5G |
| ff-admin-config | 475M | 165M |
| ff-sohamp-config | 382M | 142M |
| ff-soham-config | 102M | 48M |
| ff-jack-config | 90M | 40M |

ff-rohan-config (20G, container ff-rohan up) untouched, including
proot-apps. No active data deleted.

## Archive / rollback

Each volume was tarred (zstd, sockets ignored), integrity-tested
with `zstd -t`, sha256 recorded in the archive SHA256SUMS, then
uploaded to Backblaze B2 via restic (repo b2:firm-restic-backups:a1)
as snapshot **eb0ca4b5**, tag `ff-inactive-archive-20270102`,
2.841 GiB added. Local archive copies were then deleted.

Restore: restic restore eb0ca4b5 (needs RESTIC_PASSWORD from
/root/firm-offsite-backup.env / offline copy), extract the needed
`<volume>.tar.zst` into a recreated docker volume of the same name.
Without that snapshot the deleted volumes are unrecoverable.
Note the archive snapshot is not covered by the firm-offsite /
firm-workspaces forget retention; prune it manually when the
profiles are confirmed no longer needed, to bound B2 free-tier use.

## Other safe cleanup

- Journal vacuumed to 200M cap: freed 347.5M (527M -> 180M).
- Rotated audit logs older than ~7 days deleted
  (audit.log.9 to .12, 24-25 Dec): 813M -> 559M. auditd config
  unchanged (max_log_file 64M, num_logs 20).
- Docker dangling image prune: 0B reclaimed (none dangling).
- Local backup tarballs (user-workspaces, uptime-kuma) kept:
  B2 tarball restore sample still pending, retention policy unclear.

## Verified after

All 16 containers up (browser-gateway, authelia, lldap, mailserver,
netdata, uptime-kuma healthy; ff-rohan up), 0 failed systemd units,
load ~2. Public: auth 200, paperclip 302, myapps 302, offer 200.
Docker volumes: 10 -> 5, reclaimable 8.07G -> 14M.
