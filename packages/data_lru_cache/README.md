# data_lru_cache

A bounded deterministic least-recently-used cache engine written in pure Redblue.

## Install and import

The package publishes its module from `src/data_lru_cache.rb`; `modules/data_lru_cache.rb` is the import path used by `rb test` and `rb run`.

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

A zero, negative, fractional, or non-number capacity is refused with a runtime error.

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
- `clear(cache)` empties the cache while keeping its capacity.
- `capacity(cache)` returns the configured bound.
- `stats(cache)` returns the current cache record, including `hits`, `misses`, and `evictions`.

## Behaviour

Keys are compared structurally, so numbers, text, booleans, lists, and records are all valid keys. The cache is deterministic: the order of entries is the only recency state, with no clocks or random values. The implementation is pure Redblue and uses only lists and records; operations scan the entry list, giving `O(n)` lookup and update for a cache of `n` entries.
