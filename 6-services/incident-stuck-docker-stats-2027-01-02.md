# Incident: stuck docker stats agent command overloaded a1 (2027-01-02)

## Summary
a1-agent load 19-23 on 2 vCPU, CPU ~99% (58% system), swap 6.0/6.0 GiB full,
disk 89%. Services stayed up; Paperclip/auth probes flaked under load.
Rohan approved killing the stuck tree 2027-01-02 01:13 IST; Muse executed as
the `muse` service account.

## Root cause
Paperclip agent bash PID 2324179 (3 days) ran `firm-mail send` with a mail body
containing backtick-quoted `docker stats`. Bash executed it as command
substitution: child PID 2324190 `docker stats` streams forever, bash buffered
the endless output: 1.25 GiB RSS, ~2.7 GiB swap. dockerd burned ~108-136% CPU
serving the stream. Siblings stuck 3-8 days: `docker events`, 5x
`docker logs paperclip` (no --follow, but never exited under load/queued
socket buffers), plus a stuck health-check bash.

## Action taken
Verified PIDs/cmdlines/parents first (opencode-pty daemon parent, not services),
then SIGTERM only: 2324190, 2324179, 2096684, 2109210, 2121766, 2133771,
1378029, 2079037, 2079031. No containers/services stopped.

## Result (verified)
- Swap freed immediately: 6.0 GiB used -> 3.4 GiB.
- 2 min later: load 1-min 19.2 -> 2.94, CPU 57% idle, dockerd out of top.
- Paperclip health ok, container 7.4% CPU / 1.15 GiB; browser-gateway healthy.
- Public: auth 200, paperclip 302, myapps 302, offer 200.
- No failed systemd units; no stuck docker clients remain.

## Guardrail
`Infra/scripts/firm-stuck-docker-reaper.sh` + systemd timer
`firm-stuck-docker-reaper.timer` (every 15 min): reaps non-root
`docker stats|events|logs` clients older than 30 min (excludes --no-stream),
logs to journal. Agent guidance: always `docker stats --no-stream`,
`timeout 30 docker logs ...`, never put backticks/`$(...)` in mail bodies.

## Remaining
Disk 89% (inactive ff-* volumes, proot-apps) and zombie parents are separate
cleanup decisions for Rohan; not touched here.
