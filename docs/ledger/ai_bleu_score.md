# ai_bleu_score — Slice 3 Hardening Ledger

Package: `packages/ai_bleu_score` (pkg-ai-198)
Concept: `ai_ai_bleu_score`

Scope: read the existing pure-Redblue BLEU implementation and test suites,
preserve every working public API and test, then extend edge-case handling,
malformed-input rejection, specification coverage, and bounded stress. No
C/Rust FFI, shim, placeholder, or TODO was added.

## Repository state found

The package already shipped a working Slice 2 implementation:

- `src/ai_bleu_score.rb` and byte-identical `src/ai_bleu_score.rbl`
- `tests/ai_bleu_score_test.rb` (25 tests)
- `.rbl` suites for contract (11), hardening (15), specification (13), stress
  (6), and a canonical smoke entry point (10) — 55 additional tests
- `modules/ai_bleu_score.rb` import symlink
- matching `package.json` and `rb.toml` metadata with BLEU attribution

All 80 pre-existing tests passed before this slice. They remain unchanged and
still pass.

## Public API (unchanged)

- `ngram_counts(value, n, options)`
- `modified_precision(candidate, references, n, options)`
- `brevity_penalty(candidate_length, reference_length, options)`
- `bleu_score(candidate, references, options)`
- `sentence_bleu(candidate, references, options)` (alias)

Text and token-list candidates/references, documented option aliases, smoothing
modes, per-reference clipping, and closest-reference-length selection are all
preserved. `src/ai_bleu_score.rbl` is the canonical source and
`src/ai_bleu_score.rb` remains byte-identical for legacy import resolution.

## Source hardening

- Added `MAX_REFERENCES` (100,000). A hostile list of references is now
  rejected before any reference is tokenized, instead of walking an unbounded
  list.
- Added `MAX_NGRAM_WORK` (50,000,000 `windows * order` elements) and
  `_bleu_guard_work`. Both n-gram-key generation and display n-gram generation
  fail fast before allocating when the product of windows and order would
  exceed the bound. A single call can no longer drive an unbounded allocation.
- Added `_bleu_planned_work`, a cumulative budget check used by `bleu_score`.
  The per-order guard only bounded a single order; a long candidate with a high
  `max_n` could still walk every individually in-limit order and perform
  quadratic total work. The score now sums the weighted `windows * order` work
  up front and fails fast once the total exceeds `MAX_NGRAM_WORK`. Zero-weight
  orders are not counted, so selective-weight high-order scoring still works.
- Extended the cumulative budget to reference n-grams via `_bleu_range_work`,
  `_bleu_reference_work`, and `_bleu_guard_total_work`. The previous per-call
  guard bounded each reference independently, so a long reference list could
  still multiply reference work across entries. `bleu_score` now charges the
  weighted candidate and reference `windows * order` work to one shared budget,
  and `modified_precision` charges its single order the same way. Orders above
  the candidate length are skipped because no reference work is performed for
  them, so short candidates with high orders still return `0` instead of being
  rejected for work they never do.
- Token lists are length-checked against `MAX_TOKENS` before the copy loop, so
  an over-limit list is rejected immediately rather than duplicated first.
- Numeric brevity penalties are now overflow-safe. The length ratio and
  `math.exp` are evaluated inside a recoverable block; a division overflow,
  infinity, or NaN returns `0` instead of surfacing an arithmetic error or
  leaking a non-finite value.
- `brevity_penalty` now validates the options argument on the numeric-length
  fast path too, so non-record options are rejected consistently across every
  public entry point.
- Replaced internal copy-on-`push` result construction with in-place `append`
  in tokenization, reference normalization, n-gram key/list construction,
  weight parsing, and `ngram_counts`. Large accepted inputs now build results in
  linear time instead of quadratic list copying.
- Added `modules/ai_bleu_score.rbl` as a canonical import symlink while keeping
  the existing `modules/ai_bleu_score.rb` symlink and both byte-identical source
  files.
- Centralized the default separator and smoothing mode in named constants, and
  added a final finiteness guard on the assembled BLEU score. If an extreme yet
  finite weight vector drives the exponentiation to a non-finite value, the
  score degrades to `0` instead of leaking `NaN`/infinity to the caller.
- No result changes for any previously valid, in-limit input. The only behavior
  changes are at the newly documented limits and for numeric extremes that
  previously raised an arithmetic error.

