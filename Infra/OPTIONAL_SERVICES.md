# Optional Services: Graceful Offline Provision

> **Host**: `a1` (control plane) → optional workloads run on the micro nodes.
> **Tool**: `/usr/local/bin/homelab-optional-service` (`Infra/scripts/homelab-optional-service`)

Some firm services are **optional**: nobody's job depends on them in the critical
path. When capacity is tight they can be stopped to free CPU/RAM. Doing that
safely means no down alert, no "Maintenance" badge, no `502` for users, and a
container that actually stops (not a forced kill).

---

## 1. What "offline" does

| Layer | Action | Result |
| :--- | :--- | :--- |
| Uptime Kuma | Removes the monitor from the **public status-page group** (DB read per request, no restart) | The service disappears from <https://status.rohan.run.place>; no red tile, no incident, no Maintenance badge |
| Alert channel | Guard refuses if the monitor is linked to `Homelab Email Alerts` | No down/recovery email |
| Nginx | Sets a flag file in `nginx/snippets/optional-off/` | Requests get a friendly **HTTP 503 "paused"** page instead of a `502` or a hanging proxy |
| Docker | `docker compose stop <service>` over SSH | Graceful `SIGTERM` + stop grace period; `restart: unless-stopped` keeps it down across reboots |
| Data | No volumes touched | Library/DB/settings are intact |

It deliberately does **not** use a Kuma maintenance window: that would publish a
grey "Maintenance" badge, which is exactly what we want to avoid for an optional
service. Hiding the monitor is invisible and instantly reversible.

> Monitors for optional services must **never** be linked to the incident email
> notification. The tool warns if one is; unlink it in Uptime Kuma first.

---

## 2. Admin commands

```bash
sudo homelab-optional-service list                 # registered optional services
sudo homelab-optional-service status koel          # container, flag, monitor, public HTTP
sudo homelab-optional-service off koel --dry-run   # show the plan, change nothing
sudo homelab-optional-service off koel             # take offline
sudo homelab-optional-service on  koel             # bring back online
```

`off` is idempotent and ordered so nothing ever observes a broken state:

1. warn if the monitor has alert links;
2. save + remove the monitor's status-page group rows;
3. create the nginx flag and reload (config is tested first);
4. `docker compose stop` on the owning host;
5. print `status` for verification.

`on` reverses it: `docker compose start`, clear the flag, reload nginx, restore
the status-page rows, then wait for the upstream to answer.

### 2.1 Manual equivalent (if the script is unavailable)

```bash
# 1. hide from the public status page (koel = monitor 13, group 4, weight 30)
sudo python3 - <<'PY'
import sqlite3
c = sqlite3.connect('/home/ubuntu/Workspace/uptime-kuma/data/kuma.db')
c.execute("delete from monitor_group where monitor_id=13"); c.commit()
PY

# 2. friendly page instead of 502
sudo touch /home/ubuntu/Workspace/authelia/nginx/snippets/optional-off/koel
docker exec authelia-nginx nginx -t && docker exec authelia-nginx nginx -s reload

# 3. graceful stop on the owning host
ssh micro-2 'cd /home/ubuntu/koel && docker compose stop koel'
```

Restore: `docker compose start koel`, remove the flag + reload, re-insert the
`monitor_group` row (`13, 4, 30, 0`).

Never use `docker kill`, `docker rm -f`, or a host reboot: that loses the
graceful shutdown and can leave the app's SQLite/queue in a dirty state.

---

## 3. Registered services

| Name | Host | Container | Compose dir | Kuma monitor | Public URL |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `koel` | `micro-2` (`100.107.161.3`) | `koel` | `/home/ubuntu/koel` | 13 (`Koel Music`) | <https://koel.rohan.run.place/> |

### 3.1 Reality check on Koel and capacity

Koel runs on **micro-2**, not on the constrained node. Measured on 2026-12-12:

| Host | Size | Koel usage | What else runs there |
| :--- | :--- | :--- | :--- |
| `micro-2` | 2 vCPU / 951 MiB | ~76 MiB RAM, ~0.01% CPU | only `agent-docker-proxy` |
| `a1` | 2 vCPU / 11 GiB | — | Selkies workspaces, Paperclip, Authelia, mail, kuma |

So **stopping Koel does not free compute for Selkies workspaces** — Selkies
containers are spawned on `a1` through `docker-socket-proxy`. Taking Koel offline
is still valid hygiene (76 MiB on a 1 GiB node, one less attack surface), but it
is not a capacity fix. See section 5 for the levers that actually matter.

---

## 4. Adding a new optional service

1. Add a row to `registry()` in `Infra/scripts/homelab-optional-service`
   (`name|ssh_host|compose_dir|compose_service|container|kuma_monitor_id|site_url`).
2. In that service's nginx server block, add the flag check:

   ```nginx
   if (-f /etc/nginx/snippets/optional-off/<name>) {
       return 503 "<!doctype html><html><body><h1>Paused</h1></body></html>";
   }
   ```

   Put it before the `proxy_pass`. A rewrite-phase `return` runs before
   `auth_request`, so users see the page without an SSO round-trip.
3. Ensure the monitor is **not** linked to `Homelab Email Alerts`.
4. Verify with `off <name> --dry-run`, then `off`/`on`.

---

## 5. Where the capacity actually goes (`a1`)

Measured 2026-12-12 on `a1` (2 vCPU, 11 GiB, load ~2.2–2.5, swap ~2.8 GiB used):

| Consumer | RAM | Note |
| :--- | :--- | :--- |
| Selkies sessions (`ff-*`) | ~2.4 GiB each | `MAX_SESSIONS=3` → up to ~7 GiB |
| `paperclip` | ~1.4 GiB | agent workspaces run in-container on `a1` |
| `authelia-redis` | ~650 MiB | **no `maxmemory` set**, `noeviction` |
| `netdata` | ~226 MiB | 384 MiB limit |

Levers, in order of impact:

1. **Idle sessions keep RAM for 24 h.** `browser-gateway` does
   `docker pause` at `IDLE_PAUSE_MINUTES=20` (frees CPU, keeps RAM) and
   `docker stop` only at `IDLE_STOP_MINUTES=1440`. Lowering the stop window
   (e.g. `180`) reclaims ~2.4 GiB per idle desktop within ~3 h instead of a day.
2. **Cap Redis**: `maxmemory 256mb` + `allkeys-lru` in the Authelia Redis
   service. It currently grows unbounded and evicts nothing.
3. **Offload Paperclip runners to `micro-1`**, which is idle and is documented as
   the Paperclip agent-runner node (2 vCPU / 1 GiB free).
4. **Lower `MAX_SESSIONS` to 2** during peak, or queue sessions explicitly.
5. Optional services (Koel) last — 76 MiB on a different host.

---

## 6. Verification

```bash
sudo homelab-optional-service status koel
# container : exited | running
# flag      : present | absent
# kuma      : monitor 13 ...; public group rows=[(4, 30)] | hidden
# public    : HTTP 503 (off) | HTTP 302 (on, redirect to Authelia)

curl -sk -o /dev/null -w '%{http_code}\n' https://koel.rohan.run.place/
curl -sk https://status.rohan.run.place/api/status-page/default \
  | python3 -c "import sys,json;d=json.load(sys.stdin);print([m['name'] for g in d['publicGroupList'] for m in g['monitorList'] if 'Koel' in m['name']])"
```

Expected: `[]` while offline, `['Koel Music']` when online.
