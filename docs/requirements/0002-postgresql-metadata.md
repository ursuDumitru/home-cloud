# ADR 0002: PostgreSQL for metadata

- Status: Accepted
- Date: 2026-07-15

## Context

Home Cloud needs to connect users, devices, assets, albums, upload sessions, and
processing jobs. It must enforce ownership, prevent duplicate records, and update
related state safely during upload completion.

The developer is new to databases, so the design should introduce concepts in
small migrations rather than hide data integrity inside application code.

## Decision

Use PostgreSQL for application metadata and the initial durable job queue. Use
SQLx from Rust. Store stable, searchable properties as typed columns and reserve
JSONB for genuinely variable metadata such as camera-specific EXIF values.

Access PostgreSQL through repository and queue ports owned by the application
layer. SQL types and queries stay inside PostgreSQL adapter crates.

## What PostgreSQL stores

- Users, password-verification data, and sessions.
- Registered devices and revocable credentials.
- Asset metadata, ownership, checksums, sizes, media types, and storage keys.
- Upload session state and idempotency information.
- Processing jobs, attempts, and errors.
- Later, albums and album membership.

It does not store original photos, videos, thumbnails, or previews.

## Consequences

- Constraints and transactions protect consistency.
- SQL and relational modeling become explicit learning topics.
- Migrations version the database structure alongside the code.
- PostgreSQL adds a service that must be operated and backed up.
- Changing to a document database would require a new adapter and data migration;
  the port boundary localizes but cannot eliminate that work.
