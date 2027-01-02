# math_finance

Pure Redblue time-value-of-money calculations with deterministic,
end-of-period conventions. Concept id: `math_math_finance`.

Rates are decimal fractions: `0.05` means five percent. Periods are finite,
non-negative numbers. Cash flows are ordered with the time-zero flow first:
`[-100, 110]` means an outflow of `100` today and an inflow of `110` one period
later. Financial sign convention is used throughout: outflows are negative and
inflows are positive, so a positive future inflow has a negative present value
and a loan received today produces negative payments.

## Install and import

The canonical entry point is `src/math_finance.rbl`.

```redblue
import math_finance to F

set rate to F.internal_rate_of_return([-100, 110])
expect math.abs(rate - 0.1) < 0.000000001 to be yes
```

## Functions

### `present_value(rate, periods, future_value, payment, when)`

Returns the present value of a lump sum, or of a lump sum plus a level payment.

```redblue
set value to F.present_value(0.1, 10, 1000)
expect math.abs(value - -385.5432894295314) < 0.000000001 to be yes

set loan to F.present_value(0.1, 10, 0, 100)
expect math.abs(loan - -614.4567105704685) < 0.000000001 to be yes
```

`payment` and `when` are optional. `when` accepts `"end"`, `"begin"` /
`"beginning"`, or the numbers `0` and `1`; the default is end of period.

### `future_value(rate, periods, present_value, payment, when)`

Returns the future value of a lump sum, or of a lump sum plus a level payment.
A zero rate is handled explicitly, so no division by zero occurs.

```redblue
set value to F.future_value(0.1, 10, 1000)
expect math.abs(value - -2593.7424601000025) < 0.000000001 to be yes
expect F.future_value(0, 10, 1000) to be -1000

set annuity to F.future_value(0.1, 10, 0, 100)
expect math.abs(annuity - -1593.7424601000023) < 0.000000001 to be yes
```

### `net_present_value(rate, cash_flows)`

Returns `sum(cash_flows[i] / (1 + rate)^i)` with the first cash flow at time
zero. An empty series has NPV `0`.

```redblue
expect math.abs(F.net_present_value(0.1, [-100, 110])) < 0.000000001 to be yes
expect math.abs(F.net_present_value(0.1, [-100, 60, 60]) - 4.132231404958667) < 0.000000001 to be yes
```

### `internal_rate_of_return(cash_flows, guess)`

Solves for the periodic rate that makes the NPV zero. The solver works in the
positive variable `x = 1 / (1 + rate)`, brackets the unique root
deterministically, and finishes with bisection; it does not depend on a lucky
initial guess. The optional `guess` is validated but the bracket makes the
result deterministic.

```redblue
expect math.abs(F.internal_rate_of_return([-100, 110]) - 0.1) < 0.000000001 to be yes
expect math.abs(F.internal_rate_of_return([-100, 0, 121]) - 0.1) < 0.000000001 to be yes
```

IRR validation:

- empty, all-negative, and all-positive series are rejected as domain errors;
- exactly one sign change is required;
- multiple sign changes raise a structured `multiple_sign_changes` error
  instead of silently returning one of several possible roots;
- a failure to bracket a finite root raises a structured `non_convergence`
  error.

### `payment(rate, periods, present_value, future_value, when)`

Returns the level payment per period for a loan or annuity. A zero rate uses
straight-line amortization. Zero or negative periods, an invalid rate, and
non-finite arguments raise a `domain_error`.

```redblue
set installment to F.payment(0.1, 10, 1000)
expect math.abs(installment - -162.74539488251153) < 0.000000001 to be yes
expect F.payment(0, 10, 1000) to be -100
```

The aliases `npv`, `irr`, and `pmt` map to the corresponding full names.

## Validation

Rates must be finite and strictly greater than `-1`. Periods must be finite and
non-negative; payment requires at least one period. Cash flows and monetary
arguments must be finite numbers. Invalid inputs fail through Redblue's normal
`assert`/`try`/`catch` path with an error message containing a stable code:
`domain_error`, `multiple_sign_changes`, `non_convergence`, or
`non_finite_result`. Inputs are never modified.

## Attribution

The API and time-value-of-money formulas follow numpy-financial
(BSD-3-Clause, https://github.com/numpy/numpy-financial), Excel-compatible
payment conventions, and standard finance textbook identities. This is an
original pure Redblue implementation with no copied upstream source, FFI, C, or
Rust shims.
