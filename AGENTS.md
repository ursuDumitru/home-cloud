# Home Cloud agent guidance

## Project purpose

Build a private, LAN-first service that backs up original photos and videos from
iOS and Android phones. It initially serves two users. Deleting media from a
phone must never delete the Home Cloud copy automatically.

## Read before designing or implementing

- `docs/architecture/overview.md`
- `docs/architecture/repository-layout.md`
- `docs/architecture/todo.md`
- `docs/features/`
- `docs/requirements/`
- `docs/diagrams/`

Keep documentation and implementation consistent. Record material architectural
changes before relying on them in code.

The TODO contains only features that have not started. When work begins, remove
the feature from the TODO and create a numbered file under `docs/features/` with
status, concrete tasks, checks, evidence, and completion criteria. Keep completed
feature files as project history; do not add them back to the TODO.

Each feature should add repeatable checks under
`test/regression/feature-NNNN/` when practical and expose a `run.sh` entry point.
The implementation language is feature-specific. Before completing a feature,
run `bash test/regression/run.sh` to execute every existing feature suite.

## Current architectural direction

- Rust backend organized as a modular monolith with ports and adapters.
- Separate API and worker binaries may share one Cargo workspace and core logic.
- Flutter/Dart phone client with small native Swift/Kotlin integrations where
  platform background-upload APIs require them.
- PostgreSQL stores metadata and initial durable jobs, not media bytes.
- Media is addressed by opaque storage keys through a storage port.
- No web UI in the initial scope.
- Prefer small vertical features that can be tested independently.

## Infrastructure and safety

- Never create Git commits or push to any remote. Do not stage changes unless the
  user explicitly requests staging.
- Keep source code separate from persistent media and application data.
- Read private host values from the ignored `.env` file when required. Never print
  or copy those values into committed files, tool output summaries, or responses.
- Keep the sanitized variable list in `docs/config/.env.example`.
- The intended media location is configured by `HOME_CLOUD_MEDIA_ROOT`.
- Treat the disk as unavailable for application writes until its read-only mount
  has been diagnosed and a read/write mount has been verified after reboot.
- Never change ownership of the entire storage SSD without an explicit directory
  and service-permission design.
- Never expose SSH or application services through router port forwarding.
- Do not assume DHCP binding, Wi-Fi MAC stability, suspend configuration, SSH
  password hardening, firewall rules, or permanent mounting are complete.

## Learning workflow

When the user says they do not understand a project concept, asks to be taught a
concept, or asks for a durable learning note, read and follow
`skills/write-learning-note/SKILL.md`. Keep lessons in `docs/learning/` and relate
the concept to Home Cloud rather than writing a generic encyclopedia entry.
