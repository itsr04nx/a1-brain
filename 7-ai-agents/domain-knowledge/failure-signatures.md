# Failure Signatures → Cause → Safe Fix

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

Read the signature before acting. The right fix is usually one command, not a restart
of the stack.

| Signature | Most likely cause | Safe action |
|---|---|---|
| `connect ECONNREFUSED 172.18.0.5:6379`, redis container **Up** | Redis bound to `127.0.0.1` inside the container | Verify `docker exec authelia-redis netstat -tln` shows `0.0.0.0:6379`; if not, **escalate** (config edit under change control) |
| `host not found in upstream "authelia"` in nginx logs | `authelia` not running / not on the network when nginx started | Start `authelia`, then `docker compose up -d nginx` (single service) |
| `502 Bad Gateway` on every app | nginx up, upstream (`authelia`/app) down | Identify the upstream from the nginx log line, fix that container only |
| `500` on every app, Authelia logs show Redis errors | session store unreachable | Same as row 1 |
| `403` / `302` from `https://auth.rohan.run.place/` | **Normal** — not logged in | Do nothing. Never treat 4xx as "stale upstream" |
| `port 80: bind: address already in use` | a second nginx owns `:80` | Find the owner (`ss -lntp`), stop the duplicate; do not restart in a loop |
| container exit `137` | OOM-killed | Check `docker inspect .State.OOMKilled`, memory limits, `docker stats` |
| monitor `DOWN` with `ECONNREFUSED <old IP>` but service healthy | monitor pinned to a container IP | Fix the monitor to use the **DNS name**, not an IP |
| `No space left on device` / disk > 90% | browser-profile volumes, images | `docker image prune`, profile cleanup; **archive journal first** |
| load average ≫ vCPU, many `opencode serve` | agent fleet concurrency | Reduce concurrency; do not "fix" by restarting Paperclip mid-incident |
| repeating alert for the same target every minute | alert re-fire, not a new incident | Comment on the existing issue; do not open another one |

## Verification (two signals, always)

```bash
docker ps -a --filter name=<container>
docker logs --since 10m <container> 2>&1 | tail -40
curl -sk -o /dev/null -w '%{http_code}\n' https://auth.rohan.run.place/
docker exec authelia-redis netstat -tln
```
