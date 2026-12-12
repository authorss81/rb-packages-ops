# net_socket_addr

Pure-Redblue helpers for parsing and formatting `host:port` socket addresses.
IPv4, hostnames, bracketed IPv6 literals, and scoped IPv6 zone identifiers such
as `fe80::1%eth0` are supported. The structural split and join functions follow
Go's `net.SplitHostPort` and `net.JoinHostPort` behavior.

## API

### `split_host_port(hostport)`

Splits `host:port` into a record with `host` and `port` text fields. IPv6 hosts
must be bracketed. The port is returned as text exactly as written, including a
possible empty value; use `parse_socket_addr` for strict numeric validation.

```redblue
set parts to net_socket_addr.split_host_port("[::1]:8080")
say parts.host // ::1
say parts.port // 8080
```

Unbracketed IPv6 addresses such as `::1:8080` are rejected.

### `parse_socket_addr(address)`

Strictly parses a socket address into a record with a text `host` and an integer
`port`. The port must be a decimal number from `0` through `65535` with no sign,
whitespace, fraction, or hexadecimal notation. Zone identifiers are preserved.

```redblue
set address to net_socket_addr.parse_socket_addr("[fe80::1%eth0]:443")
say address.host // fe80::1%eth0
say address.port // 443
```

### `join_host_port(host, port)`

Combines a host and port. Brackets are added exactly when the host contains a
colon.

```redblue
say net_socket_addr.join_host_port("example.com", "80")      // example.com:80
say net_socket_addr.join_host_port("::1", "8080")            // [::1]:8080
say net_socket_addr.join_host_port("fe80::1%eth0", "443")    // [fe80::1%eth0]:443
```

### `format_socket_addr(address)`

Formats a parsed record or a two-item `[host, port]` pair. Invalid shapes return
`nothing`.

```redblue
say net_socket_addr.format_socket_addr({host: "::1", port: 8080}) // [::1]:8080
```

### `is_valid_port(value)`

Returns `yes` for decimal port text or whole numbers in `0` through `65535`.
Leading zeros are accepted. Signs, whitespace, fractions, service names, and
out-of-range values return `no`.

### `normalize_host(value)`

Trims surrounding ASCII whitespace, removes one matching pair of IPv6 brackets,
lowercases the address portion, and preserves the zone identifier after `%`.
Interior whitespace and mismatched brackets return `nothing`.

## Tests

```bash
rb test tests/net_socket_addr_test.rbl
```

## Attribution

The structural split and join behavior is modeled on Go's `net` package
(BSD-3-Clause). The implementation is original pure Redblue.

## License

MIT
