# ADR 0004: Dedicated service identity and media permissions

- Status: Accepted
- Date: 2026-07-21

## Context

The backend needs permission to store media without running as the SSH user or
owning the entire storage filesystem. Its operating-system permissions must be
limited to the dedicated Home Cloud media directory.

## Decision

Create a dedicated non-login system user and group using the configured
`HOME_CLOUD_SERVICE_USER` and `HOME_CLOUD_SERVICE_GROUP` values. When the backend
is deployed as a systemd service, systemd will start it with the corresponding
`User=` and `Group=` settings; the Rust application does not switch users itself.

Create only `HOME_CLOUD_MEDIA_ROOT` with the service user and group as its owner
and group and mode `0750`:

- the service user has read, write, and directory-traversal access;
- members of the service group have read and directory-traversal access, but not
  write access;
- all other ordinary users have no access;
- root retains administrative access.

Do not change ownership or permissions of the storage mount root. Do not add the
human SSH user to the service group merely for convenience; administrative
maintenance should use explicit privileged commands.

## Consequences

- A compromised backend is restricted to the application media directory by
  normal filesystem permissions.
- Backend processes started manually as the SSH user will not have normal media
  access; deployment and service-level tests must run them as the service user.
- A future storage adapter may use different credentials or permissions, but the
  backend should still receive access through its runtime service identity rather
  than personal user credentials.
