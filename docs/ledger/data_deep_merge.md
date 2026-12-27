# data_deep_merge — Hardening Ledger

Package: `packages/data_deep_merge` (pkg-data-279)
Concept: `data_data_deep_merge`

Scope: preserve the existing pure-Redblue deep-merge implementation and tests,
then extend coverage for array-strategy aliases, explicit `nothing` values,
prototype-pollution keys, bounded depth rejection, strategy validation, and
input immutability. No C/Rust FFI, native shim, placeholder, or TODO was added.

## Repository state found

The package already shipped a canonical `.rbl` source, a `modules/` import
symlink, manifests, README, and a 13-test suite covering recursive object
merges, replace/concatenate arrays, null-as-value semantics, `deep_merge_all`,
`merge_with_strategy`, `is_mergeable`, `clone_value`, blocked keys, and depth
rejection. All original tests are preserved and passing.

## Source hardening

`src/data_deep_merge.rbl` keeps the same public API:

- `deep_merge(left, right, strategy)`
- `deep_merge_all(values, strategy)`
- `merge_with_strategy(left, right, strategy)`
- `is_mergeable(value)`
- `clone_value(value)`

The only behavioural adjustment is in `merge_with_strategy`: a text first
argument is now always treated as the strategy and delegated to `deep_merge`.
Unknown strategy-first names therefore fail with the same explicit
`unknown array strategy` validation error as the value-first form, instead of
being misread as a left-hand scalar value.

The existing iterative work-stack engine is retained. It rebuilds every record
and list, so inputs are never modified; it filters `__proto__`, `constructor`,
and `prototype` keys at every depth; and it rejects nesting beyond
`DDM_MAX_DEPTH` with a `CycleError`-prefixed message rather than unbounded
recursion.

## Added tests

`tests/data_deep_merge_hardening_test.rbl` adds ten cases:

- Case-insensitive strategy names and all documented aliases (`concatenate`,
  `append`, `merge`, `overwrite`, `override`), including option records.
- Nulls and empty records/lists as explicit values at nested positions.
- Empty, numeric, accented, Unicode, and astral object keys.
- Prototype-pollution keys supplied through literals and `json.parse`, nested
  at multiple levels, and via `clone_value` over lists of records.
- Bounded-depth success at 300 levels plus rejection at the 512-level guard
  for both merge and clone paths.
- Unknown strategy-first and value-first names in `merge_with_strategy`.
- Unknown, wrong-typed, and empty strategy option records.
- `deep_merge_all` concatenation across nested arrays with every source value
  checked unchanged, plus empty and single-value inputs.
- Scalar/container replacement in both directions.

## Verification

```sh
rb test packages/data_deep_merge/tests/data_deep_merge_test.rbl
rb test packages/data_deep_merge/tests/data_deep_merge_hardening_test.rbl
```

Both suites pass with exit code 0. No `[BLOCKED_BY_CORE]` issue was encountered;
Redblue v0.16.1 provides every primitive required by this package.
