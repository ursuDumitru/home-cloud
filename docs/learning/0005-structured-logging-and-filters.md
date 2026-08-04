# Structured logging and log filters

## Why this came up

Feature 0001 configures this default when `HOME_CLOUD_LOG_FILTER` is missing or
empty:

```text
home_cloud_api=info,tower_http=info
```

The value controls which backend and HTTP events are written to the log. It does
not configure the HTTP server, change application behavior, or create log events
by itself.

## Mental model

Rust `tracing` code emits structured events and spans. Each has:

- a **level** describing severity or verbosity;
- a **target**, normally based on the crate and module that emitted it;
- a message and optional named fields.

The standard levels, from least to most verbose, are:

```text
ERROR -> WARN -> INFO -> DEBUG -> TRACE
```

A filter acts like a gate in front of the log output:

```text
event emitted -> filter decision -> formatted JSON log or discarded
```

Filtering early also avoids spending time formatting events that will never be
written.

## Reading the Home Cloud filter

An `EnvFilter` accepts comma-separated directives in the general form
`target=level`.

```text
home_cloud_api=info,tower_http=info
```

This contains two directives:

- `home_cloud_api=info` enables `INFO`, `WARN`, and `ERROR` events emitted by the
  Home Cloud API target. It excludes its `DEBUG` and `TRACE` events.
- `tower_http=info` does the same for matching Tower HTTP middleware targets.

The Cargo package uses dashes in `home-cloud-api`, but normal Rust crate and
module identifiers use underscores. That is why its default tracing target begins
with `home_cloud_api`.

The filter cannot change an event's level. If an HTTP trace layer emits an event
at `DEBUG`, a `tower_http=info` directive will discard it. Therefore, Feature
0001 must configure the request trace layer to emit the desired request and
response events at `INFO` if they should appear with this default.

## Why provide a default

Log filtering is optional configuration. A missing customization should not make
the API unusable or unexpectedly silent.

`INFO` is a reasonable normal-operation default because it can show:

- API starting and stopping;
- graceful shutdown requests;
- ordinary HTTP request completion when configured at that level;
- warnings and errors.

It normally hides detailed developer diagnostics and very fine execution traces,
which would create more noise and consume more storage.

An empty environment value is treated like a missing value because an empty
assignment commonly means “I have not configured this optional setting.” The
application substitutes its explicit default before constructing the
`EnvFilter`.

The word “safe” here means predictable verbosity and storage use. A filter is not
a secret-removal mechanism: code must still avoid placing passwords, tokens,
private configuration, or media contents in any log event.

## How it applies to Home Cloud

The configuration logic can distinguish three cases:

```rust
const DEFAULT_LOG_FILTER: &str =
    "home_cloud_api=info,tower_http=info";

let log_filter = match lookup("HOME_CLOUD_LOG_FILTER") {
    Ok(value) if !value.trim().is_empty() => value,
    Ok(_) | Err(std::env::VarError::NotPresent) => {
        DEFAULT_LOG_FILTER.to_owned()
    }
    Err(source) => return Err(ConfigError::LogFilterEnvironment(source)),
};
```

Afterward, parse the selected string strictly with `EnvFilter::try_new`. A
nonempty but invalid user-supplied filter should produce a sanitized startup
error rather than silently enabling an unintended logging policy.

For temporary development detail, the process can be started with an override:

```bash
HOME_CLOUD_LOG_FILTER=home_cloud_api=debug,tower_http=info \
cargo run -p home-cloud-api
```

Because exported process values take precedence over `.env`, this changes only
that invocation when used as a command-local assignment.

## Common mistakes

- Thinking `info` means “show only INFO.” It also permits less verbose and more
  severe `WARN` and `ERROR` events.
- Expecting a filter to promote a `DEBUG` event into an `INFO` event.
- Using the Cargo package name with dashes when the default Rust tracing target
  uses underscores.
- Treating an empty optional filter as a fatal missing configuration value.
- Parsing invalid directives lossily and silently accepting a typo.
- Assuming filtering makes it acceptable to emit secrets at disabled levels.
  Configuration can change and enable those events later.

## Questions to check your understanding

1. Which events pass through `home_cloud_api=info`?
2. Does `tower_http=info` create HTTP request events by itself?
3. Why might a Tower HTTP event still be invisible with that directive?
4. Why should an empty optional filter use a default rather than fail startup?
5. Is a log filter a substitute for keeping secrets out of event fields?

## Related project documents

- [Feature 0001: Backend skeleton](../features/0001-backend-skeleton.md)
- [Shell environment variables](0002-shell-environment-variables.md)
- Tracing subscriber `EnvFilter`
  [reference](https://docs.rs/tracing-subscriber/0.3/tracing_subscriber/filter/)
