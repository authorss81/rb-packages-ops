# ai_cosine_similarity

Pure Redblue vector cosine similarity primitives for embeddings, semantic
search, and nearest-neighbour scoring. It provides the dot product, the L2
vector norm, normalization, cosine similarity, and a stable score-based ranking
helper. It has no FFI, C/Rust shim, or host dependency.

Concept id: `ai_ai_cosine_similarity`

## Install and import

The package exposes the module `ai_cosine_similarity` from
`src/ai_cosine_similarity.rbl`.

```redblue
import ai_cosine_similarity to C

set score to C.cosine_similarity([1, 0], [1, 0])
```

## Representation

A vector is a non-empty list of finite numbers. Every public function validates
the input and raises a catchable Redblue runtime error for malformed vectors.
Vectors are capped at 131,072 components and functions never modify their
arguments. Ranking also accepts at most 32,768 candidates and rejects calls
whose weighted work exceeds 1,048,576 units, so a single call has a predictable
work bound. Component work is charged pre-emptively and explicitly for every
pass: query components twice (scale and norm), each candidate component three
times for preparation (scale, norm, and dot, even for candidates later
discarded by a limit), and each returned result's components once more for the
normalized output vector. Candidate, score, and options records are queried
only for their documented fixed field names instead of materializing every key;
each fixed-field probe is charged to the same budget, as is sort work (one
charge per item per merge level). `rank_by_score` validates limits and candidate
counts before preparing the query, and scales the query once before scoring
candidates. Returned ranked `value` snapshots are deep-copied (lists and records with
their original key/value shape, including non-identifier, reserved, empty, and
Unicode record keys; bounded by depth 32 and 262,144 nodes per call) so nested
mutation cannot alias caller-owned inputs. Records are rebuilt natively rather
than through a JSON round-trip, preserving exact field value types and never
coercing signed zero or rejecting values JSON cannot represent. Only immutable
primitives (`nothing`, booleans, numbers, text) and nested lists/records are
copyable; other runtime values such as objects/deques, dates, bigints, or
decimals fail closed instead of being aliased by reference. Only values that
are actually returned after truncation are copied, and an over-limit payload
fails closed.

Norm and cosine calculations scale by the largest component magnitude first, so
very large and very small finite inputs do not overflow or underflow
prematurely. Sums use compensated (Kahan) accumulation for high-dimensional
accuracy. Normalization divides the scaled components directly, so it is stable
even when the true norm exceeds the representable number range. A dot product or
norm whose true result leaves the finite number range is rejected with a
catchable error instead of leaking a non-finite value.

`dot_product` first evaluates the direct compensated sum. If an intermediate
product or partial sum overflows while the true sum is still finite, it retries
with per-vector scaling, so extreme cancellation such as
`dot_product([1e308, 1e308], [2, -1])` returns `1e308` instead of failing.
A dot product whose true value leaves the finite range is still rejected.

The overflow fallback classifies each term: products that are already finite
are summed with magnitude partitioning and compensated expansion, while only
overflowing products are rescaled. This keeps a small residual that survives
after huge terms cancel, for example
`dot_product([1e308, 1e-300, -1e308], [1e308, 1e308, 1e308])` returns `1e8`
and `dot_product([1e308, 1e308, -1e308, -1e308], [1, 1, 1, 1])` returns `0`
even though the naive partial sums overflow.

## API

### `dot_product(first, second)`

Returns the scalar dot product of two equal-length vectors.

```redblue
expect C.dot_product([1, 2, 3], [4, 5, 6]) to be 32
expect C.dot_product([1, 0], [0, 1]) to be 0
```

### `vector_norm(vector)`

Returns the Euclidean (L2) norm of a vector. The zero vector has norm `0`.

```redblue
expect C.vector_norm([3, 4]) to be 5
expect C.vector_norm([0, 0, 0]) to be 0
```

### `normalize_vector(vector)`

Returns a unit-length copy of the vector. Normalizing the zero vector raises a
runtime error because it has no direction.

```redblue
set unit to C.normalize_vector([3, 4])
expect unit[0] to be 0.6
expect unit[1] to be 0.8
```

### `cosine_similarity(first, second)`

Returns the cosine similarity in the range `-1` to `1`: `1` for parallel
vectors, `0` for orthogonal vectors, and `-1` for opposite vectors. The
similarity of a zero vector is undefined and raises a runtime error. Results are
clamped to `[-1, 1]` to absorb floating-point rounding.

