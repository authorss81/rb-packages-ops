# ai_rouge_score

Pure Redblue ROUGE (Recall-Oriented Understudy for Gisting Evaluation) metrics
for summarization, machine translation, and generated-text evaluation. It
provides deterministic tokenization, longest-common-subsequence scoring,
clipped ROUGE-N counts, beta-weighted F-measures, and multi-reference
aggregation with no FFI, C/Rust shim, or host dependency.

Concept id: `ai_ai_rouge_score`

The metric semantics follow Lin (2004) and the Apache-2.0 reference
implementations in
[google-research/rouge-score](https://github.com/google-research/google-research/tree/master/rouge),
the [rouge PyPI package](https://github.com/pltrdy/rouge), and
[NLTK](https://www.nltk.org) (Apache-2.0). Attribution is recorded in
`rb.toml`.

The canonical source is `src/ai_rouge_score.rbl`. The existing
`src/ai_rouge_score.rb` entry point remains byte-identical for legacy import
resolution, and both module symlinks in `modules/` point at the canonical files.

## Import

```redblue
import ai_rouge_score to R
```

## Inputs and tokenization

Candidates and references may be raw text or a list of already-tokenized text
tokens. Text is split on Unicode whitespace, each token is trimmed, and empty
tokens are dropped. The result is deterministic and independent of the host
locale.

Tokenization is case-sensitive unless `lowercase` is enabled. Unicode tokens
are preserved verbatim apart from trimming and optional lowercasing. `casefold`
is an alias for `lowercase`, not full Unicode case folding: for example `ß`
stays `ß`, `İ` becomes `i` plus U+0307, and final sigma `ς` stays `ς`.

```redblue
expect R.tokenize("  The   cat\tsat\non the mat  ") to be ["The", "cat", "sat", "on", "the", "mat"]
expect R.tokenize("The CAT", {lowercase: yes}) to be ["the", "cat"]
expect R.tokenize(["  Héllo ", "世界", ""]) to be ["Héllo", "世界"]
expect R.tokenize(["Héllo", "世界"], {lower: yes}) to be ["héllo", "世界"]
```

Options accepted by every metric function:

- `lowercase` (default `no`) lowercases tokens before scoring. Aliases:
  `lower`, `casefold`. The `casefold` alias uses the same lowercase operation
  as `lowercase`; it does not perform full Unicode case folding.
- `beta` (default `1`) weights recall against precision in the F-measure. It
  must be between `0` and `1000000` inclusive.
- `detail` (default `no`) makes `rouge_n` and `rouge_l` return a record instead
  of the F-measure. Aliases: `details`, `full`, `verbose`.

To bound untrusted input, candidates and each reference are limited to `1024`
tokens, `65536` characters in total, and `4096` characters per token. A call
accepts at most `64` references, the n-gram order is limited to `250000`, and
the estimated comparison work is limited to `250000` cells. Constructed
n-gram keys are capped at `2000000` characters so long tokens cannot force
unbounded key building. Inputs that exceed these limits raise a catchable
error before the quadratic LCS or n-gram work starts.

## Reference forms

A reference may be any of:

- a text string (`"the cat sat"`)
- a token list (`["the", "cat", "sat"]`)
- a list of references, where each entry is text or a token list

Ambiguity is resolved deterministically. A list containing any nested token list
is treated as multiple references. A list of plain strings is treated as one
token list unless an entry contains whitespace, in which case it is treated as
multiple text references. Preserve single-word multi-references with
`{multi_reference: yes}`:

```redblue
expect R.rouge_l("a b", ["a b", "a c"]) to be 1
expect R.rouge_l("a b", ["a b", "a c"], {detail: yes}).reference_count to be 2
expect R.rouge_l("a b", [["a", "b"], ["a", "c"]], {detail: yes}).reference_count to be 2
expect R.rouge_l("a b", ["a", "b"]) to be 1
```

An empty reference list is valid and produces zero precision, recall, and
F-measure instead of raising an error. Empty candidates and empty reference
strings likewise score `0` without division by zero.

## API

### `tokenize(value, options)`

Returns the normalized token list for text or a token list. A non-text item in a
token list, or any other input type, raises a catchable error.

### `lcs_length(candidate, reference, options)`

Returns the length of the longest common subsequence of the two token
sequences. Order is significant, but the matched tokens need not be contiguous.

```redblue
expect R.lcs_length(["a", "b", "c"], ["a", "b", "c"]) to be 3
expect R.lcs_length("a b c", "a c b") to be 2
expect R.lcs_length(["a", "b"], ["c", "d"]) to be 0
expect R.lcs_length("A B C", "a b c", {lowercase: yes}) to be 3
```

### `rouge_n(candidate, references, n, options)`

Returns the beta-weighted ROUGE-N F-measure, or a detail record when
`{detail: yes}` is supplied. `n` defaults to `1` and must be a positive whole
number.

ROUGE-N uses clipped n-gram counts:

```text
overlap = sum over candidate n-grams of min(candidate count, reference count)
precision = overlap / number of candidate n-grams
recall    = overlap / number of reference n-grams
F_beta    = (1 + beta^2) * precision * recall / (beta^2 * precision + recall)
```

Clipping guarantees that repeated candidate n-grams cannot push recall above
`1`. A zero denominator produces `0`. When `n` is larger than the available
token count on either side, that side contributes no n-grams and the score is
`0` rather than an error; work is only charged for n-grams that can exist.
N-gram keys length-prefix each token, so tokens containing separator or control
characters cannot collide with other token sequences.

In detail records, the raw `overlap`, `candidate_ngrams`, and
`reference_ngrams` fields are taken from the reference with the highest
F-measure. Top-level `precision`, `recall`, and `fmeasure` come from that same
reference so they agree with the raw fields. The `max` aggregate remains
component-wise maxima, and `per_reference` contains the raw fields for every
reference, including multi-reference calls.

```redblue
expect R.rouge_n("the cat sat", "the cat sat") to be 1
expect R.rouge_n("a a a a", "a a", 1) to be 0.6666666666666666

set repeated to R.rouge_n("a a a a", "a a", 1, {detail: yes})
expect repeated.precision to be 0.5
expect repeated.recall to be 1
expect repeated.overlap to be 2

expect R.rouge_n("the cat the cat", "the cat", 2) to be 0.5
```

The third argument may also be an options record containing `n`:

```redblue
expect R.rouge_n("a b c", "a b c", {n: 1}) to be 1
expect R.rouge_n("a b c d", "a b", {n: 1, beta: 0.5}) to be 0.5555555555555556
```

### `rouge_l(candidate, references, options)`

Returns the beta-weighted ROUGE-L F-measure, or a detail record when
`{detail: yes}` is supplied. ROUGE-L uses the longest common subsequence length
`lcs`:

```text
precision = lcs / candidate token count
recall    = lcs / reference token count
F_beta    = (1 + beta^2) * precision * recall / (beta^2 * precision + recall)
```

Identical token lists return `1`; disjoint lists and empty inputs return `0`.
For detail records, top-level `precision`, `recall`, `fmeasure`, `lcs`,
`candidate_length`, and `reference_length` all come from the reference with the
highest F-measure, so they are internally consistent. The `max` aggregate
remains component-wise maxima, while `per_reference` reports those raw fields
for every reference.

```redblue
expect R.rouge_l(["a", "b", "c"], ["a", "b", "c"]) to be 1
expect R.rouge_l(["a", "b"], ["c", "d"]) to be 0
expect R.rouge_l("a b", "") to be 0
expect R.rouge_l("", "a b") to be 0

set detail to R.rouge_l("a b c d", "a c", {detail: yes})
expect detail.lcs to be 2
expect detail.precision to be 0.5
expect detail.recall to be 1
```

A numeric third argument is treated as `beta`:

```redblue
expect R.rouge_l("a b c d", "a b", 2) to be 0.8333333333333334
```

### `score(candidate, references, options)`

Computes ROUGE-N and ROUGE-L together for every reference and returns the
per-reference results plus max and mean aggregates.

```redblue
set report to R.score("a b", ["a b", "a c"])
expect report.reference_count to be 2
expect report.references[0].rouge_n.fmeasure to be 1
expect report.references[1].rouge_l.precision to be 0.5
expect report.max.rouge_l.fmeasure to be 1
expect math.abs(report.mean.rouge_n.fmeasure - 0.75) < 0.000000001 to be yes
```

The returned record contains:

- `n`, `beta`, `candidate_length`, `reference_count`
- `rouge_n` and `rouge_l`, each with `precision`, `recall`, `fmeasure`, the
  short aliases `p`, `r`, `f`, `max`, `mean`, and `per_reference`
- `max` and `mean`, each containing the `rouge_n` and `rouge_l` aggregates
- `references` / `per_reference`, one record per reference with both
  `rouge_n` and `rouge_l` details

Top-level `precision`, `recall`, and `fmeasure` are the ROUGE-L max aggregates.
Use `report.rouge_n` for the ROUGE-N aggregates.

Per-reference and aggregate values obey the same clipping and zero-denominator
rules. The aggregate `max` is taken component by component; `mean` is the
arithmetic mean across references.

## Error behavior

The following conditions raise a catchable Redblue runtime error:

- a non-text candidate or reference item
- an unsupported options value
- a non-numeric, non-finite, non-positive, fractional, or greater-than-`250000`
  `n`
- a non-numeric, non-finite, negative, or greater-than-`1000000` `beta`
- mixing text and token lists inside one reference list
- more than `1024` tokens or raw token-list entries in a candidate or reference
- more than `65536` characters in a candidate or reference
- a token longer than `4096` characters
- more than `64` references in one call
- more than `1024` entries in a reference list
- estimated LCS or n-gram work above `250000` comparison cells
- constructed n-gram keys above `2000000` characters
- passing options both as the `n` record and as the fourth argument to
  `rouge_n`

Use `try`/`catch` when input is untrusted. A failed call leaves the module
usable.

```redblue
set caught to no
try
    R.rouge_n("a b", "a b", 0)
catch problem
    set caught to yes
end
expect caught to be yes
expect R.rouge_l("a b", "a b") to be 1
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/ai_rouge_score_test.rbl
```

The original `tests/ai_rouge_score_test.rb` suite and the Slice 2/3 hardening
suites remain runnable in the same directory.
