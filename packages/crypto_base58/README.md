# crypto_base58

Bitcoin Base58 and Base58Check codecs written in pure Redblue. The package
encodes and decodes with the standard Bitcoin alphabet and verifies the
double-SHA-256 checksum used by Bitcoin addresses and wallet import format
(WIF) keys. It uses only byte-array arithmetic, with no big integers, FFI
bindings, native extensions, or external processes.

## Install and import

The package publishes its module from `src/crypto_base58.rb`;
`modules/crypto_base58.rb` is the import path used by `rb test` and
`rb run` from the package directory.

```redblue
import crypto_base58 to B
```

Encoders accept either text, which is encoded as its UTF-8 bytes, or a list of
whole-number byte values from `0` to `255`. Decoders take text.

## Required API

### `base58_encode(data)`

Returns the Bitcoin Base58 encoding of `data`. Each leading zero byte becomes a
leading `1`, and the alphabet is
`123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz`.

```redblue
expect B.base58_encode("") to be ""
expect B.base58_encode([0]) to be "1"
expect B.base58_encode([0, 0, 0, 1]) to be "1112"
expect B.base58_encode("Hello World!") to be "2NEpo7TZRRrLZSi2U"
expect B.base58_encode([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]) to be "4HUtbHhN2TkpR"
```

### `base58_decode(value, mode)`

Decodes Base58 text. The result is text when the decoded bytes are valid
UTF-8, otherwise a list of byte values. Pass `"text"` or `"bytes"` as the
optional second argument to require one exact output kind.

```redblue
expect B.base58_decode("2NEpo7TZRRrLZSi2U") to be "Hello World!"
expect B.base58_decode("1112", "bytes") to be [0, 0, 0, 1]
expect B.base58_decode("LUu", "bytes") to be [255, 254]
```

`base58_decode_bytes(value)` always returns a byte list. Decoded output is
capped at **3,000 bytes**, so a long alphabet-valid string that would expand to
more bytes is rejected rather than silently returning an oversized payload.

### `base58check_encode(data)`

Appends the first four bytes of `SHA-256(SHA-256(data))` and Base58-encodes the
result. This is the format used by Bitcoin addresses and WIF keys.

```redblue
set address to hex.decode("00010966776006953D5567439E5E39F86A0D273BEE")
expect B.base58check_encode(address) to be "16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvM"
expect B.base58check_encode("Hello World") to be "32UWxgjUJDXeRwy6c6Fxf"
expect B.base58check_encode([0]) to be "1Wh4bh"
```

### `base58check_decode(value, mode)`

Decodes a Base58Check value, verifies its four-byte checksum, and returns the
payload without the checksum. As with `base58_decode`, the result is text when
the payload is valid UTF-8, otherwise a byte list; pass `"text"` or `"bytes"`
to require one exact output kind. A malformed value, a payload shorter than
four bytes, or a checksum mismatch raises a catchable error.

```redblue
expect B.base58check_decode("32UWxgjUJDXeRwy6c6Fxf") to be "Hello World"
expect B.base58check_decode("1Wh4bh", "bytes") to be [0]
set address to "16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvM"
expect B.base58check_decode(address, "bytes") to be hex.decode("00010966776006953D5567439E5E39F86A0D273BEE")
```

`base58check_decode_bytes(value)` always returns a byte list. The decoded raw
value, including the four checksum bytes, is capped at **3,004 bytes**, which
keeps the returned payload within the same 3,000-byte data limit as the
encoder.

## Validators

`is_valid_base58(value)` and `is_valid_base58check(value)` answer `yes` or
`no` without raising for bad input. The Base58Check validator also verifies the
embedded checksum.

`is_valid_base58` checks alphabet membership only; it does not decode the value
and therefore stays linear in the input length. An empty string is a valid
Base58 string. `is_valid_base58check` requires a decodable value of at least
four bytes whose checksum matches and whose payload is within the decoded-size
limit.

A checksum-only value with an empty payload (such as `3QJmnh`) is accepted at
the codec layer. That keeps the codec honest for raw round trips, but it is a
footgun for address and key validation. Applications that require a non-empty
payload, a particular address version, or a key length must reject it at the
call site:

```redblue
set payload to B.base58check_decode(value, "bytes")
if length(payload) is 0 then
    // reject: a checksum-only value is not an address or key
end
```

```redblue
expect B.is_valid_base58("2NEpo7TZRRrLZSi2U") to be yes
expect B.is_valid_base58("0OIl") to be no
expect B.is_valid_base58check("3QJmnh") to be yes
expect B.is_valid_base58check("32UWxgjUJDXeRwy6c6Fx1") to be no
```

## Limits and performance

To keep attacker-controlled values from exhausting CPU, the codec enforces
documented size limits:

- Encoders accept at most **3,000 bytes** of input. Text is measured in UTF-8
  bytes after the character check, so a short multi-byte string cannot smuggle
  in an oversized payload. A Base58Check checksum may add four internal bytes
  before encoding.
- Decoders and validators accept at most **4,160 characters** of Base58 text.
  Plain decoding is additionally capped at **3,000 decoded bytes**, and
  Base58Check decoding is capped at **3,004 decoded bytes** including the
  checksum.
- An input that passes the character limit but would decode to more than the
  byte cap is rejected after conversion; it is never returned to the caller.

