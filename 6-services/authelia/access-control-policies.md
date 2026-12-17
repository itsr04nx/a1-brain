# Authelia Access Control Policies

> **Owner:** IT Operations · **Last reviewed:** 2026-12-17

## Policy Structure

Authelia access control rules are evaluated **top to bottom**. The first matching rule wins.
Each rule has a `domain`, `policy` (one_factor, two_factor, bypass, deny), and optional `subject` matchers.

## Current Rules (as of 2026-12-17)

| Order | Domain | Policy | Subject / Notes |
|---|---|---|---|
| 1 | `auth.rohan.run.place` | bypass | Authelia itself |
| 2 | `status.rohan.run.place` | bypass | Netdata public status page |
| 3 | `firewall.rohan.run.place` | one_factor | Groups: `sso-1fa-no-2fa-exception` + (`admins` or `firewall` or `app-firewall`) |
| 4 | `firewall.rohan.run.place` | two_factor | Groups: `admins`, `firewall`, `app-firewall` |
| 5 | `metrics.rohan.run.place` | one_factor | Groups: `sso-1fa-no-2fa-exception` + (`admins` or `metrics` or `app-metrics`) |
| 6 | `metrics.rohan.run.place` | two_factor | Groups: `admins`, `metrics`, `app-metrics` |
| 7 | `jobs.rohan.run.place` | one_factor | Groups: `sso-1fa-no-2fa-exception` + (`admins` or `jobs` or `app-jobs`) |
| 8 | `jobs.rohan.run.place` | two_factor | Groups: `admins`, `jobs`, `app-jobs` |
| … | (other rules) | | |

## Key Design Points

- **One-factor rules come before two-factor** for the same domain. This allows the `sso-1fa-no-2fa-exception` group to grant 1FA access to specific users/apps while everyone else gets 2FA.
- The `sso-1fa-no-2fa-exception` group is paired with a service-specific group (`firewall`, `app-firewall`, etc.) so the exception is scoped per-service.
- Adding a new service behind Authelia: add a one_factor rule (if 1FA exceptions needed) then a two_factor rule, both before the catch-all.

## Related Files

- Config: `home/ubuntu/Workspace/authelia/config/configuration.yml`
- Nginx ingress: `home/ubuntu/Workspace/authelia/nginx/default.conf`
- Change history: `firm-config-history log home/ubuntu/Workspace/authelia/config/configuration.yml`

## Change Log

- **2026-12-16**: Added one_factor + two_factor rules for `firewall.rohan.run.place`, `metrics.rohan.run.place`, `jobs.rohan.run.place` (new services behind SSO). Added `app-firewall`, `app-metrics`, `app-jobs` groups for application-level access.
