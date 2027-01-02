# Docs Git Workflow & Agent Attribution

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

`/home/ubuntu/Memory` is a git repository. Commits are **attributed to the agent** that
wrote them, with machine-readable trailers, so any sentence can be traced to a run.

## Commit

> Note: `/usr/local/bin/firm-docs` was replaced 2026-12-31 with a search-only CLI
> (queries the micro-2 RAG API). The authoring/commit commands below live in the
> backup binary `/usr/local/bin/firm-docs.bak_20261224T181547Z`; use that path for
> `commit`, `check`, `new`, `log`, and `status`.

```bash
firm-docs.bak_20261224T181547Z commit -m "document redis bind failure" --agent it-admin-agent
firm-docs.bak_20261224T181547Z commit -m "record INC-2026-12-14-13" --paths incidents/INC-2026-12-14-13.md
```

- Identity is chosen from `--agent` (slug or email), else `$FIRM_AGENT`, else git config.
- Known agents map to `Name <slug>@rohan.run.place`; unknown names are accepted as
  `Name <slug>@rohan.run.place`.
- The commit body always includes:

```
Agent: IT Admin Agent <it-admin-agent@rohan.run.place>
Agent-Slug: it-admin-agent
Run-Id: <PAPERCLIP_RUN_ID>        # when run inside Paperclip
Task-Id: <PAPERCLIP_TASK_ID>
Authored-At: 2026-12-14T19:20:00Z
```

- Message is auto-prefixed `docs(<slug>):` unless it already starts with
  `docs|incident|chore|feat|fix`.
- Commits are serialised with a lock (`.git/firm-docs.lock`) so concurrent agents do
  not corrupt the index.

## Trace an entry

```bash
firm-docs.bak_20261224T181547Z log -n 20 --path 6-services/authelia
git -C /home/ubuntu/Memory log --format='%h %an <%ae>%n  %s%n  %b' -- 6-services/authelia
git -C /home/ubuntu/Memory log --grep='Run-Id: <id>' -- all
```

The search-only `firm-docs` CLI (RAG search) is documented in
[6-services/firm-docs-rag.md](../../6-services/firm-docs-rag.md).

## Rules

1. Commit small and often — one topic per commit.
2. Never rewrite published docs history (`push --force`, `rebase -i`).
3. Never commit secrets, tokens, `.db` files or attachments.
4. If a merge conflict is in an index `README.md`, keep both rows, de-duplicate, and
   re-run `firm-docs check`.
5. The docs tree is local-first; do not push to an external remote.
