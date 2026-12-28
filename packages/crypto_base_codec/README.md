# crypto_base_codec

RFC 4648 base codecs written in pure Redblue. The package encodes and decodes
URL-safe Base64url, standard Base64, Base32, Base32hex, and hexadecimal without
native extensions, FFI bindings, or external processes.

## Install and import

The package publishes its canonical module from
`src/crypto_base_codec.rbl`; `modules/crypto_base_codec.rbl` is the import path
used by `rb test` and `rb run` from the package directory. A byte-identical
`src/crypto_base_codec.rb` compatibility mirror and `modules/*.rb` symlinks
remain available for legacy `.rb` consumers.

```redblue
import crypto_base_codec to C
```

Every encoder accepts either text, which is encoded as its UTF-8 bytes, or a
list of whole-number byte values from `0` to `255`. Every decoder takes text.

## Required API

### `encode_b64url(data, pad)`

Returns the URL-safe Base64url encoding of `data`. The alphabet is
`A-Z a-z 0-9 - _`, and padding is omitted by default, matching the JWT and
`base64url` conventions. Pass `yes`, `"pad"`, or `"padded"` as the optional
second argument to keep `=` padding.

```redblue
expect C.encode_b64url("f") to be "Zg"
expect C.encode_b64url("fo") to be "Zm8"
expect C.encode_b64url("foobar") to be "Zm9vYmFy"
expect C.encode_b64url("f", yes) to be "Zg=="
expect C.encode_b64url([251, 255]) to be "-_8"
```

`encode_b64url_padded(data)` always includes canonical padding.

### `decode_b64url(value, mode)`

Decodes padded or unpadded Base64url text. The result is always a list of byte
values by default. Pass `"text"` as the optional second argument to require
valid UTF-8 text, or `"auto"` for the legacy behavior that returns text for
valid UTF-8 and bytes otherwise.

```redblue
expect C.decode_b64url("Zg") to be "f"
expect C.decode_b64url("Zg==") to be "f"
expect C.decode_b64url("Zm9vYmFy") to be "foobar"
expect C.decode_b64url("__4") to be [255, 254]
expect C.decode_b64url("Zg", "text") to be "f"
expect C.decode_b64url("aGVsbG8", "bytes") to be [104, 101, 108, 108, 111]
```

`decode_b64url_bytes(value)` always returns a byte list.

### `encode_hex(data, style)`

Returns lowercase hexadecimal text. Pass `yes`, `"upper"`, or `"uppercase"` as
the optional second argument for uppercase output.

```redblue
expect C.encode_hex("abc") to be "616263"
expect C.encode_hex([0, 15, 255]) to be "000fff"
expect C.encode_hex([0, 15, 255], "upper") to be "000FFF"
expect C.encode_hex("café") to be "636166c3a9"
```

### `decode_hex(value, mode)`

Decodes an even number of hexadecimal digits, accepting either letter case.
The result is a byte list by default. Pass `"text"` to require valid UTF-8, or
`"auto"` for the legacy text-when-UTF-8 behavior.

```redblue
expect C.decode_hex("616263") to be [97, 98, 99]
expect C.decode_hex("DEADBEEF") to be [222, 173, 190, 239]
expect C.decode_hex("616263", "text") to be "abc"
expect C.decode_hex_bytes("616263") to be [97, 98, 99]
```

### `is_valid_hex(value)`

Answers `yes` when `value` is text made of an even number of hexadecimal
digits, otherwise `no`. The empty string is valid and decodes to no bytes.
Prefixes, spaces, odd lengths, and non-text values are invalid.

```redblue
expect C.is_valid_hex("DEADbeef") to be yes
expect C.is_valid_hex("") to be yes
expect C.is_valid_hex("abc") to be no
expect C.is_valid_hex("0x12") to be no
expect C.is_valid_hex(42) to be no
```

## Additional RFC 4648 codecs

### `encode_b64(data, pad)` / `decode_b64(value, mode)`

Standard Base64 with the `+` and `/` alphabet. Padding is included by default;
pass `no` or `"unpadded"` to omit it. `decode_b64` accepts padded or unpadded
input, and `decode_b64_bytes(value)` always returns bytes.

```redblue
expect C.encode_b64([251, 255]) to be "+/8="
expect C.decode_b64("+/8=") to be [251, 255]
```

### `encode_b32(data, pad)` / `decode_b32(value, mode)`

RFC 4648 Base32 with the `A-Z 2-7` alphabet. Padding is included by default;
pass `no` or `"unpadded"` to omit it. Decoding is case-insensitive and accepts
padded or unpadded input. `decode_b32_bytes(value)` always returns bytes.

```redblue
expect C.encode_b32("foobar") to be "MZXW6YTBOI======"
expect C.decode_b32("mzxw6ytboi") to be "foobar"
```

