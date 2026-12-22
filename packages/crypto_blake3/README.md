# crypto_blake3

Dependency-free BLAKE3 hashing written in pure Redblue. The package implements
the BLAKE3 compression function, chunk chaining, binary Merkle tree reduction,
fixed 32-byte digests, and seekable extendable output. There are no native
extensions, FFI shims, subprocesses, or external runtime dependencies.

The algorithm follows the BLAKE3 specification and the
[BLAKE3-team/BLAKE3](https://github.com/BLAKE3-team/BLAKE3) reference
implementation (CC0-1.0 / Apache-2.0). The API shape is modeled on the Rust
`blake3` crate and the BLAKE3 C API. Expected digests in the tests are the
official BLAKE3-team test vectors.

## Install and import

```redblue
import crypto_blake3 to B
```

`packages/crypto_blake3/modules/crypto_blake3.rbl` mirrors
`src/crypto_blake3.rbl` for package-local test runs, and the repository-root
`modules/crypto_blake3.rbl` link supports `rb test` from the repository root.

## Data inputs

Every data argument accepts either:

- text, processed as its UTF-8 bytes; or
- a list of whole-number byte values from `0` to `255`.

Other values, fractional bytes, negative bytes, and out-of-range bytes raise a
catchable `crypto_blake3:`-prefixed runtime error. Caller input lists are never
mutated.

## Hashing API

### `blake3_init()`

Returns a fresh incremental hasher state.

### `blake3_update(state, data)`

Feeds text or bytes into the hasher and returns the next immutable state. A
`nothing` state is treated as a fresh hasher, so `blake3_update(nothing, data)`
works as a convenience entry point. Updates may be any size, including empty
updates, and may split the input at block or chunk boundaries.

### `blake3_finalize(state)`

Returns the 32-byte digest as a list of byte values. The state is immutable, so
finalizing the same state more than once returns the same digest. Passing
`nothing` hashes the empty input.

### `blake3_hash(data)` and `blake3_digest(data)`

One-shot helpers returning a 32-byte digest list.

### `blake3_hex(data)`

One-shot helper returning the digest as 64 lowercase hexadecimal characters.

### `blake3_xof(state_or_data, output_length, seek)`

Returns `output_length` bytes of the extendable output stream. The first
argument may be a hasher state, text, a byte list, or `nothing`. The optional
`seek` argument selects the starting byte offset and defaults to `0`.

```redblue
set state to B.blake3_update(B.blake3_init(), "abc")
set first_64 to B.blake3_xof(state, 64)
set next_64 to B.blake3_xof(state, 64, 64)
```

`blake3_xof_hex` returns the same stream as hexadecimal text.

### `blake3_reset(state)`

Returns a fresh empty hasher. Use it to reuse a state variable after a digest.

### `blake3_zeroize(state)`

Returns a zeroed marker record with an empty buffer, an empty chaining-value
stack, zero counters, and zero key words. Redblue values are immutable, so this
function cannot mutate or invalidate the source record: callers must replace
their state reference with the returned marker and discard the original (which
remains readable/finalizable if retained). A zeroized marker is deliberately
rejected by `blake3_update`, `blake3_finalize`, `blake3_xof`, `blake3_xof_result`,
`blake3_reset`, and `blake3_zeroize` instead of being silently reused.

## Errors

Invalid output requests fail through Redblue's normal `try` / `catch` path
instead of panicking or producing partial output:

- `invalid_output_length` for zero, negative, fractional, non-numeric, or
  otherwise malformed lengths and seeks;
- `output_length_overflow` when the requested length or seek exceeds the
  supported stream window;
- `counter_overflow` when advancing the 64-bit chunk counter past
  `2^64 - 1`;
- `invalid_state`, `invalid_data`, and `invalid_byte` for malformed records,
  containers, and byte values.

The non-throwing companion `blake3_xof_result(state_or_data, output_length,
seek)` returns either `{ok: yes, kind: "ok", detail: "", bytes: [...]}` or
`{ok: no, kind: "<error kind>", detail: "<message>", bytes: []}`. It maps
length/seek failures, malformed or missing-key states (`invalid_state`), and
malformed data (`invalid_data` / `invalid_byte`) into typed failures instead of
throwing.

## Bounds

The XOF result is capped at 1 MiB per request to keep pure-Redblue memory use
and interpreter work bounded. Requests beyond that limit return the
`output_length_overflow` typed error. Incremental input is not capped by this
package; chunk counters are maintained as two 32-bit words so large logical
streams do not lose precision in the Redblue number model.

## Test vectors

The test suite covers:

- the official empty-input digest
  `af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262`;
- official pattern-input vectors at block edges (`63/64/65`, `127/128/129`)
  and chunk edges (`1023/1024/1025`, `2048/2049`, `3072/3073`);
- incremental updates split at every 1024-byte chunk boundary;
- XOF output of 1, 64, and 131 bytes, including non-zero seek offsets;
- multi-chunk tree vectors for 8 KiB and 16 KiB logical streams;
- invalid lengths, invalid states, zeroization, counter overflow, and caller
  input immutability.

Run the suite with:

```sh
rb test packages/crypto_blake3/tests/
```
