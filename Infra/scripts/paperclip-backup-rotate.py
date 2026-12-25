#!/usr/bin/env python3
"""Standardise and prune Paperclip database backups.

Firm backup standard:
- Keep the newest completed .sql.gz for Paperclip's database backup health check.
- Convert older completed .sql.gz backups to zstd (.sql.zst) + adjacent
  .sha256 checksum files, verifying gzip and zstd integrity before removing
  the original .sql.gz.
- Retention: keep last 24 hourly, 7 daily and 4 weekly backups (across both
  .sql.gz and .sql.zst). Never touch an in-progress .sql dump or a backup
  modified in the last 60 seconds.
"""
import hashlib
import os
import re
import shlex
import subprocess
import sys
from datetime import datetime, timedelta, timezone

BACKUP_DIR = os.environ.get(
    "PAPERCLIP_BACKUP_DIR",
    "/home/ubuntu/Workspace/paperclip/data/.paperclip/instances/default/data/backups",
)
LOG = "/var/log/paperclip-backup-rotate.log"
KEEP_HOURLY, KEEP_DAILY, KEEP_WEEKLY = 24, 7, 4
MIN_AGE_SEC = 60

PAT = re.compile(r"^paperclip-(\d{8})-(\d{6})\.sql(?:\.gz|\.zst)$")
GZ_PAT = re.compile(r"^paperclip-(\d{8})-(\d{6})\.sql\.gz$")


def log(msg):
    os.makedirs("/var/log", exist_ok=True)
    try:
        if os.path.exists(LOG) and os.path.getsize(LOG) > 2 * 1024 * 1024:
            open(LOG, "w").close()
    except OSError:
        pass
    line = f"{datetime.now(timezone.utc).isoformat()} {msg}"
    print(line)
    try:
        with open(LOG, "a", encoding="utf-8") as f:
            f.write(line + "\n")
    except OSError:
        pass


