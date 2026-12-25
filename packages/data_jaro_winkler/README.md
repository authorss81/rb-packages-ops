# data_jaro_winkler

Pure Redblue Jaro and Jaro-Winkler similarity for fuzzy matching, spelling
suggestions, record linkage, and near-duplicate detection. Every score is
computed over Unicode code points, not bytes, so combining marks and astral
emoji are handled as ordinary code points. There is no FFI, C shim, or host
dependency.

Concept id: `data_data_jaro_winkler`

The conventions follow the classic Jaro (1989) and Winkler (1990) definitions.
Jaro matching and transposition handling matches
[strsim-rs](https://github.com/danielstjules/strsim-rs) (MIT), including
flooring the half-transposition count after division. This package intentionally
diverges from
[Apache Commons Text](https://commons.apache.org/proper/commons-text/)
(Apache-2.0) in two ways: it keeps the floored half-transposition count and it
boosts only when the base Jaro score is strictly greater than `0.7`, whereas
Apache Commons Text keeps a fractional half-transposition count and boosts at
`>= 0.7`. Both cap the Winkler prefix at four code points. Scores can therefore
differ for some edge cases, such as `jaro("abc", "bcaaaa")`, which returns
`0.7222222222222222` here.

## Import

```redblue
import data_jaro_winkler to J
```

## API

### `jaro(first, second)`

Returns the Jaro similarity in the closed interval `0..=1`.

- Identical texts, including two empty texts, score `1`.
- If exactly one text is empty, the score is `0`.
- Texts with no shared characters score `0`.
- `jaro(first, second)` always equals `jaro(second, first)`.

```redblue
expect math.abs(J.jaro("MARTHA", "MARHTA") - 0.9444444444444445) < 0.000000001 to be yes
expect J.jaro("", "") to be 1
expect J.jaro("a", "") to be 0
expect J.jaro("a", "b") to be 0
```

### `jaro_winkler(first, second)`

Returns the Jaro-Winkler similarity in `0..=1`. The Winkler boost uses the
common prefix, capped at four code points, with the conventional scaling factor
`0.1`. The boost is applied only when the base Jaro score is greater than
`0.7`.

```redblue
expect math.abs(J.jaro_winkler("MARTHA", "MARHTA") - 0.9611111111111111) < 0.000000001 to be yes
expect math.abs(J.jaro_winkler("DWAYNE", "DUANE") - 0.84) < 0.000000001 to be yes
expect J.jaro_winkler("same", "same") to be 1
```

### `jaro_winkler_with_prefix(first, second, prefix_length)`

Same as `jaro_winkler`, but accepts an explicit prefix length. The value must be
a whole number and must not be negative. Values above four are clamped to four,
so the boost can never use more than a four-code-point prefix. Omitting the
argument uses the default cap of four.

```redblue
expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 4) to be J.jaro_winkler("abcdefgh", "abcdefgX")
expect J.jaro_winkler_with_prefix("abcdefgh", "abcdefgX", 100) to be J.jaro_winkler("abcdefgh", "abcdefgX")
expect J.jaro_winkler_with_prefix("MARTHA", "MARHTA", 0) to be J.jaro("MARTHA", "MARHTA")
```

### `jaro_winkler_with_scaling(first, second, scaling)`

Same as `jaro_winkler`, but accepts an explicit scaling factor. The factor must
be a finite number in `0..=0.25`. Values outside that interval raise a catchable
error instead of allowing a score above `1`. Omitting the argument uses `0.1`.

```redblue
expect math.abs(J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0) - J.jaro("MARTHA", "MARHTA")) < 0.000000001 to be yes
expect math.abs(J.jaro_winkler_with_scaling("MARTHA", "MARHTA", 0.25) - 0.9861111111111112) < 0.000000001 to be yes
```

### `jaro_is_match(first, second, threshold)`

Returns `yes` when `jaro_winkler(first, second) >= threshold`, otherwise `no`.
The name is historical; despite `jaro` in the name, this helper scores
Jaro-Winkler, not plain Jaro. The comparison is inclusive, so a score exactly
equal to the threshold is a match. The threshold must be a finite number in
`0..=1`; otherwise the call raises a catchable error. Omitting the argument
uses `0.7`.

```redblue
set score to J.jaro_winkler("MARTHA", "MARHTA")
expect J.jaro_is_match("MARTHA", "MARHTA", score) to be yes
expect J.jaro_is_match("MARTHA", "MARHTA", score - 0.000001) to be yes
expect J.jaro_is_match("MARTHA", "MARHTA", score + 0.000001) to be no
expect J.jaro_is_match("MARTHA", "MARHTA", 1) to be no
expect J.jaro_is_match("same", "same", 1) to be yes
```

## Unicode behavior

Scores are computed over code points. A combining sequence such as `e` plus a
combining acute accent counts as two positions, while a precomposed `é` counts
as one. Astral characters such as emoji count as one code point each.

```redblue
expect length("e\u0301") to be 2
expect J.jaro("e\u0301", "é") < 1 to be yes
expect J.jaro("😀", "😁") to be 0
expect J.jaro("日本語", "日本語") to be 1
expect J.jaro("😀😁", "😁😀") to be J.jaro("😁😀", "😀😁")
```

## Error behavior

The following conditions raise a catchable Redblue runtime error:

- a non-text argument to any public function
- a non-numeric or non-finite `prefix_length`, `scaling`, or `threshold`
- a negative or fractional `prefix_length`
- a `scaling` outside `0..=0.25`
- a `threshold` outside `0..=1`
- an input longer than 4096 code points

The per-input code-point length guard runs before equality, empty-side, or
UTF-8 decoding fast paths, so every entry point validates and bounds both
operands consistently.

```redblue
set caught to no
try
    J.jaro_winkler_with_scaling("a", "b", 0.5)
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/data_jaro_winkler_test.rb
rb test tests/data_jaro_winkler_hardening_test.rb
rb test tests/data_jaro_winkler_edge_test.rbl
rb test tests/data_jaro_winkler_realworld_test.rbl
rb test tests/data_jaro_winkler_acceptance_test.rbl
rb test tests/data_jaro_winkler_reference_test.rbl
rb test tests/data_jaro_winkler_gap_test.rbl
rb test tests/data_jaro_winkler_final_gap_test.rbl
rb test tests/data_jaro_winkler_review_hardening_test.rbl
rb test tests/data_jaro_winkler_final_hardening_test.rbl
rb test tests/data_jaro_winkler_resumed_gap_test.rbl
```
