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

Other values (including `nothing` as data), fractional bytes, negative bytes,
out-of-range bytes, and text that does not round-trip through UTF-8 (an
unpaired surrogate introduced across a host boundary) raise a catchable
`crypto_blake3:`-prefixed runtime error. Caller input lists are never mutated,
and updates are O(n) in the incoming byte count (no repeated tail re-slicing).

## State model and private vault

Public hasher states are immutable records with seven fields: `kind`,
`key_token`, `chunk_counter_low`, `chunk_counter_high`, `cv_stack`, `buffer`,
and `seal`. They never contain raw key words.

The `seal` field is a full keyed BLAKE3 authentication tag over a canonical
byte encoding of the state (kind, opaque key handle, counters, chaining-value
stack, pending buffer length, and the complete pending buffer bytes).
The seal key and the
per-owner key-handle registry live in a module-private vault created at module
load. Every internal helper (including state guards, vault operations, clock
sampling, and random-source validation) is a module-scope closure variable, not
a callable module function; no module property, index, or callable factory
exposes the vault or any `_b3_*` helper, and no clock-injection or
revocation-seeding test seam exists in production. Consumers can read a state
record and its seal but cannot call internal guards to recover `key_words`,
recompute a valid seal for a tampered record, reset the secret, reset the
monotonic clock, force unkeyed epoch rollover, or mint a state accepted by the
real vault.
Structural validation remains fail-closed: unexpected fields (including any
raw `key` field), malformed counters/stacks/buffers, malformed UTF-8 key
handles (including host-smuggled unpaired surrogates), unknown or cross-mode
handles, expired handles, and stale seals are rejected with `invalid_state`.

Message hashing uses 64-bit chunk counters and 64-bit progress offsets, so
keyed and derive-key XOF/derive paths remain defined for messages whose final
block lies beyond 4 GiB.

## Hashing API

### `blake3_init()`

Returns a fresh incremental hasher state.

### `blake3_update(state, data)`

Feeds text or bytes into the hasher and returns the next immutable state.
`state` must be a live state returned by `blake3_init`/`blake3_update`;
`nothing` is rejected with `invalid_state` (it is never treated as a fresh
unkeyed hasher). `nothing` is also never accepted as data. Each update call
accepts at most `max_input_bytes = 32768` bytes (larger inputs fail closed with
`unsupported_range`); callers can still stream arbitrary total input through
multiple bounded updates, including empty updates and splits at block or chunk
boundaries. The state seal is a keyed BLAKE3 MAC over the canonical state
including the full pending buffer, so per-update seal work is bounded by the
1024-byte chunk window instead of re-sealing the whole absorbed prefix or
building a full multi-block tree MAC on every tiny update.

### `blake3_finalize(state)`

Returns the 32-byte digest as a list of byte values. The argument must be a
live hasher state returned by `blake3_init`/`blake3_update`; `nothing`, raw
text, byte lists, or numbers raise `invalid_state` so data cannot be silently
re-hashed as a state. The state is immutable, so finalizing the same state more
than once returns the same digest.

### `blake3_hash(data)` and `blake3_digest(data)`

One-shot helpers returning a 32-byte digest list.

### `blake3_hex(data)`

One-shot helper returning the digest as 64 lowercase hexadecimal characters.

### Keyed hashing (`blake3_keyed_*`)

- `blake3_keyed_init(key)` returns a keyed incremental hasher state; `key` must
  be exactly 32 bytes (text or byte list).
- `blake3_keyed_init_owned(key, owner)` creates a handle owned by an explicit
  logical caller label (non-empty text of at most 256 UTF-8 bytes).
- `blake3_keyed_init_with_policy(key, owner, ttl_seconds)` additionally sets a
  positive finite TTL in seconds for that handle.
