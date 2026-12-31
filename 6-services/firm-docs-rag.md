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
