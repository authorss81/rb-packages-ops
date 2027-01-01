# web_forwarded_parse

A strict pure Redblue parser for RFC 7239 `Forwarded` and the legacy
`X-Forwarded-For` header. It also reads `X-Forwarded-Proto` and
`X-Forwarded-Host` values, validates IP literals, and selects a client address
only through an explicit trusted-proxy policy.

No capabilities, filesystem access, network access, or host-language calls are
required.

## Import

```redblue
import web_forwarded_parse
```

The package ships `modules/web_forwarded_parse.rbl`, which resolves
`import web_forwarded_parse` when tests or programs run from the package root.

## API

### `parse_forwarded(value)`

Parses one or more RFC 7239 `Forwarded` header values. An optional
`Forwarded:` label is removed. Returns a list of hop records in header order,
or `nothing` when the header is empty, malformed, has duplicate parameters, or
exceeds the parser bounds.

Each hop record exposes `for_raw`, `for_ip`, `for_port`, `for_port_text`,
`identifier`, `ip`, `address`, `port`, `obfuscated`, `kind`, `by`, `by_ip`,
`by_port`, `host`, `proto`, `params`, and `valid`. The raw `for` value is also
available through `collections.field(hop, "for")` because `for` is a reserved
word in Redblue.

```redblue
set hops to web_forwarded_parse.parse_forwarded("for=192.0.2.60;proto=https, for=\"[2001:db8::1]:4711\"")
hops[0].for_ip       // "192.0.2.60"
hops[0].proto        // "https"
hops[1].for_ip       // "2001:db8::1"
hops[1].for_port     // 4711
```

Parameter names are matched case-insensitively. Values may be tokens or quoted
strings; quoted strings lose their quotes and backslash escapes. Only IP
literals, `unknown`, and underscore-prefixed obfuscated identifiers are accepted
in `for` and `by` nodes. A hostname in a `for` node is rejected.

### `parse_x_forwarded_for(value)`

Parses the legacy comma-separated `X-Forwarded-For` header into a list of
address or identifier strings, or returns `nothing` when any hop is empty,
malformed, or over the parser bounds.

```redblue
web_forwarded_parse.parse_x_forwarded_for("192.0.2.60, 2001:db8::1")
// ["192.0.2.60", "2001:db8::1"]
```

### `parse_x_forwarded_proto(value)` and `parse_x_forwarded_host(value)`

Parse the legacy `X-Forwarded-Proto` and `X-Forwarded-Host` headers into lists.
An optional header label is removed, quoted values are unescaped, protocol
tokens are validated, and hosts must be valid domains, IP literals, or bracketed
IPv6 literals with an optional port. Malformed or empty values return `nothing`.

### `validate_ip_literal(value)`

Returns `yes` only for a bare canonical IPv4 or IPv6 literal. Brackets, ports,
zone identifiers, leading-zero IPv4 octets, and whitespace are rejected.

### `first_hop(value)`

Returns the leftmost address or identifier in a `Forwarded` or
`X-Forwarded-For` value, or `nothing` when the chain is invalid.

### `client_ip(source, trusted_proxies, options)`

Selects the client address from a header value, a list of header values, a
record containing `forwarded` or `x_forwarded_for`, or an already parsed hop
list. Without a trusted-proxy policy the leftmost hop is returned. With a
policy the nearest hop must be trusted, then the first untrusted hop walking
left is the client. An untrusted nearest hop fails closed.

`trusted_proxies` may be a single IP, a comma-separated string, a list of IPs,
or a list of CIDR ranges. IPv4 CIDR ranges and IPv6 CIDR ranges are supported.
The same policy may be supplied as `trusted_proxies`, `trusted`, `proxies`, or
`policy` in an options record.

```redblue
web_forwarded_parse.client_ip("192.0.2.60, 10.0.0.7", ["10.0.0.0/8"])
// "192.0.2.60"

web_forwarded_parse.client_ip("192.0.2.60, 10.0.0.7", ["203.0.113.0/24"])
// nothing
```

### `trusted_chain(chain, trusted_proxies, options)`

The explicit-policy form of `client_ip`. It returns the selected client address
or identifier, or `nothing` when the chain is malformed or the nearest hop is
not covered by the trusted-proxy policy.
