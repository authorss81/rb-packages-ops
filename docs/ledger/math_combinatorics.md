# math_combinatorics — Implementation Ledger

Package: `packages/math_combinatorics` (pkg-math-289)
Concept: `math_math_combinatorics`

## Scope

Implemented the requested pure Redblue combinatorial counts: `factorial`,
`binomial`, `permutations`, `combinations`, `catalan`, and `derangements`.
The package is new, so there was no existing source or test code to preserve.
It uses canonical `.rbl` source and test files, with `modules/` links for
Redblue's module resolver. No FFI, C/Rust shims, placeholders, or TODOs are
present.

## Input and overflow rules

- Arguments must be non-negative whole numbers within `MC_SAFE_MAX`
  (`9007199254740991`, the IEEE-754 safe integer limit).
- `binomial`, `combinations`, and `permutations` reject `r > n`.
- Invalid inputs raise `math_combinatorics: invalid argument: ...`.
- Counts above `MC_SAFE_MAX` raise
  `math_combinatorics: overflow: ... exceeds the configured integer limit`.
- Binomial and Catalan ratios use exact GCD cancellation before multiplication,
  so intermediate values stay exact and cannot silently lose precision.
- Large-`n` near-full selections use symmetry: for example
  `binomial(9007199254740991, 9007199254740990)` returns the large `n`
  without iterating over billions of terms.

## Acceptance checks

- `factorial(0) = 1`, `factorial(5) = 120`.
- `permutations(5, 2) = 20`, `combinations(5, 2) = 10`.
- `binomial(2, 5)` and `factorial(-1)` raise invalid-argument errors.
- `catalan(0) = 1`, `catalan(4) = 14`, `derangements(4) = 9`.
- Overflow paths are covered for `factorial(19)`, `permutations(19, 19)`,
  `combinations(60, 30)`, `catalan(31)`, and `derangements(19)`.
- Additional exact values are covered for `factorial(18)`,
  `combinations(50, 25)`, `catalan(30)`, and `derangements(18)`.

## Verification

- `bash ops-core/verify.sh math_combinatorics target-repo`: exit 0,
  `[PASS] Package 'math_combinatorics' passed delta verification (1 test file(s)).`
- `rb test tests/math_combinatorics_test.rbl`: 13 total, 13 passed.
- `rb lint` on the source and test files: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

API semantics follow Python's `math.factorial`, `math.comb`, and `math.perm`
helpers (PSF-2.0, https://github.com/python/cpython) and the standard Catalan
and derangement recurrences. This package is an original pure Redblue
implementation with no copied upstream source, no C/Rust shims, and no FFI.
