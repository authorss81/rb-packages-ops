# math_combinatorics

Pure Redblue exact integer combinatorial counts. The package provides
factorials, binomial coefficients, r-permutations, combinations, Catalan
numbers, and derangements without FFI, C shims, or host dependencies.

Concept id: `math_math_combinatorics`

## Install and import

The package exposes the module `math_combinatorics` from
`src/math_combinatorics.rbl`.

```redblue
import math_combinatorics to C
```

## API

### `factorial(n)`

Returns `n!` with `factorial(0) = 1`.

```redblue
expect C.factorial(0) to be 1
expect C.factorial(5) to be 120
```

### `binomial(n, r)` and `combinations(n, r)`

Return the number of ways to choose `r` items from `n`, equivalent to
`n! / (r! * (n - r)!)`. `combinations` is an alias for `binomial`.

```redblue
expect C.binomial(5, 2) to be 10
expect C.combinations(10, 4) to be 210
```

### `permutations(n, r)`

Returns the number of ordered arrangements of `r` items from `n`, equivalent
to `n! / (n - r)!`.

```redblue
expect C.permutations(5, 2) to be 20
```

### `catalan(n)`

Returns the `n`th Catalan number using
`C(n+1) = C(n) * 2 * (2n+1) / (n+2)`.

```redblue
expect C.catalan(0) to be 1
expect C.catalan(4) to be 14
```

### `derangements(n)`

Returns the number of permutations of `n` items with no fixed points using
`D(n) = (n-1) * (D(n-1) + D(n-2))`.

```redblue
expect C.derangements(4) to be 9
```

## Inputs, limits, and errors

- Every argument must be a non-negative whole number in the IEEE-754 safe
  integer range (`0` through `9007199254740991`).
- `binomial`, `combinations`, and `permutations` reject `r > n` as an invalid
  argument.
- Negative arguments, fractional values, non-numeric values, and inputs outside
  the safe integer range raise a Redblue runtime error whose message starts
  with `math_combinatorics: invalid argument:`.
- Any result larger than the configured limit `MC_SAFE_MAX`
  (`9007199254740991`) raises a runtime error whose message starts with
  `math_combinatorics: overflow:`. Results are never wrapped or rounded.
- Ratios are advanced with exact integer GCD cancellation, so intermediate
  products cannot silently lose precision before the final overflow check.

All errors are catchable with Redblue's normal `try` / `catch` mechanism.

## Attribution

API semantics follow Python's `math.factorial`, `math.comb`, and `math.perm`
helpers (Python Software Foundation License 2.0,
https://github.com/python/cpython) and the standard Catalan and derangement
recurrences. This package is an original pure Redblue implementation with no
copied upstream source, no C/Rust shims, and no FFI.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_combinatorics_test.rbl
```
