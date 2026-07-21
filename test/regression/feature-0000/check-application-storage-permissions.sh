#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

require_command getent || finish
require_command id || finish
require_command realpath || finish
require_command stat || finish
load_private_storage_config || finish

if [[ -z "$SERVICE_USER" ]]; then
    fail 'HOME_CLOUD_SERVICE_USER is not configured'
else
    pass 'service user configuration is loaded'
fi

if [[ -z "$SERVICE_GROUP" ]]; then
    fail 'HOME_CLOUD_SERVICE_GROUP is not configured'
else
    pass 'service group configuration is loaded'
fi

[[ -n "$SERVICE_USER" && -n "$SERVICE_GROUP" ]] || finish

if getent group "$SERVICE_GROUP" >/dev/null; then
    pass 'dedicated service group exists'
else
    fail 'dedicated service group does not exist'
fi

if getent passwd "$SERVICE_USER" >/dev/null; then
    pass 'dedicated service user exists'
else
    fail 'dedicated service user does not exist'
    finish
fi

if [[ "$(id -gn "$SERVICE_USER")" == "$SERVICE_GROUP" ]]; then
    pass 'service user has the configured primary group'
else
    fail 'service user has an unexpected primary group'
fi

SERVICE_SHELL="$(getent passwd "$SERVICE_USER" | cut -d: -f7)"
case "$SERVICE_SHELL" in
    /usr/sbin/nologin|/sbin/nologin)
        pass 'service user has a non-login shell'
        ;;
    *)
        fail 'service user does not have a non-login shell'
        ;;
esac

NORMALIZED_MOUNT="$(realpath -e -- "$STORAGE_MOUNT" 2>/dev/null)"
NORMALIZED_MEDIA="$(realpath -e -- "$MEDIA_ROOT" 2>/dev/null)"

if [[ -n "$NORMALIZED_MEDIA" && -d "$NORMALIZED_MEDIA" && ! -L "$MEDIA_ROOT" ]]; then
    pass 'dedicated media directory exists and is not a symbolic link'
else
    fail 'dedicated media directory is missing or unsafe'
    finish
fi

if [[ -n "$NORMALIZED_MOUNT" && "$NORMALIZED_MEDIA" == "$NORMALIZED_MOUNT/"* ]]; then
    pass 'media directory resolves below the storage mount'
else
    fail 'media directory does not resolve below the storage mount'
fi

if [[ "$(stat -c '%U' -- "$NORMALIZED_MEDIA")" == "$SERVICE_USER" ]]; then
    pass 'service user owns the media directory'
else
    fail 'service user does not own the media directory'
fi

if [[ "$(stat -c '%G' -- "$NORMALIZED_MEDIA")" == "$SERVICE_GROUP" ]]; then
    pass 'service group owns the media directory group'
else
    fail 'service group does not own the media directory group'
fi

if [[ "$(stat -c '%a' -- "$NORMALIZED_MEDIA")" == '750' ]]; then
    pass 'media directory mode is 0750'
else
    fail 'media directory mode is not 0750'
fi

if [[ "$(stat -c '%U' -- "$NORMALIZED_MOUNT")" != "$SERVICE_USER" ]]; then
    pass 'service user does not own the storage mount root'
else
    fail 'service user unexpectedly owns the storage mount root'
fi

finish
