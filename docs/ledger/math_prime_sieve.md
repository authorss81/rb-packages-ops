# math_prime_sieve — Hardening Ledger (Slice 2 and Slice 3)

Package: `packages/math_prime_sieve` (pkg-math-127)
Scope: Slice 2 hardening plus review follow-up. The existing public API and all
40 original tests are preserved unchanged. New edge-case, malformed-input,
spec-compliance, bounded factorization, and stress coverage has been added.

## Canonical `.rbl` entry

Slice 2 now publishes `src/math_prime_sieve.rbl` as the canonical package
entry, and `package.json`/`rb.toml` point at it. `modules/math_prime_sieve.rbl`
in both the package and the repository root resolve to the canonical source.
The original `src/math_prime_sieve.rb`, the original `.rb` tests, and the
existing `.rb` module symlink are preserved unchanged for backward
compatibility. The `.rbl` source is a byte-for-byte mirror of the hardened
`.rb` source, so both entry points expose the same API and behavior.

## Source changes

`src/math_prime_sieve.rb` (mirrored by the package and repository `modules/`
symlinks):

- Added `_mps_is_finite` and routed `_mps_require_whole` through it. The
  standard `value is not value` (NaN) and `value - value is not 0` (infinity)
  probes now live in one place, so every public entry point applies the same
  finite-number rule before whole-number and safe-range checks.
- Added an explicit safe-ceiling check immediately after `next_prime` adjusts a
  candidate to a `6k +/- 1` form. A search whose first adjusted candidate lands
  above the IEEE-754 safe range now raises the package-prefixed
  `next prime exceeds the safe integer range` error directly, instead of
  leaking the generic `is_prime` safe-range message from the loop condition.
- Replaced `export all` with an explicit export list containing only the ten
  documented public functions plus the module's sieve, nth-prime, and safe
  range constants. Internal `_mps_*` helpers are no longer exported.
- Replaced the bit-at-a-time `_mps_mul_mod` loop with exact decimal
  multiplication and remainder. Products of two safe-range residues exceed the
  IEEE-754 integer precision, so decimal arithmetic keeps them exact while
  eliminating the overflow risk and the dominant cost in Miller-Rabin and rho.
- Replaced Floyd's-step Pollard rho with Brent's variant: one function
  evaluation per step, batched GCDs (`MPS_RHO_BATCH = 128`), up to eight
  deterministic constants beginning with `c = 1`, a per-attempt ceiling of
  250,000 evaluations, and a per-`prime_factors` ceiling of 2,000,000
  evaluations. Exhausting the per-call ceiling raises the catchable
  package-prefixed error `factorization exceeded the work limit` rather than
  letting the VM step budget abort the process.
- Added an integer-square-root perfect-square shortcut inside `_mps_pollard_rho`
  so exact large-prime squares such as `94,381,613^2` factor immediately.
- Added `tests` regressions for `94,381,613^2`, `94,063,843 * 94,689,703`,
  a safe-range semiprime portfolio, the `50,000`th prime, and package-prefixed
  rejection messages.
- No public function names, signatures, return shapes, or existing behavior
  inside the documented limits were changed.

`README.md` now documents the deterministic Miller-Rabin and Brent-rho
thresholds and work ceiling, the `1,000,000` sieve limit, the `50,000`
nth-prime limit, the accurate composite-marking strategy, and all three test
suites.

## Tests

