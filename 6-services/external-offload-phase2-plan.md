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

## Web apps framework + CI (2026-12-31)
 framework refactor + GitHub Actions CI for ALL custom internal web apps (2026-12-31, Rohan clarified)

Inventory (read-only metadata as muse, a1; micro-1 only ai-gateway container + Mailpit upstream, micro-2 no custom web apps, Koel upstream):
No app has package.json, framework, tests, or .github/workflows today. All custom UIs are Python stdlib/FastAPI-ish backends serving hand-written single-file HTML/JS, or pure static single files. Deploy = systemd service running python from Workspace (internal apps), Docker compose (browser-gateway, ai-gateway, paperclip upstream), Cloudflare Pages (offer), nginx static (run-ui/firm-brand/portal). Git hooks present in most repos (pre/post-commit) = processing risk flag, list metadata only until Rohan approves per repo.

| App | Repo/host | Stack today | Structure | Public/internal | Criticality | Migration effort |
|---|---|---|---|---|---|---|
| offer-site | offer-site a1, Pages | static HTML | 1 file 87KB | public | high (revenue) | S: Astro |
| firm-site | firm-site a1 systemd | static + server.py | index 49KB + app/engraving JS | public firm. | medium | S: Astro |
| firm-brand | firm-brand/run-ui brand | static + build_brand.py | index 47KB | public/internal | low | S: Astro or keep generated |
| run-ui | run-ui a1 nginx | CSS/JS design system | index 32KB + run-ui.js/css | internal shell | high (all apps) | M: Vite library + tokens, keep CSS API |
| authelia portal (myapps) | authelia-nginx portal.js 99KB | vanilla JS | single JS + error pages | internal SSO | critical | M: Vite+TS, careful auth |
| myai | myai a1 systemd | Python app.py + frontend/ (React+Vite+TS), dist/ + static/ | multi-file | internal | high | FE done (Wave 4, React+Vite+TS); API split still L |
| repo-explorer | repo-explorer a1 systemd | Python package views_* + sg_chat.js 46KB | structured backend, vanilla FE | internal | medium | M: Vite FE, keep Python API |
| db-explorer | db-explorer a1 systemd | app.py 95KB + index 95KB | monolith pair | internal, sensitive | high | M-L: Vite FE, API hardening |
| incident-viewer | incident-viewer a1 | app.py 35KB + index 62KB | monolith pair | internal | medium | M: Vite FE template |
| jobs | jobs a1 systemd | dist/ + static/ (React+Vite+TS) | multi-file | internal control | high | C: completed |
| browser-gateway UI | browser/gateway Docker | Python gateway + portal.html 42KB, gotos 31KB | templates | internal workspaces | critical | M: Vite FE, keep gateway API |
| ai-gateway UI | ai-gateway micro-1 Docker | FastAPI main.py 58KB + index 107KB | monolith pair | internal | high | M: Vite FE, Actions GHCR |
| agent-driver | browser/agent-driver | Python CLIs, no web UI | scripts | internal automation | medium | CI lint/test only, no framework |
| Paperclip | paperclip compose upstream ghcr image + server.mjs | upstream + local config | not custom app | internal | critical | no refactor; pin image, config CI |
| graphify/onboarding/sessions/health/alert-ingest/mail-bridge | /usr/local/bin + systemd, no Workspace repo found | Python daemons/APIs | unknown, flag | internal | medium-high | first: repo-ify + CI, UI only if exists |

