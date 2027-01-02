# Workstream C: big RAM/IO consumers on a1 (2027-01-02)

Host: a1-agent 2 vCPU / 11 GiB, load ~1.1-3.7, swap 3.4-3.8/6 GiB, disk 81% (19G free).
Micros: micro-1 951 MiB (avail ~392 MiB, ai-gateway+mailpit), micro-2 951 MiB (avail ~375 MiB, koel+firm-docs RAG).

## 1. authelia-redis write churn: FIXED (RDB snapshots disabled)

Root cause is session explosion, not appendonly (appendonly was already off):
- 339,973 keys, all `authelia-session:*`, each ~736 B, sampled TTL median ~86 days
  (config: inactivity 30d, expiration 90d, remember_me 365d).
- used_memory 255.87M pinned at maxmemory 256mb, allkeys-lru, evicted_keys 951,048,
  expired_keys only 75. Real sessions compete with ~340k junk/anonymous sessions.
- `--save 900 1` wrote a 226M dump.rdb every 15 min: rdb_saves 1824 in 19 days,
  last bgsave 26s. 1824 x 226M ~= 412GB, matching 434GB cumulative block writes.
  Rate ~= 21.7 GB/day written plus a 26s fork every 15 min.

Change applied 2027-01-02 ~09:37 UTC, no container restart, sessions preserved:
- Live: `CONFIG SET save ""` (verified CONFIG GET save empty, appendonly no, PING ok,
  DBSIZE unchanged ~339,982 and still growing, auth page 200, authelia healthy).
- Compose `/home/ubuntu/Workspace/authelia/docker-compose.yml`: `--save 900 1` -> `--save ""`
  (validated with `docker compose config -q`, output suppressed). Takes effect next restart;
  redis still loads the existing dump.rdb on startup, so one restart restores stale sessions.
- Tradeoff: after that, a redis/host restart logs everyone out (re-login + 2FA). Sessions are
  recreatable and LRU eviction already logs people out unpredictably today.
- Backups (root-only): `/root/firm-backups-20270102-workstreamC/` (compose, netdata.conf,
  dump.rdb.bak 600, sha256 prefix 213a0c956455861a verified equal). Delete dump backup once
  Rohan accepts the change; it contains live session data.
- Not in a firm-change repo: authelia compose is untracked (authelia-nginx repo is nginx/ only),
  so this note is the audit record. Rollback: restore compose backup + `CONFIG SET save "900 1"`.

Still open (needs Rohan): purge the ~340k junk sessions and/or shorten session lifetimes
(e.g. expiration 90d -> 7d, inactivity 30d -> 1d) and find the session-creation source
(auth-request ~12/min, auth portal hits ~11/min in nginx logs; creation implied ~47/min
averaged over 19 days incl. evictions). A purge frees ~237MB dataset / ~266MiB container RAM
but logs everyone out unless tracked authenticated sessions are preserved. Also rotate the
redis password: it is plaintext in compose and the container command line (value not recorded here).

## 2. Netdata: TUNED

Before: 3,398 charts (apps.plugin 1,930, cgroups 755, proc 391, go.d 131, dem 75),
mem 228MiB/384MiB cap, cpus 0.5, CPU 4.19% of one core over 20s (cgroup usage_usec delta),
image 1.46GB, cache volume 554MB, dbengine cap 512MB, update every 2s, ML already off.
go.d/dem/scripts.d/otel/netflow/statsd/network-viewer produced only self-charts
(go.d also smbios_memory, irrelevant on OCI VM). Alerts: 332 normal, custom_cpu template
(10m avg, warn 95/crit 98) plus stock alarms; SEND_CUSTOM to it-admin-agent via alert-ingest
(homelab-alert-ingest, Uptime Kuma + Netdata -> Paperclip). Health mount shadows stock health.d
only for custom_cpu; stock alarms load from the image conf.d.

Change in `/home/ubuntu/Workspace/browser/netdata/netdata.conf` (netdata/ is gitignored in
browser-infra because it holds msmtprc, so not committed there; backup in the root-only dir above):
- update every 2 -> 5; [plugin:apps] update every 10s; page cache 32 -> 16 MB.
- [plugins] disabled: go.d, dem, scripts.d, otel, netflow, statsd, charts.d, python.d,
  debugfs, network-viewer. Kept proc, cgroups (docker), apps, diskspace, tc, systemd-journal/units.