## Tests added

`tests/ai_bleu_score_slice3_edge_test.rbl` (13 tests):

- whitespace-only and empty-token candidates, single-token candidates, short
  orders, empty candidates under every smoothing mode
- per-reference clipping of repeated unigrams, bigrams, and trigrams
- first-appearance n-gram ordering within custom separators
- the options-record overload for the `n` slot of `modified_precision`
- numeric-string weights, order-selective weights, and zero-weight orders
- text/token-list equivalence across all four default orders
- Unicode whitespace tokenization and opt-in case folding
- extreme numeric brevity penalties returning finite values
- extreme finite weight vectors that remain finite or degrade to `0`, plus a
  weight-sum overflow rejected through the catchable error path
- default separator and default smoothing remaining stable against explicit
  equivalents

`tests/ai_bleu_score_slice3_malformed_test.rbl` (10 tests):

- candidate value shapes and non-text token entries, including nested records
  and nested lists
- 20 malformed reference shapes (missing, scalar, dict, empty, nested empty,
  mixed text/list, and non-text tokens)
- non-record options on all six public entry points, including numeric
  `brevity_penalty`
- non-positive, fractional, over-limit, text, boolean, container, NaN, and
  infinite orders
- 21 malformed weights containers, lengths, entries, signs, zero sums, and
  numeric-string forms
- malformed smoothing aliases, separators, and lowercase flags
- negative and non-finite brevity lengths
- mixed/nested reference shapes and 200 alternating rejected/accepted calls

`tests/ai_bleu_score_slice3_spec_test.rbl` (11 tests):

- published sentence BLEU values for unigram through 4-gram orders, including
  weighted orders
- independent clipping of unigram, bigram, trigram, and 4-gram precision
- the exact brevity-penalty formula and zero-length boundary
- closest-reference-length selection beyond the simple tie case
- whitespace tokenization that keeps punctuation attached, plus Unicode
  whitespace and list trimming
- opt-in case folding
- stable option-alias precedence (`max_n`, `weights`, `smoothing`,
  `lowercase` before their aliases)
- all three smoothing contracts and their relative ordering
- manual n-gram tallies for unigram, bigram, and trigram counts
- text-reference and token-list-reference equivalence
- unit-interval invariants for precision, brevity penalty, raw score, and
  `add_one` score over a mixed corpus

`tests/ai_bleu_score_slice3_stress_test.rbl` (7 tests):

- 10,000 repeated tokens and a 10,000-word text
- 2,000 distinct tokens across orders 1–3 and a five-order exact score
- 500 references through score, precision, and brevity penalty
- exact maximum order 1024 with selective weights and a 1025 rejection
- fast rejection of a 50,000-token/1024-order work overflow and a 100,001-entry
  reference list, followed by a successful call
- 200 alternating rejected/accepted calls

`tests/ai_bleu_score_slice3_regression_test.rbl` (9 tests):

- control-whitespace (`\r`, `\n`, `\t`) tokenization and text/token agreement
- exact matches scoring `1` for every order from 1 through 8
- multi-reference clipping holding at orders 1 through 6 on a repeated corpus
- option aliases (`max_order`, `n`, `weight`, `sep`) and numeric-string weights
- custom and empty n-gram display separators
- zero/non-zero brevity boundaries and finite sub-unit penalties
- 50 rounds of varied failures across different shapes, each followed by a
  successful call to prove the module remains usable
- cumulative-work fast rejection for a 1,000-token candidate at `max_n` 1024,
  plus successful selective-weight order-1000 scoring on the same input
- maximum order 8 with an equal-length candidate and a 1025 rejection

`tests/ai_bleu_score_slice3_reference_budget_test.rbl` (3 tests):

- 20 long references at maximum order exceed the shared candidate+reference
  budget and fail through both `bleu_score` (selective weight) and
  `modified_precision`, followed by a successful call
- 2,000 short references stay inside the shared budget and still score exactly
  through `bleu_score`, `modified_precision`, and `brevity_penalty`
- a one-token candidate at order 1024 with ten long references returns `0`
  without charging reference work for orders that are never evaluated

## Slice 2 follow-up

`tests/ai_bleu_score_slice2_edge_test.rbl` (6 tests) closes a few remaining
paths not covered by the earlier suites:

- integral floating-point orders (`2.0`, `3.0`) behaving exactly like the
  corresponding integers across counting, precision, and scoring
- text and token-list forms agreeing for the brevity penalty, including empty
  candidates and closest-length selection with mixed reference lengths
- the `weight` text alias with surrounding whitespace, plus zero-weight orders
- opt-in lowercase folding applied to token-list candidates against text
  references
- per-reference clipping using the maximum single-reference count across mixed
  reference lengths
- `nothing` options falling back to defaults on every public entry point

## Verification

- `rb lint` passes for the source files and all new `.rbl` test files.
- `ops-core/verify.sh ai_bleu_score target-repo` (run from the ops root):
  exit 0, 13 test files, 139 tests passing — 80 preserved plus 59 new.
- Existing `.rb` and `.rbl` source files remain byte-identical after the change.

## Second pass (completion audit)

- Re-ran an independent differential fuzz against a from-scratch Python
  reference (clipped precision by maximum single-reference count, closest
  reference length, unigram through 4-gram sentence BLEU). 2,400 checks across
  400 deterministic token-list cases had zero semantic mismatches.
- Added `tests/ai_bleu_score_slice3_property_test.rbl` (10 tests, additive):
  reference order and duplicate-reference invariance, n-gram window totals,
  unigram and order-two score decomposition, brevity-penalty monotonicity,
  text/trimmed-token equivalence, smoothing monotonicity and bounds, a
  96-case deterministic corpus sweep, exact-match scores for orders 1–8, and
  repeated malformed-input fuzzing followed by successful calls.
- Small fail-fast hardening in `ngram_counts`: the separator option is parsed
  and validated before candidate tokenization, so a malformed separator cannot
  force token work first. Both byte-identical source files were updated.
- Final gate: `ops-core/verify.sh ai_bleu_score target-repo` exits 0 with
  14 test files and 149 tests passing. `rb lint` passes for the changed source
  and test files.
- No core compiler or stdlib blocker was hit; no `[BLOCKED_BY_CORE]` entry is
  needed.

## Third pass (completion hardening)

- Optimized the shared reference-work guard: `_bleu_reference_work` now
  precomputes the positively-weighted orders and stops each reference scan at
  the smaller of the candidate length and that reference's own length. A
  hostile `max_n` with zero-weight high orders or very short references can no
  longer walk orders that can never contribute work. The charged work total is
  unchanged, so every budget decision and score remains identical.
- Added `tests/ai_bleu_score_slice3_completion_test.rbl` (6 tests, additive):
  selective high-order scoring against 5,000 short references, zero-weight
  high orders with hundreds of references, exponent/signed numeric-string
  weights, the remaining Unicode whitespace separators (NEL, line/paragraph
  separators, NBSP, ideographic space), `sentence_bleu`/`bleu_score` parity
  across shapes and options, and exact order/length boundary checks.
- Final gate: `ops-core/verify.sh ai_bleu_score target-repo` exits 0 with
  15 test files and 155 tests passing. `rb lint` passes for the changed source
  and test files. Both source files remain byte-identical.
- No core compiler or stdlib blocker was hit; no `[BLOCKED_BY_CORE]` entry is
  needed.

## Fourth pass (adversarial audit)

- Added `tests/ai_bleu_score_slice3_adversarial_test.rbl` (7 tests,
  additive). The new suite targets paths not covered by the canonical-key
  malformed suite:
  - invalid values supplied through every option alias (`max_order`, `n`,
    `weight`, `smooth`, `lower`, `sep`/`joiner`), proving aliases reject the
    same malformed shapes as their canonical keys
  - explicit `nothing` values for `max_n`, `max_order`, `n`, and `weights`
    falling back to documented defaults instead of failing
  - the documented `ngram_counts` display-separator collision (empty separator)
    compared against the collision-free internal length-prefixed precision
    keys, so a display collision cannot create a false BLEU match
  - text, single-text-list, nested token-list, and multiple-reference shapes
    agreeing on score, precision, and brevity penalty, including padded tokens
  - fractional numeric brevity lengths, zero-length boundaries, and mixed
    numeric/text argument rejection
  - an independently tallied unigram/bigram/trigram/4-gram clipping model with
    default and `add_one` scores
  - a 1,024-token candidate and reference where every token embeds the `|`
    and `:` separator characters, proving maximum-order matching remains exact
    and a single altered token correctly yields zero precision at that order
