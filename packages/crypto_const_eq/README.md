# crypto_const_eq

Pure Redblue helpers for comparing secret material without an early exit and
for redacting secrets before they reach logs or user-visible output.

## Installation

Copy the package into a Redblue project and import it:

```redblue
import crypto_const_eq as C
```

## API

### `equal_bytes(first, second)`

Compare two byte sequences in constant time with respect to their contents.
Each argument may be a list of byte values (`0` to `255`) or text, which is
converted to its UTF-8 bytes. The result is `yes` when both sequences have the
same length and the same bytes, otherwise `no`.

```redblue
expect C.equal_bytes([1, 2, 3], [1, 2, 3]) to be yes
expect C.equal_bytes("abc", [97, 98, 99]) to be yes
expect C.equal_bytes([1, 2], [1, 2, 3]) to be no
```

The comparison walks the longer sequence and accumulates squared byte
differences, so it does not stop at the first mismatch. A length mismatch is
folded into the same accumulator.

The comparison hides which byte position differs, but input **lengths are not
secret**: both arguments are validated and converted to byte lists before the
loop, and the loop length follows the longer input. Inputs are capped at
65,536 code points/byte values (65,536 UTF-8 bytes). Constant-time timing is
claimed for pre-encoded byte-list inputs and ASCII text (one byte per code
point); non-ASCII text passed to `equal_bytes` uses the ordinary bounded
whole-text UTF-8 conversion, so pass pre-encoded byte lists for
timing-sensitive non-ASCII data.

### Timing and validation contract

Input lengths, and therefore validation/conversion work, are not secret. Text
inputs are rejected before UTF-8 conversion when their code-point count already
exceeds 65,536. Because a code point can encode to as many as 4 UTF-8 bytes,
that conversion allocates at most a bounded 4x intermediate (262,144 bytes);
the encoded byte cap of 65,536 is then enforced before any comparison, padding,
or hex encoding allocation. The constant-time content guarantee covers
pre-encoded byte-list inputs and ASCII-only text (one fixed one-byte UTF-8
representation per code point; conversion work depends only on the public
length). `equal_text` also accepts non-ASCII text for correctness, using the
same bounded whole-text conversion, but UTF-8 encoders branch on scalar
ranges/widths, so that conversion can leak multibyte-class content timing and
non-ASCII text is **not** covered by the constant-time guarantee. For
timing-sensitive non-ASCII secrets, pre-encode the text to a byte list outside
the comparison and call `equal_bytes`. `mask_secret` is
code-point bounded only and does not convert the secret to UTF-8 bytes, so it
enforces its 65,536-code-point input cap and 65,536-code-point output cap
instead of the byte cap. Byte-list inputs are scanned over the whole list
before rejecting malformed elements, so rejection does not short-circuit at
the first invalid element; this validation pass is fail-closed but is **not**
constant-time, and malformed-input timing must not be relied on to hide the
position or nature of a malformed element. Mask-option records use bounded fixed-schema
admission: only the four allowlisted field names `keep`, `prefix`, `suffix`,
and `mask` are probed with `collections.field` (at most four O(1) field
lookups, never `keys(options)` enumeration), then the record shape is compared
against a namedtuple built from those already-fetched value references so any
extra key fails closed without materializing or recursively comparing the
caller's wide, deeply nested, or amplified record. Accepted allowlisted scalar
values are validated individually only after the shape check, and untrusted
values never reach structural equality. Both `src/crypto_const_eq.rbl` and
`src/crypto_const_eq.rb` are maintained as identical copies and covered by a
parity test.

Host-dependent text operations (`bytes.from_text`, `length`, trimming,
lowercasing, slicing, uppercasing, and hex encoding) are wrapped by the package
abort barrier: host conversion/length/string failures such as a lone surrogate
or malformed text supplied across a host boundary fail closed with a
`crypto_const_eq:`-prefixed runtime error rather than leaking a bare host
failure. Pure Redblue cannot forge lone-surrogate text values, so those
host-only paths are defensive wrappers rather than pure-language test inputs.
Accepted whole-number numeric values, including `-0` and whole floats such as
`255.0`, `keep: 1.0`, or `target_length: 3.0`, are normalized to canonical
integers before internal use.

Module state is initialized eagerly while the module loads, before any export
becomes callable: all module-private helper closures are created at module
scope and the immutable runtime table is published literally during module
initialization. There is no lazy first-call initialization guard or mutation
window, so concurrent hosts that import the module and invoke public functions
concurrently observe the complete read-only runtime table without any
initialization lock or serialization requirement. Public functions accept no
callbacks, caller inputs lists/records are never mutated by library calls, and
the published runtime table holds no caller or request data.

