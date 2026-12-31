# Selkies workspace exclusion for service and agent accounts

Implemented 2026-12-30 at Rohan's instruction, backfilled into Memory 2026-12-31.

## Why
Signing in as the `muse` service account auto-provisioned a Selkies Firefox
workspace (ff-muse container, 212 MB config volume, profile, Squid config)
that a non-human account will never use. Service and agent accounts get
least provision; waste on free-tier resources is engineered out.

## What exists
- LLDAP group `no-selkies-workspace` (id 69) for accounts that must never
  get Selkies workspaces.
- Members: muse, svc-paperclip, elizabeth-sinclair, george,
  infra-maintenance-agent, it-admin-agent, it-operations-agent,
  jennifer-walters, michael-o-connor, priya-raghavan,
  user-onboarding-agent.
- Humans rohan, jatin and admin are deliberately excluded and keep their
  workspaces.
- browser-gateway enforces the exclusion in ensure_session, forward-auth,
  workspace start and admin provision. Env `NO_SELKIES_GROUPS` defaults to
  `no-selkies-workspace`; deny wins over allowed groups.
- Commits: browser-gateway b146fc6; browser-infra 164d713 (private GitHub
  mirror created 2026-12-31).
- ff-muse container leftovers, config volume, profile and Squid config
  were removed.

## Verified
- ensure_session("muse") raises PermissionError.
- rohan unaffected; myapps returns 302 to SSO.

## Rules
- New service or agent accounts go into `no-selkies-workspace` at creation,
  before any portal sign-in, since first sign-in can auto-provision.
- Never add human accounts to the group.
- Rollback: remove the account from the group in LLDAP; the workspace
  auto-provisions again on next sign-in. Removing enforcement entirely
  means unsetting NO_SELKIES_GROUPS in browser-gateway and redeploying.