```redblue
expect C.cosine_similarity([1, 2, 3], [1, 2, 3]) to be 1
expect C.cosine_similarity([1, 0], [0, 1]) to be 0
expect C.cosine_similarity([1, 0], [-1, 0]) to be -1
```

### `rank_by_score(query, candidates, options)`

Scores every candidate against `query` with cosine similarity and returns
records `{index, score, vector, value}` sorted by descending score. `vector` is
a normalized copy of the candidate vector and `value` is a deep-copied snapshot
of the original candidate (value or record), so caller metadata is preserved
without sharing nested mutable state. Ties keep their original input order. An
empty candidate list returns an empty list, but the query is still validated
before the empty result is returned.

A candidate may be a vector or a record containing a `vector`, `embedding`, or
`vec` field. Aliases are checked in that order and the first present field with
a non-`nothing` value wins. The optional third argument may be a limit number or
a record with `limit`, `top_k`, `topk`, or `k`. Alias values that are `nothing`
are skipped so a later valid alias can still apply, and a record with no
recognized limit field means unlimited results.

```redblue
set ranked to C.rank_by_score([1, 0], [[0, 1], [1, 0], [0.6, 0.8]])
expect ranked[0].index to be 1
expect ranked[0].score to be 1

set top to C.rank_by_score([1, 0], [[0, 1], [1, 0]], {limit: 1})
expect length(top) to be 1
```

Passing `nothing` as the `candidates` argument is rejected in vector mode; a
malformed or missing candidate list never silently reinterprets the query as a
list of scores. Raw score ranking is available either through the dedicated
`rank_scores(scores, options)` entry point or by passing the explicit
`{mode: "score"}` option:

```redblue
set ranked to C.rank_scores([0.2, 0.9, 0.5])
expect ranked[0].index to be 1
expect ranked[0].score to be 0.9

set explicit to C.rank_by_score([0.2, 0.9, 0.5], nothing, {mode: "score"})
expect explicit[0].score to be 0.9
```

`rank_scores` accepts numbers or records with a finite numeric `score` field and
returns records `{index, score, value}` in descending score order. The optional
`options` argument has the same limit forms as `rank_by_score`. `{mode:
"vector"}` only selects vector mode explicitly; `{mode: "score"}` with a
non-`nothing` candidate list is rejected, and unknown mode values raise a
prefixed error. In both modes the query/score list is validated before the
result is computed, so an empty raw score list returns `[]` while an empty
vector query raises an error.

Ranking work is bounded across vector components, fixed-field record probes,
and sorting cost. Candidate, score, and options records are probed only for
their documented fixed field names via caught field lookups instead of
materializing the entire key set, and each probe is charged pre-emptively to the
same `ACS_MAX_RANK_WORK` budget as vector components and sort work, so
adversarial records with many fields cannot exhaust work ahead of enforcement. Ranking ties use
an explicit composite merge-sort comparator that orders by descending numeric
score and then ascending numeric original index, so equal scores keep input
order deterministically without depending on sort stability or stringified
fields.

### Aliases

`dot`, `norm`, `normalize`, `cosine`, `cosine_sim`, and `rank` delegate to the
canonical functions above. `cosine_distance` computes
`0.5 * ||u - v||^2` directly over the independently normalized vectors instead
of subtracting from a clamped similarity, preserving near-identical direction
separation far below floating-point ulps at similarity 1.

## Error behavior

Vectors must be non-empty lists of finite numbers, and paired vectors must have
the same length. The following conditions raise a catchable Redblue runtime
error:

- a non-list, empty, or over-limit vector
- a list containing a non-number, non-finite, or nested element
- paired vectors of different lengths
- cosine similarity or normalization of a zero vector
- a dot product or norm outside the finite number range
- a candidate that is neither a vector nor a record with a non-`nothing` vector field
- a candidate alias present with an invalid (non-list or non-numeric) value
- more than 32,768 candidates, ranking work (components, fixed-field record probes, and sort work) above 1,048,576 units, or a returned ranked `value` whose nested copy exceeds the depth/node copy bounds
- a candidate vector whose length differs from the query
- a negative or fractional limit, a non-number/non-finite limit, or an invalid options value
- a scored candidate without a numeric score
- `nothing` as `candidates` in `rank_by_score` without an explicit `{mode: "score"}` option

