# Modular monolith architecture

## Why this came up

Home Cloud should let us replace storage, presentation, and infrastructure
without rewriting unrelated code. That raises two questions:

1. Why use a modular monolith instead of one unstructured program?
2. Why not make every component an independent distributed service?

## Mental model

A **monolith** is an application deployed as one unit. The word says how it is
deployed, not whether its code is well organized.

A **modular monolith** is one deployable application whose code is divided into
modules with explicit responsibilities and dependency rules. Modules normally
communicate through in-process function calls and typed interfaces.

A **distributed system** has components running in separate processes or on
separate machines that communicate across a network. A network call can be slow,
time out, be delivered more than once, or succeed even though the caller never
receives the response. Those partial failures are fundamental to distributed
systems.

```text
Modular monolith

  API module ──function call──> Upload use case ──trait──> Storage adapter
        all backend modules are versioned and usually deployed together

Distributed system

  API service ──network request──> Upload service ──network request──> Storage
       each connection needs a protocol, timeout, retry, and failure policy
```

Modularity and distribution are different properties. A distributed system can
be badly coupled, while a monolith can have excellent boundaries.

## How it applies to Home Cloud

Home Cloud initially runs on one Ubuntu laptop for two users. One Rust workspace
can contain modules for:

- HTTP API delivery
- authentication
- uploads
- asset metadata
- processing jobs
- storage access

The application core depends on small ports such as `ObjectStorage` or
`AssetRepository`. PostgreSQL, the local SSD, and later a NAS are adapters outside
that core.

The API and worker may be separate processes because they have different runtime
behavior. They can still belong to one modular-monolith codebase, share the same
domain rules, and be released together.

## Small example

The upload use case should not construct an SSD path directly:

```rust
trait ObjectStorage {
    async fn put(&self, key: &StorageKey, bytes: UploadStream)
        -> Result<StoredObject>;
}
```

The initial adapter maps `StorageKey` to a dedicated SSD directory. A later NAS
adapter can implement the same behavior. The upload rules do not change merely
because the bytes moved to different hardware.

This interface should describe what the upload use case actually needs. Adding
many hypothetical operations before a real scenario requires them creates a
large, misleading abstraction.

## Why start here instead of distributed services

For this project, a modular monolith gives us:

- one backend version to build and deploy;
- ordinary Rust calls and types between modules;
- straightforward local debugging and tests;
- PostgreSQL transactions where related metadata must change together;
- boundaries that can later become service boundaries if evidence justifies it.

A distributed design would immediately require decisions about:

- service discovery and network addressing;
- authentication between services;
- timeouts, retries, duplicate messages, and idempotency;
- independent API and message versioning;
- tracing one operation across processes;
- partial failure and eventual consistency;
- deployment order and backward compatibility.

Those are valuable concepts to learn, but they do not yet solve a Home Cloud
constraint. They would make the first reliable photo upload harder to build and
understand.

## When distribution could become justified

Reconsider a separate service when measurements or operational needs show that a
module must:

- scale independently;
- be deployed on different hardware;
- use a runtime or security boundary that cannot live safely in the backend;
- be released independently by another team;
- isolate resource-heavy or failure-prone processing.

For example, a future video-processing worker might run on a separate machine
with a GPU. The existing job and media-storage boundaries would then help, but
the network protocol and its failure semantics would still need deliberate design.

## Interfaces and messages before implementation

Defining contracts early is useful, especially across real process boundaries:

- Phone to backend: versioned HTTPS API, JSON metadata, and streamed media bytes.
- Backend to PostgreSQL: repository behavior implemented with SQLx.
- Backend to storage: Rust storage port using opaque keys.
- API to worker: durable job records initially stored in PostgreSQL.

But contracts should follow a scenario, not precede all understanding. A useful
order is:

1. Describe one scenario and its failure cases.
2. Name the domain concepts and invariants involved.
3. Define the smallest external request and response contract.
4. Implement one vertical slice.
5. Extract or refine an internal interface where a real boundary appears.

Designing every possible interface at the beginning often predicts requirements
incorrectly. External contracts deserve more up-front care because changing a
phone/server protocol is harder than refactoring an internal Rust trait.

## Common mistakes

- Treating “monolith” as a synonym for disorganized code.
- Creating separate services only to claim components are independent.
- Letting modules bypass ports and query each other's database tables directly.
- Designing generic interfaces with operations no current use case needs.
- Assuming a network retry is safe without an idempotency rule.
- Believing a storage interface alone makes data migration automatic.

## Questions to check your understanding

1. Is a separate API binary and worker binary automatically a microservice system?
2. What new failure can happen when a Rust function call becomes an HTTP call?
3. Why is a phone/backend contract harder to change than a private Rust trait?
4. What evidence would justify moving video processing to another machine?

## Related project documents

- [Architecture overview](../architecture/overview.md)
- [Incremental TODO](../architecture/todo.md)
- [Modular-monolith requirement](../requirements/0001-modular-monolith.md)
