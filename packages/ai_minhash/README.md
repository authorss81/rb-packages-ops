# ai_minhash

Pure Redblue MinHash near-duplicate sketch.

`ai_minhash` turns text or token sets into fixed-length MinHash signatures using
deterministic seeded hash permutations. Signatures can be compared with an
estimated Jaccard similarity and merged element-wise; merging is associative and
symmetric.

## API

- `shingle_text(text, size, options)` — word shingles (default size `3`) or
  character shingles with `{mode: "char"}`.
- `minhash_signature(value, num_perm, options)` — fixed-length signature. `value`
  may be text or a list of tokens. `num_perm` defaults to `128`; `options` accepts
  `seed` and shingle settings (`shingle_size`, `mode`, `lowercase`).
- `jaccard_estimate(left, right)` — fraction of matching signature positions,
  from `0.0` to `1.0`.
- `merge_signatures(left, right)` — element-wise minimum of equal-length
  signatures.
- `signature_length(signature)` — validated signature length.

## Behavior

- Identical token sets produce identical signatures and estimate `1.0`.
- Disjoint non-empty sets estimate near `0.0`.
- Every successful signature has exactly `num_perm` entries.
- Empty input is represented by a signature of `4294967296` sentinels, so an
  empty set compared with a non-empty set estimates `0.0`.
- Invalid, non-positive, fractional, or oversized inputs raise catchable package
  errors instead of panicking.

## Example

```redblue
import ai_minhash to M

set left to M.minhash_signature("the quick brown fox", 128)
set right to M.minhash_signature("the quick brown fox", 128)
expect M.jaccard_estimate(left, right) to be 1.0
expect length(M.merge_signatures(left, right)) to be 128
```
