# How RBAC Works in This Homelab

# Role-Based Access Control (RBAC) & Application Authorization Guide

> **Single Source of Truth**: LLDAP Directory Service  
> **Policy Enforcement Point**: Authelia Single Sign-On (SSO) + Nginx `auth_request`  
> **Management Web UI**: `https://user.rohan.run.place/` (LLDAP Admin)

---

## 1. How RBAC Works in This Homelab

Single Sign-On and Access Control operate on a **two-tier architecture**:

```
[ User Requests https://openhands.rohan.run.place/ ]
                     │
                     ▼
             [ authelia-nginx ]
                     │
                     ▼ (internal auth_request subrequest)
                [ authelia ]
                     │
       ┌─────────────┴─────────────┐
       ▼                           ▼
[ Check Session ]          [ Query LLDAP ]
Valid cookie?              What groups does user belong to?
       │                           │
       └─────────────┬─────────────┘
                     ▼
          [ Evaluate RBAC Rules ]
          Does user have required group?
          ├─ YES ──► HTTP 200 OK  ──► Nginx proxies to app
          └─ NO  ──► HTTP 403 ──► "Access Denied / Forbidden"
```

1. **LLDAP** stores the identities and groups (e.g. `admins`, `users`, `developers`, `ai_team`).
2. **Authelia** reads group memberships directly from LLDAP when a user logs in.
3. **Authelia's Access Control Rules** define which LDAP groups are allowed to access which subdomains or URL paths.
4. **Nginx** validates every HTTP request before passing it to the destination container.

---

## 3. Configuring Application Access Rules in Authelia

Access policies are defined in `/home/ubuntu/Workspace/authelia/config/configuration.yml` under `access_control.rules`.

### 3.1 Understanding the Rule Structure

```yaml
access_control:
  default_policy: deny  # Zero-trust: anything not explicitly allowed is blocked
  rules:
    # 1. Public bypass (Login portal must be accessible to everyone)
    - domain: auth.rohan.run.place
      policy: bypass

    # 2. Container Management Console (Portainer) restricted to Admins
    - domain: portainer.rohan.run.place
      policy: one_factor
      subject:
        - "group:admins"
        - "group:portainer"

    # 3. Cloud Browser Sessions restricted to Admins and Browser group
    - domain: browser.rohan.run.place
      policy: one_factor
      subject:
        - "group:admins"
        - "group:apps-all"
        - "group:ai-dev-core"
        - "group:browser"

    # 4. Application restricted to Admins only
    - domain:
        - user.rohan.run.place
        - mailpit.rohan.run.place
      policy: one_factor
      subject:
        - "group:admins"
        - "group:mailpit"


    # 3. Application restricted to specific team (e.g., AI Developers)
    - domain: openhands.rohan.run.place
      policy: one_factor
      subject:
        - "group:admins"      # Admins always get access
        - "group:ai_team"     # Only members of ai_team group

    # 4. Developer tools restricted to developers
    - domain: opencode.rohan.run.place
      policy: one_factor
      subject:
        - "group:admins"
        - "group:developers"

    # 5. Linux Host Management restricted to SysAdmins
    - domain: cockpit.rohan.run.place
      policy: one_factor
      subject:
        - "group:admins"
        - "group:sysadmins"

    # 6. Webmail open to all active users
    - domain:
        - mail.rohan.run.place
        - webmail.rohan.run.place
      policy: one_factor
      subject:
        - "group:users"
        - "group:admins"
```

---

