# Alert Pipeline

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

```
Uptime Kuma (status.rohan.run.place) ─┐
Netdata (metrics.rohan.run.place)   ─┴─→ homelab-alert-ingest :17175
                                          → Paperclip task `[ALERT] SEV-x · <target> · <status>`
                                          → assigned to IT Admin Agent
                                          → incident record + human mail
```

- **Ingest endpoint:** `http://172.30.0.1:17175` (host), health at `/health`.
- **Task payload:** JSON block in the issue description with the raw monitor event.
- **Deduplication:** repeat alerts comment on the existing `ROH-…` issue instead of
  creating a new one. Do not open a second issue for a re-fire.
- **Severity (auto-assessed):** SEV-1 = ingress/SSO/mail fully down or data at risk;
  SEV-2 = degraded for many users or a critical dependency down; SEV-3 = single
  service/monitor or warning; SEV-4 = cosmetic/noise.
- **DRILL:** if the payload contains `DRILL`, verify the path, send one resolved mail
  marked `DRILL — no action required`, and close. Never remediate.

## Monitor rules

- Probes must use **DNS names or hostnames**, never a container IP. Container IPs move
  and produce false "down" and false "recovery" events.
- A `403`/`302` on the Authelia root is a healthy login challenge.
- A monitor flapping between two IPs is a monitor bug; fix the monitor, not the service.
