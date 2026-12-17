# Email, SMTP & Webmail Guide

## 1. Overview & Architecture

The homelab provides a private, multi-user email and webmail solution integrated directly with LLDAP and Authelia SSO.

```
       [External Clients / Thunderbird]
          (Connecting via Tailscale)
               │                 │
               ▼                 ▼
          IMAPS (993)       SMTPS (465)
               │                 │
       ┌───────┴─────────────────┴───────┐
       │   Docker-Mailserver (a1)        │
       │   - Dovecot (IMAP Storage)      │
       │   - Postfix (SMTP Routing)      │
       │   - Fail2ban (Active Defense)   │
       │   - Guardrail Recipient Check   │
       └───────────────┬─────────────────┘
                       │
                       ▼ (Internal Docker Network)
       [SnappyMail Multi-User Webmail]
          https://mail.rohan.run.place
          (Protected by Authelia SSO & TLS 1.3)
```

---

## 2. Enterprise Zero-Trust Network Posture

To protect against public internet brute-force attacks, port scanners, and spambots:
- **Public Internet Exposure (0.0.0.0/0):**
  - **80/tcp** (HTTP redirect to HTTPS)
  - **443/tcp** (HTTPS reverse proxy for Webmail and Authelia SSO)
  - **All raw mail ports (25, 465, 587, 993) are FILTERED and dropped by OCI cloud firewall.**
- **Tailscale Encrypted Access (100.64.0.0/10):**
  - **993/tcp** (IMAPS) & **465/tcp** (SMTPS) are accessible exclusively over Tailscale.
  - Fail2ban is active on the host with jails for `dovecot`, `postfix`, and `custom` to ban malicious authentication attempts.

---

## 3. Thunderbird Autoconfiguration

Thunderbird automatically discovers server settings using standard autoconfig protocols:
- `http://autoconfig.rohan.run.place/mail/config-v1.1.xml`
- `https://mail.rohan.run.place/.well-known/autoconfig/mail/config-v1.1.xml`
- `http://autodiscover.rohan.run.place/autodiscover/autodiscover.xml`

When setting up your account in Thunderbird over Tailscale:
- **Incoming (IMAP):** `mail.rohan.run.place` on port **993** (SSL/TLS, Normal Password)
- **Outgoing (SMTP):** `mail.rohan.run.place` on port **465** (SSL/TLS, Normal Password)

---

## 4. Mail Guardrails & Outbound Delivery

### Recipient Verification Guardrail
- Configured in `/home/ubuntu/Workspace/authelia/data/dms/config/postfix-main.cf`:
  ```ini
  smtpd_recipient_restrictions = reject_non_fqdn_recipient, reject_unknown_recipient_domain, reject_unlisted_recipient, permit_sasl_authenticated, permit_mynetworks, reject_unauth_destination
  ```
- **Effect:** During the SMTP `RCPT TO` handshake, Postfix queries LLDAP. If an address (e.g. `somerandomdude@rohan.run.place`) does not exist, the client is immediately rejected with:
  `550 5.1.1 <...>: Recipient address rejected: User unknown in virtual mailbox table`.

### Outbound Internet Mail (Gmail, etc.)
- **Oracle Cloud Restriction:** OCI blocks outbound TCP port 25 across all compute tenancies. Direct delivery to foreign MX servers on port 25 will time out.
- **Solution:** Outbound external email must be routed via an authenticated SMTP relay on port 587 (e.g., Brevo, SendGrid, Amazon SES, or Gmail App Password via `RELAY_HOST` in docker-mailserver).

---

## 5. Webmail & Avatars (SnappyMail)

