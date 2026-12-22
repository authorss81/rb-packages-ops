# data_levenshtein

Pure Redblue Unicode code-point edit distances for fuzzy matching, spell
checking, and near-duplicate detection. All algorithms measure Redblue text by
code point, so combining marks are separate positions rather than bytes. There
is no FFI, C shim, or host dependency.

Concept id: `data_data_levenshtein`

The distance conventions follow [strsim-rs](https://github.com/danielstjules/strsim-rs)
(MIT). The threshold helper uses bounded Ukkonen-style banded dynamic
programming.

## Import

```redblue
import data_levenshtein to D
```

## API

### `levenshtein(first, second)`

Returns the minimum number of single-code-point insertions, deletions, and
substitutions needed to turn `first` into `second`. The implementation keeps
only two rows, so memory is linear in the shorter text. Code points are
materialized once, so the scan is linear in the number of comparison cells
rather than repeatedly slicing the input text.

```redblue
expect D.levenshtein("kitten", "sitting") to be 3
expect D.levenshtein("same", "same") to be 0
expect D.levenshtein("", "abc") to be 3
```

### `damerau_levenshtein(first, second)`

Returns the unrestricted Damerau-Levenshtein distance, where an adjacent
transposition counts as one edit and a substring may be edited more than once.

```redblue
expect D.damerau_levenshtein("ca", "ac") to be 1
expect D.damerau_levenshtein("CA", "ABC") to be 2
```

### `hamming(first, second)`

Returns the number of positions at which two equal-length texts differ. The
distance raises a catchable error when the lengths differ. Each input may be at
most 4096 code points; the scan uses materialized code points and is linear in
the input length.

```redblue
expect D.hamming("karolin", "kathrin") to be 3
expect D.hamming("", "") to be 0
```

### `levenshtein_normalized(first, second)`

Returns `levenshtein(first, second) / max(length(first), length(second))`. The
result is in `0..=1`; identical texts score `0`, and two empty texts also score
`0` without dividing by zero.

```redblue
expect D.levenshtein_normalized("same", "same") to be 0
expect D.levenshtein_normalized("", "") to be 0
expect D.levenshtein_normalized("", "abc") to be 1
expect math.abs(D.levenshtein_normalized("kitten", "sitting") - (3 / 7)) < 0.000000001 to be yes
```

### `levenshtein_within(first, second, limit)`

Returns `yes` when `levenshtein(first, second) <= limit`, otherwise `no`. It
uses a banded dynamic program that prunes rows beyond the limit, so the work is
proportional to the threshold rather than the full matrix. It agrees exactly
with comparing the full Levenshtein distance against the same integer limit.
The band is also capped at 1000000 comparison cells so a near-full band cannot
exhaust the interpreter budget.

```redblue
expect D.levenshtein_within("kitten", "sitting", 2) to be no
expect D.levenshtein_within("kitten", "sitting", 3) to be yes
expect D.levenshtein_within("", "", 0) to be yes
expect D.levenshtein_within("", "abc", 2) to be no
```

## Unicode behavior

```redblue
expect length("e\u0301") to be 2
expect D.levenshtein("e\u0301", "é") to be 2
expect D.levenshtein("😀", "😁") to be 1
expect D.hamming("日本語", "日本人") to be 1
```

## Error behavior

The following conditions raise a catchable Redblue runtime error:

- a non-text argument to any public function
- malformed UTF-8 inside an input text, rejected by the code-point decoder
  after the absolute 4096-code-point length cap and before any identity,
  empty-side, negative-limit, or work-cap fast path (the host text type cannot
  represent malformed UTF-8 or lone surrogates; `bytes.text` validates eagerly,
  and internal decoder entry points enforce the same checks directly)
- `hamming` with unequal lengths, or with either input longer than 4096 code
  points
- a non-numeric or non-finite `limit` (such as `NaN` or either infinity) passed
  to `levenshtein_within`; finite fractional limits are floored
- an input longer than 4096 code points passed to `levenshtein`,
  `damerau_levenshtein`, `levenshtein_normalized`, or `levenshtein_within`
  (including identical inputs, and when the `levenshtein_within` limit is
  negative)
- a `levenshtein` or `levenshtein_normalized` pair whose code-point product
  exceeds 1000000 comparison cells
- a `damerau_levenshtein` pair whose code-point product exceeds 100000
  comparison cells, whose retained row matrix
  `(shorter + 2) * (longer + 2)` exceeds 100000 cells, or whose union
  alphabet cache estimate `distinct(first ∪ second) * (shorter + 2)` exceeds
  100000 cells. These lower Damerau caps keep the retained matrix and
  per-row union cache inside the interpreter's fixed step and memory budget.
- a `levenshtein_within` band whose estimated comparison-cell count exceeds
  1000000

All absolute length caps are enforced before UTF-8 decoding. Inputs are then
decoded before any identity, empty-side, negative-limit, or work-cap fast path,
so malformed UTF-8 is always rejected first. Identical inputs within the 4096
code-point cap still take the identity fast path before comparison-cell,
retained-matrix, or cache work guards; identical inputs above the cap are
rejected by every function, including `levenshtein_within` regardless of the
limit. `levenshtein_within` returns `no` for a negative limit on inputs within
the cap, and its length-difference and `limit >= max(length)` shortcuts are
evaluated only after the 4096-code-point guard.

Redblue `text` values are always valid Unicode scalar text. Malformed UTF-8
byte sequences and lone surrogates cannot be constructed as text because
`bytes.text` validates eagerly, and the public API rejects raw byte lists as
non-text values. The package decoder still validates every sequence directly
so malformed bytes passed to internal helpers or a future host boundary are
rejected rather than silently replaced.

```redblue
set caught to no
try
    D.hamming("abc", "ab")
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/data_levenshtein_test.rb
```
