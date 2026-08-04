# Feature 0001 backend-skeleton regression tests

This suite runs the Rust workspace formatting, lint, and unit-test gates before
checking the real `home-cloud-api` process over a fixed loopback endpoint.

From the repository root, run:

```bash
bash test/regression/feature-0001/run.sh
```

The process check builds the API, verifies the liveness HTTP contract, sends
`SIGTERM` to the exact child process it created, and requires a clean exit. It
also checks the expected structured lifecycle events without printing the log.

The suite uses `127.0.0.1:18080` only. If that endpoint is already occupied, the
suite stops with a clear failure and does not kill the existing process or choose
a LAN address. Temporary responses and logs are deleted on every exit path.

The check requires `cargo` and `curl`. It does not require PostgreSQL, media
storage access, `sudo`, router configuration, or firewall changes.
