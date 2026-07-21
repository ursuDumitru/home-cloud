# Home Cloud

Home Cloud is a learning-oriented, self-hosted application for backing up original
photos and videos from iOS and Android phones to a private server.

The project is currently in the architecture and requirements phase. It is not
yet suitable as the only copy of important media.

## Current direction

- Rust modular-monolith backend
- Flutter mobile client
- PostgreSQL metadata
- Replaceable media-storage adapter
- LAN-first deployment with no router port forwarding
- Independent server copies: deleting phone media does not delete backed-up media

See the [documentation index](docs/README.md),
[architecture overview](docs/architecture/overview.md),
[repository layout](docs/architecture/repository-layout.md), and
[incremental TODO](docs/architecture/todo.md).

## Local configuration and privacy

Personal infrastructure values must not be committed. Copy the public template
and populate the ignored local file:

```bash
cp docs/config/.env.example .env

# To set the env
source .env
```

Local-only values include:

- Hostname and SSH alias
- LAN and router addresses
- Wi-Fi MAC address
- Operating-system username
- SSD, NAS, and backup paths
- Database credentials
- Authentication secrets and private keys

`.env` and its environment-specific variants are ignored by Git. Only sanitized
templates such as [`docs/config/.env.example`](docs/config/.env.example) should be
committed. Before making the repository public, inspect both the current files and
the complete Git history because `.gitignore` cannot remove information from
earlier commits.

Active host setup and hardening work is tracked in
[Feature 0000: Host readiness and private configuration](docs/features/0000-host-readiness-and-private-configuration.md).

## Security boundary

The initial service is intended for a trusted home network. Do not expose SSH or
application ports directly through router port forwarding. Remote access, if
added later, requires a separate threat-model and VPN decision.
