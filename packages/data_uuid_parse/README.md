# data_uuid_parse

Pure-Redblue UUID parsing, formatting, version detection, and nil checks. The
package follows the 128-bit layout standardized by RFC 9562 (which obsoletes
RFC 4122) and has no native dependencies, FFI shims, or external processes.

A UUID is represented as a list of sixteen byte values from `0` to `255`, in
network byte order. Text is accepted in several battle-tested forms:

- canonical 8-4-4-4-12 text: `00112233-4455-6677-8899-aabbccddeeff`
- compact 32-digit hex: `00112233445566778899aabbccddeeff`
- braced form: `{00112233-4455-6677-8899-aabbccddeeff}`
- RFC 8141 URN form: `urn:uuid:00112233-4455-6677-8899-aabbccddeeff`

Hex digits are case-insensitive. Only surrounding ASCII whitespace (space,
tab, LF, VT, FF, CR) is trimmed by the lenient default parser. Output is always
lowercase canonical text. The strict parser functions accept only canonical
text (optionally behind one `urn:uuid:` prefix) and perform no trimming.

## API

### `uuid_parse(text)`

Parses UUID text into a list of sixteen integer bytes. Malformed text and
non-text input return `nothing`.

```redblue
say data_uuid_parse.uuid_parse("00112233-4455-6677-8899-aabbccddeeff")
// [0, 17, 34, 51, 68, 85, 102, 119, 136, 153, 170, 187, 204, 221, 238, 255]

say data_uuid_parse.uuid_parse("{550e8400-e29b-41d4-a716-446655440000}")
// [85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0]

say data_uuid_parse.uuid_parse("not-a-uuid")
// nothing
```

### `uuid_parse_bytes(value)`

List-aware strict parser: accepts the same text forms as `uuid_parse` **and**
sixteen-element byte lists, returning a fresh list of sixteen integer bytes.
Malformed text or lists return `nothing`. Use this when a strict parse path is
needed for input that may already be a byte list; `uuid_parse` remains
text-only, while `uuid_is_valid` accepts both text and lists.

```redblue
say data_uuid_parse.uuid_parse_bytes([85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0])
// [85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0]
```

### `uuid_normalize(value)`

List-aware normalization to lowercase canonical 8-4-4-4-12 text, or `nothing`
for invalid input. Equivalent to `uuid_format` for accepted values.

### `uuid_parse_strict(value)` and `uuid_parse_bytes_strict(value)`

Strict RFC surface for trust boundaries. `uuid_parse_strict` accepts only exact
canonical 8-4-4-4-12 text (hex case-insensitive) or that same text behind a
single `urn:uuid:` prefix. `uuid_parse_bytes_strict` additionally accepts a
list of exactly sixteen plain whole numbers in `0..255`. Both reject compact
text, braces, `urn:uuid:{...}`, `urn:uuid:<compact>`, duplicate prefixes, every
kind of outer whitespace (including space, tab, CR, LF, VT, and FF), decimal
byte elements, and malformed shapes, returning `nothing`.

```redblue
say data_uuid_parse.uuid_parse_strict("urn:uuid:00112233-4455-6677-8899-aabbccddeeff")
// [0, 17, 34, 51, 68, 85, 102, 119, 136, 153, 170, 187, 204, 221, 238, 255]

say data_uuid_parse.uuid_parse_strict("00112233445566778899aabbccddeeff")
// nothing
```

### `uuid_normalize_strict(value)` and `uuid_is_valid_strict(value)`

`uuid_normalize_strict` renders the strict parse result as lowercase canonical
text or `nothing`. `uuid_is_valid_strict` is the matching predicate and returns
`yes` only when the strict text or canonical byte-list parse succeeds.

### `uuid_parse_canonical(value)` and `uuid_equal_strict(left, right)`

