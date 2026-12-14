# Redis Session Store (`authelia-redis`)

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

Authelia stores sessions in Redis. Redis must listen on **all container interfaces**;
Authelia connects over the Docker network, not loopback.

## Correct state

```bash
docker exec authelia-redis netstat -tln | grep 6379
# tcp 0 0 0.0.0.0:6379 0.0.0.0:* LISTEN
docker exec authelia-redis redis-cli -a '<password>' ping   # PONG
```

Compose command must contain `--bind 0.0.0.0`.

## The 2026-12-14 failure

`--bind 127.0.0.1` was present in `docker-compose.yml`. Docker recreated the container,
Redis bound to loopback only, and Authelia returned 500s for every app with
`ECONNREFUSED 172.18.0.5:6379`. Duration ~37 min; fixed by restoring `0.0.0.0` and
recreating Redis + Authelia.

## Rules

- `127.0.0.1` inside a container means *that container*. Never use it to reach a peer.
- Changing the bind is a **config change**: snapshot, backup, `docker compose up -d redis`
  (one service), verify, then recreate `authelia` if its connection is stale.
- A monitor's `ECONNREFUSED <ip>:6379` where the IP changed is a monitor bug — use the
  DNS name `authelia-redis`.
