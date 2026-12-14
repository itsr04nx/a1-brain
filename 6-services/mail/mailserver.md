# docker-mailserver

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

| Item | Value |
|---|---|
| Container | `mailserver` (`172.18.0.6`) |
| Config | `/home/ubuntu/Workspace/authelia/data/dms/config/` |
| Accounts | `postfix-accounts.cf` (only `admin@`, `user@` are real) |
| Aliases | `postfix-virtual.cf` |
| Ports | 25, 587, 993 |

## Aliases

`it-alerts@rohan.run.place` expands to the human admins (`admin`, `rohan`, `jatin`,
`nargis`, `sadik`, `soham`, `sohamp`, `rohanp`, `jack.r`). Agent mailboxes are separate
(`it@`, `it-admin-agent@`, `it-operations-agent@`, `infra-maintenance-agent@`,
`user-onboarding-agent@`, `ceo@`, `hr@`, `george@`).

## Check

```bash
docker ps --filter name=mailserver
docker exec mailserver postconf -n | head
nc -zv 172.18.0.6 25 587 993
docker logs --since 10m mailserver 2>&1 | tail -30
```

## Rules

- Changing accounts/aliases requires a human; agents must not edit `postfix-*.cf`.
- A restart of `mailserver` interrupts IMAP sessions; prefer `docker exec` checks.
