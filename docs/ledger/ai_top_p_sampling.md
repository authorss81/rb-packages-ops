# ai_top_p_sampling — Implementation Ledger

Package: `packages/ai_top_p_sampling` (pkg-ai-294)
Concept: `ai_ai_top_p_sampling`
Scope: pure-Redblue top-k and nucleus top-p filtering with temperature scaling
and reproducible seeded sampling. No C/Rust FFI, shims, placeholders, or TODOs.

## Public API

- `top_k_filter(probabilities, k)`
- `top_p_filter(probabilities, p)`
- `sample_token(probabilities, seed, ...)`
- `apply_temperature(probabilities, temperature)`
- `filtered_distribution(probabilities, ...)`
- `top_k_indices(probabilities, k)` and `top_p_indices(probabilities, p)`

Filters return full-length distributions, preserving token positions. Discarded
entries are exactly zero and retained entries are renormalized to sum to one
within floating-point tolerance. The lower token index wins ties, `k` is clamped
to the vocabulary size, and a filter always keeps at least one positive-mass
token. `p` must be in `(0, 1]`, `k` must be a whole number at least one, and
empty, negative, NaN, infinite, or zero-total distributions fail through
Redblue's catchable `try`/`catch` path.

`filtered_distribution` accepts an options record or positional values and
chains temperature, top-k, then top-p. `sample_token` uses an explicit seed,
normalizes input with one pass, and applies a Park-Miller minimal-standard LCG
so repeated calls with the same seed and distribution return the same token.
Distributions are capped at 1,048,576 tokens to keep memory bounded.

## Tests

`tests/ai_top_p_sampling_test.rbl` covers nominal behavior and edge/failure
cases: top-k masking and clamping, lower-index tie breaking, smallest-prefix
top-p selection, exact threshold boundaries, temperature sharpening and
flattening, record and positional filtered distributions, reproducible seeds,
zero-probability sampling safety, input immutability, recovery after failure,
and a 10,000-token bounded stress case.

## Verification

- `bash ops-core/verify.sh ai_top_p_sampling target-repo`: exit 0.
- `rb test packages/ai_top_p_sampling/tests/`: 28/28 passing.

No `[BLOCKED_BY_CORE]` items were encountered. The shared
`docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` was not modified.

## Attribution

Nucleus sampling paper (Holtzman et al., 2019), Hugging Face Transformers
logits processors (Apache-2.0), OpenAI GPT-2 sampling code (MIT), and vLLM
sampling primitives (Apache-2.0).