Strict trust-boundary defaults. `uuid_parse_canonical` runs the strict parse and
returns lowercase canonical text (or `nothing`), so validation and
normalization paths never fall back to the lenient hybrid dialect.
`uuid_equal_strict` strict-parses both operands first and then compares them
with `uuid_constant_time_equal`, returning `no` if either side is malformed.
Prefer these helpers over `uuid_format` / `uuid_equal` whenever input crosses a
trust boundary; the lenient family remains for legacy interoperability only.

```redblue
say data_uuid_parse.uuid_parse_canonical("URN:UUID:00112233-4455-6677-8899-AABBCCDDEEFF")
// 00112233-4455-6677-8899-aabbccddeeff

say data_uuid_parse.uuid_equal_strict("urn:uuid:00112233-4455-6677-8899-aabbccddeeff", "00112233-4455-6677-8899-aabbccddeeff")
// yes
```

### `uuid_is_canonical(value)`

Strict canonical validator: returns `yes` only for exact lowercase canonical
8-4-4-4-12 text with no surrounding whitespace, braces, URN prefix, compact
form, or uppercase hex. Every other value, including byte lists, returns `no`.

### `uuid_format(value)`

Formats text or a sixteen-byte list as lowercase canonical text. Every form
accepted by `uuid_parse` is also accepted here. Invalid input returns `nothing`.

```redblue
say data_uuid_parse.uuid_format("00112233445566778899AABBCCDDEEFF")
// 00112233-4455-6677-8899-aabbccddeeff

say data_uuid_parse.uuid_format([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
// 00000000-0000-0000-0000-000000000000
```

### `uuid_version(value)`

Returns the four-bit version number stored in the high nibble of byte 6. The
nil UUID and reserved layouts therefore return `0`; modern versions return
`1` through `8`. Invalid input returns `nothing`.

```redblue
say data_uuid_parse.uuid_version("f81d4fae-7dec-11d0-a765-00a0c91e6bf6") // 1
say data_uuid_parse.uuid_version("550e8400-e29b-41d4-a716-446655440000") // 4
say data_uuid_parse.uuid_version("886313e1-3b8a-5372-9b90-0c9aee199e5d") // 5
say data_uuid_parse.uuid_version("01890a5d-ac96-774b-bcce-b302099a8057") // 7
say data_uuid_parse.uuid_version("00000000-0000-0000-0000-000000000000") // 0
```

### `uuid_is_nil(value)`

Returns `yes` only when all 128 bits are zero. Any other valid UUID returns
`no`, and invalid input also returns `no`.

```redblue
say data_uuid_parse.uuid_is_nil("00000000-0000-0000-0000-000000000000") // yes
say data_uuid_parse.uuid_is_nil("550e8400-e29b-41d4-a716-446655440000") // no
say data_uuid_parse.uuid_is_nil("not-a-uuid") // no
```

### `uuid_is_max(value)`

Returns `yes` only for the RFC 9562 Max UUID, where all 128 bits are one.

```redblue
say data_uuid_parse.uuid_is_max("ffffffff-ffff-ffff-ffff-ffffffffffff") // yes
say data_uuid_parse.uuid_is_max("00000000-0000-0000-0000-000000000000") // no
```

### `uuid_is_valid(value)`

Returns `yes` for any text form accepted by `uuid_parse` or any valid
sixteen-byte list, and `no` for every other value.

```redblue
say data_uuid_parse.uuid_is_valid("550e8400-e29b-41d4-a716-446655440000") // yes
say data_uuid_parse.uuid_is_valid("550e8400e29b41d4a716446655440000") // yes
say data_uuid_parse.uuid_is_valid("550e8400-e29b-41d4-a716-44665544000G") // no
```

### `uuid_equal(left, right)`

Normalizes both arguments, then compares the sixteen bytes. Any accepted text
form or sixteen-byte list may be compared with any other accepted form. Returns
`yes` when both values are valid and equal, and `no` when they differ or either
value is invalid.

