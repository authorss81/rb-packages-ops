# data_lru_cache

A bounded deterministic least-recently-used cache engine written in pure Redblue.

## Install and import

The package publishes its module from `src/data_lru_cache.rbl` (mirrored to `modules/data_lru_cache.rbl`, the import path used by `rb test` and `rb run`). Record-key enumeration is isolated in the internal helper module `data_lru_cache_records.rbl`, which uses an attested native `keys()` probe to read top-level field names without traversing or serializing values, enforcing field-count and cumulative UTF-8 byte budgets on field names after that native call returns (lazy/bounded core record-key enumeration is tracked as OOS-006 `[BLOCKED_BY_CORE]` in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`); the exported `keys(cache)` wrapper is declared after all internal code so it never shadows internal helpers.

```redblue
import data_lru_cache to C

set cache to C.new_cache(2)
```

## Required API

### `new_cache(capacity)`

Creates an empty cache with a positive whole-number capacity and returns it.

```redblue
set cache to C.new_cache(3)
```

A zero, negative, fractional, non-finite (NaN/infinity), non-number, or above-bound capacity is refused with a runtime error. Capacities must be whole numbers from 1 to 4096; at most 256 caches may be live in the registry at once. Across the whole registry, live entries are capped at 1024 and accounted storage bytes at 2097152 (payload text/record-key bytes plus structural node, record-key, and entry overhead); operations that would exceed either global quota fail before committing state.

### `put(cache, key, value)`

Adds or replaces a key, marks it as the most recently used entry, and evicts least-recently-used entries while the cache is over capacity. Returns the updated cache.

```redblue
set cache to C.put(cache, "alpha", 10)
```

### `get(cache, key)`

Returns the stored value and marks the key as most recently used. A missing key returns `nothing` and counts as a miss.

```redblue
set value to C.get(cache, "alpha")
```

### `evict(cache)`

Removes the least-recently-used entry and returns the updated cache. Evicting an empty cache is a no-op. The removed key and value are available as `last_evicted_key` and `last_evicted_value`.

```redblue
set cache to C.evict(cache)
```

### `size(cache)`

Returns the number of entries currently stored.

```redblue
expect C.size(cache) to be 1
```

## Additional helpers

- `peek(cache, key)` reads without changing recency.
- `contains_key(cache, key)` reports presence without changing recency.
- `keys(cache)` lists keys from least to most recently used.
- `clear(cache)` empties the cache while keeping its capacity and resets entries, hit/miss/eviction counters, and all last-hit/last-eviction observation fields.
- `capacity(cache)` returns the configured bound.
- `stats(cache)` returns a detached snapshot including `capacity`, `size`, `hits`, `misses`, `evictions`, and last-hit/last-eviction fields. Mutating the snapshot does not change the cache.
- `delete_cache(cache)` removes a cache from the bounded registry and invalidates its handle, freeing a registry slot for later `new_cache` calls.
- `hmac_sha256(key, message)` returns the lowercase hexadecimal RFC 2104 HMAC-SHA256 of two text inputs. Inputs must be text; UTF-8 keys are capped at 4096 bytes and messages at 65536 bytes, and over-cap or non-text inputs fail closed with a `data_lru_cache:` error.

## Behaviour

Keys must be immutable scalars: finite numbers within the safe range `+/-9007199254740991`, text, yes/no, or `nothing`. Lists and records are refused as keys with a runtime error. Text keys are compared verbatim without Unicode normalization, may be empty, and are limited to 1024 UTF-8 bytes; precomposed and decomposed forms are distinct keys. NaN, infinity, and out-of-safe-range numeric keys are rejected; `-0` canonicalizes to `0`, while finite fractional numbers stay distinct; numerically equivalent spellings such as `1`/`1.0`/`1e0` and `1e3`/`1000` canonicalize to a single equality- and round-trip-verified token. Every normalized key is type-tagged before internal map lookup (`t:` for text, `n:` for canonicalized numbers, `b:` for booleans, and `z:` for `nothing`), so host map coercion can never alias cross-kind keys such as `1`/`yes`, `0`/`no`, or `""`/`nothing` in either insertion order.

Each cache gets a fresh 256-bit secret derived from 64 raw bytes extracted from four distinct fresh host CSPRNG UUIDv4 samples when the runtime exposes only `uuid_generate()`; the derivation fails closed if the native `uuid_generate` binding is not attested as the host builtin (a caller-scope mock or predictable-but-unique replacement is rejected before sampling), if that CSPRNG primitive is unavailable or malformed, if bounded statistical entropy-health screening rejects the batch (low byte diversity, excessive byte frequency, repeated 16-bit pair patterns, adjacent equal/near-equal bytes), or if any sample repeats within a batch or within the bounded rolling cross-cache replay window (the oldest samples are pruned in batches so history can never become permanently exhausted); wall-clock time is never mixed as secret material. Statistical health screening rejects degenerate deterministic sequences but is documented as not itself a proof of unpredictability; the native-binding attestation supplies the trust anchor. `entropy_contract()` exposes this fail-closed policy without revealing secrets. Handles are fixed-arity authenticated capabilities with exactly `id`, `checksum`, `capacity`, and `revision`, protected by an opaque keyed HMAC-SHA256 checksum bound to immutable capability identity (`id`, `capacity`, monotonic mutation `epoch`, and handle issuance `revision`) under that secret. Handles never carry mutable observation fields; `hits`, `misses`, `evictions`, and `last_*` observations live only in the registry and are exposed exclusively through `stats(cache)`. Forged handles, tampered identity/revision/checksum fields, extra fields (including oversized attacker metadata), handles stale after `put`/`evict`/`clear`, and handles invalidated by `delete_cache` are refused with a uniform invalid-handle error. Handle validation probes only the four fixed scalar fields directly via `collections.field` and validates the exact top-level field-name set by reconstructing and comparing a fixed-arity namedtuple, never calling `keys()` on the untrusted handle and never traversing extra payloads, so cyclic, deeply shared, or oversized forged handles cannot force field-name enumeration or recursive equality; untrusted value metadata is never traversed. `get` updates live observation state and advances the handle revision without bumping the mutation epoch or replacing the caller's handle; a same-epoch handle that predates `get` hit/miss revision advances therefore remains a valid capability for every mutator (`put`, `evict`, `clear`, and `delete_cache`). By contrast, `put`/`evict`/`clear` bump the mutation epoch (and `delete_cache` removes the registry entry), so handles stale after any of those operations are refused by every read and mutator; `stats(cache)` is the authoritative current snapshot. Internal entry storage and tokens are never exposed through handles or `stats`. Hit, miss, eviction, and mutation-epoch counters are bounded below the exact-integer limit and fail closed before mutation rather than overflowing.

Values are recursively validated and defensively copied on `put`, `get`, `peek`, eviction, and statistics snapshots, so callers cannot alias or mutate cached nested lists or records through returned values or mutate cached field names through aliased key lists. Stored numeric values preserve caller semantics verbatim (including negative zero); only keys are canonicalized. Values may nest at most 128 levels, contain at most 4096 nodes, and total at most 65536 UTF-8 bytes across text and record keys; over-budget values are rejected before a registry commit. Iterative cloning is cycle-safe through the depth and node budgets: explicit self-referential list and cyclic record attempts (which Redblue value semantics unfold on copy) are rejected atomically with package-prefixed depth errors within bounded time and leave existing entries, statistics, and recency untouched. Value record field counts are checked immediately after the single internal key bridge call returns and before uniqueness-map construction or field traversal, and nested records share the remaining node budget; forged handles bypass the key bridge entirely through fixed-arity validation. Arbitrary value records require one linear native top-level `keys()` read before over-cap rejection, but never serialize values or traverse field values before rejecting. The runtime exposes no lazy/bounded record-key enumeration primitive, so native `keys(record)` still materializes the complete top-level field-name list before the package cap is applied; this is recorded as OOS-006 `[BLOCKED_BY_CORE]` in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` rather than claimed as pre-materialization bounded collection. Mutating operations validate inputs and build the next state before a single registry commit, leaving the previous state untouched on error. Measured byte totals for retained observation metadata (last key/value and last evicted key/value) are cached alongside those references and updated in O(1), so repeated misses, hits, puts, and evictions never re-traverse or re-encode a large retained value.

The module-private runtime table is lazily built on the first API call after ambient builtin attestation and reused thereafter; pre-call shadowed builtins fail closed before any table or capability exists, and bootstrap/attestation failure paths are covered in dedicated fresh-process test files so they cannot be bypassed by earlier test imports. Internal record-key enumeration uses a module-load supervisor fiber that runs every request in a fresh isolated child fiber and structurally validates replies, so an exception or host interruption inside native `keys(record)` cannot permanently brick key enumeration or attestation. The cache is deterministic in LRU ordering. The registry uses a bounded persistent map and is only updated in place for the affected cache id, avoiding whole-registry list rebuilds on every write. Each cache is bounded at 4096 entries; recency maintenance is linear in the bounded entry count because Redblue values are persistent.