### `encode_b32hex(data, pad)` / `decode_b32hex(value, mode)`

RFC 4648 Base32hex with the `0-9 A-V` alphabet. Padding defaults to on, and
decoding is case-insensitive. `decode_b32hex_bytes(value)` always returns bytes.

```redblue
expect C.encode_b32hex("foobar") to be "CPNMUOJ1E8======"
expect C.decode_b32hex("cpnmuoj1e8") to be "foobar"
```

### Validators

`is_valid_hex`, `is_valid_b64url`, `is_valid_b64`, `is_valid_b32`, and
`is_valid_b32hex` answer `yes` or `no` without raising for bad input. They are
validation-only and do not allocate decoded output. Each accepts an optional
strict flag (`yes`, `"strict"`, `"canonical"`, or `{strict: yes}`) to require
canonical padding and letter case. The aliases `is_valid_base16`,
`is_valid_base64url`, `is_valid_base64`, `is_valid_base32`, and
`is_valid_base32hex` behave identically.

## Aliases

`encode_b16`, `decode_b16`, `decode_b16_bytes`, and `is_valid_b16` are the
RFC 4648 Base 16 spellings of the hexadecimal functions. `encode_base16`,
`decode_base16`, `decode_base16_bytes`, and `is_valid_base16` are the long-form
aliases.

`encode_base64url`, `decode_base64url`, `encode_base64`, `decode_base64`,
`encode_base32`, `decode_base32`, `encode_base32hex`, and `decode_base32hex`
are aliases for the matching short names. The matching `is_valid_base*`
validators are aliases too. The always-padded `encode_base64url_padded`,
`encode_base64_padded`, `encode_base32_padded`, and
`encode_base32hex_padded` helpers alias the short padded encoders, and
`decode_base64url_bytes`, `decode_base64_bytes`, `decode_base32_bytes`, and
`decode_base32hex_bytes` always return byte lists.

## Padding, style, and strict canonical options

The optional `pad` argument accepts `yes`/`no`, `"true"`/`"false"`,
`"on"`/`"off"`, `"pad"`/`"padded"`, `"standard"`, `"raw"`, `"unpadded"`,
`"nopad"`, `"nopadding"`, `"none"`, and `"without"`. Unknown values raise a
catchable error. The optional hex `style` argument accepts `yes`/`no`,
`"upper"`/`"uppercase"`, `"lower"`/`"lowercase"`, `"true"`/`"false"`, and
`"on"`/`"off"`.

Decoders accept an optional trailing strict argument (`yes`, `"strict"`,
`"canonical"`, `"lenient"`, or `{strict: yes}`), and the output mode may combine
tokens with commas, such as `"bytes,canonical"` or `"text,strict"`. Strict
mode requires canonical padding for the codec (padded for Base64, Base32, and
Base32hex; unpadded for Base64url), canonical uppercase Base32/Base32hex
letters, and canonical lowercase hexadecimal digits. The `decode_*_bytes`
helpers also accept the optional strict flag.

## Behaviour and edge cases

- URL-safe encoding emits `-` and `_`; standard Base64 emits `+` and `/`.
- Base64url and Base64 decoders reject the other codec's alphabet characters.
- Base32 and Base32hex decoding is case-insensitive.
- Decoders return bytes by default. `"text"` requires valid UTF-8, and
  `"auto"` preserves the legacy content-dependent behavior.
- Validation and decoding are ASCII-strict. Case folding is applied only to
  ASCII letters, so non-ASCII lookalikes such as U+212A KELVIN SIGN or
  fullwidth letters are rejected instead of being folded to an ASCII symbol.
  Strict mode additionally rejects non-canonical letter case and padding.
- Encoders accept at most 1,000,000 input bytes (text is also capped at
  1,000,000 characters and 1,000,000 UTF-8 bytes). Decoders and validators
  accept at most 2,000,000 characters for hexadecimal, 1,333,336 for
  Base64/Base64url, and 1,600,000 for Base32/Base32hex (each also capped at
  that many UTF-8 bytes), and produce at most 1,000,000 decoded bytes.
  Oversized input is rejected: validators answer `no`, decoders raise.
- Padded and unpadded input is accepted, but padding must sit at the end and
  must be exactly the amount the final group needs.
- Canonical trailing bits are enforced: a non-zero pad bit, such as `"Zh"` in
  Base64url, is refused instead of silently discarded.
- Invalid lengths, invalid characters, malformed padding, unknown output modes,
  and non-text decoder input raise a catchable Redblue runtime error.
- Encoders reject byte lists containing negative, fractional (including
  sub-epsilon values), non-finite, out-of-range, or non-number values.
