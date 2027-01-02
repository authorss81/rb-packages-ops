# ai_edit_distance

Pure Redblue string distance metrics for fuzzy search, spelling correction, and
near-duplicate matching. It provides Levenshtein, unrestricted
Damerau-Levenshtein, Jaro-Winkler, Hamming, and normalized distances with no
FFI, C shim, or host dependency.

Concept id: `ai_ai_edit_distance`

The algorithms follow the conventions of [strsim-rs](https://github.com/danielstjules/strsim-rs)
(MIT).

## Import

```redblue
import ai_edit_distance to D
```

## API

### `levenshtein(first, second)`

Returns the minimum number of single-character insertions, deletions, and
substitutions needed to turn `first` into `second`.

```redblue
expect D.levenshtein("kitten", "sitting") to be 3
expect D.levenshtein("", "abc") to be 3
expect D.levenshtein("same", "same") to be 0
```

### `damerau_levenshtein(first, second)`

Returns the unrestricted Damerau-Levenshtein distance, where an adjacent
transposition counts as one edit. Unlike the optimal-string-alignment (OSA)
variant, a substring may be edited more than once.

```redblue
expect D.damerau_levenshtein("ca", "ac") to be 1
expect D.levenshtein("CA", "ABC") to be 3
expect D.damerau_levenshtein("CA", "ABC") to be 2
```

### `jaro_winkler(first, second)`

Returns the Jaro-Winkler similarity in the range `0` to `1`, where `1` means the
texts are identical. The score rewards a shared prefix of up to four characters.
Both empty texts score `1`; one empty text scores `0`.

This implementation intentionally exposes a **symmetrized** Jaro-Winkler metric:
it averages the canonical directional Jaro-Winkler similarities for `(first,
second)` and `(second, first)`, so `jaro_winkler(a, b) == jaro_winkler(b, a)`
even for duplicate-heavy or otherwise greedy-matching-sensitive inputs. For
inputs where directional matching does not diverge, this matches the standard
Jaro-Winkler value.

```redblue
expect D.jaro_winkler("DIXON", "DIXON") to be 1
expect math.abs(D.jaro_winkler("MARTHA", "MARHTA") - 0.9611111111111111) < 0.000000001 to be yes
```

### `hamming(first, second)`

Returns the number of positions at which two equal-length texts differ. The
distance requires equal lengths and raises a catchable error otherwise.

```redblue
expect D.hamming("karolin", "kathrin") to be 3
expect D.hamming("", "") to be 0
```

### `normalized_distance(first, second, metric)`

Returns a distance in the range `0` to `1` by dividing the raw distance by the
length of the longer text. Both empty texts return `0`. `metric` is optional and
defaults to `"levenshtein"`. Accepted names are:

- `"levenshtein"` / `"edit"`
- `"damerau"` / `"damerau_levenshtein"` / `"damerau-levenshtein"` / `"dl"`
- `"hamming"`
- `"jaro_winkler"` / `"jaro-winkler"` / `"jaro"`

For Jaro-Winkler the normalized distance is `1 - similarity`. For Hamming the
two texts must have equal length.

```redblue
expect D.normalized_distance("", "abc") to be 1
expect math.abs(D.normalized_distance("kitten", "sitting") - (3 / 7)) < 0.000000001 to be yes
expect D.normalized_distance("ca", "ac", "damerau") to be 0.5
```

## Error behavior

The following conditions raise a catchable Redblue runtime error:

- a non-text argument to any public function
- `hamming` (or normalized Hamming) with unequal lengths
- an unknown metric name
- a non-identical input longer than 1024 code points passed to
  `levenshtein`, `damerau_levenshtein`, `jaro_winkler`, or
  `normalized_distance` with one of those metrics
- a non-identical `hamming` input longer than 4096 code points
- a `levenshtein` or `damerau_levenshtein` pair whose code-point product
  exceeds 250000 comparison cells

All size limits are checked before the identity check, so even identical inputs
longer than a limit raise a catchable error. The length limits are also applied
when one side is empty, so a non-identical empty-versus-long pair cannot bypass
them. The limits keep untrusted input from exhausting CPU or retaining an
unbounded Damerau-Levenshtein matrix. Use `try`/`catch` when input is
untrusted.

Unknown-metric errors render the rejected name with quotes and backslashes
escaped, control characters and Unicode noncharacters replaced, over-long
names truncated, and C1, line-separator, and bidi override characters
neutralized so hostile names cannot forge or visually reorder log lines.
Validation failures always raise catchable `Runtime failure` errors carrying
the `ai_edit_distance:` prefix through a single assertion-independent
`collections.field` failure primitive, so error behavior does not depend on
assertion configuration. Text arguments are never rewritten
or normalized: NUL, control, combining, and astral code points are compared
as ordinary code points.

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
rb test tests/ai_edit_distance_test.rb
```
