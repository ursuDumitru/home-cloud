# Feature work

This directory contains features that are in progress or complete. The abstract
backlog remains in `docs/architecture/todo.md` only until work on a feature starts.

When a feature starts:

1. Remove its abstract entry from the TODO.
2. Create `NNNN-short-feature-name.md` here.
3. Mark the feature `In progress`.
4. Split it into concrete tasks with status, actions, checks, and evidence.
5. Add repeatable checks under `test/regression/feature-NNNN/` when the feature
   has behavior that can be automated. Expose them through `run.sh`.
6. Run `bash test/regression/run.sh` so all earlier features are checked too.
7. Change the feature to `Complete` only after every completion criterion passes.

## Features

- [0000: Host readiness and private configuration](0000-host-readiness-and-private-configuration.md) — Complete
- [0001: Backend skeleton](0001-backend-skeleton.md) — In progress
