# LLDAP Seamless SSO Bridge & WASM Autologin Architecture

## 8. LLDAP Seamless SSO Bridge & WASM Autologin Architecture

LLDAP's web interface is a client-side Single Page Application (SPA) written in Rust/WebAssembly (Yew). It manages user sessions through four local browser cookies:
- `token`: HS512-signed JWT token carrying username, groups, and permissions used for GraphQL (`/api/graphql`) authentication.
- `user_id`: Username string read by WASM on startup to identify the active user.
- `is_admin`: Boolean string (`"true"` | `"false"`) read by WASM to determine whether to render the admin directory or user self-service view.
- `refresh_token`: 30-day token used by the client for automatic token renewal (`POST /auth/refresh`).

### Architecture & Request Flow

```
[ Browser visits https://user.rohan.run.place/ ]
                     │
                     ▼
             [ authelia-nginx ]
                     │
     [ auth_request /internal/authelia/authz ]
         ├─ 401 Unauthorized ──► 302 to https://auth.rohan.run.place/
         └─ 200 OK (Remote-User: sadik, Remote-Groups: ...)
                     │
                     ▼
       [ lldap_sso_bridge (Port 17171) ]
       - Inspects Remote-User and queries LLDAP SQLite DB for admin groups
       - Generates 7-day HS512 JWT token matching LLDAP_JWT_SECRET
       - Emits 4 cookies: token, user_id, is_admin, refresh_token
       - On GET /: 302 Redirect to /users with all 4 cookies
       - On GET /users: 200 OK with index.html and all 4 cookies
                     │
                     ▼
[ Browser loads WASM with cookies pre-set in document.cookie ]
- WASM App boots directly into /users without LoginForm
- WASM sends GraphQL queries to /api/graphql with Cookie: token=...
- Nginx routes /api/ directly to lldap:17170
- Full Admin Directory rendered seamlessly!
```

### Key Service Components
- **Systemd Service**: `lldap-sso-bridge.service` (`/etc/systemd/system/lldap-sso-bridge.service`)
- **Bridge Script**: `/home/ubuntu/Workspace/authelia/lldap_sso_bridge.py` (mirrored in `Infra/scripts/lldap_sso_bridge.py`)
- **Reverse Proxy**: `/home/ubuntu/Workspace/authelia/nginx/default.conf` (mirrored in `Infra/config/nginx/default.conf`)
- **Enrolled Admins**: `admin`, `rohan`, `sadik`

---

## 9. Portainer Container Management SSO Auto-login Architecture

Portainer (`portainer.rohan.run.place`) is integrated with the Homelab Single Sign-On ecosystem using a session cookie bridge:
- **Portainer Session Cookie**: `portainer_api_key` (`HttpOnly`, `SameSite=Lax`, valid for 8 hours).
- **Access Authorization**: Restricted to members of `admins`, `portainer`, or `lldap_admin` LDAP groups.

### Request Flow
```
[ Browser visits https://portainer.rohan.run.place/ ]
                     │
                     ▼
             [ authelia-nginx ]
                     │
     [ auth_request /internal/authelia/authz ]
         ├─ 401 Unauthorized ──► 302 to https://auth.rohan.run.place/
         └─ 200 OK (Remote-User: sadik, Remote-Groups: ...)
                     │
                     ▼
     [ Check $cookie_portainer_api_key ]
         ├─ Missing ──► 302 to /auth/sso-login?rd=$request_uri
         └─ Present ──► Proxy directly to http://portainer:9000
                     │
                     ▼
        [ /auth/sso-login via Bridge (Port 17171) ]
        - Validates user group membership (admins or portainer)
        - Acquires Portainer admin JWT from Portainer API
        - Responds with 302 to target and Set-Cookie: portainer_api_key=<JWT>
                     │
                     ▼
[ Browser navigates into Portainer with valid session cookie ]
- Portainer API accepts portainer_api_key
- Full Container Management Dashboard renders immediately without login screen!
```

### Credentials & Administrative Access
- **Unified Admin Password**: `admin` / `__REDACTED__`
- **Enrolled Portainer Administrators**: `admin`, `rohan`, `sadik`


### Service Accounts & Agent Orchestration (Paperclip)

#### Service Accounts
- `svc-paperclip` (Paperclip Orchestrator Service, `svc-paperclip@rohan.run.place`)
- `svc-agent-dev` (Autonomous Developer Agent, `svc-agent-dev@rohan.run.place`)
- `svc-agent-ops` (Infrastructure Operations Agent, `svc-agent-ops@rohan.run.place`)
- `svc-agent-qa` (Verification & QA Agent, `svc-agent-qa@rohan.run.place`)

#### LLDAP Groups
- `paperclip` (id 28): Access to Paperclip orchestrator UI and API (`https://paperclip.rohan.run.place/`).
- `service-accounts` (id 29): Non-human service accounts for automated tasks.
- `agents` (id 30): Autonomous agent worker identities.

#### Permissions & Scopes
- Service accounts belong to `apps-all`, `ai-dev-core`, `internal`, `mail`, and `mailpit`.
- Authelia access control grants `service-accounts` and `agents` access to `paperclip`, `internal`, `openhands`, `opencode`, and all subdomains under `*.rohan.run.place`.
- DMS email inboxes provisioned automatically at `@rohan.run.place`.
