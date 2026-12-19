# ai_bm25_rank — Slice 3 Hardening Ledger

Package: `packages/ai_bm25_rank` (pkg-ai.inference.bm25-140)
Concept: `ai.inference.bm25_rank`
Scope: edge cases, malformed inputs, spec compliance, and bounded stress
coverage. The existing public API, manifests, README contract, and all 92
original tests in `tests/ai_bm25_rank_test.rb` are preserved unchanged. New
test files use the canonical `.rbl` extension; the existing `.rb` source and
test remain supported and untouched.

## Changes

Source (`src/ai_bm25_rank.rb`, already mirrored through
`packages/ai_bm25_rank/modules/ai_bm25_rank.rb` and the repository-root
`modules/ai_bm25_rank.rb` symlinks):

- Extended the token split pattern from `[^\pL\pN]+` to `[^\pL\pN\pM]+` so
  Unicode combining marks stay attached to their base letters. Previously a
  decomposed `café` token became `cafe` (the accent mark was treated as a
  separator) and Indic words such as `हिन्दी` were split at vowel signs.
- Added `MARK_ONLY_PATTERN` (`\A\pM+\z`) and skip tokens that consist only of
  combining marks. This keeps orphan variation/combining marks from becoming
  lexical terms while preserving marks that are attached to letters or numbers.
- No public function names, signatures, record shapes, scoring formulas,
  documented limits, or finite-input results were changed. All 92 original
  assertions still pass.

## Tests

Existing `tests/ai_bm25_rank_test.rb` (92 tests) is untouched and passes.

New canonical `tests/ai_bm25_rank_test.rbl` (13 tests):

- Nominal tokenization, options, term frequencies, IDF, document scoring,
  ranking, aliases, empty/filtered inputs, explicit `nothing` fallbacks,
  non-mutation, determinism, and catchable malformed-input errors.

New `tests/ai_bm25_rank_hardening_test.rbl` (21 tests):

- Composed versus decomposed Unicode, Indic combining marks, mark-only tokens,
  emoji separators, and mark-aware stopword matching.
- Foreign scalar and member types for tokenizers, query/document/corpus values,
  option containers, boolean options, numeric options, and stopword containers.
- Full option-alias agreement (`lower`, `min_len`, `keep_numeric`, `stop_words`,
  `stop`, `b_param`, `idf`, `top_k`, `topk`).
- `k1`/`b` boundaries and out-of-range rejection, alias precedence for limits,
  IDF count ranges and the `2^53` cap, multi-token IDF terms, non-mutation on
  failure, recovery after failures, the 1024-query-token boundary, and the
  4096-code-point token cap with combining marks.
- Cross-check that every `rank_corpus` score equals the matching `score_doc`
  result across four corpora, six queries, and seven option sets.

New `tests/ai_bm25_rank_stress_test.rbl` (3 tests):

- A call at exactly 1,000,000 documented work cells, repeated for determinism.
- A 5000-token term stream with 100 distinct terms and exact counts/order.
- One thousand mixed-score documents with stable ties, monotonic scores, and a
  truncated top-three ranking.

New `tests/ai_bm25_rank_slice3_test.rbl` (12 tests):

- Mixed text and token-list corpora, whitespace/empty query and document
  tokens, `min_length: 0`, `keep_numbers` filtering in lists and text,
  stopwords applied after case normalization, numeric/list IDF mismatches,
  over-large limits, alias optioned behavior, invalid query tokens without
  corpus mutation, malformed option values across entry points, and Unicode
  casefolding/punctuation stability.

New `tests/ai_bm25_rank_slice3_edge_test.rbl` (19 tests):

- BM25 formula cross-check, monotonic IDF and term-frequency behavior,
  document-frequency semantics, text/list terms filtered to one token,
  whole-number float counts, `min_length` above every token, the numeric limit
  ceiling, empty-document corpora, stopword-only documents, unknown options,
  canonical option precedence, reserved-looking stopwords, empty-query
  validation, the 20000-token and cumulative-character boundaries, and
  duplicate-document ties.

New `tests/ai_bm25_rank_slice3_extra_test.rbl` (5 tests):

- Whole-number float options (`min_length`, `limit`, `k1`, counts), NUL/CR/VT
  control-character separators, duplicate query terms counted once during
  ranking, whitespace-only IDF terms with corpus validation, and canonical
  `stopwords` precedence over its `stop_words` alias.

New `tests/ai_bm25_rank_slice3_hardening_extra_test.rbl` (12 tests):

- `b` boundaries `0`/`1`, `k1` zero saturation, `limit` zero, comma-separated
  stopword strings, malformed stopword containers, negative float limits,
  non-record options for `idf`, empty token-list documents with stable
  zero-score ordering, option validation precedence over corpus scanning,
  multi-token list IDF rejection, deterministic repeated tokenization, and
  preservation of original corpus document objects in ranking output.

New `tests/ai_bm25_rank_slice3_alias_edge_test.rbl` (7 tests):

- Canonical option precedence when the canonical value is `0` or `no`
  (`limit`, `lowercase`, `keep_numbers`, `use_idf`, `b`), `nothing` fallback
  to aliases (`lower`, `keep_numeric`, `top_k`, `idf`, `b_param`), empty-query
  ranking with stable ties and limits, fully filtered frequency records, IDF
  text/list agreement under filtering, duplicate-query score invariance, and
  canonical `stopwords` precedence over `stop_words`/`stop`.

