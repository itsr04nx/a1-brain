# Architecture Topology & Request Flow

# Homelab Architecture & System Blueprint

> **Node**: `a1.rohan.run.place` (`130.210.25.74`)  
> **Internal Network**: Docker Bridge (`authelia_default`)  
> **Security Model**: Reverse Proxy + Zero-Trust Single Sign-On (SSO) + Isolated Tenant Mailboxes

---

## 1. System Topology & Request Flow

```
                                  [ Internet / User / Browser / Thunderbird ]
                                                      │
                            ┌─────────────────────────┴─────────────────────────┐
                            │ (Ports 80, 443)                                   │ (Ports 993, 587, 465)
                            ▼                                                   ▼
                ┌───────────────────────┐                           ┌───────────────────────┐
                │     authelia-nginx    │                           │       mailserver      │
                │  (Reverse Proxy / SSL)│                           │ (Dovecot 2.4/Postfix) │
                └───────────┬───────────┘                           └───────────┬───────────┘
                            │                                                   │
            ┌───────────────┼──────────────────────────────┐                    │
            │               │                              │                    │
            ▼ (SSO Verify)  ▼                              ▼                    │
    ┌───────────────┐ ┌───────────────┐            ┌───────────────┐            │
    │    authelia   │ │  snappymail   │            │   Protected   │            │
    │  (SSO & OIDC) │ │   (Webmail)   │            │ App Endpoints │            │
    └───────┬───────┘ └───────┬───────┘            │(Cockpit, IDE) │            │
            │                 │                    └───────────────┘            │
            │ (User Bind)     │ (IMAPS :993 / SMTPS :465)                       │
            ▼                 └─────────────────────────────────────────────────┤
    ┌───────────────┐                                                           │
    │     lldap     │ ◄─────────────────────────────────────────────────────────┘
    │ (LDAP Engine) │               (LDAP Userdb/Passdb Search)
    └───────┬───────┘
            ▼
    ┌───────────────┐
    │   users.db    │
    │   (SQLite)    │
    └───────────────┘
```

---

## 2. Service Matrix & Container Inventory

| Container Name | Base Image | Internal Port | Exposed Host Port | Purpose |
| :--- | :--- | :--- | :--- | :--- |
| `authelia-nginx` | `nginx:alpine` | 80, 443 | 0.0.0.0:80, 0.0.0.0:443 | SSL Termination, Subdomain Routing, Authelia Auth Subrequests |
| `authelia` | `authelia/authelia:latest` | 9091 | Internal only | Single Sign-On, Multi-Factor Auth, Session Manager, OIDC Provider |
| `authelia-redis`| `redis:7-alpine` | 6379 | Internal only | In-memory session store & token cache for Authelia |
| `lldap` | `nitnelave/lldap:latest` | 3890, 17170 | Internal only | Lightweight LDAP directory service & Web administration UI |
| `mailserver` | `mailserver/docker-mailserver`| 993, 587, 465 | 993 (IMAPS), 587 (SMTP), 465 (SMTPS) | Dovecot v2.4 IMAP IDLE engine + Postfix SMTP Submission engine |
| `snappymail` | `djmaze/snappymail:latest` | 8888 | Internal only | Modern webmail client connecting to `mailserver` via IMAPS/SMTPS |
| `mailpit` | `axllent/mailpit:latest` | 1025, 8025 | 0.0.0.0:1025, 8025 (via Nginx)| Dev catch-all SMTP sink & message inspection viewer |
| `openhands-app` | `openhands:latest` | 3000 | 100.72.142.64:3000 | Autonomous AI development agent |

**Host-level (non-container) services**:
- `opencode.service` (systemd, user `ubuntu`): `opencode serve --service --port 4096 --hostname 0.0.0.0`, v2.2.5. Reachable from Docker networks at `172.30.0.1:4096`; ufw allows 4096 only from `172.16.0.0/12`, never the public internet.

---

## 3. Authentication & Directory Pipeline

1. **LLDAP as Single Source of Truth**:
   - Base DN: `dc=rohan,dc=run,dc=place`
   - Users are created under `ou=people,dc=rohan,dc=run,dc=place`.
   - Groups are created under `ou=groups,dc=rohan,dc=run,dc=place`.
   - Core Attributes: `uid` (username), `mail` (primary email), `displayName` (full name).

