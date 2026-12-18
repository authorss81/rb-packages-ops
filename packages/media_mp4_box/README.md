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
`uuid_text`, `has_uuid`, `payload`, and aliases such as `box_type`,
`data_offset`, and `data`. The four-character `type` is decoded as text when it
is valid UTF-8; non-UTF-8 four-character codes (for example the QuickTime
copyright sign `0xA9` in `©nam`) fall back to a stable `0x`-prefixed hex
spelling and are also available as `type_hex` and the raw `type_bytes`. Invalid
input raises a `Runtime` error prefixed with `media_mp4_box:`.
`try_parse_box_header` returns `{ok: no, ...}` instead.

`read_full_box(data, offset, parent_end)` parses the envelope and then reads
the full-box header. Its record adds `version`, `flags`, `full_box`,
`body_offset`, `body_size`, `body`, `body_data`, and `full_box_payload`. Both
`parse_box_header` and `read_full_box` also accept a parsed box record in place
of the offset and parent end, using its `offset` and `end_offset` as bounds.

`iter_boxes(data, offset, parent_end)` walks every sibling box in the requested
range. It also accepts a parsed parent record as the second argument, in which
case iteration is constrained to that parent's payload and end offset. When the
parent came from `read_full_box`, iteration begins at `body_offset`, after the
version/flags word:

```redblue
set top to M.parse_box_header(data)
set children to M.iter_boxes(data, top)

set full to M.read_full_box(data)
set full_children to M.iter_boxes(data, full)
```

`box_type(value, offset)` reads a four-character type from text, a byte list, a
raw box, or a parsed box record. `validate_box_size(size, header_size,
parent_end, offset, strict)` returns `yes` or `no`; pass `strict = yes` to raise
on invalid input, or use `try_validate_box_size` for a structured result. A
size-zero box is accepted only when the parent boundary leaves room for its
full header.

## Errors

The parser rejects:

- box sizes smaller than the envelope header (including undersized largesize
  and uuid headers);
- truncated size, type, largesize, uuid, version/flags, and payload fields;
- boxes whose declared size exceeds the supplied buffer or parent boundary;
- offset plus size values that overflow the unsigned 64-bit range;
- negative, fractional, or non-numeric offsets and sizes.

## Attribution

The wire format follows ISO/IEC 14496-12. Behaviour was cross-checked against
[abema/go-mp4](https://github.com/abema/go-mp4) (MIT),
[mp4box.js](https://github.com/gpac/mp4box.js) (BSD-3-Clause), and the
[Rust mp4 crate](https://github.com/alfg/mp4-rust) (MIT). The implementation is
original pure Redblue with no upstream source code, FFI shims, or external
processes.
