# ai_bm25_rank

Pure Redblue BM25 lexical retrieval for search, keyword ranking, and document
scoring. It provides tokenization, term-frequency counting, smoothed inverse
document frequency, per-document BM25 scoring, and corpus ranking with no FFI,
C shim, or host dependency.

Concept id: `ai.inference.bm25_rank`

The ranking formula follows Okapi BM25 with the common `log(1 + ...)` IDF
smoothing used by [rank_bm25](https://github.com/dorianbrown/rank_bm25)
(Apache-2.0), scikit-learn's `TfidfVectorizer` (BSD-3-Clause), and Lucene
`BM25Similarity` (Apache-2.0).

## Import

```redblue
import ai_bm25_rank to B
```

## API

### `tokenize(value, options)`

Splits text into case-folded lexical terms on any run of characters that are not
Unicode letters, numbers, or combining marks. Combining marks stay attached to
their base letters, so decomposed accents and Indic vowel signs are preserved;
tokens made only of combining marks are discarded. A list of already-tokenized
terms is also accepted; each entry is trimmed and treated as one atomic token
under the default policy, preserving internal punctuation and whitespace such
as `snake_case` or `cat dog`. This pre-tokenized-list exception is intentional:
text is always delimiter-split before filtering, while list entries are only
re-split when an active filtering policy requires it (`stopwords` configured,
`keep_numbers: no`, or `min_length` other than `1`) or when Unicode
compatibility folding synthesizes a delimiter inside an otherwise delimiter-free
entry. Empty and punctuation-only inputs return an empty list.

```redblue
expect B.tokenize("The quick, brown FOX!") to be ["the", "quick", "brown", "fox"]
expect B.tokenize("Hello, 世界 42!") to be ["hello", "世界", "42"]
expect B.tokenize(["The", " CAT ", ""]) to be ["the", "cat"]
```

Options:

- `lowercase` (default `yes`) full Unicode case-folds terms (for example `ß` and `ẞ` match `ss`, and final sigma `ς` matches `σ`).
- `min_length` (default `1`) drops shorter terms.
- `stopwords` (default `[]`) accepts a list of terms or a comma-separated text.
- `keep_numbers` (default `yes`) controls whether numeric-only terms survive.

```redblue
expect B.tokenize("the cat and the dog", {stopwords: ["the", "and"]}) to be ["cat", "dog"]
expect B.tokenize("a bb ccc", {min_length: 2}) to be ["bb", "ccc"]
```

### `term_freq(value, options)`

Returns a record mapping each term to its count, in first-appearance order. Use
`keys` for the terms and `collections.field` for a count.

```redblue
set counts to B.term_freq("the cat the CAT")
expect keys(counts) to be ["the", "cat"]
expect collections.field(counts, "the") to be 2
expect collections.field(counts, "cat") to be 2
```

### `idf(term, documents, options)`

Returns the smoothed inverse document frequency of `term` in a corpus:

```text
log(1 + (N - df + 0.5) / (df + 0.5))
```

`N` is the number of documents and `df` is the number of documents containing
the term. An empty corpus or an empty term returns `0`. Direct count inputs are
limited to `4503599627370495` (`2^52 - 1`) so the result remains finite.

```redblue
set corpus to ["the cat sat", "the dog sat", "the bird flew"]
expect math.abs(B.idf("cat", corpus) - 0.9808292530117263) < 0.000000001 to be yes
expect math.abs(B.idf("zebra", corpus) - 2.0794415416798357) < 0.000000001 to be yes
```

### `idf_from_counts(document_frequency, document_count)`

Applies the same formula directly to counts. `idf(df, n)` also dispatches to
this form when both arguments are numbers.

```redblue
expect math.abs(B.idf_from_counts(1, 3) - 0.9808292530117263) < 0.000000001 to be yes
expect B.idf(0, 0) to be 0
```

### `score_doc(query, document, corpus, options)`

Scores one document against a query using corpus statistics for IDF and the
average document length. The query and document may be text or token lists.
Repeated query terms are counted once.

```redblue
set corpus to ["cat cat dog", "cat dog dog", "bird bird bird"]
expect math.abs(B.score_doc("cat", "cat cat dog", corpus) - 0.6714337560653366) < 0.000000001 to be yes
expect B.score_doc("cat", "bird bird bird", corpus) to be 0
```

Options:

- `k1` (default `1.5`) controls term-frequency saturation.
- `b` (default `0.75`) controls document-length normalization.
- `use_idf` (default `yes`) can be disabled for a pure TF normalization.

```redblue
expect math.abs(B.score_doc("cat", "cat cat dog", corpus, {k1: 0, b: 0}) - 0.4700036292457356) < 0.000000001 to be yes
```

### `rank_corpus(query, corpus, options)`

Scores every document and returns records `{index, score, document}` sorted by
descending score. Ties keep their original corpus order. An empty corpus returns
an empty list. The optional `limit` / `top_k` option truncates the result.

```redblue
set ranked to B.rank_corpus("cat", ["cat cat dog", "cat dog dog", "bird bird bird"])
expect ranked[0].index to be 0
expect ranked[0].score > ranked[1].score to be yes
expect ranked[2].score to be 0

set top to B.rank_corpus("cat", ["cat", "dog"], {limit: 1})
expect length(top) to be 1
```

`score_doc` and `rank_corpus` accept the same `k1`, `b`, `use_idf`, and
tokenization options. Explicit `nothing` values for any option (including
`stopwords`, `limit`, and their aliases) are rejected instead of silently
falling back to defaults. Option aliases are checked in canonical-first order
(`lowercase` before `lower`, `stopwords` before `stop_words` before `stop`,
`limit` before `top_k` before `topk`, `min_length` before `min_len`,
`keep_numbers` before `keep_numeric`, and so on); when conflicting aliases are
present, the first listed name in each list wins after every supplied alias has
been validated as non-`nothing`. For convenience, `tokenise`,
`term_frequencies`, `inverse_document_frequency`, `score_document`,
`bm25_score`, `rank_documents`, and `rank` are aliases.

## Error behavior

The following conditions raise a catchable Redblue runtime error:

- a non-text/non-list query, document, or token
- a corpus that is not a list of documents
- options that are not a record
- a non-numeric or negative `k1`, or `k1` above `1000000`
- `b` outside the range `0` to `1`
- a non-`yes`/`no` `use_idf`, `lowercase`, or `keep_numbers`
- a negative or fractional `min_length` or `limit`
- a boolean or `nothing` value for any option, or a malformed stopword list
- `document_frequency` greater than `document_count`, or negative counts
- `document_frequency` or `document_count` above `4503599627370495`
- input that exceeds the resource limits below

Use `try`/`catch` when input is untrusted.

```redblue
set caught to no
try
    B.score_doc("cat", "cat", "not a corpus")
catch problem
    set caught to yes
end
expect caught to be yes
```

## Robustness and limits

The implementation is hardened against malformed input, numeric overflow, and
resource exhaustion:

- Term frequencies are counted with a keyed deterministic pass and only the
  distinct terms are byte-order sorted under an exact per-comparison budget, so
  a document with many repeated or distinct terms stays near `O(n log n)` and
  benign long tokens do not fail a worst-case-per-element bound.
- All character limits and `min_length` are measured in Unicode characters
  (code points), not UTF-8 bytes, so multibyte scripts and emoji count the same
  as ASCII characters. Raw token length is guarded before trimming and
  case folding, and guarded again after case folding because it can expand a
  token.
- Unicode combining marks (`\pM`) are part of tokens rather than separators, so
  decomposed accents such as `cafe` plus a combining acute stay intact and
  Devanagari syllables are not split at vowel signs. Orphan mark-only runs are
  dropped. Token content is checked per character against letters and numbers;
  format characters such as U+200E cannot be misreported as content by a host
  regex engine that rewrites the search subject. The deterministic
  normalization policy composes the documented Latin base+mark subset and
  stably orders marks by combining class, so equivalent decomposed spellings
  with different mark orders collapse to the same token.
- `term_freq` caps distinct emitted fields at 4096, validates deduplicated
  token field names before building its record, and unconditionally verifies
  every record (key order, exact values, stable re-enumeration, post-API
  re-lookup, and an empty-record prototype-key probe). Direct field names are
  whitelisted to tokenizer-safe letters, numbers, combining marks, digits, and
  ASCII underscore; if any emitted name is unsafe (for example spaces,
  newlines, quotes, punctuation delimiters, controls, bidi/format marks, NUL,
  or reserved exports/builtins/Array-prototype names), the whole record falls
  back to a strictly injective ASCII `x`-hex field-name representation. The
  fallback is input-dependent by design: any unsafe field switches every field
  in that record to escaped names so the returned schema is never a mix of
  direct and escaped spellings.
- Query token caps are enforced before text-query tokenization, stopword
  scanning, and deduplication. Both the document-frequency and term-frequency
  scans are charged against the work-cell and character budgets using
  normalized token lengths, and pre-normalization stopword budgets use the
  conservative expansion bound for ligatures and case folding.
- Normalization work is charged incrementally at 4 host operations per raw
  character with an 8,000,000 operation budget, matching the documented
  2,000,000-character corpus ceiling while rejecting adversarial mark clusters
  and compatibility-folding expansions early. Stopword sorting/deduplication
  and term-frequency sorting charge each actual comparison against the byte
  comparison budget.
- Stopwords are parsed, trimmed, lowercased, validated, and deduplicated once
  per public call. Every present alias (`stopwords`, `stop_words`, `stop`) is
  validated while sharing one cumulative input/normalization budget, and the
  first present canonical alias supplies the stopword set. Membership uses a
  keyed map instead of untrusted record field names, resecanned tokens, or
  per-document re-parsing.
- Corpus raw tokens and characters are budgeted before token filtering and
  regex splitting, so oversized or stopword-only corpora fail fast instead of
  exhausting the VM step budget.
- IDF is computed from the unique query terms, so ranking cost depends on the
  query and corpus token volume rather than the size of the corpus vocabulary.
- The BM25 term-frequency component uses an algebraically equivalent stable
  form that stays finite for very large `k1` values up to the documented cap.
- IDF counts are capped at `4503599627370495` (`2^52 - 1`) and evaluated with
  `log(1 + ratio)` using a short alternating series when `ratio` is tiny, so
  values near the exact-count ceiling stay positive and precise without
  catastrophic cancellation.
- Deterministic output order is preserved: `term_freq` keeps first-appearance
  order and `rank_corpus` orders results by an explicit `(score, index)` key so
  tied scores always keep corpus order. Scores are verified finite and ranking
  progress is checked; returned documents are copied so callers cannot mutate
  the input corpus through ranking results.

To keep every call inside the Redblue VM step budget, the following limits raise
a catchable package error before expensive work starts:

| Limit | Maximum |
| --- | --- |
| characters in one text input or stopword set, shared cumulatively across `stopwords`/`stop_words`/`stop` aliases | 200000 |
| raw characters in one token | 4096 |
| normalized characters in one token (after compatibility/canonical expansion) | 16384 |
| tokens in one document or token list | 20000 |
| distinct fields emitted by `term_freq` | 4096 |
| tokens in a query | 1024 |
| documents in a corpus | 20000 |
| raw tokens in a corpus (before stopword filtering) | 200000 |
| characters in a corpus (before regex splitting) | 2000000 |
| tokens in a corpus (after filtering) | 200000 |
| stopword entries | 10000 |
| unique query terms multiplied by corpus tokens (DF plus TF scan passes) | 4000000 |
| compared characters for query/corpus scans and stopword lookups | 64000000 |
| `document_frequency` or `document_count` | 4503599627370495 |

```redblue
set caught to no
try
    B.tokenize("text", {min_length: -1})
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory. The original `.rb` suite is kept
unchanged; the `.rbl` suites add the canonical nominal contract, Slice 3
hardening, additional Slice 3 edge/spec coverage, contract-edge coverage for
identifier/numeric/keyword-like terms and parser-produced option records,
requeue edge coverage for non-ASCII numerals and empty-corpus validation,
review-fix coverage, deep per-function edge/failure coverage, and bounded
stress coverage.

```sh
rb test tests/ai_bm25_rank_test.rb
rb test tests/ai_bm25_rank_test.rbl
rb test tests/ai_bm25_rank_hardening_test.rbl
rb test tests/ai_bm25_rank_slice3_test.rbl
rb test tests/ai_bm25_rank_slice3_edge_test.rbl
rb test tests/ai_bm25_rank_slice3_extra_test.rbl
rb test tests/ai_bm25_rank_slice3_hardening_extra_test.rbl
rb test tests/ai_bm25_rank_slice3_alias_edge_test.rbl
rb test tests/ai_bm25_rank_slice3_contract_edge_test.rbl
rb test tests/ai_bm25_rank_slice3_requeue_edge_test.rbl
rb test tests/ai_bm25_rank_slice3_per_function_edge_test.rbl
rb test tests/ai_bm25_rank_slice3_function_edge_test.rbl
rb test tests/ai_bm25_rank_slice3_gaps_test.rbl
rb test tests/ai_bm25_rank_slice3_final_hardening_test.rbl
rb test tests/ai_bm25_rank_slice3_new_edge_test.rbl
rb test tests/ai_bm25_rank_slice4_adversarial_test.rbl
rb test tests/ai_bm25_rank_slice3_resume_edge_test.rbl
rb test tests/ai_bm25_rank_slice3_spec_edge_test.rbl
rb test tests/ai_bm25_rank_stress_test.rbl
rb test tests/ai_bm25_rank_slice5_hardening_test.rbl
rb test tests/ai_bm25_rank_slice6_failclosed_test.rbl
rb test tests/ai_bm25_rank_slice7_review_fixes_test.rbl
rb test tests/ai_bm25_rank_slice3_deep_edge_test.rbl
rb test tests/ai_bm25_rank_slice8_resume_edge_test.rbl
rb test tests/ai_bm25_rank_slice9_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice10_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice11_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice12_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice13_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice14_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice15_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice16_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice17_spec_hardening_test.rbl
rb test tests/ai_bm25_rank_slice18_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice19_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice20_final_edge_test.rbl
rb test tests/ai_bm25_rank_slice21_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice22_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice23_resume_edge_test.rbl
rb test tests/ai_bm25_rank_slice24_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice25_resume_edge_test.rbl
rb test tests/ai_bm25_rank_slice26_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice27_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice28_edge_matrix_test.rbl
rb test tests/ai_bm25_rank_slice29_edge_completion_test.rbl
rb test tests/ai_bm25_rank_slice30_review_hardening_test.rbl
rb test tests/ai_bm25_rank_slice31_review_hardening_test.rbl
rb test tests/ai_bm25_rank_module_resolution_test.rbl
rb test tests/ai_bm25_rank_slice32_review_hardening_test.rbl
```

## Attribution

BM25 ranking semantics follow the Okapi BM25 formulation (Robertson and
Zaragoza, 2009) and the implementations in
[rank_bm25](https://github.com/dorianbrown/rank_bm25) (Apache-2.0),
scikit-learn `TfidfVectorizer` (BSD-3-Clause, https://scikit-learn.org), and
Lucene `BM25Similarity` (Apache-2.0, https://lucene.apache.org).

## Normalization policy

Tokenization applies a deterministic normalization pass to queries, documents,
list tokens, and stopwords: surrounding whitespace is trimmed; fullwidth ASCII
forms, U+3000 ideographic space, the Latin ligatures U+FB00-U+FB06, KELVIN SIGN
(U+212A), ANGSTROM SIGN (U+212B), OHM SIGN (U+2126), and MICRO SIGN (U+00B5)
are compatibility-folded; Unicode lowercase is applied when `lowercase` is
enabled using full Unicode case folding (including Greek final sigma `Σ`/`ς` →
`σ` and sharp-s `ẞ`/`ß` → `ss`, plus ligatures and other multi-character case-fold
expansions); and
combining-mark clusters are stably ordered by combining class and canonically
composed using the full Unicode 16.0.0 canonical pair table (for example
`cafe\u0301` becomes `café`, `o\u0302\u0301` becomes `ố`, and `Ḿ` stays `Ḿ`
rather than expanding to `M\u0301`). Standalone combining marks remain filtered
as mark-only tokens, and non-Latin scripts are preserved and composed when
canonically equivalent.
