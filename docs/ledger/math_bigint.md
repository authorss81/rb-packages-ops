# math_bigint — Implementation Ledger

Package: `packages/math_bigint` (pkg-math-292)
Concept: `math_math_bigint`

Scope: new pure Redblue signed arbitrary-precision integer package. No FFI,
C shim, native extension, external process, placeholder, or TODO is used.

## Public surface

- `bigint_add(first, second)`
- `bigint_sub(first, second)`
- `bigint_mul(first, second)`
- `bigint_divmod(first, second)` returning `{quotient, remainder}`
- `bigint_pow(base, exponent)`
- `bigint_compare(first, second)`
- `bigint_get_max_digits()` / `bigint_set_max_digits(limit)`

Values are canonical decimal text: optional leading sign on input, canonical
`0`, no leading zeros, and no negative zero. Division truncates the quotient
toward zero; the remainder has the dividend's sign and satisfies
`a = quotient * b + remainder` with `|remainder| < |b|`.

## Implementation

The source stores base-1e7 limbs in little-endian order and implements signed
addition, subtraction, schoolbook multiplication, exact long division, and
binary exponentiation directly in Redblue. Input parsing rejects empty text,
lone signs, whitespace, fractions, exponents, hexadecimal, underscores, and
any other non-decimal character.

The configurable digit limit defaults to `100000` and is capped at
`10000000`. It is enforced before parsing oversized input and after every
arithmetic result. Exponentiation additionally computes a lower bound on the
result digit count so an oversized power fails before expensive limb work.

Attribution for semantics is recorded in `rb.toml`: CPython arbitrary-precision
integers (PSF-2.0) and Rust `num-bigint` (MIT OR Apache-2.0). The implementation
is original pure Redblue.

## Verification

`rb test packages/math_bigint/tests/math_bigint_test.rbl` passes all tests,
including the required acceptance vectors, sign tables, malformed-input
rejections, and configurable size-limit failures. `ops-core/verify.sh
math_bigint` exits 0.
