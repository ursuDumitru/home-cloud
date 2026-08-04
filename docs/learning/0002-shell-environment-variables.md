# Shell environment variables used by Home Cloud

## Why this came up

Private host values live in the ignored root `.env` file. Diagnostic commands
need those values without copying private paths and addresses into public docs.

## Mental model

A shell variable gives a temporary name to a value inside one terminal session:

```bash
MOUNT="$HOME_CLOUD_STORAGE_MOUNT"
```

`source .env` reads the assignments in `.env` into the current terminal. It does
not modify the filesystems named by those assignments. The variables disappear
when that shell session ends.

Commands normally produce no output when variable loading succeeds. Later
commands can use `$MOUNT` instead of repeating a private path.

A shell variable is inherited by a child process only when it is **exported**.
These two forms make values available to `cargo run` and the Rust process:

```bash
# Persist for later commands in this shell.
export HOME_CLOUD_API_BIND_ADDRESS=127.0.0.1:8080
cargo run -p home-cloud-api

# Apply only to this one command.
HOME_CLOUD_API_BIND_ADDRESS=127.0.0.1:8080 \
HOME_CLOUD_LOG_FILTER=home_cloud_api=info \
cargo run -p home-cloud-api
```

By contrast, plain `source .env` creates shell variables from ordinary
assignments but does not necessarily export them to `cargo run`. Use `set -a`
around `source` when a child process must inherit every assignment:

```bash
set -a
source .env
set +a
cargo run -p home-cloud-api
```

An important distinction is that the environment belongs to the entire process,
not to one Rust function or one test. Rust tests normally run concurrently in the
same process, so changing a real environment variable in one test can affect
another test.

## Testing Rust configuration with a lookup function

Home Cloud's `Config` needs to do two separate jobs:

1. obtain raw text for a configuration name;
2. parse and validate that text into typed values such as `SocketAddr`.

`Config::from_lookup(...)` separates those jobs. It accepts a function that knows
how to obtain a raw value. All parsing, defaults, and error mapping remain in one
place.

```rust
use std::env::{self, VarError};

const BIND_ADDRESS: &str = "HOME_CLOUD_API_BIND_ADDRESS";
const LOG_FILTER: &str = "HOME_CLOUD_LOG_FILTER";

impl Config {
    pub(crate) fn from_env() -> Result<Self, ConfigError> {
        Self::from_lookup(env::var)
    }

    fn from_lookup<F>(lookup: F) -> Result<Self, ConfigError>
    where
        F: Fn(&'static str) -> Result<String, VarError>,
    {
        let bind_address = lookup(BIND_ADDRESS)
            .map_err(|source| ConfigError::EnvVar {
                name: BIND_ADDRESS,
                source,
            })?
            .parse()?;

        let log_filter = lookup(LOG_FILTER)
            .map_err(|source| ConfigError::EnvVar {
                name: LOG_FILTER,
                source,
            })?;

        Ok(Self {
            bind_address,
            log_filter,
        })
    }
}
```

The production path is therefore:

```text
Config::from_env()
    -> from_lookup(std::env::var)
    -> real process environment
```

A test supplies a different function:

```rust
#[test]
fn parses_valid_configuration() {
    let lookup = |name| match name {
        BIND_ADDRESS => Ok("127.0.0.1:8080".to_owned()),
        LOG_FILTER => Ok("home_cloud_api=info".to_owned()),
        _ => Err(VarError::NotPresent),
    };

    let config = Config::from_lookup(lookup).unwrap();

    assert_eq!(config.bind_address.to_string(), "127.0.0.1:8080");
    assert_eq!(config.log_filter, "home_cloud_api=info");
}
```

The test does not claim those values came from the operating system. It tests
the behavior that matters: given these raw strings, does `Config` create the
correct typed result?

Other tests can return `VarError::NotPresent` or invalid address text to exercise
failure behavior deterministically. They do not need `std::env::set_var`, locks,
or assumptions about test execution order.

This is a small form of **dependency injection**: configuration parsing depends
on the behavior “look up a value by name,” and the caller supplies the concrete
implementation. A trait would be unnecessary for such a small boundary.

## Process variables, `.env`, and precedence

The API loads configuration in this order:

```text
variables already exported to the process
                ↓ preserved
dotenvy::dotenv() fills names that are still missing
                ↓
Config::from_env() reads the resulting process environment
```

`dotenvy::dotenv()` deliberately preserves variables that already exist. Do not
use `dotenvy::dotenv_override()` here; that function lets `.env` replace exported
values and would prevent a regression command or future service manager from
overriding local-development configuration.

For example, even if `.env` contains the normal development port, this command's
test address wins because it exists before `dotenv()` runs:

```bash
HOME_CLOUD_API_BIND_ADDRESS=127.0.0.1:18080 \
HOME_CLOUD_LOG_FILTER=home_cloud_api=info \
cargo run -p home-cloud-api
```

### Allow only a missing `.env`

Local `.env` is convenient but must not be mandatory. A future systemd service
can supply variables directly to the process without placing `.env` in its
working directory.

Handle “file not found” as an allowed case, but return other errors so malformed
or unreadable configuration is not silently ignored:

```rust
fn load_local_dotenv() -> Result<(), dotenvy::Error> {
    match dotenvy::dotenv() {
        Ok(_) => Ok(()),
        Err(error) if error.not_found() => Ok(()),
        Err(error) => Err(error),
    }
}
```

The startup order is then:

```rust
load_local_dotenv()?;
let config = Config::from_env()?;
```

If `.env` is absent but all required process variables were exported, startup
continues. If both sources omit a required value, `Config::from_env()` reports
the missing variable. Calling `dotenv().ok()` also allows a missing file, but it
silently discards every other dotenv error as well, which makes configuration
mistakes harder to diagnose.

## The storage preparation block

Run this once from the repository root in the same SSH terminal that will run the
following diagnostic commands:

```bash
# Run from the Home Cloud repository root.
set +x
source .env

MOUNT="$HOME_CLOUD_STORAGE_MOUNT"
MEDIA="$HOME_CLOUD_MEDIA_ROOT"
SOURCE="$(findmnt -n -o SOURCE --mountpoint "$MOUNT")"
```

- `cd` selects the repository so `.env` can be found.
- `set +x` prevents the shell from echoing expanded commands and private values.
- `source .env` loads local configuration into this terminal.
- `MOUNT` and `MEDIA` create shorter names.
- `findmnt` discovers which block-device partition provides the configured mount.

This block only reads configuration and mount information. It does not mount,
unmount, repair, create, or delete anything.

## Small checks

Confirm that configuration loaded without displaying its value:

```bash
test -n "$MOUNT" && echo "Storage mount configuration loaded"
test -n "$MEDIA" && echo "Media root configuration loaded"
test -n "$SOURCE" && echo "Mounted storage device found"
```

If the third message does not appear, stop: the configured storage filesystem was
not found at that mount point.

## Common mistakes

- Opening a new terminal and expecting the old shell variables to still exist.
- Running `cat .env`, `env`, or `set` and accidentally displaying private values.
- Typing `$MOUNT` inside single quotes, which prevents variable expansion.
- Assuming a command failed merely because successful variable assignment printed
  no output.
- Duplicating parsing logic in `from_env()` and in test-only constructors instead
  of delegating both through one lookup-based implementation.
- Changing process-global environment variables inside parallel tests and
  creating order-dependent failures.
- Thinking `from_lookup` means production uses fake configuration. Production
  still supplies `std::env::var`; only the raw-value provider is replaceable.
- Assuming `source .env` automatically exports ordinary assignments to child
  processes.
- Using `dotenv_override()` and unexpectedly replacing a regression or service
  override with the local `.env` value.
- Using `dotenv().ok()` and accidentally ignoring malformed or unreadable `.env`
  files instead of ignoring only the missing-file case.

## Questions to check your understanding

1. Which method owns parsing and validation: `from_env` or `from_lookup`?
2. What function does production pass to `from_lookup`?
3. Why is a closure returning fixed values safer than changing the real process
   environment in a test?
4. Does the lookup function return a finished `Config` or only raw strings?
5. Why must `dotenv()` run before `Config::from_env()`?
6. Why does an exported regression value win over the value in `.env`?
7. What should happen when `.env` is missing and required process variables are
   already exported?

## Related project documents

- [Feature 0001: Backend skeleton](../features/0001-backend-skeleton.md)
- [Network bind addresses](0004-network-bind-address.md)
