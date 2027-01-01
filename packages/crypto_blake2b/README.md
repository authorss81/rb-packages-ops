# crypto_blake2b

Dependency-free BLAKE2b (RFC 7693) written in pure Redblue. The package supports
digest lengths from 1 to 64 bytes, optional keys up to 64 bytes, streaming
updates, and constant-time verification. There are no native extensions, FFI
shims, subprocesses, or external runtime dependencies.

The compression function, parameter block, and little-endian word handling
follow RFC 7693 and the BLAKE2 reference implementation (CC0-1.0 /
Apache-2.0). The 64-bit word helpers are shared with the package-local
`crypto_argon2` BLAKE2b code so all arithmetic stays exact using pairs of
32-bit limbs. Expected digests in the tests are cross-checked against Python
`hashlib.blake2b`.

## Install and import

```redblue
import crypto_blake2b to B
```

`packages/crypto_blake2b/modules/crypto_blake2b.rbl` mirrors
`src/crypto_blake2b.rbl` for package-local `rb test`, and the repository-root
`modules/crypto_blake2b.rbl` link supports `rb test` from the repository root.

## Data inputs

Data and key arguments accept either:

- text, processed as its UTF-8 bytes; or
- a list of whole-number byte values from `0` to `255`.

Invalid byte lists and other value types raise a catchable
`crypto_blake2b:`-prefixed runtime error. Caller lists are never mutated.

## Hashing API

### `blake2b_hash(data, outlen, key)`

Returns the digest as a list of byte values. `outlen` defaults to `64` and must
be between `1` and `64`. `key` defaults to `nothing`; a key may be text or a byte
list of at most `64` bytes.

```redblue
expect B.blake2b_hash_hex("") to be "786a02f742015903c6c6fd852552d272912f4740e15847618a86e217f71f5419d25e1031afee585313896444934eb04b903a685b1448b755d56f701afe9be2ce"
expect B.blake2b_hash_hex("abc") to be "ba80a53f981c4d0d6a2797b69f12f6e94c212f14685ac4b74b12bb6fdbffa2d17d87c5392aab792dc252d5de4533cc9518d38aa8dbf1925ab92386edd4009923"
expect B.blake2b_hash_hex("abc", 32) to be "bddd813c634239723171ef3fee98579b94964e3bb1cb3e427262c8c068d52319"
```

### `blake2b_keyed_hash(key, data, outlen)`

Keyed BLAKE2b. The canonical argument order is key first. For compatibility the
arguments are swapped when the first value is not 64 bytes long and the second
value is exactly 64 bytes, so a data-first call with a 64-byte key also works.
`outlen` defaults to `64`.

```redblue
set key to []
set index to 0
while index < 64
    set key to push(key, index)
    set index to index + 1
end
expect B.blake2b_keyed_hash_hex(key, "abc") to be "06bbc3dedf13a31139498655251b7588ccd3bb5aaa071b2d44d8e0a04095579ed590fbfdcf941f4370ce5ce623624e7a76d33e7a8109dcda9b57d72f8f8efa51"
```

### Incremental API

- `blake2b_init(outlen, key)` starts a hash with the optional digest length and
  key.
- `blake2b_update(state, data)` appends data and returns a new immutable state.
  A `nothing` state starts a default 64-byte unkeyed hash.
- `blake2b_final(state)` returns the digest and leaves the state unchanged.
  Passing `nothing` returns the empty-input BLAKE2b-512 digest.

Updates may split input anywhere, including at 128-byte compression boundaries
and inside the keyed first block.

### Verification

`blake2b_verify(data, expected, outlen, key)` compares in constant time. The
expected digest may be a byte list or a hexadecimal string. It returns `yes` or
`no`; malformed expected values return `no`. Invalid `outlen` or key lengths
still raise the typed length error.

`blake2b_verify_hex` is an alias.

### Result variants

`blake2b_hash_result` and `blake2b_keyed_hash_result` return records with
`{ok, kind, detail, bytes}` instead of raising for invalid lengths. On failure
`ok` is `no`, `kind` is `"InvalidLength"`, `"InvalidKeyLength"`, or
`"InvalidData"`, and `bytes` is always `[]`, so no partial output is emitted.

## Errors

- `InvalidLength`: digest length is not a whole number from 1 through 64.
- `InvalidKeyLength`: key is longer than 64 bytes.
- `InvalidData`: data or key is not text or a valid byte list.
- `InvalidState`: an incremental state record is malformed.

All validation happens before any compression, so a failed call never returns
or exposes partial digest bytes.

## References

- RFC 7693: BLAKE2 cryptographic hash and MAC.
- BLAKE2 reference implementation, https://github.com/BLAKE2/BLAKE2.
- Python `hashlib.blake2b` for independent vector cross-checks.
