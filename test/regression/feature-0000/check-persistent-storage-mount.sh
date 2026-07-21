#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

require_command findmnt || finish
load_private_storage_config || finish

LIVE_SOURCE="$(findmnt -rn -o SOURCE --mountpoint "$STORAGE_MOUNT")"
LIVE_UUID="$(findmnt -rn -o UUID --mountpoint "$STORAGE_MOUNT")"

FSTAB_SOURCE="$(
    findmnt --fstab --evaluate -rn -o SOURCE --target "$STORAGE_MOUNT"
)"
FSTAB_UUID="$(
    findmnt --fstab --evaluate -rn -o UUID --target "$STORAGE_MOUNT"
)"
FSTAB_FSTYPE="$(
    findmnt --fstab --evaluate -rn -o FSTYPE --target "$STORAGE_MOUNT"
)"
FSTAB_OPTIONS="$(
    findmnt --fstab --evaluate -rn -o OPTIONS --target "$STORAGE_MOUNT"
)"

if findmnt --verify --target "$STORAGE_MOUNT" >/dev/null 2>&1; then
    pass 'persistent mount configuration passes findmnt verification'
else
    fail 'persistent mount configuration fails findmnt verification'
fi

if [[ -n "$FSTAB_SOURCE" ]]; then
    pass 'persistent mount configuration contains the configured target'
else
    fail 'persistent mount configuration does not contain the configured target'
fi

if [[ "$FSTAB_FSTYPE" == 'ext4' ]]; then
    pass 'persistent filesystem type is ext4'
else
    fail 'persistent filesystem type is not ext4'
fi

case ",$FSTAB_OPTIONS," in
    *,ro,*) fail 'persistent mount configuration explicitly requests read-only' ;;
    *) pass 'persistent mount configuration does not request read-only' ;;
esac

if [[ -n "$LIVE_UUID" && "$LIVE_UUID" == "$FSTAB_UUID" ]]; then
    pass 'live and persistent filesystem UUIDs match'
else
    fail 'live and persistent filesystem UUIDs do not match'
fi

LIVE_CANONICAL="$(readlink -f -- "$LIVE_SOURCE" 2>/dev/null || true)"
FSTAB_CANONICAL="$(readlink -f -- "$FSTAB_SOURCE" 2>/dev/null || true)"

if [[ -n "$LIVE_CANONICAL" && "$LIVE_CANONICAL" == "$FSTAB_CANONICAL" ]]; then
    pass 'live and persistent mount sources resolve to the same device'
else
    fail 'live and persistent mount sources do not resolve to the same device'
fi

finish

