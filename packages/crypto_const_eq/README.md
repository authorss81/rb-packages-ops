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
65,536 code points/byte values (65,536 UTF-8 bytes).

### Timing and validation contract

Input lengths, and therefore validation/conversion work, are not secret. Text
inputs are rejected before UTF-8 conversion when their code-point count already
exceeds 65,536. Because a code point can encode to as many as 4 UTF-8 bytes,
that conversion allocates at most a bounded 4x intermediate (262,144 bytes);
the encoded byte cap of 65,536 is then enforced before any comparison, padding,
or hex encoding allocation. `mask_secret` is code-point bounded only and does
not convert the secret to UTF-8 bytes, so it enforces its 65,536-code-point
input cap and 65,536-code-point output cap instead of the byte cap. Byte-list inputs are validated in a
fixed-length pass over the whole list before rejecting malformed elements, so
rejection does not stop at the first invalid index. Mask-option records are
validated by inspecting key names once: records with more than four keys fail
before any value is read, then only the four allowlisted names `keep`,
`prefix`, `suffix`, and `mask` are accepted (order-independent, duplicate and
non-text keys rejected). Values are fetched and validated individually as
bounded scalars only after the key set passes, and untrusted values never reach
structural equality, so deeply nested, wide, or amplified option payloads
cannot trigger recursive comparison. Both `src/crypto_const_eq.rbl` and
`src/crypto_const_eq.rb` are maintained as identical copies and covered by a
parity test.

Text-to-byte conversion (`bytes.from_text`) is wrapped by the package abort
barrier: host conversion failures such as a lone surrogate supplied across a
host boundary fail closed with a `crypto_const_eq:`-prefixed runtime error
rather than leaking a bare host failure. Accepted whole-number numeric values, including `-0` and whole floats such as
`255.0`, `keep: 1.0`, or `target_length: 3.0`, are normalized to canonical
integers before internal use.

Internal lazy state is module-private and initialized once per loaded module
by the single-threaded Redblue runtime; public functions accept no callbacks,
so caller code cannot re-enter initialization, and input lists/records are
never mutated by library calls. The published runtime table is immutable and
holds no request data; hosts that may invoke module functions concurrently
must serialize calls around first initialization.

### `equal_text(first, second)`

Compare two text values by their UTF-8 bytes using the same constant-time
comparison. Both arguments must be text; any other kind is refused with a
runtime error.

```redblue
expect C.equal_text("digest", "digest") to be yes
expect C.equal_text("digest", "digesT") to be no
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
oversized target, or an unknown side is refused.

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
| `prefix` | Visible prefix length, overriding `keep` |
| `suffix` | Visible suffix length, overriding `keep` |
| `mask` | Text used for each hidden character (default `*`) |

```redblue
expect C.mask_secret("token", {prefix: 1, suffix: 1, mask: "#"}) to be "t###n"
```

Only the keys `keep`, `prefix`, `suffix`, and `mask` are accepted; unknown
keys are refused instead of silently falling back to defaults. Record options
cannot be combined with the third `suffix` argument. The `mask` text must be
non-empty and at most 4,096 code points, the secret is capped at 65,536
code points, and masked output is capped at 65,536 code points before
allocation.

Masking slices text by Unicode **code point** (`length`/`text.slice`), not by
grapheme cluster. Combining sequences, ZWJ emoji sequences, flags, and
skin-tone modifiers may be split at a mask boundary; callers that need
grapheme-cluster-safe redaction should pre-segment their input.

Non-text secrets, negative/fractional/oversized lengths, unknown options, and
empty or non-text mask values are refused with a runtime error.

### `hex_encode(value, style)`

Return lowercase hexadecimal text for a text or byte-list value. Pass `yes`,
`"upper"`, or `"uppercase"` as the optional `style` to produce uppercase hex.
Inputs are capped at 65,536 code points/byte values; unsupported style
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
