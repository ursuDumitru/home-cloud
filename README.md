# Home Cloud

Home Cloud is a learning-oriented, self-hosted application for backing up original
photos and videos from iOS and Android phones to a private server.

The project is in early implementation. The runnable backend skeleton exists,
but photo and video backup behavior has not been implemented. Home Cloud is not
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

## Backend development

The repository root is a virtual Cargo workspace. It coordinates the Rust
packages but is not itself a Rust package; the current API binary package lives
under `backend/crates/home-cloud-api`.

After creating the ignored `.env` as described above, start the API from the
repository root:

```bash
cargo run -p home-cloud-api
```

The development configuration binds the API to loopback, so request its liveness
endpoint from another terminal on the server:

```bash
curl --fail --silent http://127.0.0.1:8080/health/live
```

The exact successful contract is:

- method and path: `GET /health/live`;
- status: `200 OK`;
- content type: `application/json`;
- response value: `{"status":"alive"}`.

Liveness means only that the API process can answer HTTP. It does not check or
imply PostgreSQL connectivity, media-storage access, worker availability, or
overall application readiness.

Press Ctrl+C in the API terminal for a normal graceful shutdown. Run the complete
Feature 0001 quality and process checks with:

```bash
bash test/regression/feature-0001/run.sh
```

## Security boundary

The initial service is intended for a trusted home network. Do not expose SSH or
application ports directly through router port forwarding. Remote access, if
added later, requires a separate threat-model and VPN decision.
