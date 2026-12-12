# data_ipv4_parse

Pure-Redblue strict parser, formatter, and classifier for IPv4 dotted-quad
addresses. The package implements RFC 791 notation with no native
dependencies, FFI shims, or external processes.

An address is represented as a list of four decimal octets, each from `0` to
`255`, in network order. Parsing is intentionally strict: text must contain
exactly four dot-separated octets with ASCII decimal digits and no leading
zeros, signs, or surrounding whitespace.

## API

### `ipv4_parse(text)`

Parses canonical dotted-quad text into a four-element octet list.

```redblue
say data_ipv4_parse.ipv4_parse("192.168.1.1")
// [192, 168, 1, 1]

say data_ipv4_parse.ipv4_parse("0.0.0.0")
// [0, 0, 0, 0]
```

Invalid input raises a catchable package error whose message names the failing
octet. This example leaves the current test or caller without a panic:

```redblue
try
    data_ipv4_parse.ipv4_parse("192.168.01.1")
catch problem of Runtime
    say problem.message
    // data_ipv4_parse: octet 3 must not have leading zeros
end
```

### `ipv4_format(value)`

Formats a parsed octet list, or re-canonicalizes valid text, as dotted-quad
text.

```redblue
say data_ipv4_parse.ipv4_format([192, 168, 1, 1]) // 192.168.1.1
say data_ipv4_parse.ipv4_format("10.0.0.1")       // 10.0.0.1
```

### `ipv4_to_int(value)`

Converts canonical text, a four-octet list, or an existing 32-bit integer to an
unsigned 32-bit big-endian integer.

```redblue
say data_ipv4_parse.ipv4_to_int("0.0.0.0")         // 0
say data_ipv4_parse.ipv4_to_int("255.255.255.255") // 4294967295
say data_ipv4_parse.ipv4_to_int("192.168.1.1")     // 3232235777
```

### `ipv4_from_int(value)`

Renders an unsigned 32-bit integer as canonical dotted-quad text.

```redblue
say data_ipv4_parse.ipv4_from_int(0)           // 0.0.0.0
say data_ipv4_parse.ipv4_from_int(3232235777)  // 192.168.1.1
say data_ipv4_parse.ipv4_from_int(4294967295)  // 255.255.255.255
```

### `ipv4_is_valid(text)`

Returns `yes` only for canonical dotted-quad text and `no` for every other
value.

```redblue
say data_ipv4_parse.ipv4_is_valid("192.168.1.1") // yes
say data_ipv4_parse.ipv4_is_valid("192.168.01.1") // no
say data_ipv4_parse.ipv4_is_valid(" 1.2.3.4 ")    // no
```

### `ipv4_is_private(value)`

Returns `yes` for RFC 1918 private ranges (`10.0.0.0/8`, `172.16.0.0/12`, and
`192.168.0.0/16`) and for loopback (`127.0.0.0/8`) and link-local
(`169.254.0.0/16`) addresses. It returns `no` for public addresses and invalid
input.

```redblue
say data_ipv4_parse.ipv4_is_private("10.0.0.1")    // yes
say data_ipv4_parse.ipv4_is_private("172.16.5.4")  // yes
say data_ipv4_parse.ipv4_is_private("192.168.0.1") // yes
say data_ipv4_parse.ipv4_is_private("8.8.8.8")     // no
```

### Additional classifiers

`ipv4_is_loopback`, `ipv4_is_link_local`, `ipv4_is_multicast`,
`ipv4_is_broadcast`, and `ipv4_is_unspecified` accept the same address forms
and return `yes` or `no`.

```redblue
say data_ipv4_parse.ipv4_is_loopback("127.0.0.1")    // yes
say data_ipv4_parse.ipv4_is_link_local("169.254.1.1") // yes
say data_ipv4_parse.ipv4_is_multicast("224.0.0.1")   // yes
say data_ipv4_parse.ipv4_is_broadcast("255.255.255.255") // yes
say data_ipv4_parse.ipv4_is_unspecified("0.0.0.0")   // yes
```

### Special-purpose range classifiers

`ipv4_is_shared` recognizes RFC 6598 shared address space (`100.64.0.0/10`),
`ipv4_is_documentation` recognizes the three RFC 5737 documentation networks,
`ipv4_is_benchmark` recognizes RFC 2544 benchmarking space (`198.18.0.0/15`),
`ipv4_is_reserved` recognizes the RFC 1112 reserved block (`240.0.0.0/4`),
`ipv4_is_as112` recognizes the AS112 IPv4 blocks (`192.31.196.0/24` and
`192.175.48.0/24`), and `ipv4_is_amt` recognizes the AMT block
(`192.52.193.0/24`). `ipv4_is_global` returns `yes` only for ordinary globally
routable unicast addresses, excluding every special-purpose block above as
well as the `0.0.0.0/8`, loopback, link-local, private, multicast, and
`192.88.99.0/24` ranges.

```redblue
say data_ipv4_parse.ipv4_is_shared("100.64.0.1")        // yes
say data_ipv4_parse.ipv4_is_documentation("203.0.113.9") // yes
say data_ipv4_parse.ipv4_is_benchmark("198.18.0.1")      // yes
say data_ipv4_parse.ipv4_is_reserved("240.0.0.1")        // yes
say data_ipv4_parse.ipv4_is_as112("192.31.196.1")        // yes
say data_ipv4_parse.ipv4_is_amt("192.52.193.1")          // yes
say data_ipv4_parse.ipv4_is_global("8.8.8.8")            // yes
```

### `ipv4_class(value)`

Returns the RFC 791 classful label (`"A"` through `"E"`) for an address or
integer, and raises a catchable error for invalid values.

