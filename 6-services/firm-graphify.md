# Firm Graphify

> **Owner:** IT Operations · **Last reviewed:** 2026-12-25

## Overview

Firm Graphify is a knowledge graph system that provides cross-repo code analysis, entity correlation, and community clustering using open-source Graphify (graphifyy 0.9.x). It processes all 15 firm repositories to build a unified AST-based knowledge graph with cross-repo entity edges.

## Features

- **Cross-Repo Analysis**: Analyzes all 15 firm repositories using Tree-sitter AST extraction
- **Entity Correlation**: Connects related entities across repositories (domains, ports, endpoints, services, containers)
- **Community Clustering**: Automatically detects and clusters code communities using Graphify's algorithms
- **Interactive Visualization**: Generates interactive HTML graph visualization
- **API Access**: Knowledge graph available via JSON API at `/var/lib/firm-graphify/graph.json`
- **Incremental Builds**: Supports incremental rebuilds with cache preservation for performance

## Service Details

- **Query Server**: `firm-graphify.service` (runs on `127.0.0.1:17179`)
- **Rebuild Service**: `firm-graphify-rebuild.service` (oneshot, triggered by timer)
- **Rebuild Timer**: `firm-graphify-rebuild.timer` (incremental rebuilds every 30 minutes)
- **Build Script**: `/usr/local/bin/firm-graphify-build`
- **Query Script**: `/usr/local/bin/firm-graphify-server`
- **Data Directory**: `/var/lib/firm-graphify/`
- **Graph Output**: `graph.json`, `graph.html`, `meta.json`
- **Stage Directory**: `/var/lib/firm-graphify/stage/` (temporary staging area)

## Architecture

### Build Process
1. **Staging**: Copies non-secret tracked files from all repos to stage directory
2. **AST Extraction**: Runs Graphify's Tree-sitter parser on each repository
3. **Graph Merging**: Combines individual repo graphs into unified graph
4. **Entity Enrichment**: Adds cross-repo entity edges from code intelligence index
5. **Community Detection**: Runs Graphify's community clustering algorithm
6. **Export**: Generates JSON graph and interactive HTML visualization

### Data Flow
```
Repositories → Stage → Graphify AST → Individual Graphs → Merged Graph → 
Entity Enrichment → Community Clustering → Final Outputs
```

## File Processing

### Included Files
- Source code (`.py`, `.js`, `.ts`, `.sh`, `.md`, `.conf`, etc.)
- Configuration files
- Documentation (with secret filtering)
- Build files (excluding large binaries)

### Excluded Files
- Secret files (`.env`, `.key`, `.pem`, `.crt`, etc.)
- Binary files (images, fonts, archives)
- Large files (>512KB)
- Build artifacts (`node_modules`, `__pycache__`, etc.)
- Git metadata (`.git/`)

## Access Control

- **Query Service**: Runs on `127.0.0.1:17179` (local access only)
- **Build Service**: Runs as root (requires access to all repositories)
- **Filesystem Access**: Read-only access to firm repositories

## Operations

| Action | Command |
|---|---|
| Start Query Service | `systemctl start firm-graphify` |
| Stop Query Service | `systemctl stop firm-graphify` |
| Restart Query Service | `systemctl restart firm-graphify` |
| Check Query Service | `systemctl status firm-graphify` |
| Manual Rebuild | `sudo systemctl start firm-graphify-rebuild` |
| Check Rebuild Timer | `systemctl status firm-graphify-rebuild.timer` |
| **Timer Schedule**: Runs every 30 minutes after boot (22:00 UTC daily for GitHub backup) |
| View Logs | `journalctl -u firm-graphify -f` |
| View Rebuild Logs | `journalctl -u firm-graphify-rebuild -f` |

## Health Check

```bash
# Check query service
curl http://127.0.0.1:17179/health

# Check graph metadata
cat /var/lib/firm-graphify/meta.json | jq '.nodes, .edges, .communities'

# Check recent build status
journalctl -u firm-graphify-rebuild -n 10
```

## Configuration

### Environment Variables
- `FIRM_GRAPHIFY_DIR`: Graph data directory (`/var/lib/firm-graphify`)
- `FIRM_GRAPHIFY_HOST`: Query server bind address (`127.0.0.1`)
- `FIRM_GRAPHIFY_PORT`: Query server port (`17179`)

### Dependencies
- Graphify Python package (`/opt/graphify-venv/`)
- NetworkX for graph operations
- SQLite FTS5 for code intelligence index
- Firm repositories in `/home/ubuntu/Workspace/*`

## Outputs

### Graph Files
- `graph.json`: Complete knowledge graph in JSON format
- `graph.html`: Interactive D3.js visualization
- `meta.json`: Build metadata and statistics

### Statistics
- Total nodes and edges in the graph
- Number of repositories processed
- Cross-repo entity correlations
- Community count and quality metrics
- Build performance metrics

## Integration

### With Repo Explorer
- Uses `REPOS_REGISTRY` from repo-explorer configuration
- Enriches graphs with code intelligence entities
- Provides data for `/api/intel/*` endpoints

### With Code Intelligence
- Reads from `/var/lib/firm-code-intel/index.db`
- Cross-correlates domains, ports, services, containers across repos
- Provides entity-based graph edges

## Change Log

- **2026-12-25**: Updated rebuild timer configuration to run every 30 minutes instead of daily. Enhanced build script with improved error handling, performance optimizations, and better memory management (MemoryHigh=384M, MemoryMax=768M).
- **2026-12-25**: Initial deployment. Added systemd services, build script, query server, and cross-repo entity enrichment.

## Related Services

- [Repo Explorer](repo-explorer.md) - Provides repository registry and code intelligence
- [Code Intelligence API](repo-explorer.md#code-intelligence-api) - Sourcegraph-style search and analysis
- [firm-code-intel-mcp](../../7-ai-agents/domain-knowledge/history-and-tools.md) - MCP server for code intelligence