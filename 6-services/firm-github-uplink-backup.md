# Firm GitHub Uplink Backup

> **Owner:** IT Operations · **Last reviewed:** 2026-12-25

## Overview

Automated daily secret-redacted backup service that pushes all 15 firm repositories to public GitHub under the `itsr04nx` organization. The service ensures sensitive information is never exposed by creating sanitized mirrors of repositories containing secrets.

## Features

- **Public Backup**: Pushes 14 clean firm repositories directly to public GitHub (`https://github.com/itsr04nx/<repo>.git`)
- **Secret Sanitization**: For `firm-config-history` (which contains real host config backups), creates a strictly secret-redacted clean mirror and pushes that sanitized version
- **Secret Scanning**: Comprehensive secret scanner gates every push; values are NEVER printed
- **Automated**: Daily scheduled backup via `firm-github-uplink-backup.timer` (runs at 22:00 UTC / 03:30 IST)
- **Skip Mirror Sync**: Added `--skip-mirror-sync` option for faster execution when local repos are already synchronized
- **State Tracking**: Maintains backup state in `/var/lib/firm-github-backup/last-run.json`

## Service Details

- **Service Unit**: `firm-github-uplink-backup.service` (oneshot)
- **Timer Unit**: `firm-github-uplink-backup.timer` (daily at 22:00 UTC)
- **Script**: `/usr/local/bin/firm-github-uplink-backup`
- **State Directory**: `/var/lib/firm-github-backup/`
- **Redacted Mirror**: `/var/lib/firm-repo-mirrors/firm-config-history-public/`

## Secret Protection

The service implements multiple layers of secret protection:

### Secret Rules
- GitHub tokens (`ghp_`, `gho_`, `ghu_`, `ghs_`, `github_pat_`)
- Firm API keys (`sk-firm-[0-9a-f]{16,}`)
- OpenAI/Groq API keys (`sk-(?:proj-)?[A-Za-z0-9]{28,}`, `gsk_[A-Za-z0-9]{20,}`)
- Google API keys (`AIza[0-9A-Za-z_-]{35}`)
- Slack tokens (`xox[baprs]-[0-9A-Za-z-]{20,}`)
- AWS keys (`AKIA[0-9A-Z]{16}`)
- Private keys (RSA, OpenSSH, EC, DSA)
- Password/secret patterns in config files
- **Enhanced**: Improved redaction patterns with better detection and replacement rules

### File Exclusions
- Raw key/cert files (`.key`, `.pem`, `.crt`)
- Environment files (`.env`, `.env.*`)
- Secret/credential files
- Database files (`.db`, `.sqlite`, `.sql`)
- Large files (>512KB)
- Binary files (images, fonts, archives)

## Backup Process

1. **Mirror Sync**: Optional `firm-repo-sync` to update local repositories
2. **Secret Scanning**: Scans all tracked files for secret patterns
3. **Sanitization**: For `firm-config-history`, creates redacted mirror
4. **Repository Management**: Ensures target repos exist and are public
5. **Git Push**: Pushes clean content to GitHub uplink
6. **State Recording**: Records results in `last-run.json`

## Access Control

- **Service Account**: Runs as root (requires access to all repositories)
- **GitHub Authentication**: Uses GitHub CLI with stored credentials
- **Filesystem Access**: Read-only access to all firm repositories

## Operations

| Action | Command |
|---|---|
| Manual Run | `sudo systemctl start firm-github-uplink-backup` |
| **Fast Run** | `sudo systemctl start firm-github-uplink-backup --skip-mirror-sync` |
| Check Timer | `systemctl status firm-github-uplink-backup.timer` |
| View Logs | `journalctl -u firm-github-uplink-backup -f` |
| Check Last Run | `cat /var/lib/firm-github-backup/last-run.json` |

## Health Check

```bash
# Check timer status
systemctl is-active firm-github-uplink-backup.timer

# Check last run results
cat /var/lib/firm-github-backup/last-run.json | jq '.counts'

# Manual test run (dry-run not available, check logs for results)
sudo systemctl start firm-github-uplink-backup
journalctl -u firm-github-uplink-backup -n 20
```

## Configuration

### Environment Variables
- `GH_OWNER`: GitHub organization name (`itsr04nx`)
- `STATE_DIR`: Backup state directory (`/var/lib/firm-github-backup`)
- `REDACTED_MIRROR_ROOT`: Sanitized mirror location (`/var/lib/firm-repo-mirrors/firm-config-history-public`)

### Repository Registry
Uses `REPOS_REGISTRY` from `/home/ubuntu/Workspace/repo-explorer/config.py` to determine which repositories to backup.

## Change Log

- **2026-12-25**: Enhanced secret redaction with improved detection patterns including enhanced private key detection, GitHub token patterns, and API key redaction. Added `--skip-mirror-sync` option for faster execution when local repositories are already synchronized. Updated service configuration to use Python3 and improved error handling.
- **2026-12-25**: Initial deployment. Replaced private repo backup with public sanitized backup approach. Added comprehensive secret redaction and file exclusion rules.

## Related Services

- [Repo Explorer](repo-explorer.md) - Provides repository registry and code intelligence
- [firm-repo-sync](../../7-ai-agents/domain-knowledge/history-and-tools.md) - Optional repository synchronization
- [firm-config-snapshot](../../7-ai-agents/domain-knowledge/history-and-tools.md) - Configuration history management