2. **Authelia SSO Integration**:
   - Authelia queries LLDAP via LDAP protocol on port 3890.
   - User Filter: `(&(mail=%s)(objectClass=inetOrgPerson))` or `uid=%s`.
   - Access Control Rules:
     - `auth.rohan.run.place` -> Policy: `bypass` (Public login gateway).
     - `user.rohan.run.place`, `users.rohan.run.place`, `mailpit.rohan.run.place` -> Policy: `one_factor`, restricted to `group:admins`.
     - `cockpit`, `openhands`, `mail`, `webmail` -> Policy: `one_factor`, open to all authenticated users.
     - `opencode.rohan.run.place` (workspace instance in `ff-rohan`) -> Policy: `two_factor`, groups `admins`, `opencode`, `ai-dev-core`, `service-accounts`, `agents`, `apps-all`.
     - `opencode-host.rohan.run.place` (A1 host instance) -> Policy: `two_factor`, restricted to `group:admins`; all other users fall through to `default_policy: deny`.

3. **Mailserver Dovecot v2.4 LDAP Integration**:
   - `ACCOUNT_PROVISIONER=LDAP`
   - Passdb Filter: `(&(objectClass=inetOrgPerson)(|(mail=%{user})(uid=%{user})))`
   - Userdb Filter: `(&(objectClass=inetOrgPerson)(|(mail=%{user})(uid=%{user})))`
   - Passdb Attrs: `mail=user`
   - Userdb Attrs: `mail=user,=uid=5000,=gid=5000`
   - Authentication Mechanism: Direct LDAP Bind (`DOVECOT_AUTH_BIND=yes`).

4. **LLDAP web UI auth endpoints (nginx routing)**:
   - `POST /auth/opaque/register/{start,finish}` is the OPAQUE password registration used by **both** password change and user creation. nginx must send `/auth/opaque/`, `/auth/simple/`, and `/auth/reset/` **directly to `lldap:17170`**, exactly like `/api/`.
   - These paths must never fall through to the SSO bridge on `172.18.0.1:17171`. The bridge is a catch-all: any path it does not explicitly handle is answered with the LLDAP HTML shell and `HTTP 200`. The browser's OPAQUE client then received HTML instead of a registration response and aborted with `Could not initiate password change`; user creation left a row with `password_hash = NULL` (symptom: "Could not parse error" after create, account cannot log in).
   - Diagnosis signature: nginx shows `POST /auth/opaque/register/start 200` with **no** matching `register/finish` ever.
   - `/auth/refresh` and `/auth/logout` intentionally stay on the bridge: it mints the SSO token that LLDAP accepts.
   - Repairing an account created before the fix: `docker exec lldap /app/lldap_set_password --base-url http://localhost:17170/ --token <admin-jwt> --username <user> --password <pw>` (native OPAQUE client, works where the WASM UI failed), then add missing groups via GraphQL `addUserToGroup(userId: "...", groupId: N)`.

---

## 4. Mailbox Separation & Multi-Tenancy Architecture

- **Private Storage Isolation**:
  - Virtual mailboxes are stored on disk at:
    ```
    /var/mail/rohan.run.place/<username>/
    ```
  - Each user has their own private Maildir hierarchy (`cur/`, `new/`, `tmp/`, `.Sent/`, `.Drafts/`, `.Trash/`).
  - No user can access or view another user's emails.
- **Client Access**:
  - **SnappyMail Webmail**: `https://mail.rohan.run.place/` connects via internal Docker network directly to `mailserver:993` (SSL/TLS).
  - **Thunderbird Mobile / Desktop**: Connects via public internet or Tailscale to `mail.rohan.run.place:993` (SSL/TLS) and `mail.rohan.run.place:587` (STARTTLS).
- **Developer Trap (Mailpit)**:
  - Mailpit runs on port 1025 for internal applications requiring dummy email delivery (e.g., Authelia password resets, test notifications).
  - Web UI at `https://mailpit.rohan.run.place/` is strictly locked behind Authelia `group:admins`.


