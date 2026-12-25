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

- **Maximum concurrent runs**: 4 agents
- **Previous limit**: 2 agents (increased 2026-12-25 to improve throughput)
- **Implementation**: File descriptor lock system with 4 slots (0-3)
- **Timeout**: 600 seconds (increased from 420s 2026-12-25)

### Concurrency Gate Logic

The gate uses an inherited file descriptor lock system to prevent race conditions:

```bash
# Gate directory for slot locks
gate_dir="${HOME:-/home/paperclip}/.paperclip-run-gate"

# Maximum wait time for concurrency slot
gate_max_wait="${PAPERCLIP_GATE_WAIT_SEC:-600}"

# Try to acquire one of 4 slots (0-3)
for i in 0 1 2 3; do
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