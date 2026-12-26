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
| `silhouette_nearest(point, centroids)` | Distance to the nearest centroid other than the point's own nearest centroid. Requires at least two centroids. Kept for compatibility; the clearer alias `silhouette_nearest_distance` is identical. |
| `silhouette_nearest_distance(point, centroids)` | Explicit alias for `silhouette_nearest` returning that nearest-other-centroid distance (not a silhouette coefficient). |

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
any alias even when a later alias is also present. When more than one alias
contains a valid centroid list, the lists must be equal; conflicting aliases
fail catchably instead of letting a stale `centroids` field override the
canonical `cluster_centers`. All public entry points,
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
budget (`count * dimension <= 500,000`) and fitting enforces one cumulative
`1,000,000,000`-unit work budget over its actual validated operations:
`points_validation = n * (2 * dimension + 6) + 4`,
`centroids_validation = k * (2 * dimension + 6) + 4`,
`distance = 6 * dimension + 12`,
`assign = points_validation + centroids_validation + n * k * distance`,
`compute = points_validation + (6 * n + 4) + centroids_validation + n * (7 * dimension + 3 * k + 24) + k * (4 * dimension + 16)`,
and `shift = k * distance`. Each executed fit iteration charges
`assign + compute + shift` against the cumulative budget instead of
reserving a static worst-case total for `max_iterations`: a fit that
converges in one iteration is not rejected for a large `max_iterations`, and
`tolerance: 0` still stops at `max_iterations` or when the executed work
reaches the ceiling. Before initialization, one loop iteration plus one reconciliation probe
assignment, one fallback relabel assignment and the final
`inertia = n * (distance + 4)` pass are reserved so initialization cannot
starve finalization. After the loop stops on tolerance, `kmeans_fit` reconciles
labels and centroids to a fixed point, charging each reconciliation pass to
the same cumulative budget while keeping the fallback relabel and inertia floor
intact. Returned `labels` equal `assign_clusters(points, centroids)`, and when
reconciliation reaches a fixed point `centroids` are the means of those labels
and `inertia` is recomputed from that consistent pairing. If the budget or the
256-pass reconciliation cap halts reconciliation before a fixed point, or
reconciliation would oscillate because of floating-point mean rounding, the
stable loop centroids are restored and labels are relabeled against them so
`labels`, `predict` and the recomputed `inertia` still agree with the returned
centroids. When the iteration cap ends a non-converged fit, `kmeans_fit` keeps
the loop centroids and performs one final assignment pass, so returned `labels`
still equal `predict` against the returned centroids and `inertia` is
recomputed for that consistent pairing. Initialization shares the same cumulative budget without
recharging points validation already paid by `kmeans_fit`:
validated first/sample seeding charges `k * (2 * dimension + 6) + 8`,
validated farthest-first/k-means++ seeding charges
`k * (dimension + 6) + (n * k * (k - 1) / 2) * distance + n * k * 8`, and
validated random seeding charges `n + n * k + k * (n + dimension + 16)`
while the standalone exported init helpers also charge `points_validation`.
`inertia` charges its assignment/computation path together with validation and
distance work under one cumulative budget. Its underflow strictness is unified
across public `inertia`, `kmeans_fit`, and the exported `_akm_inertia_value`
helper: a dataset whose nonzero squared distances all underflow to zero fails
catchably instead of silently returning zero.
Degenerate farthest-first and k-means++ seeding advance to the first
unselected input index instead of reusing an already chosen index, so
duplicate centroid values are emitted only when `k` exceeds the number of
distinct point values. Record key scans use bounded candidate field probes plus native shape
equality over at most the fixed option allowlist, so non-records, records with
unknown keys, and over-wide records fail closed without returning untrusted key
names or materializing a full key list; all alias value comparisons share one
bounded comparison budget per call. The exported `_akm_key_scan` diagnostic
reports `"ok"` with allowlisted names only for conforming option-shaped
records. Unsupported-key and over-wide records both fail closed as
`"too-many"` with an empty name list, because distinguishing them would require
enumerating untrusted keys. Alias pre-flight scans and structural comparisons
are capped by the caller's remaining active work limit, so a small
exported-initialization limit cannot be bypassed with a large alias structure.
Initialization helpers also preflight the raw point/centroid shape against the
caller limit before validation or copying, and `_akm_same_value_iter` validates
primitive leaves as finite numbers with a distinct invalid result instead of
treating malformed leaves as ordinary inequality. Option validation probes the
fixed allowlist of supported keys with bounded field probes and confirms the
exact shape with native record equality, so it never calls `keys()` or
materializes a key list for valid, unknown-key, or over-wide records (including
million-key adversarial records). Unknown or oversized records fail closed
with a generic bounded diagnostic that never echoes untrusted key names.
Text length and slicing in Redblue count Unicode code points, not bytes or
grapheme clusters. Init mode text longer than 256 characters is rejected
before normalization or error formatting, option keys longer than 64
characters are rejected before sanitization, and reflected mode/key text is
bounded and sanitized to printable ASCII before formatting.
`src/ai_kmeans.rbl` is the single shipped implementation; the file under
`modules/` is a symlink to it, so the two can never drift, and the package
test suite asserts that `modules/ai_kmeans.rbl` resolves to the canonical
source.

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
input coordinates still produce finite means. Same-sign updates use bounded
interpolation and opposite-sign updates combine shrunken weighted parts, so
finite inputs never silently drop a coordinate contribution; a non-finite
weighted update fails catchably instead of emitting a non-finite centroid.
Farthest-first seeding compares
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
