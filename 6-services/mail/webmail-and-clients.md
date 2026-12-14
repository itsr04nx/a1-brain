# Webmail & Mail Clients

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

| Service | URL | Container |
|---|---|---|
| SnappyMail | `https://mail.rohan.run.place/` | `snappymail` (`172.18.0.8`) |
| Autoconfig | `https://autoconfig.rohan.run.place/` | static vhost in nginx |
| Mailpit | `https://mailpit.rohan.run.place/` | `micro-1` |

SnappyMail depends on `mailserver` via IMAP; if webmail is down but IMAP works, the
problem is SnappyMail, not mail delivery.

```bash
curl -sk -o /dev/null -w '%{http_code}\n' https://mail.rohan.run.place/
curl -sk https://autoconfig.rohan.run.place/mail/config-v1.1.xml | head -20
```

## Failure modes

| Symptom | Cause | Fix |
|---|---|---|
| 502 on webmail | SnappyMail container down | `docker start snappymail` |
| login loops | IMAP unreachable / wrong host | check `mailserver:993` |
| certificate warning | nginx cert/SNI | check `nginx -t`, cert expiry |
