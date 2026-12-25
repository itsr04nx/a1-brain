#!/usr/bin/env bash
# /usr/local/bin/restore-user-workspace.sh
# Restore utility for Selkies / Firefox smart user workspace backups.
# Usage: sudo restore-user-workspace.sh <username> [path_to_archive.tar.zst] [target_volume_name]
# Verifies the adjacent .sha256 checksum before stopping the container or extracting.

set -euo pipefail

if [ "$#" -lt 1 ]; then
  echo "Usage: $0 <username> [path_to_archive.tar.zst] [target_volume_name]"
  exit 1
fi

USER_NAME="$1"
ARCHIVE_INPUT="${2:-/home/ubuntu/Backups/user-workspaces/${USER_NAME}_latest.tar.zst}"
TARGET_VOL="${3:-ff-${USER_NAME}-config}"
VOL_DATA="/var/lib/docker/volumes/${TARGET_VOL}/_data"

if [ ! -f "$ARCHIVE_INPUT" ]; then
  echo "ERROR: Backup archive not found: $ARCHIVE_INPUT"
  exit 1
fi
ARCHIVE=$(readlink -f "$ARCHIVE_INPUT")
SHA_FILE="${ARCHIVE}.sha256"

if [ ! -f "$SHA_FILE" ]; then
  echo "ERROR: Checksum sidecar not found: $SHA_FILE"
  exit 1
fi
echo "Verifying SHA-256 checksum for $ARCHIVE..."
( cd "$(dirname "$ARCHIVE")" && sha256sum -c "$(basename "$SHA_FILE")" )

if [ ! -d "$VOL_DATA" ]; then
  echo "ERROR: Target volume directory does not exist: $VOL_DATA"
  exit 1
fi

echo "=================================================="
echo "Restoring workspace for $USER_NAME"
echo "Source: $ARCHIVE"
echo "Target: $VOL_DATA"
echo "=================================================="

CONTAINER_RUNNING=0
TARGET_CONTAINER="${TARGET_VOL%-config}"
if docker ps --format '{{.Names}}' | grep -q "^${TARGET_CONTAINER}$"; then
  CONTAINER_RUNNING=1
  echo "Stopping container ${TARGET_CONTAINER} during restore..."
  docker stop -t 10 "${TARGET_CONTAINER}"
fi

echo "Extracting backup into $VOL_DATA..."
tar -I zstd -xf "$ARCHIVE" -C "$VOL_DATA"

echo "Ensuring correct ownership (UID 1000: GID 1000)..."
chown -R 1000:1000 "$VOL_DATA"

if [ "$CONTAINER_RUNNING" -eq 1 ]; then
  echo "Restarting container ${TARGET_CONTAINER}..."
  docker start "${TARGET_CONTAINER}"
fi

echo "SUCCESS: Workspace for $USER_NAME successfully restored from $ARCHIVE!"