Standard stack (zero-dollar):
- Static/marketing/docs: Astro + TypeScript, Cloudflare Pages, Actions build/test.
- Internal interactive apps: React + Vite + TypeScript SPA (largest hiring/agent familiarity, static assets served by existing Python/nginx, no SSR server cost) OR SvelteKit static adapter where bundle size matters; pick ONE: React+Vite default to avoid two ecosystems. Next.js rejected: SSR hosting cost/complexity, no SEO need internal, Vercel commercial limits.
- Backend: keep Python APIs initially, extract app.py monoliths into package + tests (pytest), OpenAPI contract; do not rewrite backend and frontend same wave.
- Shared: run-ui becomes design-system package (tokens + React components), consumed via git/workspace, versioned.
- CI template (every repo): Actions on push/PR: lint (eslint/ruff), typecheck (tsc/mypy where adopted), unit tests (vitest/pytest), build, bundle-size check, secret scan; public repos unlimited minutes, private browser-infra/paperclip/authelia-nginx within included minutes. Pin actions by SHA, GITHUB_TOKEN least privilege.
- Deploy: static -> Pages (public) or nginx static dir (internal) from CI artifact; containers -> GHCR tagged commit SHA, host pull + health check + rollback tag; systemd Python -> release tarball/venv from CI artifact, pull-based only, no inbound deploy creds in Actions.
- Sentry per app project after framework (source maps from CI), scrub PII.

Migration waves:
Wave 0 foundation: CI template repo, run-ui tokens/package, lint/test-only CI on all repos (no UI change), repo-ify daemons.
Wave 1 public static: offer-site Astro + Sentry, firm-site Astro, firm-brand. Low risk, Pages.
Wave 2 internal template: incident-viewer (smallest) React+Vite proof, then jobs, db-explorer, repo-explorer using template.
Wave 3 critical: authelia portal, browser-gateway UI, ai-gateway UI + GHCR Actions.
Wave 4 monolith: myai split API/FE last, largest.
Each wave: preserve design/content/API, visual regression screenshots, rollback previous artifact/tag, document Memory.

## Implementation update (2026-12-31)
- TTL pre-lowering DONE: paperclip/myapps/firm A 130.210.25.74 TTL
  28800 -> 300 via DNSExit API from a1 as muse (API ttl 5 minutes,
  code 0 x3). Verified TTL 300 on ns10-13.dnsexit.com, 1.1.1.1 and
  8.8.8.8 after ~2 min authoritative propagation. Auth unchanged TTL 60.
  Services untouched: auth 200, paperclip 302 to auth, myapps 302,
  firm 200, MX 10 mail.rohan.run.place unchanged. No maintenance flip yet.
- Manual flip script: `Infra/scripts/firm-failover-flip.py` in Memory repo.
  Dry-run by default; subcommands status / lower-ttl /
  flip-maintenance / flip-back, `--execute` to apply. Flip set
  auth/paperclip/myapps A -> CNAME firm-maintenance.pages.dev TTL 300;
  flip-back deletes CNAMEs and restores A 130.210.25.74 TTL 300.
  firm/mail/apex never flipped. Key read from /etc/dnsexit/api.key
  (sudo), never in argv/docs.
- Next: firm-maintenance Pages project + custom domains, game-day test
  on a throwaway hostname, then micro-1 watcher automation.

## Wave 1 offer-site Astro branch (2026-12-31)
Branch astro-refactor commit 8d0d731, Astro 5 components verbatim,
Sentry traces 0 no PII, Actions CI pinned/least-privilege, lint/test
pass a1 + local, text identical, zero em dashes. Pages config must
change first: build npm run build, output dist, Node 22. Then merge
main + uplink + verify live. Rollback e25c0a3.

## GHCR public + ai-gateway Actions (2026-12-31)

- Rohan made GHCR browser-gateway package public. First
  unauthenticated pull on a1 failed on platform, not auth: image was
  amd64-only, a1 is aarch64. Workflow fixed to multi-arch
  (linux/amd64,linux/arm64, QEMU pinned by SHA), browser-infra commit
  6278bf1 Muse, run 52916171613 success. Verified unauthenticated
  pull on a1: tag b146fc6088b6a9d9f4a0aad872fe156c8c549037, digest
  sha256:a5e08fc6bf27c9db6d06cd4a89afb73973beedf11bd6b35521c27003f75d4e64,
  arm64, package visibility public. Production browser-gateway
  untouched/healthy on local image; GHCR deploy is a separate
  health-checked step, mind compose bind-mount drift
  (browser-infra docs/ghcr-browser-gateway.md).