- `blake3_keyed_hash(key, data)` returns the 32-byte keyed digest.
- `blake3_keyed_hex(key, data)` returns the keyed digest as hex.
- `blake3_keyed_verify(key, data, expected)` returns `yes` only when `data`
  hashes under the 32-byte `key` to `expected`. `expected` may be a 32-byte
  list or 64-character hex text. Verification is non-throwing: malformed tags,
  invalid keys, and invalid data all return `no`.
  The 32-byte comparison touches every byte before returning its verdict.
- `blake3_keyed_verify_hex(key, data, expected_hex)` is the hex-oriented alias.
- `blake3_keyed_xof(key, data, output_length)` and
  `blake3_keyed_xof_seek(key, data, output_length, seek)` return keyed XOF bytes.
- `blake3_keyed_xof_result(key, data, output_length, seek)` is the typed-result
  companion (`invalid_key`, `invalid_data`, `invalid_byte`,
  `invalid_output_length`, `unsupported_range`).
- `blake3_reset(state)` preserves the exact mode (including derive-key and
  context-keyed mode flags) and the opaque key handle of the state without
  re-registering key material.

Keys of the wrong length fail closed with `invalid_key` through the typed API
(and a catchable runtime error through the throwing API). Public keyed and
derive-key state records expose only an opaque `key_token`; they never contain
the caller's raw key words or the derived context key. Unkeyed states also
carry a unique opaque `u:` lineage handle so revocation is scoped per state
lineage. `blake3_invalidate` removes keyed/derive handles from the private
registry and scrubs the handle record, genuinely erasing the key material for
every state sharing the handle, and revokes unkeyed lineage handles so every
state sharing that unkeyed lineage is rejected. State verification retains no
secret-derived seal, canonical-byte, or progress cache: every state --
including repeated genuine states, forged or tampered records, guessed seals,
and any changed public field or pending-buffer byte -- recomputes the full
keyed BLAKE3 MAC over its canonical bytes, so there is no cache-hit fast path
that could confirm byte guesses. Expired handles are scrubbed on
verification and resolution. State verification authenticates the complete
keyed seal before sampling the clock or sweeping the registry, so forged or
tampered state records cannot advance shared clock failure/stall counters or
mutate key handles.

Key handles are bounded per caller/tenant, per key-material principal, and by
TTL: `B3_KEY_CALLER_QUOTA = 64` is the enforced caller-level ceiling across
all key material, `B3_KEY_PRINCIPAL_QUOTA = 64` is the per-principal ceiling,
`B3_KEY_MIN_PRINCIPALS = 8` remains the documented independent-principal floor,
`B3_KEY_OWNER_MAX = 256` UTF-8 bytes for an owner-label metadata value,
`B3_KEY_TTL_SECONDS = 300` by default, `B3_KEY_TTL_MAX_SECONDS = 3600` as the
enforced maximum, and the global backstop `B3_KEY_REGISTRY_MAX = 512`. Quota
buckets bind per-key to a private-key MAC fingerprint of the key words, and
per-caller to the authenticated owner/caller identity supplied by the
embedding host, so one caller cannot multiply allowance by minting arbitrary
keys or by changing key material under the same label. Default no-owner APIs
share one anonymous caller bucket. Owner labels remain per-entry metadata for
scoped diagnostics. To prevent a small set of principals from pinning the
entire global pool, the effective per-principal cap is also capped by a
dynamic proportional fair share that shrinks as more distinct principals
become active, reserving capacity for newcomers while still allowing the
global registry to fill across many distinct principals. TTL expiry is
measured against a non-decreasing wall-clock floor: backward clock steps and
persistent stalls fail closed (`clock_unavailable`) instead of freezing time
and extending handle lifetimes. Equal timestamps within one OS clock tick or
under rapid probing are coalesced rather than treated as clock failures, so a
coarse clock cannot be poisoned into a shared-key availability DoS; only a
sustained stall over `B3_CLOCK_STALL_SAMPLE_LIMIT` consecutive samples fails
closed. Expired handles are scrubbed on the verification and resolution paths
as well as on registration and size checks, so probing expired states cannot
retain key material. Capacity is fail-closed: at the caller cap registration
raises `key_caller_limit`; at the per-principal fair-share cap it raises
`key_owner_limit`; and when the global registry is full it raises
`key_registry_limit` without evicting foreign principals. Live authenticated
handles, including reset and update descendants sharing a handle, are never
silently evicted or revoked; callers must explicitly invalidate unused states
or wait for TTL expiry.
`blake3_registry_stats(owner, authorization)` sweeps expired handles before
reporting read-only, redacted `{handles, owners}` counts without exposing
tokens, key words, or bucket identities. Because owner labels are
caller-controlled metadata, unauthenticated calls (no `authorization`) return
a fully redacted `{handles: 0, owners: 0}` record after validating any supplied
owner syntax. A caller must present either a live keyed/derive state record or
a 32-byte key whose principal currently owns at least one live handle entry.
Globally `owners` counts live key-principal buckets; when `owner` is supplied,
the counts are scoped to that label and are returned only if the authorizing
key owns a live handle under that same label, preventing cross-tenant label
enumeration.

