# Paperclip Service Configuration

> **Owner:** IT Operations · **Last reviewed:** 2026-12-25 · **Status:** current
> **Related:** [Services map](../services-map.md), [OpenCode](../opencode/README.md), [Architecture & Topology](../../7-ai-agents/domain-knowledge/architecture-and-topology.md)

## Purpose

Runbook for the Paperclip AI Orchestrator service (`paperclip.service`, port `3100`) at `https://paperclip.rohan.run.place`. Covers the systemd service configuration, concurrency controls, memory limits, and performance tuning.

## Service Overview

Paperclip is the AI orchestrator that manages agent runs, provides the web interface at `https://paperclip.rohan.run.place`, and coordinates with OpenCode for workspace management.

### SystemD Service Configuration

**Service file:** `/etc/systemd/system/opencode-paperclip-serve.service`

**Current Configuration:**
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

**Updated:** 2026-12-25 (increased from 512M/768M to 1536M/2560M)

- **MemoryHigh=1536M**: Soft memory limit, triggers pressure when exceeded
- **MemoryMax=2560M**: Hard memory limit, terminates the service if exceeded

This increase was implemented to handle higher memory usage from concurrent agent runs and larger AI model operations.

### Concurrency Control

**Updated:** 2026-12-25 (increased from max 2 to max 4 concurrent runs)

The opencilip binary implements a concurrency gate using file locks to limit the number of concurrent Paperclip/OpenCode runs on the 2-vCPU a1 node:

- **Max concurrent runs:** 4 (increased from 2)
- **Implementation:** File-based lock system with 4 slots (0-3)
- **Location:** `/home/paperclip/.paperclip-run-gate/slot{i}.lock`
- **Timeout:** 600 seconds (increased from 420 seconds)

### Concurrency Gate Implementation

The concurrency gate is implemented in `/usr/local/bin/opencilip`:

```bash
# Gate configuration
gate_max_wait="${PAPERCLIP_GATE_WAIT_SEC:-600}"  # 10 minutes timeout
gate_start=$(date +%s)

# Check for available slots (0-3)
for i in 0 1 2 3; do
    exec 9>"$gate_dir/slot$i.lock"
    if flock -n 9; then
        acquired=1
        break
    fi
    exec 9>&-
done
```

### Environment Variables

**Configuration file:** `/etc/opencode-paperclip-serve.env`

**Key environment variables:**
- `PAPERCLIP_GATE_WAIT_SEC`: Maximum wait time for concurrency gate (default: 600s)
- `PAPERCLIP_GATE_BYPASS`: Bypass concurrency gate when set to 1 (default: 0)
- `FIRM_AI_KEY`: API key for Firm AI Gateway integration
- `OPENCODE_CONFIG_CONTENT`: Configuration content for OpenCode

## Access & Authentication

### Web Interface

- **URL:** `https://paperclip.rohan.run.place`
- **Backend:** `http://172.30.0.7:3100` (paperclip container)
- **Auth:** Admin / SSO via Authelia
- **Network:** Available on both `authelia_default` (172.18.0.12) and `browser-net` (172.30.0.7) networks

### API Access

- **Local API:** `http://127.0.0.1:4097` (systemd service)
- **Container API:** `http://172.30.0.7:3100` (paperclip container)
- **OpenCode Integration:** Uses persistent daemon at `:4097` for faster startup

## Monitoring & Health Checks

### System Monitoring

- **Netdata:** Monitors CPU, memory, and process metrics
- **Uptime Kuma:** Monitor `Paperclip (A1)` probes `https://paperclip.rohan.run.place/` every 60s
- **Alerting:** CPU saturation triggers SEV-2 alerts when paperclip container exceeds 50% CPU for extended periods

### Performance Metrics

**Key indicators:**
- **CPU usage:** Monitor for sustained >50% usage (indicates saturation)
- **Memory usage:** Monitor against 1536M/2560M limits
- **Concurrency:** Monitor number of active opencilip processes
- **Load averages:** Monitor for sustained >2.0 on 2-vCPU node

## Performance Tuning

### Concurrency Management

The 4-concurrent-run limit is designed to:
- Prevent CPU saturation on the 2-vCPU a1 node
- Ensure responsive API performance
- Allow for concurrent agent runs without overwhelming the system

### Memory Management

The increased memory limits (1536M/2560M) accommodate:
- Larger AI model operations
- Concurrent agent run memory requirements
- Future growth in workload complexity

## Troubleshooting

### High CPU Usage

If paperclip shows sustained high CPU usage:
1. Check number of concurrent runs: `ps aux | grep opencilip`
2. Monitor load averages: `uptime`
3. Check for stuck processes or infinite loops
4. Consider reducing concurrency if needed

### Memory Pressure

If memory limits are approached:
1. Monitor: `docker stats paperclip`
2. Check: `free -h` for system memory
3. Review: `journalctl -u opencode-paperclip-serve.service`
4. Consider further memory limit increases if workload grows

### Concurrency Gate Issues

If processes hang waiting for gate slots:
1. Check for stuck locks: `ls -la /home/paperclip/.paperclip-run-gate/`
2. Monitor gate timeout: `PAPERCLIP_GATE_WAIT_SEC=600`
3. Check for orphaned processes: `ps aux | grep PPID=1`

## Configuration Changes

### Recent Updates (2026-12-25)

1. **Memory limits increased:** 512M/768M → 1536M/2560M
2. **Concurrency increased:** max 2 → max 4 concurrent runs
3. **Timeout increased:** 420s → 600s gate wait timeout

### Change History

- **2026-12-25:** Increased memory limits and concurrency to handle higher workload
- **Previous:** Lower limits were sufficient for initial workload but became restrictive

## Related Services

- **OpenCode:** Workspace management and agent execution (`:4096`)
- **Firm AI Gateway:** AI model provider (`http://100.100.224.19:4000/v1`)
- **Authelia:** Authentication and authorization (`:9091`)
- **Nginx:** TLS termination and reverse proxy (`:443`)

## Backup & Recovery

### Configuration Backup

- **Systemd service:** `/etc/systemd/system/opencode-paperclip-serve.service`
- **Environment file:** `/etc/opencode-paperclip-serve.env`
- **Binary:** `/usr/local/bin/opencilip`
- **Config:** `/home/paperclip/.config/opencode/`

### Service Recovery

- **Restart service:** `sudo systemctl restart opencode-paperclip-serve.service`
- **Check status:** `sudo systemctl status opencode-paperclip-serve.service`
- **View logs:** `journalctl -u opencode-paperclip-serve.service -f`
- **Force bypass:** `PAPERCLIP_GATE_BYPASS=1 opencilip <command>`

## Change Control

### Before Making Changes

1. Take backup: `sudo cp /etc/systemd/system/opencode-paperclip-serve.service /etc/systemd/system/opencode-paperclip-serve.service.bak`
2. Test changes in staging
3. Monitor performance metrics
4. Document changes in this file

### Commit Changes

```bash
firm-change commit paperclip-config -m "update paperclip service configuration" --actor <agent-slug>
firm-config-snapshot
```