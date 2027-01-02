# media_ogg_page

Pure Redblue codec for Ogg transport-stream pages. It parses and serializes the
`OggS` capture pattern, version 0 headers, header-type flags, granule position,
stream serial number, page sequence number, the lacing segment table, and the
body sized by that table. It also verifies the Ogg CRC-32 over the complete page
with the checksum field zeroed. There are no host FFI shims and no external
dependencies.

Concept id: `media_media_ogg_page`

Canonical source: `src/media_ogg_page.rbl`. `src/media_ogg_page.rb` is a
compatibility symlink to the canonical source, so the two paths can never
drift; both the package-local and repository-root `modules/` trees expose the
module through `.rbl` and `.rb` symlinks. The compatibility test path
`tests/media_ogg_page_test.rb` is likewise a symlink to
`tests/media_ogg_page_test.rbl` to avoid duplicated suites.

The wire format follows RFC 3533 and the Xiph.Org libogg reference
implementation (BSD-3-Clause).

## Installation and imports

```redblue
import media_ogg_page to P

set page to P.build_page({body: [1, 2, 3], segments: [3], serial: 12345, sequence: 7})
set header to P.parse_page_header(page)
expect header.ok to be yes
expect header.body_length to be 3
expect header.crc_ok to be yes
```

Every function accepts either text (encoded as UTF-8 bytes) or a list of byte
values from `0` to `255`. Byte values must be integral numbers; decimal values
are rejected, and integral numeric values are coerced to canonical whole
numbers. `parse_page` offsets accept the same numeric forms as the rest of the
API: whole bare numbers, finite whole `decimal` values, and plain decimal text
(whitespace is trimmed; fractional, negative, exponential, or non-numeric values
return `bad_offset`). Parsing and building accept at most `262,144` bytes.
Larger inputs are rejected before their bytes are parsed or hashed. Text is
accounted by UTF-8 byte length (not host character or code-unit count) with
scalar-safe validation of the complete bounded scalar stream, never by slicing
host units that might split a surrogate pair or grapheme cluster.

Invalid UTF-8 and malformed byte elements follow one error contract across the
API: converter, builder, validator, chunk/stream, and incremental-step entries
(`compute_crc32`, `build_page`, `lacing_segments`, `page_lacing`,
`validate_crc`, `validate_single_page`, `validate_crc_chunks`,
`validate_stream`, `validate_stream_chunks`, and `stream_state_step`) raise a
catchable `media_ogg_page:` `Runtime` error; `parse_page_header` and
`parse_page` return structured `bad_type`, `bad_encoding`, or `too_large`
records; and `is_ogg_page` is total, returning `no`. Builders raise a catchable
`media_ogg_page:` error for oversized input. `is_ogg_page` returns `yes` only
when the input is exactly one complete, structurally valid, CRC-valid Ogg page
(text is byte-checked before parsing); `OggS` prefixes, truncated pages, corrupt
CRCs, oversized values, malformed text, and concatenated pages all return `no`.

The CRC helpers are deliberately tighter because interpreted CRC hashing is
linear and relatively expensive. `compute_crc32` and `validate_crc` accept at
most `65,307` bytes (one maximum-size Ogg page); well-typed oversized input
makes `validate_crc` return `no` and makes `compute_crc32` raise a
`media_ogg_page:` error. Use `validate_crc_chunks` to validate a larger stream
as a list of page-aligned buffers, each within that per-call cap.

## Page layout

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | `OggS` capture pattern |
| 4 | 1 | stream structure version (0) |
| 5 | 1 | header type: bit 0 continued, bit 1 BOS, bit 2 EOS |
| 6 | 8 | absolute granule position, little endian |
| 14 | 4 | stream serial number, little endian |
| 18 | 4 | page sequence number, little endian |
| 22 | 4 | Ogg CRC-32, little endian |
| 26 | 1 | number of lacing values (0 to 255) |
| 27 | N | lacing segment table |
| 27+N | sum(lacing) | body |

The checksum is CRC-32 with polynomial `0x04C11DB7`, initial value `0`, no input
or output reflection, and no final XOR. It is computed over the full page after
the four checksum bytes are replaced with zero.

## API

### `parse_page_header(data, verify_crc)`

Parses one page from the start of `data` and returns a record. By default the
CRC is verified; pass `no` to inspect a page with a damaged checksum.

