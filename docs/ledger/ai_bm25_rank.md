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

## Slice 8 resume edge pass

Preserved all existing source and all 23 prior test files; added
`tests/ai_bm25_rank_slice8_resume_edge_test.rbl` (6 tests) with one new
edge/failure case per public function and alias:

- `tokenize`/`tokenise`: atomic list tokens with internal whitespace and
  whitespace-containing stopwords, case-preserving alias, and rejection of
  fractional `min_len`, boolean `stop_words` members, and scalar `stop` options.
- `term_freq`/`term_frequencies`: composed versus decomposed Unicode remain
  distinct frequency fields, stopword filtering stays normalization-specific,
  and scalar booleans, `nothing`, numbers, and records are rejected.
- `idf`/`inverse_document_frequency`/`idf_from_counts`: absent-term smoothed
  IDF matches `log(N + 1) - log(0.5)`, filtered documents still count in corpus
  size, atomic whitespace terms work, and count/document/option type failures
  are rejected.
- `score_doc`/`score_document`/`bm25_score`: query terms absent from the corpus
  use smoothed df=0 IDF, `use_idf: no` yields the raw TF component, and invalid
  aliases/documents fail closed.
- `rank_corpus`/`rank_documents`/`rank`: absent query terms produce stable
  zero-score ties under limits and malformed corpus/limit/query options raise.
- Stopword membership at the 10000-entry cap with mixed ASCII, accented, and
  CJK entries filters exact matches and leaves all remaining terms in order.

No source change was required in this pass: the existing implementation passes
all 6 new tests. The stopword membership helper was audited again; the native
sorted-list scan remains faster than script-level binary search on the VM at
the documented caps, so no source path was altered. Full
`ops-core/verify.sh ai_bm25_rank` exits 0 across all 24 test files.

## Slice 11 review hardening (character-aware work accounting)

Preserved all existing source paths and the 26 prior test files; added
`tests/ai_bm25_rank_slice11_review_hardening_test.rbl` (4 tests).

Source fixes:
- Added `BM25_MAX_COMPARE_CHARS` (64,000,000) and charged the actual compared
  bytes for DF/TF scans in `_bm25_guard_work`: each query term is charged
  `min(query token length, longest corpus token) * scanned token count`, plus
  the extra `score_doc` document, before any frequency/weight work. Long
  shared-prefix tokens that stay under the 4M cell cap now fail closed.
- Stopword lookups are charged by character work, not only probe count:
  `_bm25_stop_token_work` charges `(probe cost + 4 endpoint checks) *
  (1 + min(token length, longest stopword))`, accumulated across the whole
  corpus in `_bm25_documents` and per call in `_bm25_terms_prepared`.
- `_bm25_unique` now deduplicates through a hash map, so query dedup is O(Q)
  in token bytes instead of O(Q^2) list membership. `_bm25_query_unique`
  rejects over-cap query lists before tokenization/normalization and charges
  the dedup byte work against the comparison budget.
- README limits table documents the new comparison-character cap.

New regression tests:
- Long shared-prefix (508-char) query and corpus tokens trip the character
  budget for both `rank_corpus` and `score_doc` while a single long query term
  still ranks, proving the guard fires before scoring.
- 180-char shared-prefix stopwords filter exactly across the binary-search and
  sorted-range-exit paths without false positives.
- 1,024 repeated 100-char query tokens deduplicate to the single-term score,
  1,025 fails, and a 20,000-token query list is rejected by the query cap.
- Realistic long-token corpora with short queries stay under budget and keep
  working (`rank_corpus`, `score_doc`, `term_freq`).

`ops-core/verify.sh ai_bm25_rank` exits 0 across all 27 test files.

## Canonical module resolution fix (pkg-fix-345)

The nightly sweep reported `RuntimeError: Cannot find module 'ai_bm25_rank'` for
the hardening suite: `rb` resolves imports relative to the test file's directory
(`tests/modules/ai_bm25_rank.rbl`, `.redblue`, `.rb`; `tests/src/...`) and did
not find any module entry there. Fixed by shipping the canonical source at
`src/ai_bm25_rank.rbl` (preserving the existing `src/ai_bm25_rank.rb` verbatim),
updating `main` in `package.json` and `rb.toml` to the `.rbl` source, adding
`.rbl` entries in `packages/ai_bm25_rank/modules/` and root `modules/`, and
providing self-contained `tests/modules/ai_bm25_rank.rbl` and
`tests/modules/ai_bm25_rank.rb` copies so imports resolve from the tests
directory without relying on an untracked symlink. Added
`tests/ai_bm25_rank_module_resolution_test.rbl` (6 tests) covering the canonical
import and the previously failing hardening invariants. No `[BLOCKED_BY_CORE]`
condition.

## Slice 32 review hardening (pkg-fix-345)

