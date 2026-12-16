# Docker Compose Services

## Location: `/home/ubuntu/Workspace/authelia/docker-compose.yml`

### Service: `authelia`
- **Image**: `authelia/authelia:latest`
- **Container Name**: `authelia`
- **Restart Policy**: `unless-stopped`
- **Exposed Port**: `9091`
- **Environment Variables**:
  - `DATABASE_TYPE=sqlite3`
  - `SQLITE3_DATABASE=/config/authelia.db`
  - `JWT_SECRET` (random - needs rotation)
  - `COOKIE_SAME_SITE=lax`
  - `LOG_LEVEL=info`
- **Volumes**: `./config:/config`, `./data:/data`
- **Dependencies**: `redis`

### Service: `redis`
- **Image**: `redis:7-alpine`
- **Container Name**: `authelia-redis`
- **Restart Policy**: `unless-stopped`
- **Command**: `["redis-server", "--save", "", "--appendonly", "no", "--maxmemory", "256mb", "--maxmemory-policy", "allkeys-lru"]`
- **Purpose**: Bounded 256 MiB LRU Redis cache for Authelia sessions
- **Exposed Port**: `6379/tcp`

### Service: `mailpit` *(Offloaded to `micro-1`: `/home/ubuntu/mailpit/docker-compose.yml`)*
- **Image**: `axllent/mailpit:latest` (`v1.35.0`)
- **Container Name**: `mailpit` on `micro-1` (`100.100.224.19`)
- **Restart Policy**: `unless-stopped`
- **Environment Variables**:
  - `MP_DATABASE=/data/mailpit.db`
  - `MP_SMTP_BIND_ADDR=0.0.0.0:1025`
  - `MP_UI_BIND_ADDR=0.0.0.0:8025`
  - `MP_MAX_MESSAGES=5000`
- **Volumes**: `./data:/data`
- **Exposed Ports (Tailscale + localhost)**: `100.100.224.19:1025` (SMTP), `100.100.224.19:8025` (Web UI)

### Service: `ai-gateway` *(Hosted on `micro-1`: `/home/ubuntu/ai-gateway/docker-compose.yml`)*
- **Image**: Built from `/home/ubuntu/ai-gateway/Dockerfile` (`python:3.12-slim`)
- **Container Name**: `ai-gateway` on `micro-1` (`100.100.224.19`)
- **Memory Limit / Logging**: `256m` RAM limit; `json-file` `15m` x `3` rotation
- **Volumes**: `./data:/data` (`gateway.db` SQLite), `./app:/app`
- **Exposed Ports**: `100.100.224.19:4000` -> proxied at `https://ai.rohan.run.place/` (`/v1` OpenAI API + Parallel Search MCP `web_search`)
- **Runbook**: [../6-services/ai-gateway/README.md](../6-services/ai-gateway/README.md)

### Service: `snappymail`
- **Image**: `djmaze/snappymail:latest`
- **Container Name**: `snappymail`
- **Restart Policy**: `unless-stopped`
- **Exposed Port**: `8888`
- **Volumes**: `./data/snappymail:/snappymail/data`
- **Dependencies**: `mailpit`
- **Purpose**: Webmail client with interactive compose

### Service: `nginx` (authelia-nginx)
- **Image**: `nginx:alpine`
- **Container Name**: `authelia-nginx`
- **Restart Policy**: `unless-stopped`
- **Ports**: `80:80`, `443:443`
- **Volumes**: 
  - `./nginx/default.conf:/etc/nginx/conf.d/default.conf:ro`
  - `./nginx/ssl:/etc/nginx/ssl:ro`
- **Dependencies**: `authelia`, `mailpit`, `snappymail`
- **Purpose**: Reverse proxy with SSL termination and Authelia SSO

## Startup Script
- **Location**: `/home/ubuntu/Workspace/authelia/start.sh`
- **Command**: `docker compose up -d`
- **Wait**: 3 seconds then `docker compose ps`
- **URLs provided**: 
  - Web Portal: `https://auth.rohan.run.place`
  - Health check: `https://auth.rohan.run.place/api/health`
  - Default users: `admin`, `user`