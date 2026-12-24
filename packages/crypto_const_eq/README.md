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
input. A shorter target, a fractional target, or an unknown side is refused.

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

Non-text secrets, negative lengths, and empty or non-text mask values are
refused with a runtime error.

### `hex_encode(value, style)`

Return lowercase hexadecimal text for a text or byte-list value. Pass `yes`,
`"upper"`, or `"uppercase"` as the optional `style` to produce uppercase hex.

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

## License

MIT
