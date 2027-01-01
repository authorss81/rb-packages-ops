# data_lru_cache

A bounded deterministic least-recently-used cache engine written in pure Redblue.

## Install and import

The package publishes its module from `src/data_lru_cache.rbl`, with `src/data_lru_cache.rb` kept as a byte-for-byte compatibility mirror; `modules/data_lru_cache.rbl` is the import path used by `rb test` and `rb run`. Record-key enumeration is isolated in the internal helper module `modules/data_lru_cache_records.rbl` so the exported `keys(cache)` API never shadows the ambient record builtin.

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

## Behaviour

Keys must be immutable scalars: finite numbers within the safe range `+/-9007199254740991`, text, yes/no, or `nothing`. Lists and records are refused as keys with a runtime error. Text keys are compared verbatim without Unicode normalization, may be empty, and are limited to 1024 UTF-8 bytes; precomposed and decomposed forms are distinct keys. NaN, infinity, and out-of-safe-range numeric keys are rejected; `-0` canonicalizes to `0`, while finite fractional numbers stay distinct.

Each cache gets a fresh 256-bit secret derived from host CSPRNG UUIDv4 samples (failing closed on weak/repeated samples). Handles carry an opaque keyed HMAC-SHA256 checksum bound to immutable capability identity (`id`, `capacity`, and monotonic mutation `epoch`) under that secret. Forged handles, tampered identity/checksum fields, malformed or structurally over-budget metadata fields, extra or missing fields, handles stale after `put`/`evict`/`clear`, and handles invalidated by `delete_cache` are refused with a uniform invalid-handle error. Visible statistics and `last_*` fields on a handle are an advisory issuance snapshot, not authenticated store state; `get` updates live state without replacing the caller's handle, and `stats(cache)` is the authoritative current snapshot. Internal entry storage and tokens are never exposed through handles or `stats`. Hit, miss, eviction, and mutation-epoch counters are bounded below the exact-integer limit and fail closed before mutation rather than overflowing.

Values are recursively validated and defensively copied on `put`, `get`, `peek`, eviction, and statistics snapshots, so callers cannot alias or mutate cached nested lists or records through returned values. Values may nest at most 128 levels, contain at most 4096 nodes, and total at most 65536 UTF-8 bytes across text and record keys; over-budget values are rejected before a registry commit. Mutating operations validate inputs and build the next state before a single registry commit, leaving the previous state untouched on error.

The cache is deterministic in LRU ordering. The registry uses a bounded persistent map and is only updated in place for the affected cache id, avoiding whole-registry list rebuilds on every write. Each cache is bounded at 4096 entries; recency maintenance is linear in the bounded entry count because Redblue values are persistent.
