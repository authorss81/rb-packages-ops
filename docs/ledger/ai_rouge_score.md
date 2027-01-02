# ai_rouge_score — Slice 2 Hardening Ledger

Package: `packages/ai_rouge_score` (pkg-ai-232)
Concept: `ai_ai_rouge_score`

Scope: read the existing pure-Redblue ROUGE implementation and tests, preserve
every working public API and test, then extend edge-case handling, malformed
input rejection, specification coverage, and bounded stress. No C/Rust FFI,
shim, placeholder, or TODO was added.

## Repository state found

The package already shipped a working Slice 1 implementation and an initial
hardening suite:

- `src/ai_rouge_score.rb` with `tokenize`, `lcs_length`, `rouge_n`, `rouge_l`,
  `score`, `rouge`, `rouge_n_score`, and `rouge_l_score`
- `tests/ai_rouge_score_test.rb` (32 tests)
- `tests/ai_rouge_score_hardening_test.rb` (20 tests)
- `modules/ai_rouge_score.rb` import symlink
- matching `package.json` and `rb.toml` metadata with ROUGE attribution

All 52 pre-existing tests passed before this slice. They remain unchanged and
still pass.

## Source hardening

- The n-gram work guard now charges nothing when either side cannot produce an
  n-gram for the requested order. Such a pair has no possible overlap, so the
  scorer returns a zero record with the correct per-side window counts without
  constructing keys or consuming comparison budget. A short or empty side with
  a high-but-legal `n` therefore returns `0` instead of failing for work it
  never performs. When both sides can produce windows, the conservative
  `tokens * order` charge is retained, so the documented two-sided work-limit
  rejections are unchanged.
- The candidate-side n-gram key estimate is only computed and charged for
  references that can also produce that order, avoiding unnecessary key walks
  and key-budget failures for one-sided high orders.
- `_ars_is_finite` now rejects NaN and infinity for `n` and `beta` before any
  modulo, comparison, multiplication, or division, so non-finite numeric
  extremes fail through the controlled error path instead of leaking a NaN
  score.
- `multi_reference` and all of its aliases are now validated even when the
  reference argument is a single text string. Previously a malformed multi
  flag was silently ignored on that path because the text fast path returned
  before option parsing.
- `src/ai_rouge_score.rbl` is added as the canonical source, byte-identical to
  `src/ai_rouge_score.rb`, which remains as the legacy main entry point.
  `modules/ai_rouge_score.rbl` is added alongside the existing `.rb` symlink.

No successful call changes its result for in-limit inputs. The behavior changes
are limited to malformed multi-reference flags and to high orders that cannot
produce n-grams on either side.

## Tests added

`tests/ai_rouge_score_slice2_edge_test.rbl` (10 tests):

- orders above either token count returning zero, including asymmetric token
  lengths and the full `score` path
- maximum order `250000` accepted and `250001` rejected with a controlled error
- integral floating-point orders matching integer orders and fractional or zero
  orders rejected
- beta zero using precision, beta `1000000` accepted, and over-limit or text
  betas rejected
- malformed multi-reference flags rejected for text references, including
  aliases, while valid yes/no values still work
- unknown option keys ignored, empty option records using defaults, and empty
  candidates with non-empty references staying finite
- exactly `64` references accepted and `65` rejected
- non-finite `n` and `beta` values (NaN and infinity) rejected through the
  package error path while later calls still succeed
- impossible high-order windows with an empty or shorter side returning zero
  without key construction or work-budget rejection, including the full
  `score` path

`tests/ai_rouge_score_slice2_malformed_test.rbl` (7 tests):

- candidate value matrix (missing, booleans, numbers, records, empty list)
- non-text token entries in candidates and references
- malformed reference shapes, mixed text/token-list references, and deeply
  nested token lists
- non-record options across `rouge_n`, `rouge_l`, `score`, and `lcs_length`,
  with the numeric `rouge_l` beta overload preserved
- 80 alias/value combinations across lowercase, detail, multi-reference,
  order, and beta aliases, with every alias required to reject the same
  malformed value
- wrong nested value types inside option records
- 50 alternating failure/success calls proving the module stays usable

`tests/ai_rouge_score_slice2_stress_test.rbl` (6 tests):

- clipped unigram and bigram counts on 1,000-token candidates against
  500-token references
- exact high-order matching at the candidate length and zero above it
- exact n-gram work-budget boundary at 500 x 500 tokens with order 250, and
  fast rejection of the next token