### `equal_text(first, second)`

Compare two text values by bounded whole-text UTF-8 conversion followed by
the same early-exit-free byte comparison as `equal_bytes`. Both arguments must
be text; any other kind is refused with a runtime error. ASCII-only text is
covered by the constant-time content guarantee. Non-ASCII text is supported for
correctness, but its UTF-8 conversion is content-dependent and is **not**
constant-time; timing-sensitive callers should pre-encode non-ASCII inputs to
byte lists and call `equal_bytes`.

```redblue
expect C.equal_text("digest", "digest") to be yes
expect C.equal_text("digest", "digesT") to be no
expect C.equal_text("café", "café") to be yes
expect C.equal_text("😀", "😀") to be yes
```

### `zero_pad(value, target_length, side)`

Return a byte list padded with zero bytes to `target_length`. `value` may be
text or a list of byte values. Padding is on the left by default; pass
`"right"` as the optional `side` to pad on the right.

```redblue
expect C.zero_pad([1, 2, 3], 5) to be [0, 0, 1, 2, 3]
expect C.zero_pad("ab", 4, "right") to be [97, 98, 0, 0]
```

`target_length` must be a non-negative whole number at least as large as the
input and at most 65,536. A shorter target, a fractional target, an
oversized target, or an unknown side is refused. Scalar `target_length` and
`side` arguments are validated before the input value is converted or copied.

### `mask_secret(secret, keep, suffix)`

Redact a text secret while optionally keeping a visible prefix and suffix. The
default keeps four characters at each end and masks the middle with `*`. When
the secret is too short to keep both ends, the whole secret is masked.

```redblue
expect C.mask_secret("supersecretvalue") to be "supe********alue"
expect C.mask_secret("supersecretvalue", 2) to be "su************ue"
expect C.mask_secret("secretvalue", 2, 3) to be "se******lue"
```

The second argument may also be a record of options:

| Option | Meaning |
| --- | --- |
| `keep` | Visible prefix and suffix length |
| `prefix` | Visible prefix length (cannot be combined with `keep`) |
| `suffix` | Visible suffix length (cannot be combined with `keep`) |
| `mask` | Text used for each hidden character (default `*`) |

```redblue
expect C.mask_secret("token", {prefix: 1, suffix: 1, mask: "#"}) to be "t###n"
```

Only the keys `keep`, `prefix`, `suffix`, and `mask` are accepted; unknown
or extra keys are refused instead of silently falling back to defaults. Record
options are admitted through at most four allowlisted field probes and a
same-shape namedtuple check, so key enumeration is never performed and wide or
encoded option records fail closed without scanning attacker-controlled key
sets. Record options cannot be combined with the third `suffix` argument, and
`keep` cannot be combined with `prefix` or `suffix` (ambiguous combinations
are rejected rather than silently widening the visible region). The `mask`
text must be non-empty and at most 4,096 code points, the secret is capped at 65,536
code points, and masked output is capped at 65,536 code points before
allocation.

Masking slices text by Unicode **code point** (`length`/`text.slice`), not by
grapheme cluster. Combining sequences, ZWJ emoji sequences, flags, and
skin-tone modifiers may be split at a mask boundary; callers that need
grapheme-cluster-safe redaction should pre-segment their input.

Non-text secrets, non-finite/negative/fractional/oversized lengths, unknown
options, and empty or non-text mask values are refused with a runtime error.

### `hex_encode(value, style)`

Return lowercase hexadecimal text for a text or byte-list value. Pass `yes`,
`"upper"`, or `"uppercase"` as the optional `style` to produce uppercase hex.
Inputs are capped at 65,536 code points and 65,536 byte values; unsupported style
values are refused without reflecting the caller-provided style text in the
error message.

```redblue
expect C.hex_encode("abc") to be "616263"
expect C.hex_encode([0, 15, 255]) to be "000fff"
expect C.hex_encode([0, 15, 255], "upper") to be "000FFF"
```

## Tests

Run the package test suite from the package directory:

```sh
rb test tests/crypto_const_eq_test.rb
```

The package exports only `equal_bytes`, `equal_text`, `zero_pad`,
`mask_secret`, and `hex_encode`; internal validation and abort helpers are not
part of the import namespace. Malformed inputs fail closed through a documented
runtime failure primitive (`collections.field({}, message)` on a missing record
field, with a non-text `text.slice` fallback), independent of whether assertion
checks are enabled.

## License

MIT
