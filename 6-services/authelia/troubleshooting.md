# "SSO is down" — Playbook

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

## 1. Scope it (60 seconds)

```bash
curl -sk -o /dev/null -w '%{http_code}\n' https://auth.rohan.run.place/   # 200/302/403 = alive
docker ps --format '{{.Names}}\t{{.Status}}' | grep -E 'authelia|redis|lldap|nginx'
docker logs --since 10m authelia-nginx 2>&1 | tail -30
docker logs --since 10m authelia 2>&1 | tail -30
```

| Observed | Go to |
|---|---|
| nginx not running / `host not found in upstream` | start Authelia, then nginx |
| nginx up, Authelia up, 500s | Redis (row below) |
| `ECONNREFUSED …:6379` | [redis-session-store.md](redis-session-store.md) |
| LLDAP down / auth rejects everyone | start `lldap`, verify `user.rohan.run.place` |
| one app 502 only | that app's container, not SSO |

## 2. Fix the smallest thing

- Start a stopped container: `docker start <name>`.
- Recreate one changed service: `docker compose up -d <service>`.
- Do **not** restart the project, do not `docker run`, do not edit config without the
  change ritual.

## 3. Verify (two signals)

```bash
curl -sk -o /dev/null -w '%{http_code}\n' https://auth.rohan.run.place/
docker exec authelia-redis netstat -tln | grep 6379
```

## 4. Record and notify

One `INC-…` file, one `resolved` mail. If our own change caused it, say so.
