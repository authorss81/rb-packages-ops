# data_deep_merge

Recursive JSON deep merge for Redblue. Records represent JSON objects, lists
represent JSON arrays, and scalars represent JSON primitives. Merges are
non-destructive: neither input is modified.

The design follows the MIT licensed npm `deepmerge` package and the MIT
licensed `lodash.merge` package. The implementation is original pure Redblue
and uses no C, Rust, or other host-language shims.

## Installation

Copy the `data_deep_merge` package into a Redblue project and import it:

```redblue
import data_deep_merge as deep_merge
```

## API

### `deep_merge(left, right, strategy)`

Recursively merge two values and return a new value. When both sides are
records their keys are merged; when both sides are lists the `strategy`
decides the result. Any other right-hand value, including `nothing` (JSON
`null`), replaces the left-hand value. `strategy` is optional and defaults to
`"replace"`.

```redblue
expect deep_merge.deep_merge({a: {b: 1}}, {a: {c: 2}}) to be {a: {b: 1, c: 2}}
expect deep_merge.deep_merge({a: [1]}, {a: [2]}) to be {a: [2]}
expect deep_merge.deep_merge({a: [1]}, {a: [2]}, "concat") to be {a: [1, 2]}
expect deep_merge.deep_merge({a: 1}, {a: nothing}) to be {a: nothing}
```

`strategy` may also be an option record with an `array_strategy`, `arrays`, or
`strategy` field. The accepted words are `replace` (also `overwrite` and
`override`) and `concat` (also `concatenate`, `append`, and `merge`).

### `deep_merge_all(values, strategy)`

Merge a list of values from left to right. The empty list returns `nothing`.
The same array strategy is applied at every level.

```redblue
set merged to deep_merge.deep_merge_all([{a: [1]}, {a: [2]}, {b: 3}], "concat")
expect merged to be {a: [1, 2], b: 3}
```

### `merge_with_strategy(left, right, strategy)`

Convenience wrapper around `deep_merge`. Both the value-first form
`merge_with_strategy(left, right, strategy)` and the strategy-first form
`merge_with_strategy(strategy, left, right)` are accepted.

### `is_mergeable(value)`

Return `yes` for records and lists, and `no` for scalars or `nothing`.

### `clone_value(value)`

Return a structurally independent copy of a value, rebuilding every nested
record and list. Scalars are returned unchanged. Prototype-pollution keys are
removed from cloned records.

## Safety

- Inputs are never modified.
- `nothing` is an explicit value and never means "delete this key".
- Keys named `__proto__`, `constructor`, or `prototype` are skipped at every
  depth, so merges cannot mutate global prototypes.
- Self-referential or excessively deep inputs are rejected with a
  `CycleError` instead of recursing forever.
- Unknown array strategies and non-list `deep_merge_all` inputs are refused.

## Tests

```sh
rb test tests/data_deep_merge_test.rbl
```

## License

MIT