Oversized encoder input and oversized text are rejected before any large list
or base-conversion work begins. Every decoder performs a linear alphabet scan
immediately after the length check, reusing those digits for conversion, so an
invalid character is rejected without paying for base conversion first.
Encoding and decoding use bounded 23-bit limbs and chunked base conversion
rather than per-byte list rebuilding. The tests include non-degenerate
inputs at the byte and character limits so the worst case is exercised inside
the VM step budget rather than only all-zero and all-`1` shortcuts.


## Behaviour and edge cases

- The alphabet excludes the visually ambiguous characters `0`, `O`, `I`, and
  `l`, matching Bitcoin Base58.
- Leading zero bytes are preserved as leading `1` characters; decoding leading
  `1` characters restores the zero bytes.
- The empty string encodes to the empty string and decodes to no bytes.
- Decoding rejects whitespace, punctuation, and characters outside the
  alphabet at any position.
- Base58Check always uses a four-byte checksum. Values with fewer than four
  decoded bytes and values whose checksum does not match are refused.
- Encoders reject byte lists containing negative, fractional, out-of-range, or
  non-number values, as well as non-text and non-list data.
- Unknown output modes and non-text decoder input raise a catchable Redblue
  runtime error.
- Binary output is preserved: decoders return a byte list when the bytes are
  not valid UTF-8, and the `bytes` mode always does.
- All arithmetic and base conversion are pure Redblue. No bitwise operators
  are required; division, modulo, and byte arrays are used instead.

## Attribution

The alphabet, leading-zero rules, and checksum construction are the Bitcoin
Base58 / Base58Check conventions. Behaviour is modeled on Bitcoin Core
`base58.cpp` (MIT), the Python `base58` package (MIT), the Rust `bs58` crate
(MIT/Apache-2.0), and Go `btcutil/base58` (ISC). The implementation is original
pure Redblue.

## Tests

The original regression suite is preserved, and the Slice 2 suites add nominal
vectors, hostile inputs, malformed byte lists, every-position alphabet errors,
checksum tampering, UTF-8 classification, documented limit checks, dense length
sweeps, and non-degenerate stress payloads at the byte and character ceilings.
A robustness suite additionally pins NUL/control-character rejection, encoder
input immutability, integral-number byte handling, checksum-prefix truncation,
deterministic fuzzing, mixed leading-zero payloads, mode whitespace handling,
and extra chunk/limb boundary sweeps. An interoperability suite checks the
codecs against independently generated Python vectors for the empty input, the
full `0..255` byte range, chunk/limb seams, and mixed leading-zero payloads. A
final edge suite exhaustively tampers each decoded Base58Check byte, injects
alphabet errors at every position of checked values, pins text-mode UTF-8
failures for both decoders, and checks the output-mode length boundary. A final
hardening suite covers non-byte-list and bad element types, non-text decoder
inputs and modes, oversized text and decoded payload limits, Base58Check
payload-plus-checksum ceilings, and invalid UTF-8 through both decoders. A
differential suite pins independently generated Python Base58 and Base58Check
vectors with leading-zero and chunk/limb/byte seam payloads, while a limits
suite checks exact 3,000-byte UTF-8 ceilings for 1-, 2-, 3-, and 4-byte code
points and the 4,160-character high-digit decode ceiling. An adversarial suite
adds independent long reference vectors with leading-zero runs, exhaustive
single-symbol substitution at every position of a real Base58Check value, and
a longer deterministic fuzz with varied payload lengths and leading-zero
layouts. An agent-hardening suite covers bytes-mode round trips, caller-list
immutability, end-position alphabet errors, and alias/auto-mode consistency,
while a boundary-vector suite pins 169 independently generated Python Base58
and Base58Check references across chunk/limb seams, leading-zero widths,
all-zero runs, and all-`0xFF` runs. A property suite verifies canonical
re-encoding stability, validator/decode agreement, and exhaustive checksum
tampering across varied lengths and leading-zero layouts. The Slice 3 hardening
suite adds canonical Bitcoin Core reference vectors, real-world WIF and address
vectors, exhaustive single-byte round trips for both codecs, leading-zero width
sweeps, output-mode aliases, every-position malformed-symbol rejection,
truncation and empty-payload checks, invalid UTF-8 text-mode failures, and a
deterministic mixed-payload stress sweep. An extra Slice 3 suite pins
empty-output agreement across modes, UTF-8 text/byte equivalence for multi-byte
and emoji inputs, canonical single-symbol round trips, encoder caller-list
immutability, Base58Check prefix truncation, and the exact decoder character
ceiling with one-over rejection. A final edge-hardening suite pins explicit
`nothing`/automatic output modes, hostile and overlong mode arguments, error
recovery across repeated failures, the exact 3,000-byte text ceiling, every
corrupted checksum byte of the empty-payload value, every single-symbol
mutation of a checksum-only value, alphabet closure of encoder output, and
independence of repeated decoder byte lists.

```sh
rb test packages/crypto_base58/tests/crypto_base58_test.rb
rb test packages/crypto_base58/tests/crypto_base58_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_hardening_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_spec_compliance_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_stress_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_edge_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_robustness_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_interop_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_extra_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_hardening_extra_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_final_edge_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_differential_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_limits_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_adversarial_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_agent_hardening_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_boundary_vectors_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice2_property_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice3_hardening_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice3_extra_test.rbl
rb test packages/crypto_base58/tests/crypto_base58_slice3_edge_hardening_test.rbl
ops-core/verify.sh crypto_base58
```
