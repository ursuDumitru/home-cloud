#!/usr/bin/env bash

# Stop on command failures, unset variables, and failed commands inside pipelines.
# Setup must fail closed because continuing with partial configuration could leave
# the service account or storage directory in an unsafe state.
set -euo pipefail

# Resolve the repository root from this script's `scripts/` directory so setup
# works regardless of the caller's current working directory.
REPOSITORY_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
PRIVATE_ENV_FILE="$REPOSITORY_ROOT/.env"

# Color is presentation-only. NO_COLOR and non-interactive terminals keep output
# plain so logs and automated runs remain readable.
GREEN=''
RED=''
RESET=''

if [[ -z "${NO_COLOR:-}" && "${TERM:-}" != 'dumb' && ( -t 1 || -t 2 ) ]]; then
    GREEN=$'\033[32m'
    RED=$'\033[31m'
    RESET=$'\033[0m'
fi

# Print a successful setup check, using color when the terminal supports it.
pass() {
    printf '%s[PASS]%s %s\n' "$GREEN" "$RESET" "$1"
}

# Print a fatal setup error and stop before performing further host changes.
die() {
    printf '%s[FAIL]%s %s\n' "$RED" "$RESET" "$1" >&2
    exit 1
}

# Ensure a host command required by the setup workflow is installed.
require_command() {
    command -v "$1" >/dev/null 2>&1 || die "required command is missing: $1"
}

# Account creation and ownership changes require root. The private configuration
# must also exist before setup can decide which host resources are in scope.
[[ "$EUID" -eq 0 ]] || \
    die 'run this setup with: sudo bash scripts/setup-host.sh'
[[ -r "$PRIVATE_ENV_FILE" ]] || die 'private root .env file is missing or unreadable'

# Disable shell tracing before loading private values so they cannot be printed.
# Copy only the variables used below into short local names.
set +x
# shellcheck disable=SC1090
source "$PRIVATE_ENV_FILE"

STORAGE_MOUNT="${HOME_CLOUD_STORAGE_MOUNT:-}"
MEDIA_ROOT="${HOME_CLOUD_MEDIA_ROOT:-}"
SERVICE_USER="${HOME_CLOUD_SERVICE_USER:-}"
SERVICE_GROUP="${HOME_CLOUD_SERVICE_GROUP:-}"

# Reject incomplete configuration before making any system or filesystem change.
[[ -n "$STORAGE_MOUNT" ]] || die 'HOME_CLOUD_STORAGE_MOUNT is not configured'
[[ -n "$MEDIA_ROOT" ]] || die 'HOME_CLOUD_MEDIA_ROOT is not configured'
[[ -n "$SERVICE_USER" ]] || die 'HOME_CLOUD_SERVICE_USER is not configured'
[[ -n "$SERVICE_GROUP" ]] || die 'HOME_CLOUD_SERVICE_GROUP is not configured'

# Validate account names before passing them to privileged account-management
# commands. The application must use its own non-root identity, separate from the
# human account used for SSH administration.
ACCOUNT_PATTERN='^[a-z_][a-z0-9_-]*[$]?$'
[[ "$SERVICE_USER" =~ $ACCOUNT_PATTERN ]] || die 'service user name is invalid'
[[ "$SERVICE_GROUP" =~ $ACCOUNT_PATTERN ]] || die 'service group name is invalid'
[[ "$SERVICE_USER" != 'root' ]] || die 'the service must not run as root'
[[ "$SERVICE_USER" != "${HOME_CLOUD_SSH_USER:-}" ]] || \
    die 'the service user must be separate from the SSH user'

# Check every external command up front. This avoids stopping halfway through
# setup after an account or directory has already been created.
for command_name in \
    bash chmod chown cmp cut dirname findmnt getent groupadd id mkdir realpath \
    rm runuser stat sync touch useradd
do
    require_command "$command_name"
done

[[ -d "$STORAGE_MOUNT" ]] || die 'configured storage mount directory does not exist'

