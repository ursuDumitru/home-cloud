# Feature 0001: Backend skeleton

- Status: Complete
- Started: 2026-07-21
- Completed: 2026-08-04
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
- [x] Do not claim a minimum supported Rust version yet. Feature 0001 was tested
  with stable Rust 1.95.0, but no lower version has been exercised by an automated
  test matrix, so the installed version is not presented as the project's MSRV.
- [x] Do not add a repository toolchain file because toolchain pinning has not
  been intentionally selected. The project currently follows the installed
  stable toolchain.
- [x] Keep build output ignored and ensure no host-specific paths enter public
  Cargo configuration. The root `.gitignore` excludes `target/`, and neither
  Cargo manifest contains host paths.

## 2. Initialize the minimal workspace

- [x] Make the repository root a virtual Cargo workspace, not an application
  crate.
  - Create a root `Cargo.toml` containing `[workspace]` but no `[package]`.
  - Use Cargo resolver version `3` and list only crates that currently exist.
  - Do not create a root `src/` directory.
  - Do not run `cargo init .`; that would create an unwanted root package.
- [x] Create `backend/crates/home-cloud-api` as the only initial workspace member.
  - It is a binary crate and the first runnable backend process.
  - Create it with `--vcs none` so Cargo does not create a nested Git repository.
- [x] Generate and retain the root `Cargo.lock` by running a workspace build or
  check.
- [x] Keep the binary as the composition root: configuration, logging, router,
  server, and shutdown wiring meet there.
- [x] Do not create empty domain, application, port, adapter, or worker crates.
  Add those only when a feature introduces behavior that belongs in them.
- [x] Document the workspace layout and how to run the API locally.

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

- [x] Add these public names with empty values under an `API process` heading in
  `docs/config/.env.example`:

  ```dotenv
  HOME_CLOUD_API_BIND_ADDRESS=
  HOME_CLOUD_LOG_FILTER=
  ```

- [x] Add these initial local-development values only to the ignored root `.env`:

  ```dotenv
  HOME_CLOUD_API_BIND_ADDRESS=127.0.0.1:8080
  HOME_CLOUD_LOG_FILTER=home_cloud_api=info,tower_http=info
  ```

  Loopback binding is deliberate in this feature: the API can be tested from the
  server but is not yet exposed on the LAN. Caddy, TLS, and LAN firewall access
  remain later deployment work.
- [x] Add `src/config.rs` with a typed `Config` structure containing:
  - `bind_address: std::net::SocketAddr`;
  - `log_filter: String`.
- [x] Implement two configuration constructors:
  - `Config::from_env()` reads the real process environment;
  - an internal `Config::from_lookup(...)` accepts a lookup function so tests can
    supply values without modifying process-global environment variables.
- [x] Load the ignored `.env` for local development with `dotenvy` before calling
  `Config::from_env()`.
  - Already-exported process variables take precedence over `.env` values. This
    lets regression tests and future service configuration override local values.
  - A missing `.env` is allowed when the required variables are supplied by the
    process environment.
- [x] Treat `HOME_CLOUD_API_BIND_ADDRESS` as required and parse it into
  `SocketAddr`; do not carry an unvalidated string into the server.
- [x] Treat an empty or missing `HOME_CLOUD_LOG_FILTER` as the safe default
  `home_cloud_api=info,tower_http=info`.
- [x] Add a small `ConfigError` type whose display text contains the variable
  name and error category, but never the invalid value.
- [x] Fail before binding a socket when required configuration is missing, the
  address is invalid, or the log filter cannot be parsed.
- [x] Add unit tests in `config.rs` for:
  - valid required and optional values;
  - a missing bind address;
  - an invalid bind address;
  - the default log filter when missing or blank;
  - sanitized errors that do not contain the supplied invalid value.
- [x] Do not derive or emit a full debug representation of configuration and do
  not print `.env`, the private bind value, or future secrets.

### Section 3 dependencies

Typed configuration currently uses:

- `dotenvy` to load optional local-development values without replacing exported
  process variables;
- `thiserror` for categorized, sanitized configuration errors;
- `tracing-subscriber` with `env-filter` to validate a nonempty log filter before
  any listener is started.

Cargo records the selected versions in `Cargo.lock`. The `json` feature is
enabled now because Section 5 uses the same dependency for structured output.

### Section 4 dependencies

Section 4 adds Axum, Serde, and Tokio for the real HTTP process. Its direct
handler tests use `http-body-util`, `serde_json`, and Tower's `ServiceExt`.

### Section 5 dependencies

Operational behavior uses `tracing` as the structured logging facade and
`tower-http` with its `trace` feature as the HTTP request/response middleware.
Together with `tracing-subscriber`, they provide filtered JSON lifecycle and
request logs without adding a second logging system.

Do not add SQLx, PostgreSQL, password, storage, OpenAPI, or media-processing
dependencies in Feature 0001.

### Section 3 evidence

- [x] The public template contains both API variable names with empty values, and
  the ignored `.env` contains the intended local values.
