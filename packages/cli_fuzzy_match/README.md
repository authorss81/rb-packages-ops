# cli_fuzzy_match

Pure Redblue fuzzy subsequence matching and ranking for command palettes,
completion menus, file pickers, and CLI filters. It provides case-insensitive
Unicode matching with start-of-string, word-boundary, camelCase, and
consecutive-run bonuses. There is no FFI, C shim, or host dependency.

Concept id: `cli_cli_fuzzy_match`

The scoring conventions follow [fzf](https://github.com/junegunn/fzf) (MIT),
the `SkimMatcherV2` matcher in
[fuzzy-matcher](https://github.com/lotabout/fuzzy-matcher) (MIT), and the
[VS Code fuzzy scorer](https://github.com/microsoft/vscode) (MIT). The
implementation is original pure Redblue.

## Import

```redblue
import cli_fuzzy_match to F
```

## API

### `fuzzy_match(pattern, candidate)`

Returns a match record. A pattern matches when every case-folded pattern code
point appears in order inside the case-folded candidate. The record always has:

| Field | Meaning |
| --- | --- |
| `matched` | `yes` or `no` |
| `score` | higher is better; empty patterns score `0` |
| `positions` / `byte_positions` | UTF-8 byte offsets of matched candidate characters |
| `char_positions` / `indices` | code-point indexes of matched candidate characters |
| `matched_positions` | alias for `byte_positions` |
| `base_score`, `start_bonus`, `boundary_bonus`, `consecutive_bonus`, `gap_penalty`, `exact_bonus` | score components |
| `start`, `boundary`, `consecutive` | aliases for the matching bonus components |
| `match_length` | number of matched folded code points |

When the pattern is not a subsequence of the candidate, `matched` is `no`,
`score` is `0`, and the position lists are empty. No error is raised for a
normal non-match.

```redblue
set result to F.fuzzy_match("fb", "foobar")
expect result.matched to be yes
expect result.positions to be [0, 3]
expect result.start_bonus to be 5
```

A contiguous run is worth more than the same characters scattered with gaps:

```redblue
expect F.fuzzy_match("ab", "xab").score > F.fuzzy_match("ab", "xaxb").score to be yes
```

An empty pattern is a neutral match for every candidate:

```redblue
expect F.fuzzy_match("", "anything").score to be 0
```

### `fuzzy_score(pattern, candidate)`

Returns the numeric score for a match, or `nothing` when there is no match.
Empty patterns return `0`.

```redblue
expect F.fuzzy_score("fb", "foobar") > 0 to be yes
expect F.fuzzy_score("zzz", "foobar") to be nothing
expect F.fuzzy_score("", "anything") to be 0
```

### `match_positions(pattern, candidate)`

Returns the UTF-8 byte offsets of the matched candidate characters. The list is
empty for an empty pattern and for a non-match.

```redblue
expect F.match_positions("é", "café") to be [3]
expect F.match_positions("日😀", "x日y😀z") to be [1, 5]
```

### `fuzzy_filter(pattern, candidates, options)`

Scores every candidate, drops non-matches, and returns match records sorted by
descending score and then by ascending original index. Equal scores therefore
keep their original order. `options` is optional and may be either a limit
number or a record with a `limit` field.

Each result record contains the original `index`, the original `value`, the
matched `candidate`/`text`, plus all of the `fuzzy_match` score and position
fields.

```redblue
set ranked to F.fuzzy_filter("fb", ["foo-bar", "foobar", "fbar", "zzz"])
expect ranked[0].candidate to be "fbar"
expect ranked[0].positions to be [0, 1]

set top to F.fuzzy_filter("fb", ["foobar", "fbar"], {limit: 1})
expect length(top) to be 1
```

Candidates may be text or records containing a `text`, `value`, `candidate`,
`label`, or `name` field.

## Unicode handling

Matching uses Unicode-aware case folding per code point, following the full
fold mappings in Unicode `CaseFolding.txt`. Common expansions are supported,
including `ß`/`ẞ` to `ss`, final sigma `ς` to `σ`, long s `ſ` to `s`, the
common Latin ligatures, the Armenian ligatures, Greek symbol variants such as
`ϐ` to `β` and `ϵ` to `ε`, and combining forms such as `ẖ` to `h` plus a
combining macron below. Turkish dotted capital `İ` folds to `i` plus a
combining dot above, and the Kelvin (`K`) and Angstrom (`Å`) signs fold to
`k` and `å`. Titlecase and uppercase characters are folded through their
lowercase form. The expansion rules cover the full case-fold mappings in Unicode
`CaseFolding.txt`, including Greek extended iota-subscript forms and the
Cherokee uppercase/lowercase pairs. Reported positions always
refer to the original candidate, so matching an expanded character such as `ß`
reports the byte offset of that one original character.

Non-ASCII text, astral emoji, zero-width joiners, combining marks, and NUL are
handled without panics. Patterns longer than the candidate, empty candidates,
and non-subsequence patterns return a normal non-match.

## Error behavior

A non-text `pattern`, `candidate`, or filter item raises a catchable Redblue
runtime error, as does a non-list `candidates` value or an invalid limit. A
limit record must contain a `limit` field; empty records, misspelled fields,
`nothing`, non-numbers, fractional numbers, and negative values raise before any
candidate is scored. Patterns or candidates longer than 500,000 code points, and
pattern/candidate pairs whose folded product exceeds 10,000,000 cells, raise a
catchable work-budget error. Empty patterns short-circuit before candidate
preparation, so they return score `0` even for oversized candidates. The module
remains usable after a caught error.

```redblue
set caught to no
try
    F.fuzzy_match(1, "abc")
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/cli_fuzzy_match_test.rbl
```

or run the repository verification gate:

```sh
ops-core/verify.sh cli_fuzzy_match
```