- Binary output is preserved: decoders return a byte list by default, `bytes`
  mode always does, and `auto` returns text only for valid UTF-8.
- Invalid input raises a catchable runtime error independent of assertion
  configuration; validation-only helpers never allocate decoded output.
- Exact 1,000,000-byte inputs and the 500,000-unit internal chunk seams are
  covered by slice 4 boundary and corruption tests.
- All arithmetic and bit packing are pure Redblue. No bitwise operators are
  required; division, modulo, and powers of two are used instead.

## Limit scoping and constant-time API caveats

`get_limits`, `set_limits`, and `reset_limits` manage a legacy module-wide
immutable limit record. Updates may only tighten the active policy: any option
larger than the current value is rejected with a package-prefixed runtime
failure, so a previously tightened policy can never be widened back toward
defaults. Use `reset_limits()` at top level to return to shipped defaults, then
apply a new tightened policy if needed.

`with_limits` (and its `scoped_limits` alias) installs a tightening-only
snapshot for the duration of a callback and restores the previous snapshot even
when the callback raises. Nested scopes are strictly LIFO and may only tighten
the captured outer policy. Inside any callback scope, `set_limits` can only
tighten the active scope, `reset_limits` restores the captured scope base
(never process defaults), and all mutations are discarded when the scope exits.

Explicit contexts are preferred for isolation:
`limit_context(options)` builds an isolated immutable policy from the shipped
defaults (never from the mutable module-wide policy),
`with_limit_context(options, action)` installs that tightened policy as the
active module policy for the duration of `action` and passes a private copy to
it, and `with_limit_policy(policy, action)` validates an explicit complete
policy and similarly installs it for the callback. Default codec and validator
calls made inside either callback are therefore bounded by the installed
context even when the callback does not thread `ctx` explicitly, while
`set_limits` inside the callback may only tighten that active policy and
`reset_limits` restores the callback context's own base. Codecs and validators
can also receive a policy record as their optional trailing argument without
touching module-wide limits. Inside an explicit callback scope, every explicit
or nested policy argument (including `with_limit_policy` and nested
`with_limit_context`) must fit within the installed scope policy field by field;
wider explicit records are rejected with a package-prefixed error, while legacy
`set_limits`/`with_limits` explicit-context isolation is unchanged. Passing
`nothing` to `with_limit_policy` is rejected rather than inheriting mutable
global state. Both explicit callback wrappers restore the pre-callback module
policy in `finally` even when the callback raises, so reentrant
`set_limits`/`reset_limits` calls inside the callback cannot escape. Redblue
executes synchronously in one process, so
concurrent host threads/tasks must use explicit per-call policy records rather
than the legacy mutable API.

For secret byte buffers, use `constant_time_bytes_eq(first, second)` (alias
`constant_time_eq_bytes`): it accepts equal-length lists of byte values only,
performs no UTF-8 conversion or option parsing, rejects fractional,
sub-epsilon, non-finite, and out-of-range elements before comparison, and
compares over the fixed input length with arithmetic masks and no squared
floating differences. `constant_time_eq` is the same fixed-length byte-only
primitive retained for compatibility; unequal lengths, over-cap inputs, and
non-byte/text shapes are rejected as shape errors before comparison and are
outside the timing contract (documented and tested), never routed through
mixed-input conversion. Callers must therefore keep lengths public and pass
equal-length, within-cap byte lists when timing uniformity matters.
The `constant_time_is_valid_*` validators (and matching
`constant_time_is_valid_base*` aliases) are fixed-length byte-only primitives
too: they accept lists of byte values holding the already-encoded ASCII bytes,
check length caps and byte shape before scanning, parse strict options before
scanning, and classify symbol classes over the fixed input length with
arithmetic masks and no secret-indexed table/mask lookups, text/UTF-8
conversion, or content-dependent branches for valid byte inputs. Length,
shape, and type failures are outside the timing contract and fail closed with
package-prefixed errors.
Legacy mixed text/byte behavior remains available only under the explicitly
named **best-effort, not constant-time** helpers `best_effort_eq` and
`best_effort_is_valid_*`: they accept mixed text/byte inputs, convert UTF-8,
and parse strict options after scanning, so length, composition, and invalid
input cost remain observable. Use them only with fixed-length ASCII or byte
buffers where length is not secret, and do not treat legacy best-effort
validator success as secret material.

## Attribution

Alphabets, padding rules, and test vectors follow RFC 4648. API shape is
modeled on Go `encoding/base64` and `encoding/base32` (BSD-3-Clause), Python
`base64` (PSF-2.0), and the Rust `base64` crate (MIT/Apache-2.0). The
implementation is original pure Redblue.

## Tests

