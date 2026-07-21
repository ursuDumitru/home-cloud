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