On success the record contains `ok: yes` and fields including:

- `version`, `header_type`, `header_flags`, `continued`,
  `header_continued`, `lacing_has_255`, `bos`, `eos`
- `granule_position`, `serial`, `sequence`
- `granule_position_unsigned` (also `granule_unsigned` and
  `granulepos_unsigned`) for the raw two's-complement bit pattern
- `checksum`, `crc`, `computed_crc`, `crc_ok`, `crc_verified`
- `segment_count`, `segments` (also `lacing` and `segment_table`, each an
  independent defensive copy)
- `body_length`, `body` (also `data` and `payload`, each an independent
  defensive copy)
- `header_size`, `body_offset`, `next`, `page_size`, `total_size`
- `has_continuation`, `continuation_count`, `continued_segments`,
  `packet_count`, `ends_packet`

On failure it returns a structured error instead of raising:

```redblue
set bad to P.parse_page_header([88, 103, 103, 83])
expect bad.ok to be no
expect bad.error_code to be "bad_capture"
```

Error codes are `bad_type`, `too_large`, `truncated_header`, `bad_capture`,
`bad_version`, `bad_header_type`, `truncated_segment_table`, `truncated_body`,
`trailing_data`, and `bad_checksum`. `parse_page_header` requires the input to
contain exactly one page; trailing bytes return `trailing_data` and callers
that need to walk concatenated data should use `parse_page`.

The granule position is decoded as a signed 64-bit two's-complement value, so a
continuation page with the conventional `-1` ("no packet finishes on this page")
is returned as `-1`. Values outside the exact JavaScript-safe integer range are
returned as `decimal` values. The raw unsigned bit pattern remains available in
`granule_position_unsigned`.

When `verify_crc` is `no`, the CRC is not computed: `computed_crc` is `0`,
`crc_ok` is `no`, and `crc_verified` is `no`.

### `parse_page(data, offset, verify_crc)`

Parses a page that begins at `offset` in a larger buffer. The returned `offset`,
`next`, and `remaining_size` fields make it easy to walk a concatenated stream.
`offset`, `next`, `end_offset`, and `body_offset` are absolute indexes into the
supplied buffer; `header_size` and `page_size` are page-relative lengths.

### `compute_crc32(data, zero_checksum)`

Computes the Ogg CRC-32 over at most `65,307` bytes. When `zero_checksum` is
omitted, the four bytes at offset 22 are automatically zeroed only when `data`
is exactly one structurally valid page: it must start with `OggS`, be at least
27 bytes long, have version `0`, no reserved header-type bits, a complete lacing
table, and a body whose length is sized exactly by that lacing table. Any other
`OggS`-prefixed payload (truncated tables, trailing bytes, bad version or header
type, etc.) is hashed verbatim, so `compute_crc32` does not silently discard
bytes 22 through 25 of non-page data. Pass `yes` or `no` to force zeroing on or
off. Larger inputs raise a catchable `media_ogg_page:` error instead of spending
an unbounded amount of time hashing.

The catalogue check value for the ASCII input `123456789` is `2309065087`
(`0x89A1897F`).

### `validate_crc(page, single_page)`

Returns `yes` only when every complete page in the input has a valid version `0`
header, no reserved header-type bits, and a little-endian checksum at offset 22
matching the Ogg CRC-32 computed over that page with the checksum field zeroed.
Concatenated pages are all validated, and trailing bytes that do not form a
complete valid page make the function return `no`. Pass `single_page: yes` (or
call `validate_single_page(page)`) to require the input to be exactly one page
with no concatenated or trailing data. Well-typed structurally invalid,
too-short, or over-cap input returns `no` without raising. Malformed UTF-8
text, malformed byte elements, a top-level type error, or an invalid option
raises a catchable `media_ogg_page:` error, matching `compute_crc32`,
`lacing_segments`, and the chunk/stream validators. The input is capped at
`65,307` bytes (one maximum-size page) per call.

### `validate_crc_chunks(chunks, single_page)`