# Inspect the live mount rather than trusting configuration alone. Media setup is
# allowed only on the expected writable ext4 block-device filesystem.
LIVE_SOURCE="$(findmnt -rn -o SOURCE --mountpoint "$STORAGE_MOUNT")"
LIVE_FSTYPE="$(findmnt -rn -o FSTYPE --mountpoint "$STORAGE_MOUNT")"
LIVE_OPTIONS="$(findmnt -rn -o OPTIONS --mountpoint "$STORAGE_MOUNT")"

[[ -n "$LIVE_SOURCE" ]] || die 'configured storage directory is not an active mount point'
[[ -b "$LIVE_SOURCE" ]] || die 'live storage source is not a block device'
[[ "$LIVE_FSTYPE" == 'ext4' ]] || die 'live storage filesystem is not ext4'

case ",$LIVE_OPTIONS," in
    *,rw,*) ;;
    *) die 'live storage filesystem is not mounted read/write' ;;
esac

# Canonicalize paths to remove `..`, duplicate separators, and symlink ambiguity.
# The media root must remain strictly below the dedicated storage mount. Requiring
# its parent to exist prevents this script from creating an unexpected directory
# hierarchy due to a typo in .env.
NORMALIZED_MOUNT="$(realpath -e -- "$STORAGE_MOUNT")"
NORMALIZED_MEDIA="$(realpath -m -- "$MEDIA_ROOT")"

[[ "$NORMALIZED_MOUNT" != '/' ]] || die 'storage mount must not be the root filesystem'
[[ "$NORMALIZED_MEDIA" == "$NORMALIZED_MOUNT/"* ]] || \
    die 'media root must be a dedicated path below the storage mount'
[[ ! -L "$MEDIA_ROOT" ]] || die 'media root must not be a symbolic link'
[[ -d "$(dirname -- "$NORMALIZED_MEDIA")" ]] || \
    die 'media-root parent is missing; setup will not create extra directories'

# Capture the mount root's owner, group, and mode. The value is compared later to
# prove setup changed only the application directory, never the whole SSD mount.
MOUNT_STATE_BEFORE="$(stat -c '%u:%g:%a' -- "$NORMALIZED_MOUNT")"

# Reuse the configured group when it already exists; otherwise create it in the
# system-account namespace rather than as a normal human-user group.
if getent group "$SERVICE_GROUP" >/dev/null; then
    pass 'dedicated service group already exists'
else
    groupadd --system "$SERVICE_GROUP"
    pass 'dedicated system service group created'
fi

# Create a system user only when absent. Its primary group is dedicated to Home
# Cloud, its home is deliberately nonexistent, and nologin prevents interactive
# SSH or console sessions. Re-running setup therefore remains idempotent.
if getent passwd "$SERVICE_USER" >/dev/null; then
    pass 'dedicated service user already exists'
else
    useradd \
        --system \
        --gid "$SERVICE_GROUP" \
        --home-dir /nonexistent \
        --shell /usr/sbin/nologin \
        --no-create-home \
        "$SERVICE_USER"
    pass 'dedicated non-login system service user created'
fi

# An existing account is accepted only if its security-relevant properties match
# the intended service identity. Setup does not silently rewrite another account.
[[ "$(id -gn "$SERVICE_USER")" == "$SERVICE_GROUP" ]] || \
    die 'existing service user has the wrong primary group'

SERVICE_SHELL="$(getent passwd "$SERVICE_USER" | cut -d: -f7)"
case "$SERVICE_SHELL" in
    /usr/sbin/nologin|/sbin/nologin) ;;
    *) die 'existing service user does not use a non-login shell' ;;
esac

# Refuse to replace a file, device, or other filesystem object with a directory.
if [[ -e "$NORMALIZED_MEDIA" && ! -d "$NORMALIZED_MEDIA" ]]; then
    die 'configured media root exists but is not a directory'
fi

# Create exactly the configured media root when needed. Its parent was required
# to exist above, so mkdir cannot create additional storage paths implicitly.
if [[ ! -d "$NORMALIZED_MEDIA" ]]; then
    mkdir -- "$NORMALIZED_MEDIA"
    pass 'dedicated media directory created'
