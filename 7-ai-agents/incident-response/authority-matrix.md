# Authority Matrix

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

| Action | Alone | Needs approval |
|---|---|---|
| Read logs, inspect containers, curl endpoints | ✅ | — |
| Start a stopped container (`docker start`) | ✅ | — |
| Restart one non-ingress container | ✅ | — |
| Restart `authelia-nginx` / `authelia` / `authelia-redis` | ⚠️ only if clearly wedged, one at a time, with verification | escalate if it recurs |
| Edit compose/nginx/Authelia config | ❌ | human owner + change ritual |
| `docker compose up/down/restart` on the project | ❌ | human owner |
| `docker run`, `docker system prune`, volume delete | ❌ | never |
| Edit LLDAP data, mail accounts, secrets | ❌ | human owner |
| `journalctl --vacuum-*` | ❌ | archive first, then human owner |
| Send incident mail | ✅ one per phase (suppression enforced) | — |
| Close an incident | ✅ only with two verification signals | — |

## Escalate when

- the fix requires a config edit, or the same fault recurs after one correct retry;
- two services are degraded and the cause is shared (suspect the dependency chain);
- data loss, security exposure, or mail delivery to external parties is involved;
- you have been on the same issue for 45 minutes without a new, verified finding.

Escalation is one `firm-incident-mail escalation` with the exact ask and impact — not a
status update, and not a duplicate ETA.
