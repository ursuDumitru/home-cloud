#!/usr/bin/env bash

set -uo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPOSITORY_ROOT="$(cd -- "$SCRIPT_DIR/../../.." && pwd)"

# shellcheck source=../lib.sh
source "$SCRIPT_DIR/../lib.sh"

TEST_HOST='127.0.0.1'
TEST_PORT='18080'
TEST_URL="http://${TEST_HOST}:${TEST_PORT}"
BINARY="$REPOSITORY_ROOT/target/debug/home-cloud-api"

LOG_FILE=''
RESPONSE_FILE=''
HEADER_FILE=''
CHILD_PID=''

pass() {
    print_success "[PASS] $1"
}

fail() {
    print_failure "[FAIL] $1"
}

# Stops only the API process started by this script and removes every temporary
# artifact. The EXIT trap applies this cleanup on success, failure, or a signal.
cleanup() {
    local exit_status=$?

    if [[ -n "$CHILD_PID" ]]; then
        if kill -0 "$CHILD_PID" 2>/dev/null; then
            kill -TERM "$CHILD_PID" 2>/dev/null || true
        fi
        wait "$CHILD_PID" 2>/dev/null || true
    fi

    [[ -z "$LOG_FILE" ]] || rm -f -- "$LOG_FILE"
    [[ -z "$RESPONSE_FILE" ]] || rm -f -- "$RESPONSE_FILE"
    [[ -z "$HEADER_FILE" ]] || rm -f -- "$HEADER_FILE"

    return "$exit_status"
}

trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

require_command() {
    if command -v "$1" >/dev/null 2>&1; then
        pass "required command is available: $1"
    else
        fail "required command is missing: $1"
        return 1
    fi
}

run_cargo_check() {
    local description="$1"
    shift

    printf '\nRunning %s\n' "$description"
    if "$@"; then
        pass "$description"
    else
        fail "$description"
        return 1
    fi
}

# A successful TCP connection means another process already owns the fixed test
# endpoint. The regression must not kill it or silently choose another address.
test_port_is_occupied() {
    (exec 9<>"/dev/tcp/${TEST_HOST}/${TEST_PORT}") 2>/dev/null
}

cd -- "$REPOSITORY_ROOT" || {
    fail 'repository root is unavailable'
    exit 1
}

require_command cargo || exit 1
require_command curl || exit 1

run_cargo_check 'cargo formatting check' \
    cargo fmt --all -- --check || exit 1
run_cargo_check 'Cargo Clippy check' \
    cargo clippy --workspace --all-targets --all-features -- -D warnings || exit 1
run_cargo_check 'Cargo workspace tests' \
    cargo test --workspace || exit 1

printf '\nRunning API process check\n'

if test_port_is_occupied; then
    fail 'fixed loopback test port 18080 is already occupied; stop its owner and retry'
    exit 1
fi
pass 'fixed loopback test port is available'

if cargo build -p home-cloud-api; then
    pass 'home-cloud-api binary built successfully'
else
    fail 'home-cloud-api binary build failed'
    exit 1
fi

LOG_FILE="$(mktemp)" || {
    fail 'could not create the temporary log file'
    exit 1
}
RESPONSE_FILE="$(mktemp)" || {
    fail 'could not create the temporary response file'
    exit 1
}
HEADER_FILE="$(mktemp)" || {
    fail 'could not create the temporary header file'
    exit 1
}

# Exported values take precedence over any local .env values. They keep this
# process-level check isolated on loopback and enable only the expected logs.
export HOME_CLOUD_API_BIND_ADDRESS="${TEST_HOST}:${TEST_PORT}"
export HOME_CLOUD_LOG_FILTER='home_cloud_api=info,tower_http=info'

"$BINARY" >"$LOG_FILE" 2>&1 &
CHILD_PID=$!

HTTP_STATUS=''
READY=0
for ((attempt = 1; attempt <= 40; attempt++)); do
    if ! kill -0 "$CHILD_PID" 2>/dev/null; then
        fail 'home-cloud-api exited before becoming ready'
        exit 1
    fi

    if HTTP_STATUS="$(curl \
        --silent \
        --output "$RESPONSE_FILE" \
        --dump-header "$HEADER_FILE" \
        --write-out '%{http_code}' \
        --max-time 1 \
        "$TEST_URL/health/live" 2>/dev/null)" \
        && [[ "$HTTP_STATUS" == '200' ]]; then
        READY=1
        break
    fi

    sleep 0.1
done

if ((READY == 0)); then
    fail 'home-cloud-api did not answer within the bounded startup period'
    exit 1
fi
pass 'GET /health/live returned status 200'

if grep -Eiq '^content-type:[[:space:]]*application/json([[:space:]]*;|[[:space:]]*$)' \
    "$HEADER_FILE"; then
    pass 'GET /health/live returned a JSON content type'
else
    fail 'GET /health/live returned an unexpected content type'
    exit 1
fi

if [[ "$(<"$RESPONSE_FILE")" == '{"status":"alive"}' ]]; then
    pass 'GET /health/live returned the expected JSON value'
else
    fail 'GET /health/live returned an unexpected response value'
    exit 1
fi

HTTP_STATUS="$(curl \
    --silent \
    --output /dev/null \
    --write-out '%{http_code}' \
    --max-time 1 \
    --request POST \
    "$TEST_URL/health/live" 2>/dev/null)" || {
    fail 'POST /health/live request failed'
    exit 1
}

if [[ "$HTTP_STATUS" == '405' ]]; then
    pass 'POST /health/live returned status 405'
else
    fail 'POST /health/live returned an unexpected status'
    exit 1
fi

if ! kill -TERM "$CHILD_PID" 2>/dev/null; then
    fail 'could not send SIGTERM to home-cloud-api'
    exit 1
fi

wait "$CHILD_PID"
CHILD_STATUS=$?
CHILD_PID=''

if ((CHILD_STATUS == 0)); then
    pass 'home-cloud-api exited successfully after SIGTERM'
else
    fail 'home-cloud-api exited nonzero after SIGTERM'
    exit 1
fi

for EVENT in api_starting api_started shutdown_requested api_stopped; do
    if grep -Fq "\"event\":\"$EVENT\"" "$LOG_FILE"; then
        pass "structured log contains the $EVENT event"
    else
        fail "structured log is missing the $EVENT event"
        exit 1
    fi
done

if grep -Fq '"signal":"SIGTERM"' "$LOG_FILE"; then
    pass 'shutdown event identifies SIGTERM'
else
    fail 'shutdown event does not identify SIGTERM'
    exit 1
fi

printf '\n'
pass 'Feature 0001 regression checks passed'
