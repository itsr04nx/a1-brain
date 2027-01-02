# Lightweight service relocation a1 -> micro-2 (2027-01-02, workstream B)

Goal: get load off a1 (2 vCPU). micro-2: 951MiB RAM, ~430MiB available before.
URLs/auth unchanged; nginx on a1 still terminates TLS + Authelia and proxies
over Tailscale to micro-2 (100.107.161.3).

## Moved

### firm-site (firm/studio.rohan.run.place) -> micro-2:17180
- `/opt/firm-site` (server.py + dist, owned muse), systemd
  `homelab-firm-site` User=muse, bind 100.107.161.3:17180, MemoryMax 128M.
- server.py probes are now env-configurable (firm-site commit d31f1e1);
  defaults unchanged for a1. On micro-2: paperclip probe =
  https://paperclip.rohan.run.place/api/health, gateway/agy probes already
  Tailscale. `containers_a1` has no live source off-a1 (docker socket is
  a1-local), so `FIRM_CONTAINERS_A1=13` pins the count at cutover; it will
  drift. Follow-up: expose a container-count health endpoint on a1
  (e.g. homelab-health-api) and point firm-site at it.
- nginx upstream 172.18.0.1:17180 -> 100.107.161.3:17180 (authelia-nginx
  commit d7c6f84, together with portainer resolve-upstream below).
- a1 `homelab-firm-site` stopped + disabled; code/dist kept on a1.
- Verified: public 200, 48111 bytes, index sha256 identical before/after,
  /api/status all services ok.
- Rollback: nginx proxy_pass back to 172.18.0.1:17180, nginx -t + reload,
  `systemctl enable --now homelab-firm-site` on a1.

### SnappyMail (mail/webmail.rohan.run.place) -> micro-2:8888
- `/opt/snappymail/docker-compose.yml` + data at `/opt/snappymail/snappymail`
  (copied with numeric owners 82:82, final copy taken with a1 container
  stopped). Image djmaze/snappymail:latest (amd64), mem_limit 128m,
  port 100.107.161.3:8888 only.
- proxy-auth trusts the Remote-User header with no source check, so
  `firm-snappymail-firewall.service` on micro-2 adds a DOCKER-USER DROP
  for tcp/8888 from any source except a1 100.72.142.64.
- IMAP/SMTP stay on a1 mailserver. mail.rohan.run.place public IP
  993/465 is firewalled from micro-2, so compose `extra_hosts` pins
  mail.rohan.run.place -> 100.72.142.64 (Tailscale, SNI preserved).
  Verified Dovecot IMAPS + SMTP greeting from inside the container.
- nginx upstream snappymail:8888 -> 100.107.161.3:8888 (commit d326a4f).
  a1 snappymail container stopped (kept, data kept); service removed from
  authelia docker-compose.yml + nginx depends_on (backup:
  /home/muse/authelia-docker-compose.yml.bak-20270102-snappy-move on a1;
  that compose file is not in a firm-change repo).
- Verified: webmail/mail 302 to Authelia exactly as before, direct
  upstream 200 from a1.
- Rollback: nginx proxy_pass back to snappymail:8888, restore compose
  backup (or just `docker start snappymail` on a1 - container + data kept,
  but data will be stale vs micro-2), nginx -t + reload.
- Follow-ups (a1-side writers of the old data path, now stale):
  homelab-onboarding-daemon pre-creates storage dirs under the old path,
  homelab-sync-avatars writes avatars there, firm-offsite-backup backs up
  the old path. Point these at micro-2 / add /opt/snappymail to backups.

### nginx portainer upstream (incidental, required to reload)
Portainer was stopped by the disk-cleanup workstream; the hostname form
`proxy_pass http://portainer:9000` emergs at config load
("host not found in upstream"), blocking any nginx reload/restart.
Replaced with `upstream portainer_upstream { zone ...; server
portainer:9000 resolve; }` so nginx loads while portainer is down and
resolves at request time if it returns. Same commit d7c6f84.
Note authelia:9091 / lldap:17170 hostname upstreams have the same
fragility if those containers are ever stopped.

## Assessed, NOT moved (risky as-is)

### incident-viewer (incidents, a1:17176, ~15MiB RSS)
Not file-local: reads AND writes canonical /home/ubuntu/Memory/incidents
+ incidents.md (chown paperclip), reads live alert-ingest DB
(/var/lib/homelab-alert-ingest/alerts.db) and LLDAP users.db, portal
icons, and Paperclip API via /usr/local/lib/firm_mail_lib.py +
/etc/firm-mail/config.json. Auth: Remote-User trusted only from
172.18/172.30 peers; any other peer falls back to `local-admin` with
admins group, so proxying from a1 over Tailscale would silently make
every SSO user admin. Moving needs: trusted-peer env patch, a decision
on canonical incident storage (sync back to Memory git or move the
repo), live DB replication or API-isation, and firm-mail config on
micro-2. Saving ~15MiB is not worth forking the incident record.

### Uptime Kuma (status, a1 docker, ~140MiB RSS, image 711MB)
No docker-type monitors and no docker_host rows, so docker.sock mount
is unused and could be dropped. But ~10 of 45 monitors, the alert
webhook and SMTP notification target a1 docker-internal addresses:
172.30.0.1:17173 (health-api), 172.30.0.1:17175 (alert-ingest webhook +
health), 172.18.0.1:17171, browser-gateway:8080, mailserver/authelia-
nginx/authelia-redis/squid port checks, DNS resolvers 172.30.0.4/.5,
SMTP host mailserver:587; https monitors rely on extra_hosts pinning
to nginx 172.30.0.2. From micro-2 only published ports are reachable
(via Tailscale/public). Moving needs monitor rewrites + rebinding
health-api/alert-ingest to Tailscale (hardcoded binds) + publishing or
replacing redis/squid/browser-gateway/adguard checks. Failure mode is
alert storms or silently lost alert webhook. Do as its own change with
monitor-by-monitor equivalence, not a lift-and-shift.

### myai (myai, a1:17177, ~13MiB RSS)
Deeply a1-coupled: LLDAP users.db, Redis 172.18.0.5, browser-gateway,
jobs/db-explorer/incident-viewer/kuma/netdata internal URLs, skills
roots and Memory path on a1, ff-* workspace docker volumes, ssh to
micro-1 as ubuntu. Not movable without an API-isation pass.

## Backups of pre-move state (a1, /home/muse)
- default.conf.bak-20270102-firm-move
- authelia-docker-compose.yml.bak-20270102-snappy-move