- **Webmail URL**: [https://mail.rohan.run.place](https://mail.rohan.run.place) (also [https://webmail.rohan.run.place](https://webmail.rohan.run.place))
- **SSO Integration**: Protected by Authelia SSO. Users log in with their LLDAP credentials.
- **Avatars Plugin**: Enabled in `application.ini` (`enabled_list = "avatars"`).
- **Avatar Storage**: Synchronized by `homelab-sync-avatars` from LLDAP into:
  - `/home/ubuntu/Workspace/authelia/data/snappymail/_data_/_default_/avatars/{email}.jpeg`
  - `/home/ubuntu/Workspace/authelia/data/snappymail/_data_/_default_/avatars/{sha1}.jpeg`

---

## 6. Mailpit (`micro-1`) & Unlimited Catch-All Subdomain / Trial Email Strategy

- **Mailpit Location:** Hosted on **`micro-1` (`100.100.224.19`)** on port `1025` (SMTP) and `8025` (UI), proxied at `https://mailpit.rohan.run.place/`. Stores up to `5,000` messages in `/home/ubuntu/mailpit/data/mailpit.db` (`API`: `/api/v1/messages`).
- **Cloud Firewall Constraint (All 3 Nodes):** `a1` (`130.210.25.74`), `micro-1` (`92.4.81.80`), and `micro-2` (`137.23.46.40`) all reside on `AS31898 Oracle Corporation`, where raw internet port `25/tcp` is blocked.
- **Recommended Catch-All Architecture (HTTPS 443):**
  - Rather than direct MX -> port `25` (which OCI drops) or exposing `@rohan.run.place` LLDAP mailboxes to trial-signup anti-abuse flags, terminate MX on **Cloudflare Email Routing** (`* @ <isolated-domain>` catch-all) and use a **Cloudflare Email Worker** to `POST` raw MIME emails over `HTTPS (443)` into Mailpit on `micro-1` (`127.0.0.1:1025`).
  - Keep `docker-mailserver` (`@rohan.run.place`) strictly LLDAP-backed with `reject_unlisted_recipient`.

---

## 7. Standard Way to Send & Handle Mail from AI Agents (`firm-mail` & Mail Bridge)

AI agents across the firm (both Paperclip agents and host OpenCode/CLI sessions) have a **single standard CLI**: `/usr/local/bin/firm-mail`.

### Architecture
- **Inbound Mail Bridge (`homelab-agent-mail-bridge.service`)**: Polls every Paperclip agent's Dovecot IMAP mailbox (`127.0.0.1:993`, master user `firm-bridge`) every 10 seconds, saves attachments under `/home/paperclip/mail-attachments/<agent>/`, and creates or threads `[Email]` issues in Paperclip (`http://172.30.0.7:3100`).
- **Paperclip Agent Runtime (group `paperclip`)**: Has read/reply/send access via `firm-mail`:
  ```bash
  firm-mail whoami
  firm-mail inbox --unread --limit 20
  firm-mail read <uid>
  firm-mail reply <uid> --body "Response text" [--attach /path/to/file] [--reply-all]
  firm-mail send --to colleague@rohan.run.place --subject "..." --body "..." [--attach /path/to/file]
  ```
- **Host / OpenCode CLI Sessions (`admin`, `rohan`, `ubuntu`, `opc`)**: Host users do not have read access to `/etc/firm-mail/config.json` credentials. When a non-privileged user runs `firm-mail send`, it invokes `sudo -n /usr/local/sbin/firm-mail-host-send`, which:
  1. Maps `SUDO_USER` strictly to their corporate `@rohan.run.place` address (`admin`/`ubuntu`/`opc` -> `admin@rohan.run.place`, `rohan` -> `rohan@rohan.run.place`).
  2. Drops privileges to the caller's UID/GID while reading `--body-file` / `--attach` files so host users cannot read restricted root files.
  3. Submits over authenticated **SMTPS (`127.0.0.1:465`)**, printing JSON telemetry and failing non-zero on any SMTP error.
- **Standard Host Command:**
  ```bash
  firm-mail send --to it-admin-agent@rohan.run.place --subject "Report" --body-file /tmp/report.md --attach /tmp/report.md
  ```

### Active Agent Addresses & Aliases (`postfix-virtual.cf`)
- `ceo@rohan.run.place` (aliases: `elizabeth@`, `elizabeth-sinclair@`) -> Elizabeth Sinclair
- `hr@rohan.run.place` (aliases: `jennifer@`, `jennifer-walters@`) -> Jennifer Walters
- `it@rohan.run.place` (aliases: `michael@`, `michael-o-connor@`, `it-agent@`) -> Michael O'Connor
- `george@rohan.run.place` -> George
- `it-admin-agent@rohan.run.place` -> IT Admin Agent
- `it-operations-agent@rohan.run.place` -> IT Operations Agent
- `infra-maintenance-agent@rohan.run.place` -> Infra Maintenance Agent
- `user-onboarding-agent@rohan.run.place` -> User Onboarding Agent

### Direct Python SMTPS Fallback (Automated Services)
For standalone Python bots without `firm-mail`, authenticate to **SMTPS `465`** (never plaintext port `25` and **never** `/usr/bin/mailmail3`, which ignores `-s` and exits `0` silently on STARTTLS errors):
```python
import smtplib, ssl
from email.message import EmailMessage

msg = EmailMessage()
msg["From"], msg["To"], msg["Subject"] = "admin@rohan.run.place", "it-admin-agent@rohan.run.place", "Alert"
msg.set_content("Body text")
ctx = ssl.create_default_context()
with smtplib.SMTP_SSL("127.0.0.1", 465, context=ctx) as s:
    s.login(smtp_user, smtp_pass)
    s.send_message(msg)
```

### Professional Email Formatting & Tone Standard
- `firm-mail` (`firm_mail_lib.format_markdown_email_html`) automatically converts standard Markdown (`###` headings, `- ` bullets, **bold**, inline `code`) into polished `multipart/alternative` corporate HTML + plain-text emails with a clean `Rohan Run Place` header, ticket badge (`ROH-XX`), and standardized signature.
- Every AI agent must structure outbound emails and replies professionally:
  1. Salutation (`Hi <Name>,` / `Hello <Team>,`),
  2. Executive summary / resolution status up front,
  3. Structured Markdown headings & bulleted findings/verification evidence (no raw JSON dumps),
  4. Polite sign-off (`Best regards,` + Name, Role, and `@rohan.run.place` email).
- **Mailpit BCC Mirroring (`always_bcc`):** Postfix inside `mailserver` mirrors all inbound/outbound messages (`mailpit.internal`) directly to `micro-1` (`smtp:[100.100.224.19]:1025`) in `user-patches.sh`.
