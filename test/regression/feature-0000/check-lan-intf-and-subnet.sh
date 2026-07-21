#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib.sh
source "$SCRIPT_DIR/lib.sh"

require_command ip || finish
require_command awk || finish

LAN_INTERFACE="$(
    ip route show default |
    awk 'NR == 1 { print $5; exit }'
)"

if [[ -n "$LAN_INTERFACE" ]]; then
    pass 'LAN interface detected'
else
    fail 'LAN interface was not detected'
    finish
fi

LAN_CIDR="$(
    ip -4 route show \
        dev "$LAN_INTERFACE" \
        proto kernel \
        scope link |
    awk 'NR == 1 { print $1; exit }'
)"

if [[ -n "$LAN_CIDR" ]]; then
    pass 'LAN subnet detected'
else
    fail 'LAN subnet was not detected'
fi

finish
