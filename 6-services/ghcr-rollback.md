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