New `tests/ai_bm25_rank_slice3_contract_edge_test.rbl` (8 tests):

- Identifier punctuation (`_`, `-`, `.`) splitting text but being preserved
  verbatim in pre-tokenized lists, numeric-only terms (`1`, `2`, `01`) as
  frequency-record fields, keyword-like terms (`if`, `to`, `keys`, `index`,
  `class`, ...) as record fields without collisions, and numeric stopwords.
- Unicode whitespace classes (NBSP, narrow NBSP, ideographic space, tab,
  newline, CR) as separators.
- Option records produced by `toml.parse` behaving like record literals,
  including boolean normalization and unknown-key tolerance.
- Numeric-looking text (`"42"`) staying textual for `idf`/`score_doc` instead
  of dispatching to count-based IDF, plus count-IDF validation for numeric
  auto-detection and numeric/keyword stopword alias precedence.

## Verification

- `rb test` per file: original 92/92, canonical 13/13, hardening 21/21,
  slice3 12/12, slice3 edge 19/19, slice3 extra 5/5, slice3 hardening extra
  12/12, slice3 alias edge 7/7, slice3 contract edge 8/8, stress 3/3 — all
  passing (192 tests across 10 files).
- `bash ops-core/verify.sh ai_bm25_rank` (run from the target repo with
  `ops-core` available on the orchestrator path): exit 0 across all 10 test
  files.
- `rb lint` passes for the source and all test files.

Re-verified during the auto-remediation pass on 2026-12-10: the delta gate
reported `[PASS] Package 'ai_bm25_rank' passed delta verification (10 test
file(s))` with exit code 0. No remaining blocker required a `[BLOCKED_BY_CORE]`
entry.

## Resume pass (requeued pkg-ai.inference.bm25-140)

Existing source and all earlier tests were preserved. The README test list
contained leftover merge-conflict markers (`<<<<<<< ours` / `=======` /
`>>>>>>> theirs`); these were resolved by keeping both the requeue and function
edge suites and listing all current test files.

New `tests/ai_bm25_rank_slice3_resume_edge_test.rbl` (8 tests) adds uncovered
edges across every public function and alias:

- `tokenize`/`tokenise`: stopword entry boundary (10000 accepted, 10001
  rejected), stopword token-length boundary (4096 accepted, 4097 rejected).
- `term_freq`/`term_frequencies`: atomic Unicode, hyphenated, and numeric list
  tokens are addressable fields and compose with stopword filtering.
- `idf`/`inverse_document_frequency`: corpus document boundary (20000 accepted,
  20001 rejected) and absent-term IDF over a large empty-document corpus.
- `idf_from_counts`/`idf` count dispatch: document frequency above document
  count at the `2^53` ceiling is rejected while nearby valid counts stay
  finite.
- `score_doc`/`score_document`/`bm25_score`: `b: 1` over an all-empty corpus
  (average length 0) stays finite and deterministic; `rank_corpus` over the
  same corpus keeps stable zero ordering.
- `rank_corpus`/`rank_documents`: raw corpus token budget boundary (200000
  accepted, 220000 rejected).
- `rank`: cumulative corpus character budget boundary (2000000 accepted,
  2000001 rejected).
- `rank_corpus`/`rank`/`rank_documents`: document cap acceptance at 20000 and
  rejection at 20001.

All 8 new tests pass against the existing source; no source defect required a
change in this pass. Final delta verification (`ops-core/verify.sh
ai_bm25_rank`) exits 0 across all test files. No `[BLOCKED_BY_CORE]` condition.

## Known limitation

The package does not normalize Unicode (NFC/NFD). Composed and decomposed
spellings of the same word remain distinct terms, although combining marks are
now preserved instead of discarded. No `[BLOCKED_BY_CORE]` condition was hit;
`\pM` regex support and all required runtime primitives are available in
Redblue v0.16.1.

## Deep-edge resumed pass

Preserved all existing source and tests; added
`tests/ai_bm25_rank_slice3_deep_edge_test.rbl` (6 tests) covering previously
uncovered edges for every public function and alias:

- `tokenize`/`tokenise`: lowercase expansion before `min_length`, Unicode
  stopword matching after lowercase.
- `term_freq`/`term_frequencies`: token-list cap enforced before stopword
  filtering (20000 accepted as empty record, 20001 rejected).
- `idf_from_counts`: negative-zero counts accepted, fractional counts rejected,
  ceiling counts finite.
- `idf`/`inverse_document_frequency`: numeric dispatch still validates
  options; filtered-single-token terms still validate corpus members.
- `score_doc`/`score_document`/`bm25_score`: negative-zero `k1`/`b` accepted
  and alias-consistent; mark-only query/document returns zero.
- `rank_corpus`/`rank_documents`/`rank`: over-cap corpus documents rejected
  even with zero limit; zero limit returns empty list.

README test list refreshed to include the slice7 and deep-edge suites.

Source hardening in this pass:
- Replaced per-token sorted-entry scans in scoring with bounded direct
  term-frequency counting (preserves the work-cell guard and ranking).
- Added ASCII fast paths before Unicode `\pM`/`\pN` regex checks to avoid
  pathological per-token regex-property costs.
- Avoided quadratic persistent-map stopword construction by using native
  membership over the sorted stopword list.
- Pre-validated list-document raw token budgets and fast-pathed empty string
  documents; inlined corpus list token filtering.
Full `ops-core/verify.sh ai_bm25_rank` passes all 23 test files (rc 0).