- `tests/math_prime_sieve_test.rb` — existing 40 tests (unchanged, passing).
- `tests/math_prime_sieve_hardening_test.rb` — 17 tests:
  - tiny sieve limits from the negative safe floor through nine;
  - sieve-cap rejection at `1,000,001`, ten million, the safe ceiling, and
    `10^18`;
  - Carmichael numbers and the strong pseudoprimes `3,215,031,751` and
    `341,550,071,728,321`;
  - values immediately below, at, and above the `10^12` trial-division
    boundary, including products of large primes and a large prime square;
  - the largest safe prime `9,007,199,254,740,881`, the safe ceiling, and both
    safe-range rejections;
  - prime powers (`2^40`, `3^25`), `15!`, and `10^12` factorization shape;
  - large semiprimes near `10^12`, `10^15`, and the safe ceiling, plus the
    factorization of the safe ceiling itself;
  - non-positive, unsafe, fractional, text, `nothing`, boolean, container, and
    decimal input rejection across every public entry point;
  - package-prefixed diagnostic identity for sieve caps, whole-number and
    safe-range rejections, nth-prime bounds, next-prime ceilings, factor
    positivity, and twin-prime boundaries;
  - large prime gaps and safe-ceiling behavior for `next_prime`;
  - known nth primes through the 5,000th plus the position cap;
  - `count_primes`, `sieve_primes`, `is_composite`,
    `largest_prime_factor`, and `is_twin_prime` edge and boundary behavior,
    including large twin primes near `10^12`.
- `tests/math_prime_sieve_edge_cases_test.rbl` — 8 additive tests:
  - `next_prime` predecessor behavior from the negative safe floor through the
    first primes;
  - the exact `1,000,000` sieve cap, its 78,498-prime count and last values,
    plus the package-prefixed cap rejection;
  - a three-prime product above the trial-division boundary and large prime
    squares including `94,906,001^2`;
  - prime powers `5^17` and `7^15` above the trial boundary;
  - malformed inputs for `count_primes` and `largest_prime_factor`;
  - package-prefixed diagnostics for all ten public entry points;
  - list-shape and factor-ordering/product reconstruction invariants.
- `tests/math_prime_sieve_stress_test.rb` — 11 tests:
  - the full `1,000,000` sieve with 78,498 primes, last value `999,983`, and a
    strict ascending-order scan;
  - sieve/`is_prime` agreement for every value from 0 through 5,000;
  - medium prime counts at 100,000 and 200,000;
  - the 9,999th and 10,000th primes plus a sieve cross-check;
  - the 50,000th prime (`611,953`) and the package-prefixed position-cap error;
  - a dense 2-through-2,000 factorization interval checking primality,
    ordering, and product reconstruction;
  - `18!`, `2^50`, and `3^30` factorization stress;
  - a semiprime just below the safe ceiling (`94906001 * 94906051`);
  - the hard review regressions `94,381,613^2` and
    `94,063,843 * 94,689,703`, the prime square `1,000,003^2`, and a
    safe-range semiprime portfolio that must complete with correct factors;
  - high-value prime-gap walking from one million to the largest safe prime;
  - twin-prime agreement with `is_prime` for every value from 0 through 5,000.

## Verification

- Canonical `.rbl` suites: `math_prime_sieve_test.rbl` 40/40,
  `math_prime_sieve_hardening_test.rbl` 17/17,
  `math_prime_sieve_stress_test.rbl` 11/11, and
  `math_prime_sieve_edge_cases_test.rbl` 8/8 passing.
