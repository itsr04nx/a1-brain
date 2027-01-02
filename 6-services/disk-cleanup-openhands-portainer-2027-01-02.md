# Disk cleanup: OpenHands removal + Portainer stop (2027-01-02)

Actor: Muse (muse service account). Workstream A of Firm offload / breathing space on a1-agent.

## Before / after
- Disk `/`: 81% used, 19G free -> 79% used, 21G free (96G total).
- Docker images: 18 (20.39GB) -> 15 (18.44GB). Containers writable: 164.9MB -> 99.7MB.
- Journal: 360.8M -> 197.3M (`journalctl --vacuum-size=200M`, freed 163.5M).
- Load/free at measure time were noisy (load ~3.9, 11Gi RAM, swap 3.4Gi used after); RAM freed by the two containers is small (~50MiB combined).

## OpenHands: removed (verified unused)
- Container `openhands-app` (image `docker.openhands.dev/openhands/openhands:1.8`, 1.82GB, recreated 2026-12-29, restart unless-stopped, bound 100.72.142.64:3000, mounts docker.sock + `/home/ubuntu/.openhands`) stopped and removed; image removed.
- Evidence: entire container log had only startup lines plus 545 requests, all `GET /` 200 from micro-1 (100.100.224.19). No conversations, websockets, POSTs or other paths. `/home/ubuntu/.openhands` contained only a 143360-byte `openhands.db` dated 2026-10-25. nginx `openhands.rohan.run.place` location `/` already returned 503 maintenance (proxy to a1:3000 commented out); zero openhands hits in retained nginx logs. Public URL still returns 503 after removal (unchanged).
- Archive before removal: `/root/backups/openhands-dot-openhands-20270102T093057Z.tar.gz` (2.3K, contains `.openhands/openhands.db`), sha256 `47255cde32c7bdec721e0f1546f0140ef9c15ac55c31229b70f265bf7b33662f`, verified with `sha256sum -c`. Original `/home/ubuntu/.openhands` was left in place.
- Rollback: re-pull `docker.openhands.dev/openhands/openhands:1.8` and recreate with port `100.72.142.64:3000:3000`, mounts `/var/run/docker.sock` and `/home/ubuntu/.openhands:/.openhands`, restart unless-stopped; restore the tar above if the db is needed. nginx maintenance 503 must be reverted separately (nginx owned by another workstream, not edited here).
- Known dependent that now fails its probe: micro-1 `a1-autoresume.timer` (every 30s) runs `/usr/local/bin/a1-autoresume.sh`, which curls `http://100.72.142.64:3000/` whenever micro-1 nginx chat access-log sizes change; on non-200 it logs `chat request seen, upstream=<code>; requesting resume` and SSHes to a1 to wake it. With OpenHands gone this curl now fails (000) on chat-log changes and triggers that wake SSH each time. Timer/script were NOT edited in this workstream; disabling or repointing it needs an owner decision.

## Portainer: stopped, restart=no (kept for instant rollback)
- Evidence of no active use: container log had only startup lines (2026-11-17, restart 2026-11-22), a 2026-12-03 close error and a 2026-12-14 deprecated `/status` warning; no logins. Retained nginx logs (from 2027-01-01 15:31 UTC) show only Uptime-Kuma probing `/auth/sso-login` every 60s plus one unauthenticated external hit on 2027-01-01 21:17 UTC that reached the Authelia login page and went no further.
- Action: `docker update --restart=no portainer` then `docker stop portainer`. Container, image `portainer/portainer-ce:latest` (190MB) and data `/home/ubuntu/Workspace/portainer/data` (656K) all kept. Compose file still says `restart: unless-stopped`, so a future `docker compose up` would restore that policy.
- Behaviour after (intentional): unauthenticated `https://portainer.rohan.run.place/` still 302s to SSO/Authelia (auth runs before the upstream), so the Kuma sso-login probe still passes; the direct-proxy path `POST /api/auth` returns 502, and an authenticated session would hit 502 from the dead upstream. nginx and Kuma data were not edited.
- Rollback: `docker update --restart=unless-stopped portainer && docker start portainer` (or compose up in `/home/ubuntu/Workspace/portainer`).

## Old browser-gateway images: removed
- `ghcr.io/itsr04nx/browser-gateway:b146fc6088b6a9d9f4a0aad872fe156c8c549037` (271MB, 58.77MB unique) and `browser-browser-gateway:latest` (272MB, 112.5MB unique) removed after verifying no container used them. Production `ghcr.io/itsr04nx/browser-gateway:66d0715...` untouched and healthy; rollback images remain pullable from public GHCR.
- `docker image prune -f` (dangling only) reclaimed 0B; there were no dangling images.

## Not deleted (deliberately)
- `/home/ubuntu/Backups` (4.5G): `user-workspaces` 3.8G (rohan tarballs ~1.6G each 2027-01-01 and 2027-01-02, plus sadik/sohamp/admin/soham/jack pairs from 2027-01-01 03:01 and 15:01 with identical sizes, suggesting duplicate same-day runs), `uptime-kuma` 661M (daily ~55-59M tarballs). Left untouched pending B2 restore sample; retention/dedup is a Rohan decision.
- `/home/ubuntu/.local` (2.9G): node 1.3G, share 906M (claude 368M, opencode 286M, uv 252M), bin 699M (agy 340M, droid 328M, uv 32M). `/opt` 4.1G (node 1.5G, bin 985M, opencode 486M). Report-only; possible duplicate node/tool installs are a later decision.
- ff-rohan volume (20.43GB) untouched.

## Verification after
- auth.rohan.run.place 200, paperclip.rohan.run.place 302 to auth, offer.rohan.run.place 200, openhands 503 (maintenance), portainer as above. Checked from a1 and externally.
- paperclip, authelia (healthy), browser-gateway (healthy), uptime-kuma (healthy) still up; nothing listening on a1:3000.
