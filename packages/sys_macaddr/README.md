# sys_macaddr

Pure Redblue parsing, validation, normalization, and formatting for 48-bit MAC
addresses and 64-bit EUI identifiers. No FFI, native shims, or external
processes are used.

## Supported notation

- Colon-separated: `00:1a:2b:3c:4d:5e`, `00:1a:2b:3c:4d:5e:6f:70`
- Hyphen-separated: `00-1a-2b-3c-4d-5e`, `00-1a-2b-3c-4d-5e-6f-70`
- Cisco dotted: `001a.2b3c.4d5e`, `001a.2b3c.4d5e.6f70` (four hex digits per group;
  four groups are a deliberate, documented EUI-64 extension beyond Cisco's
  conventional MAC-48 dot notation)
- Bare hexadecimal: `001A2B3C4D5E`, `001A2B3C4D5E6F70`

All accepted inputs normalize to lowercase colon-separated text. The separator
style must be consistent, every group must have the same width, and the result
must contain exactly six or eight octets. Colon and hyphen notations use
two-digit octet groups; dot notation is restricted to Cisco four-digit groups.
Text longer than 23 characters is rejected with `invalid_length` before any
separator scan or split.

## API

The documented public API is:

`parse_mac`, `format_mac`, `normalize_mac`, `to_bytes`, `try_parse`,
`parse_result`, `classify`, `is_multicast`, `is_local`, `is_unicast`,
`is_broadcast`, `is_zero`, `is_eui48`, `is_eui64`, `equal_mac`, `equal`,
`equal_constant_time`, `equal_octets_constant_time`,
`equal_normalized_constant_time`.

### `parse_mac(value)`

Parses a textual MAC/EUI address or a list of 6 or 8 octets and returns its
canonical lowercase colon-separated form. Raises a catchable runtime error for
invalid input.

```redblue
expect M.parse_mac("00:1A:2B:3C:4D:5E") to be "00:1a:2b:3c:4d:5e"
expect M.parse_mac([0, 26, 43, 60, 77, 94]) to be "00:1a:2b:3c:4d:5e"
```

### `normalize_mac(value)`

Alias for `parse_mac`; returns canonical text. Like `parse_mac`, it accepts
either textual notation or a list of octets.

### `try_parse(value)` and `parse_result(value)`

`try_parse` returns canonical text for valid input and `nothing` for invalid
input. Both accept the same text or octet-list representations as every other
parser, formatter, byte converter, classifier, and equality helper in this
package. `parse_result` never raises: it catches the complete failure taxonomy
through an untyped guard, normalizes unexpected failures to
`code: "internal_error"`, and returns a structured record so malformed input is
never conflated with a false or missing value:

- success: `{ok: yes, value: "00:1a:2b:3c:4d:5e", code: nothing, detail: nothing, error: nothing}`
- failure: `{ok: no, value: nothing, code: "invalid_hex", detail: "...", error: "..."}`

Every failure record has exactly the five fields
`{ok, value, code, detail, error}` with
`error == "sys_macaddr: " + code + ": " + detail`. Codes are restricted to the
package allowlist. Error details are escaped exactly once and capped at 80
characters using whole-token escape truncation.

```redblue
expect M.try_parse("001A.2B3C.4D5E") to be "00:1a:2b:3c:4d:5e"
expect M.try_parse("not-a-mac") to be nothing
set result to M.parse_result("not-a-mac")
expect result.ok to be no
expect result.code to be "invalid_hex"
```

### `format_mac(value)`

Accepts either textual notation or a list of 6 or 8 octets and returns canonical
lowercase colon-separated text.

```redblue
expect M.format_mac([0, 26, 43, 60, 77, 94]) to be "00:1a:2b:3c:4d:5e"
```

### `to_bytes(value)`

Accepts textual notation or an octet list and returns the underlying byte list.

```redblue
expect M.to_bytes("001A.2B3C.4D5E") to be [0, 26, 43, 60, 77, 94]
```

### `is_multicast(value)`

Returns `yes` when the least-significant bit of the first octet (the I/G bit) is
set. Returns `no` for malformed input.

```redblue
expect M.is_multicast("ff:ff:ff:ff:ff:ff") to be yes
expect M.is_multicast("00:00:00:00:00:00") to be no
```

