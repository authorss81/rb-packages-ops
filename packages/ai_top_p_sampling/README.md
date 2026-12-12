# ai_top_p_sampling

Pure Redblue top-k filtering, nucleus top-p filtering, temperature scaling, and
reproducible seeded token sampling over a probability distribution.

## Functions

| Function | Description |
| --- | --- |
| `top_k_filter(probabilities, k)` | Keeps the `k` largest probabilities, zeroes every other position, and renormalizes. `k` larger than the vocabulary is clamped; ties keep the lower token index. |
| `top_p_filter(probabilities, p)` | Keeps the smallest prefix of the descending distribution whose cumulative mass reaches `p`, zeroes the rest, and renormalizes. |
| `top_k_indices(probabilities, k)` | Retained token indexes in ascending token order. |
| `top_p_indices(probabilities, p)` | Retained token indexes in ascending token order. |
| `apply_temperature(probabilities, temperature)` | Sharpens (`temperature < 1`) or flattens (`temperature > 1`) a distribution using `p ** (1 / temperature)` followed by renormalization. |
| `filtered_distribution(probabilities, options)` | Chains temperature, top-k, and top-p filtering. Returns a full-length renormalized list with zeros for discarded tokens. |
| `sample_token(probabilities, seed, options)` | Draws one token index with inverse-CDF sampling from a fixed-seed Park-Miller LCG. The same seed and distribution always produce the same index. |

All filters preserve the original token positions and return a list with the same
length as the input. Retained probabilities sum to `1` within floating-point
tolerance; discarded positions are exactly `0`. At least one token with positive
probability is always retained.

## Input

`probabilities` is a non-empty list of finite, non-negative numbers. Values are
normalized internally, so already-normalized distributions pass through
unchanged while proportional scores are accepted. Empty lists, negative values,
NaN, infinity, zero-total distributions, and malformed containers fail through
Redblue's catchable `try`/`catch` path with an `ai_top_p_sampling:` error.

`k` must be a whole number at least `1`. `p` must be in `(0, 1]`.
`temperature` must be a finite number greater than `0`. Inputs are never
modified.

## Options

`filtered_distribution` accepts either a record or positional values:

```redblue
import ai_top_p_sampling to S

set probabilities to [0.4, 0.3, 0.2, 0.1]

set a to S.filtered_distribution(probabilities, {
    temperature: 0.8,
    top_k: 40,
    top_p: 0.9
})

set b to S.filtered_distribution(probabilities, 40, 0.9)
set c to S.filtered_distribution(probabilities, 40, 0.9, 0.8)
```

Record aliases are `top_k`/`topk`/`k`, `top_p`/`topp`/`p`/`nucleus`, and
`temperature`/`temp`/`t`. Absent options are skipped. Filtering runs in the
order temperature, top-k, then top-p.

`sample_token` also accepts an options record or positional top-k/top-p values:

```redblue
set token to S.sample_token(probabilities, 42)
set filtered_token to S.sample_token(probabilities, 42, {top_k: 10, top_p: 0.9})
```

## Example

```redblue
import ai_top_p_sampling to S

set probabilities to [0.05, 0.15, 0.3, 0.5]
set nucleus to S.top_p_filter(probabilities, 0.9)
say nucleus
say S.sample_token(nucleus, 12345)
```

## Limits and determinism

Distributions are capped at 1,048,576 tokens, so filtering and sampling use
bounded `O(n)` memory and do not grow without limit. Ordering is deterministic:
higher probability first, then lower token index for ties. Sampling uses one
normalized pass over the distribution and never returns a zero-probability
token when a positive-probability token exists.

## Attribution

Semantics follow the nucleus sampling paper (Holtzman et al., 2019), Hugging
Face Transformers logits processors (Apache-2.0), OpenAI GPT-2 sampling code
(MIT), and vLLM sampling primitives (Apache-2.0).
