# ADR 0001: Modular monolith with ports and adapters

- Status: Accepted
- Date: 2026-07-15

## Context

The application runs on one laptop and initially serves two users. Storage,
database, media processing, mobile clients, and presentation should be replaceable
without spreading infrastructure-specific details throughout the code.

Microservices would add network failure modes, distributed tracing, deployment
coordination, and duplicated configuration before those costs solve a real need.

## Decision

Build a modular monolith in one Rust workspace. Keep business rules and use cases
inside core crates. Access PostgreSQL, object storage, job execution, media tools,
and HTTP through explicit ports and adapters.

The workspace may produce separate API and worker binaries. Separate processes do
not imply separate repositories or independently versioned services.

## Consequences

- Unit tests can replace infrastructure adapters with in-memory test doubles.
- A new storage implementation is localized behind the storage port.
- Deployment and debugging remain manageable on one laptop.
- Module boundaries require discipline and dependency checks.
- Replacing a technology is easier, but not guaranteed to require zero work.
- A component should become a network service only after measured operational or
  scaling needs justify it.
