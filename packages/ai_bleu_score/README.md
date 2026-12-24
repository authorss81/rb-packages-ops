# ai_bleu_score

Pure Redblue BLEU (Bilingual Evaluation Understudy) metric for evaluating
generated text against one or more references. It provides n-gram counting,
clipped modified precision, the brevity penalty, and a complete BLEU score with
no FFI, C shim, or host dependency.

Concept id: `ai_ai_bleu_score`

The metric follows Papineni et al. (2002), matching the conventions used by
[NLTK](https://www.nltk.org) `nltk.translate.bleu_score` (Apache-2.0) and
[sacrebleu](https://github.com/mjpost/sacrebleu) (Apache-2.0).

## Import

```redblue
import ai_bleu_score to B
```

## API

Inputs may be raw text or a list of already-tokenized text tokens. Text is split
on Unicode whitespace, trimmed, and empty tokens are dropped. Tokenization is
case-sensitive unless `lowercase` is enabled.

### `ngram_counts(value, n, options)`

Returns a record mapping each n-gram to its count, in first-appearance order.
`n` defaults to `1`. Use `keys` for the n-grams and `collections.field` for a
count.

```redblue
set counts to B.ngram_counts("the cat the cat", 1)
expect keys(counts) to be ["the", "cat"]
expect collections.field(counts, "the") to be 2

set bigrams to B.ngram_counts("the cat the cat", 2)
expect keys(bigrams) to be ["the cat", "cat the"]
expect collections.field(bigrams, "the cat") to be 2
```

Options:

- `lowercase` (default `no`) lowercases tokens before counting.
- `separator` (default `" "`) joins tokens inside an n-gram key.

A window larger than the token list returns an empty record.

### `modified_precision(candidate, references, n, options)`

Returns the clipped n-gram precision:

```text
sum over candidate n-grams of min(candidate count, max reference count)
-----------------------------------------------------------------------
                 number of candidate n-grams
```

Repeated candidate n-grams are clipped against the highest count seen in any
single reference. The result is `0` when the candidate is empty or shorter than
`n`.

`references` may be one text, a list of reference texts, or a list of token
lists. Do not mix text references and token-list references in the same call. A
single tokenized reference must be nested, for example `[["the", "cat"]]`.

```redblue
set candidate to "the cat sat on the mat"
set reference to "the cat is on the mat"
expect math.abs(B.modified_precision(candidate, reference, 1) - 0.8333333333333334) < 0.000000001 to be yes
expect math.abs(B.modified_precision(candidate, reference, 2) - 0.6) < 0.000000001 to be yes
expect B.modified_precision(candidate, reference, 4) to be 0

expect B.modified_precision("the the the the", ["the cat", "the the"], 1) to be 0.5
```

### `brevity_penalty(candidate_length, reference_length, options)`

Returns the BLEU brevity penalty:

```text
1                       if candidate_length >= reference_length
exp(1 - reference_length / candidate_length)   otherwise
0                       if candidate_length is 0
```

Both arguments may be numbers. For convenience, raw candidate text/tokens and
reference text/tokens are also accepted, and the effective reference length is
then computed with the closest-length rule (ties prefer the shorter reference).

```redblue
expect B.brevity_penalty(5, 5) to be 1
expect math.abs(B.brevity_penalty(5, 10) - 0.36787944117144233) < 0.000000001 to be yes
expect B.brevity_penalty("a b c d", ["a b c d e", "a b c"]) to be 1
```

### `bleu_score(candidate, references, options)`

Returns the corpus-free sentence BLEU score:

```text
BLEU = brevity_penalty * exp(sum(weight_n * log(modified_precision_n)))
```

The effective reference length is the reference length closest to the candidate
length; ties prefer the shorter reference. With the default no-smoothing mode,
any order with zero precision makes the whole score `0`.

```redblue
expect math.abs(B.bleu_score("the cat sat on the mat", "the cat sat on the mat") - 1) < 0.000000001 to be yes
expect math.abs(B.bleu_score("the cat sat on the mat", "the cat is on the mat", {max_n: 3}) - 0.5) < 0.000000001 to be yes
expect B.bleu_score("a b c", "a b c") to be 0
expect math.abs(B.bleu_score("a b c", "a b c", {smoothing: "add_one"}) - 1) < 0.000000001 to be yes
```

Options:

- `max_n` / `max_order` / `n` (default `4`) is the highest n-gram order. It must
  be a positive whole number.
- `weights` (default uniform `1 / max_n`) is a list or comma-separated text of
  exactly `max_n` non-negative numbers with a positive sum. Weights are not
  normalized, so `[1, 0, 0, 0]` scores unigram precision only.
- `smoothing` / `smooth` (default `"none"`) accepts `"none"` (`method0`),
  `"add_one"` (`method1`), or `"floor"` (`method2`).
- `lowercase` (default `no`) lowercases candidate and reference tokens.

`sentence_bleu` is a convenience alias for `bleu_score`.

## Limits

Inputs are bounded so a single untrusted call cannot force unbounded work. All
limits fail through the same catchable package errors as malformed input.

- text candidates and references: at most 16,000,000 characters
- token lists: at most 1,000,000 tokens
- n-gram order: at least 1 and at most 1024
- references: at most 100,000 entries
- n-gram generation: at most 50,000,000 `(windows * order)` elements per call.
  For `bleu_score` this budget is cumulative across all weighted orders and
  across both the candidate and every reference, so a high `max_n` over a long
  candidate or a long/hostile reference list fails fast instead of doing
  quadratic work. `modified_precision` applies the same candidate+reference
  budget to its single order.

Numeric `brevity_penalty` values are also checked for finiteness. If the length
ratio would overflow or produce a non-finite value, the penalty is `0` rather
than leaking an infinity or raising an arithmetic error.

## Error behavior

The following conditions raise a catchable Redblue runtime error:

- a candidate or token that is not text
- references that are missing, empty, mixed, or not text/token lists
- a non-positive, fractional, or non-numeric n-gram order
- negative lengths in `brevity_penalty`
- options that are not a record
- a weights value that is not a list/text, has the wrong length, is not numeric,
  is negative, or sums to zero
- an unknown smoothing mode
- an input over any of the documented limits above

Use `try`/`catch` when input is untrusted.

```redblue
set caught to no
try
    B.modified_precision("a b", [], 1)
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory. The canonical `.rbl` suites cover
nominal, contract, hardening, specification, edge, malformed-input, property,
and stress cases; the legacy `.rb` suite remains supported.

```sh
rb test tests/ai_bleu_score_test.rbl
rb test tests/ai_bleu_score_slice3_edge_test.rbl
rb test tests/ai_bleu_score_slice3_property_test.rbl
rb test tests/ai_bleu_score_slice3_adversarial_test.rbl
rb test tests/ai_bleu_score_test.rb
```

The full delta gate runs every `.rbl`/`.rb` file under `tests/`:

```sh
ops-core/verify.sh ai_bleu_score target-repo
```

## Attribution

BLEU semantics follow Papineni et al. (2002), "BLEU: a Method for Automatic
Evaluation of Machine Translation", and the implementations in
[NLTK](https://www.nltk.org) `nltk.translate.bleu_score` (Apache-2.0) and
[sacrebleu](https://github.com/mjpost/sacrebleu) (Apache-2.0).
