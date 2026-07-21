# Feature 0001: Backend skeleton

- Status: In progress
- Started: 2026-07-21
- Application code expected: Yes

## Goal

Create the smallest runnable Rust backend process. It must start from validated
configuration, expose a dependency-free liveness endpoint, produce structured
logs, and stop cleanly without PostgreSQL, media storage, or later application
modules.

## Demonstrable result

From the server, a developer can start the API, request its liveness endpoint,
receive a stable successful response, stop it with an operating-system signal,
and run the complete automated check suite.

## Scope boundaries

Included:

- a minimal Cargo workspace and one API binary crate;
- typed API bind configuration;
- an HTTP liveness route;
- structured process lifecycle and request logging;
- graceful shutdown;
- unit, HTTP-handler, and process-level regression checks.

Not included:

- PostgreSQL, migrations, or readiness checks;
- media filesystem access or a storage port;
- users, authentication, devices, or phone-facing business contracts;
- the worker binary;
- Caddy, TLS, systemd installation, containers, or router changes;
- a domain or application crate with no current behavior to contain.

## 1. Verify the Rust development toolchain

- [x] Record privacy-safe evidence that `rustc` and `cargo` are available.
  - Evidence from 2026-07-21: stable `rustc 1.95.0` and `cargo 1.95.0` are
    installed.
- [x] Select Rust 2024 as the workspace edition.
- [ ] Select a minimum supported Rust version only after the initial dependencies
  are resolved and that version can be tested. The installed compiler version is
  not automatically the project's minimum supported version.
- [ ] Add a repository toolchain file only if pinning is intentionally chosen.
- [ ] Keep build output ignored and ensure no host-specific paths enter tracked
  Cargo configuration.

## 2. Initialize the minimal workspace

- [ ] Make the repository root a virtual Cargo workspace, not an application
  crate.
  - Create a root `Cargo.toml` containing `[workspace]` but no `[package]`.
  - Use Cargo resolver version `3` and list only crates that currently exist.
  - Do not create a root `src/` directory.
  - Do not run `cargo init .`; that would create an unwanted root package.
- [ ] Create `backend/crates/home-cloud-api` as the only initial workspace member.
  - It is a binary crate and the first runnable backend process.
  - Create it with `--vcs none` so Cargo does not create a nested Git repository.
- [ ] Generate and retain the root `Cargo.lock` by running a workspace build or
  check.
- [ ] Keep the binary as the composition root: configuration, logging, router,
  server, and shutdown wiring meet there.
- [ ] Do not create empty domain, application, port, adapter, or worker crates.
  Add those only when a feature introduces behavior that belongs in them.
- [ ] Document the workspace layout and how to run the API locally.

### One-time initialization commands

Run these commands from the existing repository root. The two `test` commands
are guards: they stop instead of overwriting a workspace or API crate that has
already been initialized.

```bash
test "$(git rev-parse --show-toplevel)" = "$PWD"
rustc --version
cargo --version

test ! -e Cargo.toml
test ! -e backend/crates/home-cloud-api

mkdir -p backend/crates
cargo new \
    --bin \
    --edition 2024 \
    --vcs none \
    backend/crates/home-cloud-api
```

Cargo has no `cargo init --workspace` command. After creating the API crate, add
the root virtual-workspace manifest with this content:

```toml
[workspace]
resolver = "3"
members = ["backend/crates/home-cloud-api"]
```

Then verify that Cargo sees exactly the intended workspace and generate the
lockfile:

```bash
cargo metadata --format-version 1 --no-deps
cargo check --workspace

test -f Cargo.toml
test -f Cargo.lock
test -f backend/crates/home-cloud-api/Cargo.toml
test -f backend/crates/home-cloud-api/src/main.rs
test ! -d src
```

The resulting Feature 0001 source structure must be:

```text
home-cloud/
├── Cargo.toml
├── Cargo.lock
└── backend/
    └── crates/
        └── home-cloud-api/
            ├── Cargo.toml
            └── src/
                └── main.rs
```

Future features add the core, PostgreSQL, storage, worker, and media-tool crates;
they are deliberately absent from this initialization.

## 3. Add typed configuration

- [ ] Add a typed configuration structure for the API bind address.
- [ ] Add the public variable name with an empty value to
  `docs/config/.env.example` and set the private value only in the ignored `.env`.
- [ ] Fail startup with a clear, sanitized error when required configuration is
  missing or invalid.
- [ ] Test configuration parsing without changing process-global environment
  variables inside parallel tests.
- [ ] Do not print the private bind value or the contents of `.env` in tests or
  documentation.

## 4. Implement dependency-free liveness

- [ ] Start an Axum server using Tokio.
- [ ] Expose `GET /health/live` without authentication.
- [ ] Return HTTP `200 OK` and a small stable JSON response indicating that the
  process is alive.
- [ ] Keep the handler independent from PostgreSQL, storage, worker state, and
  future domain modules.
- [ ] Return normal HTTP method errors for unsupported methods.
- [ ] Add handler-level tests for status, content type, response body, and an
  unsupported method.

## 5. Add operational behavior

- [ ] Initialize structured logging through `tracing`.
- [ ] Log process start, shutdown request, and completed shutdown without logging
  secrets or complete request bodies.
- [ ] Handle Ctrl+C and the normal Linux termination signal.
- [ ] Stop accepting work and shut down the HTTP server cleanly.
- [ ] Return a nonzero exit status for configuration or server-start failures.

## 6. Add repeatable quality checks

- [ ] Add formatting verification with `cargo fmt --check`.
- [ ] Add Clippy verification for all workspace targets with warnings denied.
- [ ] Add workspace tests with `cargo test --workspace`.
- [ ] Add `test/regression/feature-0001/run.sh` that starts the real API on a
  local test address, waits for liveness, validates the HTTP response, sends a
  termination signal, and proves the process exits successfully.
- [ ] Ensure the process-level check always cleans up the child process and does
  not require PostgreSQL, media-directory access, `sudo`, or LAN exposure.
- [ ] Expose Feature 0001 through `bash test/regression/run.sh`.
- [ ] Run the complete regression suite, including Feature 0000.

## 7. Keep documentation consistent

- [ ] Document the liveness contract and clarify that liveness means only that
  the API process is running.
- [ ] Document the local start, request, test, and shutdown commands.
- [ ] Record any dependency or structure choice that materially changes the
  accepted modular-monolith direction.
- [ ] Keep all examples free of private host values.

## Completion criteria

Feature 0001 is complete only when:

- every task above is complete;
- the API starts using valid typed configuration and rejects invalid
  configuration safely;
- `GET /health/live` returns the documented response without consulting external
  dependencies;
- the real process stops cleanly after a termination signal;
- formatting, Clippy, Rust tests, Feature 0001 regression, and every earlier
  regression suite pass;
- no PostgreSQL, media-storage, authentication, or unused architectural layer is
  required by the result.
