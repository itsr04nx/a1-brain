# Authelia Stack — Architecture

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

| Container | Address | Role |
|---|---|---|
| `authelia-nginx` | `172.18.0.4`, `172.30.0.2` | TLS termination, vhost routing, forward-auth |
| `authelia` | `172.18.0.2` | SSO decisions, sessions, 2FA/passkeys |
| `authelia-redis` | `172.18.0.5` | session store (`:6379`, password required) |
| `lldap` | `172.18.0.7` | users/groups, source of truth |
| `snappymail` | `172.18.0.8` | webmail (depends on mailserver) |
| `mailserver` | `172.18.0.6` | IMAP/SMTP |

Startup: `redis → lldap → authelia → nginx`. Nginx resolves `authelia` at start; if
Authelia is not up it exits with `host not found in upstream "authelia"`.

Config:
- `/home/ubuntu/Workspace/authelia/docker-compose.yml`
- `/home/ubuntu/Workspace/authelia/config/configuration.yml`
- `/home/ubuntu/Workspace/authelia/nginx/default.conf`

## Request path

```
client → nginx :443 → auth_request /api/authz/forward-auth → authelia :9091
                     → session lookup in redis :6379
                     → allow / redirect to https://auth.rohan.run.place/
```
