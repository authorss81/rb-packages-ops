# ai_softmax

Pure Redblue numerically stable softmax, log-softmax, temperature scaling,
in-place style normalization, and batch processing. It has no FFI, C/Rust shim,
host process, or external dependency.

Concept id: `ai_ai_softmax`

## Install and import

The module is exposed from `src/ai_softmax.rbl` and is also available through
`modules/ai_softmax.rbl`.

```redblue
import ai_softmax to S

set probabilities to S.softmax([1, 2, 3])
set logs to S.log_softmax([1, 2, 3])
```

## Numerical stability

Every calculation removes the per-vector maximum before exponentiation. A
contribution more than 745 below that maximum is below the smallest
representable double and is treated as zero. Exponential sums use compensated
(Kahan) accumulation, and a final residual correction keeps the probability
total at one within floating-point rounding.

The input values themselves are never modified. Values near the maximum stay
accurate, equal very large scores produce a uniform distribution, scores with
opposite extreme signs produce `[1, 0]` instead of overflowing, and finite
inputs never leak a non-finite probability.

```redblue
expect S.softmax([1000, 1000]) to be [0.5, 0.5]
expect S.softmax([1e308, 0 - 1e308]) to be [1, 0]
```

## API

### `softmax(values)`

Returns a probability list of the same length. Each result is in `[0, 1]` and
the list sums to one within `1e-12`.

```redblue
set p to S.softmax([1, 2, 3])
expect p[2] > p[1] to be yes
```

### `log_softmax(values)`

Returns stable log-probabilities. Exponentiating the result recovers a
normalized distribution without overflow.

```redblue
set logs to S.log_softmax([1000, 1000])
expect logs[0] < 0 to be yes
```

### `softmax_temperature(values, temperature)`

Scales logits by the reciprocal of `temperature` before applying the stable
softmax. `temperature` must be a finite number greater than zero. An omitted
temperature defaults to `1`.

```redblue
set sharp to S.softmax_temperature([1, 2, 3], 0.5)
set flat to S.softmax_temperature([1, 2, 3], 2)
```

Zero, negative, NaN, infinite, non-numeric, and boolean temperatures are
rejected with a structured error.

### `softmax_inplace(values)`

Provides the in-place API shape while returning the normalized distribution.
Redblue passes lists by value, so the caller's original list is never changed.

```redblue
set values to [1, 2, 3]
set p to S.softmax_inplace(values)
expect values to be [1, 2, 3]
```

### `softmax_batch(batch, temperature)`

Normalizes a list of vectors independently and returns a list of probability
lists in the same order. An optional temperature applies to every vector. An
empty batch returns an empty list when the optional temperature is valid; an
invalid temperature is rejected before the batch length is considered.

```redblue
set batch to S.softmax_batch([[1, 2, 3], [1000, 1000]])
expect batch[1] to be [0.5, 0.5]
```

If one vector is invalid, the error record identifies its `index`, `kind`, and
message. A non-list batch is rejected as well.

## Structured errors

Successful calls return a plain list. Invalid calls return a record with
`ok = no`, `valid = no`, `kind`, `error_code`, `code`, `error`, `detail`,
`reason`, `message`, and `index`. Error kinds include:

- `not_a_list`
- `empty_input`
- `too_large`
- `non_finite_input`
- `bad_temperature`
- `degenerate_distribution`

```redblue
set result to S.softmax([])
expect is_record(result) to be yes
expect result.ok to be no
expect result.kind to be "empty_input"
```

The finite-number check rejects `NaN`, positive and negative infinity,
non-numeric elements, nested lists, booleans, and `nothing` without raising a
native panic. Vectors are capped at 1,000,000 entries and batches at 100,000
vectors so one call stays within a bounded amount of work.

## Tests

Run from this directory:

```bash
rb test tests/ai_softmax_test.rbl
```

The suite covers nominal probabilities, known values, shift invariance, large
equal scores, extreme mixed magnitudes, long-vector sum-to-one accuracy,
log-softmax consistency, temperature scaling and rejection, batch processing,
input immutability, structured error shapes, and recovery after a failed call.

## Attribution

Max-subtraction softmax and log-sum-exp conventions follow SciPy
`special.softmax`/`special.logsumexp` (BSD-3-Clause, https://scipy.org), NumPy
softmax examples (BSD-3-Clause, https://numpy.org), and PyTorch softmax
stability guidance (BSD-3-Clause, https://pytorch.org).
