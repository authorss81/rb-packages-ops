# net_netmask — Hardening Ledger

Package: `packages/net_netmask` (pkg-net-266)
Concept: `net_net_netmask`

Scope: IPv4 netmask, wildcard mask, and CIDR prefix conversion with contiguous
bit validation. The implementation is pure Redblue (`.rbl`) with no FFI,
native shims, placeholders, or external processes.

## API

- `netmask_to_cidr(mask)`
- `cidr_to_netmask(prefix)`
- `wildcard_to_netmask(wildcard)`
- `netmask_to_wildcard(mask)`
- `is_valid_netmask(mask)`
- `cidr_host_count(prefix)`

Masks are parsed as strict canonical dotted decimal. Signs, whitespace, leading
zeros, missing/extra octets, octets above 255, non-ASCII digits, and other
malformed text are rejected with descriptive runtime errors. Netmasks must be a
contiguous run of one bits followed by zero bits; wildcard masks must be the
inverse. Prefixes outside 0 through 32 and non-whole numeric values are
rejected. `/0` maps to `0.0.0.0` and `/32` to `255.255.255.255`, and both
round-trip without loss.

## Hardening added

`tests/net_netmask_hardening_test.rbl` adds four tests:

- full usable-host-count formula sweep for prefixes 0 through 30 plus the
  RFC 3021 `/31` and host `/32` boundaries;
- extended malformed netmask matrix covering padded, signed, leading-zero,
  oversized-octet, wrong-arity, wrong-separator, CIDR-suffixed, IPv6-like,
  exponent, hex, and overlong text across both netmask conversions;
- additional non-contiguous wildcard rejection cases;
- exact descriptive-error checks for non-text masks, wrong octet counts,
  leading zeros, non-contiguous wildcards, fractional prefixes, and
  out-of-range prefixes.

Existing implementation and original 10 tests are preserved unchanged.

## Verification

- `rb test packages/net_netmask/tests/net_netmask_test.rbl`: 10/10 passing, exit 0.
- `rb test packages/net_netmask/tests/net_netmask_hardening_test.rbl`: 4/4 passing, exit 0.
- `bash ops-core/verify.sh net_netmask target-repo`: exit 0,
  `[PASS] Package 'net_netmask' passed delta verification (2 test file(s)).`
- `rb lint` on the source and both test files: exit 0 with no warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.
