# Paperclip optimisation (2026-12-29)

Summary copied into Memory 2026-12-31 so firm-docs RAG retrieves it
exactly. Service detail: paperclip/README.md.

## Paperclip optimisation changes

Applied 2026-12-29 to cut Paperclip compute and memory on a1:

- Concurrency gate reduced from 4 to 2 concurrent agent runs.
- Agent cooldowns increased from 10s to 300s.
- Idle OpenCode daemons stopped.
- ff-test and OpenHands dropped.
- Paperclip memory use fell from about 5.3GB to 4.2GB.

## Caveats

- Stopping an idle daemon can break dependents: stopping the idle
  OpenCode daemon left opencode-host returning 503, and heavy load
  coincided with MyAI showing unavailable. Before stopping or
  dropping a component, check what depends on it.
- Paperclip memory cap remains an open follow-up.
- The older paperclip/README.md describes the 2026-12-25 increase
  (gate 2 to 4, memory limits 1536M/2560M); the 2026-12-29
  optimisation above supersedes the gate value.
