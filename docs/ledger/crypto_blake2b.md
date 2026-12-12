# crypto_blake2b — Implementation Ledger

Package: `packages/crypto_blake2b` (pkg-crypto-313)
Scope: new pure-Redblue BLAKE2b package with RFC 7693 digest lengths 1-64,
optional keys up to 64 bytes, streaming updates, typed length errors, and
constant-time verification.

## Source

`src/crypto_blake2b.rbl` implements:

- `blake2b_hash(data, outlen = 64, key = nothing)`
- `blake2b_keyed_hash(key, data, outlen = 64)` with a data-first convenience
  swap when the second value is exactly a 64-byte key
- `blake2b_init(outlen = 64, key = nothing)`
- `blake2b_update(state, data)`
- `blake2b_final(state)`
- `blake2b_verify(data, expected, outlen, key)` and the `blake2b_verify_hex`
  alias
- `blake2b_hash_hex`, `blake2b_digest`, `blake2b_keyed_hash_hex`
- `blake2b_hash_result` and `blake2b_keyed_hash_result` result records for
  non-throwing length validation

The 64-bit BLAKE2b words are represented as pairs of 32-bit limbs. The
compression function, IV, and little-endian helpers are ported from the
package-local `crypto_argon2` BLAKE2b implementation, which follows RFC 7693 and
the BLAKE2 reference implementation. No FFI, native extensions, subprocesses, or
network access are used.

Validation happens before compression. `InvalidLength` covers digest lengths
outside 1-64 (including non-numbers and fractional values), `InvalidKeyLength`
covers keys above 64 bytes, and result variants always return `bytes: []` on
failure. Keyed empty input still processes the padded key block as the final
block, so key handling has no length-dependent early return.

## Packaging

- `package.json` and `rb.toml` use `concept_id = 'crypto_crypto_blake2b'`.
- `modules/crypto_blake2b.rbl` mirrors `src/crypto_blake2b.rbl` for package
  tests.
- Repository-root `modules/crypto_blake2b.rbl` is a symlink to the canonical
  source for root-level `rb test`.

## Tests

`tests/crypto_blake2b_test.rbl` contains 9 test groups covering:

- BLAKE2b-512 of empty input and `abc`, including the required
  `ba80a53f981c4d0d` prefix.
- Digest lengths 1, 20, 32, and 64 against Python `hashlib.blake2b` vectors.
- 64-byte keyed hashes of `abc` and empty input, short keys, and keyed digest
  lengths.
- Incremental hashing across 128-byte boundaries for unkeyed and keyed states,
  empty updates, empty input, repeated finalization, and `nothing` states.
- Hex and byte-list verification, wrong digests, malformed expected values, and
  keyed verification.
- Invalid outlen values `0`, `65`, negative, fractional, and non-numeric values,
  each returning `InvalidLength` with empty output.
- Overlong keys returning `InvalidKeyLength`, malformed bytes, malformed states,
  and caller-input immutability after failures.

Commands run successfully:

- `rb test packages/crypto_blake2b/tests/crypto_blake2b_test.rbl`
- `ops-core/verify.sh crypto_blake2b target-repo`