Validates a non-empty list of page-aligned byte buffers by applying
`validate_crc` semantics to each one and returning `yes` only when every chunk
passes. Empty (`[]` or `""`) chunks are harmless no-ops, matching
`validate_stream_chunks`; a list containing only empty chunks returns `no`.
The optional `single_page` flag is passed through to each chunk, so
`validate_crc_chunks(chunks, yes)` can be used when each chunk must contain
exactly one page. This keeps each individual CRC computation within the one-page budget
while allowing streams to be checked in caller-controlled slices. To bound total
work, a list may contain at most `65,536` chunks and at most `1,048,576` UTF-8
bytes (1 MiB) in total; text chunks are accounted by their encoded byte length
(not character count), so multi-byte text cannot evade the budget. An empty list
or a list over either limit returns `no`. A non-list argument or a chunk with a
bad type raises a catchable `media_ogg_page:` error.

`validate_crc` inherits the same split contract for a single page buffer:
well-typed oversized text or list input returns `no` (no exception), while a
non-text, non-list argument, malformed UTF-8 text, or a buffer whose entries
are not whole bytes raises a catchable `media_ogg_page:` error. Size caps are
checked before element inspection throughout the implementation (page
conversion, CRC conversion, stream conversion, and chunk pre-validation), so
an over-cap list is rejected from its known length in constant time even when
it contains malformed entries; malformed bytes or text raise for inputs within
the applicable cap. Mixed list/text chunks are validated through the same
scalar-safe UTF-8/byte checks before any byte-budget overflow short-circuits a
`validate_crc_chunks` or `validate_stream_chunks` call. Callers that must
handle arbitrary values should catch the error, and callers that only need a
boolean for size or checksum failures can branch on the return value.

### `validate_stream(data, options)` and `validate_stream_chunks(chunks, options)`

Validate a complete Ogg logical-stream sequence across pages and return a
boolean. Both functions enforce per-serial invariants: the first page for each
serial must set `bos`, must start at sequence `0`, and must not be continued;
subsequent pages must not set `bos`, must increment the sequence number
modulo `2^32`, must match the previous page's open-packet state
(`continued` is expected exactly when the previous page ended with a `255`
lacing value), and must not follow an `eos` page for the same serial. Non-sentinel
granule positions must be non-decreasing per serial when compared as unsigned
64-bit values. Because RFC 3533 lets third-party encoders carry granule
positions more loosely, the sentinel rules (a page completing no packet must
carry `-1`, a page completing packets must carry a real position, and an `eos`
page may not leave the granule at `-1`) are opt-in via
`{strict_granule: yes}`; the default accepts loose granule positions. Every
page must pass full structural and CRC validation. By default every serial
must end with an `eos` page; pass `{require_eos: no}` (or `no`) to allow open
streams. Option records accept only `require_eos` (alias
`require_end_of_stream`) and `strict_granule` (alias
`strict_granule_positions`); unknown keys and conflicting alias values raise a
catchable `media_ogg_page:` error rather than silently falling back to the
default. `validate_stream_invariants` and `validate_page_stream` are aliases.
Both stream validators accept at most `1,048,576` UTF-8 bytes (1 MiB) in total;
text input is accounted by encoded byte length. A stream may track at most 64
distinct serials; the 65th distinct BOS page is rejected so per-page state
updates remain strictly bounded even for a maximal 38,836-page input. Internal
stream state carries a process-local keyed integrity tag derived with an
lazily initialized, process-local CSPRNG secret and SHA-256 over the exact ordered
contents. The key, HMAC, comparison, and state helper functions remain private
closure state and are unreachable through module imports; the public
incremental state API exposes only opaque authenticated state records, so there
is no caller-callable key or tag oracle. Pending body cursors deep-copy
`body_prefix` on entry and return so caller-owned records, lists, or aliases
are never mutated. Stream seals are derived deterministically from an
lazily initialized, process-local CSPRNG secret and the live host process identity: the
PID plus process start time parsed from `/proc/self/stat`. `comm` is parsed
safely using the first space and last `)`, so legal spaces and parentheses in
the command name cannot shift fields, and `/proc/self/stat` must match the live
PID obtained from the host procfs probe. Every seal re-probes the live PID and
`/proc/self/stat` start time before using or deriving a key: a fork (changed
PID or start time) derives a distinct deterministic key for the child, while
the same process reproduces its key bytes. Repeated or interleaved callers derive identical
bytes from an in-process initialization guard with no filesystem lock path,
converging on one complete published context instead of overwriting it with
incompatible random keys. There are no portable, PID-only, status-only,
or host-`length()`-unit fallbacks. Hosts without a usable procfs PID plus
start-time identity (for example macOS or Windows) fail closed with a catchable
`media_ogg_page:` error before deriving a key, rather than sharing an inherited
post-fork key. The context is published only after all checks succeed, so
failed initialization leaves any previous complete context untouched. This tag
is process-bound integrity checking, not a portable signature: state and seals
are not portable across processes, restarts, or replicas. It does not
authenticate page bytes themselves; callers that need provenance must validate
their own signed transport or source. `validate_stream_chunks` may
split pages across arbitrary chunk boundaries (including inside a header,
lacing table, or body), ignores empty chunks, and returns `no` when trailing
bytes do not complete a page.