def parse_ts(name):
    m = PAT.match(name)
    if not m:
        return None
    try:
        return datetime.strptime(m.group(1) + m.group(2), "%Y%m%d%H%M%S").replace(
            tzinfo=timezone.utc
        )
    except ValueError:
        return None


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def gzip_ok(path):
    r = subprocess.run(
        ["gzip", "-t", "--", path],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return r.returncode == 0


def session_alive_gz_gz(gz_path, now_ts):
    base = os.path.basename(gz_path)
    ts = parse_ts(base)
    if ts is None:
        return True
    sql_path = gz_path[:-3]  # strip .gz
    if os.path.exists(sql_path):
        return True
    try:
        age = now_ts - os.path.getmtime(gz_path)
    except OSError:
        return True
    return age < MIN_AGE_SEC


def convert_gz_to_zst(src):
    base = os.path.basename(src)
    dst = os.path.join(os.path.dirname(src), base[:-3] + ".zst")
    tmp = dst + f".tmp.{os.getpid()}"
    sha_tmp = dst + f".sha256.tmp.{os.getpid()}"
    try:
        if not gzip_ok(src):
            log(f"SKIP conversion (gzip test failed): {base}")
            return False
        st = os.stat(src)
        cmd = (
            "set -o pipefail; gzip -dc -- "
            + shlex.quote(src)
            + " | zstd -T0 -9 -q -f -o "
            + shlex.quote(tmp)
        )
        subprocess.run(["bash", "-c", cmd], check=True, stdout=subprocess.DEVNULL)
        r = subprocess.run(
            ["zstd", "-t", "-q", "--", tmp],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        if r.returncode != 0:
            raise RuntimeError("zstd integrity test failed")
        os.replace(tmp, dst)
        try:
            os.chmod(dst, st.st_mode & 0o7777)
            os.chown(dst, st.st_uid, st.st_gid)
        except OSError:
            pass
        digest = sha256_file(dst)
        with open(sha_tmp, "w", encoding="utf-8") as f:
            f.write(f"{digest}  {os.path.basename(dst)}\n")
        try:
            os.chmod(sha_tmp, st.st_mode & 0o7777)
            os.chown(sha_tmp, st.st_uid, st.st_gid)
        except OSError:
            pass
        os.replace(sha_tmp, dst + ".sha256")
        # Final read-back verification of generated sidecar before source removal.
        with open(dst + ".sha256", encoding="utf-8") as f:
            check = f.read().split()[0]
        if check != sha256_file(dst):
            raise RuntimeError("checksum self-check failed")
        os.remove(src)
        if os.path.exists(src + ".sha256"):
            os.remove(src + ".sha256")
        log(
            f"CONVERTED {base} -> {os.path.basename(dst)} "
            f"({st.st_size} -> {os.path.getsize(dst)} bytes) sha256={digest}"
        )
        return True
    except Exception as exc:
        log(f"ERROR converting {base}: {exc}")
        return False
    finally:
        for p in (tmp, sha_tmp):
            try:
                if os.path.exists(p):
                    os.remove(p)
            except OSError:
                pass


def main():
    dry = "--dry-run" in sys.argv
    if not os.path.isdir(BACKUP_DIR):
        log(f"backup dir missing: {BACKUP_DIR}")
        return 0

    now = datetime.now(timezone.utc)
    now_ts = now.timestamp()

    # Find the newest completed .sql.gz to retain for Paperclip health checks.
    gz_files = []
    for name in os.listdir(BACKUP_DIR):
        if not GZ_PAT.match(name):
            continue
        p = os.path.join(BACKUP_DIR, name)
        if not os.path.isfile(p):
            continue
        ts = parse_ts(name)
        if ts is None:
            continue
        gz_files.append((ts, name, p))
    gz_files.sort(reverse=True)

    protected_gz = None
    for ts, name, p in gz_files:
        if session_alive_gz_gz(p, now_ts):
            continue
        if gzip_ok(p):
            protected_gz = p
            break

    if protected_gz:
        log(f"Protecting latest .sql.gz for health check: {os.path.basename(protected_gz)}")

    # Convert completed older .sql.gz backups to zstd + sha256.
    for ts, name, p in gz_files:
        if p == protected_gz:
            continue
        if session_alive_gz_gz(p, now_ts):
            log(f"SKIP in-progress/recent backup: {name}")
            continue
        if dry:
            log(f"WOULD CONVERT {name}")
            continue
        convert_gz_to_zst(p)

    # Retention across standardised .sql.gz and .sql.zst archives.
    entries = []
    for name in os.listdir(BACKUP_DIR):
        ts = parse_ts(name)
        if ts is None:
            continue
        p = os.path.join(BACKUP_DIR, name)
        if os.path.isfile(p):
            entries.append((ts, name, p))
    entries.sort(reverse=True)  # newest first

    keep = set()
    for ts, name, p in entries[:KEEP_HOURLY]:
        keep.add(name)
    for i in range(KEEP_DAILY):
        day = (now - timedelta(days=i)).date()
        for ts, name, p in entries:
            if ts.date() == day:
                keep.add(name)
                break
    for i in range(KEEP_WEEKLY):
        week_start = (now - timedelta(days=7 * i)).date()
        week_start = week_start - timedelta(days=week_start.weekday())
        for ts, name, p in entries:
            w = ts.date() - timedelta(days=ts.date().weekday())
            if w == week_start:
                keep.add(name)
                break
    if protected_gz:
        keep.add(os.path.basename(protected_gz))

    removed = 0
    freed = 0
    for ts, name, p in entries:
        if name in keep:
            continue
        try:
            sz = os.path.getsize(p)
            if dry:
                log(f"WOULD DELETE {name} ({sz} bytes)")
            else:
                os.remove(p)
                for side in (p + ".sha256", p + ".sha256.tmp"):
                    if os.path.exists(side):
                        os.remove(side)
            removed += 1
            freed += sz
        except OSError as e:
            log(f"ERROR deleting {name}: {e}")

    # Best-effort cleanup of stale temp files from interrupted conversions.
    if not dry:
        for name in os.listdir(BACKUP_DIR):
            if ".tmp." in name and (name.endswith(".zst") or ".zst." in name or ".sha256.tmp" in name):
                p = os.path.join(BACKUP_DIR, name)
                try:
                    if os.path.isfile(p) and now_ts - os.path.getmtime(p) > 3600:
                        os.remove(p)
                        log(f"Removed stale temp file: {name}")
                except OSError:
                    pass

    msg = (
        f"{'DRY-RUN ' if dry else ''}kept={len(entries) - removed} "
        f"removed={removed} freed={freed / 1048576:.1f}MB total={len(entries)}"
    )
    log(msg)
    return 0


if __name__ == "__main__":
    sys.exit(main())
