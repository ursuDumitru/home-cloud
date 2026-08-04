# Local configuration

The committed [.env.example](.env.example) defines the configuration variable
names without containing installation-specific values.

Create the private root configuration from the repository root:

```bash
cp docs/config/.env.example .env
```

Populate `.env` locally. It is ignored by Git and must never be pasted into public
issues, logs, screenshots, or documentation. An empty value means the component
is not configured yet; agents must not invent credentials or paths to fill it.

The current variables cover host identity, network identity, persistent storage,
database access, and authentication secrets. Application startup should later
validate only the variables required by the component being started.

## API process configuration

`HOME_CLOUD_API_BIND_ADDRESS` is required by the API process and must be a valid
IP address and port. Feature 0001 uses a loopback address so the unfinished API
is reachable only from the server itself.

`HOME_CLOUD_LOG_FILTER` is optional. A missing or blank value uses
`home_cloud_api=info,tower_http=info`, while a nonempty value must be a valid
`tracing-subscriber` filter. Exported process variables take precedence over the
ignored local `.env`, allowing regression tests and future service configuration
to override development values.

The API accepts a missing `.env` when its required values are already supplied
through the process environment. Malformed or unreadable `.env` files remain
startup errors rather than being silently ignored.