- Backward-compatible `.rb` suites: 40/40, 17/17, and 11/11 passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo` (run from the ops
  workspace root): exit 0, `[PASS] Package 'math_prime_sieve' passed delta
  verification (7 test file(s))`.
- `rb lint src/math_prime_sieve.rbl`: exit 0.
- `rb format --check src/math_prime_sieve.rbl`: exit 0.
- No `[BLOCKED_BY_CORE]` items.

## Attribution

The Sieve of Eratosthenes, `6k +/- 1` trial division, deterministic
Miller-Rabin, incremental prime search, and Pollard's rho follow the semantics
of SymPy `sympy.ntheory` (BSD-3-Clause) and CPython mathematical reference
implementations, as recorded in `rb.toml`. This package remains an original
pure Redblue implementation with no copied upstream source and no FFI shims.

# math_prime_sieve — Slice 3 Hardening Ledger

Package: `packages/math_prime_sieve` (pkg-math-180)
Concept: `math_math_prime_sieve`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress testing. All existing public APIs, source
entry points, and test suites are preserved. New test files use the canonical
`.rbl` extension. The package remains pure Redblue with no FFI, native shims,
external processes, placeholders, or TODOs.

## Source changes

`src/math_prime_sieve.rbl` is the canonical entry and remains byte-for-byte
identical to the preserved `src/math_prime_sieve.rb` mirror. Slice 3 adds
defensive validation to internal helpers without changing any public function
name, signature, return shape, or documented valid-input behavior:

- `_mps_is_finite` now checks `is_number` before the NaN/infinity probes, so a
  direct helper call with text, booleans, lists, records, `nothing`, or a
  decimal returns `no` instead of raising a generic subtraction error.
- `_mps_integer_sqrt` now routes its argument through `_mps_require_whole` and
  rejects negative values with the package-prefixed diagnostic
  `math_prime_sieve: value must be a non-negative whole number`. Internal
  callers always pass positive safe integers, so sieve and rho behavior is
  unchanged.
- `_mps_small_primes` validates its limit through `_mps_require_whole`, so a
  malformed direct call fails through the package error path while negative
  whole limits still return the empty list. It now also enforces the same
  `1,000,000` ceiling as `prime_sieve`, so a direct call with an oversized
  limit raises the package-prefixed cap error instead of attempting an
  unbounded scan.
- `_mps_miller_rabin` validates its input through `_mps_require_whole` and
  returns `no` for values below `2`, matching the public `is_prime` contract.
  A direct call with `0`, `1`, or a negative whole value no longer reports a
  spurious prime, and malformed or unsafe values fail through the same
  package-prefixed validation path as the public entry points.
- `_mps_pollard_rho` validates its input and requires at least `2`, so a direct
  call with `1`, `nothing`, text, or an out-of-range value raises a
  package-prefixed error instead of leaking arithmetic errors. Valid
  factorization paths are unchanged.

## Tests

Existing suites (preserved unchanged): the nominal, hardening, stress, and
Slice 2 edge-case suites, including their `.rb` backward-compatible copies.

New Slice 3 suites (canonical `.rbl`):

- `tests/math_prime_sieve_slice3_edge_test.rbl` — 8 tests:
  - an all-entry-point malformed-input matrix over `nothing`, booleans, text,
    empty/string lists, empty/record containers, decimals, fractional values,
    and both unsafe integer boundaries;
  - package-prefixed diagnostics for safe-range, next-prime ceiling, nth-prime
    cap and whole-number, factor positivity, sieve whole-number and cap,
    twin-prime boundary, and composite whole-number paths;
  - safe-integer floor/ceiling behavior, including the largest safe prime,
    safe ceiling factorization, twin-prime boundary acceptance/rejection, and
    unsafe factorization rejection;
  - whole-float equivalence across all ten public entry points;
  - direct helper guards for `_mps_is_finite`, `_mps_integer_sqrt`,
    `_mps_small_primes`, and `_mps_pollard_rho`, including package-prefixed
    helper errors;
  - `next_prime` strict-successor and monotonicity from the negative range
    through `300`, plus exact twin boundaries at both safe extremes;
  - fresh-list checks proving returned sieve/factor lists are independent
    across calls;
  - factor reconstruction, primality, ordering, largest-factor, and list-shape
    invariants for powers, products, and above-boundary composites.
- `tests/math_prime_sieve_slice3_spec_test.rbl` — 7 tests:
  - independent trial-division reference agreement for sieve membership and
    `is_prime` through `2,000`;
  - published prime counts through `100,000`, `200,000`, and `500,000`;
  - known nth primes through the `15,000`th position;
  - known primes and Carmichael/strong-pseudoprime tables including
    `2,047`, `1,373,653`, `25,326,001`, `2,152,302,898,747`,
    `3,474,749,660,383`, and `341,550,071,728,321`;
  - exact factorizations for `10!`, `12!`, `2^52`, `3^32`, `5^22`, `7^18`,
    large prime squares, a three-prime product, and the safe ceiling;
  - known `next_prime` gaps from the first primes to the largest safe prime;
  - three new near-ceiling semiprimes reconstructed from their prime factors.
- `tests/math_prime_sieve_slice3_stress_test.rbl` — 5 tests:
  - sieve/primality agreement through `20,000` with strict ordering and
    endpoint checks;
  - factorization of every value from `1` through `3,000` checking primality,
    ordering, product reconstruction, and the one-value empty case;
  - near-ceiling prime-square factorization for `90,000,049`,
    `94,063,843`, `94,381,613`, and `94,906,001`;
  - the `500,000` sieve count and endpoints plus the `250,000` count and last
    prime;
  - a deterministic 120-value Lehmer-style factorization sweep checking
    primality, ordering, product reconstruction, and largest-factor agreement.
- `tests/math_prime_sieve_slice3_helper_hardening_test.rbl` — 4 tests:
  - `_mps_miller_rabin` handling for `0`, `1`, negatives, small primes,
    Carmichael numbers, above-boundary primes, and the safe ceiling, plus
    package-prefixed rejection for text, `nothing`, and unsafe values;
  - `_mps_small_primes` tiny/negative limits, the first 25 primes, the
    `1,000,000` work cap at `1,000,001` and the safe maximum, and
    package-prefixed whole-number and type rejections;
  - boundary primality, factorization, successor, and twin-prime checks around
    `2^32`, `10^12`, `10^12 + 39`, and the largest safe prime;
  - whole-float and negative-zero equivalence for primality, sieve, count,
    successor, factorization, twin-prime, and largest-factor paths.
- `tests/math_prime_sieve_slice3_adversarial_test.rbl` — 5 tests:
  - `count_primes`, `prime_sieve`/`sieve_primes`, and `nth_prime` agreement
    across empty, tiny, and seven-thousand-scale limits;
  - a forty-step `next_prime` walk proving every successor is prime and every
    gap past `2` is an even number of at least two;
  - exact factorization and reconstruction for composites built from the
    largest sub-`10^12` prime and the first prime above `10^12`;
  - direct modular-helper checks for `_mps_add_mod`, `_mps_mul_mod`,
    `_mps_pow_mod`, and `_mps_gcd`, including zero and modulus-reduction
    cases;
  - a successor/twin-predicate consistency sweep from `-20` through `400`.

## Verification

- `bash ops-core/verify.sh math_prime_sieve target-repo` (run from the ops
  workspace root): exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (14 test file(s))`.
