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
- malformed UTF-8 bytes inside an input text, rejected during code-point
  decoding before any indexing
- `hamming` with unequal lengths, or with non-identical text longer than 4096
  code points
- a non-numeric or non-finite `limit` (such as `NaN` or either infinity) passed
  to `levenshtein_within`; finite fractional limits are floored
- a non-identical input longer than 4096 code points passed to
  `levenshtein`, `damerau_levenshtein`, `levenshtein_normalized`, or
  `levenshtein_within`
- a `levenshtein` or `levenshtein_normalized` pair whose code-point product
  exceeds 1000000 comparison cells
- a `damerau_levenshtein` pair whose code-point product exceeds 1000000
  comparison cells, or whose retained row cache
  `(shorter + 2) * (longer + 2)` or longer-length estimate
  `longer * (longer + 2)` exceeds 1000000 cells while the union alphabet
  estimate `distinct(first ∪ second) * (longer + 2)` also exceeds 1000000
  cells. Because the union alphabet is small, the retained full row matrix may
  still exceed 1000000 stored cells by fewer than 9000 cells.
- a `levenshtein_within` band whose estimated comparison-cell count exceeds
  1000000

Identical inputs, `hamming` equality, and `levenshtein_within` cases that are
decided by the length difference or by `limit >= max(length)` are handled
before those size checks. These exemptions only inspect length or identity, so
they stay linear and cannot trigger quadratic work.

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
