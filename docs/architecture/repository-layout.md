# Repository and source-code layout

- Status: Accepted
- Date: 2026-07-21

## Purpose

Home Cloud uses one repository for the Rust backend, Flutter phone application,
cross-process contracts, deployment definitions, documentation, and tests. This
is a monorepo organization decision, not a decision to put every concern in one
code module or one runtime process.

The layout must support the accepted modular-monolith design while keeping
source code separate from PostgreSQL data, uploaded media, secrets, logs, and
other host-specific state.

## Target repository tree

This is the target shape as features are implemented. A listed directory is not
created until a feature has real code or configuration to place in it.

```text
home-cloud/
├── Cargo.toml                         # Rust workspace; actual members only
├── Cargo.lock                         # Reproducible backend dependencies
├── backend/
│   └── crates/
│       ├── home-cloud-api/            # Axum adapter and API composition root
│       ├── home-cloud-worker/         # Background worker composition root
│       ├── home-cloud-core/           # Domain rules, use cases, and ports
│       ├── home-cloud-postgres/       # SQLx repositories, jobs, and migrations
│       ├── home-cloud-storage-local/  # Local-filesystem storage adapter
│       └── home-cloud-media-tools/    # Metadata and thumbnail tool adapter
├── mobile/
│   └── home_cloud/                    # Standard Flutter iOS/Android project
├── contracts/
│   └── openapi/                       # Versioned phone/API contract artifacts
├── deploy/
│   ├── systemd/                       # Service units when deployment is added
│   └── caddy/                         # LAN HTTPS configuration when selected
├── docs/                              # Architecture, requirements, features,
│                                      # diagrams, configuration, and learning
├── scripts/                           # Explicit host/developer operations
├── test/
│   └── regression/                    # Cross-component feature checks
├── .env                               # Ignored private local configuration
└── README.md
```

The tree shows planned names so new features have an agreed destination. It does
not require Feature 0001 to create empty crates for future behavior.

## Rust workspace and backend

The root `Cargo.toml` is the workspace manifest and lists only crates that exist.
Keeping it at the repository root gives backend formatting, linting, testing, and
dependency commands one entry point while allowing Flutter and documentation to
remain beside the backend.

### Binary crates and composition roots

`home-cloud-api` builds the HTTP API process. Its binary entry point constructs
configuration, logging, HTTP routes, use cases, and concrete adapters. Axum
request and response types stay in this crate and do not enter the core.

`home-cloud-worker` is added only when durable jobs exist. It constructs the same
core use cases with worker and media-processing adapters. A second binary is
still part of the modular monolith; it is not automatically a microservice.

### Core crate

`home-cloud-core` is added with the first business use case. It owns domain
rules, application use cases, and the port traits those use cases require. It
must not depend on Axum, SQLx, PostgreSQL, filesystem paths, Flutter, Caddy, or
external media commands.

Organize core code by business capability, for example:

```text
home-cloud-core/src/
├── users/
├── sessions/
├── devices/
├── assets/
├── uploads/
└── jobs/
```

Within a capability, split domain values, use cases, and ports only when the
feature needs that separation. Avoid global dumping grounds such as `models`,
`services`, `helpers`, or `utils`.

### Adapter crates

- `home-cloud-postgres` implements repository and durable-job ports with SQLx.
- `home-cloud-storage-local` implements the object-storage port with opaque keys
  rooted below the configured media directory.
- `home-cloud-media-tools` implements metadata and derived-media ports around
  tools such as FFmpeg.

An adapter may depend on `home-cloud-core` to implement its ports. Core never
depends on an adapter. Binary composition roots depend on both and select the
implementations.

```mermaid
flowchart LR
    API["home-cloud-api"] --> Core["home-cloud-core"]
    Worker["home-cloud-worker"] --> Core
    API --> Postgres["home-cloud-postgres"]
    API --> Local["home-cloud-storage-local"]
    Worker --> Postgres
    Worker --> Local
    Worker --> Tools["home-cloud-media-tools"]
    Postgres --> Core
    Local --> Core
    Tools --> Core
```

Arrows mean “may depend on.” Cyclic crate dependencies are forbidden. Direct
API-to-worker calls are also forbidden initially; durable PostgreSQL job records
form their coordination boundary.

## PostgreSQL code and data

