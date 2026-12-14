# Mail Troubleshooting

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

| Symptom | Check | Fix |
|---|---|---|
| Mail not delivered | `docker logs --since 15m mailserver`; `postqueue -p` | clear queue, check DNS/PTR, do not restart blindly |
| 535 auth failure | account exists in `postfix-accounts.cf`; password | human must reset password |
| Webmail 502 | `docker ps` for `snappymail` | `docker start snappymail` |
| Agent mail not reaching Paperclip | `systemctl status homelab-agent-mail-bridge`; bridge DB | restart the bridge service only |
| `firm-mail` exit 0 but nothing sent | check `firm-mail whoami` and Sent folder | use the CLI, never `mailmail3` |
| Incident mail duplicated | thread ledger cooldown | expected: `suppressed:` exits 0 |

## Verification

```bash
docker exec mailserver postqueue -p
firm-mail whoami
curl -sk -o /dev/null -w '%{http_code}\n' https://mail.rohan.run.place/
```
