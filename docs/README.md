# Home Cloud documentation

This directory records the design before implementation begins. The project does
not need to be a Cargo workspace for these documents to exist.

## Documents

- [Architecture overview](architecture/overview.md)
- [Repository and source-code layout](architecture/repository-layout.md)
- [Incremental TODO](architecture/todo.md)
- [Local configuration](config/README.md)
- [Feature work](features/README.md)
- [PlantUML diagram index](diagrams/README.md)
- [Learning notes](learning/README.md)
- [ADR 0001: Modular monolith with ports and adapters](requirements/0001-modular-monolith.md)
- [ADR 0002: PostgreSQL for metadata](requirements/0002-postgresql-metadata.md)
- [ADR 0003: Media outside the database](requirements/0003-media-object-storage.md)
- [ADR 0004: Dedicated service identity and media permissions](requirements/0004-service-identity-and-media-permissions.md)

## Decision states

- **Proposed**: under discussion and safe to change.
- **Accepted**: the current direction; revisit when evidence changes.
- **Superseded**: replaced by a later decision record.
