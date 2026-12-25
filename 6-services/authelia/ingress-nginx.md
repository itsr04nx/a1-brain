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
- `ai.rohan.run.place`
- `myai.rohan.run.place`

HTTP/2 provides improved performance through:
- **Multiplexing**: Multiple requests can be sent over a single connection, reducing latency
- **Header compression**: HPACK compression reduces overhead for repeated headers
- **Server push**: Allows server to proactively send resources the client is likely to request

## SSE & Chunked Encoding Support

### AI Gateway (`ai.rohan.run.place`)
- **Standard HTTP/2**: Enabled for the main AI Gateway at `100.100.224.19:4000`
- **API routes**: `/v1/chat/completions`, `/v1/models`, `/v1/responses` with standard HTTP/2 multiplexing

### AI Copilot (`myai.rohan.run.place`)
- **HTTP/2 + Chunked encoding**: Enabled for AI Copilot streaming endpoints
- **SSE compatibility**: Optimized for Server-Sent Events with `Connection: keep-alive` and `chunked_transfer_encoding on`
- **Upstream proxy**: Configured for AI Copilot's streaming API at `172.18.0.1:1777`
- **Real-time streaming**: Supports real-time AI responses with proper chunked transfer encoding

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
