# math_finance — Implementation Ledger

Package: `packages/math_finance` (pkg-math-290)
Concept: `math_math_finance`

## Source

`src/math_finance.rbl` is the canonical pure Redblue implementation. The
package-local `modules/math_finance.rbl` and the repository-level
`modules/math_finance.rbl` are symlinks to the canonical source, matching the
layout used by other `.rbl` packages. There is no FFI, native shim, external
process, placeholder, TODO, or unfinished marker.

Implemented public functions:

- `present_value` — lump-sum and level-payment present value, end or beginning
  of period;
- `future_value` — lump-sum and level-payment future value, with an explicit
  zero-rate branch that avoids division by zero;
- `net_present_value` — time-zero-first discounted cash-flow series;
- `internal_rate_of_return` — deterministic bracket plus bisection in
  `x = 1 / (1 + rate)`, with structured domain, ambiguity, and non-convergence
  errors;
- `payment` — level loan/annuity payment, including a straight-line zero-rate
  branch;
- aliases `npv`, `irr`, and `pmt`.

## Validation and conventions

Rates must be finite and greater than `-1`. Periods must be finite and
non-negative; zero periods are allowed for lump-sum present/future value but
rejected for `payment`. Cash flows must be finite numbers. IRR rejects empty,
all-positive, and all-negative series, requires exactly one sign change, and
reports `multiple_sign_changes` rather than choosing among possible roots.
Cash-flow and monetary inputs are copied before computation and are never
mutated. All failures flow through the normal Redblue `try`/`catch` path with
stable error codes in the message.

## Tests

`tests/math_finance_test.rbl` contains 21 tests covering the five required
functions, acceptance values, zero-rate branches, end/begin timing, round-trip
identities, an amortization identity, input immutability, invalid rates,
invalid periods, non-finite inputs, empty cash flows, one-sided cash flows, and
multiple-sign-change ambiguity.

## Verification

No `[BLOCKED_BY_CORE]` findings apply. From the ops workspace:

```bash
ops-core/verify.sh math_finance target-repo
```

exits `0` after running the package test file.
