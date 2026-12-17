# Homelab Repo Explorer

> **Owner:** IT Operations · **Last reviewed:** 2026-12-17

## Overview

A GitHub-style code browser, history viewer, and live services portal for the homelab repositories. Served at `https://repo.rohan.run.place`.

## Service Details

- **Container/Port**: Runs on host `a1` at `172.18.0.1:17178` (host network namespace)
- **Process**: Python Flask app (`/home/ubuntu/Workspace/repo-explorer/app.py`)
- **Systemd Unit**: `homelab-repo-explorer.service`
- **Dependencies**: Requires `docker.service`, network-online
- **Environment**:
  - `REPO_EXPLORER_BIND=0.0.0.0`
  - `REPO_EXPLORER_PORT=17178`
  - `GH_CONFIG_DIR=/home/ubuntu/.config/gh`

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
