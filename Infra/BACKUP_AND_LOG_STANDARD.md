# Firm Backup & Log Retention Standard

> **Scope**: `a1`, `micro-1`, `micro-2`  
> **Last standardised**: 2026-12-23 UTC  
> **Companion runbook**: [DISASTER_RECOVERY.md](DISASTER_RECOVERY.md)

---

## 1. Backup Format Standard

All firm-managed backups follow the same conventions:

- **Timestamped UTC names**:
  - Directory/SQLite/database snapshots: `<name>_YYYYMMDDTHHMMSSZ.tar.zst` or `<name>_YYYYMMDD-HHMMSS.sql.zst`
  - Workspace archives: `<user>_YYYYMMDD_HHMMSS.tar.zst`
- **Compression**: Zstandard (`zstd -T0 -9`) for archives and database dumps.
  - Directory/SQLite snapshots are `.tar.zst`; direct SQL dumps are `.sql.zst`.
- **Atomic writes**: create a temporary file, verify it, then rename into place. Never expose a partial archive under its final name.
- **Integrity verification**:
  - `zstd -t -q <archive>` before rename, and again during audits.
  - Adjacent checksum file `<archive>.sha256` in `sha256sum` format (`<digest>  <filename>`).
  - Verify with `sha256sum -c <archive>.sha256`.
  - For SQLite snapshots, run `PRAGMA quick_check` on the consistent online snapshot before archiving.
  - When converting legacy backups, verify the extracted content SHA-256 matches the original before removing the original.
