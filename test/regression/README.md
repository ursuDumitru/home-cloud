# Home Cloud regression tests

Run every feature regression suite from the repository root:

```bash
bash test/regression/run.sh
```

Each feature that has automated checks owns a directory named
`test/regression/feature-NNNN/` and exposes a `run.sh` entry point. The root runner
discovers these entry points in feature-number order and exits nonzero if any
suite fails.

The implementation language inside a feature suite is not prescribed. Its
`run.sh` may call Bash checks, Rust tests, Flutter tests, API tests, or another
appropriate tool. This stable entry point lets the project run all existing
regressions without knowing how each feature is implemented.

Regression scripts must not print secrets or private configuration values. A
feature suite should be safe to repeat and must document any required service,
privilege, fixture, or destructive action. Destructive checks must never run from
the general regression command.

