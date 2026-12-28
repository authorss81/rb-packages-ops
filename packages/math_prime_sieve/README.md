# math_prime_sieve

A pure Redblue prime number package built around the Sieve of Eratosthenes.
It also provides primality testing, nth-prime lookup, and integer
factorization. It contains no C or Rust FFI shims and no host-language
dependencies.

Concept id: `math_math_prime_sieve`

## Install and import

The package publishes its canonical module from `src/math_prime_sieve.rbl`.
The original `src/math_prime_sieve.rb` entry remains in place for backward
compatibility and is kept in sync with the `.rbl` source.

```redblue
import math_prime_sieve to P
```

## Required API

### `prime_sieve(limit)`

Returns every prime less than or equal to `limit` in ascending order using the
Sieve of Eratosthenes. A limit below `2` yields the empty list. Fractional,
text, `nothing`, and out-of-safe-range limits are refused with a runtime error.

```redblue
expect P.prime_sieve(10) to be [2, 3, 5, 7]
expect P.prime_sieve(30) to be [2, 3, 5, 7, 11, 13, 17, 19, 23, 29]
expect P.prime_sieve(1) to be []
```

### `is_prime(value)`

Reports whether a whole number is prime. Values below `2`, including zero and
negative numbers, are not prime. Fractional, text, `nothing`, and
out-of-safe-range inputs are refused with a runtime error.

```redblue
expect P.is_prime(2) to be yes
expect P.is_prime(97) to be yes
expect P.is_prime(1) to be no
expect P.is_prime(-7) to be no
```

### `nth_prime(position)`

Returns the one-based `position`-th prime. Positions below `1`, fractional
positions, and positions above the documented cap of `50,000` are refused with
a runtime error. `nth_prime(50,000)` is `611,953`.

```redblue
expect P.nth_prime(1) to be 2
expect P.nth_prime(6) to be 13
expect P.nth_prime(100) to be 541
```

### `prime_factors(value)`

Returns the prime factorization of a positive whole number as an ascending list
that includes repeated factors. `prime_factors(1)` is the empty list. Zero,
negative, fractional, text, `nothing`, and out-of-safe-range inputs are refused
with a runtime error.

```redblue
expect P.prime_factors(1) to be []
expect P.prime_factors(12) to be [2, 2, 3]
expect P.prime_factors(1001) to be [7, 11, 13]
```

## Additional helpers

- `sieve_primes(limit)` is an alias for `prime_sieve(limit)`.
- `next_prime(value)` returns the smallest prime strictly greater than `value`.
- `is_composite(value)` reports whether a whole number greater than `1` is not prime.
- `count_primes(limit)` returns the number of primes up to and including `limit`.
- `largest_prime_factor(value)` returns the largest factor of `value`, or `nothing` for `1`.
- `is_twin_prime(value)` reports whether `value` is prime and has a prime neighbour two away.

## Behaviour

All numeric arguments must be whole numbers within the IEEE-754 safe integer
range, from `-9007199254740991` through `9007199254740991`. Redblue numbers are
IEEE-754 doubles, so larger whole numbers cannot be represented exactly and are
refused with a runtime error instead of being silently rounded. Search helpers
such as `next_prime`, `nth_prime`, and `is_twin_prime` also refuse inputs whose
search or neighbouring checks would cross that ceiling. Invalid inputs fail
through Redblue's normal `try`/`catch` mechanism rather than returning partial
results.

Primality testing uses deterministic trial division up to `10^12` and a
deterministic Miller-Rabin test with the first twelve prime bases above that
boundary. Factorization uses trial division up to `10^12` and Brent's variant
of Pollard's rho with batched GCDs and exact decimal modular multiplication
above it. A prime square is detected directly from its integer square root, so
large-prime squares factor in constant time, and small prime divisors are
extracted directly before rho iteration starts. Each `prime_factors` call carries a
per-call work ceiling; if it is ever exhausted, the call raises the catchable
package-prefixed error `math_prime_sieve: factorization exceeded the work limit`
instead of running until the VM step budget aborts. `prime_sieve` accepts
limits up to `1,000,000`; `nth_prime` accepts one-based positions up to
`50,000`; oversize requests raise a package-prefixed runtime error before doing
unbounded work. The sieve uses a wheel-210 candidate pattern and collects
composite multiples for sorted scanning, so it stays pure Redblue without FFI
or mutable byte buffers.

## Attribution

The Sieve of Eratosthenes, 6k +/- 1 primality testing, incremental prime search,
and trial-division factorization follow the semantics of SymPy's
`sympy.ntheory` (BSD-3-Clause) and CPython's mathematical reference
implementations. This package is an independent pure-Redblue reimplementation
and contains no upstream source code.

