#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FAILED=0
EXECUTED=0

# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

shopt -s nullglob
FEATURE_SUITES=("$SCRIPT_DIR"/feature-*/run.sh)
shopt -u nullglob

if ((${#FEATURE_SUITES[@]} == 0)); then
    print_failure 'No feature regression suites were found'
    exit 1
fi

for SUITE in "${FEATURE_SUITES[@]}"; do
    FEATURE_NAME="$(basename -- "$(dirname -- "$SUITE")")"
    EXECUTED=$((EXECUTED + 1))

    printf '\nRunning regression suite: %s\n' "$FEATURE_NAME"

    if bash "$SUITE"; then
        print_success "Regression suite passed: $FEATURE_NAME"
    else
        print_failure "Regression suite failed: $FEATURE_NAME"
        FAILED=$((FAILED + 1))
    fi
done

if ((FAILED == 0)); then
    printf '\n'
    print_success "All regression suites passed: $EXECUTED feature(s) checked"
    exit 0
fi

printf '\n' >&2
print_failure "Regression failure: $FAILED of $EXECUTED feature suite(s) failed"
exit 1
