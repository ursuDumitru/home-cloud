# Architecture overview

## Goals

Home Cloud is a private, LAN-first service that automatically backs up original
photos and videos from iOS and Android phones. It initially supports two users.
Deleting media from a phone must not delete the server copy.

The project is also a learning project. Features should be small enough to build,
run, and verify independently.

## Constraints

- The server is one Ubuntu laptop.
- Rust is the backend language.
- PostgreSQL stores application metadata.
- Original media and derived files use the separate 1 TB SSD.
- The SSD is persistently mounted read/write, and the application has a dedicated
  least-privilege media directory verified by Feature 0000.
- There is no web UI in the initial scope.
- Services remain LAN-only; router port forwarding is forbidden.
- The single SSD is not a backup. The system must not claim otherwise.

## System context

```mermaid
flowchart LR
    IOS["iOS client"]
    Android["Android client"]

    subgraph Server["Ubuntu home-cloud"]
        Proxy["Caddy<br/>HTTPS reverse proxy"]
        API["Rust API<br/>Axum"]
        Worker["Rust worker"]
        DB[("PostgreSQL<br/>metadata and jobs")]
        Storage["Media storage adapter"]
        Files["1 TB SSD<br/>originals and derivatives"]

        Proxy --> API
        API --> DB
        API --> Storage
        Worker --> DB
        Worker --> Storage
        Storage --> Files
    end

    IOS -->|"versioned HTTPS API"| Proxy
    Android -->|"versioned HTTPS API"| Proxy
```

## Architectural style

The backend is a modular monolith using ports and adapters (also called
hexagonal architecture). It has separately testable modules and may produce two
binaries, but it is maintained as one Rust workspace.

The core contains business rules. Infrastructure is connected through small
interfaces:

```mermaid
flowchart TB
    API["HTTP API adapter"] --> App["Application use cases"]
    Worker["Worker adapter"] --> App
    App --> Domain["Domain rules"]
    App --> MetadataPort["Metadata repository port"]
    App --> StoragePort["Object storage port"]
    App --> QueuePort["Job queue port"]
    App --> ProcessorPort["Media processor port"]

    MetadataPort --> Postgres["PostgreSQL adapter"]
    StoragePort --> Local["Local filesystem adapter"]
    StoragePort -. future .-> NAS["NAS or S3 adapter"]
    QueuePort --> PostgresJobs["PostgreSQL jobs adapter"]
    ProcessorPort --> Tools["FFmpeg/image adapter"]
```

These interfaces localize changes. They do not guarantee that fundamentally
different technologies can be exchanged with zero work.

## Repository organization

Home Cloud uses one repository for the Rust backend, Flutter phone application,
external API contracts, deployment definitions, documentation, and regression
tests. PostgreSQL runtime data and media files remain outside the source tree.

The concrete target tree, crate dependencies, ownership rules, and
feature-driven creation order are defined in the
[repository and source-code layout](repository-layout.md).

## Initial components

### Mobile client

Use Flutter and Dart for shared application code. Use small native integrations
where reliable background execution requires platform APIs:

- Swift and background `URLSession` on iOS.
- Kotlin and WorkManager on Android.

The client discovers media, keeps a durable local upload queue, retries failures,
and reports backup status. Phone deletion is never sent as server deletion.

### API

Use Rust, Axum, Tokio, Serde, SQLx, and a generated OpenAPI document. The API
authenticates users and devices, creates upload sessions, streams bytes to
staging storage, exposes asset metadata, and serves authorized downloads.

Large uploads must be streamed; they must never be loaded completely into RAM.
Upload completion must be idempotent so retries do not create duplicate assets.

### Worker

The worker is a separate Rust binary using the same application core. It extracts
metadata, generates thumbnails, creates optional video previews, retries failed
jobs, and can later verify stored-object checksums.

If the worker is unavailable, durable uploads remain accepted and processing
continues when the worker returns.

### PostgreSQL

PostgreSQL stores users, devices, asset metadata, storage keys, checksums,
upload sessions, and processing jobs. It does not store photo or video bytes.

Variable camera metadata may use a JSONB column while stable, searchable fields
remain typed columns.

### Media storage

Application code addresses media using opaque relative keys, for example:

```text
originals/ab/cd/<sha256>.heic
thumbnails/ab/cd/<sha256>.webp
```

The first adapter maps keys below a dedicated directory on the 1 TB SSD. It must
not take ownership of the entire mounted filesystem. A later adapter can map the
same contract to a NAS or S3-compatible service.

## Data lifecycle

1. The phone asks whether its media item is already known.
2. The API creates or returns an idempotent upload session.
3. The phone uploads the original in resumable parts.
4. The API streams data to staging while calculating a SHA-256 checksum.
5. The API verifies the upload and atomically promotes it to immutable storage.
6. PostgreSQL records the asset and enqueues processing.
7. The worker extracts metadata and creates derived files.
8. The original remains stored even if it is later deleted from the phone.

The exact resumable-upload protocol remains a future decision and should be
proven with large-file tests before mobile implementation.

## Deployment

The proposed initial deployment uses Docker Compose for PostgreSQL, the API,
worker, and Caddy. Bind mounts expose only dedicated application directories.
Containers run as non-root users with explicit permissions.

This choice remains provisional until the storage mount is healthy and a small
deployment spike compares Compose with native systemd services.

## Out of initial scope

- Web UI
- Internet exposure
- Router port forwarding
- Microservices
- Kubernetes
- Redis or a separate message broker
- Face recognition
- Automatic deletion synchronization
- Claims of backup durability without a second physical copy