### Key derivation (`blake3_derive_key*`)

- `blake3_derive_key_init(context)` derives the 32-byte context key from the
  context string and returns a derive-key state.
- `blake3_derive_key_init_owned(context, owner)` and
  `blake3_derive_key_init_with_policy(context, owner, ttl_seconds)` provide the
  same per-owner/TTL handle ownership as the keyed initializers.
- `blake3_derive_key(context, material)` returns the 32-byte derived key.
- `blake3_derive_key_hex(context, material)` returns it as hex.
- `blake3_derive_key_len(context, material, output_length)` returns XOF bytes
  from the derive-key mode (e.g., 64 bytes when exporting a longer key).

### `blake3_xof(state_or_data, output_length, seek)`

Returns `output_length` bytes of the extendable output stream. A zero-length
request returns an empty byte list, matching BLAKE3's empty-output support. The
first argument may be a live hasher state, text, or a byte list; `nothing` is
rejected. The optional `seek` argument selects the starting byte offset and
defaults to `0`.

```redblue
set state to B.blake3_update(B.blake3_init(), "abc")
set first_64 to B.blake3_xof(state, 64)
set next_64 to B.blake3_xof(state, 64, 64)
```

`blake3_xof_hex` returns the same stream as hexadecimal text.

### `blake3_reset(state)`

Returns a fresh empty hasher in the same mode and with the same key as `state`
(plain, keyed, derive-key, or context mode). `nothing` is rejected.

### `blake3_invalidate(state)`

Removes the opaque key handle used by `state` from the private key registry and
returns an unusable invalidation marker with an empty buffer, an empty
chaining-value stack, zero counters, and no key material. For keyed and
derive-key states this genuinely erases the key words from runtime storage:
after invalidation, the original state record and any other state sharing that
handle (including reset/update descendants) fail closed with `invalid_state` in
`blake3_update`, `blake3_finalize`, `blake3_xof`, `blake3_xof_result`,
`blake3_reset`, and `blake3_invalidate`. For unkeyed states, invalidation
revokes the state's unique lineage handle, so the original record with its
pending plaintext buffer and any reset/update descendants sharing that handle
are likewise rejected by every hasher API; unrelated unkeyed lineages remain
usable regardless of how many other lineages were invalidated. Revocation is
recorded in a bounded exact tombstone set (`B3_UNKEYED_REVOKED_MAX = 1024`,
bucket-indexed without probabilistic false positives). Unkeyed lineage handles
embed a bounded creation timestamp and expire after
`B3_UNKEYED_REVOCATION_TTL_SECONDS = 300` seconds; expired tombstones are
safely garbage-collected because the historical lineage timestamp also fails
closed, so a retained copy of an invalidated state cannot become valid again
after arbitrary later invalidations or after tombstone GC, and no unrelated
live unkeyed state can be falsely rejected. If the bounded revocation set is
full of unexpired tombstones, a new unkeyed invalidation fails closed with the
typed `revocation_limit` error; core hashing, XOF, and fresh unkeyed states
remain usable, and capacity is reclaimed once old lineages expire. Because
public state records are immutable values, revocation is enforced at every
guard/API entry point and the returned marker is fully zeroized; the original
caller-held immutable record cannot be mutated in place, but its plaintext
buffer is inaccessible through every hasher API. The marker itself is rejected
by every hasher API instead of being silently reused.