```redblue
say data_uuid_parse.uuid_equal("550e8400e29b41d4a716446655440000", "urn:uuid:550E8400-E29B-41D4-A716-446655440000") // yes
say data_uuid_parse.uuid_equal([85, 14, 132, 0, 226, 155, 65, 212, 167, 22, 68, 102, 85, 68, 0, 0], "550e8400-e29b-41d4-a716-446655440000") // yes
say data_uuid_parse.uuid_equal("550e8400-e29b-41d4-a716-446655440000", "not-a-uuid") // no
```

### `uuid_equal_bytes(left, right)`

Compares two accepted UUID values after normalization using all sixteen bytes
in a fixed iteration count with branchless difference accumulation. Returns
`yes` only when both values are valid and equal, otherwise `no`. Because
normalization parses text and decimal lists with content-dependent early exits,
this is a convenience comparator, not a constant-time primitive for untrusted
secrets. For authorization checks, parse first with the strict path and treat
`nothing` as a hard rejection, then use `uuid_constant_time_equal`.

### `uuid_constant_time_equal(left, right)`

Strict constant-time comparison. Both operands must already be canonical
sixteen-element byte lists of plain whole numbers in `0..255`; text, decimal
elements, nested lists, wrong lengths, and malformed values return `no` without
being parsed. When both operands are canonical, all sixteen bytes are compared
with a fixed iteration count and branchless difference accumulation. Contract
limit: both operands are validated before the comparison loop starts, and the
early `no` returns happen before any timing-sensitive accumulation, so the
primitive is safe for already-canonical operands. It is not a general
constant-time comparator for arbitrary attacker-shaped input; validate with the
strict parser first, or use `uuid_equal_strict`, which does exactly that.

```redblue
set parsed to data_uuid_parse.uuid_parse_strict(candidate)
set expected to data_uuid_parse.uuid_parse_strict("550e8400-e29b-41d4-a716-446655440000")
if parsed is not nothing then
    say data_uuid_parse.uuid_constant_time_equal(parsed, expected)
end
```

### `uuid_variant(value)`

Classifies the variant bits in byte 8 as `ncs`, `rfc9562`, `microsoft`, or
`future`. Invalid input returns `nothing`.

```redblue
say data_uuid_parse.uuid_variant("550e8400-e29b-41d4-a716-446655440000") // rfc9562
say data_uuid_parse.uuid_variant("00112233-4455-6677-c899-aabbccddeeff") // microsoft
say data_uuid_parse.uuid_variant("00000000-0000-0000-0000-000000000000") // ncs
say data_uuid_parse.uuid_variant("ffffffff-ffff-ffff-ffff-ffffffffffff") // future
```

### `uuid_hex(value)`

Returns the compact 32-digit lowercase hexadecimal form, or `nothing` for
invalid input. `uuid_format_compact` is an alias.

```redblue
say data_uuid_parse.uuid_hex("00112233-4455-6677-8899-AABBCCDDEEFF")
// 00112233445566778899aabbccddeeff
```

### `uuid_format_upper(value)`

Returns uppercase canonical 8-4-4-4-12 text, or `nothing` for invalid input.

```redblue
say data_uuid_parse.uuid_format_upper("00112233-4455-6677-8899-aabbccddeeff")
// 00112233-4455-6677-8899-AABBCCDDEEFF
```

### `uuid_format_braced(value)` and `uuid_format_urn(value)`

Render lowercase canonical text inside braces or with the RFC 8141
`urn:uuid:` prefix. Both return `nothing` for invalid input.

```redblue
say data_uuid_parse.uuid_format_braced("00112233-4455-6677-8899-aabbccddeeff")
// {00112233-4455-6677-8899-aabbccddeeff}

say data_uuid_parse.uuid_format_urn("00112233-4455-6677-8899-aabbccddeeff")
// urn:uuid:00112233-4455-6677-8899-aabbccddeeff
```

These rendering helpers use the lenient input dialect (compact, braces,
`urn:uuid:`, surrounding ASCII whitespace, and decimal byte lists). When
rendering across a trust boundary, use the strict counterparts
`uuid_hex_strict`, `uuid_format_upper_strict`, `uuid_format_compact_strict`,
`uuid_format_braced_strict`, and `uuid_format_urn_strict`; they accept only
canonical text, one `urn:uuid:` prefix, or a plain sixteen-byte whole-number
list and reject lenient wrappers and decimal elements with `nothing`.
`uuid_format_braced_strict` renders braces around strict input but does not
accept braced input.

