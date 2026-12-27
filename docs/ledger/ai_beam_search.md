# ai_beam_search - Implementation Ledger

Package: `packages/ai_beam_search` (pkg-ai-299)
Concept: `ai_ai_beam_search`

Scope: new pure-Redblue beam search decoder over token log-probabilities with
configurable beam width, length penalty, EOS handling, deterministic ordering,
and structured errors.

## Implementation

`src/ai_beam_search.rbl` provides:

- `beam_search(steps, options)`: full decoding over numeric or record-based
  step vocabularies.
- `expand_beams(...)`: expands active beams, marks EOS candidates finished,
  and carries finished beams without further expansion.
- `apply_length_penalty(score, length, penalty)`: power-law length
  normalization.
- `select_top_beams(...)`: normalized descending ordering, token-sequence
  tie-breaking, and width truncation.
- `finalize_beams(...)`: final ordering and truncation.

Results are deterministic non-increasing by normalized score and lexicographically
ascending by token sequence on exact ties. EOS tokens are retained in the final
sequence. Invalid widths, negative lengths, empty vocabularies, malformed steps,
and non-finite scores return structured error records instead of raising.

No FFI, native shim, external process, placeholder, or TODO is used.

## Tests

`tests/ai_beam_search_test.rbl` contains 18 tests covering:

- beam width 1 greedy equivalence;
- flat single-step and positional-option convenience forms;
- width limits and normalized-score ordering;
- EOS preservation and halting;
- fixed-fixture length-penalty ranking changes;
- deterministic score tie-breaking for numbers and text tokens;
- record-based token/log-probability steps;
- expand/select/finalize helper behavior;
- invalid widths, empty vocabularies, malformed steps, invalid scores, and
  length/penalty validation;
- stable behavior after a failed call;
- vocabulary coverage and beam uniqueness under a larger width.

## Verification

- `rb test packages/ai_beam_search/tests/ai_beam_search_test.rbl`: 18/18
  passing, exit 0.
- `rb lint packages/ai_beam_search/src/ai_beam_search.rbl`: exit 0.
- `rb lint packages/ai_beam_search/tests/ai_beam_search_test.rbl`: exit 0.

The local checkout does not include `ops-core/verify.sh`; the package is ready
for the standard delta gate.

No `[BLOCKED_BY_CORE]` condition was encountered.