### `is_local(value)`

Returns `yes` when the second least-significant bit of the first octet (the U/L
bit) is set, meaning locally administered. Returns `no` for malformed input.

```redblue
expect M.is_local("02:1a:2b:3c:4d:5e") to be yes
expect M.is_local("00:00:00:00:00:00") to be no
```

### Additional helpers

- `is_unicast(value)` recognizes valid addresses whose I/G bit is clear. The
  all-zero address is reported as unicast by that bit-level I/G definition (it
  is neither multicast nor local), although it is not a usable assigned unicast
  identifier; use `is_zero` to distinguish it from ordinary unicast addresses.
- `is_broadcast(value)` recognizes the 48-bit broadcast MAC
  `ff:ff:ff:ff:ff:ff`. An eight-octet all-ones EUI-64 value is not a broadcast
  address.
- `is_zero(value)` recognizes all-zero addresses.
- `is_eui48(value)` and `is_eui64(value)` report the parsed width.
- `equal_mac(left, right)` compares canonical octets rather than raw text, so
  differently formatted text or octet lists for the same address compare
  equal. It returns `no` for malformed inputs and never raises. It is
  two-valued, so malformed input is indistinguishable from a valid mismatch;
  call `parse_result` first when invalid-vs-unequal matters. It is
  variable-time and early-returning.
- `equal_octets_constant_time(left, right)` is the strict numeric-octet
  constant-time comparator. It accepts only 6- or 8-element lists whose
  elements are numeric octets in `0..255` (exact whole numbers; non-finite,
  fractional, boolean, text, and decimal values are rejected as `no`).
  Shape/type validation and normalization happen before the fixed
  eight-iteration branchless arithmetic fold that accumulates width and byte
  differences; there are no per-byte early returns. Rejecting decimal octets
  keeps value-dependent decimal normalization out of the constant-time path.
- `equal_constant_time(left, right)` is the strict numeric-octet alias of
  `equal_octets_constant_time`; it also rejects text and decimal octets with
  `no`.
- `equal_normalized_constant_time(left, right)` is the convenience wrapper for
  public text or octet-list forms: it parses/normalizes each input first
  (variable-time and early-returning on invalid input, accepting exact whole
  decimals in the normalization step) and then calls
  `equal_octets_constant_time` on the resulting numeric octets. It is
  two-valued (`no` for malformed input and for a valid mismatch); use
  `parse_result` to distinguish malformed input from a mismatch; for secret
  inputs parse separately and call `equal_octets_constant_time` on the octets.
- `equal` is deprecated and remains only as a variable-time,
  backwards-compatible alias for `equal_mac`.
- `classify(value)` is tri-state: malformed input returns `nothing` (distinct
  from a valid negative flag), valid input returns a record with `ok`, `kind`
  (`"mac48"` or `"eui64"`), `octets`, `multicast`, `unicast`, `local`,
  `locally_administered`, `universally_administered`, `broadcast`, `zero`,
  `eui48`, and `eui64` fields.

```redblue
expect M.equal_mac("00-1A-2B-3C-4D-5E", "001a.2b3c.4d5e") to be yes
expect M.equal_mac([0, 26, 43, 60, 77, 94], "00:1a:2b:3c:4d:5e") to be yes
```

`equal_mac` and the deprecated `equal` alias are variable-time comparisons
intended only for public MAC/EUI identifiers. Do not use them for secrets,
tokens, or authentication values. For constant-time comparison, pass
prevalidated numeric octets to `equal_octets_constant_time` (or use
`equal_normalized_constant_time` only when parsing timing on public input is
acceptable), or use a comparison primitive from a dedicated crypto package.

## Errors and limits

Validation failures raise catchable runtime errors with stable structured
prefixes:

- `sys_macaddr: invalid_type: ...`
- `sys_macaddr: empty_input: ...`
- `sys_macaddr: invalid_length: ...`
- `sys_macaddr: invalid_group: ...`
- `sys_macaddr: mixed_separator: ...`
- `sys_macaddr: invalid_hex: ...`
- `sys_macaddr: invalid_byte: ...`
- `sys_macaddr: out_of_range: ...`
- `sys_macaddr: internal_error: ...` (unexpected internal failure normalized by
  the structured guard/record path)

