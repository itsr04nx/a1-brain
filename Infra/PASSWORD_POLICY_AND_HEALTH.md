# Password Policy & Homelab Health Monitoring

> **Host**: `a1` (`a1.rohan.run.place`)
> **Scope**: LLDAP-authoritative Linux passwords, self-service recovery, and the
> HTTP health probes that feed Uptime Kuma / `status.rohan.run.place`.

---

## 1. Password Policy: LLDAP Is Authoritative

Linux logins on `a1` are authenticated against **LLDAP** through **SSSD**
(`/etc/sssd/sssd.conf`). There must never be a second, divergent copy of a user
password in `/etc/shadow`.

| Control | State | Implementation |
| :--- | :--- | :--- |
| Local password changes | **Disabled** | `/usr/bin/passwd` is a non-setuid guidance stub |
| PAM password stack | **Denied** | `/etc/pam.d/common-password` contains only `password requisite pam_deny.so` |
| `admin` local shadow | **Locked** (`!`) | LLDAP `admin` password is the only credential |
| `rohan` local shadow | **Locked** (`!`) | LLDAP `rohan` password is the only credential |
| `ubuntu` local account | **Break-glass only** | Local sudo account, used only if SSSD/LLDAP is unavailable |

### 1.1 `passwd` stub

The original binary is retained at `/usr/local/sbin/passwd.real` (`0700`) for
administrative use. `/usr/bin/passwd` (`0755`, **no setuid bit**) is a POSIX
shell stub that:

- delegates `-S` / `--status` to the real binary (read-only introspection);
- prints the self-service guidance below for every other invocation;
- exits `1`.

```
Local password changes are disabled on this host.

Your password is managed by LLDAP and is kept in sync with Linux
automatically.

To change your password (self-service):
  * LLDAP directory portal : https://user.rohan.run.place
  * Authelia SSO settings : https://auth.rohan.run.place  -> Settings

If your password was compromised, reset it with the "Forgot password?"
link on https://auth.rohan.run.place or from the LLDAP portal above.

Contact a homelab administrator if you are locked out.
```

Files: `Infra/config/passwd/passwd-stub`, `Infra/config/pam/common-password`.

### 1.2 PAM stack

`/etc/pam.d/common-password` is replaced with a single line:

```
password requisite   pam_deny.so
```

This guarantees that even a privileged process calling `pam_chauthtok()` (e.g.
`pamtester <user> chauthtok`) fails. A backup of the original stack is kept at
`/root/common-password.bak.*`.

### 1.3 Why the local accounts were locked

`admin` and `rohan` previously had local shadow hashes that drifted from LLDAP.
Locking them (`usermod -L`) removes the stale hash, so authentication can only
succeed through SSSD. `ubuntu` remains the sole local break-glass account (with
sudo) and is not an LLDAP user.

---

## 2. Password Recovery (Compromised or Forgotten)

**LLDAP is the only write path.** Authelia's "reset password" flow sends mail but
does **not** persist a new password to LLDAP, so it must not be used for account
recovery (see `3-authelia/authelia-configuration.md`).

### 2.1 User self-service reset (preferred)

1. Open <https://user.rohan.run.place/reset-password/step1>.
2. Enter the account email; LLDAP mails a one-time reset link.
3. Set the new password. SSSD picks it up on the next login — Linux, SSO,
   IMAP/SMTP, and webmail all update at once.

Nginx bypasses Authelia for `/reset-password/` on `user.rohan.run.place` so a
locked-out user can reach the reset form without a session.

### 2.2 LLDAP SMTP configuration

Self-service reset is enabled in `Infra/authelia/docker-compose.yml`:

```yaml
- LLDAP_SMTP_OPTIONS__ENABLE_PASSWORD_RESET=true
- LLDAP_SMTP_OPTIONS__SERVER=mail.rohan.run.place
- LLDAP_SMTP_OPTIONS__PORT=587
- LLDAP_SMTP_OPTIONS__SMTP_ENCRYPTION=STARTTLS
- LLDAP_SMTP_OPTIONS__USER=admin@rohan.run.place
- LLDAP_SMTP_OPTIONS__PASSWORD=__REDACTED__
- "LLDAP_SMTP_OPTIONS__FROM=Rohan Directory <no-reply@rohan.run.place>"
- "LLDAP_SMTP_OPTIONS__REPLY_TO=Rohan Homelab <admin@rohan.run.place>"
```

`mail.rohan.run.place` is used instead of the `mailserver` container alias because
its certificate is valid for that name, which STARTTLS verification requires.

### 2.3 Administrator reset

