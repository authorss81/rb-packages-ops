# ai_random_projection

Pure Redblue random-projection locality-sensitive hashing for cosine
similarity. It builds a seeded Gaussian projection matrix, thresholds each
projection into one bit, groups the bits into bands, and returns indexed
neighbors whose cosine similarity meets a requested threshold. It has no FFI,
C/Rust shim, or host dependency.

Concept id: `ai_ai_random_projection`

## Install and import

```redblue
import ai_random_projection to R

set index to R.rp_init({num_perm: 128, band_size: 8, seed: 42})
set index to R.rp_index(index, "alpha", [1, 0, 0])
set index to R.rp_index(index, "beta", [0, 1, 0])

set matches to R.rp_query(index, [1, 0, 0], 0.99)
expect matches to be ["alpha"]
```

## Configuration

`rp_init` accepts either a record or positional arguments. The defaults are
`num_perm = 128`, `band_size = 4`, and `seed = 42`.

```redblue
set first to R.rp_init({num_perm: 64, band_size: 8, seed: 7})
set second to R.rp_init(64, 8, 7)
```

| Field | Aliases | Meaning |
| --- | --- | --- |
| `num_perm` | `num_hashes`, `numhash`, `permutations` | Number of projection bits. Must be a whole number from 1 to 65536. |
| `band_size` | `band_width`, `bandsize`, `band` | Bits per band. Must divide `num_perm` exactly. |
| `num_bands` | `bands`, `n_bands` | Alternative to `band_size`; must divide `num_perm`. |
| `seed` | `salt`, `random_seed` | Non-negative whole number up to 4294967295. |
| `dimension` | `dim`, `dims`, `n_features`, `vector_size` | Optional fixed vector length. Inferred from the first indexed vector otherwise. |

If `num_perm` is not divisible by the band size, `rp_init` raises a catchable
`InvalidConfigError`. Two indexes created with the same seed and configuration
produce identical hashes for the same vector.

## API

### `rp_init(options...)`

Creates an empty index. See the configuration table above.

### `rp_index(index, key, vector)`

Adds or replaces a vector. `key` may be text or a number. For convenience the
argument order `rp_index(index, vector, key)` is accepted, and a record with
`key`/`id` plus `vector`/`embedding`/`vec` fields may be passed instead. If the
key is omitted, the current entry count is used as the key.

The vector must be non-empty and contain only finite numbers. Empty vectors,
NaN/infinity elements, and vectors whose length differs from the index
dimension raise a catchable `InvalidInputError` before anything is stored. If
the index has no fixed dimension, the first indexed vector sets it.

### `rp_query(index, vector, threshold, options)`

Returns the keys of band candidates whose exact cosine similarity is greater
than or equal to `threshold`. The threshold defaults to `0`. Pass
`{details: yes}` to receive records `{key, score, vector}` instead of keys.
`{limit: n}`, `{top_k: n}`, `{topk: n}`, or `{k: n}` truncates the result.

```redblue
set nearest to R.rp_query(index, [1, 0, 0], 0.9, {details: yes})
set first_key to nearest[0].key
```

### `rp_remove(index, key)`

Returns a new index without `key`. Removing a missing key is a no-op.

### `rp_serialize(index)` and `rp_deserialize(text)`

`rp_serialize` returns deterministic text that includes the configuration,
dimension, keys, and vectors. `rp_deserialize` restores an equivalent index;
band hashes are recomputed from the same seed, so queries behave identically.
Keys may contain arbitrary characters, including the serialization delimiters.

```redblue
set saved to R.rp_serialize(index)
set restored to R.rp_deserialize(saved)
```

### Helpers

- `rp_hash(index, vector)` / `rp_signature(index, vector)` return the projection
  bit list.
- `rp_bands(index, vector)` returns the band hash strings.
- `rp_contains(index, key)` reports whether a key is indexed.
- `rp_size(index)` returns the number of indexed keys.
- `rp_items(index)` returns the stored entry records.
- `rp_empty(index)` returns the same configuration with no entries.

## Error behavior

All failures are catchable Redblue runtime errors. Configuration problems use
`InvalidConfigError` (bad `num_perm`, indivisible bands, bad seed or dimension).
Vector and index-shape problems use `InvalidInputError` (empty or non-finite
vectors, mismatched dimensions, malformed serialized text). Validation happens
before mutation, so a failed index call leaves the index unchanged.

## Tests

```bash
rb test tests/ai_random_projection_test.rbl
```

## Attribution

Random-projection LSH semantics follow datasketch `RandomProjectionLSH`
(MIT, https://github.com/ekzhu/datasketch). The implementation is original pure
Redblue code with a seeded Box-Muller Gaussian generator, deterministic band
hashing, and no native bindings.
