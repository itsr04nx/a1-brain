# GHCR rollback: browser-gateway and ai-gateway images

Summary copied into Memory 2026-12-31 so firm-docs RAG retrieves it
exactly. Full docs: browser-infra docs/ghcr-browser-gateway.md and
ai-gateway docs/ghcr-ai-gateway.md; history in
external-offload-phase2-plan.md.

## GHCR rollback procedure

Images are built by GitHub Actions and tagged by source commit SHA
plus latest. Both packages are public, multi-arch
linux/amd64,linux/arm64, and pull unauthenticated:

- ghcr.io/itsr04nx/browser-gateway:<gateway-source-SHA>
- ghcr.io/itsr04nx/ai-gateway:<sha>

To roll back a GHCR deploy, pull and run the previous SHA tag instead
of latest, then health-check the container. Never roll back by
rebuilding on the host first; the previous SHA tag is the rollback
artifact. Full rollback: restore the local compose build
(build: ./gateway for browser-gateway, local build for ai-gateway)
and recreate the container.

## Verified state (2026-12-31)

- browser-gateway: workflow in private itsr04nx/browser-infra,
  actions pinned by SHA, permissions contents:read + packages:write.
  Rohan made the package public. Verified unauthenticated arm64 pull
  on a1 of tag b146fc6088b6a9d9f4a0aad872fe156c8c549037.
  Production container still on the locally built image; GHCR deploy
  is a separate health-checked step. Mind compose bind-mount drift:
  the gateway source bind mount can shadow image code.
- ai-gateway: workflow in public itsr04nx/ai-gateway, package public,
  verified unauthenticated amd64 pull on micro-1. Production
  container untouched. Do not deploy the GHCR image to micro-1 until
  production code is fully synced to GitHub and diff-checked.

## Production GHCR deploy (2027-01-02)

Rohan approved deploying GHCR images to production. Both services
now run pinned GHCR SHA tags with source bind mounts removed:

- browser-gateway on a1: ghcr.io/itsr04nx/browser-gateway:66d0715556356c2728e28b6ac8a18504621ac289
  (digest sha256:fefd346d..., arm64). Compose in browser-infra
  commit 503cd63. gateway:/app mount removed; data/profile/squid/
  lldap/docs/run-ui mounts unchanged. Backup (root-only):
  /root/backups/ghcr-deploy-20270101T190945Z/ on a1. Verified healthy,
  /health ok sessions=1, auth 200, myapps 302, paperclip 302,
  ff-rohan untouched, ensure_session("muse") PermissionError
  (no-selkies-workspace deny intact).
- ai-gateway on micro-1: ghcr.io/itsr04nx/ai-gateway:bd586ad055567dd41516556a82534b767927a057
  (digest sha256:091f31a8..., amd64). Compose commit c2d0a50 in
  ai-gateway repo, micro-1 HEAD advanced to c2d0a50. ./app:/app
  mount removed; data volume + .env unchanged. Backup (root-only):
  /root/backups/ghcr-deploy-20270101T190955Z/ on micro-1. Verified
  /health ok 62/62 models auth_synced, dashboard 200, ml/adaptive
  status 200, /v1/models still Bearer-gated, myai/paperclip/auth/
  myapps dependents responding.

Rollback either service: restore backed-up compose (local build +
source mount), recreate only that service, health-check. Previous
local images kept on hosts (browser-browser-gateway 9ec5d693,
ai-gateway-ai-gateway 8d641696). Or pin previous GHCR SHA tag
(browser b146fc60..., ai fa149307...) and recreate.