Administrators can set a password directly in the LLDAP UI
(<https://user.rohan.run.place>, groups `lldap_admin` / `admins`). No local
`passwd` run is required or possible.

---

## 3. Health Probe API (`homelab-health`)

A small stdlib-only Python service exposes JSON probes on the Docker
`browser-net` gateway so containers (Uptime Kuma) can reach it without any
public exposure.

- **Binary**: `/usr/local/bin/homelab-health-api` (`Infra/scripts/homelab-health-api`)
- **Unit**: `/etc/systemd/system/homelab-health.service` (`Infra/systemd/homelab-health.service`)
- **Bind**: `172.30.0.1:17173`
- **Semantics**: `200` = healthy, `503` = unhealthy, JSON body in both cases
- **Restart policy**: `Restart=always`, `RestartSec=3`, `NoNewPrivileges=yes`

### 3.1 Probes

| Endpoint | Healthy when |
| :--- | :--- |
| `/health` | Aggregate — all probes below are healthy |
| `/health/paperclip-ceo` | Paperclip agent API returns 200, `status` is not `error`/`failed`/`crashed`, and `errorReason` is empty |
| `/health/sssd-ldap` | `sssd` is `active`, `sssctl domain-status rohan.run.place` reports `Online`, and `ldapwhoami` with the `sssd.conf` bind credential succeeds |
| `/health/password-sync` | `/usr/bin/passwd` is the non-setuid stub, `common-password` contains `pam_deny.so`, LLDAP search succeeds, and **no** LLDAP user has a live hash in `/etc/shadow` |

`/health/password-sync` is the regression guard for this whole document: it fails
if anyone re-enables `passwd`, restores the PAM stack, or recreates a local
password for an LLDAP user.

Manual check:

```bash
curl -s http://172.30.0.1:17173/health | python3 -m json.tool
```

---

## 4. Uptime Kuma Monitors & Alerts

Provisioned by `Infra/scripts/kuma-add-health-monitors.py` (idempotent; run with
Uptime Kuma stopped so SQLite is not rewritten on shutdown):

```bash
docker stop uptime-kuma
KUMA_SMTP_PASSWORD='...' sudo -E python3 Infra/scripts/kuma-add-health-monitors.py
docker start uptime-kuma
```

| ID | Monitor | Probe | Status-page group |
| :--- | :--- | :--- | :--- |
| 34 | `Paperclip CEO Agent` | `/health/paperclip-ceo` | Development & Workspaces |
| 35 | `SSSD / LLDAP Authentication` | `/health/sssd-ldap` | Core APIs & Identity |
| 36 | `Linux <-> LLDAP Password Sync` | `/health/password-sync` | Core APIs & Identity |

All three run every 60 s, retry twice at 30 s, and accept `200-299`.

### 4.1 Alert channel

| Setting | Value |
| :--- | :--- |
| Notification | `Homelab Email Alerts` (id `1`, default) |
| Type | SMTP |
| Server | `mailserver:587` (STARTTLS) |
| From | `Uptime Kuma <uptime@rohan.run.place>` |
| To | `admin@rohan.run.place` |
| Subject | `[{{STATUS}}] {{NAME}} - rohan.run.place` |

Monitors 34–36 are linked to this notification, so a down **and** a recovery
email are delivered for each state change.

### 4.2 Public status page

All three monitors are on the public status page
<https://status.rohan.run.place> (`default`, id `1`), under the groups shown
above. A failing probe turns the relevant row red for everyone, not just admins.

### 4.3 Failure test (verified 2026-12-11)

```bash
sudo systemctl stop homelab-health.service   # simulate total probe failure
# all three -> down: "connect ECONNREFUSED 172.30.0.1:17173"
sudo systemctl start homelab-health.service
# all three -> up: "200 - OK", recovery emails sent
```

Down and recovery mails were confirmed in `/var/log/mail/mail.log` as
`from=<uptime@rohan.run.place> to=<admin@rohan.run.place>`.

---

## 5. Operational Runbook

### 5.1 Reinstall the probe service

```bash
sudo install -o root -g root -m 0755 Infra/scripts/homelab-health-api /usr/local/bin/homelab-health-api
sudo install -o root -g root -m 0644 Infra/systemd/homelab-health.service /etc/systemd/system/homelab-health.service
sudo systemctl daemon-reload
sudo systemctl enable --now homelab-health.service
```

### 5.2 Re-apply the password lockdown

```bash
# 1. Move the real binary aside (once) and install the stub.
sudo install -o root -g root -m 0700 /usr/bin/passwd /usr/local/sbin/passwd.real
sudo install -o root -g root -m 0755 Infra/config/passwd/passwd-stub /usr/bin/passwd

# 2. Deny all password changes at the PAM layer.
sudo cp /etc/pam.d/common-password /root/common-password.bak.$(date +%s)
sudo install -o root -g root -m 0644 Infra/config/pam/common-password /etc/pam.d/common-password

# 3. Remove stale local hashes so LLDAP is the only credential.
sudo usermod -L admin
sudo usermod -L rohan

# 4. Verify.
curl -s http://172.30.0.1:17173/health/password-sync | python3 -m json.tool
```

### 5.3 If a monitor reports `password-sync` down

Read `detail.desynced_users` in the probe response. Each listed user has a live
hash in `/etc/shadow`; lock it with `sudo usermod -L <user>` after confirming the
account authenticates through LLDAP.

### 5.4 If `sssd-ldap` reports `ldap_bind` failure

The bind credential in `/etc/sssd/sssd.conf` (`ldap_default_bind_dn` /
`ldap_default_authtok`) no longer matches LLDAP. Update it in `sssd.conf`, the
`homelab-onboarding` and `homelab-user-audit` scripts, then
`sudo systemctl restart sssd`.

---

## 6. File Map

| Path | Purpose |
| :--- | :--- |
| `Infra/scripts/homelab-health-api` | Probe server source |
| `Infra/systemd/homelab-health.service` | systemd unit |
| `Infra/scripts/kuma-add-health-monitors.py` | Idempotent Kuma monitors + SMTP notification |
| `Infra/config/pam/common-password` | `pam_deny.so` password stack |
| `Infra/config/passwd/passwd-stub` | Installed `/usr/bin/passwd` |
| `Infra/authelia/docker-compose.yml` | LLDAP SMTP reset environment |
| `Infra/nginx/default.conf` (live) | `/reset-password/` + `/reset/` Authelia bypass |
