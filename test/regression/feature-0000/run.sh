#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
FAILED=0

# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

for CHECK in \
    "$SCRIPT_DIR/check-live-storage-mount.sh" \
    "$SCRIPT_DIR/check-lan-intf-and-subnet.sh" \
    "$SCRIPT_DIR/check-persistent-storage-mount.sh" \
    "$SCRIPT_DIR/check-application-storage-permissions.sh"
do
    printf '\nRunning %s\n' "$(basename -- "$CHECK")"

    if bash "$CHECK"; then
        print_success 'Completed successfully'
    else
        print_failure 'Check failed'
        FAILED=$((FAILED + 1))
    fi
done

if ((FAILED == 0)); then
    printf '\n'
    print_success 'Feature 0000 regression checks passed'
    exit 0
fi

printf '\n' >&2
print_failure "Feature 0000 regression checks failed: $FAILED script(s)"
exit 1
