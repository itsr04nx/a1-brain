# Firm docs RAG (documentation search)

Deployed 2026-12-31 on micro-2. Vectorized Memory documentation for fast
retrieval instead of grepping markdown files.

## Architecture
- Corpus: Memory repo (itsr04nx/a1-brain) markdown and text files only
  (allowlist .md/.txt), cloned to /opt/firm-docs/corpus on micro-2.
- Indexer: /opt/firm-docs/indexer.py, heading-based chunks, secret
  redaction before embedding, content-hash incremental reindex (only
  changed files re-embedded, removed files deleted), metadata path,
  heading and Memory commit per chunk.
- Embeddings: fastembed BAAI/bge-small-en-v1.5, local CPU, no external
  API, no token cost.
- Store: sqlite-vec vectors plus FTS5 keyword index in
  /opt/firm-docs/firm-docs.db, hybrid reciprocal-rank fusion search.
- API: /opt/firm-docs/server.py, systemd firm-docs.service, binds the
  Tailscale address 100.107.161.3 port 8471 only. No public exposure,
  no nginx vhost, no DNS record.
- CLI: firm-docs search "query" [--k N], firm-docs health.
  Default endpoint http://100.107.161.3:8471, override FIRM_DOCS_URL.
- Reindex: firm-docs-index.timer daily and after Memory uplink; the
  indexer fetches origin main and no-ops when hashes are unchanged.

## Operations
- Health: curl http://100.107.161.3:8471/health
- Search: firm-docs search "how to roll back offer page"
- Manual reindex: sudo systemctl start firm-docs-index.service
- Logs: journalctl -u firm-docs -u firm-docs-index

## Rollback
- sudo systemctl disable --now firm-docs.service firm-docs-index.timer
- rm -rf /opt/firm-docs and the firm-docs CLI; documentation grep
  workflow is unaffected. No DNS or proxy change to revert.

## Agent tool access (MCP, 2026-12-31)
- MCP stdio server: /usr/local/bin/firm-docs-mcp on a1 and micro-2
  (source /opt/firm-docs/firm-docs-mcp.py on micro-2, stdlib only).
  One tool: firm_docs_search {query, k} -> path/heading/snippet/score.
- OpenCode/Paperclip config: add MCP server command
  ["firm-docs-mcp"] (type local/stdio). No network listener added;
  the wrapper calls the Tailscale-only API above.
- Verified 2026-12-31: initialize + tools/list + tools/call
  "restore from Backblaze B2 restic backup" returned the Phase 1
  rollback runbook section 7, elapsed 0.028s.
- AI gateway (micro-1): function-tool passthrough yes, built-in
  web_search/web_fetch yes (Parallel MCP client + /v1/tools/search),
  embeddings no, MCP server endpoint no, custom tool registry no.
  Gateway-native firm_docs_search built-in (like web_search) is a
  future gateway code change requiring a production restart;
  MCP wrapper above needs no gateway change.

## Enabled in agent configs (2026-12-31)
- Paperclip OpenCode config (/home/paperclip/.config/opencode/opencode.json):
  mcp.firm-docs local command /usr/local/bin/firm-docs-mcp, enabled.
- OpenCode service config (/home/ubuntu/.config/opencode/opencode.json):
  same mcp.firm-docs entry, enabled.
- myai: mcp_servers row for rohan, slug firm_docs, stdio
  python3 /usr/local/bin/firm-docs-mcp (myai stdio allowlist),
  enabled, status ready, tool firm_docs_search. No UI change.
- Backups taken before edits: opencode.json.bak_firmdocs_* beside
  each config, myai.db.bak_firmdocs_* beside the database.
  Rollback: restore backup or remove/disable the firm-docs entry.
- GHCR rollback and Paperclip optimisation summaries added as
  ghcr-rollback.md and paperclip-optimisation.md for exact RAG hits.