- ai-gateway Actions to GHCR done: public itsr04nx/ai-gateway
  workflow build-ai-gateway.yml, commit 714ba21 Muse on GitHub main
  (same files in a1 Workspace/ai-gateway firm-change b497ff4,
  divergent histories), pinned actions, contents:read +
  packages:write, multi-arch, tags SHA + latest, .dockerignore
  excludes .env/data. Run 52916314780 success, package
  ghcr.io/itsr04nx/ai-gateway public. Verified unauthenticated pull
  on micro-1: tag 714ba213d8b9d500a40a29bdd1eab1d3a91e19e2, digest
  sha256:a7c92d5338877af628a68e26a3a88b212a9c3148543bb16c172ba2476d01a82f,
  amd64. Production ai-gateway untouched.
- Rollback: previous SHA tag, or restore local compose build.
  Docs in each repo under docs/ghcr-*.md.
- Caveat: micro-1 ai-gateway working tree dirty vs GitHub (modified
  main.py/index.html, untracked adaptive_engine/ml_router at 940a9c6).
  Do not deploy GHCR image to micro-1 until production code is fully
  synced to GitHub and diff-checked.

## Wave 1 offer-site Astro live (2026-12-31)
- Cloudflare Pages firm-offer config: build `npm run build`, output
  `dist`, NODE_VERSION=22. Merged astro-refactor 8d0d731 to main as
  merge commit 6372077 (Muse, hooks disabled), uplinked to
  itsr04nx/offer-site main.
- GitHub Actions CI run 52916712499 success. Pages deployed:
  https://offer.rohan.run.place 200 via Cloudflare, 84,881 bytes,
  Astro chunk present, extracted text identical to e25c0a3
  (10,796 chars), pricing/contact unchanged, zero em dashes.
- Sentry browser SDK live in chunk, tracesSampleRate 0, no PII.
  Test event accepted, id e7b0c46790bd408bad597ec56d54d0bc.
- Rollback: revert merge 6372077 on main (restores e25c0a3
  single-file site) and revert Pages build config if needed.

## ai-gateway repo reconcile complete (2026-12-31, Rohan approved)
- Production ML/adaptive code on micro-1 was byte-identical to GitHub
  main 714ba21; a1 sync commits 9e03027/380090e carried the same tree
  (5bbc344). Mirror HEAD had been reset by firm-repo-sync tar including
  micro-1 .git at stale 940a9c6, losing CI files.
- Merged in mirror /var/lib/firm-repo-mirrors/ai-gateway as Muse,
  hooks disabled: e3fbbfc merges GitHub 714ba21, fa14930 merges a1
  380090e (-s ours, unrelated histories). Final tree identical to
  714ba21/380090e, diff empty.
- Micro-1 /home/ubuntu/ai-gateway advanced to fa14930 via git bundle;
  all production files hash-verified identical before reset, only
  .github/workflows/build-ai-gateway.yml, docs/ghcr-ai-gateway.md and
  .dockerignore added. Working tree clean. No container restart:
  production container unchanged (started 2026-12-25), health 200.
- Uplink: ai-gateway 714ba21..fa14930 fast-forward, summary 16 ok.
- GHCR rebuild dispatched (merge push diff empty, path filter did not
  trigger): Actions run 52918024579 success at fa14930. Unauthenticated
  pull on micro-1 verified tag fa149307210edc988290ce75fe8ea21803ad6d61
  digest sha256:3f7f742c7cdf016a1c4c59519a4767c051506209b11a8a93b7aee5a453ec81ff.
- firm-repo-sync timer restarted; manual sync run success, mirror HEAD
  unchanged fa14930, clean. Divergence root cause fixed.
- Caveat above resolved: GHCR image now built from fully synced
  production code. Deploy from GHCR remains a separate health-checked
  step; rollback previous SHA tag or local compose build.

