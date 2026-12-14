# Dependency Order & Blast Radius

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

## Start / recover order

1. **Networks** (`homelab-ensure-networks.sh`)
2. **`authelia-redis`** — Authelia stores sessions here; without it every login fails
   with `ECONNREFUSED <redis>:6379`.
3. **`lldap`** — identity source; Authelia cannot authenticate users without it.
4. **`authelia`** — the SSO decision service (`:9091`).
5. **`authelia-nginx`** — TLS + routing; it resolves `authelia` by name at start and
   exits if the name is missing (`host not found in upstream "authelia"`).
6. **`mailserver` → `snappymail`** — webmail depends on IMAP.
7. Everything else (Paperclip, Kuma, browser gateway, jobs).

`docker compose up -d` already orders by `depends_on`; the risk is restarting one
piece of a running chain in the wrong order.

## Blast radius

| you touch | users affected |
|---|---|
| `authelia-nginx` | **all** HTTPS apps |
| `authelia` | **all** logins, sessions |
| `authelia-redis` | **all** logged-in sessions |
| `lldap` | logins, user admin, RBAC sync |
| `mailserver` | mail delivery, IMAP, webmail |
| `snappymail` | webmail only |
| `paperclip` | agents stop; alert intake queues |

## Practical rules

- Restart **one** container, not the project. `docker compose restart nginx` is an
  ingress outage for every app.
- Never `docker compose up -d` from a timer or a "watchdog". Compose reconciles the
  whole project; a drifted compose file becomes an immediate outage (2026-12-14 05:56).
- If you must recreate, use `docker compose up -d <service>` and only after
  `firm-config-snapshot` + a file backup.
- Verify the dependency **from inside**: `docker exec authelia-redis netstat -tln`
  must show `0.0.0.0:6379`, not `127.0.0.1:6379`.
