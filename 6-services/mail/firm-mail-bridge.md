# Agent Mail Bridge (`firm-mail`)

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

Agents send and receive corporate mail through `/usr/local/bin/firm-mail`, backed by
`firm_mail_lib` and the bridge database `/var/lib/firm-mail-bridge/bridge.db`.
Inbound mail is polled every 10 s by `homelab-agent-mail-bridge` and turned into a
Paperclip `[Email]` task for the right agent.

```bash
firm-mail whoami
firm-mail inbox --unread --limit 20
firm-mail read <uid>
firm-mail reply <uid> --body "..." [--attach file]
firm-mail send --to x@rohan.run.place --subject "..." --body "..."
```

Incident notifications use `firm-incident-mail` instead (HTML template, threading,
suppression).

## Rules

- Never use `/usr/bin/mailmail3` or unauthenticated port 25.
- Never email another agent just to acknowledge.
- Attachments land in `/home/paperclip/mail-attachments/`.
- The bridge maps `Message-ID` → Paperclip issue in `thread_map`; keep replies in-thread.
