# ai_softmax — Implementation Ledger

Package: `packages/ai_softmax` (pkg-ai-293)
Concept: `ai_ai_softmax`
Title: Numerically stable softmax

## Scope

Implemented a new pure-Redblue probability normalization package with no FFI,
C/Rust shim, host process, placeholder, or TODO. Canonical source is
`packages/ai_softmax/src/ai_softmax.rbl`; package and repository module
symlinks expose the same file.

Public API:

- `softmax(values)`
- `log_softmax(values)`
- `softmax_temperature(values, temperature)`
- `softmax_inplace(values)`
- `softmax_batch(batch, temperature)`

Successful calls return plain lists. Invalid calls return a structured record
with `ok = no`, `valid = no`, `kind`, `error_code`, `code`, `error`, `detail`,
`reason`, `message`, and `index` instead of raising a native panic.

## Numerical design

- The per-vector maximum is removed before exponentiation.
- Contributions more than 745 below the maximum are treated as zero.
- `log_softmax` uses the same relative logits plus `log(sum(exp))`.
- Exponential and probability sums use compensated (Kahan) accumulation.
- A residual correction is applied to the maximum probability so the distribution
  sums to one within `1e-12`.
- For temperatures at or above one, values are divided by the temperature before
  the maximum subtraction so extreme opposite signs cannot overflow.
- For temperatures below one, the safe relative difference is divided by the
  temperature with overflow converted to the exponential floor.
- `softmax([1000, 1000])` returns `[0.5, 0.5]`.
- `softmax([1e308, -1e308])` returns `[1, 0]`.
- Equal extreme magnitudes remain uniform.

## Validation and errors

- Non-list, empty, and over-limit vectors are rejected.
- Every element is checked for numeric type, `NaN`, and positive/negative
  infinity before arithmetic.
- Temperature must be a finite number greater than zero; zero, negative,
  non-numeric, and boolean values are rejected. An omitted temperature defaults
  to one.
- Batch items are normalized independently; a failure reports the item index.
- An empty batch returns an empty list.
- Inputs are never modified.

## In-place semantics note

Redblue passes lists by value and the current compiler exposes no indexed
assignment or clear operation on an argument's caller-owned list. Therefore
`softmax_inplace` preserves the in-place API shape and returns the freshly
normalized distribution while leaving the caller's list unchanged. This is
documented in the README and is not a verification blocker.

## Tests

`tests/ai_softmax_test.rbl` contains 27 tests covering:

- known values for `[1, 2, 3]`
- probability bounds and sum-to-one within `1e-12`
- constant-score shift invariance
- equal large scores and extreme mixed magnitudes
- single-element vectors
- long 1,000-element distributions
- input immutability
- structured rejection of empty, non-list, nested, text, boolean, and `nothing`
  inputs
- failure recovery and module reuse
- log-softmax consistency and exponentiated sum-to-one
- extreme log-softmax values
- temperature identity, reciprocal scaling, omitted default, zero/negative/
  non-numeric rejection, and extreme temperatures
- in-place style API behavior
- batch normalization, optional temperature, empty batch, and indexed item errors

## Verification

Run:

```bash
ops-core/verify.sh ai_softmax
rb test packages/ai_softmax/tests/ai_softmax_test.rbl
```

No core blockers were encountered for the required acceptance criteria.