- Restarted netdata container only (`docker restart netdata`); no other browser-compose
  containers recreated.

After: healthy, API 200, metrics host 302 (auth redirect, expected), charts 2,588 (-810),
mem ~125MiB (-103MiB, partly restart cache warmup), CPU 1.73% of one core over 20s (-59%).
Alarms normal 225 and ramping after restart (was 332; disabled-plugin and per-interface
alarms account for the gap, no warning/critical). Rollback: restore netdata.conf.bak + restart netdata.
Moving Netdata parent to micro-2 does not help: a1 still needs the agent/collectors, and
micro-2 has only ~375MiB avail. External monitoring (UptimeRobot/Healthchecks) already covers
outside-in checks; Netdata stays for host/container detail.

## 3. agy-openai-bridge: assessed, NOT moved

- Port 4100 on tailscale IP, python bridge RSS ~12MB idle, cgroup MemoryCurrent ~300MB is
  mostly page cache of the 339M agy binary; MemoryPeak 841MB during runs. No agy child idle.
- Caller: ai-gateway on micro-1 (AGY_BRIDGE_API_KEY env, google-agy provider, firm/agy tier).
  Gateway logs 7d show no agy mentions; bridge journal empty 7d. Health endpoint 200,
  /v1/models 401 without key (expected).
- Auth state: /home/ubuntu/.gemini/antigravity-cli (oauth token), .gemini total 282M.
  Moving to micro-1 means copying OAuth credential to another host (Rohan decision),
  339M binary (disk fine, 41G free), and agy run RSS ~131MB+peak against micro-1 avail
  392MiB where the critical ai-gateway lives. Idle saving on a1 is ~12MB real RSS. Not worth it.
  Optional cap: MemoryHigh/Max on the unit to bound runaway runs.

## 4. OpenCode / Paperclip / ff-rohan: cannot move to micros

- paperclip container 1.20GiB, cpus 0.50 cap, no mem limit; MainThread RSS 842MB,
  embedded postgres ~11 backends ~170MB RSS each (shared memory counted per process).
- opencode-paperclip-serve cgroup ~969MB (peak 1.94G), actively spawning firm-docs-mcp
  children every ~30 min for Paperclip agents. opencode.service cgroup ~995MB (peak 2.15G),
  NOT idle: colab-mcp children spawned 14-17 min before check, live connection from
  authelia-nginx (opencode-host UI). Do not stop either without Rohan saying the UI/agents are done.
- Math: paperclip 1.20GiB + opencode-paperclip ~0.95GiB alone = ~2.15GiB vs micro total
  951MiB. Impossible on micros, before postgres/agent workspaces. External free tiers
  (idle-pause, no persistent disk/agent runtime) do not fit Paperclip either.
- ff-rohan 1.48GiB/5GiB limit, cpus 1.75: firefox ~840MB across processes plus in-workspace
  opencode x3 ~495MB, agy 131MB, freebuff 107MB. CPU cap 1.75 -> 1.0 and mem limit 5GiB -> 3GiB
  are Rohan decisions (browser-gateway managed, restart=no); expect slower agent runs in-workspace.
- Caps already present: opencode MemoryHigh 2G/Max 3G, opencode-paperclip High 1.5G/Max 2.5G,
  paperclip cpus 0.5. Adding paperclip mem_limit ~2GiB is a possible guardrail (OOM risk if
  agents spike; test with Rohan). Real breathing space comes from session purge (above),
  fewer concurrent Paperclip agents, or a bigger/second a1-class host, not micros.

## 5. External free: what can leave a1

Already offloaded pattern: offer/firm-site/status (Cloudflare Pages), UptimeRobot, Healthchecks,
Brevo alert mail, B2 restic backups, Sentry, GHCR images. Candidates left: static/docs pages,
uptime-kuma (other workstream), netdata dashboard history (no free equivalent with host detail).
Cannot leave: Authelia/LLDAP identity + redis sessions, mailserver, ff workspaces/Selkies,
Paperclip + OpenCode daemons, browser-gateway. Free-tier caveats: idle pausing, no card,
domain rohan.run.place is a free DNSExit name expiring 2027-10-25 (migration register applies).
