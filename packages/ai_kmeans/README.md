# ai_kmeans

Pure Redblue K-Means clustering and centroid assignment. Points are non-empty
lists of finite numbers; a data set is a non-empty list of equally sized
points.

## Functions

| Function | Description |
| --- | --- |
| `euclidean_dist(a, b)` | L2 distance between two equal-length vectors. |
| `assign_cluster(point, centroids)` | Index of the nearest centroid (ties pick the lowest index). |
| `assign_cluster_reversed(centroids, point)` | Explicit reversed-argument form of `assign_cluster`. |
| `assign_clusters(points, centroids)` | Nearest-centroid index for every point. |
| `compute_centroids(points, assignments, k)` | Mean vector for each of `k` clusters. Optional fourth argument supplies previous centroids so empty clusters remain stable; a supplied previous list must contain exactly `k` vectors. |
| `inertia(points, centroids, assignments)` | Sum of squared distances from each point to its assigned centroid. Assignments may be omitted (or passed as `nothing` when centroids are second) to auto-assign. |
| `kmeans_fit(points, k, options)` | Fit `k` clusters and return `{k, centroids, cluster_centers, assignments, labels, inertia, iterations, converged}`. |
| `predict(point, model)` | Assign a point using a fitted model record or a centroid list. |
| `silhouette_nearest(point, centroids)` | Distance to the nearest centroid other than the point's own nearest centroid. Requires at least two centroids. |

`kmeans_fit` accepts an options record with `max_iterations` (aliases
`max_iter`/`iterations`, default `100`), `tolerance` (alias `tol`, default
`0.0001`), `init` (`"farthest"`, `"farthest-first"`, `"first"`, `"sample"`,
`"kmeans++"`, `"k-means++"`, `"kmeanspp"`, `"random"`, `"auto"`, or a centroid
list), `centroids`/`initial_centroids` to seed explicitly, and `seed` (aliases
`random_state`/`random_seed`, an integer in `1..2147483646`) to control the
k-means++ and random samplers. Text init modes are case-insensitive and
surrounding whitespace is ignored. `"kmeans++"` uses deterministic seeded D²
sampling with default seed `42`, `"random"` uses deterministic seeded uniform
sampling with default seed `987654321`, and `"auto"` is an alias for the
default `"farthest"` seeding. The default seeding is deterministic
farthest-first, so repeated runs on the same input produce the same model, and
callers can pass independent explicit seeds for detached runs. Supplying two
aliases for the same option with conflicting values (for example
`max_iterations` with `max_iter`, or `seed` with `random_state`) fails
catchably instead of silently picking one; equal duplicate aliases are
accepted.

Explicit `centroids`/`initial_centroids` take precedence over `init`. Unknown
option keys fail catchably with a sanitized key name instead of being ignored
silently.
Explicit `nothing` values are rejected for every option alias regardless of
key order (for example `centroids`/`initial_centroids`, `init`/`initialization`,
iteration/tolerance aliases, and seed aliases) instead of silently falling back
to another alias or `init`.
`predict` reads `centroids`, `cluster_centers`, or `cluster_centers_` from a
model record, checking them in that order, and rejects an explicit `nothing` in
any alias even when a later alias is also present. All public entry points,
including `euclidean_dist`, `assign_cluster`, `predict`, and
`silhouette_nearest`, validate inputs and enforce the package work ceiling;
exported helpers also charge validation, distance, copy, and allocation work
against the same ceiling. Internal helpers such as
`_akm_update_mean` strictly reject `count >= 9007199254740991` (the error
message states "count must be less than 9007199254740991") so `count + 1`
stays a safe integer.

## Resource bounds

Inputs are validated before allocation. Data sets are capped at 10,000 points,
centroid lists and `k` at 1,024 vectors, vector length at 1,048,576 numbers,
and `max_iterations` at 1,000,000. Points and centroids also share a cell
budget (`count * dimension <= 500,000`) and fitting enforces a joint
`points * k * dimension * iterations <= 1,000,000,000` work budget, so
individually valid bounds cannot combine into an unbounded allocation or run.
Initialization is budgeted as part of the same cumulative `kmeans_fit`
budget: farthest-first and k-means++ seeding charge
`points * k * k * dimension`, while random seeding bounds its probe loop and
rejects collisions beyond its deterministic budget. Initialization may only
use the work remaining after the fit/iteration budget is reserved. `inertia`
charges its assignment/computation path together with validation and distance
work under one cumulative budget.
Text length and slicing in Redblue count Unicode code points, not bytes or
grapheme clusters. Init mode text longer than 256 characters is rejected
before normalization or error formatting, option keys longer than 64
characters are rejected before sanitization, and reflected mode/key text is
bounded and sanitized to printable ASCII before formatting.
`src/ai_kmeans.rbl` is the single shipped implementation; the file under
`modules/` is a symlink to it, so the two can never drift.

## Example

```redblue
import ai_kmeans to K

set points to [[0, 0], [0, 1], [10, 10], [10, 11]]
set model to K.kmeans_fit(points, 2)
say model.inertia
say K.assign_cluster([9, 9], model.centroids)
```

## Validation

Empty vectors, ragged point lists, non-numeric or non-finite coordinates,
invalid `k` values, malformed assignments, unexpected extra arguments, and
negative limits fail through Redblue's normal `try`/`catch` path. Euclidean distance uses a scaled norm for
very large and very small coordinates, so extreme finite inputs neither
overflow nor underflow to zero when the true distance is representable. A
mathematical distance beyond the finite double range (for example between
`1.0e308` and `-1.0e308`) fails catchably instead of leaking a non-finite
value.

Centroid computation uses an overflow-safe incremental mean when a running
coordinate sum approaches the finite double limit, so huge but representable
input coordinates still produce finite means. Farthest-first seeding compares
distances directly, and k-means++ scales squared distances before sampling in
both the overflow and underflow directions, so huge distances do not square
into an overflow and subnormal distances do not collapse all sampling weights
to zero. The test suite also covers deterministic large data sets, thousands of
points, many centroids, high-dimensional points, duplicate points, signed zero,
empty clusters, and option aliases.

## Attribution

K-Means semantics and convergence conventions follow scikit-learn `KMeans`
(BSD-3-Clause, https://scikit-learn.org) and NumPy `linalg.norm`
(BSD-3-Clause, https://numpy.org).