### `stream_state_init()`, `stream_state_step(state, chunk, pending, options)`, and `stream_state_finish(state, pending, options)`

Incremental streaming validation for callers that receive Ogg bytes in chunks
without retaining the whole 1 MiB stream. `stream_state_init()` returns the
empty canonical state with zero cumulative byte and page accounting.
`stream_state_step` consumes one text or byte-list chunk (within the 1 MiB
per-step cap), validates complete pages, and returns `{ok, state, pending}`.
The sealed state accumulates every accepted page's full wire byte size and
page count across all steps and enforces the cumulative `1,048,576`-byte and
`38,836`-page stream budgets; an over-budget step is rejected side-effect-free
with `ok: no`, preserving the caller's original state and pending cursor.
Pass the returned `state` and `pending` to the next step; `pending` carries
either a partial page prefix or an authenticated body cursor. Malformed
argument shapes, malformed UTF-8 text, fabricated or tampered non-empty state,
and tampered pending cursors raise a catchable `media_ogg_page:` error; valid
over-budget chunks, malformed page bytes, CRC failures, and stream invariant
violations return `ok: no`. Options follow `validate_stream` (`strict_granule`
applies per step; `require_eos` applies at finish). `stream_state_finish`
returns `yes` only when no pending bytes remain, at least one page was
accepted, and, unless `require_eos: no`, every serial ended with `eos`. State
and cumulative-budget seals are process-local and not portable across processes
or restarts. No test seam or fault-injection hook is exported from production
code.

### `lacing_segments(segment_table, from_page)`

Analyses a list of lacing values and returns `count`, `body_length`,
`has_continuation`, `lacing_has_255`, `header_continued`, `cont_count`,
`continued_segments`, `packet_count`, `ends_packet`, and `last`. A lacing value of `255` marks a packet that continues
into the next segment; any value below `255` ends the current packet. Tables
larger than 255 entries are rejected. An empty lacing table contains no packet
and leaves no packet open, so it reports `packet_count: 0` and `ends_packet: no`
with `last: nothing`.

In `lacing_segments`, `has_continuation` and its field alias `lacing_has_255`
mean "this lacing table contains at least one `255` lacing value", while
`continued` and `header_continued` report the page header's continuation flag
(`no` for a raw lacing table). In page-parsed results (`parse_page_header`,
`parse_page`, and `page_lacing`), `continued` is the real header flag and is
independent of whether the lacing table contains `255`; `lacing_has_255` and
`has_continuation` report the lacing-table property. `cont_count` and
`continued_segments` count and index those `255` lacing values. A raw table
like `[255, 10]` therefore reports `has_continuation: yes`,
`lacing_has_255: yes`, `continued: no`, `header_continued: no`, and
`ends_packet: yes` because the 255-byte segment continues into the next lacing
value and the final `10` closes the packet. Conversely a page whose header has
`continued` set but whose lacing is `[3]` reports `continued: yes` and
`has_continuation: no`. Use `ends_packet` to tell whether a packet remains
open at the end of the page.

When the optional `from_page` argument is omitted (or is `"auto"`), an input
that is a complete, CRC-valid Ogg page is recognised as a page and analysed
from its segment table, with `from_page: yes` added to the result. Any longer
`OggS`-prefixed input that is not exactly one complete valid page (including
corrupt headers and concatenated multi-page input) raises a catchable
`media_ogg_page:` error instead of being silently reinterpreted as a lacing
table. Any input that begins with the four `OggS` bytes is treated as an
attempted page in auto mode, even when it is shorter than a page header (for
example `"OggS"`), and raises if it is not a complete valid page. To remove
all `OggS`-prefix ambiguity, pass an explicit mode: `from_page: no` (also
`"raw"` or `"table"`) forces raw table interpretation even for bytes that
begin with `OggS`; `from_page: yes` (also `"page"`, or call
`page_lacing(page)`) requires a complete valid page and raises a catchable
`media_ogg_page:` error for anything else.