- [x] Six isolated unit tests cover valid input, missing and invalid bind input,
  missing and blank log-filter defaults, invalid log-filter input, and sanitized
  display errors.
- [x] A process check proved normal `.env` loading and successful configuration.
- [x] A process check proved that an exported invalid bind value takes precedence
  over the valid `.env` value and is rejected without being printed.
- [x] A process check from a directory without `.env` succeeded when all required
  variables were exported.
- [x] `cargo fmt`, focused tests, and workspace Clippy with warnings denied passed
  on 2026-08-03.
- [x] The project-wide regression runner passed Feature 0000 after the Section 3
  changes on 2026-08-03. Feature 0001 receives its own regression entry point in
  Section 6.

## 4. Implement dependency-free liveness

- [x] Keep the initial package to three focused source modules:

  ```text
  backend/crates/home-cloud-api/src/
  ├── main.rs       # composition root and process exit status
  ├── config.rs     # typed environment configuration
  └── http.rs       # Axum router and liveness handler
  ```

  `shutdown.rs` may be added in Section 5 if signal handling makes `main.rs`
  unclear; no other crate is needed.
- [x] In `http.rs`, define a `router() -> axum::Router` function and register only:

  ```text
  GET /health/live
  ```

- [x] Return HTTP `200 OK`, an `application/json` content type, and this semantic
  JSON value:

  ```json
  {"status":"alive"}
  ```

  Serialize a response structure with Serde instead of constructing JSON text by
  hand. Do not add a timestamp, hostname, IP address, dependency status, or build
  version to the response.
- [x] Keep the liveness handler stateless. It must not read configuration, query
  PostgreSQL, inspect the media directory, contact the worker, or perform any
  other I/O. A successful response means only “this API process can answer HTTP.”
- [x] Leave the route unauthenticated so supervisors can always test process
  health. Authentication is introduced only with its own feature.
- [x] Let Axum return its standard errors:
  - `405 Method Not Allowed` for `POST /health/live`;
  - `404 Not Found` for an unknown route.
- [x] Add handler-level tests in `http.rs` using `tower::ServiceExt::oneshot`:
  - `GET /health/live` returns `200`;
  - the content type is JSON;
  - the response parses to the expected JSON value;
  - `POST /health/live` returns `405`;
  - an unknown route returns `404`.
- [x] Start the router with Tokio and `axum::serve` using a
  `tokio::net::TcpListener` bound to `Config::bind_address`.

### Section 4 evidence

- [x] Three isolated router tests verify the successful liveness response,
  unsupported method, and unknown route without opening a socket.
- [x] The complete workspace test suite passes with nine unit tests.
- [x] A real API process bound a loopback test port and returned HTTP `200`, JSON
  content type, and `{"status":"alive"}` from `GET /health/live`.
- [x] The same real process returned `405` for `POST /health/live` and `404` for
  an unknown route.
- [x] The live-process check required no PostgreSQL, storage access, worker,
  authentication, `sudo`, LAN binding, or firewall change.
- [x] Workspace formatting, all tests, Clippy with warnings denied, and the
  existing Feature 0000 host regression suite passed on 2026-08-03.

## 5. Add operational behavior

- [x] Initialize `tracing-subscriber` once, after configuration validation and
  before starting the listener.
  - Parse the configured filter with `EnvFilter`.
  - Emit newline-delimited JSON logs suitable for terminal or journald capture.
  - Add `tower-http`'s trace layer for request method, route, status, and latency.
  - Never log authorization headers, request or response bodies, `.env` contents,
    private host values, or future tokens.
- [x] Emit explicit structured lifecycle events with stable event names:
  - `api_starting` before binding;
  - `api_started` after the listener is ready;
  - `shutdown_requested` after receiving a supported signal;
  - `api_stopped` after graceful server completion.
  Do not include the configured bind address in these events.
- [x] Add an async shutdown future that waits for either:
  - Ctrl+C / `SIGINT`; or
  - Linux `SIGTERM`, which systemd and the regression test will use.
- [x] Pass that future to Axum's graceful-shutdown mechanism so the listener stops
  accepting new connections and in-flight requests can finish.
- [x] Make `main.rs` the composition root in this order:
  1. optionally load `.env` without overriding exported variables;
  2. parse and validate `Config`;
  3. initialize structured logging;
  4. build the Axum router;
  5. bind the TCP listener;
  6. serve until a shutdown signal;
  7. return the correct process exit status.
- [x] Exit with status `0` after an intentional graceful shutdown.
- [x] Exit nonzero with a sanitized error for:
  - missing or invalid configuration;
  - an invalid logging filter;
  - an unavailable bind address or other listener error;
  - an unexpected server error.
- [x] Add focused tests for any shutdown or error-mapping logic that can be tested
  without sending signals to the test runner. The real signal path is covered by
  the process-level regression check.

### Evidence

- The JSON tracing subscriber is initialized after validated configuration and
  before binding the listener.
- Request tracing records the method, matched route, response status, and latency
  without recording headers, bodies, configuration values, or the bind address.