- **Permissions**: archives and checksums `0640`; backup directories `0750`; frozen offsite copies `0444`.
- **Restore/latest pointers**: `*_latest.tar.zst` is an optional convenience symlink. It is not a separate archive. `zstd -t` does not follow symlinks by default, so verify the resolved file: `zstd -t -q "$(readlink -f <symlink>)"`.
- **Never touch in-progress backups**: active dumps (for example Paperclip's `.sql` while dumping/compressing) and files modified within the last 60 seconds are skipped by rotation.

---

## 2. Backup Jobs & Retention

| Host | Data | Backup directory | Script / service | Schedule (UTC) | Format | Local retention | Frozen / offsite |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `a1` | User workspaces (`/home/ubuntu/Workspace`) | `/home/ubuntu/Backups/user-workspaces/` | `/usr/local/bin/backup-user-workspaces.sh` via `workspace-backup.timer` | Daily `03:00` and `15:00` | `<user>_YYYYMMDD_HHMMSS.tar.zst` + `.sha256`; excludes heavy re-installable `proot-apps` and `.cache` | Latest **2 per user** | Weekly latest per user to `micro-2:/home/ubuntu/Frozen-Archives/workspaces/<user>/` (keep latest 2) |
| `a1` | Paperclip PostgreSQL SQL dump | `/home/ubuntu/Workspace/paperclip/data/.paperclip/instances/default/data/backups/` | Paperclip hourly dump (~`:03`) + `/usr/local/bin/paperclip-backup-rotate.py` via `paperclip-backup-rotate.timer` | Dump hourly; rotate hourly (`RandomizedDelaySec=300`) | Newest completed `.sql.gz` kept for app health check; older completed `.sql.gz` converted to `.sql.zst` + `.sha256` | **24 hourly / 7 daily / 4 weekly** across `.sql.gz` and `.sql.zst`; newest completed `.sql.gz` always protected | Weekly latest `.sql.zst` to `micro-2:/home/ubuntu/Frozen-Archives/paperclip/` (keep latest 4) |
| `a1` | Uptime Kuma SQLite (`kuma.db`) | `/home/ubuntu/Backups/uptime-kuma/` | `/usr/local/bin/backup-uptime-kuma.sh` via `uptime-kuma-backup.timer` | Daily `03:40` | Online SQLite backup API snapshot + `quick_check`, `kuma_<UTC>.tar.zst` + `.sha256`; `kuma_latest.tar.zst` symlink | Latest **14** archives | Weekly latest to `micro-2:/home/ubuntu/Frozen-Archives/uptime-kuma/` (keep latest 4) |
| `micro-1` | AI Gateway SQLite (`gateway.db`) | `/home/ubuntu/Backups/ai-gateway/` | `/usr/local/bin/backup-ai-gateway-db.sh` via `ai-gateway-db-backup.timer` | Daily `03:45` | Online SQLite backup API snapshot + `quick_check`, `gateway_<UTC>.tar.zst` + `.sha256`; `gateway_latest.tar.zst` symlink | Latest **14** archives | Pulled by `a1` weekly to `micro-2:/home/ubuntu/Frozen-Archives/ai-gateway-db/` (keep latest 4) |
| `a1` → `micro-2` | Frozen offsite copies | `/home/ubuntu/Frozen-Archives/` on `micro-2` | `/usr/local/bin/sync-frozen-backups.sh` via `frozen-backup-sync.timer` | Weekly Sunday `04:15` | Copies archives + `.sha256`, verifies checksum on both ends, atomically replaces remote copy, sets `0444` | Remote only; old frozen copies pruned per service | Latest 2 workspace copies per user; latest 4 Paperclip/Kuma/Gateway archives |
| `a1` → `micro-2` | AI Gateway log snapshots | `micro-2:/home/ubuntu/Frozen-Archives/ai-gateway/snapshots/` | Existing `/usr/local/bin/ai-gateway-log-archive.sh` via `homelab-ai-gateway-log-archive.timer` | Weekly Sunday `03:30` | Existing log snapshot `.tar.zst` + `.sha256`, `0444` | Last 4 snapshots on `micro-2` | Same frozen directory |

### Legacy backup conversions completed (2026-12-23)

- **Uptime Kuma**: 6 legacy `kuma.db.bak*` snapshots verified with `PRAGMA quick_check=ok`, converted to `Backups/uptime-kuma/legacy/kuma_<timestamp>.tar.zst` + `.sha256`; originals removed only after content-hash and archive verification. Conversion log: `/home/ubuntu/Backups/uptime-kuma/legacy/CONVERSION_LOG.txt`.
- **AI Gateway**: 5 legacy `gateway.db.bak*` snapshots verified with `PRAGMA quick_check=ok`, converted to `micro-1:/home/ubuntu/Backups/ai-gateway/legacy/gateway_<timestamp>.tar.zst` + `.sha256`; originals removed only after verification. Conversion log: `/home/ubuntu/Backups/ai-gateway/legacy/CONVERSION_LOG.txt` on `micro-1`.
- **Paperclip**: all older completed `.sql.gz` conversions standardised to 30 `.sql.zst` archives with sidecars; newest completed backup remains `.sql.gz` (`paperclip-20261223-183329.sql.gz`) for the app's health check. A complete stray `paperclip-20261216-163027.sql` was also converted to `.sql.zst` after SHA-256 content verification. Backup directory reduced from ~2.5 GB to ~676 MB.
- **Workspace archives**: the 12 existing `.tar.zst` archives now have `.sha256` sidecars; all checksums and `zstd -t` checks pass.

---

## 3. Log Retention & Rotation

### Docker container logs

- **Compose default** (applies when containers are next recreated): `json-file` with `max-size: 10m`, `max-file: 3`.
  - Updated compose files on `a1`: `paperclip`, `portainer`, `browser` (`adguard`, `squid`, `docker-socket-proxy`).
  - `a1` `/etc/docker/daemon.json` already defaults to `json-file` `10m × 3` for future containers.
  - `micro-1`: `ai-gateway` and `mailpit` compose updated; `/etc/docker/daemon.json` created with `json-file` `10m × 3`.
  - `micro-2`: `koel` compose updated; `/etc/docker/daemon.json` created with `json-file` `10m × 3`.
  - Running legacy containers with empty log config were **not** recreated to avoid service disruption. Their logs are bounded by the hourly trim safety net below.
- **Legacy log trim safety net** (all three hosts): `/usr/local/bin/trim-unbounded-docker-logs.sh` via `docker-log-trim.timer` hourly at `:00`.
  - Only touches running containers without an explicit `max-size` setting.
  - Truncates active logs larger than **50 MiB** in place (no container restart).
  - Logs to `/var/log/docker-log-trim.log`; script fails safe if Docker inspect/truncate fails.
- **Note**: `/etc/docker/daemon.json` default log limits on `micro-1`/`micro-2` take effect for new containers after Docker reload/restart; the trim timer covers existing containers until recreation.

### Host, agent, and service logs

- **`a1` `/etc/logrotate.d/firm-agent-logs`** (daily via `logrotate.timer`, `maxsize 20M`, `rotate 7`, `compress`, `delaycompress`, `copytruncate`):
  - `/var/log/oracle-cloud-agent/{agent,updater}.log` and plugin logs.
  - Docker `ff-*` workspace volume agent logs: OpenCode and Antigravity CLI logs.
  - Squid logs: `/home/ubuntu/Workspace/browser/squid/logs/*.log` (kept in the root block so it does not require `su proxy` traversal of `/home/ubuntu`).
  - Host Ubuntu OpenCode and Antigravity CLI logs (dedicated `su ubuntu ubuntu` block).
  - Paperclip home OpenCode logs (dedicated `su paperclip paperclip` block).
- **`micro-1`, `micro-2` `/etc/logrotate.d/firm-agent-logs`** (weekly via `logrotate.timer`, `maxsize 20M`, `rotate 4`, `compress`, `copytruncate`): Oracle Cloud Agent logs.
- **Docker Mailserver (DMS) on `a1`**:
  - Config: `/home/ubuntu/Workspace/authelia/data/dms/logrotate-maillog` (daily, `maxsize 50M`, `rotate 7`, `compress`, `copytruncate`).
  - Mounted read-only into the compose definition for future recreation (`/etc/logrotate.d/maillog`); currently copied into the live `mailserver` container at `/etc/logrotate.d/maillog`.
  - Old large `mail.log.1` compressed; `mail-logs` reduced from ~357 MB to ~57 MB.

### systemd-journald caps

- **`a1`** `/etc/systemd/journald.conf.d/99-size.conf`: `Storage=persistent`, `SystemMaxUse=512M`, `SystemKeepFree=1G`, `MaxRetentionSec=30day` (retains incident/audit evidence).
- **`micro-1` / `micro-2`** `/etc/systemd/journald.conf.d/99-size.conf`: `SystemMaxUse=256M`, `SystemKeepFree=1G`, `MaxRetentionSec=14day`.

---

## 4. Verification & Restore Quick Reference

```bash
# Verify a standard archive and its sidecar
zstd -t -q /path/to/archive.tar.zst
sha256sum -c /path/to/archive.tar.zst.sha256

# Verify a latest symlink by resolving first
zstd -t -q "$(readlink -f /path/to/archive_latest.tar.zst)"

# Restore a user workspace (verifies checksum, stops ff-<user>, extracts, restarts)
sudo /usr/local/bin/restore-user-workspace.sh <username> [/path/to/archive.tar.zst]

# Restore a Paperclip SQL dump to PostgreSQL (run in the Paperclip DB context)
zstd -dc /path/to/paperclip-<UTC>.sql.zst | psql <dbname>

# Extract a SQLite snapshot archive (inspect before replacing live data)
zstd -dc /path/to/kuma_<UTC>.tar.zst | tar -x -C /tmp/kuma-restore
```

Manual offsite refresh: `sudo systemctl start frozen-backup-sync.service` and check `/var/log/frozen-backup-sync.log`, then verify on `micro-2` with `sha256sum -c`. Manual full backup integrity audit: verify all non-symlink archives with `find ... -type f -name '*.zst' -exec zstd -t -q {} \;` and all `.sha256` sidecars with `sha256sum -c`.

### Operational notes

- **Paperclip health check compatibility**: `/home/ubuntu/Workspace/paperclip/server.mjs` only recognises `*.sql.gz` for its latest-backup health check. The newest completed `.sql.gz` must remain untouched; do not delete or convert it. Older completed dumps are converted to `.sql.zst`.
- **Legacy `*.bak*` config backups** (compose/config files, Kuma DB pre-conversion copies already archived, etc.) are preserved unless explicitly audited separately; they are not part of the active backup rotation.
- **Do not run destructive Docker cleanup** (`docker system prune`, volume removal) or delete running services' data while backup verification is in progress.
