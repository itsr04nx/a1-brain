# Incident Core — INC-2026-12-16-02

# INC-2026-12-16-02: High CPU Utilization on a1 Node - Recurrence

**Date**: 2026-12-16  
**Severity**: SEV-2  
**Duration**: Ongoing  
**Status**: Resolved (Project QuietOps `QUIETOPS-2026-12`, 2026-12-19)  

## Summary
System CPU utilization on a1 node reached critical levels (98.1%) due to high CPU usage by the paperclip container. This appears to be a recurrence of the same issue resolved earlier today (INC-2026-12-16-01), suggesting an underlying performance problem that persists after container restart.

## Timeline

### 16:23 UTC - Detection
- Netdata alert triggered: System CPU utilization (a1 optimized) = 98.1%
- Alert signature matches previously resolved incident INC-2026-12-16-01
- Source: `/etc/netdata/health.d/custom_cpu.conf`

### 16:23 UTC - Investigation Started
- Verified system state via multiple independent signals:
  - `free -h`: 11GiB total, 5.1GiB used, 1.0GiB free, 6.6GiB available
  - `uptime`: Load averages extremely high (5.48, 4.74, 5.00)
  - `docker stats`: paperclip container using 57.35% CPU
  - `ps aux`: Multiple paperclip bridge server processes detected

### 16:23 UTC - Root Cause Analysis
- Paperclip container (started 15:30 UTC) consuming 57.35% CPU
- Container was restarted as part of previous incident resolution (INC-2026-12-16-01 at 15:07 UTC)
- Multiple paperclip bridge server processes detected
- High CPU appears to be recurring pattern rather than one-time issue

## Current Status
- **CPU utilization**: System at critical levels, paperclip container at 57.35%
- **Memory**: Available memory adequate (6.6GiB)
- **Load averages**: Extremely elevated (5.48, 4.74, 5.00)
- **Container status**: Running but under heavy load

## Evidence
- Pre-investigation: `docker stats` shows paperclip at 57.35% CPU
- System load: `uptime` shows 5.48/4.74/5.00 load averages
- Container start time: 2026-12-16T15:30:13.017407497Z (post-previous incident restart)

## Root Cause (Hypothesis)
Paperclip container appears to have a recurring performance issue that manifests as high CPU utilization shortly after restart. This suggests either:
1. Memory leak or resource accumulation over time
2. Processing-intensive operations that trigger under certain conditions
3. Configuration or workload-related performance degradation

