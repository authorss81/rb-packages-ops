# media_ebml_varint

Pure Redblue codec for EBML Variable-Size Integers (VINTs), the building block
for Element IDs and Element Data Sizes in Matroska, WebM, and other EBML
containers. There are no host FFI shims and no external dependencies.

Concept id: `media_media_ebml_varint`

The wire format follows [RFC 8794](https://www.rfc-editor.org/rfc/rfc8794) and
the Matroska EBML specification.

Canonical source: `src/media_ebml_varint.rbl`. The package-local `modules/` and
repository-root `modules/` trees expose the module through `.rbl` symlinks.

## Installation and imports

```redblue
import media_ebml_varint to E
```

Every read accepts either text (encoded as UTF-8 bytes) or a list of byte
values from `0` to `255`. Integral `decimal` byte entries are accepted and
coerced to whole numbers. Byte lists are strictly validated before any index is
touched. Text is treated as its UTF-8 bytes and all text offsets are UTF-8 byte
offsets. Text and byte-list inputs are both rejected above a documented 1 MiB
(1,048,576 UTF-8 bytes for text, 1,048,576 entries for lists) bound.

Raw inputs are validated once per call. For high-volume sequential decoding,
construct a validated immutable view once with `buffer_view(data)` (or its
alias `validate_buffer(data)`): validation and text-to-UTF-8 conversion happen
once in O(n). Each later read validates constant-size handle metadata plus any
supplied `data`/`bytes`/`buffer` alias bytes against the canonical snapshot;
that alias work is linear in the supplied alias bytes but bounded by the
1 MiB per-alias cap and the 96-alias per-call work budget, so it is not
claimed O(1) when large aliases are attached. Reads whose presented record
omits alias fields need only constant-size metadata checks. Raw text is
reconverted and raw lists are revalidated on every call, so pass a view or a
byte list rather than repeating raw text reads.

## How an EBML VINT is laid out

The first set bit in the first byte is the one-bit marker. The number of zero
bits before it plus the marker gives the total width from one through eight
bytes:

| Width | First byte | Usable data bits |
|---|---|---|
| 1 | `1xxxxxxx` | 7 |
| 2 | `01xxxxxx` | 14 |
| 3 | `001xxxxx` | 21 |
| 4 | `0001xxxx` | 28 |
| 5 | `00001xxx` | 35 |
| 6 | `000001xx` | 42 |
| 7 | `0000001x` | 49 |
| 8 | `00000001` | 56 |

Element IDs keep the marker bit, so the decoded ID is the raw big-endian value
of the encoded bytes. Element Data Sizes strip the marker, so the decoded size
is the VINT_DATA payload. A size whose VINT_DATA is all ones is the reserved
unknown-size sentinel.

Because the all-ones payload is reserved, a known size such as `127` cannot be
written in one byte (which would be `0xFF`); `write_vint` automatically uses
the next width and emits `0x40 0x7F`.

## API

### `buffer_view(data)` and `validate_buffer(data)`

Validate a text or byte-list input once and return an immutable view record.
The record carries `kind` (`"media_ebml_varint.buffer_view"`), `view`,
`validated`, `immutable`, `scope`/`session` (the cache scope, `"default"` unless
supplied), `length`/`size` (byte count), `data`/`bytes`/`buffer` (a snapshot of
the canonical UTF-8 byte list or validated byte list), `token`, `view_token`,
and `handle`. Byte-list inputs are copied at the boundary so later mutation of
the caller's list cannot alias or change a validated view. Text is measured and
converted to UTF-8 once; byte lists are checked element by element once. Both
text and list inputs enforce the hard 1 MiB limit, and malformed byte values
are rejected during view construction.

An optional second options record `{scope: "document-a"}` (or
`{session: "parse-1"}`) namespaces the bounded view registry for one document
or parse session. `validate_buffer(data, options)` accepts the same options.
Handle tokens are bearer capabilities used by decode and lifecycle operations,
always derived with fresh host CSPRNG entropy (`uuid_generate()` version-4
samples). Hosts without a working CSPRNG fail closed. An optional caller
`{secret: "..."}` in the options record is additional keying combined with
host entropy, never the sole entropy source, and is validated as 32 to 256
characters with at least 12 distinct characters, no character exceeding half
the secret, and no repeated shorter pattern. Keep live handle records
confidential.

Every decoder and `is_unknown_size` accepts a view in place of its buffer
argument. Decoders that receive a bound live handle validate constant-size
metadata (scope, token, binding, length, flags, and any witness fields) and
then decode the registry's private canonical snapshot. Supplied
`data`/`bytes`/`buffer` alias fields are strictly revalidated and compared
against that snapshot on every call; this alias work is linear in the
supplied alias bytes but bounded by the 1 MiB per-alias input cap and the
96-alias per-call work budget, and a same-length forged alias can never
override the canonical snapshot. Repeated reads with large attached aliases
therefore remain correct and bounded, not O(1); reads without supplied alias
fields need only constant-size metadata checks. `verify_view` performs the
deep, bounded iterative comparison of every supplied `data`/`bytes`/`buffer`
alias against that snapshot and rejects forged or contradictory aliases;
`detach_view` and `redact_view` apply the same deep check before mutating
live state. The default record returned by `buffer_view` includes `data`,
`bytes`, and `buffer` aliases, so each read of that full record performs the
bounded alias comparison described above; callers should account for that
work when large buffers are presented as full aliases. Alias validation is
iterative and bounded by a per-call work budget (96 alias validations) as well
as the 8-level nesting cap, preventing exponential work amplification. A tokenless view-shaped record is the
explicit unvalidated path: all supplied aliases, length/size witnesses,
scope/session metadata, flags and optional binding are validated and must
agree. `verify_view` requires a view-shaped record and returns `ok: no` for
raw text, lists, numbers, or other non-handle values. A consistent tokenless
record is reported only as a content-only result (`ok: no, verified: no,
registered: no, content_only: yes, content_valid: yes`); only a live
registered token can produce `ok: yes, verified: yes, registered: yes,
content_only: no`. Caller-supplied secrets and scope/session labels are
validated with bounded UTF-8 byte checks and malformed text fails as a
package `Runtime` error rather than escaping as a host exception. Bound
views containing arbitrary bytes (including non-VINT bytes at offset 0) are
valid containers: only records that actually carry VINT witness or cursor
fields are reconciled as VINT records.

The package keeps a bounded process-local handle cache (at most 64 live
non-cursor views per scope, 512 entries globally, and 32 MiB total snapshot
bytes split evenly between 16 MiB view and 16 MiB cursor budgets, with a
4 MiB per-scope quota for each kind). **Handle tokens are bearer
capabilities**: they are always derived from host CSPRNG entropy (plus
optional caller-secret keying), authorize lifecycle and decode operations,
and must be kept confidential. Scopes and caller secrets are cache/trust
partitions: per-scope quotas evict only the requesting scope and secret
partition's oldest non-cursor views, while shared global pressure reclaims
only entries in the requesting scope and secret partition and otherwise
fails closed when other tenants hold the shared budget. This keeps shared
budgets bounded without allowing one tenant to destroy another tenant's live
capability through eviction. Scopes still isolate cleanup and token
authorization. Scope cleanup is capability-bound:
`clear_registry({scope: "...", secret: "..."})` (or `session`) or a live
same-scope `token`/`capability` from that scope and partition is required,
and only matching entries are cleared. Bare scope text and unauthenticated
records are rejected, so one caller cannot clear or probe another tenant's
handles. Release individual handles with their bearer tokens or clear each
partition explicitly. `registry_stats(scope)` reports totals without
mutating anything.
**Concurrency and reentrancy:** pure decode and validation paths are
stateless and take no module-global guard or shared work budget, so unguarded
reads cannot block or race each other. Only operations that mutate the
registry, issuance serial, or cursor state acquire the fail-closed mutation
lease: a process-unique host atomic O_CREAT|O_EXCL lock file plus token+epoch
ownership. Concurrent or reentrant mutations are rejected with a package
Runtime error instead of interleaving between preflight and commit. The lock
and lease are released on success or failure, contention never removes another
holder's lock, and a lease cleanup that detects a race raises instead of
silently reporting success. `debug_guard_probe()` verifies
that a nested mutation-lease acquisition is rejected, and
`debug_guard_race_probe()` deterministically exercises the raced-begin path to
confirm ownership is cleared so later mutations proceed. Unknown,
evicted, detached, or redacted tokens fail closed on decode, and wrong-scope
tokens are reported identically to absent tokens. Revocation is physical: `detach_view` (optional `{secret: "..."}` capability binding), `redact_view`, and
`release_view(value)` (alias `release_handle`) remove the matching entry and
free its slot and snapshot bytes immediately instead of retaining tombstones.
`verify_view` never raises: malformed, non-handle, wrong-scope, detached,
redacted, evicted, nested, or contradictory handles all return
`{ok: no, verified: no, ...}`.

Sequential cursor handles (`vint_cursor` / `element_id_cursor`) accept the same
`{scope: "..."}` (or `{session: "..."}`) and optional `{secret: "..."}`
options, defaulting the scope to `"cursor"`.
Cursor handles are scoped: view-cache pressure never drops a live cursor,
per-scope cursor quotas stay fail-closed, and global cursor pressure reclaims
only the requesting scope and secret partition's oldest cursor, failing
closed when other tenants hold the shared budget. Cross-scope cursor tokens
fail closed and `cursor_next` requires a binding that matches the live
registry entry. `release_cursor(cursor)` physically removes a cursor so the
128-per-scope and 512-global cursor budgets are reusable; releasing an
already-removed handle is idempotent and reports `released: no`.

Using a view performs the one-time O(n) input validation/UTF-8 conversion up
front; each later read validates constant-size metadata plus any supplied
alias bytes against the canonical snapshot (bounded by the input caps and
work budget, not claimed O(1) when large aliases are attached):

```redblue
set bytes to E.write_vint(1) + E.write_vint(2)
set view to E.buffer_view(bytes)
set first to E.read_vint_at(view, 0)
expect first.value to be 1
expect E.read_vint_at(view, first.next).value to be 2
```

`validate_buffer(data)` is an alias for `buffer_view(data)`.

### `read_vint(data, offset, options)`

Decode an Element Data Size VINT and return its marker-stripped numeric value.
The optional `offset` defaults to `0`. The return type contract is stable at
the IEEE-754 exact-integer boundary: values from `0` through `2^53`
(`9007199254740992`) return a host `number`, while larger values return an
exact `decimal`; `read_vint_at` always exposes the exact `value_decimal` field.
Regression tests pin `2^53 - 1`, `2^53`, and `2^53 + 1` for both `read_vint`
and `read_uint`.

```redblue
expect E.read_vint([0x82]) to be 2
expect E.read_vint([0x41, 0x2C]) to be 300
expect E.read_vint([9, 0x82], 1) to be 2
```

RFC 8794 section 6.1 explicitly permits padded Element Data Sizes, so
non-minimal size encodings are accepted by default:

```redblue
expect E.read_vint([0x40, 0x02]) to be 2
```

A canonical-only reader can opt out with `{strict: yes}` or
`{allow_non_minimal: no}`, while `{lenient: yes}` and `{strict: no}` keep the
default lenient behavior:

```redblue
expect E.read_vint([0x40, 0x02], 0, {strict: no}) to be 2
// E.read_vint([0x40, 0x02], 0, {strict: yes}) raises a Runtime error.
```

The options record may be the second argument instead of `offset`; when an
offset record is followed by an explicit options record, the offset comes from
the first record and the strictness options come from the second. Conflicting
declarations such as `{allow_non_minimal: yes, strict: yes}` or two different
`offset` values fail closed with a Runtime error. Unknown keys and non-boolean
option values are rejected, and echoed option keys are sanitized and truncated
in error text.

An all-ones size payload is the reserved unknown-size sentinel, never a real
length. `read_vint` returns `nothing` for it; pass `{allow_unknown: yes}` to
obtain the raw sentinel payload explicitly:

```redblue
expect E.read_vint([0xFF]) to be nothing
expect E.read_vint([0xFF], 0, {allow_unknown: yes}) to be 127
```

### `read_vint_at(data, offset, options)`

Same decode as `read_vint`, but returns a record with the decoded value and its
position. The record contains `value`, `value_decimal`, `sentinel_value`,
`raw`, `raw_decimal`, `width`, `size`, `length`, `start`, `offset`, `next`,
`end_offset`, `marker`, `max`, `unknown`, `is_unknown`, `unknown_size`,
`sentinel`, `all_ones`, `minimal`, `allow_unknown`, `kind` (`"size"`),
`marker_included` (`no`), and `bytes`. For an
unknown-size sentinel `value` and `value_decimal` are `nothing`, while
`sentinel_value` and `max` carry the all-ones payload (`{allow_unknown: yes}`
also fills `value` and `value_decimal` with that payload).

```redblue
set at to E.read_vint_at([0x41, 0x2C, 7])
expect at.value to be 300
expect at.width to be 2
expect at.next to be 2
expect at.unknown to be no
```

### `write_vint(value, width, options)`

Encode an Element Data Size VINT and return a byte list. With no width, the
shortest known-size width is chosen and the reserved all-ones payload is
skipped. With an explicit width from `1` to `8`, that width is used exactly;
this is how padded sizes are produced. The value must still fit that width's
known-size range, so a request whose payload would be all ones is rejected:
use `write_unknown_size` to emit the sentinel deliberately.

The width may also be supplied as `{width: n}` in the second argument, and the
optional third `options` record is validated and may supply `{width: n}` as
well. Conflicting widths, unknown keys, and non-record options fail closed.

```redblue
expect E.write_vint(0) to be [0x80]
expect E.write_vint(2) to be [0x82]
expect E.write_vint(127) to be [0x40, 0x7F]
expect E.write_vint(300) to be [0x41, 0x2C]
expect E.write_vint(2, 4) to be [0x10, 0x00, 0x00, 0x02]
```

A shorter form may also be expressed as `write_vint(value, {width: n})`;
`write_vint(value, nothing, {width: n})` is equivalent.

### `write_unknown_size(width)`

Write the all-ones unknown-size sentinel at a requested width. The width
defaults to `1`.

```redblue
expect E.write_unknown_size() to be [0xFF]
expect E.write_unknown_size(2) to be [0x7F, 0xFF]
expect E.write_unknown_size(8) to be [0x01, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF]
```

### `read_element_id(data, offset, options)` and `read_element_id_at(data, offset, options)`

Decode an Element ID. The marker bit is retained, so the result is the raw
big-endian value of the encoded octets. The `_at` variant returns a record with
`value`, `id`, `raw`, `data` (the stripped VINT_DATA payload), `width`, `size`,
`length`, `start`, `offset`, `next`, `end_offset`, `max_id_length`, `kind`
(`"element_id"`), `marker_included` (`yes`), and `bytes`.

Element IDs are limited to one through four octets, matching RFC 8794
section 5. `max_id_length` may narrow that limit to `1` through `4`, but values
above four and five- through eight-octet IDs are rejected:

```redblue
// E.read_element_id([0x08, 0x10, 0x00, 0x00, 0x00]) raises a Runtime error.
// E.read_element_id([0x08, 0x10, 0x00, 0x00, 0x00], 0, {max_id_length: 5}) raises a Runtime error.
```

```redblue
expect E.read_element_id([0x1A, 0x45, 0xDF, 0xA3]) to be 440786851
expect E.read_element_id([0xBF]) to be 191
expect E.read_element_id_at([0xBF]).width to be 1
```

Element IDs with all-zero VINT_DATA, all-one VINT_DATA, or a longer-than-shortest
encoding are rejected, matching RFC 8794 section 5.

### `read_uint(data, offset, length)` and `read_uint_at(data, offset, length)`

Read a big-endian unsigned integer of `length` bytes. When `length` is omitted,
the integer runs from `offset` to the end of the data. Lengths above eight bytes
are rejected so the result cannot exceed 64 bits. A zero length is the value
`0`; use `read_uint_at` when an empty read must be distinguished from reading
a numeric zero.

```redblue
expect E.read_uint([0x00, 0x00, 0x01, 0x00], 0, 4) to be 256
expect E.read_uint([0x01, 0x02, 0x03], 0, 3) to be 66051
```

`read_uint_at` returns the same decode as a record with `value`,
`value_decimal`, `width`, `size`, `length`, `start`, `offset`, `next`,
`end_offset`, `bytes`, `empty`, and `kind` (`"uint"`). `empty` is `yes` only
when `length` resolved to zero, and `next` allows chained reads without
recomputing `offset + length`.

### `is_unknown_size(value, width)`

Return `yes` when the value is the all-ones unknown-size sentinel. The function
accepts:

- raw bytes or text, with the second argument always a record
  `{offset: n, width: n}` (both optional); a scalar second argument is rejected
  as ambiguous, and out-of-range offsets or malformed buffers raise. Empty
  buffers still validate offsets and widths: a nonzero offset or declared width
  raises instead of silently answering `no`;
- a number or decimal with an optional width, either as the second argument or
  as `{width: n}`; decimals outside the EBML range are simply not sentinels,
  while non-finite numbers and numeric magnitudes above `2^53` fail closed with
  a Runtime error instead of being silently rounded;
- a record returned by `read_vint_at` or `read_element_id_at`, with an optional
  width-only second argument (`{width: n}` or a scalar width).

Supplied records use a closed schema: unknown keys are rejected. Numeric record
fields must be numeric or decimal values (text numbers are rejected); they are
normalized to decimal before reconciliation, and the record supplies at most
one canonical payload witness; every alias (including explicit `kind` and
`marker_included`) must agree with it. Contradictory fields or an unverifiable
flag raise a Runtime error. A `next` field requires a `start` field and must
equal `start + width` when a width is known. `max_id_length` is only valid on
an Element ID record, not a size record. Text in `data` is rejected rather
than being ambiguous with a UTF-8 byte buffer; use `bytes` for text buffers.

```redblue
expect E.is_unknown_size([0xFF]) to be yes
expect E.is_unknown_size([0x7F, 0xFF]) to be yes
expect E.is_unknown_size([0x40, 0x7F]) to be no
expect E.is_unknown_size(E.read_vint_at([0xFF])) to be yes
expect E.is_unknown_size(16383, 2) to be yes
```

A bare number does not carry a width, so `is_unknown_size(127)` is `yes` because
`127` is the all-ones payload of a one-byte VINT. Pass the width when the
distinction matters.

## Errors and edge cases

All failures raise a catchable `media_ebml_varint:` runtime error; no read
wraps or panics.

- A `0x00` first byte has no marker within eight bytes and is rejected as a
  zero-length marker.
- A VINT that ends before its declared width is rejected as truncated.
- A write width outside `1..8`, an unsigned integer longer than eight bytes, or
  a size larger than the known-size 56-bit maximum is rejected.
- An explicit write width is checked against that width's known-size capacity,
  so `write_vint` never silently emits the all-ones unknown-size sentinel.
- Size VINTs that could have used a shorter width are accepted by default per
  RFC 8794 section 6.1; pass `{strict: yes}` or `{allow_non_minimal: no}` to
  reject them. Contradictory option combinations fail closed.
- Unknown-size size VINTs decode to `nothing` unless `{allow_unknown: yes}` is
  requested; `read_vint_at` keeps the payload in `sentinel_value`.
- Element IDs with all-zero, all-one, or non-shortest VINT_DATA are rejected,
  and widths above four octets are always rejected even if `{max_id_length: n}`
  attempts to widen the limit.
- Byte lists and text are capped at 1 MiB; lists are validated strictly before
  any index is touched, integral decimal byte entries are accepted, and offsets
  must be whole and non-negative. A malformed byte anywhere in the buffer fails
  for every public decoder and view constructor regardless of buffer length
  (512/513-byte boundaries behave identically).
- Record `bytes` fields are unambiguous: a buffer whose length equals the
  declared width is the consumed field, otherwise it is the full buffer located
  at the declared `start`/`offset`. Marker-inclusive sentinel records require an
  explicit `{kind: "element_id"}` declaration.
- Text inputs are interpreted as UTF-8 bytes with byte offsets and any
  conversion failure, regardless of host error type, is surfaced as a package
  Runtime error; Unicode text is supported up to the documented 1 MiB UTF-8
  byte bound. Text is measured and converted in code-point chunks so astral
  characters and ZWJ clusters are never split at chunk boundaries.
- Numeric text is bounded before decimal conversion, and numeric/decimal
  magnitudes are bounded at the 64-bit range so hostile inputs cannot trigger
  unbounded big-number work or error-message expansion.

## Attribution

The format, marker layout, reserved values, and shortest-encoding rules are
described by RFC 8794 (Extensible Binary Meta Language) and the Matroska EBML
specification. This package is an independent pure-Redblue implementation; it
contains no upstream source code, FFI, or native shim.

## License

MIT
