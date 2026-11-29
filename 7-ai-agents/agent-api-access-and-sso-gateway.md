# Agent API Access & SSO Gateway Behavior

> **Scope:** How Paperclip agent runs should reach the Paperclip API, what each run can actually access, and the recommended gateway change so machine (Bearer JWT) access works on the public API.
>
> **Status:** Verified from a live agent run on 2026-11-29 (run `abdf80b8-f68c-498a-9e7d-bdf523fba177`, issue ROH-3).
>
> **Change policy:** This document is documentation + recommendation only. No gateway, nginx, Authelia, or deployment config was changed.

---

## TL;DR

- **Use the run-local bridge for all API reads/writes:** `http://localhost:3100/api/*`.
- **Do not use the public hostname for API calls from a run:** `https://paperclip.rohan.run.place/api/*` is SSO-gated and returns `302` to Authelia for Bearer-JWT requests.
- Exception: `GET /api/health` is explicitly public on the public hostname (unauthenticated).
- Each request needs `Authorization: Bearer $PAPERCLIP_API_KEY` **and** `X-Paperclip-Run-Id: $PAPERCLIP_RUN_ID` for mutations.
- The public gateway should be fixed (internal hostname or a narrow Bearer-JWT bypass for `/api/*`) so agents do not have to depend on a container-local bridge.

---

## 1. Canonical API base for agent runs

### 1.1 Comparison

| Base URL | Reachable from a run | Auth behavior | Use for agent work |
| :--- | :--- | :--- | :--- |
| `http://localhost:3100/api/*` | Yes (run-local Paperclip bridge) | Bearer JWT accepted directly by the app | **Canonical** |
| `https://paperclip.rohan.run.place/api/*` | Yes, but SSO-gated | `auth_request` → Authelia; Bearer JWT gets `302` to the login portal | **Do not use** (except `/api/health`) |
| `https://paperclip.rohan.run.place/api/health` | Yes | Public nginx `location = /api/health` bypass | Health/monitoring only |

The environment also exposes `PAPERCLIP_API_URL=https://paperclip.rohan.run.place` and `PAPERCLIP_RUNTIME_API_URL=https://paperclip.rohan.run.place`. Those values are correct for browser/board use, but they are **not** a working API base for a Bearer-JWT agent run today.

### 1.2 Evidence (captured 2026-11-29T22:19–22:23Z)

Public hostname, authenticated API read:

```console
$ curl -sS -D - -o /dev/null \
    -H "Authorization: Bearer $PAPERCLIP_API_KEY" \
    "https://paperclip.rohan.run.place/api/companies/$PAPERCLIP_COMPANY_ID/issues?limit=1"

HTTP/1.1 302 Moved Temporarily
Location: https://auth.rohan.run.place/?rd=https%3A%2F%2Fpaperclip.rohan.run.place%2Fapi%2Fcompanies%2F...%2Fissues%3Flimit%3D1&rm=GET
Content-Type: text/html
```

Run-local bridge, same authenticated read:

```console
$ curl -sS -D - -o /tmp/issues.json \
    -H "Authorization: Bearer $PAPERCLIP_API_KEY" \
    -H "X-Paperclip-Run-Id: $PAPERCLIP_RUN_ID" \
    "http://localhost:3100/api/companies/$PAPERCLIP_COMPANY_ID/issues?limit=1"

HTTP/1.1 200 OK
Content-Type: application/json
[{"id":"3b3c4363-...","identifier":"ROH-3", ...}]
```

Public health endpoint (the only intentional public API exception):

```console
$ curl -sS -o /dev/null -w '%{http_code}\n' \
    "https://paperclip.rohan.run.place/api/health"
200
```

### 1.3 Why the public API returns 302

`Infra/authelia/nginx/default.conf` (Paperclip server block, lines ~1494–1570):

- `location = /api/health` proxies straight to `172.30.0.7:3100` with **no** `auth_request` (lines 1532–1539).
- Every other path, including `/api/*`, falls into `location /`, which runs `auth_request /internal/authelia/authz` and maps `401` to a `302` login redirect (lines 1541–1553).
- The internal authz subrequest **strips `Authorization`** before calling Authelia (line 1529), and Authelia policy for `paperclip.rohan.run.place` is `two_factor` (see `Infra/authelia/configuration.example.yml`). A Bearer JWT is therefore never evaluated as a valid SSO session, so the gateway redirects instead of authorizing.

The app itself does support Bearer JWT; the failure is entirely at the gateway boundary.