- No source behavior changed in this pass; the audit confirms the existing
  hardening paths behave as documented for aliases, defaults, display keys,
  reference shapes, numeric edges, and maximum-order separator-heavy tokens.
- Final gate: `ops-core/verify.sh ai_bleu_score target-repo` exits 0 with
  16 test files and 162 tests passing. `rb lint` passes for the new test file.
- No core compiler or stdlib blocker was hit; no `[BLOCKED_BY_CORE]` entry is
  needed.

## Fifth pass (final edge audit)

- Added `tests/ai_bleu_score_slice3_fifth_pass_test.rbl` (8 tests, additive).
  The suite pins remaining input-shape paths not exercised by the earlier
  suites:
  - omitted and explicit `nothing` n-gram orders falling back to unigrams for
    both `ngram_counts` and `modified_precision`, including the options-record
    overload and the fourth-argument options form
  - canonical option keys (`max_n`, `weights`) taking precedence over their
    aliases even when the canonical key holds `nothing`, so the documented
    default wins instead of a sibling alias
  - separators that look like regular-expression syntax (`$`, `.`, `|+*`)
    being joined literally at display time and not affecting internal
    length-prefixed precision keys
  - token-list entries containing internal spaces or tabs staying single
    tokens after edge trimming, and therefore not matching two separate tokens
  - token-only options (`lowercase`, `separator`, `smoothing`, `max_n`) being
    accepted and ignored on the numeric `brevity_penalty` fast path
  - the full smoothing spelling table (`0`/`1`/`2`, `method0`/`method1`/
    `method2`, `addone`, mixed case/whitespace) plus rejection of decimal,
    negative, exponent, and spaced numeric spellings
  - tokens shaped like internal canonical keys (`1:a`, `2:b|`) counting and
    matching exactly without colliding
  - signed-zero (`-0.0`) numeric brevity lengths behaving exactly like zero
- No source behavior changed in this pass; both byte-identical source files
  remain untouched.
- Final gate: `ops-core/verify.sh ai_bleu_score target-repo` exits 0 with
  17 test files and 170 tests passing. `rb lint` passes for the source and the
  new test file.
- No core compiler or stdlib blocker was hit; no `[BLOCKED_BY_CORE]` entry is
  needed.

## Known limitations

- `ngram_counts` displays n-grams by joining tokens with the configured
  separator, so two different token sequences that render to the same joined
  string share a display key. `modified_precision` and `bleu_score` use
  length-prefixed internal keys and are not affected by this display collision.
- The package intentionally does not normalize Unicode (NFC/NFD), so composed
  and decomposed spellings remain distinct tokens.
- No core compiler or stdlib blocker affected this slice. No
  `[BLOCKED_BY_CORE]` condition was hit; every required primitive is available
  in Redblue v0.16.1.

## Resumed Slice 2 work (final edge pass)

- Preserved all 31 existing test files (170 tests total) and the byte-identical
  `src/ai_bleu_score.rbl` / `src/ai_bleu_score.rb` sources.
- `ops-core/verify.sh ai_bleu_score target-repo` completed with exit 0
  (31 test files, all passing).
- Added `tests/ai_bleu_score_slice16_resumed_edge_test.rbl` (5 additional
  tests, one per public function):
  - `ngram_counts` ignores unrelated order/smoothing options and drops blank
    tokens from token lists.
  - `modified_precision` honors an `n` record overriding base order aliases,
    fixed canonical alias precedence inside that record, and rejects a
    non-record trailing options argument.
  - `brevity_penalty` drops blank candidate token entries (empty candidate
    scores 0) and rejects blank-only reference token lists.
  - `bleu_score` treats an explicit `max_order: nothing` as the documented
    default order rather than falling through to a sibling `n` alias.
  - `sentence_bleu` accepts nested token-list references, honors options, and
    rejects blank nested reference token lists.
- Corrected the README `add_one` description to match the implemented NLTK
  method1 semantics (`1 / (total + 1)` for zero-match orders and `1 / 1 = 1`
  for zero-total orders), which the existing tests already pin.
- `rb test tests/ai_bleu_score_slice16_resumed_edge_test.rbl` exits 0
  (5/5 passed).