`blake3_keyed_xof_result(key, data, output_length, seek)` validates the output
length and seek range before validating the key or hashing data, matching the
non-keyed `blake3_xof_result` contract.

## Errors

Invalid output requests fail through Redblue's normal `try` / `catch` path
instead of panicking or producing partial output:

- `invalid_output_length` for negative, fractional, non-numeric, non-finite,
  or otherwise malformed lengths and seeks;
- `unsupported_range` when the requested length, seek, or input size exceeds
  the supported bounded-work window;
- `counter_overflow` when advancing the 64-bit chunk counter past
  `2^64 - 1`;
- `invalid_state`, `invalid_data`, and `invalid_byte` for malformed records,
  containers, and byte values;
- `invalid_owner`, `invalid_ttl`, `key_caller_limit`, `key_owner_limit`,
  `key_registry_limit`, `unauthorized`, and `revocation_limit` for invalid
  key-handle ownership policies, unauthorized stats diagnostics, or exhausted
  fail-closed bounds (including the bounded unkeyed revocation set).

The non-throwing result companions `blake3_update_result`,
`blake3_xof_result`, and `blake3_keyed_xof_result` return either
`{ok: yes, kind: "ok", detail: "", bytes: [...]}` or
`{ok: no, kind: "<error kind>", detail: "<message>", bytes: []}`. They map
length/seek failures, malformed or missing-key states (`invalid_state`),
malformed data (`invalid_data` / `invalid_byte`), and clock/host failures
(`clock_unavailable`, `host_failure`) into typed failures instead of allowing
a runtime error to escape.

## Bounds

`blake3_limits()` returns the active policy as a record
(`max_output_bytes`, `max_input_bytes`, `max_seek`, `key_length`,
`state_fields`, `state_kinds`, `key_registry_max`, `key_owner_max`,
`key_caller_quota`, `key_ttl_seconds`, `key_ttl_max_seconds`,
`unkeyed_revoked_max`, `unkeyed_revocation_buckets`,
`unkeyed_revocation_ttl_seconds`, and the BLAKE3 mode flags; legacy
`unkeyed_revoked_bloom_bits`/`unkeyed_revoked_bloom_hashes` fields remain for
wire compatibility even though revocation now uses the bounded exact set).
`blake3_registry_stats(owner, authorization)` sweeps expired handles first and
returns a secret-free, redacted snapshot `{handles, owners}` of live key
handles: unauthenticated or unauthorized calls receive zero counts, and
authenticated calls only see scoped counts for a label their key owns live
handles under, without exposing tokens or key material.

The XOF result is capped at 8 KiB (`max_output_bytes = 8192`, at most 128 root
compressions) and each input call is capped at 32 KiB
(`max_input_bytes = 32768`) so pure-Redblue memory use and interpreter work stay
bounded per call; requests at the limit succeed and requests one byte beyond it
return the `unsupported_range` typed error. Starting seeks are allowed from `0`
to `2^53 - 1` (the exact-integer range of Redblue numbers; BLAKE3 itself allows
seeks up to `2^64 - 1`), subject to
`seek + output_length <= 2^53 - 1` so the selected byte window remains exact.
Seeks are computed directly on the root output block without streaming from
zero, so requests such as `blake3_xof(state, 1, 4096)` and
`blake3_xof(state, 1, 9007199254740990)` cost only the requested output length.
Streaming across multiple bounded update calls can still hash arbitrarily large
logical inputs; chunk counters are maintained as two 32-bit words so large
logical streams do not lose precision in the Redblue number model. The final
chunk at counter `2^64 - 1` can be finalized and streamed via XOF, but a hasher
at that maximum counter refuses any further data that would require a next
chunk. Incremental states authenticate only the bounded pending buffer
incrementally, so tiny updates do not trigger an unbounded re-seal of previously
absorbed chunks.

