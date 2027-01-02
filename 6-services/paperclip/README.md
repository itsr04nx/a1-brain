# Paperclip AI Orchestrator Service

> **Owner:** IT Operations · **Last reviewed:** 2026-12-25 · **Status:** current
> **Related:** [Services map](../services-map.md), [Architecture & topology](../../7-ai-agents/domain-knowledge/architecture-and-topology.md), [OpenCode](../opencode/README.md)

## Purpose

Paperclip is the AI orchestrator service that manages agent workflows and provides the interface for AI-powered development tasks. It runs on `a1` host and serves as the central coordination point for various AI agents and tools.

## Endpoints

| Endpoint | Backend | Auth | Notes |
|---|---|---|---|
| `https://paperclip.rohan.run.place` | `http://172.30.0.7:3100` | Admin / SSO | Web interface for Paperclip management |
| `http://172.30.0.7:3100` | `paperclip.service` | Internal | Local API access |

## Service Architecture

### Systemd Service (`opencode-paperclip-serve.service`)

The Paperclip service runs as a persistent systemd daemon for optimal performance:

```ini
[Unit]
Description=Persistent OpenCode v2.4.4 Daemon for Paperclip Agents
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=paperclip
Group=paperclip
WorkingDirectory=/home/paperclip/workspaces
Environment=HOME=/home/paperclip
Environment=XDG_CONFIG_HOME=/home/paperclip/.config
Environment=XDG_DATA_HOME=/home/paperclip/.local/share
Environment=PATH=/opt/opencode/bin:/usr/local/bin:/usr/bin:/bin
Environment=OPENCODE_CONFIG_CONTENT={"permission":"allow"}
EnvironmentFile=/etc/opencode-paperclip-serve.env
ExecStart=/opt/opencode/bin/opencode serve --service --port 4097 --hostname 127.0.0.1
Restart=always
RestartSec=3
MemoryHigh=1536M
MemoryMax=2560M
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
```

### Memory Configuration

- **MemoryHigh**: 1536M (soft limit)
- **MemoryMax**: 2560M (hard limit)
- **Previous limits**: 512M/768M (increased 2026-12-25 to handle larger workloads)

### Agent Concurrency Control

Paperclip implements an atomic concurrency gate to manage agent execution on the 2-vCPU `a1` host:

- **Maximum concurrent runs**: 2 agents (reduced 4 to 2 on 2026-12-29 to match a1 vCPUs)
- **Implementation**: File descriptor lock system with 2 slots (0-1) in `/usr/local/bin/opencode-paperclip`
- **Gate wait cap**: 300 seconds (2027-01-02, was 600s). Queueing must not consume the whole adapter run timeout: a waiter that cannot get a slot in 300s exits 75 (retryable next heartbeat/cooldown) instead of starting a run with no time left. Polling is jittered (3-6s) to stagger waiters.

### Concurrency Gate Logic

The gate uses an inherited file descriptor lock system to prevent race conditions:

```bash
# Gate directory for slot locks
gate_dir="${HOME:-/home/paperclip}/.paperclip-run-gate"

# Maximum wait time for concurrency slot
gate_max_wait="${PAPERCLIP_GATE_WAIT_SEC:-300}"

# Try to acquire one of 2 slots (0-1)
for i in 0 1; do
    exec 9>"$gate_dir/slot$i.lock"
    if flock -n 9; then
        acquired=1
        break
    fi
    exec 9>&-
done
```

## Configuration Files

### `/usr/local/bin/opencode-paperclip`

Main entry point with concurrency gate and daemon attachment logic:

- **Environment variables**: `PAPERCLIP_GATE_WAIT_SEC`, `PAPERCLIP_GATE_BYPASS`
- **Daemon fallback**: Attaches to persistent systemd service or falls back to standalone mode
- **AI Gateway integration**: Auto-configures `firm-gateway` provider with available models

### `/usr/local/bin/firm-doc-hook`

Documentation sync hook that triggers Paperclip agent reviews for configuration changes:

- **Post-commit hooks**: Installs on firm repositories to trigger documentation reviews
- **Agent routing**: Routes to appropriate Paperclip agents based on repository type
- **Debouncing**: Prevents burst notifications with configurable delays

## Monitoring

### Uptime Kuma Monitor

- **Monitor ID**: Paperclip service health
- **Endpoint**: `https://paperclip.rohan.run.place/`
- **Group**: Development & Workspaces
- **Frequency**: 60 seconds with 2 retries, 30s retry interval

