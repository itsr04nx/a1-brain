# Uptime Kuma

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

| Item | Value |
|---|---|
| Container | `uptime-kuma` (`172.18.0.11`, `172.30.0.6`) |
| URL | `https://status.rohan.run.place/` |
| Data | `/home/ubuntu/Workspace/uptime-kuma/data/kuma.db` |
| Heartbeat | every 60 s; retry before alerting |

## Probe hygiene (learned the hard way)

- Use **DNS names** (`authelia-redis`, `mailserver`, `authelia-nginx`), never container
  IPs. A probe pinned to `172.18.0.5` reports DOWN after a recreate even when Redis is
  healthy, then reports a false recovery when the IP moves.
- Authelia root returning 401/403/302 is a **healthy** login challenge.
- Prefer `/api/health` endpoints that do not require auth.
- A monitor that flips between two IPs is a monitor bug: fix the monitor, not the
  service.

## Changing a monitor

The UI writes to `kuma.db`. For a bulk hostname fix, stop the container, back up and
edit the DB, then start it — do not edit while it is running.