else
    pass 'dedicated media directory already exists'
fi

# Give the service full access to its own directory, allow its group to read and
# traverse it, and deny access to all other users. These commands are intentionally
# non-recursive so existing media contents are never broadly rewritten.
chown --no-dereference "$SERVICE_USER:$SERVICE_GROUP" "$NORMALIZED_MEDIA"
chmod 0750 "$NORMALIZED_MEDIA"
pass 'least-privilege media-directory ownership and mode applied'

# Read the effective metadata back from disk instead of assuming chown/chmod did
# what was requested. Also compare the mount root with the pre-change snapshot.
[[ "$(stat -c '%U' -- "$NORMALIZED_MEDIA")" == "$SERVICE_USER" ]] || \
    die 'media directory owner verification failed'
[[ "$(stat -c '%G' -- "$NORMALIZED_MEDIA")" == "$SERVICE_GROUP" ]] || \
    die 'media directory group verification failed'
[[ "$(stat -c '%a' -- "$NORMALIZED_MEDIA")" == '750' ]] || \
    die 'media directory mode verification failed'
[[ "$(stat -c '%u:%g:%a' -- "$NORMALIZED_MOUNT")" == "$MOUNT_STATE_BEFORE" ]] || \
    die 'storage mount-root ownership or mode changed unexpectedly'
pass 'storage mount-root ownership and mode were left unchanged'

# Confirm the filesystem reports usable capacity before creating test data.
AVAILABLE_BEFORE="$(findmnt -brn -o AVAIL --mountpoint "$NORMALIZED_MOUNT")"
[[ "$AVAILABLE_BEFORE" =~ ^[0-9]+$ && "$AVAILABLE_BEFORE" -gt 0 ]] || \
    die 'storage filesystem does not report available capacity'

# Use process-specific probe names so concurrent or interrupted runs do not
# collide with ordinary files or with each other.
MEDIA_PROBE="$NORMALIZED_MEDIA/.home-cloud-permission-test.$$"
MOUNT_PROBE="$NORMALIZED_MOUNT/.home-cloud-root-permission-test.$$"

# Remove temporary permission probes even when a later setup check fails.
cleanup() {
    rm -f -- "$MEDIA_PROBE" "$MOUNT_PROBE"
}
trap cleanup EXIT

# Execute the complete temporary-file lifecycle as the service user rather than
# root. This proves the permissions work for the identity the backend will use:
# create, flush to storage, read, compare exact contents, and remove.
if runuser -u "$SERVICE_USER" -- bash -c '
    set -euo pipefail
    expected="home-cloud permission test"
    printf "%s\n" "$expected" > "$1"
    sync -f "$1"
    actual="$(<"$1")"
    [[ "$actual" == "$expected" ]]
    cmp -s -- "$1" <(printf "%s\n" "$expected")
    rm -- "$1"
' _ "$MEDIA_PROBE"; then
    pass 'service user can create, sync, read, compare, and remove media files'
else
    die 'service user failed the media-directory access proof'
fi

# Attempt a real mount-root write as the service user and require it to fail. If
# permissions are unexpectedly broad, the EXIT trap removes the probe immediately.
if runuser -u "$SERVICE_USER" -- touch "$MOUNT_PROBE" 2>/dev/null; then
    die 'service user can write directly to the storage mount root'
else
    pass 'service user cannot write directly to the storage mount root'
fi

# Finish by confirming the storage filesystem still reports available capacity.
# Exact free bytes may vary because filesystem metadata and other processes can
# change while setup runs, so the invariant is positive reported capacity.
AVAILABLE_AFTER="$(findmnt -brn -o AVAIL --mountpoint "$NORMALIZED_MOUNT")"
[[ "$AVAILABLE_AFTER" =~ ^[0-9]+$ && "$AVAILABLE_AFTER" -gt 0 ]] || \
    die 'storage filesystem does not report capacity after the access proof'

pass 'Home Cloud host setup completed successfully'