- A real API process served `GET /health/live`, received `SIGTERM`, emitted all
  four lifecycle events, and exited with status `0`.
- Unit tests cover stable signal names and sanitized bind/serve error mapping.
- `cargo test -p home-cloud-api` passed all 12 tests on 2026-08-03.
- `cargo clippy --workspace --all-targets --all-features -- -D warnings` passed
  on 2026-08-03.
- The complete existing Feature 0000 host regression suite still passed on
  2026-08-03.

## 6. Add repeatable quality checks

- [x] Make `test/regression/feature-0001/run.sh` the Feature 0001 entry point. It
  must run, in order:

  ```bash
  cargo fmt --all -- --check
  cargo clippy --workspace --all-targets --all-features -- -D warnings
  cargo test --workspace
  ```

- [x] Add a process-level check below the Cargo checks that:
  1. requires `cargo` and `curl`;
  2. builds `home-cloud-api` once;
  3. creates temporary log and response files with `mktemp`;
  4. installs an `EXIT` trap that terminates the child and removes temporary
     files on success, failure, or interruption;
  5. starts the compiled binary in the background with exported test overrides:

     ```dotenv
     HOME_CLOUD_API_BIND_ADDRESS=127.0.0.1:18080
     HOME_CLOUD_LOG_FILTER=home_cloud_api=info,tower_http=info
     ```

  6. retries loopback requests for a bounded time while startup completes;
  7. proves `GET /health/live` returns status `200`, JSON content type, and the
     expected JSON value;
  8. proves `POST /health/live` returns `405`;
  9. sends `SIGTERM`, waits for the exact child PID, and requires exit status `0`;
  10. reports failures without dumping private environment values.
- [x] Abort clearly if the fixed loopback test port is already occupied. Do not
  kill an unknown process or silently choose a LAN address.
- [x] Keep Feature 0001 regression independent from PostgreSQL, media-directory
  access, `sudo`, router configuration, and LAN firewall changes.
- [x] Use the existing shared colored `[PASS]` and `[FAIL]` helpers so output
  matches Feature 0000 and respects `NO_COLOR`.
- [x] Confirm the general `test/regression/run.sh` discovers
  `feature-0001/run.sh` automatically; do not hard-code feature numbers into the
  general runner.
- [x] Run the direct suite while developing:

  ```bash
  bash test/regression/feature-0001/run.sh
  ```

- [x] Before completion, run the project-wide suite and confirm both Feature 0000
  and Feature 0001 pass:

  ```bash
  bash test/regression/run.sh
  ```

### Evidence

- `bash test/regression/feature-0001/run.sh` passed on 2026-08-04.
- The process check proved the `GET` and `POST` liveness contracts, all four
  lifecycle events, SIGTERM identification, and exit status `0`.
- Running the suite while another process owned `127.0.0.1:18080` produced the
  intended sanitized failure and did not terminate the existing process.
- `bash test/regression/run.sh` automatically discovered Feature 0000 and Feature
  0001, and both suites passed on 2026-08-04.

## 7. Keep documentation consistent

- [x] Add a `Backend development` section to the root README containing these
  commands after the implementation exists:

  ```bash
  cargo run -p home-cloud-api
  curl --fail --silent http://127.0.0.1:8080/health/live
  bash test/regression/feature-0001/run.sh
  ```

  Document Ctrl+C as the normal manual shutdown action.
- [x] Document the exact liveness contract: method, path, `200` status, JSON
  content type, response value, and the statement that liveness does not imply
  PostgreSQL, storage, worker, or overall readiness.
- [x] Update `docs/config/README.md` to explain the two API variables, which is
  required, which has a default, and why the initial bind address is loopback.
- [x] Update the actual workspace tree in
  `docs/architecture/repository-layout.md` only if implementation differs from
  the already accepted target layout. The implemented workspace follows that
  layout, so no architecture-document change was required.
- [x] Record selected dependencies and evidence in this feature file. Create a
  new ADR only if implementation requires changing an accepted architectural
  boundary; ordinary dependency selection does not need an ADR. Feature 0001
  stayed within the accepted architecture and did not require a new ADR.
- [x] Keep committed examples limited to loopback or empty placeholder values.
  Never copy private host configuration or application logs containing private
  values into documentation. A final public-file audit found no known private
  LAN address, host path, or MAC-address values.
- [x] When every check passes, add the completion date, change this feature to
  `Complete`, and update `docs/features/README.md`.

### Evidence

- The root README documents the virtual workspace, local API command, normal
  Ctrl+C shutdown, Feature 0001 regression command, and exact liveness contract.
- The implemented workspace still matches the accepted repository layout: one
  virtual root workspace and one API binary crate, with no speculative crates.
- Runtime dependencies are limited to Axum, Tokio, Serde, dotenv loading,
  categorized errors, and structured tracing. Test-only dependencies are
  `http-body-util`, `serde_json`, and Tower's test utility feature.
- All documented network examples are loopback values, and the public
  configuration template continues to contain empty values only.
- The final project-wide regression run passed Feature 0000 and Feature 0001 on
  2026-08-04.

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