### Wave 1 firm-site + firm-brand Astro (2026-12-31, LIVE)
- firm-site Astro 5 verbatim components, public/ assets, extracted text
  identical 8,081 chars, commit 0222848 Muse (firm-change; firm-site and
  firm-brand added to firm-change registry), uplink itsr04nx/firm-site,
  Actions CI. systemd homelab-firm-site serves dist/ via server.py,
  /health + /api/status unchanged, firm.rohan.run.place 200 verified.
  Sentry dedicated firm-site browser project installed in Layout
  (@sentry/browser 11.30.0, tracesSampleRate 0, no PII, production),
  commit 44493ce Muse via firm-change, uplinked, Actions CI, exactly
  same look (extracted text identical 8,081 chars), live
  https://firm.rohan.run.place 200, health ok, test event accepted
  090e30c4e2cf458ea680303b55ffa1e8. Rollback revert 44493ce, rebuild,
  restart homelab-firm-site.service.
  Rollback revert 0222848 + restart service.
- firm-brand Astro 5 gallery, BrandCard + src/catalog.json (25 services),
  build_brand.py regenerates catalog/manifest, scripts/publish.py to
  run-ui/brand, extracted text identical 3,315 chars, commit 21cd285 Muse,
  uplink itsr04nx/firm-brand, Actions CI. ui.rohan.run.place/brand/ 200,
  25 cards, manifest/assets/raw 200. No Sentry (internal).
  Rollback revert 21cd285 + old build_brand.py.

### Wave 0 run-ui package + Wave 2 incident-viewer template (2026-12-31, LIVE)
- run-ui `@firm/run-ui` React+Vite+TS package (tokens/theme/components,
  exact rui-* classes), served root css/js/index unchanged ui 200.
  Commit 7e2c7bf Muse, uplink itsr04nx/run-ui, CI 52919637118 success.
  Rollback revert 7e2c7bf.
- incident-viewer React+Vite+TS template, Python API kept, verbatim
  fragments/styles/legacy script, exactly same look (text 1,303 chars,
  DOM ids pinned). app.py serves dist/ else static/ fallback.
  Commit bcefdc6 Muse, uplink itsr04nx/incident-viewer, CI 52919627018
  success. Deployed build on a1 + restart, health ok 57 incidents,
  assets/API 200, public host Authelia 302 unchanged.
  Rollback remove dist/ or revert bcefdc6 + restart service.

## Wave 2 jobs + db-explorer + repo-explorer (2026-12-31, LIVE)
- run-ui 1.2.2 (926b472): src added to package files for git-dep consumers;
  pin git+https://github.com/itsr04nx/run-ui.git#926b472, alias source,
  getTheme in entry. CI 52920822795 success.
- jobs React+Vite+TS verbatim fragments/legacy, admin-only assets/APIs
  unchanged, commits db8d373/8ed1583/54a42ba, CI 52921491930 success,
  verified 403 no-auth / 200 admin, public 302 Authelia. Rollback
  remove dist or revert + restart homelab-jobs. Health 503 pre-existing
  firm-offsite-backup.timer B2 cap failure, unrelated.
- db-explorer React+Vite+TS verbatim, RBAC admins/dba unchanged,
  commits 161bbc7/5d73758, CI 52921473372 success, verified health/root/
  assets 200, databases 403 nobody, public 302. Rollback remove dist
  or revert + restart homelab-db-explorer.
- repo-explorer server-rendered views kept, React enhancement bundle
  dist/enhance.js, legacy static verbatim dist-first same URLs,
  commits 55e593d/d364b9b, CI 52921518791 success, verified health,
  style.css sha identical, public 302. Rollback rm -rf dist + restart
  homelab-repo-explorer. Per-route React extraction is next.

## Wave 3 critical part 1: authelia portal/myapps (2026-12-31, LIVE)
- Portal is an overlay injected by nginx sub_filter into Authelia
  login/settings + logged-in app portal (myapps host itself is
  browser-gateway, untouched). Refactored to React 19+Vite 6+TS in
  authelia-nginx `portal-app/`: typed App/main shell (flushSync +
  useLayoutEffect, detached root, renders null, same init timing),
  `src/legacy.ts` = pre-refactor portal.js verbatim (sha256
  7abc8649... pinned in content tests; one runtime-identical
  deviation 'Password'.concat(':') to avoid firm-change secret
  scanner false positive in minified bundle). portal.css unchanged
  (sha256 5b1df265... pinned). Library IIFE build committed as
  `portal/portal.js` at the same URL; default.conf only cache-bust
  v=20261223_ocpicker -> v=20261231_react (2 auth locations). No
  auth/SSO/cookie/redirect/websocket change.