- New Slice 3 suites: `8/8`, `7/7`, `5/5`, `4/4`, and `5/5` passing.
- Preserved `.rbl` and `.rb` suites remain passing.
- `rb lint` and `rb format --check` on the canonical source and all four new
  `.rbl` suites: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

Slice 3 reference values come from independent trial division, published prime
counts, published nth-prime positions, standard factorial factorizations, and
direct products of independently verified primes. The package continues to
follow the semantics of SymPy `sympy.ntheory` (BSD-3-Clause) and CPython
mathematical reference implementations, as recorded in `rb.toml`, with no
copied upstream source and no FFI shims.

# math_prime_sieve — Slice 2 Hardening Addendum

Scope: auto-remediated Slice 2 hardening review. Existing source, public APIs,
and all prior tests are preserved unchanged. One additive suite was appended to
close remaining real-world edge cases:

- `tests/math_prime_sieve_slice2_edge_extra_test.rbl` — 5 tests:
  - Mersenne-type classification: the prime `2^31 - 1` (`2,147,483,647`) and
    its exact factorization, the composite `2^43 - 1` (`8,796,093,022,207`)
    with factors `[431, 9719, 2099863]` above the trial-division boundary, and
    `3 * (2^31 - 1) = 6,442,450,941`;
  - the near-ceiling perfect square `94,906,265^2 = 9,007,199,136,250,225`,
    checking the perfect-square shortcut and exact factors
    `[5, 5, 683, 683, 27791, 27791]`;
  - repeated-factor composites above the trial boundary:
    `1000003^2`, `3 * 1000003^2`, and `1000003 * 1000033`;
  - prime-cluster boundaries: `next_prime(2^31 - 1) = 2,147,483,659`,
    `next_prime(999,999,999,989) = 1,000,000,000,039`, twin detection for
    `1,000,000,007`, and the non-twin `2,147,483,647`;
  - factor-list completeness, primality, ascending order, product
    reconstruction, and `largest_prime_factor` agreement across all values.

