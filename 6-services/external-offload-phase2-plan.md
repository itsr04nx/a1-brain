# External offload Phase 2 — audit and design (2026-12-31)

Status: AUDIT/DESIGN ONLY. Rohan approved starting Phase 2; no signups, DNS or
service changes were made in this audit. Phase 1 state/rollback:
[external-offload-phase1-rollback.md](external-offload-phase1-rollback.md).

Host state at audit: a1 load ~7.8/2vCPU, disk 87%; micro-1 load 0.08,
micro-2 load 0.20 (951Mi RAM each). Public DNS: auth A 130.210.25.74 TTL 60,
paperclip/myapps/firm A 130.210.25.74 TTL 28800, offer/status CNAME Pages TTL 300.

## 1. Failover maintenance page (auth/paperclip/myapps)
- Workers Custom Domains/Routes require an active Cloudflare zone; the free
  DNSExit second-level name cannot be a zone, CNAME-only delegation. A CNAME
  to workers.dev does not attach a hostname. Pages custom domains via external
  CNAME do work free (proven offer/status), so failover is Pages + DNS flip.
- Rejected: permanent Pages Functions reverse proxy for SSO (origin loop,
  cookie/redirect/websocket risk, new SPOF). SSO state stays on a1; the
  maintenance page must say sign-in unavailable, never fake a login.
- Design: (a) pre-lower paperclip/myapps/firm TTL 28800 -> 300; (b) Pages
  project firm-maintenance, custom domains added but DNS not flipped normally;
  (c) micro-1 watcher probes auth/paperclip health 60s, 3 failures + UptimeRobot
  confirmation, DNSExit API flip A -> CNAME firm-maintenance.pages.dev TTL 300,
  Brevo alert; manual flip script + game day before automation; (d) recovery
  probe origin IP with Host header, flip back A 130.210.25.74 TTL 300.
  Never auto-flip mail/apex. Rollback: restore A records, remove Pages domains.
- Expected: maintenance page in 3-8 min vs indefinite timeout today.

## 2. GitHub Actions / GHCR
- Build load on a1 is low: 2 Dockerfiles (browser/gateway, ai-gateway), no
  workflows anywhere, most images upstream pulls. a1 load is runtime, not builds.
- Public repos: standard runners free/unlimited (mirrors kept public by Rohan).
  Private: ~2,000 Linux min/mo included, artifacts+Packages 500MB shared.
  GHCR storage/bandwidth currently free.
- Order: (a) browser-gateway build in private browser-infra -> GHCR, a1 pulls;
  (b) ai-gateway build in public ai-gateway -> GHCR, micro-1 pulls;
  (c) lint/test CI for jobs/myai/run-ui public mirrors, no deploy creds,
  pull-based only. Not candidates: upstream images, static Pages sites.
- Guardrails: GITHUB_TOKEN packages:write only, pin actions by SHA, tag images
  by commit SHA, rollback by previous tag.

## 3. Upstash QStash / Redis — defer
- Free: Redis 500K commands/mo 250MB; QStash 1,000 messages/day, retries count.
- Only Redis today is authelia-redis sessions: do not move. Systemd timers
  (~25 on a1, 1-15 min cadence) must run on-host; QStash cap = 1 msg/86s total.
- QStash only when a real external webhook needs retry buffering (signature
  verify + idempotency mandatory). Redis only if gateway goes multi-host.
  Never sessions/secrets/PII; no card on file.

## Priority order
1. TTL pre-lowering paperclip/myapps/firm to 300
2. firm-maintenance Pages + manual flip script + game-day test
3. browser-gateway Actions -> GHCR
4. ai-gateway Actions -> GHCR
5. Public-repo lint CI
6. micro-1 watcher automation after game day
7. QStash/Redis deferred; Sentry signup separate approval
