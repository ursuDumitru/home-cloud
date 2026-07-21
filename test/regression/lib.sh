#!/usr/bin/env bash

set -uo pipefail

REGRESSION_GREEN=''
REGRESSION_RED=''
REGRESSION_RESET=''

if [[ -z "${NO_COLOR:-}" && "${TERM:-}" != 'dumb' && ( -t 1 || -t 2 ) ]]; then
    REGRESSION_GREEN=$'\033[32m'
    REGRESSION_RED=$'\033[31m'
    REGRESSION_RESET=$'\033[0m'
fi

print_success() {
    printf '%s%s%s\n' "$REGRESSION_GREEN" "$1" "$REGRESSION_RESET"
}

print_failure() {
    printf '%s%s%s\n' "$REGRESSION_RED" "$1" "$REGRESSION_RESET" >&2
}

