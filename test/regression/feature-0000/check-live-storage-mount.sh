#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

require_command findmnt || finish
load_private_storage_config || finish

if [[ -d "$STORAGE_MOUNT" ]]; then
    pass 'configured storage mount directory exists'
else
    fail 'configured storage mount directory does not exist'
    finish
fi

LIVE_SOURCE="$(findmnt -rn -o SOURCE --mountpoint "$STORAGE_MOUNT")"
LIVE_FSTYPE="$(findmnt -rn -o FSTYPE --mountpoint "$STORAGE_MOUNT")"
LIVE_OPTIONS="$(findmnt -rn -o OPTIONS --mountpoint "$STORAGE_MOUNT")"
LIVE_AVAILABLE="$(findmnt -brn -o AVAIL --mountpoint "$STORAGE_MOUNT")"

if [[ -n "$LIVE_SOURCE" ]]; then
    pass 'configured storage directory is an active mount point'
else
    fail 'configured storage directory is not an active mount point'
    finish
fi

if [[ -b "$LIVE_SOURCE" ]]; then
    pass 'live mount source is a block device'
else
    fail 'live mount source is not an available block device'
fi

if [[ "$LIVE_FSTYPE" == 'ext4' ]]; then
    pass 'live filesystem type is ext4'
else
    fail 'live filesystem type is not ext4'
fi

case ",$LIVE_OPTIONS," in
    *,rw,*) pass 'live filesystem is mounted read/write' ;;
    *) fail 'live filesystem is not mounted read/write' ;;
esac

case ",$LIVE_OPTIONS," in
    *,ro,*) fail 'live filesystem contains a read-only mount option' ;;
    *) pass 'live filesystem does not contain a read-only mount option' ;;
esac

if [[ "$LIVE_AVAILABLE" =~ ^[0-9]+$ ]] && ((LIVE_AVAILABLE > 0)); then
    pass 'live filesystem reports available capacity'
else
    fail 'live filesystem does not report available capacity'
fi

NORMALIZED_MOUNT="${STORAGE_MOUNT%/}"
NORMALIZED_MEDIA="${MEDIA_ROOT%/}"

if [[ "$NORMALIZED_MEDIA" == "$NORMALIZED_MOUNT" ]]; then
    fail 'media root must not be the storage mount root'
elif [[ "$NORMALIZED_MEDIA" == "$NORMALIZED_MOUNT/"* ]]; then
    pass 'media root is a dedicated path below the storage mount'
else
    fail 'media root is not located below the configured storage mount'
fi

finish

