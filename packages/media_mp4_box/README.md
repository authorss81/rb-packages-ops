# media_mp4_box

Pure Redblue parser for ISO base media file format (ISO BMFF / MP4) boxes.

The package understands the on-disk box envelope used by MP4, QuickTime, and
other ISO BMFF containers:

- a 32-bit big-endian size followed by a four-byte type;
- a 64-bit `largesize` when the 32-bit size is `1`;
- a size of `0` meaning the box extends to the end of its parent (or file);
- the optional 16-byte `uuid` extended type;
- full-box `version` and 24-bit `flags` at the start of the payload.

All reads are bounds checked against the supplied byte buffer and against an
optional parent limit. Malformed input is rejected instead of being read past
the end of the buffer. Four-character codes are treated as opaque bytes so
real-world non-UTF-8 types never abort parsing.

## API

```redblue
import media_mp4_box to M

set box to M.parse_box_header(data)
set box to M.parse_box_header(data, offset)
set box to M.parse_box_header(data, offset, parent_end)
```

`parse_box_header` returns a record with `size`, `type`, `header_size`,
`header_end`, `payload_offset`, `payload_size`, `end_offset`, `next`,
`declared_size`, `largesize`, `uses_largesize`, `extends_to_end`, `uuid`,
`uuid_text`, `has_uuid`, `payload`, `payload_view`, `payload_preview`,
`payload_eager`, `payload_lazy`, `source_data`, and aliases such as `box_type`,
`data_offset`, and `data`. Small payloads (at most 4096 bytes) keep the
list-valued `payload`/`data` fields for compatibility; larger payloads are
never copied and instead expose a lazy `payload_view` record plus a bounded
64-byte `payload_preview`. Use `payload_view(box)`, `payload_slice(box, start,
stop)` (or `slice_payload`), and `payload_page(box, start, page_size)` for
bounded streaming over large files. Every `payload_slice` is capped at 4096 bytes
(whether `stop` is implicit or explicit) and raises for larger ranges, so a
lazy `mdat` cannot be materialised in one copy; `payload_page` streams at most
65536 bytes per page (4096 by default). Parsed records also retain
`source_data` (the original validated buffer), so reusing a parsed record as
input always reparses the original buffer rather than a payload slice.

The four-character `type` is decoded as text only when it is valid UTF-8 and
contains no Unicode Cc/Cf/Zl/Zp control or format characters (C0, DEL, C1,
bidi overrides and isolates, zero-width/soft-hyphen/BOM characters, line and
paragraph separators, Arabic/Kaithi/Egyptian format controls, tags, and
variation selectors); otherwise it falls back
to a stable `0x`-prefixed hex spelling (for example non-UTF-8 QuickTime types
or control-character FourCCs). The raw bytes remain available as `type_bytes`
and `type_hex`. Invalid input raises a `Runtime` error prefixed with
`media_mp4_box:`; malformed numeric text never propagates runtime parse errors
that echo the caller's text, and type text interpolated in errors is always
the sanitized form. `try_parse_box_header` returns `{ok: no, ...}` instead
with sanitized `error`/`reason`/`message` text.

`read_full_box(data, offset, parent_end)` parses the envelope and then reads
the full-box header. Its record adds `version`, `flags`, `full_box`,
`body_offset`, `body_size`, `body`, `body_data`, `full_box_payload`,
`body_view`, `body_preview`, `body_eager`, and `body_lazy`; large bodies use
the same lazy-view policy as large payloads. Both `parse_box_header` and
`read_full_box` also accept a parsed box record in place of the offset and
parent end, using its `offset` and `end_offset` as bounds and its `source_data`
as the backing buffer, so `parse_box_header(parse_box_header(data))` and
`read_full_box(parse_box_header(data))` round-trip safely.

`iter_boxes(data, offset, parent_end, max_boxes)` walks every sibling box in
the requested range. The list-returning form is bounded to 4096 boxes by
default (and accepts an explicit lower `max_boxes`) so a flood of minimal
8-byte boxes cannot amplify into an unbounded record list; exceeding the cap
raises instead of partially returning. `iter_boxes_page(value, offset, finish,
cursor, page_size)` streams fixed-size batches (at most 4096 per page) with
`boxes`, `count`, `next_offset`/`cursor`, `done`, and `has_more`, allowing
arbitrarily large containers to be traversed without materializing every box.
For repeated pages, build a validated handle once with
`create_iter_context(value, offset, finish)` (or `iter_context`) and pass it
to `iter_boxes` or `iter_boxes_page` in place of `value`; this validates the
source buffer once instead of rescanning the whole file on every page. It
also accepts a parsed parent record as the second argument, in which case
iteration is constrained to that parent's payload and end offset. When the
parent came from `read_full_box`, iteration begins at `body_offset`, after the
version/flags word:

```redblue
set top to M.parse_box_header(data)
set children to M.iter_boxes(data, top)

set full to M.read_full_box(data)
set full_children to M.iter_boxes(data, full)
```

`box_type(value, offset)` reads a four-character type from text, a byte list, a
raw box, or a parsed box record, applying the same control-character-safe
decoding/hex fallback. On records that fall back to a `uuid`/`user_type`
metadata field, that field must contain exactly sixteen byte values or the
record is rejected. `validate_box_size(size, header_size, parent_end,
offset, strict)` returns `yes` or `no`; pass `strict = yes` to raise on invalid
input, or use `try_validate_box_size` for a structured result. Header sizes are
bounded to the unsigned 64-bit range and must be at least 8 bytes. A size-zero
box requires an explicit `parent_end` so its extent can be resolved, and that
boundary must leave room for the full header.

## Errors

The parser rejects:

- box sizes smaller than the envelope header (including undersized largesize
  and uuid headers);
- truncated size, type, largesize, uuid, version/flags, and payload fields;
- boxes whose declared size exceeds the supplied buffer or parent boundary;
- offset plus size values that overflow the unsigned 64-bit range;
- negative, fractional, non-finite (NaN/infinity), unsafe-integer (beyond
  +/-2^53-1), or non-numeric numeric offsets and sizes (decimal and text
  inputs remain exact up to the unsigned 64-bit range);
- size-zero validation without a parent boundary to resolve the box end.

## Immutability and aliasing

Redblue records and lists are immutable values: assigning a field or passing a
result to another helper produces a new value and never mutates a previously
returned record. Byte-list inputs are validated and copied at the public
boundary, and payload/context access revalidates its backing buffer instead of
trusting caller-supplied `source_validated` fields. Iteration contexts carry a
module-registered provenance id; a record that only asserts
`kind: "iter_context"` is revalidated rather than reused. The alias fields
(`payload`/`data`, uuid aliases, and body aliases) are safe to read in any
order; large payload/body aliases share a lazy view record over `source_data`
rather than copying bytes.

## Attribution

The wire format follows ISO/IEC 14496-12. Behaviour was cross-checked against
[abema/go-mp4](https://github.com/abema/go-mp4) (MIT),
[mp4box.js](https://github.com/gpac/mp4box.js) (BSD-3-Clause), and the
[Rust mp4 crate](https://github.com/alfg/mp4-rust) (MIT). The implementation is
original pure Redblue with no upstream source code, FFI shims, or external
processes.
