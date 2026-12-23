# User Management & Onboarding Guide

## 1. Unified Architecture

All users, mailboxes, single sign-on access, and profile avatars across rohan.run.place are unified under **LLDAP** as the single source of truth.

```
       [LLDAP Interactive Web Dashboard]
       https://user.rohan.run.place
                   │
                   ▼ (LDAP: lldap:3890)
       ┌───────────────────────────┬───────────────────────────┐
       │                           │                           │
       ▼                           ▼                           ▼
[Authelia SSO]              [Docker-Mailserver]         [SnappyMail / Thunderbird]
(auth.rohan.run.place)     (Dovecot + Postfix)         (mail.rohan.run.place)
       │                           │                           │
       ├─ Cockpit Monitoring       ├─ Isolated /var/mail       ├─ Push Notifications (IMAP IDLE)
       ├─ OpenHands AI             ├─ IMAPS Port 993           ├─ Rich-Text Compose & Reply
       ├─ OpenCode Web             └─ SMTPS Port 465           ├─ LLDAP Contact Avatars
       └─ Self-Service Directory                               └─ Private User Inboxes
```

---

## 2. User Directory & Self-Service Portal

- **URL**: [https://user.rohan.run.place](https://user.rohan.run.place) (also [https://users.rohan.run.place](https://users.rohan.run.place))
- **Access Rule**: Accessible to **all authenticated users** via Authelia SSO.
- **Role Separation**:
  - **Standard Users**: Can view their own profile, edit personal details.
  - **Password changes**: self-service only through the LLDAP portal
    (<https://user.rohan.run.place/reset-password/step1>); local `passwd` is
    disabled on the host. See section 5.
  - **Administrators (`lldap_admin` / `admins`)**: Have full access to create users, edit groups, delete accounts, and manage permissions.
- **Default Bootstrap Admin Credentials**:
  - **Username**: `admin`
  - **Password**: `__REDACTED__`

### How to Onboard a New User:
1. Open [https://user.rohan.run.place](https://user.rohan.run.place) and log in.
2. Click **"Users" → "+ Add User"**.
3. Enter:
   - **User ID**: e.g., `alice`
   - **Email**: `alice@rohan.run.place`
   - **Display Name**: `Alice Smith`
   - **Password**: Set an initial password.
4. Click **"Groups"** and add `alice` to:
   - `mail` (access to Webmail).
   - `ai-dev-core` (access to OpenHands and OpenCode).
   - `admins` (only if full administrative rights and user management access are required).
5. **Automated Onboarding Trigger:**
   The `homelab-onboarding.service` systemd daemon automatically:
   - Pre-creates SnappyMail storage directory `/var/lib/snappymail/...` with permissions `82:82` and `770`.
   - Delivers a welcome email to `alice@rohan.run.place` from `onboarding@rohan.run.place` with SSO instructions, portal links, and password self-service directions.
   - Synchronizes any uploaded avatar photo across SnappyMail and Nginx.
6. **MyApps / Selkies Workspace Provisioning:**
   On first login at `https://myapps.rohan.run.place`, `browser-gateway` creates `ff-alice` with the persistent `ff-alice-config` volume. New workspaces are provisioned with real identity automatically:
   - **Username:** `alice` (legacy `abc` remains a same-UID alias for LinuxServer/s6 compatibility)
   - **Hostname:** `alice-workspace`
   - **Home folder:** `/home/alice` (same persistent volume also mounted at `/config`)
   - This is applied by `workspace-identity-init.sh` in `gateway/sessions.py:create_container()`, so existing workspaces get it on their next container recreate without touching volume data.

---

## 3. Automated Onboarding Daemon

- **Service Unit**: `homelab-onboarding.service` (`/etc/systemd/system/homelab-onboarding.service`)
- **Daemon Binary**: `/usr/local/bin/homelab-onboarding-daemon --daemon`
- **Manual Trigger**: `/usr/local/bin/homelab-send-welcome <username>` or `homelab-onboarding-daemon --check-all`
- **State Storage**: `/home/ubuntu/Workspace/authelia/data/onboarding/welcomed_users.json`

---

## 4. Avatar Synchronization

- **Sync Binary**: `/usr/local/bin/homelab-sync-avatars`
- **How it Works**:
  1. Reads `avatar` binary `jpegPhoto` records from LLDAP SQLite database (`users.db`).
  2. Extracts the image data and generates:
     - SnappyMail avatars: `/home/ubuntu/Workspace/authelia/data/snappymail/_data_/_default_/avatars/{email}.jpeg` and `{sha1}.jpeg`.
     - Nginx public endpoints: `/home/ubuntu/Workspace/authelia/nginx/avatars/{username}.jpg` and `{email}.jpg`.
  3. Integrated directly into the onboarding daemon loop for continuous synchronization.

---

## 5. Password Policy & Self-Service Reset

LLDAP is the **only** place a password is stored. Linux authenticates through
SSSD against LLDAP, and local password changes are disabled on `a1`:

- `/usr/bin/passwd` is a non-setuid stub that prints self-service guidance
  (the real binary lives at `/usr/local/sbin/passwd.real`, mode `0700`).
- `/etc/pam.d/common-password` is `password requisite pam_deny.so`, so even
  privileged `pam_chauthtok()` calls fail.
- The local `admin` and `rohan` shadow entries are locked (`!`) so a stale hash
  can never authenticate.

**To change or recover a password**, users go to
<https://user.rohan.run.place/reset-password/step1> ("Forgot password?"). LLDAP
emails a one-time link and writes the new password; SSSD, SSO, mail, and webmail
all follow immediately. Administrators can also set a password in the LLDAP UI.

Authelia's own reset flow does **not** write to LLDAP and must not be used for
recovery. See `Infra/PASSWORD_POLICY_AND_HEALTH.md` for the full runbook.

## 6. Host & Cockpit Administration Credentials

- **Cockpit URL**: [https://cockpit.rohan.run.place](https://cockpit.rohan.run.place) (or `https://100.72.142.64:9091` over Tailscale)
- **Allowed Users**: `ubuntu`, `root` (removed from `disallowed-users`)
- **`ubuntu`**: the only local break-glass account with a local shadow password
  and sudo. Use it only when SSSD/LLDAP is unavailable; it is not an LLDAP user.
- **`root`**: not reachable by password login; use `sudo` from `ubuntu`.

## Firm AI Gateway Access (`ai.rohan.run.place`)
- Grant LLDAP group `ai` (or `ai-dev-core` / `admins`) for portal access to `https://ai.rohan.run.place/` and auto-provisioned `user-<username>` virtual Bearer keys.
- Full usage & API quickstart: [7-ai-agents/ai-gateway-usage-and-api-guide.md](./7-ai-agents/ai-gateway-usage-and-api-guide.md) (`GET https://ai.rohan.run.place/api/guide`).

## LLDAP User Schema Custom Attributes
- **`role`** (`String`, visible, editable): Official job title / role displayed under the user's name across the firm's SSO header badges (`portal`, `whoami`, `db`, `ai`, `jobs`, `ui`). Always seed `role` when creating new users via LLDAP (`https://user.rohan.run.place/`).
- **`persona`** (`String`, visible, editable): Detailed AI agent mandate summary for Paperclip agent accounts.
- **`avatar`** (`JpegPhoto`): User profile photo synced into SnappyMail & WhoAmI.