```redblue
say data_ipv4_parse.ipv4_class("10.0.0.1")        // A
say data_ipv4_parse.ipv4_class("172.16.5.4")      // B
say data_ipv4_parse.ipv4_class("192.168.1.1")     // C
say data_ipv4_parse.ipv4_class("224.0.0.1")       // D
say data_ipv4_parse.ipv4_class("240.0.0.1")       // E
```

### `ipv4_try_class(value)`

Non-throwing class lookup. It returns the same label as `ipv4_class` for any
valid address form and `nothing` for malformed or unsupported values.

```redblue
say data_ipv4_parse.ipv4_try_class("192.168.1.1") // C
say data_ipv4_parse.ipv4_try_class("1.2.3")       // nothing
```

### Non-throwing helpers

`ipv4_try_parse`, `ipv4_try_to_int`, `ipv4_try_format`,
`ipv4_try_from_int`, and `ipv4_try_class` return the converted value for valid
input and `nothing` for every malformed or unsupported value. They never raise,
including for overlong text, non-finite numbers, unsupported value shapes, and
decimal values outside the unsigned 32-bit range.

```redblue
say data_ipv4_parse.ipv4_try_parse("192.168.1.1") // [192, 168, 1, 1]
say data_ipv4_parse.ipv4_try_parse("1.2.3")       // nothing
say data_ipv4_parse.ipv4_try_to_int("0.0.0.1")    // 1
say data_ipv4_parse.ipv4_try_to_int("bad")        // nothing
say data_ipv4_parse.ipv4_try_format([10, 0, 0, 1]) // 10.0.0.1
say data_ipv4_parse.ipv4_try_format("10.0.0.01")  // nothing
say data_ipv4_parse.ipv4_try_from_int(3232235777) // 192.168.1.1
say data_ipv4_parse.ipv4_try_from_int(4294967296) // nothing
```

### Strict RFC 1918 and registry helpers

`ipv4_is_rfc1918(value)` recognizes only the three RFC 1918 private blocks,
unlike `ipv4_is_private`, which also includes loopback and link-local space.
`ipv4_is_this_network`, `ipv4_is_ietf_protocol`, `ipv4_is_six_to_four`, and
`ipv4_is_limited_broadcast` expose the remaining RFC 6890 special-purpose
blocks. `ipv4_is_public` is an alias for `ipv4_is_global`, while
`ipv4_is_special` returns `yes` for every valid address that is not globally
routable and `no` for global or malformed values.

```redblue
say data_ipv4_parse.ipv4_is_rfc1918("10.0.0.1")         // yes
say data_ipv4_parse.ipv4_is_rfc1918("127.0.0.1")        // no
say data_ipv4_parse.ipv4_is_this_network("0.1.2.3")     // yes
say data_ipv4_parse.ipv4_is_ietf_protocol("192.0.0.9")  // yes
say data_ipv4_parse.ipv4_is_six_to_four("192.88.99.1")  // yes
say data_ipv4_parse.ipv4_is_limited_broadcast("255.255.255.255") // yes
say data_ipv4_parse.ipv4_is_special("10.0.0.1")          // yes
say data_ipv4_parse.ipv4_is_special("8.8.8.8")           // no
```

## Behaviour and edge cases

- Exactly four dot-separated octets are required.
- Each octet must be one to three ASCII decimal digits, with no leading zeros
  except for the single digit `0`.
- Every octet must be in the inclusive range `0` through `255`.
- Signs, spaces, tabs, newlines, hexadecimal forms, CIDR suffixes, and Unicode
  digits are rejected.
- Text longer than 15 characters is rejected before splitting in both the
  strict and non-throwing parsers, and non-finite or non-whole numeric values
  are rejected without leaking a non-finite result.
- Parsing errors are catchable and identify the one-based octet position.
- `ipv4_format`, `ipv4_to_int`, `ipv4_from_int`, and `ipv4_class` raise for
  invalid values.
- `ipv4_is_valid`, the classifiers, and the `try_*` helpers never raise.
- All 32-bit conversions are exact because every intermediate value is below
  `2^32`, well within the interpreter's exact integer range.

## Tests

Run from the package directory:

```bash
rb test tests/data_ipv4_parse_test.rb
rb test tests/data_ipv4_parse_hardening_test.rbl
rb test tests/data_ipv4_parse_slice2_edge_test.rbl
rb test tests/data_ipv4_parse_slice3_hardening_test.rbl
rb test tests/data_ipv4_parse_slice3_extra_test.rbl
rb test tests/data_ipv4_parse_slice3_regression_test.rbl
```

The extra suite sweeps every octet value in every position, exercises 32-bit
integer boundaries, expands the malformed-text matrix with control and Unicode
separators, checks exact failure messages for list and integer contexts, and
verifies classification parity across text, octet-list, and integer inputs. The
regression suite adds deterministic insertion/substitution fuzzing, exhaustive
per-position rejection axes, integer neighbourhoods, RFC 6890 neighbour checks,
simultaneous octet sweeps, and strided partition invariants for
`ipv4_is_special`.

## Attribution

The notation and range definitions follow RFC 791, RFC 1918, RFC 3927, and RFC
1112. The API and validation behaviour are informed by Go's `net/netip`
(BSD-3-Clause), Python's `ipaddress` module (PSF-2.0), Rust's
`std::net::Ipv4Addr` and the `ipnet` crate (MIT OR Apache-2.0), and POSIX
`inet_pton`. This package is an independent pure-Redblue reimplementation and
contains no upstream source code, FFI, or native shim.

## License

MIT