## Tests

Run the package tests from this directory:

```bash
rb test tests/math_prime_sieve_test.rbl
rb test tests/math_prime_sieve_hardening_test.rbl
rb test tests/math_prime_sieve_stress_test.rbl
rb test tests/math_prime_sieve_edge_cases_test.rbl
rb test tests/math_prime_sieve_slice3_edge_test.rbl
rb test tests/math_prime_sieve_slice3_spec_test.rbl
rb test tests/math_prime_sieve_slice3_stress_test.rbl
rb test tests/math_prime_sieve_slice3_helper_hardening_test.rbl
rb test tests/math_prime_sieve_slice3_adversarial_test.rbl
rb test tests/math_prime_sieve_slice3_residual_test.rbl
rb test tests/math_prime_sieve_slice3_remediation_test.rbl
rb test tests/math_prime_sieve_slice3_closure_test.rbl
rb test tests/math_prime_sieve_slice3_autoremediation_test.rbl
rb test tests/math_prime_sieve_slice3_finalization_test.rbl
rb test tests/math_prime_sieve_slice3_conformance_test.rbl
rb test tests/math_prime_sieve_slice2_gap_hardening_test.rbl
rb test tests/math_prime_sieve_slice2_completion_test.rbl
rb test tests/math_prime_sieve_review_fix_test.rbl
rb test tests/math_prime_sieve_resume_review_test.rbl
rb test tests/math_prime_sieve_slice3_review_hardening_test.rbl
rb test tests/math_prime_sieve_wip_resume_hardening_test.rbl
```

The canonical `.rbl` suites mirror the original `.rb` suites, which remain
runnable for backward compatibility. The nominal suite covers the documented
API, the hardening suite covers malformed inputs, package-prefixed error
identities, Carmichael numbers, strong pseudoprimes, safe-integer boundaries,
and large factorizations, and the stress suite exercises the documented sieve
and nth-prime limits plus dense factorization invariants. The additional
edge-case suite covers predecessor behavior for `next_prime`, multi-prime and
prime-power factorization above the trial-division boundary, malformed
diagnostics for every entry point, and list-shape/product invariants. The
Slice 3 suites add an all-entry-point malformed-input matrix, helper guard
checks, exact safe-integer and cap boundaries, independent trial-division and
published-count references, known nth-prime and pseudoprime tables, fresh-list
checks, and denser sieve/factorization stress sweeps. The helper-hardening
suite pins down internal Miller-Rabin guard behavior and the `_mps_small_primes`
work ceiling, so direct helper calls cannot report spurious primes or run
unbounded scans. The residual suite adds above-boundary repeated-factor
composites, mid-range semiprimes and triples, whole-float cap inputs, and
package-prefixed diagnostics for every malformed-input class. The remediation
suite adds exact integer-square-root boundaries near the safe ceiling,
known power-of-ten prime successors, Fermat-number classification and
factorization, a near-ceiling prime square and a distinct near-ceiling
semiprime, and power-of-two sieve counts. The closure suite adds perfect-square
sieve limits, exact integer-square-root values across the trial boundary, the
position just below the nth-prime cap, compositeness of large square
neighbours, and cross-boundary three-prime products. The finalization suite
cross-checks the documented sieve cap and count totals, pins down the modular
add/multiply/power/GCD identities used by Miller-Rabin and rho, and verifies
prime-square factorization and successor behavior around the one-million
boundary. The gap-hardening suite adds whole-float arguments at the documented
caps and the safe-integer ceiling, negative-zero handling, the exact lower
`is_twin_prime` safe boundary, factorization of the largest safe prime, and a
dense sieve/count/nth-prime cross-check at 200,000. The conformance suite
cross-checks `nth_prime`, `count_primes`, and
the sieve by position, proves `next_prime` is the minimal successor across a
contiguous range, and factors the repunit and cross-boundary perfect-power
families with exact product reconstruction. Regression coverage
includes the exact large prime square `94,381,613^2`, the close near-ceiling
semiprime `94,063,843 * 94,689,703`, a portfolio of safe-range semiprimes, the
50,000th prime, and rejection-message checks for every documented cap. The
WIP-resume hardening suite adds UTF-8, whitespace, and scientific-notation
text rejections for every entry point, exact sub-cap sieve and nth-prime
boundaries, trillion-scale twin pairs, above-boundary small divisors, and
canonical modular helper behavior on negative operands and zero moduli.

## License

MIT
