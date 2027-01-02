# math_special_functions

Pure Redblue classical special functions with explicit domains, reflection
formulas near poles, and structured errors for unrepresentable results. The
package has no FFI, C/Rust shims, host dependencies, placeholders, or TODOs.

Concept id: `math_math_special_functions`

## Install and import

The module lives in `src/math_special_functions.rbl`.

```redblue
import math_special_functions to S
```

## API

### `gamma(x)`

Returns the Gamma function `Γ(x)`. Small positive integers return exact
factorials (`gamma(5) = 24`). Negative non-integers use the reflection formula

```text
Γ(x) = π / (sin(πx) · Γ(1 - x))
```

so the sign is preserved through the sine factor.

### `ln_gamma(x)`

Returns the natural logarithm of the absolute value, `ln|Γ(x)|`. For positive
inputs this is finite and equals `ln(Γ(x))`. Negative non-integers use the
logarithmic reflection form

```text
ln|Γ(x)| = ln(π) - ln|sin(πx)| - ln Γ(1 - x)
```

### `beta(a, b)`

Returns the Beta function for positive real arguments using

```text
B(a, b) = exp(ln Γ(a) + ln Γ(b) - ln Γ(a + b))
```

The result is symmetric in its arguments.

### `erf(x)` and `erfc(x)`

Return the error function and complementary error function. `erf` uses its
power series for `|x| < 2` and the continued-fraction representation of the
upper incomplete gamma function beyond that. `erf` is odd and `erfc(x) =
1 - erf(x)`. For large negative `x`, `erfc` approaches `2`; for large
positive `x`, `erfc` underflows to `0`.

### `digamma(x)`

Returns the digamma function `ψ(x) = d/dx ln Γ(x)`. Positive inputs use the
recurrence `ψ(x) = ψ(x + 1) - 1/x` down to a stable asymptotic tail. Negative
non-integers use the reflection formula

```text
ψ(x) = ψ(1 - x) - π · cot(πx)
```

## Domains, accuracy, and errors

- `gamma`, `ln_gamma`, and `digamma` accept every finite real except the
  non-positive integers `0, -1, -2, ...`, where the functions have poles.
- `beta` is restricted to positive real arguments; zero, negative arguments,
  and negative integers raise a domain error.
- `erf` and `erfc` accept every finite real.
- Ordinary finite inputs target about `1e-13` relative error; the tested
  factorial, half-integer, Beta, error-function, and digamma values stay well
  inside `1e-12` relative error.
- Poles and invalid domains raise catchable errors whose message starts with
  `math_special_functions: domain error:`.
- A result larger than the finite IEEE-754 range raises a catchable error
  whose message starts with `math_special_functions: overflow:` instead of
  trapping or returning a bogus value.
- Values that decay below the smallest positive representable number return
  `0` explicitly, for example `gamma(-200.5)` and `erfc(30)`.

```redblue
expect S.gamma(5) to be 24
expect S.erf(0) to be 0
expect S.erfc(0) to be 1
expect S.erf(-1) to be 0 - S.erf(1)
```

All failures are catchable through Redblue's normal `try` / `catch` path.

## Tests

Run from this directory:

```bash
rb test tests/math_special_functions_test.rbl
```

Or run the package gate from the repository root:

```bash
ops-core/verify.sh math_special_functions target-repo
```

## Attribution

The Lanczos approximation, continued-fraction formulation, and recurrence
conventions follow Boost.Math (BSL-1.0, https://www.boost.org), the
public-domain Cephes library by Stephen Moshier, and the public-domain
Abramowitz & Stegun reference tables. This is an original pure Redblue
implementation with no copied upstream source, no C/Rust shims, and no FFI.
