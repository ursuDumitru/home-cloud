# Rust workspaces, packages, and crates

## Why this came up

Feature 0001 turns the Home Cloud repository root into a Cargo workspace and
creates the first backend package below it. The words *workspace*, *package*, and
*crate* describe different levels, even though Rust developers sometimes use
“crate” informally when they mean “package.”

Understanding the distinction explains why Home Cloud should not run
`cargo init .` in the repository root.

## Mental model

Think of the structure as three nested levels:

```text
workspace
└── package
    └── crate
```

### Crate: one compilation unit

A **crate** is one unit the Rust compiler compiles. Its crate root is normally:

- `src/main.rs` for a binary crate that produces an executable; or
- `src/lib.rs` for a library crate that other crates can use.

A crate has its own module tree and compilation boundary. Code in one crate can
use another crate only when the containing package declares that dependency.

### Package: one Cargo project

A **package** is described by one `Cargo.toml` containing a `[package]` section.
It groups one or more related Cargo targets under one name and version.

A package can contain:

- at most one library crate;
- one or more binary crates;
- examples, benchmarks, and integration-test crates.

For example, a package containing both `src/lib.rs` and `src/main.rs` has a
library crate and a binary crate. Keeping reusable router construction in the
library while keeping process startup in the binary can make HTTP behavior
easier to test, but Home Cloud should add that split only when useful.

### Workspace: a group of packages

A **Cargo workspace** groups multiple packages so they can be managed together.
Workspace members share:

- one root `Cargo.lock` for resolved dependency versions;
- one root `target/` directory for build output;
- root-level commands such as `cargo check --workspace` and
  `cargo test --workspace`;
- optional common package metadata and dependency declarations.

A workspace does not merge its packages or bypass their dependency boundaries.
Each member still has its own `Cargo.toml`, targets, public API, and declared
dependencies.

## Virtual and non-virtual workspaces

A workspace root can also be a package, but it does not have to be.

A **virtual workspace** has a root `Cargo.toml` with `[workspace]` and no
`[package]`. Therefore, the root itself is not a Rust package and has no root
`src/main.rs` or `src/lib.rs`.

```toml
[workspace]
resolver = "3"
members = ["backend/crates/home-cloud-api"]
```

This is the Home Cloud choice. The repository root also contains Flutter,
documentation, scripts, contracts, and regression tests, so pretending that the
whole repository is one Rust application package would give those unrelated
files the wrong owner.

Running `cargo init .` would create a root `[package]` and `src/main.rs`. Cargo
does not have a command that directly initializes a virtual workspace, so the
root workspace manifest is created explicitly.

## How it applies to Home Cloud

Feature 0001 starts with this structure:

```text
home-cloud/                         Cargo workspace and monorepo root
├── Cargo.toml                      virtual workspace manifest
├── Cargo.lock                      shared Rust dependency resolution
└── backend/
    └── crates/
        └── home-cloud-api/         Cargo package
            ├── Cargo.toml          [package] manifest
            └── src/
                └── main.rs         binary crate root
```

At this point:

- the Cargo workspace contains one package: `home-cloud-api`;
- that package contains one binary crate;
- compiling it produces the Home Cloud API executable under the shared
  `target/` directory;
- the repository root is neither a package nor a crate;
- the Flutter project is in the same Git repository but is not a Cargo workspace
  member.

Later features add packages such as `home-cloud-core`,
`home-cloud-postgres`, and `home-cloud-storage-local`. Their dependencies remain
explicit:

```text
home-cloud-api package
├── depends on home-cloud-core
├── depends on home-cloud-postgres
└── depends on home-cloud-storage-local
```

The workspace makes them convenient to build together. The crate and package
boundaries make the modular-monolith dependency rules enforceable.

## Small example

Create the first package without creating another Git repository:

```bash
mkdir -p backend/crates
cargo new \
    --bin \
    --edition 2024 \
    --vcs none \
    backend/crates/home-cloud-api
```

After adding the virtual workspace manifest, common commands are:

```bash
# Check every current Rust package in the workspace.
cargo check --workspace

# Test every current Rust package in the workspace.
cargo test --workspace

# Run the binary belonging to one selected package.
cargo run -p home-cloud-api

# Inspect which packages Cargo considers workspace members.
cargo metadata --format-version 1 --no-deps
```

The `-p` option selects a **package**. Cargo then chooses that package's binary
target, or requires `--bin` when the package has multiple binaries.

## Benefits and costs

For Home Cloud, a workspace provides:

- one command to format, lint, build, and test all Rust packages;
- one lockfile, preventing the API and worker from silently resolving unrelated
  dependency versions;
- shared build artifacts, which reduce repeated compilation;
- explicit crate dependencies that support modular-monolith boundaries;
- freedom to add API, worker, core, and adapter packages incrementally.

The costs are:

- a change to shared dependencies can affect several packages;
- the shared `target/` directory can become large;
- too many tiny packages make navigation and dependency management harder;
- being in one workspace does not automatically enforce good architecture.

That last point matters: Cargo prevents undeclared crate dependencies, but it
cannot decide whether a declared dependency violates Home Cloud's intended
direction. The project still needs reviews and tests to keep core independent
from Axum, SQLx, and filesystem adapters.

## Common mistakes

- Calling the virtual workspace root “the root crate.” It is not a crate because
  it has no Rust target.
- Running `cargo init .` and accidentally creating an unwanted root package.
- Assuming one package always equals one crate. A package may have a library and
  multiple binary targets.
- Assuming every directory in the Git monorepo is a Cargo member. Flutter,
  documentation, scripts, and top-level regression tests are not.
- Creating all future packages immediately. Empty crates add structure without
  behavior and make boundaries speculative.
- Believing workspace membership permits implicit dependencies. Member packages
  must still declare dependencies on one another.
- Confusing a second binary with a microservice. The future API and worker can be
  separate executables while sharing one workspace, release, core, and database.

## Open Home Cloud questions

The workspace and Rust 2024 edition are selected. These details remain open until
Feature 0001 has real dependencies and repeatable checks:

- the minimum supported Rust version;
- whether to pin an exact toolchain or follow the stable channel;
- when the API package benefits from separate library and binary targets;
- which dependency versions should be declared once implementation begins.

## Questions to check your understanding

1. Why does the Home Cloud root `Cargo.toml` not make the root a crate?
- because it does not containt [package] and no src/ directory
2. What does `cargo test --workspace` group together: crates, packages, or Git
   repositories?
- packages
3. If `home-cloud-api` uses `home-cloud-core`, where must that dependency be
   declared?
- in the workspace cargo toml
- correct: The dependency must be declared by the consuming package in: `backend/crates/home-cloud-api/Cargo.toml`
4. Would adding `home-cloud-worker` automatically turn Home Cloud into a
   distributed system?
- no
5. Why is the Flutter project part of the monorepo but not the Cargo workspace?
- because we do not declare inside the workspace cargo.toml the flutter path as a package
- also Flutter doesa not have a Cargo.toml

## Related project documents

- [Repository and source-code layout](../architecture/repository-layout.md)
- [Feature 0001: Backend skeleton](../features/0001-backend-skeleton.md)
- [Modular-monolith requirement](../requirements/0001-modular-monolith.md)
- [Modular-monolith learning note](0001-modular-monolith.md)
