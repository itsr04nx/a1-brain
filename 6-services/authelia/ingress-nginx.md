# Ingress (`authelia-nginx`)

> **Owner:** IT Operations · **Last reviewed:** 2026-12-25

`authelia-nginx` is the **only** process allowed to bind host `:80` and `:443`. It runs
an `nginx:alpine` image with vhosts from `nginx/default.conf` and forwards auth
decisions to `authelia`.

## HTTP/2 Support

HTTP/2 is enabled for the following domains:
- `auth.rohan.run.place`
- `opencode.rohan.run.place` 
- `koel.rohan.run.place`
- `openhands.rohan.run.place`
- `cockpit.rohan.run.place`

HTTP/2 provides improved performance through:
- **Multiplexing**: Multiple requests can be sent over a single connection, reducing latency
- **Header compression**: HPACK compression reduces overhead for repeated headers
- **Server push**: Allows server to proactively send resources the client is likely to request

## Health

```bash
docker ps --filter name=authelia-nginx
docker exec authelia-nginx nginx -t
curl -sk -o /dev/null -w '%{http_code}\n' https://auth.rohan.run.place/
```

Expected root status: **200** (login page) or 302/401/403. All are healthy.

## Failure modes

| Log line | Meaning | Fix |
|---|---|---|
| `host not found in upstream "authelia"` | Authelia was down at start | start Authelia, then `docker compose up -d nginx` |
| `bind() to 0.0.0.0:80 failed (98: Address already in use)` | another nginx/proxy owns `:80` | `ss -lntp '( sport = :80 )'`, stop the duplicate |
| `502` in access log | upstream app down | fix that app container |
| `upstream timed out` | app slow | check app CPU/memory, not nginx |

## Never

- `docker compose restart nginx` because a probe returned 4xx — that is a login
  challenge, not an outage.
- Recreate the project to "refresh" nginx.
