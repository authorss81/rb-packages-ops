# ai_pca

Pure Redblue principal component analysis (PCA), ported from scikit-learn's
`PCA` semantics. The implementation centres the data, computes the unbiased
covariance matrix, diagonalises it with a cyclic Jacobi eigensolver, sorts
components by descending explained variance, and applies a deterministic sign
normalisation to every component.

No C, Rust, or FFI shims are used.

## API

```redblue
import ai_pca to P

set model to P.pca_fit(data, n_components)
set scores to P.pca_transform(model, data)
set restored to P.pca_inverse_transform(model, scores)
set ratios to P.pca_explained_variance_ratio(model)
set components to P.pca_components(model)
```

`pca_fit(data, n_components)` accepts a non-empty rectangular list of rows, each
row a non-empty list of finite numbers. `n_components` may be omitted (defaults
to `min(n_samples, n_features)`), passed positionally, or supplied through an
options record such as `{n_components: 2}`.

`pca_transform` and `pca_inverse_transform` accept the model and matrix in either
order (`model, data` or `data, model`).

### Model fields

The fitted model is a record with scikit-learn-compatible names and aliases:

- `mean`, `mean_`
- `components`, `components_`
- `explained_variance`, `explained_variance_`
- `explained_variance_ratio`, `explained_variance_ratio_`
- `singular_values`, `singular_values_`
- `n_components`, `n_components_`
- `n_samples`, `n_samples_`
- `n_features`, `n_features_`
- `total_variance`, `rank`, `rank_`

### Validation

- Every row must have the same number of columns.
- NaN and Infinity entries are rejected before any numeric work.
- `n_components` must be a whole number in
  `[1, min(n_samples, n_features)]`; larger values raise an
  `InvalidConfigError` message through the normal Redblue failure path.
- Zero-variance features are supported and do not divide by zero. If the total
  variance is zero, all explained-variance ratios are zero.

## Example

```redblue
import ai_pca to P

set data to [[1, 2, 3], [2, 1, 0], [4, 3, 2], [5, 5, 1]]
set model to P.pca_fit(data, 2)
set scores to P.pca_transform(model, data)
set restored to P.pca_inverse_transform(model, scores)
```

When `n_components` equals the data rank, `explained_variance_ratio` sums to
`1.0` (up to floating-point rounding). With a full-rank input and all components
retained, `pca_inverse_transform(pca_transform(model, data))` reconstructs the
input within `1e-9`.

## Attribution

- scikit-learn PCA — BSD-3-Clause — <https://scikit-learn.org>
- NumPy linear algebra and covariance semantics — BSD-3-Clause —
  <https://numpy.org>

The Jacobi eigensolver and all Redblue code in this package are original.
