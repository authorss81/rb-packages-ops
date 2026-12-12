# media_gif_lzw

Pure Redblue implementation of the variable-width LZW codec used by GIF image
data. The bit stream is packed least-significant-bit first, starts with a clear
code, ends with an end-of-information code, grows codes up to twelve bits, and
resets the dictionary whenever the table fills.

The canonical source is `src/media_gif_lzw.rbl`; the original
`src/media_gif_lzw.rb` is preserved unchanged for compatibility, and both are
exposed through the `modules/` trees.

## Installation

```text
import media_gif_lzw to L
```

## API

### `validate_min_code_size(value)` / `validate_min_code_size(value, strict)`

Returns `yes` when `value` is a whole number from 2 through 8 and `no`
otherwise. Passing `yes` as the optional second argument raises an explicit
error for invalid values instead of returning `no`.

### `code_width(value, min_code_size)`

With only a minimum code size, returns the initial code width (`min + 1`).
With a next-code value first and a minimum code size second, returns the width
needed for that next dictionary code, clamped to twelve bits. Passing two values
that are both in the `2..8` minimum-size range with the next code below the
minimum size is ambiguous and raises an explicit error.

```text
L.code_width(2)        // 3
L.code_width(8)        // 9
L.code_width(6, 2)     // 3
L.code_width(8, 2)     // 4
```

### `reset_dictionary(min_code_size)`

Returns a fresh codec state record containing `min_code_size`, `clear_code`,
`end_code` (also `eoi_code`), `next_code`, `code_width`, `overflow`, `table`,
`dictionary`, `reverse`, `transitions`, `literal_reverse`, and
`reverse_literals`.

`reverse` (also `transitions`) is the encoder-compatible transition cache. Its
keys are `"prefix_code,symbol"` pairs and it starts empty because no dictionary
transitions exist until an encoder adds them. `literal_reverse` (also
`reverse_literals`) is the inverse of the initial decoder table: it maps each
single symbol's decimal text to its literal code.

```text
set state to L.reset_dictionary(2)
state.clear_code       // 4
state.end_code         // 5
state.next_code        // 6
state.code_width       // 3
collections.get(state.literal_reverse, "3").value   // 3
```

### `lzw_encode(indices, min_code_size, options)`

Encodes a list of pixel indices (or text treated as bytes) into a list of
packed compressed bytes. A clear code is emitted before the first data code and
an end-of-information code is flushed at the end. Every index must fit the
`2^min_code_size` literal alphabet.

The optional `options` record supports `max_input` (maximum number of pixel
indices) and `max_output` (maximum number of packed bytes). Both limits raise an
explicit `media_gif_lzw:` error when exceeded; pass `nothing` to disable a
limit.

### `lzw_decode(data, min_code_size, options)`

Decodes packed GIF LZW bytes back to a list of pixel indices. The input must
begin with a clear code, end with an end-of-information code, and stay within
the current code width and dictionary ceiling. Invalid minimum sizes, truncated
streams, over-wide codes, and data before the initial clear code raise explicit
`media_gif_lzw:` errors.

The optional `options` record also accepts `unpacked`/`codes`, `max_input`,
`max_codes`, `max_output`, and `strict`. Decoding defaults to a `max_output` of
524,288 symbols, a `max_input` of 524,288 items, and a `max_codes` of 524,288
codes. These conservative defaults keep the worst allowed call inside the fixed
32,000,000-step VM budget, so a crafted expansion bomb fails with a catchable
`media_gif_lzw:` limit error instead of a raw step-budget `RuntimeError`. They
comfortably cover a 512x512 GIF frame while larger payloads can raise the limits
explicitly (or pass `nothing` to disable one), at which point the caller must
account for the VM budget. With `strict: yes`, trailing non-zero bytes or bits
after the end-of-information code (and any trailing codes in unpacked mode) are
rejected.

A record may instead be passed as the first argument:
`{data: bytes, min_code_size: 8, max_output: 1000000}` or
`{codes: [4, 0, 5], min_code_size: 2, strict: yes}`.

### `lzw_decode_codes(codes, min_code_size, options)`

Decodes an already-unpacked list of integer codes. This is useful for checking
width-boundary and malformed-code handling. It accepts the same optional
`options` record as `lzw_decode`, including `max_output`, `max_codes`, and
`strict`.

## Example

```text
import media_gif_lzw to L

set indices to [0, 1, 2, 3, 0, 1, 0, 1]
set packed to L.lzw_encode(indices, 2)
set restored to L.lzw_decode(packed, 2)
```

## License

MIT. The algorithm follows the GIF89a specification and the BSD-3-Clause Go
`compress/lzw` package; this package is an original pure Redblue port with no
copied source, native shims, or FFI.
