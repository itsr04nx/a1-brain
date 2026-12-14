# Netdata

> **Owner:** IT Operations · **Last reviewed:** 2026-12-14

Netdata watches host pressure on `a1` (2 vCPU, 11 GiB, 96 GB) and forwards alarms to
the alert ingest. The recurring signals are:

| Alarm | Meaning | First check |
|---|---|---|
| `system.cpu` > 90% | vCPU saturation | `docker stats --no-stream`, `ps -eo pcpu,args --sort=-pcpu \| head` |
| `ram` high | memory pressure | `free -h`, container limits |
| `disk_space_usage` > 90% | root filesystem | `df -h /`, `docker system df` |
| load average high | runnable queue | number of `opencode serve` processes |

## CPU reality on `a1`

Paperclip plus concurrent `opencode serve` workers can consume the whole host. The
correct response is to **reduce concurrency / batch runs**, not to restart Paperclip
mid-incident. A sustained alarm with no user-visible impact is SEV-3, not SEV-1.

## Disk

Browser profile volumes (Selkies) are the largest consumer. `docker image prune -a
--filter until=168h` and profile cleanup are safe; `docker system prune --volumes` is
never safe.
