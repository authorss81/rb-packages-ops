# ai_cosine_sim

Pure Redblue cosine similarity scorer for embeddings, semantic search, and
nearest-neighbour ranking. It provides the dot product, the L2 vector norm,
normalization, cosine similarity, and a stable score-based ranking helper. It
has no FFI, C/Rust shim, or host dependency.

Concept id: `ai_ai_cosine_sim`

This package is the ranking-focused cosine scorer: its distinguishing
capability is `rank_by_score`, which scores a mixed corpus of vectors, records,
or pre-scored values and returns stable ranked metadata. The pure metric
primitives (`dot_product`, `vector_norm`, `normalize_vector`,
`cosine_similarity`) are provided for the package's documented interface and
are intentionally compatible with the standalone `ai_cosine_similarity`
primitives.

## Install and import

The package exposes the module `ai_cosine_sim` from
`src/ai_cosine_sim.rbl`. A byte-identical `src/ai_cosine_sim.rb` is kept for
legacy import resolution.

```redblue
import ai_cosine_sim to C

set score to C.cosine_similarity([1, 0], [1, 0])
```

## Representation

A vector is a non-empty list of at most 131,072 finite numbers. Every public
function validates the input and raises a catchable Redblue runtime error for
malformed vectors. Functions never modify their arguments. NaN, infinity,
nested lists, records, and over-limit vectors are rejected before arithmetic so
a single call stays inside the VM step budget.

Norm and cosine calculations scale by the largest component magnitude first so
very large and very small finite inputs do not overflow or underflow
prematurely. Sums use compensated (Kahan) accumulation so high-dimensional
vectors keep accuracy. Normalization is stable even when the true norm exceeds
the representable number range because it divides the scaled components
directly. A norm, dot product, or cosine result whose true value leaves the
finite number range is rejected with a catchable package error instead of
leaking a non-finite value. Dot products partition each term before summing:
products that fit are kept exactly, products that would overflow are multiplied
in a power-of-two scaled domain, and the groups are combined with a
non-overflowing partial-sum accumulator. Any low-order residual left by a huge
cancellation is preserved, so `[1e308, 1e308] · [1e308, -1e308]` returns `0`,
`[1e308, 5e-324, -1e308] · [1, 1, 1]` returns `5e-324`, and
`[1e308, 1e308, 1e308] · [1.7, 1.7, -1.7]` returns `1.7e308`, while a genuine
overflow is still rejected.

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
a normalized copy of the candidate vector and `value` is the original candidate
(value or record), so caller metadata is never discarded. Ties keep their
original input order. An empty candidate list returns an empty list, but the
query is still validated before the empty result is returned. Ranking is a
stable key sort, so large embedding corpora rank in linear-logarithmic time.

A candidate may be a vector or a record containing a `vector`, `embedding`, or
`vec` field. Aliases are checked in that order and the first present field with
a non-`nothing` value wins; a `nothing` placeholder falls through to the next
alias. The optional third argument may be a limit number or a record with
`limit`, `top_k`, `topk`, or `k`. Alias values that are `nothing` are skipped so
a later valid alias can still apply, and a record with no recognized limit field
means unlimited results.

```redblue
set ranked to C.rank_by_score([1, 0], [[0, 1], [1, 0], [0.6, 0.8]])
expect ranked[0].index to be 1
expect ranked[0].score to be 1

set top to C.rank_by_score([1, 0], [[0, 1], [1, 0]], {limit: 1})
expect length(top) to be 1
expect length(C.rank_by_score([1, 0], [[0, 1], [1, 0]], {limit: nothing, top_k: 1})) to be 1
```

When called with a single list of raw scores, `rank_by_score` ranks those scores
instead. It returns records `{index, score, value}` in descending score order.
Records that already contain a numeric `score` field are accepted as well.

```redblue
set ranked to C.rank_by_score([0.2, 0.9, 0.5])
expect ranked[0].index to be 1
expect ranked[0].score to be 0.9
```

### Aliases

For convenience, `dot`, `norm`, `normalize`, `cosine`, and `rank` delegate to
the canonical functions above.

## Error behavior

Vectors must be non-empty lists of numbers, and paired vectors must have the
same length. The following conditions raise a catchable Redblue runtime error:

- a non-list or empty vector
- a list containing a non-number, NaN, or infinite element
- a vector with more than 131,072 components
- paired vectors of different lengths
- cosine similarity or normalization of a zero vector
- a dot product, norm, or cosine result outside the finite number range
- a candidate that is neither a vector nor a record with a non-`nothing` vector field
- a candidate alias present with an invalid (non-list or non-numeric) value
- a negative or fractional limit, or an invalid options value
- a scored candidate without a finite numeric score

Use `try` / `catch` when input is untrusted.

## Tests

Run the package tests from this directory:

```bash
rb test tests/ai_cosine_sim_test.rbl
```

Additional hardening, edge-case, edge-path, spec-compliance, extra recovery,
slice-3 residual, final hardening, and stress suites live beside it as
`*_hardening_test.rbl`, `*_edge_cases_test.rbl`, `*_edge_paths_test.rbl`,
`*_spec_compliance_test.rbl`, `*_extra_hardening_test.rbl`,
`*_slice3_hardening_test.rbl`, `*_slice3_final_hardening_test.rbl`,
`*_slice3_malformed_property_test.rbl`, `*_slice3_remediation_test.rbl`,
`*_slice3_residual_edge_test.rbl`, `*_slice3_autoremediation_test.rbl`, and
`*_stress_test.rbl`.

## Attribution

Cosine similarity, L2 norm, scaling, and ranking conventions follow NumPy
(BSD-3-Clause, https://numpy.org) and scikit-learn `cosine_similarity`
(BSD-3-Clause, https://scikit-learn.org).