## Behaviour and edge cases

- Exactly sixteen bytes are required; short and long lists are rejected.
- Byte values must be whole numbers from `0` to `255`. Whole decimal values
  such as `255.0` are normalized, while fractional, non-number, negative, and
  over-range values are rejected.
- Hyphens are allowed only at positions 8, 13, 18, and 23 of canonical text.
- Compact text must contain exactly 32 hex digits.
- Braced compact text and `urn:uuid:` combinations of braced or compact text
  are accepted only by the lenient default parser, matching Python's `uuid`
  module. These hybrid forms are not strict RFC 8141 URN syntax.
  `uuid_parse_strict`, `uuid_parse_bytes_strict`, `uuid_normalize_strict`, and
  `uuid_is_valid_strict` reject them, so callers crossing a trust boundary can
  require strict syntax directly. Nested, unmatched, or padded braces and
  duplicate URN prefixes are rejected by every parser.
- The strict text scanner bounds raw length (36 or 45 characters only) before
  case folding, requires printable ASCII (`0x21`..`0x7E`) with no whitespace at
  all, and rejects any input whose lowercase mapping changes the character
  count. Overlong Unicode lookalikes, BOMs, zero-width characters, and
  case-folding expansions such as U+0130 therefore never reach the hex scanner.
  `uuid_parse_canonical` and `uuid_equal_strict` are the recommended strict
  trust-boundary helpers; the lenient family is legacy interoperability only.
- Uppercase hex digits and an uppercase `URN:UUID:` prefix are accepted.
- Decimal byte elements are inspected through their canonical decimal text,
  which the runtime already bounds to at most 18 fractional places and about
  39 significant digits. That text is length-capped at three characters before
  digit parsing, so only canonical whole numbers `0`..`255` are accepted;
  fractional, negative, oversized, exponent/scale, and non-decimal values
  return the documented `nothing`/`no` sentinels.
- Parsing is strict-first: raw text is rejected when longer than 64 characters
  before any trimming, and every raw byte must be printable ASCII (32-126) or
  one of the six ASCII whitespace bytes (space, tab, LF, VT, FF, CR). NUL,
  other control bytes, DEL, Unicode whitespace (including NBSP, NEL, EN SPACE,
  EM SPACE, and OGHAM SPACE MARK), BOMs, zero-width characters, and lookalike
  digits/letters are rejected outright, even at the outer edges. Unmatched
  braces, unknown prefixes, embedded ASCII spaces, and stray separators are
  also rejected.
- The lenient default trims leading and trailing ASCII whitespace before
  validation. Trimmed text longer than 64 characters is rejected before hex
  scanning; valid text is at most 47 characters including the URN prefix and
  braces. Padding that pushes the raw input past 64 characters is rejected even
  when trimming would leave a valid UUID. The strict APIs perform no trimming
  at all, so CR, LF, VT, FF, tab, and space padding is rejected there.
- An empty value, `nothing`, or a non-text/non-list value is rejected.
- `uuid_parse`, `uuid_format`, the format helpers, `uuid_hex`, `uuid_version`,
  and `uuid_variant` return `nothing` for invalid input. `uuid_is_valid`,
  `uuid_equal`, `uuid_is_nil`, and `uuid_is_max` return `no` for invalid input.

### Strict parsing for authorization checks

`uuid_is_valid`, `uuid_equal`, `uuid_is_canonical`, `uuid_equal_bytes`,
`uuid_is_nil`, and `uuid_is_max` are predicates, not error channels: they
return `no` both for a well-formed mismatch and for malformed or malicious
input, so `if uuid_equal(token, expected) is no` cannot distinguish a failed
comparison from an attack input. Authorization and allow-list checks must use
the strict parse path instead:

