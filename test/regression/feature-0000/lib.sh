#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPOSITORY_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"
PRIVATE_ENV_FILE="$REPOSITORY_ROOT/.env"

# shellcheck source=../lib.sh
source "$SCRIPT_DIR/../lib.sh"

FAILURES=0

pass() {
    printf '%s[PASS]%s %s\n' \
        "$REGRESSION_GREEN" "$REGRESSION_RESET" "$1"
}

fail() {
    printf '%s[FAIL]%s %s\n' \
        "$REGRESSION_RED" "$REGRESSION_RESET" "$1" >&2
    FAILURES=$((FAILURES + 1))
}

require_command() {
    if command -v "$1" >/dev/null 2>&1; then
        pass "required command is available: $1"
    else
        fail "required command is missing: $1"
        return 1
    fi
}

load_private_storage_config() {
    if [[ ! -r "$PRIVATE_ENV_FILE" ]]; then
        fail 'private root .env file is missing or unreadable'
        return 1
    fi

    set +x
    # shellcheck disable=SC1090
    source "$PRIVATE_ENV_FILE"

    STORAGE_MOUNT="${HOME_CLOUD_STORAGE_MOUNT:-}"
    MEDIA_ROOT="${HOME_CLOUD_MEDIA_ROOT:-}"
    SERVICE_USER="${HOME_CLOUD_SERVICE_USER:-}"
    SERVICE_GROUP="${HOME_CLOUD_SERVICE_GROUP:-}"

    if [[ -z "$STORAGE_MOUNT" ]]; then
        fail 'HOME_CLOUD_STORAGE_MOUNT is not configured'
    else
        pass 'storage mount configuration is loaded'
    fi

    if [[ -z "$MEDIA_ROOT" ]]; then
        fail 'HOME_CLOUD_MEDIA_ROOT is not configured'
    else
        pass 'media root configuration is loaded'
    fi

    [[ -n "$STORAGE_MOUNT" && -n "$MEDIA_ROOT" ]]
}

finish() {
    if ((FAILURES == 0)); then
        pass 'all checks completed successfully'
        exit 0
    fi

    printf '%s[FAIL]%s %d check(s) failed\n' \
        "$REGRESSION_RED" "$REGRESSION_RESET" "$FAILURES" >&2
    exit 1
}
