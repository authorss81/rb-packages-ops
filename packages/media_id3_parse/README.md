# media_id3_parse

Pure Redblue ID3v2.3 and ID3v2.4 tag parser. It reads the ten-byte tag header,
28-bit syncsafe tag and v2.4 frame sizes, v2.3 32-bit frame sizes, frame flags,
zero padding, unsynchronisation bytes, and Latin-1, UTF-16 with BOM, UTF-16BE,
and UTF-8 text frames. The package runs entirely on the Redblue VM with no FFI,
native shim, or external process.

Concept id: `media_media_id3_parse`

## Install and import

```redblue
import media_id3_parse to I
```

Every function accepts either text or a list of byte values. Text is converted
to UTF-8 bytes before parsing. All offsets and lengths are checked before any
byte is read, and a frame may never extend past the declared tag boundary.

## API

### `read_syncsafe(value, offset)`

Reads a four-byte 28-bit syncsafe integer. `offset` defaults to `0` and must be
non-negative. Every size byte must have its high bit clear, otherwise the
function raises a `malformed_syncsafe` error.

```redblue
expect I.read_syncsafe([0, 0, 1, 0]) to be 128
expect I.read_syncsafe([0, 0, 1, 127]) to be 255
expect I.read_syncsafe([127, 127, 127, 127]) to be 268435455
```

### `parse_id3v2_header(value)`

Validates the `ID3` magic, the major version (3 or 4), the syncsafe tag size,
and the header flags. It returns a record with `major_version`, `revision`,
`flags`, `unsynchronisation`, `unsync`, `extended_header`, `experimental`,
`footer`, `tag_size`, `tag_end`, `frame_end`, `boundary`, `available`, and
`truncated`. The header itself only requires ten bytes; the full tag parser
rejects a declared size that is larger than the supplied data.

### `parse_frame_header(value, offset, major, tag_end)`

Reads a ten-byte frame header. `offset` defaults to `0`, `major` defaults to
`4`, and `tag_end` defaults to the input length. v2.4 frame sizes are syncsafe
and v2.3 frame sizes are 32-bit big-endian. The result exposes `id`, `frame_id`,
`size`, `frame_size`, `syncsafe`, `offset`, `data_offset`, `frame_end`, `next`,
`status_flags`, `format_flags`, `compression`, `encryption`,
`grouping_identity`, `unsynchronisation`, and `data_length_indicator`.

A zero frame identifier is reported as padding with `padding` set to `yes`.
Calling `parse_frame_header(data, 4)` treats the second argument as the major
version when no offset is supplied.

A frame whose declared length would cross `tag_end` or the end of the input
raises a structured `frame_overrun` error instead of reading attacker-supplied
lengths.

### `decode_text_frame(value, encoding, unsynchronise)`

Decodes a text frame body. When `encoding` is omitted, `value` must begin with
the ID3 encoding byte. When `encoding` is supplied, `value` is the payload
only. The argument order may also be written as `decode_text_frame(encoding,
value)`.

Supported encodings:

| Byte | Encoding |
| --- | --- |
| `0` | ISO-8859-1 / Latin-1 |
| `1` | UTF-16 with a little- or big-endian BOM |
| `2` | UTF-16BE, optionally with a BOM |
| `3` | UTF-8 |

UTF-8 and UTF-16 are validated, including overlong forms, surrogate code points
above `U+10FFFF`, lone surrogates, and truncated sequences. Text stops at the
first NUL terminator.

Set `unsynchronise` to `yes` to remove unsynchronisation bytes before decoding.
Set it to `no` to decode the payload exactly as stored. When omitted, Latin-1
and UTF-8 payloads are de-unsynchronised automatically; UTF-16 payloads are
left untouched so legitimate `FF 00` code units are preserved. The full tag
parser passes the correct flag for each frame.

### `remove_unsync(value)`

Restores an unsynchronised byte sequence by replacing every `FF 00` pair with
a single `FF` byte. It always returns a list of bytes.

```redblue
expect I.remove_unsync([255, 0, 224]) to be [255, 224]
expect I.remove_unsync([255, 255, 0, 0]) to be [255, 255, 0]
```

### `parse_id3v2_tag(value)` / `parse_id3v2(value)`

Parses the complete tag. It handles v2.3 whole-tag unsynchronisation, v2.4
per-frame unsynchronisation, extended headers, and v2.4 footers. It stops at
the first zero padding byte and never reads beyond the declared tag boundary.
The result contains the `header`, `frames`, `frame_count`, `tag_size`,
`tag_end`, `boundary`, `padding_offset`, and `padding_size`. Each text frame
record exposes `id`, `size`, `payload`, and the decoded `text` when the frame is
not compressed or encrypted.

```redblue
set tag to I.parse_id3v2_tag(bytes)
expect tag.frames[0].id to be "TIT2"
expect tag.frames[0].text to be "Title"
```

### Convenience helpers

`is_id3v2(value)` returns `yes` or `no` without raising. `decode_frame_text(value,
major)` reads a complete single-frame record and returns its decoded text.

## Errors

Invalid input raises a Redblue runtime error whose message begins with
`media_id3_parse: [code]`. Codes include `bad_magic`, `unsupported_version`,
`truncated_header`, `malformed_syncsafe`, `truncated_syncsafe`, `frame_overrun`,
`truncated_frame`, `invalid_frame_id`, `invalid_encoding`, `tag_overrun`, and
`truncated_extended_header`.

## Attribution

The ID3v2.3 and ID3v2.4 specifications define the on-disk structures. Header,
frame, syncsafe, unsynchronisation, and text-decoding semantics are modelled on
the Rust `id3` crate (MIT) and the Go `go-id3` package (MIT). This is an
original pure Redblue implementation with no copied source code and no FFI.
