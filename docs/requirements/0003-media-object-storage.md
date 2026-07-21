# ADR 0003: Store media outside the database

- Status: Accepted
- Date: 2026-07-15

## Context

Original media can be large, must live on the separate 1 TB SSD, and may later
move to an HDD rack, NAS, or object-storage service. Source code and media data
must remain separate. Ownership of the entire SSD must not be changed.

## Decision

Store media as immutable objects addressed by opaque relative storage keys.
Define an object-storage port in the application layer. Initially implement it
with a dedicated directory on the local filesystem.

PostgreSQL records storage keys and metadata, never absolute host paths. Clients
never choose or see filesystem paths.

Uploads first enter staging, are checksummed and verified, and are then promoted
atomically when the storage backend supports it. Derived files are reproducible
and kept separate from originals.

## Consequences

- Moving to a NAS changes storage configuration or the adapter, not domain rules.
- Immutable originals make retry and integrity behavior easier to reason about.
- Database backup alone is insufficient; metadata and objects require a
  coordinated recovery design.
- The first local adapter must prevent path traversal and unsafe symbolic links.
- The system must monitor free space and fail safely before the disk is full.
