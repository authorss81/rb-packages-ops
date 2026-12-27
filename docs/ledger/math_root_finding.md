# math_root_finding — Implementation Ledger

Package: `packages/math_root_finding` (pkg-math-288)
Concept: `math_math_root_finding`

## Scope

Pure Redblue scalar root finding with the required `bisection`,
`newton_raphson`, `secant`, `brentq`, and `find_root` entry points. The package
validates brackets and derivatives, enforces explicit tolerances and iteration
caps, detects non-finite evaluations, and exposes residual and iteration counts.

## Implementation

- `bisection` validates endpoint finiteness, normalises reversed endpoints,
  returns endpoint roots immediately, rejects equal or same-sign brackets, and
  stops on function residual, bracket width, or exact zero.
- `newton_raphson` requires a finite initial estimate and accepts either an
  explicit derivative or `nothing` for a central finite-difference derivative.
  It reports `derivative-zero` before attempting an undefined step.
- `secant` requires two distinct finite estimates and reports a zero slope as
  `derivative-zero`; it stops on residual or step tolerance.
- `brentq` implements the classic Brent zeroin interpolation/bisection switch
  with bracket and non-finite checks on every evaluation.
- `find_root` dispatches by method (`brentq` default, plus `bisection`,
  `newton`, `secant`, and `auto`) and returns the structured record by default.
- Structured records include `ok`, `converged`, `status`, `method`, `root`,
  `value`, `x`, `residual`, `iterations`, `max_iterations`, `tolerance`, stable
  error codes, and a readable message.
- Low-level solvers return the root number on success and raise catchable
  errors on failure. Passing `{details: yes}` returns the structured record
  instead, including for failures.
- Inputs are never modified. There are no FFI, C/Rust shims, placeholders, or
  TODO markers.

## Notes on the acceptance bracket

`x^2 - 2` on `[1, 2]` has `f(1) = -1` and `f(2) = 2`, so it is a valid
sign-change bracket and correctly converges to `sqrt(2)`. The same-sign
failure path is exercised with `x^2 + 2` on `[1, 2]`, which raises
`invalid-bracket`.

## Verification

- `rb test packages/math_root_finding/tests/`
- `ops-core/verify.sh math_root_finding`

Both commands pass with exit code 0.
