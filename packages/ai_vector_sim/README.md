# ai_vector_sim

Pure Redblue vector similarity primitives for embedding-style workloads. The
package provides cosine similarity, Euclidean distance, dot product, vector
normalization, and a flat top-k search over a list of vectors. It has no FFI,
C shim, or host dependency.

Concept id: `ai.inference.vector_sim`

## Install and import

The package exposes the module `ai_vector_sim` from `src/ai_vector_sim.rb`.

```redblue
import ai_vector_sim to A

set score to A.cosine_sim([1, 0], [1, 0])
```

## Representation

A vector is a non-empty list of numbers. Every public function validates the
input and raises a Redblue runtime error for malformed vectors. Functions never
modify their arguments.

`top_k` accepts a list of vectors and returns a ranked list of records. Each
record has:

- `index` — the position of the vector in the input corpus
- `score` — the metric value used for ranking
- `vector` — a copy of the candidate vector

## API

### `dot_product(first, second)`

Returns the scalar dot product of two equal-length vectors.

```redblue
expect A.dot_product([1, 2, 3], [4, 5, 6]) to be 32
expect A.dot_product([1, 0], [0, 1]) to be 0
```

### `l2_distance(first, second)`

Returns the Euclidean distance between two equal-length vectors.

```redblue
expect A.l2_distance([0, 0], [3, 4]) to be 5
expect A.l2_distance([3, -4, 5], [3, -4, 5]) to be 0
```

### `normalize_vec(vector)`

Returns a unit-length copy of the vector. Normalizing the zero vector raises a
runtime error because it has no direction.

```redblue
set unit to A.normalize_vec([3, 4])
expect unit[0] to be 0.6
expect unit[1] to be 0.8
```

### `cosine_sim(first, second)`

Returns the cosine similarity in the range `-1` to `1`. The result is `1` for
parallel vectors, `0` for orthogonal vectors, and `-1` for opposite vectors.
The similarity of a zero vector is undefined and raises a runtime error.

```redblue
expect A.cosine_sim([1, 2, 3], [1, 2, 3]) to be 1
expect A.cosine_sim([1, 0], [0, 1]) to be 0
expect A.cosine_sim([1, 0], [-1, 0]) to be -1
```

### `top_k(query, vectors, k, options)`

Returns the best `k` candidates from a flat corpus. The default metric is
cosine similarity ranked from most to least similar. `k` must be a whole number
greater than or equal to zero. When `k` is larger than the corpus, every
candidate is returned.

```redblue
set results to A.top_k([1, 0], [[0, 1], [1, 0], [0.6, 0.8]], 2)
expect results[0].index to be 1
expect results[0].score to be 1
expect results[1].index to be 2
```

The optional `options` argument selects the ranking metric. It can be a metric
name or a record with a `metric` field. Accepted names are `cosine`, `l2`,
`euclidean`, `distance`, `dot`, and `dot_product`; names are case insensitive.
Cosine and dot rank larger values first, while Euclidean distance ranks smaller
values first.

```redblue
set nearest to A.top_k([0, 0], [[3, 4], [1, 0], [0, 2]], 2, "l2")
expect nearest[0].index to be 1
expect nearest[1].index to be 2

set strongest to A.top_k([1, 0], [[1, 0], [2, 0]], 1, {metric: "dot"})
expect strongest[0].index to be 1
```

Ties keep their original corpus order. The search is a straightforward flat
scan with insertion ranking, so it is intended for small and medium local
collections rather than a persistent index.

### Aliases

For convenience, `dot`, `euclidean_distance`, `cosine_similarity`,
`normalize`, and `topk` delegate to the canonical functions.

## Error behavior

Vectors must be non-empty lists of numbers, and paired vectors must have the
same length. The following conditions raise a Redblue runtime error:

- a non-list or empty vector
- a list containing a non-number element
- paired vectors of different lengths
- cosine similarity or normalization of a zero vector
- a negative, fractional, or non-number `k`
- a non-list corpus or an invalid candidate vector
- an unknown metric or invalid options value

Tests exercise these paths with `try` / `catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/ai_vector_sim_test.rb
```

The suite covers nominal metric values, ranking behavior for every metric,
stable tie handling, aliases, and failure paths for every public function.
