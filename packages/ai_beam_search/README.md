# ai_beam_search

Pure Redblue deterministic beam search over token log-probabilities. The
decoder supports configurable beam width, length normalization, and
end-of-sequence (EOS) stopping with no FFI, C shim, or host dependency.

Concept id: `ai_ai_beam_search`

Beam expansion, length normalization, and EOS finalization follow the
[Hugging Face Transformers BeamSearchScorer](https://github.com/huggingface/transformers)
(Apache-2.0), [fairseq SequenceGenerator](https://github.com/facebookresearch/fairseq)
(MIT), [TensorFlow Addons beam search](https://github.com/tensorflow/addons)
(Apache-2.0), and the length-penalty formulation from
[Wu et al. (2016)](https://arxiv.org/abs/1609.08144).

## Import

```redblue
import ai_beam_search to B
```

## Beam shape

Every returned beam is a record:

```text
{tokens: [...], score: -0.42, length: 3, normalized_score: -0.14, finished: no}
```

- `tokens` is the decoded token sequence.
- `score` is the raw cumulative log-probability.
- `length` is the token count, including a preserved EOS token.
- `normalized_score` is the length-normalized score used for ranking.
- `finished` is `yes` when the beam emitted the configured EOS token.

Results are sorted by `normalized_score` descending. Equal scores are ordered by
the token sequence ascending, so ties are deterministic.

## Input

`beam_search` accepts a list of decoding steps (or one flat step). Each step is either:

- a list of numeric log-probabilities, where the token id is the list index, or
- a list of records with `token`/`id` and `logprob`/`log_prob` fields.

```redblue
set steps to [[-0.1, -0.9, -0.2], [-0.5, -0.1, -0.2], [-0.2, -0.3, -0.1]]
set beams to B.beam_search(steps, {beam_width: 3})
set one_step to B.beam_search([-0.1, -0.2, -0.3], 2)
set positional to B.beam_search(steps, 3, 0.5, 2)
```

## API

### `beam_search(steps, options)`

Runs the full search. `options` may be a beam-width number or a record:

- `beam_width` / `width` / `num_beams` (default `1`) positive whole number.
- `length_penalty` / `penalty` / `alpha` (default `0`) finite, non-negative.
- `eos_token` / `eos` / `end_token` (default `nothing`) token id that stops
  expansion. The EOS token remains in the returned sequence.

Optional trailing arguments are `beam_search(steps, options, length_penalty,
eos_token)`; they override the record values when supplied.

```redblue
set beams to B.beam_search([[-0.2, -0.1, -0.9], [-0.1, -0.2, -0.3]], {beam_width: 2, eos_token: 1})
expect beams[0].tokens to be [1]
expect beams[0].finished to be yes
```

With `beam_width: 1` the result matches greedy decoding. The search never
returns more than `beam_width` beams.

### `expand_beams(beams, step_log_probs, beam_width, eos_token, length_penalty)`

Expands each unfinished beam across the step vocabulary, marks a candidate as
finished when it emits `eos_token`, and carries finished beams through without
further expansion.

### `apply_length_penalty(score, length, penalty)`

Returns `score / (length ** penalty)`. A zero length leaves the score
unchanged. Negative, fractional, or non-finite lengths and negative or
non-finite penalties return structured errors.

```redblue
expect B.apply_length_penalty(-8, 2, 3) to be -1
```

### `select_top_beams(beams, beam_width, length_penalty)`

Normalizes scores, orders beams by normalized score descending with token
sequence tie-breaking, and truncates to `beam_width`.

### `finalize_beams(beams, beam_width, length_penalty)`

Final ordering and truncation after the last decoding step.

## Errors

Invalid beam widths, negative or malformed lengths, empty vocabularies, malformed
steps, and non-finite log-probabilities return a structured record instead of
raising:

```text
{ok: no, kind: "invalid_beam_width", error: "beam width must be at least 1", ...}
```

Check `is_record(result)` and `result.ok` before reading beam records.

## Tests

```sh
rb test tests/ai_beam_search_test.rbl
```

The suite covers greedy equivalence, width limits, EOS preservation and
halting, fixed length-penalty ranking changes, deterministic tie-breaking,
record-based steps, helper validation, and malformed input failures.

## Attribution

Beam search semantics follow Hugging Face Transformers `BeamSearchScorer`
(Apache-2.0), fairseq `SequenceGenerator` (MIT), TensorFlow Addons beam search
(Apache-2.0), and the length-penalty formulation of Wu et al. (2016). The
implementation is original pure Redblue with no copied source, C shim, or FFI.