```sh
rb test packages/crypto_base_codec/tests/crypto_base_codec_test.rb
rb test packages/crypto_base_codec/tests/crypto_base_codec_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_hardening_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_stress_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_edge_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_alignment_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_aliases_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_longform_aliases_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_limits_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_extra_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_matrix_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_ascii_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_trailing_bits_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_requeue_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_unicode_totality_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_hardening_edge_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice4_test.rbl
rb test packages/crypto_base_codec/tests/crypto_base_codec_slice3_final_hardening_test.rbl
```

The original test file covers the public API and RFC 4648 vectors. The
canonical `.rbl` file adds the nominal surface plus compact edge/failure
assertions. The hardening file adds full vector coverage for both padding
modes, exact and terminal padding rules, non-canonical trailing bits, foreign
alphabets and non-ASCII lookalikes, whitespace/control/NUL rejection, malformed
byte lists, output-mode contracts, UTF-8 classification, validator totality, and
per-byte round trips. The stress file exercises an 8 KiB payload, a 32 KiB
round trip, 200,000-character canonical runs, long zero runs, canonical
repeated-byte encodings, explicit encoded/decoded size limits, and rejection of
long malformed inputs. The edge file cross-checks every codec against
independently generated Python `base64` reference vectors at length boundaries
and exercises control/NUL byte preservation. The alignment file exhaustively
checks unpadded length classes, exact and off-by-one padding counts, hexadecimal
parity, option-length limits, and trimmed option spellings. The aliases file
pins the Base16/hex aliases and `decode_hex_bytes` to the canonical
implementations, including their malformed-input failures. The limits file
checks the encoder byte ceiling for text and list input, the decoder
decoded-size ceiling for every codec with encoded lengths still under the
encoded-character cap, the encoded-character ceiling for every decoder, and a
deterministic length sweep that verifies canonical re-encoding stability and
case-folded Base32 canonicalization. The long-form alias file pins the padded
encoders, byte decoders, and Base16 byte decoder to the canonical short-name
implementations across empty, binary, UTF-8, and malformed inputs, and checks
canonical re-encoding across representative lengths. The slice3 extra file
covers byte-value boundaries with out-of-range/fractional/non-finite rejection,
oversized option strings, whitespace and case variants for modes and padding,
invalid mode types on every decoder, byte-helper failure paths, validator
rejection of foreign alphabets, and NUL/control/UTF-8 round trips. The slice3
matrix file pins explicit `nothing` defaults, mixed-case and padded option
spellings, mixed-case Base32/Base32hex canonical re-encoding, validator and
decoder agreement over malformed Base64/Base32/hex corpora, invalid UTF-8
text-mode failures against byte-mode success, and whitespace-only option
rejection. The trailing-bits file checks every possible final-symbol value in
every valid partial Base64, Base64url, Base32, and Base32hex group, in both
padded and unpadded form, proving that non-zero trailing bits are never
accepted, and pins the 64-character option-length boundary. The slice3 ASCII
file enumerates every ASCII character as a single-character input, as a
substitution inside a valid-length body, and as a control/whitespace option
value, and pins all 256 hexadecimal byte encodings to their exact pairs. The
slice3 requeue file adds empty-input contracts for every public encoder,
decoder, byte helper, and validator, trimmed/case-folded output-mode aliases,
padding-only and misplaced-padding rejection across all codecs, validator
totality on non-text values, malformed elements for every padded encoder and
long-form alias, trimming and type failures for hexadecimal styles, canonical
trailing-bit checks through aliases, single-byte non-UTF-8 round trips, Base32
case folding, and Unicode-lookalike/NUL rejection. The slice3 Unicode totality
file rejects non-ASCII whitespace and format characters across every decoder and
validator, round-trips every UTF-8 scalar boundary through every codec and alias,
proves encoder output is ASCII-only, and rejects control or format characters
embedded in padding, style, and output-mode options. The hardening edge file
adds a fresh edge/failure assertion for every public function, including
malformed padding, invalid options, non-text inputs, invalid UTF-8 text-mode
failures, and input-immutability/fresh-output checks across all codecs and
aliases. The slice 4 file pins the bytes-default output contract, explicit `auto`
legacy mode, strict canonical mode and validators, fail-closed error paths,
500k chunk seams, exact 1M acceptance/rejection boundaries, and input/output
mutation safety. The README examples were updated for the bytes-default
contract while `auto` keeps the previous behavior available. The final
hardening file adds fresh edge/failure assertions for every exported public
function, including the constant-time Base32/Base32hex validator aliases,
limit-policy rollback, and generic decoder failure paths. The slice3 review
final file adds exhaustive Base32/Base32hex encoder-tail round trips, Base64
and Base64url boundary and alias parity checks, malformed-input failures across
every codec family, and limit-scope restoration checks.