```redblue
set parsed to data_uuid_parse.uuid_parse_strict(candidate)
if parsed is not nothing then
    set expected_bytes to data_uuid_parse.uuid_parse_strict(expected)
    if data_uuid_parse.uuid_constant_time_equal(parsed, expected_bytes) then
        // authorized
    end
end
```

Reconciliation of `uuid_parse` and `uuid_is_valid`: `uuid_parse` accepts text
only and returns `nothing` for lists, while `uuid_is_valid` accepts text and
sixteen-element byte lists. Do not treat `uuid_is_valid` as proof that
`uuid_parse` will succeed on a byte list. Use `uuid_parse_bytes` for a
list-aware parse that returns a fresh sixteen-byte list or `nothing`;
`uuid_normalize` provides list-aware canonical output and `uuid_is_canonical`
accepts only exact lowercase canonical text. After both values parse
successfully with the strict API, `uuid_constant_time_equal` compares all
sixteen bytes with a fixed iteration count and branchless difference
accumulation without parsing inside the comparison. Never use a predicate's
`no` as an authorization decision without first requiring a non-`nothing`
strict parse.

Lenient hybrid forms such as `urn:uuid:{...}` are accepted only as input
dialect and are normalized to lowercase canonical form. Always emit the result
of `uuid_format`/`uuid_hex`/`uuid_format_braced`/`uuid_format_urn` downstream
rather than echoing the raw accepted text, which a strict RFC 8141 parser may
reject, or require strict syntax at the entry point.

## Tests

Run from the package directory. The delta verification gate collects both `.rb`
and `.rbl` test files, so the primary `.rb` suite is never skipped:

```bash
rb test tests/data_uuid_parse_test.rb
rb test tests/data_uuid_parse_hardening_test.rbl
rb test tests/data_uuid_parse_more_edge_test.rbl
rb test tests/data_uuid_parse_slice2_edge_test.rbl
rb test tests/data_uuid_parse_slice2_hardening_test.rbl
rb test tests/data_uuid_parse_slice2_finish_edge_test.rbl
rb test tests/data_uuid_parse_slice2_spec_stress_test.rbl
rb test tests/data_uuid_parse_slice3_test.rbl
rb test tests/data_uuid_parse_slice3_extra_test.rbl
rb test tests/data_uuid_parse_slice3_adversarial_test.rbl
rb test tests/data_uuid_parse_slice3_extra_hardening_test.rbl
rb test tests/data_uuid_parse_slice3_final_hardening_test.rbl
rb test tests/data_uuid_parse_slice3_final_edge_hardening_test.rbl
rb test tests/data_uuid_parse_slice3_gap_hardening_test.rbl
rb test tests/data_uuid_parse_slice3_numeric_hardening_test.rbl
rb test tests/data_uuid_parse_slice3_decimal_precision_test.rbl
rb test tests/data_uuid_parse_slice3_spec_test.rbl
rb test tests/data_uuid_parse_slice3_requeue_edge_hardening_test.rbl
rb test tests/data_uuid_parse_slice4_hardening_test.rbl
rb test tests/data_uuid_parse_slice5_edge_test.rbl
rb test tests/data_uuid_parse_slice6_strict_test.rbl
rb test tests/data_uuid_parse_slice7_review_hardening_test.rbl
rb test tests/data_uuid_parse_stress_test.rbl
rb test tests/data_uuid_parse_slice8_review_hardening_test.rbl
rb test tests/data_uuid_parse_slice9_per_function_edge_test.rbl
rb test tests/data_uuid_parse_slice10_review_hardening_test.rbl
```

## Attribution

The layout follows RFC 9562 and RFC 4122. Parsing behaviour is informed by
Python's `uuid` module (PSF-2.0), Go's `github.com/google/uuid` package
(BSD-3-Clause), and the Rust `uuid` crate (Apache-2.0 OR MIT). This package is
an independent pure-Redblue reimplementation and contains no upstream source
code, FFI, or native shim.

## License

MIT