Surrounding whitespace, mixed separators, wrong octet counts, non-hexadecimal
nibbles, inconsistent group lengths, non-integer bytes, booleans, and values
outside `0..255` are rejected. Non-throwing classifiers return `no` for
malformed input.

Text inputs longer than the maximum supported notation (23 characters) are
rejected with `invalid_length` before any separator scan or split, so
megabyte-scale inputs cannot stall parsing. User-controlled fragments echoed in
error messages use a strict allowlist: only ASCII letters, digits, and `._-+/`
remain literal, while every other byte — including space, controls, backslash,
quotes, colons, shell metacharacters, and the cross-format delimiters
``% [ ] { } , = | ; ' ` $`` — is escaped as a printable `\xNN` sequence. Input
text and bytes are bounded to 80 before byte allocation, and structured error
details are additionally truncated only at whole escape-token boundaries, so a
bounded detail can never end in a dangling backslash or partial `\xNN` token.
The throwing failure path applies the same escaping and 80-character whole-token
cap as structured records. Escaped details are delimiter-safe for JSON, line
logs, CSV, logfmt, and shell-delimited output; consumers should still prefer
structured JSON fields and avoid raw shell evaluation.

Decimal octets are validated from exact whole-number comparisons rather than a
rounded host float, so high-precision values such as
`255.000000000000000001` are rejected instead of silently accepted. Decimal
magnitude (`0..255`), tiny nonzero fractions, and whole-number status are
bounded before `decimal.to_text` conversion, and only the bounded integer value
is converted to text, so hostile scale/exponent inputs cannot force huge text
allocation. Unordered/NaN decimals and non-finite values fail closed.
Insignificant leading integer and trailing fractional zeros are stripped before
the length and 38-digit significant caps, so exact whole values with zero
padding are still accepted, and negative-zero decimals normalize to integer
`0`. Numeric (IEEE-754 double) octets are accepted only when the represented
double is already an exact whole number; use decimal inputs for exact
high-precision validation.

Rejection paths abort through one explicit fail-closed path (`_sm_raise` and
`_sm_fail_record`) that forces a guaranteed non-returning runtime failure by
converting `"x" + message` with `to_number`, then routing to the independent
`_sm_fail_closed` primitive chain (type-invalid `text.slice` on `nothing`,
`math.floor(nothing)`, and a second non-numeric conversion). If a future host
makes `to_number` return `NaN` instead of raising, the independent primitives
still abort before a coerced number can be returned; the final text marker is
never a number. No assertion machinery or removable guard is used.
Regression tests prove that code after the abort call is unreachable, that
returned values are never numbers, and that sentinel state stays unchanged
across every throwing public entry point.
The internal decimal text normalizer rejects a trailing decimal point (for
example `"1."`), keeping plain-decimal grammar strict.
Internal validation cores (`_sm_text_validate_core` and
`_sm_bytes_validate_core`) are wrapped in guarded result handling so direct
callers cannot escape with a raw host exception, and internal conversion
helpers enforce post-condition checks on octet counts, octet ranges, and
canonical lowercase hexadecimal output. All module-level state is declared
`constant`.

## Module privacy and public contract

Redblue v0.19 treats the module `export` list as advisory rather than a runtime
access boundary: `_sm_*` helpers remain reachable if imported directly even
though they are not in the export list. They are unsupported implementation
details, not part of the package contract, and there are no test-only seams.
The package test suite deliberately exercises only the documented public API
above, including deterministic property/fuzz tests for random byte strings,
random octet lists, random decimal scales, and public error contracts. The
`export` list documents the supported public surface; do not call `_sm_*`
helpers, rely on their signatures, or treat them as stable.

Structured error details are sanitized error text, not filesystem paths or
identifiers; consumers must not use `detail` as a path or filename.

## Verification

```sh
for test_file in packages/sys_macaddr/tests/*.rbl; do
    rb test "$test_file"
done
../ops-core/verify.sh sys_macaddr
```

## Attribution

The API is informed by IEEE 802 MAC/EUI terminology, Go `net.ParseMAC`
(BSD-3-Clause), the Rust `eui48` crate (MIT OR Apache-2.0), Python `netaddr`
(BSD-3-Clause), and the npm `macaddr` package (MIT). The implementation is
original pure Redblue.
