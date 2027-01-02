# media_gif_lzw

Pure Redblue implementation of the variable-width LZW codec used by GIF image
data. The bit stream is packed least-significant-bit first, starts with a clear
code, ends with an end-of-information code, grows codes up to twelve bits, and
resets the dictionary whenever the table fills.

The canonical source is `src/media_gif_lzw.rbl`. `src/media_gif_lzw.rb` is a
symlink to the canonical `.rbl` file for `.rb` compatibility, and the
`modules/` trees expose the same files through symlinks, so there is only one
codec implementation and no duplicate copy can drift. The canonical `.rbl`
test suites are the only test copies.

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
The single-argument form accepts 2 and 8; values 3 through 7 are rejected as
ambiguous between a width and a minimum code size, so `code_width(4)` raises
instead of silently returning 5.
A record argument may supply `code_width`, `code_size`, or `min_code_size`;
width fields are validated as whole numbers from 3 through 12.
With a next-code value first and a minimum code size second, validates the same
domain as the record form and returns the width needed for that next dictionary
code: the next code must be from `clear_code + 2` through 4096, and the derived
width is clamped to twelve bits. Values 4097 and above are rejected. Passing two
values that are both in the `2..8` minimum-size range with the first below the
second is ambiguous and raises an explicit error.

```text
L.code_width(2)        // 3
L.code_width(8)        // 9
L.code_width(6, 2)     // 3
L.code_width(8, 2)     // 4
```

### `reset_dictionary(min_code_size, mode)`

Returns a fresh codec state record containing `mode`, `min_code_size`, `clear_code`,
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
indices, default 262,144) and `max_output` (maximum number of packed bytes,
default 397,312). The wider output envelope is `262,144 * 12 / 8 + 4,096`,
enough for a worst-case incompressible 512x512 8-bit frame with clear/EOI
headroom. Both limits must be finite whole numbers from 0 through 1,000,000,000
and raise an explicit `media_gif_lzw:` error when exceeded or malformed,
including for the encoder's final partial byte. Explicit `nothing` is rejected
for every security limit rather than disabling it. Text input limits are
checked against UTF-8 bytes in bounded, budget-sized slices, so oversized
multibyte text is rejected before an unbounded UTF-8 byte list is allocated.

### `lzw_decode(data, min_code_size, options)`

Decodes packed GIF LZW bytes back to a list of pixel indices. The input must
end with an end-of-information code and stay within the current code width and
dictionary ceiling; strict mode also requires the stream to begin with a clear
code. Invalid minimum sizes, truncated streams, over-wide codes, and data
before the initial clear code (in strict mode) raise explicit `media_gif_lzw:`
errors. The implementation fails closed even if assertion support is stripped:
the error helper's fallback is an unconditional runtime error.

The optional `options` record also accepts `unpacked`/`codes`, `max_input`,
`max_codes`, `max_output`, and `strict`. Decoding defaults to a `max_output` of
262,144 symbols, a packed `max_input` of 397,312 bytes (the 12-bit worst-case
full-frame envelope), and an unpacked `max_input` of 266,240 codes (the
262,144-symbol frame plus clear/EOI headroom). The default `max_codes` budget
is derived per call as the larger of `max_output` plus control-code headroom
and the code capacity of `max_input` (roughly three 3-bit codes per packed byte
at `min_code_size = 2`, or one per unpacked item). The derived budget and any
explicit `max_codes` are capped at 999,999 codes so the decoder stays below the
VM's fixed 1,000,000-iteration `while` ceiling; an explicit `max_codes` above
999,999 is rejected with a `media_gif_lzw:` error. Requesting `max_codes`
between 266,240 and 999,999 is accepted for bounded streams but cannot authorize
more than the hard 266,240-code work ceiling below: crossing that ceiling fails
with a catchable work-budget error, so the effective cap on actual decoding
work is 266,240 codes. Independent hard per-call
work ceilings still apply to actual work: 266,240 decoded codes, 262,144 decoded
output symbols, 397,312 packed input bytes, 266,240 unpacked input codes,
262,144 encode input symbols, and 262,144 encode text symbols. Requested
limits may be larger on small payloads, but crossing an actual work ceiling
raises a catchable `media_gif_lzw:` work-budget error before the VM's while
iteration or 32,000,000-step ceiling can fire. An explicit `max_codes` is
an inclusive bound: exactly that many codes are admitted, and one more is
rejected. These conservative defaults keep bounded calls inside the fixed
32,000,000-step VM budget, including clear-code floods, so a crafted expansion
bomb fails with a catchable `media_gif_lzw:` limit error instead of a raw
step-budget `RuntimeError`. They cover a 512x512 GIF frame (262,144 pixels)
with both packed and unpacked streams. Every explicit limit must be a finite
whole number from 0 through 1,000,000,000; explicit `nothing` is rejected
rather than disabling a cap. Larger requested limits are accepted, but the
hard per-call work ceilings above ensure oversized actual work fails with a
catchable package-prefixed error instead of a raw VM runtime failure.

With `strict: yes` (the default), leftover padding bits in the final
end-of-information byte are ignored per GIF89a Appendix F, as is standard for
real-world encoders. This is a deliberate residual trust boundary: strict mode
cannot distinguish zero padding from nonzero bits hidden in that final byte,
including a complete code encoded entirely in the leftover padding, because
GIF89a defines those bits as padding. Extra bytes after that byte (and any
trailing codes in unpacked mode) are rejected, and the first code must be a
clear code. Callers that require canonical zero padding must validate or
re-encode the packed stream at their container boundary. Once the
4096-entry dictionary is full, strict decoding also rejects any data code that
is not preceded by a clear code, matching the encoder's reset behavior and
compliant GIF decoders. Non-strict decoding intentionally tolerates a missing
initial clear, a full dictionary without a reset, and ignores trailing data
after end-of-information; callers processing untrusted streams
should keep `strict: yes`. The `strict`, `unpacked`, and `codes` toggle options
must be `yes` or `no`, and malformed values raise explicit errors. Text is
accepted for packed bytes only, not for unpacked code lists.

A record may instead be passed as the first argument:
`{data: bytes, min_code_size: 8, max_output: 1000000}` or
`{codes: [4, 0, 5], min_code_size: 2, strict: yes}`. Record input must contain
exactly one of `codes`, `data`, or `bytes` and must supply `min` or
`min_code_size`; those checks run before option construction. Record input
cannot mix `codes` with `data`/`bytes`, rejects `data`/`bytes` combined with
`unpacked: yes` (or `codes` combined with `unpacked: no`), and cannot be
combined with a positional minimum/options argument.

### `lzw_decode_codes(codes, min_code_size, options)`

Decodes an already-unpacked list of integer codes. This is useful for checking
width-boundary and malformed-code handling. It accepts the same optional
`options` record as `lzw_decode`, including `max_input` (default 266,240
codes), `max_output`, `max_codes`, and `strict`.

## Testing seam

The six documented public functions above are the supported API. The
underscore-prefixed helpers in `src/media_gif_lzw.rbl` are internal
implementation details, but they remain reachable by direct module import as a
stable seam for the package's direct hardening tests (notably
`_mg_copy_list`, `_mg_write_code`, and `_mg_sanitize_token`). Renaming or
removing them requires updating those tests.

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
