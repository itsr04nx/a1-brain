# Authelia & Ingress — Index

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

The single most user-visible stack on `a1`: every HTTPS app goes through it.

| Topic | File |
|---|---|
| Components, addresses, startup order | [architecture.md](architecture.md) |
| nginx vhosts, TLS, upstream resolution | [ingress-nginx.md](ingress-nginx.md) |
| Redis as Authelia's session store | [redis-session-store.md](redis-session-store.md) |
| "SSO is down" playbook | [troubleshooting.md](troubleshooting.md) |

```bash
docker ps --format '{{.Names}}\t{{.Status}}' | grep -E 'authelia|redis|lldap'
curl -sk -o /dev/null -w '%{http_code}\n' https://auth.rohan.run.place/
```