### `build_page(options)`

Serializes a page and returns a list of bytes with the checksum filled in. The
options record accepts:

- `body` (also `data` or `payload`)
- `segments` (also `lacing` or `segment_table`); when omitted they are derived
  from the body in 255-byte chunks with a terminating zero lacing when a lacing
  slot remains. An empty body derives `[0]`, encoding one empty packet. Passing
  `segments: []` explicitly with `body: []` instead encodes a page with zero
  lacing values and no packet. A 65,025-byte body therefore derives 255
  continuation lacing values and leaves the packet open rather than adding an
  impossible 256th value.
  If a lacing table is supplied without an explicit `body`, `build_page`
  rejects the call unless `synthesize_body: yes` is also passed; with that
  explicit opt-in it synthesizes a zero-filled body matching the lacing sum (up
  to 65,025 zero bytes). Pass `body` explicitly (including `body: []` for an
  empty body) instead of relying on synthesis.
- `header_type` (`0` to `7`), or the booleans `continued`, `bos`, and `eos`
- `granule_position` (signed `-2^63` through `2^63-1`, or an unsigned
  `0` through `2^64-1` bit pattern), `serial`, and `sequence`. A bare Redblue
  number outside the exact integer range `-2^53+1` through `2^53-1` is rejected;
  pass a `decimal` or decimal text value for larger positions. Both decimal text
  and direct `decimal` values are bounded to at most 64 characters and must be
  plain non-exponential decimals before any arithmetic is performed.
- `version` (default `0`) and `end_packet` (default `yes`). Nonzero `version`
  values are rejected unless `allow_invalid_version: yes` is also passed; that
  explicit fixture escape hatch emits pages the parser rejects with
  `bad_version`. `end_packet: no` asks for a page whose final lacing value is
  `255`, so it is only representable when the body length is a positive multiple
  of `255` (for example `255` or `510` bytes). An empty body or any other length
  raises a catchable `media_ogg_page:` error instead of silently emitting a page
  that ends the packet. A `65,025`-byte body needs 255 continuation laces and no
  room for a terminating zero lacing, so `end_packet: yes` fails at that boundary
  while `end_packet: no` emits the open page. When `segments` is supplied
  directly, the caller controls the lacing table; if an `end_packet` alias is
also supplied explicitly it must agree with whether that table closes a packet
(its final lacing value is not `255`; an empty table reports `ends_packet: no`),
otherwise `build_page` raises a catchable conflict error. Without an explicit
`end_packet`, the lacing table alone is used.

Options explicitly set to `nothing` are treated as absent, so the next alias or
the default value applies. Unknown option names are rejected rather than
silently falling back to defaults. Two aliases for the same option (for example
`body` and `data`, or `segments` and `lacing`) may both be passed only when they
carry equal values after normalization (for example `serial: 1`,
`serial_number: "1"`, and `serial_number: decimal.from_text("1")` are equal, as
are `body: "abc"` and `body: [97, 98, 99]`); conflicting values raise a
catchable `media_ogg_page:` error. When a numeric `header_type` (or
`header_flags`/`flags`) is supplied together with boolean flag options, the
supplied booleans must agree with the numeric bits; inconsistent combinations
raise a catchable `media_ogg_page:` error.

Lacing tables with more than 255 entries, lacing sums that disagree with the
body length, reserved header-type bits, unsafe bare-number granule positions,
and out-of-range field values raise a catchable `media_ogg_page:` `Runtime`
error.

### Internal helpers

All `_mop_*` helpers are module-private closures or private state and are not
exported. They cannot be imported or called through the module namespace; use
the documented public API above. Failure messages are bounded to 240 characters
of reason text, internal diagnostic labels are bounded, and malformed-input
failures abort through a deterministic `assert`-backed runtime failure with
non-decimal fallbacks rather than relying on decimal parsing.