PostgreSQL is not a source-code layer shared by every crate. SQL queries, SQLx
row types, connection management, and migrations belong to
`home-cloud-postgres`. Migrations live beside that adapter so schema changes and
the code that understands them are reviewed together.

Core types do not become SQL row types. The adapter explicitly maps between SQL
records and core values. No other crate queries application tables directly.

PostgreSQL runtime files, credentials, dumps containing user data, and test
volumes never belong in this repository. PostgreSQL stores metadata and durable
jobs, not original or derived media bytes.

## Flutter mobile application

There is no initial web frontend. The phone frontend is one standard Flutter
project under `mobile/home_cloud`, producing both iOS and Android applications:

```text
mobile/home_cloud/
├── lib/
│   ├── app/                    # Startup, navigation, and app-wide wiring
│   ├── core/                   # Small shared client infrastructure
│   └── features/               # Authentication, backup, library, and settings
├── test/                       # Dart unit and widget tests
├── integration_test/           # On-device application scenarios
├── android/                    # Flutter host plus small Kotlin integrations
└── ios/                        # Flutter host plus small Swift integrations
```

Mobile features depend on a versioned HTTPS contract, not Rust types or database
schemas. Swift and Kotlin code is limited to platform capabilities Flutter cannot
reliably provide, especially background transfer scheduling and completion.

## External contracts

`contracts/` is created when the first phone-facing API contract is implemented.
Checked-in OpenAPI artifacts describe versioned HTTP messages shared across the
real process boundary. Generated Rust or Dart files, if adopted, live with their
own consumer or in ignored build output rather than becoming domain models.

Private Rust traits are not placed in `contracts/`; they remain owned by the core
capability that consumes them.

## Deployment, configuration, and scripts

- `deploy/` contains declarative runtime definitions only after a deployment
  feature selects them. Deployment files wire built artifacts; they do not own
  business logic.
- `scripts/` contains explicit operational actions such as host setup. Scripts
  must be safe to rerun or clearly document when they are not.
- `docs/config/.env.example` lists public variable names with empty values.
- The ignored root `.env` contains local development values. A deployed service
  may later use a protected systemd environment file outside the repository.
- Each process validates only the configuration it needs.

## Test placement

- Rust unit tests live beside the code they exercise.
- Rust crate integration tests live in that crate's `tests/` directory.
- Shared adapter contract tests are introduced when a second implementation
  makes sharing real rather than speculative.
- Flutter unit, widget, and device integration tests stay in the Flutter project.
- `test/regression/feature-NNNN/run.sh` proves completed behavior across the real
  boundaries introduced by that feature.
- The root `test/regression/run.sh` remains the project-wide acceptance entry
  point and must not require application media to live inside the repository.

## Data that must remain outside the repository

The following are runtime or private data, not source code:

- original media, thumbnails, previews, staging uploads, and backups;
- PostgreSQL data directories and non-sanitized dumps;
- `.env`, credentials, tokens, keys, and host-specific addresses or paths;
- service logs, process identifiers, sockets, and temporary files;
- Rust and Flutter build output.

Code reaches media only through the storage port and an opaque storage key.
Neither clients nor core use cases receive absolute host filesystem paths.

## Growth rules

1. Start a feature before creating its new directory or crate.
2. Create the smallest module and interface required by that feature.
3. Keep dependencies pointing from process/adapters toward core, never from core
   toward infrastructure.
4. Use network messages only across real process or device boundaries; use Rust
   calls and traits inside the modular monolith.
5. Keep SQL, filesystem, HTTP, and platform-specific types at their adapters.
6. Do not place persistent or private runtime data in the source tree.
7. Update this document when a feature establishes a materially different
   ownership or dependency boundary.

## Feature-driven creation order

- Feature 0001 creates the root Cargo workspace and `home-cloud-api` only.
- PostgreSQL foundation adds `home-cloud-postgres` and its migrations.
- The first business feature adds `home-cloud-core` and only the ports it needs.
- Storage work adds the local storage adapter and shared contract tests.
- Durable processing adds the worker; media processing later adds its tool
  adapter.
- The Flutter client feature creates `mobile/home_cloud`.
- Phone-facing contracts create `contracts/openapi`.
- Deployment directories appear only when their corresponding deployment choice
  is implemented and tested.