### Service Health Checks

```bash
# Check systemd service status
systemctl status opencode-paperclip-serve.service

# Check Paperclip API health
curl -sS https://paperclip.rohan.run.place/api/health

# Check concurrency gate status
ls -la /home/paperclip/.paperclip-run-gate/
```

## Performance Considerations

### Resource Usage

- **CPU**: High utilization during concurrent agent runs (monitor for saturation on 2-vCPU host)
- **Memory**: 1536M-2560M working set, scales with concurrent workloads
- **Storage**: `/home/paperclip/workspaces` for workspace files

### Concurrency Management

The 4-agent concurrency limit is designed to prevent CPU saturation on the 2-vCPU `a1` host. Monitor for:

- Load average exceeding 2.0 per CPU
- High CPU utilization (>80%) sustained for more than 10 minutes
- Memory pressure approaching MemoryMax limits

### Recent Changes (2026-12-25)

1. **Memory limits increased**: From 512M/768M to 1536M/2560M to handle larger workloads
2. **Concurrency increased**: From 2 to 4 concurrent agents to improve throughput
3. **Timeout extended**: From 420s to 600s to accommodate longer-running tasks

## Troubleshooting

### Common Issues

1. **Concurrency gate timeout**: Check for hung agent processes or resource contention
2. **Memory pressure**: Monitor `docker stats paperclip` and systemd memory limits
3. **API unresponsiveness**: Check Paperclip logs and restart service if needed

### Service Commands

```bash
# Restart the Paperclip service
sudo systemctl restart opencode-paperclip-serve.service

# Check service logs
journalctl -u opencode-paperclip-serve.service -f

# Monitor concurrency slots
ls -la /home/paperclip/.paperclip-run-gate/slot*.lock

# Clear stuck locks (caution)
rm -f /home/paperclip/.paperclip-run-gate/slot*.lock
```

## Backup and Recovery

### Configuration Backup

- **Systemd service**: `/etc/systemd/system/opencode-paperclip-serve.service`
- **Scripts**: `/usr/local/bin/opencode-paperclip`, `/usr/local/bin/firm-doc-hook`
- **Workspaces**: `/home/paperclip/workspaces` (backed via age-encrypted bundle)

### Service Recovery

1. Check service status: `systemctl status opencode-paperclip-serve.service`
2. Verify logs: `journalctl -u opencode-paperclip-serve.service`
3. Test API access: `curl https://paperclip.rohan.run.place/api/health`
4. If unresponsive, restart: `sudo systemctl restart opencode-paperclip-serve.service`

## Change History

- **2026-12-25**: Increased memory limits (1536M/2560M), concurrency (4 agents), and timeout (600s)
- **2026-12-13**: Previous configuration adjustments during CPU saturation incidents
- **2026-12-XX**: Initial service deployment and configuration

## Adapter timeout vs gate wait (2027-01-02)

The adapter `timeoutSec` clock starts when Paperclip spawns the run, so time spent
waiting for a concurrency-gate slot used to count against the 600s run timeout.
With gate wait also capped at 600s, a queued reasoning heartbeat could time out
before doing any work (CEO agent alert ROH-274 context).

Fix, verified 2027-01-02:

- Gate wait cap lowered 600s to 300s in `/usr/local/bin/opencode-paperclip`
  (backup `/root/backups/opencode-paperclip.bak_gate300_20270102`), jittered
  3-6s polling to stagger waiters, exit 75 on gate timeout.
- Adapter `timeoutSec` raised per model tier via Paperclip API (partial
  adapterConfig merge, model/command/env preserved): `firm/reasoning` 1500s
  (Elizabeth Sinclair CEO, Priya Raghavan), `firm/coding` 1200s (George),
  `firm/fast` 900s (all other agents). Worst case is now 300s queue + a full
  run budget, instead of queue eating the run.
- Reasoning heartbeat cooldowns staggered: CEO 420s, Priya 180s (Priya timer
  interval stays 14400s; CEO heartbeat timer remains disabled, wake-on-demand).
- Verification: CEO heartbeat invoke run `bac7ded0` succeeded in ~35s, exit 0,
  no error; agent list re-read confirms new timeouts with model/command intact.
- Rollback: restore wrapper backup and PATCH timeoutSec back to 600 /
  cooldownSec back to 300.