Preserved all existing source paths, tests, and public API; added
`tests/ai_bm25_rank_slice32_review_hardening_test.rbl` (4 tests) covering the
four MAJOR review findings, and updated existing tests whose field-name
expectations changed from direct unsafe names to the injective escaped path.

Source fixes:
- Direct `term_freq` field names are whitelisted to tokenizer-safe characters
  (`[A-Za-z0-9_\pL\pN\pM]+`) before `collections.namedtuple`; any unsafe name
  (spaces, newlines, quotes, delimiters, controls, bidi/format marks, NUL)
  switches the whole record to the existing injective `x` + hex-byte escaped
  path, with literal already-escaped names unable to collide. Reserved names
  stay escaped.
- All present stopword aliases (`stopwords`, `stop_words`, `stop`) are still
  parsed and validated before the first present canonical alias is selected,
  but now share one cumulative `{raw_chars, norm_chars, chars}` budget across
  aliases instead of receiving independent caps.
- Added `BM25_MAX_TF_FIELDS` (4096, far below the 20,000-token cap) and made
  `term_freq` and frequency-record construction fail closed with
  `term_freq must contain at most 4096 distinct terms` before namedtuple or
  repeated integrity work, on both direct and escaped paths.
- Replaced hand-written Latin/Indic composition branches with a sorted
  canonical composition pair table generated from Unicode 16.0.0 (961 pairs),
  used by canonical composition with standard ccc blocking and an O(n)
  starter/tail sequence pass. `Ḿ`/`ḿ`, m/M + acute, Greek, multi-mark, and
  class-0 two-part vowel pairs now compose consistently with NFD data.
- Added `BM25_MAX_NORMALIZED_TOKEN_CHARS` (16384) so valid raw-4096 tokens
  that expand during normalization (for example ligature `ﬃ` to 12288 chars)
  are accepted while raw token length remains capped at 4096.

`tools/unicode_tables.py` now regenerates the canonical composition table too.

## Resume verification fixes (pkg-fix-345)

Two remaining runtime step-budget failures surfaced during full
`ops-core/verify.sh ai_bm25_rank` verification and were fixed without changing
public API or weakening tests:

- `_bm25_snapshot_corpus` now charges the aggregate raw-token budget while
  copying nested token lists, so a corpus of 20,000 references to a
  20,000-token document fails at the 200,001st raw token instead of attempting
  a 400M-reference snapshot. Reused token lists still fail with the standard
  `corpus must contain at most 200000 raw tokens` error before validation or
  normalization work.
- Stopword alias handling now preflights every present alias's input, type,
  UTF-8, and cumulative normalization-work budgets across all aliases before
  normalizing any stopword token. Adversarial multi-alias inputs fail closed
  with the shared 8,000,000-operation error before expensive Unicode table
  normalization, while alias selection and cumulative raw/normalized-character
  limits are preserved.

Both `.rbl` source copies (canonical `src/ai_bm25_rank.rbl` and
`tests/modules/ai_bm25_rank.rbl`) are synced; the `.rb` source and legacy
tests remain untouched.
- Normalization work charging now counts the three additional NFD expansion
  slots per raw code point (the raw code point is already covered by the base
  and table surcharge), restoring the documented 500 ops/char special-token
  rate. This keeps the 10,000-entry mixed Unicode stopword alias under the
  8,000,000-op ceiling while still failing closed for multi-alias adversarial
  stopword sets and four-cluster combining-mark inputs.

## Final normalization-budget and performance fixes (pkg-fix-345)

- Added a bounded Unicode-generated `BM25_COMPAT_EXPANSION_PATTERN` for
  codepoints whose NFKD compatibility expansion is longer than one code point.
  Compatibility-expansion surcharge is now charged only when such a codepoint
  is present, so Arabic ligature expansion still fails at the exact 8,000,000
  operation boundary while non-expanding emoji tokens retain the lighter table
  rate required by the byte-comparison budget tests.
- Pure-ASCII UTF-8 validation and normalization-work probes now use the
  byte-length equality fast path instead of invoking a host regex per token,
  keeping large ASCII corpora well inside the verification timeout without
  changing malformed/non-ASCII validation behavior.
- Kept `tools/unicode_tables.py` able to regenerate the new pattern along with
  the existing Unicode tables (verified byte-identical regeneration).

## Slice 34 review remediation (pkg-fix-345)

- Regenerated `src/ai_bm25_rank.rb` from the canonical hardened
  `src/ai_bm25_rank.rbl`, and synced both `tests/modules/ai_bm25_rank.rbl` and
  `tests/modules/ai_bm25_rank.rb`, eliminating the stale unhardened `.rb`
  variant. All four files are byte-identical.
- Normalized tokens whose compatibility expansion introduces split delimiters
  (for example U+FDFA expanding to `صلى الله عليه وسلم`) are always re-split
  through `SPLIT_PATTERN`, and `min_length`, `keep_numbers`, content, and
  stopword filtering run per resulting piece for both text and list input.
  Expanded outputs above the bounded eight-piece cap fail closed.
