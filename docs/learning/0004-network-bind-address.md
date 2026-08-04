# Network bind addresses

## Why this came up

The Home Cloud API needs `HOME_CLOUD_API_BIND_ADDRESS` before Axum can start its
HTTP server. A bind address determines where the server listens for incoming
network connections.

## Mental model

A bind address is normally an **IP address plus a port**, such as:

```text
127.0.0.1:8080
```

The IP selects a network interface or group of interfaces on the server. The
port selects one listening application on those interfaces.

When the Rust backend binds a `TcpListener`, it asks the operating system:

> Deliver TCP connections arriving at this IP and port to this process.

The operating system rejects the bind when, for example, another process already
uses the address, the address is unavailable on this host, or the process lacks
the required permission.

## Common address choices

### `127.0.0.1:8080`: IPv4 loopback only

Only programs running on the same server can connect. Traffic never arrives
from Wi-Fi or another device.

This is the initial Feature 0001 choice because the backend skeleton only needs
local testing. A phone cannot use this address: on a phone, `127.0.0.1` means the
phone itself, not the Home Cloud server.

### `0.0.0.0:8080`: every IPv4 interface

The process listens on all current IPv4 interfaces, potentially including
loopback, Wi-Fi, and Ethernet. `0.0.0.0` is a server binding instruction, not the
destination address a client normally enters.

Listening on every interface does not automatically create router port
forwarding, but it broadens local exposure and must be combined with deliberate
host-firewall rules.

### A specific LAN address and port

Binding to a particular LAN address accepts traffic only through the interface
that owns that address. This is narrower than `0.0.0.0`, but startup fails if the
address is not currently assigned—for example, after a network change.

### IPv6 addresses

IPv6 addresses use brackets when combined with a port:

```text
[::1]:8080
[::]:8080
```

`::1` is IPv6 loopback, while `::` means all IPv6 interfaces. Whether an IPv6
listener also accepts IPv4 connections is operating-system and socket-option
dependent, so the application should not rely on that implicitly.

## How it applies to Home Cloud

The backend parses the configured text into Rust's `std::net::SocketAddr` before
starting the listener:

```rust
let address: std::net::SocketAddr = value.parse()?;
let listener = tokio::net::TcpListener::bind(address).await?;
```

For Feature 0001, the private local configuration uses loopback:

```dotenv
HOME_CLOUD_API_BIND_ADDRESS=127.0.0.1:8080
```

This permits commands on the Ubuntu server to call the API while keeping the
unfinished HTTP service unavailable to phones and other LAN devices.

The intended later architecture places a LAN-facing HTTPS reverse proxy such as
Caddy in front of the API. In that arrangement:

```text
Phone -> Caddy on the LAN -> Rust API on loopback
```

The phone connects to the server's LAN hostname or address, not to the API's
loopback bind address. The exact deployment and TLS configuration remain later
feature decisions.

## Bind address versus firewall

Binding and firewall policy are separate controls:

- the bind address determines which interfaces the process listens on;
- UFW determines which received traffic the host permits;
- router configuration determines whether outside networks can reach the host.

A firewall rule cannot make a loopback-only process listen on Wi-Fi. Conversely,
a process bound to all interfaces may still be blocked by UFW. Home Cloud uses
both narrow binding and default-deny firewall policy rather than treating either
one as the only security boundary.

## Common mistakes

- Giving a phone `127.0.0.1` and expecting it to reach the server.
- Treating `0.0.0.0` as the URL clients should use.
- Assuming binding to all interfaces also opens UFW or router forwarding.
- Hard-coding a private LAN address into committed source code.
- Confusing the API's internal listening port with the later public HTTPS port.
- Logging private bind values in committed test output or public documentation.

## Questions to check your understanding

1. If the API binds to `127.0.0.1:8080`, can a phone on Wi-Fi call it directly?
2. What does the IP part select, and what does the port part select?
3. Why might binding to one specific LAN address fail after a network change?
4. If UFW allows a port, will that make a loopback-only listener LAN-accessible?
5. In the proposed proxy arrangement, which process faces the LAN?

## Related project documents

- [Feature 0001: Backend skeleton](../features/0001-backend-skeleton.md)
- [Architecture overview](../architecture/overview.md)
- [Repository and source-code layout](../architecture/repository-layout.md)
- [Local configuration](../config/README.md)
