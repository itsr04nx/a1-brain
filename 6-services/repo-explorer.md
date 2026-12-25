# Homelab Repo Explorer

> **Owner:** IT Operations · **Last reviewed:** 2026-12-25

## Overview

A GitHub-style code browser, history viewer, and live services portal for the homelab repositories. Served at `https://repo.rohan.run.place`.

Features:
- Code browser with syntax highlighting, blame, and diff views
- Commit history and contributor analytics
- Live production services matrix with health probes
- GitHub uplink (issues/PRs) integration
- **GitHub-Actions-style workflow monitor** (`/actions`, `/actions/<id>`, `/repo/<id>/actions`) for `firm-doc-hook` doc-sync pipeline — per-repo tab, pipeline steps & console log viewer
- **AI-Powered Code Chat** (`/chat`) — Integrated chat interface for discussing code, asking questions about repositories, and getting AI assistance with code analysis and explanations
- **Firm Code Intelligence API** (`/api/intel/*`) — Sourcegraph-style cross-repo search, symbols, references, correlation & dependency analysis via SQLite FTS5 index
- **MCP Server** (`firm-code-intel-mcp`) — Model Context Protocol server exposing code intelligence tools for AI agents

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
- **Code Intelligence Index**: SQLite database at `/var/lib/firm-code-intel/index.db` with FTS5 search, auto-reindexed every 60 seconds

## Code Intelligence API

The service provides a Sourcegraph-compatible API at `/api/intel/*` for cross-repo code analysis:

- **`GET /api/intel/status`** — Index statistics (repos, files, symbols, entities, last build time)
- **`GET /api/intel/search?q=<query>&limit=<N>`** — Full-text code search with filters (repo:, file:, lang:, type:, case:, /regex/)
- **`GET /api/intel/symbols?q=<name>&repo=<id>&kind=<type>&limit=<N>`** — Find function/class/const definitions
- **`GET /api/intel/refs?symbol=<name>&repo=<id>&limit=<N>`** — Find symbol definitions and references across repos
- **`GET /api/intel/correlate?target=<entity>`** — Cross-correlate repos, symbols, endpoints, domains, ports, services
- **`GET /api/intel/graph`** — Dependency graph showing repo coupling via shared entities

### AI Chat API

The service includes AI-powered code chat endpoints for natural language code assistance:

- **`GET /api/intel/chats`** — List user's chat history
- **`GET /api/intel/chats/<id>`** — Get chat details and messages
- **`POST /api/intel/chat`** — Send message to AI and get response (JSON)
- **`POST /api/intel/chat/stream`** — Send message to AI and get response (SSE stream)
- **`POST /api/intel/chats/<id>/rename`** — Rename chat session
- **`DELETE /api/intel/chats/<id>`** — Delete chat session

## AI-Powered Code Chat

The service includes an integrated chat interface for AI-powered code assistance and discussion:

- **Route**: `/chat` — Main chat interface
- **Features**:
  - Ask questions about code, repositories, and project structure
  - Get AI assistance with code analysis and explanations
  - Discuss code changes and implementation approaches
  - Context-aware responses based on repository content
- **Implementation**: 
  - Module: `repo_explorer/sg_chat.py` (415 lines)
  - Views: Updated in `repo_explorer/views_portal.py`
  - Styling: `static/sg_chat.css` (343 lines)
  - Functionality: `static/sg_chat.js` (228 lines)
- **Access**: Available via the main navigation bar in the repo-explorer interface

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
- **2026-12-25**: Added AI-Powered Code Chat functionality (commit edfba0c). New chat interface at `/chat` with AI assistance for code discussions and analysis. Added `repo_explorer/sg_chat.py` module, updated `repo_explorer/views_portal.py`, and added `static/sg_chat.css` and `static/sg_chat.js` for styling and functionality. Updated `/api/intel/*` API docs to include chat endpoints (`/api/intel/chats`, `/api/intel/chat`, `/api/intel/chat/stream`).