## Verification (addendum)

- `bash ops-core/verify.sh math_prime_sieve target-repo`: exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (13 test file(s))`.
- New suite: `5/5` passing; `rb lint` and `rb format --check`: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_prime_sieve — Slice 2 Hardening Addendum 2

Scope: additive Slice 2 hardening for remaining real-world edge cases. No
existing source, public API, or prior test was modified or removed.

- `tests/math_prime_sieve_slice2_edge_extra2_test.rbl` — 6 tests:
  - exact factorization of the Carmichael composites `561`, `41041`,
    `825265`, and `321197185` (including `[5, 19, 23, 29, 37, 137]`) plus
    `largest_prime_factor` agreement;
  - perfect cube `100003^3 = 1,000,090,002,700,027` and prime square
    `500009^2 = 250,009,000,081` above the `10^12` trial-division boundary;
  - the first-twelve-primes primorial `7,420,738,134,810` and the mixed
    product `2 * 1000003 * 1000033 = 2,000,072,000,198`, verifying exact,
    sorted, prime-only factor lists and product reconstruction;
  - zero and whole-float semantics across all ten public entry points,
    including `prime_sieve(0.0)`, `next_prime(1.0)`, and
    `largest_prime_factor(12.0)`;
  - `is_composite`, `is_twin_prime`, `count_primes`, and `sieve_primes`
    agreement with `is_prime`, `prime_sieve`, and length checks for every value
    from `0` through `200`;
  - the near-ceiling semiprime `7 * 1000000000039 = 7,000,000,000,273` with
    exact factors `[7, 1000000000039]` through the Pollard-rho path.

## Verification (addendum 2)

- New suite: `6/6` passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo`: exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (14 test file(s))`.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_prime_sieve — Slice 3 Residual Hardening

Scope: auto-remediated Slice 3 verification follow-up. The full package was
re-verified with `ops-core/verify.sh`, and no source/API blocker remained. One
additive canonical `.rbl` suite was appended to close residual edge cases; no
existing source, public API, or prior test was modified or removed.

- `tests/math_prime_sieve_slice3_residual_test.rbl` — 5 tests:
  - above-boundary composites that retain repeated small factors and one large
    prime: `2^3 * 1000000000039`, `3^2 * 1000000000039`,
    `5^2 * 1000000000039`, and `2 * 3 * 5 * 1000000000039`, including exact
    sorted factor lists, product reconstruction, and largest-factor agreement;
  - mid-range above-boundary semiprime `3000017 * 3000029 = 9000138000493` and
    triple `20011 * 20021 * 20023 = 8022019345313` through the Pollard-rho path;
  - whole-float cap inputs, including the exact `1,000,000` sieve with 78,498
    primes and last value `999,983`, plus `_mps_small_primes`, `nth_prime`,
    `next_prime`, `count_primes`, `is_twin_prime`, and `prime_factors`;
  - package-prefixed diagnostic identity for `nothing`, empty lists, empty
    records, non-empty lists, and populated records across primality,
    factorization, and successor entry points;
  - exact sieve-cap rejection, the largest safe prime, safe-ceiling
    factorization `[6361, 69431, 20394401]`, and the next-prime ceiling error.

## Verification (residual)

- New suite: `5/5` passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo`: exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (17 test file(s))`.
- `rb lint` and `rb format --check` on the canonical source and the new suite:
  exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_prime_sieve — Slice 3 Auto-Remediation Verification

Scope: auto-remediated Slice 3 verification follow-up (`pkg-math-180`). The
full package was re-verified with `ops-core/verify.sh`; every preserved source
entry point and prior test suite passed with no remaining blocker. One additive
canonical `.rbl` suite was appended to close residual edge cases without
modifying or removing any existing source, public API, or test.

- `tests/math_prime_sieve_slice3_remediation_test.rbl` — 5 tests:
  - exact `_mps_integer_sqrt` boundaries around `94,906,265^2`, including the
    immediately adjacent values and the safe ceiling;
  - known `next_prime` successors at every power of ten from `10` through
    `10^15`, with a full gap scan for the smaller powers;
  - Fermat-number classification and factorization for `F4 = 65,537` (prime)
    and `F5 = 4,294,967,297 = 641 * 6,700,417`, plus `pi(65,537) = 6,543`;
  - the near-ceiling prime square `94,906,249^2` and the distinct near-ceiling
    semiprime `94,906,249 * 94,906,247`, both through the perfect-square and
    Pollard-rho paths;
  - power-of-two sieve counts and endpoints for `1,024`, `4,096`, `8,192`, and
    `16,384`.

## Verification (auto-remediation)

- New suite: `5/5` passing; `rb lint` and `rb format --check`: exit 0.
- All preserved `.rbl` and `.rb` suites remain passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo`: exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (18 test file(s))`.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_prime_sieve — Slice 3 Closure Hardening

Scope: additive Slice 3 closure follow-up (`pkg-math-180`). No existing source,
public API, or prior test was modified or removed. This suite targets the last
uncovered boundary classes while staying inside the interpreter step budget.

- `tests/math_prime_sieve_slice3_closure_test.rbl` — 4 tests:
  - sieve correctness at the exact perfect-square limits `11^2`, `97^2`, and
    `331^2`, checking exclusion of the square, prime-count equality with the
    preceding value, ascending order, and the final prime below the limit;
  - exact `_mps_integer_sqrt` results on both sides of the `10^12`
    trial-division boundary, including `99999^2`, `1000000^2`, and
    `1000001^2` and their adjacent values;
  - the nth-prime position just below the documented cap,
    `nth_prime(49999) = 611951`, with primality checks for `611951`, `611952`,
    and `611953`;
  - perfect-square factorization and compositeness of `p^2 - 1` for
    `p = 1009`, `10007`, and `99991`, plus exact factor lists for
    `2 * 999983 * 1000003`, `3 * 999983 * 1000003`, and
    `5 * 999983 * 1000003` through the above-boundary factorization path.

## Verification (closure)

- New suite: `4/4` passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo`: exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (19 test file(s))`.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_prime_sieve — Slice 3 Auto-Remediation Modular Hardening

Scope: additive Slice 3 auto-remediation followed by a full
`ops-core/verify.sh` re-verification. No existing source, public API, or prior
test was removed or weakened. The only source change is a behavior-preserving
guard in an internal helper; the rest is new test coverage.

## Source change

`src/math_prime_sieve.rbl` (kept byte-for-byte identical to the preserved
`src/math_prime_sieve.rb` mirror):

- `_mps_add_mod` now reduces `first` modulo `modulus` before adding when
  `first >= modulus`, mirroring the existing `second` reduction. Internal rho
  callers already pass `first < modulus`, so their behavior and performance are
  unchanged; a direct helper call with both operands at or above the modulus
  now returns the true residue in `[0, modulus)` instead of an unreduced value.

## Tests

- `tests/math_prime_sieve_slice3_autoremediation_test.rbl` — 3 tests:
  - `_mps_add_mod` cross-checked against `(left + right) % modulus` for a
    deterministic operand matrix spanning values above the modulus, plus
    safe-ceiling operands and a large-prime-modulus residue;
  - `_mps_mul_mod`, `_mps_pow_mod`, and `_mps_gcd` operand reduction and
    iterative consistency, including operands equal to and above the modulus
    and zero-argument GCD cases;
  - whole-float inputs produced by `math.sqrt` across `is_prime`,
    `prime_sieve`, `count_primes`, `nth_prime`, and `prime_factors`, plus the
    safe-ceiling prime/composite split and negative safe-extreme successor and
    twin-boundary behavior.

## Verification (auto-remediation)

- New suite: `3/3` passing.
- All preserved `.rbl` and `.rb` suites remain passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo`: exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (20 test file(s))`.
- `rb lint` on the canonical source and the new suite: exit 0.
- `rb format --check` on the new suite: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_prime_sieve — Slice 3 Finalization Addendum

Scope: auto-remediated Slice 3 verification follow-up for `pkg-math-180`. The
package was re-verified with `ops-core/verify.sh`; all preserved source entry
points and prior suites passed with no remaining blocker. One additive
canonical `.rbl` suite was appended without modifying or removing any existing
source, public API, or test.

- `tests/math_prime_sieve_slice3_finalization_test.rbl` — 4 tests:
  - the exact `1,000,000` sieve cap with 78,498 primes, the `999,979` and
    `999,983` endpoints, strict ascending order, and the package-prefixed cap
    rejection;
  - `count_primes` boundary values plus `count_primes(611953) = 50000` and the
    `611,951`/`611,953` primality split, with the package-prefixed count cap;
  - exact modular identities for `_mps_add_mod`, `_mps_mul_mod`,
    `_mps_pow_mod`, and `_mps_gcd`, including zero, modulus-equal,
    Fermat-exponent, and coprime-prime cases;
  - prime-square and neighbouring-prime behavior around one million using
    `999,983` and `1,000,003`, covering syzygy products, exact factor lists,
    largest-factor agreement, and `next_prime` successors.

## Verification (finalization)

- New suite: `4/4` passing.
- All preserved `.rbl` and `.rb` suites remain passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo`: exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (21 test file(s))`.
- `rb lint` and `rb format --check` on the new suite: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.

# math_prime_sieve — Slice 3 Conformance Hardening

Scope: additive Slice 3 conformance follow-up for `pkg-math-180`. The package
was re-verified with `ops-core/verify.sh` and independently fuzzed against
separate primality, successor, and factorization reference logic; no source
blocker or behavioral defect remained. No existing source, public API, or test
was modified or removed.

## Tests

- `tests/math_prime_sieve_slice3_conformance_test.rbl` — 4 tests:
  - `nth_prime`, `count_primes`, and the sieve agree by position for every
    position through `pi(2000) = 303`, including the `1999`/`2003` endpoint
    split;
  - `next_prime` is proven to be the minimal prime successor for every value
    from `0` through `1,000` against the independent sieve list, including the
    `997 -> 1009` gap;
  - the repunit family `R2` through `R16` classifies and factorizes exactly,
    including the above-`10^12` `R13 = 53 * 79 * 265371653` and the mixed
    above-boundary `R14`, `R15`, and `R16` products, plus package-prefixed
    rejection of the unsafe repunit-scale value;
  - cross-boundary perfect powers `1009^4`, `1013^4`, `1019^4`, `1021^4`, and
    `10007^3` factor exactly through the perfect-square and Pollard-rho paths,
    with primality, compositeness, largest-factor, and product reconstruction
    checks.

## Verification (conformance)

- New suite: `4/4` passing.
- All preserved `.rbl` and `.rb` suites remain passing.
- `bash ops-core/verify.sh math_prime_sieve target-repo`: exit 0,
  `[PASS] Package 'math_prime_sieve' passed delta verification (22 test file(s))`.
- `rb lint` and `rb format --check` on the new suite: exit 0.
- No `[BLOCKED_BY_CORE]` condition was encountered.
