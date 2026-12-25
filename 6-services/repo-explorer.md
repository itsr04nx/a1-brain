# Homelab Repo Explorer

> **Owner:** IT Operations · **Last reviewed:** 2026-12-23

## Overview

A GitHub-style code browser, history viewer, and live services portal for the homelab repositories. Served at `https://repo.rohan.run.place`.

Features:
- Code browser with syntax highlighting, blame, and diff views
- Commit history and contributor analytics
- Live production services matrix with health probes
- GitHub uplink (issues/PRs) integration
- **GitHub-Actions-style workflow monitor** (`/actions`, `/actions/<id>`, `/repo/<id>/actions`) for `firm-doc-hook` doc-sync pipeline — per-repo tab, pipeline steps & console log viewer

## Service Details

- **Container/Port**: Runs on host `a1` at `172.18.0.1:17178` (host network namespace)
- **Process**: Python Flask app (`/home/ubuntu/Workspace/repo-explorer/app.py`)
- **Systemd Unit**: `homelab-repo-explorer.service`
- **Dependencies**: Requires `docker.service`, network-online, `firm-doc-hook-dispatch.timer` (for Actions data)
- **Environment**:
  - `REPO_EXPLORER_BIND=0.0.0.0`
  - `REPO_EXPLORER_PORT=17178`
  - `GH_CONFIG_DIR=/home/ubuntu/.config/gh`
- **Data Sources**:
  - Git repositories under `/home/ubuntu/Workspace/*`
  - `firm-doc-hook` events DB: `/var/lib/firm-doc-hook/events.db` (SQLite, read-only)
  - Paperclip API: `https://paperclip.rohan.run.place` (for ticket links)

## Nginx Configuration

Ingress via `authelia-nginx` with Authelia SSO protection:

```nginx
# repo.rohan.run.place -> 172.18.0.1:17178
server {
    listen 80; listen [::]:80;
    server_name repo repo.rohan.run.place;
    return 301 https://repo.rohan.run.place$request_uri;
}
server {
    listen 443 ssl http2; listen [::]:443 ssl http2;
    server_name repo.rohan.run.place;
    # ... SSL config ...
    
    location /internal/authelia/authz {
        internal;
        # Authelia authorization subrequest
        proxy_pass http://172.30.0.4:8080/internal/authz;
        # ... headers ...
    }
}
```

## Access Control

Protected by Authelia with standard two_factor policy (see `6-services/authelia/access-control-policies.md`). No one_factor exception configured currently.

## Operations

| Action | Command |
|---|---|
| Start | `systemctl start homelab-repo-explorer` |
| Stop | `systemctl stop homelab-repo-explorer` |
| Restart | `systemctl restart homelab-repo-explorer` |
| Logs | `journalctl -u homelab-repo-explorer -f` |
| Status | `systemctl status homelab-repo-explorer` |

## Health Check

```bash
curl -sk https://repo.rohan.run.place/health
# Expected: 200 OK (after Authelia auth) or 302 to Authelia login
```

## Change Log

- **2026-12-16**: Service created and deployed. systemd unit + nginx config added. Authelia SSO integration configured.
- **2026-12-23**: Added GitHub-Actions-style `/actions` workflow monitor (commit 0e22113). New routes: `/actions`, `/actions/<id>`, `/repo/<id>/actions`, POST `/actions/dispatch`, POST `/actions/<id>/skip`, POST `/actions/<id>/requeue`. New module `repo_explorer/views_actions.py`, stylesheet `static/actions.css`. Reads from `firm-doc-hook` events DB (`/var/lib/firm-doc-hook/events.db`). Dispatcher timer `firm-doc-hook-dispatch.timer` (2m loop, 5m debounce).
- **2026-12-25**: Registered firm-site repo (firm.rohan.run.place) with Kuma monitor #45. Added `firm-site` to `REPOS_REGISTRY` in `repo_explorer/config.py` and `HOOKED_REPOS` in `repo_explorer/views_actions.py`.