All implementation helpers are module-private functions that are never added to
the export list, so callers cannot invoke internal validation or abort helpers
directly through the import namespace. Every validation failure
goes through a bounded package failure helper that first raises through
Redblue's assertion path with the package prefix and then falls through a
chain of independent barriers (text-to-number conversion, division by zero, an
out-of-domain math call, bounds-checked list indexing, and finally explicit
semantic builtin failures: a missing-field lookup and a malformed namedtuple
construction) if a host compiles assertions out or turns arithmetic and
out-of-bounds reads into permissive values. The barrier has no recursion or
loops, and error helpers never return a sentinel as a successful result.

Dot-product scaling constants are exact finite binary64 literals rather than
module-load `math.pow` calls, and every scaled dot/norm/summation path validates
their finiteness and positivity before use so a broken host math library cannot
silently zero or corrupt results.

Invalid limit values use distinct messages: non-number/non-finite shapes report
`limit must be a non-negative finite whole number`, negative numbers report
`limit must not be negative`, and fractional numbers report `limit must be a
whole number`. All errors are prefixed with `ai_cosine_similarity:`.

Numeric helper paths validate every intermediate used by dot products, norms,
cosine similarity, normalization, ranking preparation, and power-of-two scale
estimation. Host arithmetic overflow, division-by-zero, or out-of-domain math
calls are translated to catchable prefixed package errors instead of leaking a
bare runtime failure or a non-finite value; the power-of-two estimator bounds
upper-half finite inputs (above `2^1023`) before any multiplication.

The production module exports only the documented public API; no test probe
or internal `_acs_*` helper is reachable through the import namespace.
Hostile-runtime and impossible-to-construct host-state tests keep their
simulated seams local to test files rather than exposing them in production.

Use `try` / `catch` when input is untrusted.

## Tests

```bash
rb test tests/ai_cosine_similarity_test.rbl
rb test tests/ai_cosine_similarity_hardening_test.rbl
rb test tests/ai_cosine_similarity_extra_hardening_test.rbl
rb test tests/ai_cosine_similarity_edge_cases_test.rbl
rb test tests/ai_cosine_similarity_spec_compliance_test.rbl
rb test tests/ai_cosine_similarity_slice3_hardening_test.rbl
rb test tests/ai_cosine_similarity_slice3_edge_test.rbl
rb test tests/ai_cosine_similarity_slice3_residual_test.rbl
rb test tests/ai_cosine_similarity_slice3_contract_test.rbl
rb test tests/ai_cosine_similarity_slice3_invariants_test.rbl
rb test tests/ai_cosine_similarity_slice3_stress_test.rbl
rb test tests/ai_cosine_similarity_slice3_final_hardening_test.rbl
rb test tests/ai_cosine_similarity_slice3_extended_edge_test.rbl
rb test tests/ai_cosine_similarity_slice3_cancellation_edge_test.rbl
rb test tests/ai_cosine_similarity_slice3_additional_edge_test.rbl
rb test tests/ai_cosine_similarity_realworld_edge_test.rbl
rb test tests/ai_cosine_similarity_slice2_hardening_test.rbl
rb test tests/ai_cosine_similarity_stress_test.rbl
rb test tests/ai_cosine_similarity_slice4_hardening_test.rbl
rb test tests/ai_cosine_similarity_review_hardening_test.rbl
rb test tests/ai_cosine_similarity_slice5_review_fixes_test.rbl
rb test tests/ai_cosine_similarity_slice6_requeue_edge_test.rbl
rb test tests/ai_cosine_similarity_slice7_hostile_runtime_test.rbl
rb test tests/ai_cosine_similarity_slice8_review_fixes_test.rbl
rb test tests/ai_cosine_similarity_slice9_review_fixes_test.rbl
rb test tests/ai_cosine_similarity_slice10_review_fixes_test.rbl
rb test tests/ai_cosine_similarity_slice11_candidate_boundary_test.rbl
rb test tests/ai_cosine_similarity_slice12_vector_boundary_test.rbl
rb test tests/ai_cosine_similarity_slice13_copy_safety_test.rbl
rb test tests/ai_cosine_similarity_slice14_review_fixes_test.rbl
```

## Attribution

Cosine similarity, L2 norm, scaling, and ranking conventions follow NumPy
(BSD-3-Clause, https://numpy.org) and scikit-learn `cosine_similarity`
(BSD-3-Clause, https://scikit-learn.org).