- accepted 400 x 400 LCS work and fast rejection of 501 x 501 LCS work
- exact aggregation across the maximum 64 references through both `rouge_l`
  and `score`
- token-count and token-length boundaries at `1024`/`1025` tokens and
  `4096`/`4097` characters, plus Unicode whitespace tokenization

## Additional contract hardening pass

- Added `_ars_guard_reference_batch` to preflight multi-reference members before
  per-reference tokenization. It validates text/list shapes, per-reference token
  and character limits, and aggregate reference character/token budgets using
  the same package-controlled error messages as `_ars_tokens`. Malformed nested
  members therefore fail before any scoring work, and the guard never rejects an
  input that the existing per-reference limits would have accepted.
- Added `tests/ai_rouge_score_slice2_contract_test.rbl` (14 tests) covering:
  - all public aliases (`rouge`, `rouge_n_score`, `rouge_l_score`) including
    options, detail records, and shared error paths
  - boolean, numeric-string, list, record, NaN, infinity, out-of-range, and
    wrong-type values for every option alias
  - the numeric `rouge_l` beta overload at `-0.0`, `0.0`, `1e-300`, `2`, and
    `1000000`, plus non-finite and non-numeric rejection
  - canonical option precedence, `nothing` alias skipping, and unknown keys
  - Unicode line/paragraph separators, control characters, NUL, and ngram key
    isolation for colon and control-character delimiters
  - forced multi-reference empty members at 2, 64, and 65 references through
    both `rouge_l` and `rouge_n`
  - deterministic automatic reference detection for token lists and spaced or
    tabbed text references, plus forced single-token-list behavior
  - preflight rejection of 1,025-token nested members and 65 references
  - detail `p`/`r`/`f` aliases for per-call, max, mean, and nested score records
  - exact `score` max/mean/top-level aggregates with an empty reference member
  - 20 rounds of mixed failures across all entry points followed by successful
    recovery, and malformed candidates/references for every exported function

## Verification

- `rb test` passes for all seven test files (96 tests).
- `ops-core/verify.sh ai_rouge_score target-repo` (run from the ops root):
  exit 0, 7 test files, 96 tests passing — every pre-existing test preserved
  plus the Slice 2 edge, malformed, stress, extra, and contract additions.
- `src/ai_rouge_score.rb` and `src/ai_rouge_score.rbl` remain byte-identical.
- No core compiler or stdlib blocker was hit; no `[BLOCKED_BY_CORE]` entry is
  needed.

# ai_rouge_score — Slice 3 Hardening Ledger

Package: `packages/ai_rouge_score` (pkg-ai-271)
Concept: `ai_ai_rouge_score`

Scope: preserve every Slice 1 and Slice 2 public API and test, then extend
edge-case handling, malformed-input rejection, specification coverage, and
bounded stress. No C/Rust FFI, shim, placeholder, or TODO was added.

## Source hardening

- Multi-reference preflight now checks each token-list entry against the
  documented 4096-character token limit before any scoring work. A list of
  references containing one oversized token fails through the package error
  path with the same message as per-reference tokenization, without first
  tokenizing earlier members or constructing n-gram keys.
- High-volume result construction now uses in-place `append` instead of
  copy-on-`push` for tokenization, reference normalization, n-gram parts and
  keys, LCS rows, detail/per-reference collections, and `score` reports. This
  keeps list growth linear for the maximum accepted inputs and does not change
  any result.
- `src/ai_rouge_score.rbl` remains the canonical source and
  `src/ai_rouge_score.rb` remains byte-identical for legacy import resolution.
- No successful in-limit call changes its result. The only behavioral change is
  earlier fail-fast rejection of an oversized token inside a multi-reference
  call; the same input previously raised the same error after partial
  tokenization.

## Tests added

`tests/ai_rouge_score_test.rbl` (5 tests) is the canonical `.rbl` smoke suite
covering tokenization, nominal ROUGE-N/ROUGE-L, multi-reference reports, empty
inputs, malformed inputs, and recovery after failures.

`tests/ai_rouge_score_slice3_edge_test.rbl` (8 tests):

- empty, whitespace-only, and punctuation-only candidates/references across all
  entry points
- integral floating-point orders and asymmetric high-order windows
- automatic versus forced reference-form detection, including empty members
- Unicode trimming in token lists, internal token whitespace preservation, and
  zero-width characters
- detail alias/default agreement and beta boundaries from `-0.0` to `1000000`