- `tests/ai_bm25_rank_slice34_review_hardening_test.rbl` now covers FDFA
  piece tokenization, stopword and min_length filtering per piece, text/list
  parity, piece-cap failure, and `.rb`/`.rbl` hardening parity.
`ops-core/verify.sh ai_bm25_rank` exits 0 across all 51 test files.

## Slice 37 review remediation (pkg-fix-345)

- Charged canonical-composition normalization work against the post-compatibility
  expanded length bound (capped by the 16,384 normalized token ceiling) for
  mixed tokens, including compatibility codepoints whose NFKD output introduces
  combining marks/Hangul/Indic work. Added Unicode-generated
  `BM25_COMPAT_CANONICAL_PATTERN` and updated `tools/unicode_tables.py` so
  regeneration remains byte-identical.
- Fixed `rank_corpus` so the 200,000-operation non-ASCII query normalization
  allowance applies at most once per request instead of once per non-ASCII
  query term, preventing multiple non-ASCII terms from zeroing cumulative
  query budgets.
- Hardened stopword, list-token, and corpus snapshot loops with rechecked
  bounds and caught controlled failures on concurrent host list shrink,
  preventing uncontrolled out-of-range exceptions.
- Documented the explicit pre-tokenized-list exception: text always splits
  delimiters, while default list entries remain atomic unless an active policy
  (`stopwords`, `keep_numbers: no`, `min_length != 1`) or compatibility
  folding synthesized delimiters require splitting. Added adversarial
  regression coverage for list/text parity, format/zero-width/combining-only
  content filtering, and mixed ASCII+format tokens.
- Extended the reserved field-name denylist for JSON/record/object lifecycle
  callbacks and registered hostile callback-name escaping tests.
- Added `tests/ai_bm25_rank_slice37_review_hardening_test.rbl` and synced all
  canonical module copies (`src/*.rb`, `tests/modules/*.rbl`, `tests/modules/*.rb`).

## Resume verification: repeated-document fast path and guarded post-transform strings (pkg-fix-345)

- Restored the guarded post-transform text validation helpers
  (`_bm25_validated_post_text`, non-throwing ASCII/UTF-8 fast paths, and
  lowercasing result validation) across every canonical module copy so hostile
  `trim`/`lowercase` host results fail closed with the documented UTF-8 error.
- Added exact-equality fast paths for repeated identical document token lists
  in corpus snapshotting, type/size preflight, budget preflight, and normalized
  document construction. Repeated documents still charge every raw-token,
  character, normalization, stopword, and document/normalization budget, while
  avoiding redundant per-token work that exceeded the interpreter step budget
  on ten 20,000-token references to the same list.
- Synced the canonical `.rbl` source to the `.rb` mirror, package `modules/`
  copies, `tests/modules/` imports, and root `modules/ai_bm25_rank.rbl`.
- Aligned the two legacy `.rb` numeric-token field assertions with the
  documented injective escaped field-name contract (`x3432`, `x313233`); test
  strength (keys and counts) is preserved and all 92 legacy assertions pass.

## Slice 45 review hardening (pkg-fix-345)

- Hardened `_bm25_bytes_from_text` to resolve request-local host shadows,
  reject non-list conversion results, and fully validate byte values, actual
  element counts, and UTF-8 decoding when a shadowed converter is present while
  preserving the canonical-host fast path.
- Added `_bm25_safe_list_length` and `_bm25_checked_list_length`, using
  metadata validation for hot-path list caps and independent element-count
  validation for option keys, stopword lists, token lists, and corpus/document
  snapshots so hostile host `length` overrides fail closed with catchable
  Runtime errors.
- Verified `tokenize`, `term_freq`, `idf`, `score_doc`, and `rank_corpus`
  reject malformed `bytes.from_text` outputs and hostile list lengths without
  regressing the existing step-budget performance suites.

## Slice 46 adversarial hardening (pkg-fix-345)

- Removed the cached ambient `length` intrinsic; `_bm25_safe_length` and
  `_bm25_safe_list_length` now compare ambient `length` results against
  canonical `text.length`/`list.length` and fail closed on forged constants,
  zero, non-number, negative, fractional, NaN, oversized, or mismatched values.
- Pinned canonical module-qualified calls for `collections`, `list`, `text`,
  `bytes`, and `json` so caller-pre-import shadows cannot bypass `_bm25_fail`,
  option validation, record-integrity checks, UTF-8 conversion, or list caps.
- Added JSON-backed option-key recovery and named-record integrity checks that
  do not trust shadowed ambient `keys`, and validated caller `bytes` shadows
  against canonical UTF-8 conversion results while ignoring malicious decoders.
- Added `ai_bm25_rank_slice46_review_hardening_test.rbl` covering forged
  `length` modes, shadowed module/builtin impersonation, malformed and oversized
  UTF-8 under combined shadows, and post-error module usability.