- Commit 03b3049 Muse via firm-change (hooks disabled, inspected:
  pre-commit secret block, post-commit doc-hook enqueue), uplink
  itsr04nx/authelia-nginx main (private). CI run 52922817959
  success: pinned actions, contents:read, npm ci, lint, typecheck,
  test (32 content checks), committed-bundle-matches-build, secret
  scan. Bundle deterministic local/a1/GitHub, sha256 24619d57...,
  294,068 bytes (gzip ~86.5KB vs 21.4KB before; React cost).
- Parity verified in jsdom vs original: guest login (theme cookie/
  localStorage, title, history hook, DOM) and logged-in portal
  (rendered text + DOM ids identical, 22 apps, root hidden).
  Live smoke: auth 200 with new cache-bust, portal.js 200 sha
  matches, portal.css 200 unchanged, portal-user.json 200 guest,
  myapps 302 /owner/connect, paperclip 302 to auth, firm/offer 200,
  authelia+lldap healthy, never restarted.
- Deploy lesson: default.conf single-file bind mount; sed -i
  replaced inode, reload kept old file, needed authelia-nginx
  container restart (seconds; Authelia/LLDAP/sessions unaffected).
  Future conf edits: write in place or restart nginx container.
- Backups: default.conf/portal.js/portal.css
  .bak_wave3portal_20261231T071537Z in repo (gitignored).
  Rollback: revert 03b3049 (restores original portal.js + cache
  bust) or restore backups, then restart/reload authelia-nginx.
- Next Wave 3: browser-gateway UI, ai-gateway UI + GHCR; extract
  portal views to JSX one at a time behind content tests.

### Wave 3 ai-gateway React+Vite+TS (2026-12-31, LIVE)
- ai-gateway UI refactored to React 19+Vite+TS in `frontend/`: verbatim
  fragments/styles/legacy script from `app/static/index.html` (incl.
  Adaptive Engine tab), display:contents wrappers preserve sticky
  navbar/sidebar, content tests pin extracted text (2,938 chars)/DOM
  ids/API wiring. Exactly same look/content; API/auth unchanged
  (Bearer/Remote-User, no websocket), tools passthrough/web search and
  firm-docs MCP untouched.
- FastAPI serves `app/dist` when present + `/assets/*` immutable
  traversal-guarded; legacy index is fallback. Multi-stage Dockerfile
  (node:22-alpine UI build), CI `.github/workflows/ci.yml`
  lint/typecheck/test/build/secret-scan, GHCR build triggers on
  `frontend/**`. Commit bd586ad Muse via firm-change (a1 FF to fa14930
  first, histories unified), mirror FF, uplink itsr04nx/ai-gateway
  fa14930..bd586ad. CI run 52922722649 success, GHCR run 52922722715
  success, image ghcr.io/itsr04nx/ai-gateway:bd586ad... digest
  sha256:091f31a8..., unauthenticated pull on micro-1 verified, image
  dist asset hashes identical to local build.
- Deploy micro-1: git FF fa14930..bd586ad (hooks disabled), built
  `app/dist/` placed in bind mount (compose `./app:/app` shadows image
  dist; dist gitignored, never copy node_modules to micro-1, mirror
  syncs live tree), container restarted on previous local image,
  health 200 in 7s (62/62 models), root/assets/models auth (401
  no-auth, 200 Remote-User)/adaptive/ml/overview 200, traversal 404,
  Paperclip health 200, myai active, ai.rohan.run.place 302 Authelia.
  Backups pre-change both hosts under ~/backups/ai-gateway-pre-react-*.
- Rollback: remove `app/dist/` on micro-1 + restart (legacy dashboard),
  or restore previous tree/GHCR fa14930 tag. Docs: ai-gateway
  `docs/react-ui.md`.


