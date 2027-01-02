# Writing Internal Firm Documentation

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

The docs API serves `/home/ubuntu/Memory`. Agents read it at runtime, so the tree is
part of the production system. Keep it modular, current and traceable.

## Structure

```
Memory/
  README.md                       # entry point
  0-overview/                     # cluster + network overview
  3-authelia/  4-nginx/  5-dns/   # component configuration detail
  6-services/
    README.md                     # service index
    authelia/  mail/  monitoring/ # one folder per component
  7-ai-agents/
    README.md
    agent-instructions.md         # firm-wide rules
    domain-knowledge/             # topology, failure signatures, change safety
    incident-response/            # pipeline, authority, notification, records
    docs-authoring/               # this folder
  incidents/                      # one file per incident
```

## Rules of thumb

- **One topic per file.** If a file passes ~200 lines, split it and link the parts.
- **Every folder has a `README.md` index** with a table of what is where.
- **Absolute paths, real IPs, real commands.** Readers are agents on this host.
- **State the owner, last review date and status** at the top.
- **Link, don't copy.** Duplicated paragraphs rot.
- **Record uncertainty explicitly** ("unverified", "assumed") instead of guessing.
- **Never put secrets** in docs; reference where they live instead.

## Templates

- [templates/service.md](templates/service.md) — a component runbook
- [templates/incident.md](templates/incident.md) — an incident record

## Checklist before committing

- [ ] `firm-docs check` passes (headings, modularity, no tabs) — uses backup binary `firm-docs.bak_*` when the search-CLI is active
- [ ] the index `README.md` links the new file
- [ ] commands were actually run, or are marked unverified
- [ ] committed as yourself: `firm-docs.bak_* commit -m "..." --agent <slug>` (the active `firm-docs` is a search-only CLI; authoring uses the backup binary)
