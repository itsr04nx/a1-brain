# OpenCode web wrapper supervision (ROH-8)

`opencode-web` in this directory is a LinuxServer.io **custom service**. It
keeps `/config/.local/bin/opencode-web` running inside the workspace that hosts
OpenCode (`ff-rohan` by default), instead of relying on the desktop autostart.

## Behaviour

- Auto-detects the workspace's `browser-net` IPv4 (`172.30.0.0/24`) and probes
  `<ip>:4096`; no address is hard-coded in the service.
- Starts the existing wrapper as uid/gid 1000 with `HOME=/config`.
- Restarts it 5 seconds after it exits, with exponential backoff (5s → 120s) if
  it repeatedly fails to open the port.
- Writes `/config/.local/state/opencode-web/supervisor.log` and rotates it at
  ~2 MiB.
- Refuses to start a second copy when one is already running (`flock`).

## Install

The gateway mounts this directory read-only at `/custom-services.d` when it
creates the OpenCode owner's workspace:

```text
/home/ubuntu/Workspace/browser/opencode-service  ->  /custom-services.d (ro)
```

It also mounts the same host path into the gateway container so it can verify
the service file exists before configuring a workspace. Deploy the directory to
the host once:

```bash
install -d -m 0755 /home/ubuntu/Workspace/browser/opencode-service
install -m 0755 Infra/browser/opencode-service/opencode-web \
  /home/ubuntu/Workspace/browser/opencode-service/opencode-web
sudo chown root:root /home/ubuntu/Workspace/browser/opencode-service/opencode-web
# Apply the gateway compose mount and reload the gateway code
docker compose -f /home/ubuntu/Workspace/browser/docker-compose.yml \
  up -d --no-deps browser-gateway
```

New and recreated `ff-rohan` containers pick it up automatically. For the
already-running container, either wait for the next recreate (pause/start cycle)
or start one loop immediately as a bridge:

```bash
docker cp Infra/browser/opencode-service/opencode-web \
  ff-rohan:/config/.local/bin/opencode-web-supervisor
docker exec -d -u 0 ff-rohan \
  sh -c 'chmod 755 /config/.local/bin/opencode-web-supervisor && \
         /config/.local/bin/opencode-web-supervisor'
```

The bridge loop survives a Firefox/session restart because it is detached from
the desktop process. A later container recreate moves it under s6 permanently.

## Verify

From the host:

```bash
docker exec ff-rohan tail -n 20 /config/.local/state/opencode-web/supervisor.log
curl -fsS http://172.30.0.11:4096/ >/dev/null && echo "opencode listening"
docker exec ff-rohan sh -c 'pgrep -af opencode-web | head'
```

To prove the restart path, kill only the wrapper process and confirm the
supervisor logs `listener ... is down; starting wrapper` and the port returns.

## Rollback

Remove the `opencode-service` bind mount from `create_container` (or delete the
host directory) and recreate the workspace. The desktop autostart remains as a
fallback.
