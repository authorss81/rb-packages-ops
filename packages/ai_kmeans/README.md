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
list), and `centroids`/`initial_centroids` to seed explicitly. Text init modes
are case-insensitive and surrounding whitespace is ignored. `"kmeans++"` uses
deterministic seeded D² sampling, `"random"` uses deterministic seeded uniform
sampling, and `"auto"` is an alias for the default `"farthest"` seeding. The
default seeding is deterministic farthest-first, so repeated runs on the same
input produce the same model.

Explicit `centroids`/`initial_centroids` take precedence over `init`. Unknown
option keys are ignored so callers can pass shared configuration records.
`centroids` and `initial_centroids` keys holding `nothing` are malformed and
fail catchably instead of silently falling back to `init`.
`predict` reads `centroids`, `cluster_centers`, or `cluster_centers_` from a
model record, checking them in that order.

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