`tests/ai_rouge_score_slice3_malformed_test.rbl` (9 tests):

- candidate and reference shape matrices, deep nesting, mixing, and non-text
  tokens
- positional and record `n` matrices, beta matrices, and every boolean option
  alias with six malformed value shapes
- non-record options across all eight exported entry points
- non-finite numeric overload handling through `try`/`catch`
- oversized tokens inside multi-reference lists failing before scoring
- 100 rounds of mixed failures followed by successful recovery

`tests/ai_rouge_score_slice3_spec_test.rbl` (8 tests):

- independently tallied unigram, bigram, and trigram ROUGE-N
- clipped repeated n-grams at orders one through four
- exact ROUGE-L precision, recall, F-measure, and beta `0`, `0.5`, and `2`
- component-wise max and arithmetic-mean multi-reference aggregation
- `score` report structure, nested aliases, and top-level ROUGE-L semantics
- text/token-list equivalence, option precedence, `nothing` fallbacks, and the
  difference between an empty reference list and an empty reference text

`tests/ai_rouge_score_slice3_stress_test.rbl` (7 tests):

- 1024 distinct tokens at orders `1`, `2`, and the accepted work boundary
  `122`, with `123` rejected and out-of-range orders returning zero
- 1024-token repeated streams clipped at unigram, bigram, and high-order counts
- exactly 64 references with mixed empty members through `rouge_n`, `rouge_l`,
  and `score`, followed by 65-reference rejection
- exact LCS and n-gram work boundaries at `500 x 500` cells
- delimiter-heavy tokens matching exactly at order `128` and failing on one
  altered token
- repeated successful scoring calls remaining stable

`tests/ai_rouge_score_slice3_property_test.rbl` (8 tests):

- reference-order invariance for max and mean aggregates
- duplicate references preserving max while scaling the mean arithmetically
- identical inputs scoring one through their length
- per-reference records agreeing with standalone calls
- component bounds and max-dominates-mean invariants
- empty members lowering the mean but never the max
- trimmed text/token equivalence and deterministic repeated scoring

`tests/ai_rouge_score_slice3_hardening_test.rbl` (6 tests) adds a final
cross-entry-point pass:

- positional, record, and `nothing`-fallback order selection for `rouge_n`,
  `rouge_l`, and `score`, including beta alias precedence
- full documented flag validation on `lcs_length` and `score`, with a valid
  combined-option call still succeeding
- detail top-level values following the best-F reference while `max` retains
  component-wise precision and recall maxima
- 64 empty forced multi-references staying finite through `rouge_n`, `rouge_l`,
  and `score`, followed by deterministic 65-reference rejection
- Unicode lowercase expansion (`İ` to `i` plus U+0307), unchanged `ß` and final
  `ς`, and oversized expanded tokens failing through the package error path
- expanded-character total budgets enforced during tokenization and reference
  scoring, with the module still usable afterward

## Verification

- `rb test` passes for all 14 test files: 147 tests, including every preserved
  Slice 1 and Slice 2 test.
- `rb lint` passes for both source files and every new `.rbl` test file.
- `src/ai_rouge_score.rb` and `src/ai_rouge_score.rbl` remain byte-identical.
- No core compiler or stdlib blocker was hit; no `[BLOCKED_BY_CORE]` entry is
  needed.

## Slice 3 second hardening pass

- `tokenize` now validates every documented option alias (`n`/`ngram`/`order`,
  `beta`/`b`, `detail`/`details`/`full`/`verbose`, and
  `multi_reference`/`multi_ref`/`multiple`/`multi`) even though only
  `lowercase` affects its output. Malformed irrelevant flags are rejected
  consistently at every record-option entry point instead of being ignored;
  valid values and unknown keys behave exactly as before.
- Added `tests/ai_rouge_score_slice3_extra_test.rbl` (4 tests) covering
  tokenize flag validation and unknown-key tolerance, length-prefix n-gram key
  collisions, the exact 65,536-character token-list budget with one-over
  rejection and recovery, and preflight rejection of an oversized final member
  inside a maximum 64-reference batch.

## Verification (second pass)

- `ops-core/verify.sh ai_rouge_score target-repo` exits `0`: 15 test files,
  151 tests, with every earlier test preserved.
- `rb lint` passes for the changed source and the new `.rbl` test file.
- `src/ai_rouge_score.rb` and `src/ai_rouge_score.rbl` remain byte-identical.