## Side-channel notes

This is a pure-Redblue implementation, so it is **not** constant-time and must
not be treated as a side-channel-hardened boundary for keyed-hashing or
derive-key secrets against a hostile local observer. The keyed state-seal checks and
32-byte `blake3_keyed_verify` comparison avoid explicit early exits on
secret-dependent mismatches, and compression loops are fixed-width, but the
nibble XOR table is indexed by intermediate compression bytes and interpreter
dispatch, arithmetic, allocation, and garbage collection can still leak timing
or memory-access information. For secret keys
that require constant-time behavior, keep the key outside this implementation
or wrap it in a native constant-time boundary. Public state records keep key
material out of caller-visible fields, the seal key/registry are held in the
module-private vault, and `blake3_invalidate` removes keyed/derive-key handles
from that registry and revokes unkeyed lineage handles; there is no
secret-derived state-progress cache and the interpreter process itself is not a
hardened memory-zeroization boundary. The keyed-verify and seal-word comparators
strictly validate every element (malformed types/ranges are folded into an
arithmetic validity mask rather than coerced or thrown) and select their verdict
arithmetically without branching on secret byte mismatches; uniform-work state
verification still recomputes the full keyed seal MAC on every call.
The state-seal key is derived from three validated, distinct v4 UUIDs from the
runtime's OS CSPRNG-backed `uuid.generate()` source, hashed with BLAKE3.

## Test vectors

The test suite covers:

- the official empty-input digest
  `af1349b9f5f9a1a6a0404dea36dcc9499bcb25c9adc112b7cc9a93cae41f3262`;
- official pattern-input vectors at block edges (`63/64/65`, `127/128/129`)
  and chunk edges (`1023/1024/1025`, `2048/2049`, `3072/3073`);
- incremental updates split at every 1024-byte chunk boundary, including tiny
  incremental-DoS amortization coverage;
- XOF output of 0, 1, 64, and 131 bytes, including non-zero seek offsets and
  independent high-counter vectors at and across the `2^38` output-block
  boundary (the first seek exercising the high 32-bit counter word) for
  unkeyed, keyed, derive-key, and multi-chunk inputs;
- multi-chunk tree vectors for 8 KiB and 16 KiB logical streams;
- official keyed-hash and derive-key vectors at 0, 1, 64, and 1024 bytes, plus
  a 31 KiB official keyed vector for large-input coverage;
- invalid lengths and non-finite inputs, malformed or mutated states (including
  raw-key-field rejection, forged or cross-mode key handles, tampered seals,
  read-capability forgery attempts, and inaccessible private-vault globals),
  invalidation markers and real key registry erasure, per-owner/TTL registry
  isolation and DoS attribution, key-principal quota isolation against
  unauthenticated owner-label squatting and multi-label quota multiplication,
  fail-closed live-handle survival across global saturation, permanent unkeyed
  revocation saturation without historical replay or fail-open, live registry stats sweeping,
  expiry scrubbing on the verify and resolve paths, and seal-cache scrubbing, rejection of `nothing` where a state is
  required, keyed verify positive/negative coverage, exhaustive 8-bit XOR
  equivalence, counter overflow and the `2^64 - 1` / `2^64 - 2` boundary with
  independent known-answer vectors, context-mode reset preservation, 32-bit
  carry with tree merging, unaligned seeks across 64-byte output blocks, the
  8 KiB XOF ceiling, exact maximum/seek boundaries, input work caps, keyed-XOF invalid
  length/seek ordering, caller input aliasing and immutability, Unicode and
  malformed data paths, and invalid keys/contexts.

Run the suite with:

```sh
rb test packages/crypto_blake3/tests/
```