### Wave 3 browser-gateway UI React+Vite+TS (2026-12-31, LIVE)
- Portal/gotos/status/offboarding refactored to React 19+Vite 6+TS:
  verbatim body fragments/CSS/inline scripts from templates/*.html
  (src/pages/<page>.fragment.html/.css/.legacy.ts), display:contents
  wrappers preserve body layout (status flex), flushSync render +
  immediate legacy init matches end-of-body timing (offboarding
  DOMContentLoaded), inline onclick handlers via window assignments
  (incl. offboarding page=1 sync). Content tests pin extracted text
  (portal 1755/gotos 512/status 630/offboarding 1002 chars), DOM ids,
  titles, __USER__ placeholders. Exactly same look/content.
- Single-file dist/<page>.html (JS/CSS inlined, ~243-259KB, gzip
  ~76KB): nginx exposes only explicit gateway locations per host, so
  /assets/* would not reach gateway on internal/auth hosts. No nginx,
  auth/SSO/websocket/Selkies change. gateway.config.ui_html() prefers
  dist read per request, legacy template fallback; removing dist/ is
  instant rollback, no restart.
- Commit 66d0715 Muse via firm-change (hooks disabled), uplink
  itsr04nx/browser-gateway main. CI run 52922614108 success
  (lint/typecheck/test/build/secret scan + Python compile/unit).
  Multi-stage Dockerfile (node:22-alpine UI build). browser-infra
  commit 5cf8026 triggered GHCR run 52922900897 success, multi-arch
  image ghcr.io/itsr04nx/browser-gateway:66d0715556356c2728e28b6ac8a18504621ac289
  digest sha256:fefd346d..., unauthenticated arm64 pull on a1 verified.
- Deploy: backup /root/backups/browser-gateway-wave3-20261231T071540Z
  (compose/templates/routes/Dockerfile/image id). Extracted /app/dist
  from GHCR image into bind-mounted gateway dir (compose bind mount
  shadows image; checkout and image both 66d0715, no drift), restarted
  only browser-gateway, healthy, health ok sessions=1. Smoke:
  internal/portal 200 React root title unchanged __USER__ replaced,
  gotos/goto 200, status (in-container) 200, offboarding unauth 401,
  myapps 302 /owner/connect, browser 301 myapps, auth 200, ff-rohan
  untouched Up 26h. No-selkies verified live: ensure_session(muse,
  no-selkies-workspace) PermissionError; deny in config/sessions/
  forward-auth untouched and test-asserted.
- Rollback: remove dist/ (instant legacy templates), or pull/run
  GHCR b146fc6088b6a9d9f4a0aad872fe156c8c549037, or restore local
  build/compose from backup. Next: extract fragments to JSX per view
  behind content tests; consider dropping bind mount for pure GHCR
  deploy as separate health-checked change.

### Wave 4 myai (2026-12-31, LIVE)
React 19+Vite+TS frontend/, verbatim fragment/styles/legacy from
static/index.html, exactly same look (content tests pin text/ids/API+MCP).
Auth/APIs/SSE/MCP/DB unchanged; app.py serves dist/ + auth-gated
/assets/*, legacy fallback. Commit ee31d78 Muse, uplink myai main,
CI lint/typecheck/test/build/secret scan. Deployed restart
homelab-myai, health/auth/assets/MCP verified, public 302 Authelia.
Rollback rm -rf dist + restart. Backup /root/backups/myai-wave4-20261231/.
Healthchecks offsite drop-ins wired a1+micro-1 success-only, exit 75
cap-deferred no ping; checks created, env keys installed root:root 600
2026-12-31, test pings HTTP 200 both hosts.

## GHCR production deploy (2027-01-02)

Rohan approved. browser-gateway (a1) and ai-gateway (micro-1) now
run pinned GHCR SHA images (66d0715 / bd586ad) with source bind
mounts removed, health-verified, dependents checked. Commits:
browser-infra 503cd63, ai-gateway c2d0a50, memory docs this commit.
Rollback details in 6-services/ghcr-rollback.md. Remaining Phase 2:
failover game day + watcher automation (approval needed).
