# ai_tfidf

Pure Redblue TF-IDF vectorizer for deterministic text feature extraction,
search indexing, and lightweight ranking. It builds a sorted, unique vocabulary,
computes smooth inverse document frequency, and emits L2-normalized TF-IDF
vectors. It has no FFI, C/Rust shim, or host dependency.

Concept id: `ai_ai_tfidf`

## Install and import

The canonical module is `src/ai_tfidf.rbl`. `modules/ai_tfidf.rbl` (both at the
repository root and inside the package) is a symlink for import resolution.

```redblue
import ai_tfidf to T

set corpus to ["the cat sat", "the dog sat"]
set fitted to T.fit_transform_tfidf(corpus)
set query to T.transform_tfidf(fitted.model, ["the cat sat"])
```

## API

- `build_vocabulary(corpus, options)` — sorted, unique terms over the corpus.
- `fit_tfidf(corpus, options)` — fitted model with `vocabulary`,
  `idf_values`, an `idf` map, `term_index`, and document counts.
- `transform_tfidf(model, documents, options)` — TF-IDF vectors for new
  documents. Terms absent from the fitted vocabulary are ignored.
- `fit_transform_tfidf(corpus, options)` — returns both the fitted `model` and
  the training `vectors`/`matrix`.
- `inverse_document_frequency(term, documents, options)` — smooth IDF for a term
  in a corpus, or the raw `(document_frequency, document_count)` pair.
  Passing a corpus list with no second argument returns an IDF map.
- `l2_normalize(vector, options)` — unit L2 norm; optionally `{norm: "l1"}`.
- Aliases: `fit`, `transform`, `fit_transform`, `idf`, `normalize`,
  `vocabulary`.

## Behavior

- The smooth IDF is `ln((1 + n) / (1 + df)) + 1`, matching scikit-learn's
  `smooth_idf=True` default. The classic `ln(n / df) + 1` form is available with
  `{smooth_idf: no}`.
- Vocabulary order is lexicographic and stable across runs, independent of hash
  iteration order.
- Empty or punctuation-only documents produce zero vectors, not `NaN`; a zero
  vector is never divided by a zero norm.
- Unseen query terms are ignored by `transform_tfidf`.
- Empty corpora and malformed corpus/document input raise catchable package
  errors.
- Inputs may be text documents or pre-tokenized lists of text tokens.
  Tokenization supports `lowercase`, `min_length`, `keep_numbers`, `stopwords`,
  and `sublinear_tf`.
- Normalization defaults to L2 and can be set to `l1` or `none`.

## Example

```redblue
import ai_tfidf to T

set model to T.fit_tfidf(["the cat sat", "the dog sat"])
expect model.vocabulary to be ["cat", "dog", "sat", "the"]
expect T.transform_tfidf(model, [""])[0] to be [0, 0, 0, 0]
expect T.transform_tfidf(model, ["zebra cat"])[0][0] > 0 to be yes
```
