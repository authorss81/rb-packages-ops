# crypto_chacha20_poly1305

RFC 8439 ChaCha20-Poly1305 authenticated encryption written in pure Redblue.

The package implements the ChaCha20 block function and stream cipher, Poly1305
with exact integer arithmetic, and the RFC 8439 section 2.8 AEAD construction.
It uses only Redblue integer, text, and list primitives: no native extensions,
FFI bindings, or external processes are involved.

## Install and import

The canonical module is `src/crypto_chacha20_poly1305.rbl`;
`modules/crypto_chacha20_poly1305.rbl` is the import path used by `rb test` and
`rb run`.

```redblue
import crypto_chacha20_poly1305 to C
```

Keys, nonces, plaintexts, ciphertexts, tags, and additional authenticated data
accept either text, which is converted with UTF-8, or a list of whole-number
byte values from `0` to `255`.

## API

### `chacha20_poly1305_encrypt(key, nonce, plaintext, aad)`

Encrypts `plaintext` and returns a record with `ciphertext` and `tag`, both byte
lists. `aad` is optional; omit it or pass `nothing` for no additional data. The
first ChaCha20 block at counter `0` supplies the one-time Poly1305 key, and
payload encryption starts at counter `1`.

```redblue
set key to hex.decode("808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f")
set nonce to hex.decode("070000004041424344454647")
set aad to hex.decode("50515253c0c1c2c3c4c5c6c7")
set result to C.chacha20_poly1305_encrypt(key, nonce, "message", aad)
expect length(result.tag) to be 16
```

### `chacha20_poly1305_decrypt(key, nonce, ciphertext, tag, aad)`

Verifies the 16-byte tag and returns the plaintext as a byte list. On any
authentication failure it raises a catchable `authentication_failed` error and
never returns unauthenticated plaintext. Tag comparison does not exit early.

### `chacha20_block(key, counter, nonce)`

Returns one 64-byte ChaCha20 keystream block for a 32-byte key, a 12-byte
nonce, and a 32-bit counter from `0` to `4294967295`. Counters outside that
range raise `counter_overflow` or `invalid_counter`.

### `poly1305_mac(key, message)`

Returns the 16-byte Poly1305 tag for a 32-byte one-time key and a text or byte
list message.

### Detached and combined helpers

- `chacha20_poly1305_seal_detached` and `chacha20_poly1305_open_detached` are
  aliases for the separated ciphertext/tag API.
- `chacha20_poly1305_seal` returns `ciphertext || tag` as one byte list.
- `chacha20_poly1305_open` splits the final 16 bytes as the tag, verifies it,
  and returns the plaintext.

### Non-throwing result companions

Each operation has a `*_result` variant:

- `chacha20_block_result`
- `poly1305_mac_result`
- `chacha20_poly1305_encrypt_result`
- `chacha20_poly1305_decrypt_result`
- `chacha20_poly1305_seal_detached_result`
- `chacha20_poly1305_open_detached_result`

Results use `{ok: yes|no, error_code: "...", error: "..."}` plus the operation's
normal output fields. On failure the output field is an empty list. Codes include
`authentication_failed`, `counter_overflow`, `length_limit`, `invalid_key`,
`invalid_nonce`, `invalid_tag`, `invalid_counter`, `invalid_data`, and
`invalid_input`.

`chacha20_poly1305_max_plaintext()` returns the RFC 8439 limit
`274877906880` bytes (`2^38 - 64`). `chacha20_poly1305_check_length(n)` returns a
typed success or `length_limit` error record without allocating or processing
`n` bytes.

## Behaviour and edge cases

- Keys must be exactly 32 bytes and nonces exactly 12 bytes.
- Tags are exactly 16 bytes.
- Empty plaintext, empty AAD, and empty plaintext with non-empty AAD are
  supported; the tag still authenticates the AAD and the zero length fields.
- The AEAD plaintext/ciphertext limit is `2^38 - 64` bytes. Larger values and
  malformed lengths are rejected with `length_limit` instead of wrapping.
- The ChaCha20 counter is a full 32-bit value. A block request above
  `4294967295`, or a message that would run past the end of the counter space,
  raises `counter_overflow` rather than wrapping.
- Byte lists are validated eagerly; negative, fractional, or out-of-range
  values raise a catchable package error.
- Authentication failure covers modified ciphertext, tag, AAD, nonce, or key
  and never exposes a plaintext result.
- Caller-supplied lists are copied and are not mutated.

## Side-channel limitations

The Poly1305 modulo arithmetic and ChaCha20 ARX operations use pure Redblue
integer arithmetic. Tag comparison is written without an early exit, but this
package is not a substitute for a platform-hardened constant-time
implementation when an attacker can observe local cache or timing behaviour.

Callers must use a fresh, unpredictable nonce for every encryption under the
same key. Reusing a nonce with ChaCha20-Poly1305 is catastrophic for both
confidentiality and authenticity.

## Attribution

The construction, block counter rules, key derivation, and test vectors follow
RFC 8439. API shapes are modeled on Go `crypto/cipher` AEAD (BSD-3-Clause) and
OpenSSL EVP AEAD (Apache-2.0). Cross-check vectors were generated with the
Python `cryptography` package (Apache-2.0/BSD-3-Clause) at test time only.
