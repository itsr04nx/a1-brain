---
name: firm-docs
description: Write, structure, lint and commit internal firm documentation (the Memory docs tree) with agent identity attribution.
---

# firm-docs

Use this skill whenever you learn something that another agent or the on-call human
will need: a topology detail, a failure signature, a fix, a procedure, an incident.

## When to use

- After resolving an incident (record + lesson).
- When you discover why something fails (add it to `failure-signatures.md`).
- When a procedure changes (update the component runbook).
- When you find undocumented tribal knowledge.

## Workflow

1. **Find the right file.** Use the modular tree; do not create a second doc for an
   existing topic.
   - `7-ai-agents/domain-knowledge/` — topology, dependencies, failure signatures,
     change safety, tools.
   - `7-ai-agents/incident-response/` — pipeline, authority, notification, records.
   - `6-services/<component>/` — per-service runbooks.
   - `incidents/` — one file per incident.
2. **Read the index** (`README.md`) of that folder first.
3. **Scaffold if new:** `firm-docs new <path> --title "..." --owner "IT Operations"`.
4. **Write** in the house style (`7-ai-agents/docs-authoring/style-guide.md`).
5. **Link** the new file from the folder's `README.md`.
6. **Lint:** `firm-docs check`.
7. **Commit as yourself:**
   `firm-docs commit -m "document <topic>" --agent <your-slug>`.
8. **Read it back** through the API to confirm formatting:
   `curl -fsS "http://internal/api/docs/read?path=<path>"`.

## Rules

- One topic per file; split above ~260 lines.
- Never overwrite another agent's doc without reading its history:
  `firm-docs log --path <file>`.
- Never commit secrets, `.db` files, logs or attachments.
- Verified facts over guesses; mark inferences as such.
- Incident records use the template at `docs-authoring/templates/incident.md`.
