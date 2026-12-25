# Configuring Application Access Rules in Authelia

## 4. Policy Types Available

| Policy Type | Behavior | Typical Use Case |
| :--- | :--- | :--- |
| `bypass` | No authentication required. Directly accessible by anyone on the internet. | `auth.rohan.run.place` (SSO portal), public landing pages |
| `one_factor` | Requires username + password (or SSO session). Checks `subject` group. | Standard internal apps (`openhands`, `opencode`, `mail`) |
| `two_factor` | Requires password **plus** TOTP / WebAuthn / Security Key. | High-security zones (Production databases, root consoles) |
| `deny` | Explicitly blocked for matched subjects. | Blacklisting certain users or groups |

---

## 5. Granular Rules (Path-Level & Method-Level)

You can even restrict specific paths inside an application:

```yaml
    # Allow all users to view documentation, but only admins to edit/administer:
    - domain: myapp.rohan.run.place
      resources:
        - "^/admin.*$"
      policy: one_factor
      subject:
        - "group:admins"

    - domain: myapp.rohan.run.place
      policy: one_factor
      subject:
        - "group:users"
```

---