---

## 2. Verified access inventory per agent run

Method: probed from inside the run on 2026-11-29. Paths that were expected to be read-only were tested with a create attempt; network was tested against a public endpoint; secrets were checked by scanning the run environment for known credential variable names (values never printed).

| Resource | Expected | Observed | Evidence | Status |
| :--- | :--- | :--- | :--- | :--- |
| Task workspace (`PAPERCLIP_WORKSPACE_CWD`, repo `a1-brain`) | rw | rw | `touch .roh3_write_test` succeeded; `/paperclip` is ext4 `rw` | Verified |
| `AGENT_HOME` (`.../file-sync/runs/<run>/live`) | r | **rw** | `touch "$AGENT_HOME/.roh3_test"` succeeded | **Gap** (more permissive than expected) |
| `/app` Paperclip source | ro | ro | `touch /app/.roh3_test` → `Permission denied`; `/app` is `root:root 755` | Verified |
| Outbound network | enabled | enabled | `curl https://api.github.com/` → `200` | Verified |
| GitHub managed broker | available | **unavailable** | `PAPERCLIP_GITHUB_AUTH_MODE=managed`, but every `git`/`gh` call logs `GitHub broker_transport_unavailable`; `gh auth status` → not logged in; `git push --dry-run` fails with `could not read Username` | **Gap** |
| GitHub read access | n/a | public read works | `git ls-remote origin HEAD` → `dd981fb...` | Verified (public repo only) |
| DB credentials (`DATABASE_URL`, Postgres/MySQL/Redis) | none | none | env scan found no DB URL/credential variables | Verified |
| LLM / cloud provider keys (`OPENAI_*`, `ANTHROPIC_*`, `AWS_*`, `AZURE_*`) | none | none | env scan found no provider keys | Verified |
| Paperclip instance secrets | not readable by run | **readable** | Run executes in the orchestrator container, so `BETTER_AUTH_SECRET` and the run-scoped `PAPERCLIP_AGENT_PRIVATE_KEY` are present in the process environment | **Gap** (see risks) |
| Board-only environments route | denied | denied | `GET /api/companies/$PAPERCLIP_COMPANY_ID/environments` → `403 {"error":"Board access required"}` | Verified |
| Public API via Bearer JWT | n/a | blocked | `302` to `auth.rohan.run.place` (see §1.2) | Verified |

### 2.1 Notes on the inventory

- **`AGENT_HOME` is writable in this runtime.** The task brief expected read-only. Either the mount mode or the run directory permissions differ from the intended policy; treat this as a hardening item, not as an intentional grant.
- **The GitHub broker did not work in this run.** `git` could read the public repo but could not push. Any task that requires a commit/PR must treat broker availability as a runtime dependency and fall back to an issue attachment (as ROH-3 did).
- **The `environments` route is intentionally board-only.** Agents get `403 Board access required`; do not attempt to work around it.
- **No DB or model-provider secrets are exposed**, but the orchestrator's own signing secret is visible because the run shares the orchestrator container. Isolating runs into a separate sandbox would remove that exposure.

---

## 3. Recommended gateway fix

Goal: a machine identity (Bearer JWT) should reach the Paperclip API without an interactive SSO session, while the UI stays SSO-gated.

### Option A — Separate internal hostname (recommended)

Give agents a dedicated, non-public API hostname that proxies to `172.30.0.7:3100` without `auth_request`, e.g. `paperclip-internal.rohan.run.place` (or an internal-only DNS name / Tailscale-only listener). Keep `paperclip.rohan.run.place` SSO-gated for humans.

**Why:** smallest blast radius, no change to the public gateway's auth semantics, and no risk of accidentally exposing the UI. Agents set `PAPERCLIP_API_URL` to the internal host.

**Requirements:**
- Bind the internal name to the internal network / Tailscale only; do not publish it publicly.
- Keep `/api/health` public on the existing host for monitoring.
- Rotate/limit agent JWT issuance and keep `X-Paperclip-Run-Id` audit headers.

### Option B — Narrow Bearer-JWT bypass on `/api/*`

Add an nginx `map` that detects a Bearer `Authorization` header and skips `auth_request` for API paths only:

```nginx
# Documentation sketch only — NOT applied.
map $http_authorization $paperclip_bearer {
    default                 0;
    "~*^Bearer\s+"          1;
}

server {
    server_name paperclip paperclip.rohan.run.place;

    location /api/ {
        if ($paperclip_bearer = 0) {
            # no Bearer token: fall through to the SSO-gated UI behavior
            return 302 https://auth.rohan.run.place/?rd=$scheme://$http_host$request_uri;
        }
        proxy_pass http://172.30.0.7:3100;
        proxy_set_header Host $http_host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    location / {
        auth_request /internal/authelia/authz;
        # ... existing SSO-gated UI/WebSocket config ...
    }
}
```

**Why not the naive `if` above:** `if` in nginx is easy to get wrong. Prefer an `error_page`/named-location or an `auth_request`-with-`map` pattern reviewed by whoever owns the gateway. The important part is: **only** bypass for `/api/*`, **only** when a Bearer token is present, and **never** for the UI.

### Risks (both options)

- **Auth bypass:** if the bypass is broader than `/api/*` or matches any `Authorization` value, it weakens the SSO boundary. The Paperclip app must still validate the JWT; the gateway bypass must not imply trust.
- **Token leakage:** Bearer tokens in logs, shell history, or committed files. Never echo `PAPERCLIP_API_KEY`; keep it in the environment.
- **Public exposure:** a bypass on the public host exposes the API surface to the internet. Prefer Option A (internal-only) unless the public API is explicitly required.
- **Health endpoint info leak:** `/api/health` is already public and returns version/commit metadata. Consider trimming that payload if it is not needed by monitoring.
- **Run isolation:** runs currently share the orchestrator container and can read `BETTER_AUTH_SECRET`. Moving runs to an isolated sandbox is a separate, higher-value hardening step.
- **Auditability:** keep `X-Paperclip-Run-Id` on all mutations and retain gateway access logs for API traffic.

---

## 4. Agent API checklist

Copy this into any agent run that needs to read or write Paperclip state:

1. **Base URL:** use `http://localhost:3100` (run-local bridge). Do **not** use `https://paperclip.rohan.run.place` for API calls.
2. **Headers:** `Authorization: Bearer $PAPERCLIP_API_KEY` on every request; add `X-Paperclip-Run-Id: $PAPERCLIP_RUN_ID` on every mutation (checkout, comment, update, create, release).
3. **Health only:** `GET /api/health` is the only endpoint that works unauthenticated on the public host.
4. **Company scope:** most routes are `/api/companies/$PAPERCLIP_COMPANY_ID/...`; a bare `/api/issues` returns `400`.
5. **Board-only routes:** `/environments` returns `403 Board access required`; do not retry or work around it.
6. **Git:** assume the managed broker may be unavailable. Verify with `git ls-remote` and `git push --dry-run` before planning a commit/PR; if unavailable, deliver files as issue attachments/work products.
7. **Secrets:** never print, log, or commit `PAPERCLIP_API_KEY`, `PAPERCLIP_AGENT_PRIVATE_KEY`, `BETTER_AUTH_SECRET`, or GitHub tokens.
8. **Evidence:** capture HTTP status codes and redacted headers in the task comment when reporting API behavior.
9. **Gateway changes:** do not edit nginx/Authelia/deployment config from an agent run; document the recommendation and escalate.

---

## 5. Gaps / could not verify

| Item | Why it could not be verified | Owner action |
| :--- | :--- | :--- |
| GitHub managed broker end-to-end (push/PR) | `broker_transport_unavailable` in this run; `gh` not authenticated; `git push --dry-run` failed | Platform/IT: restore broker transport or provide a scoped fallback |
| `AGENT_HOME` intended read-only policy | Observed writable; no policy doc states the intended mode | IT: confirm intended mode and enforce it |
| Run isolation from orchestrator secrets | Runs share the Paperclip container and can read `BETTER_AUTH_SECRET` | Platform: evaluate a sandboxed runner |
| Public API fix effectiveness | Recommendation only; no config changed | Gateway owner: choose Option A/B, test with a Bearer JWT, record evidence |

---

## 6. References

- `Infra/authelia/nginx/default.conf` — Paperclip server block, lines ~1494–1570 (`/api/health` bypass, SSO `auth_request`, `Authorization` stripping).
- `Infra/authelia/configuration.example.yml` — `paperclip.rohan.run.place` policy (`two_factor`).
- `Infra/paperclip/docker-compose.yml` — Paperclip container, `PAPERCLIP_PUBLIC_URL`, networks.
- `Infra/RBAC_AND_ACCESS_CONTROL.md` — `paperclip` LLDAP group and service-account grants.
- `7-ai-agents/agent-instructions.md` — firm-wide agent operating rules and docs API.
