# How to Apply Policy Changes

## 6. How to Apply Policy Changes

Whenever you modify `configuration.yml`:

```bash
# Quick reload (takes ~2 seconds)
cd /home/ubuntu/Workspace/authelia
docker compose restart authelia
```

Once reloaded, any user attempting to access a subdomain without the required LDAP group will receive **HTTP 403 Forbidden** with an Authelia "Access Denied" screen explaining that their role lacks permission.

---

## 7. Verifying User Entitlements

To see the exact permissions and group mappings for any user, run:

```bash
homelab-user-audit <username>
```

Example output:
```
[✓] 1. LLDAP Directory Identity:
    - Username: user
    - Groups Assigned: ['users', 'developers']
...
[✓] 5. Application Access Entitlements:
    - Cockpit:                         DENIED (Restricted to Admins)
    - OpenHands:                       ALLOWED (Member of developers)
    - User Admin (user.rohan.run.place): DENIED (Restricted to Admins)
```


---

