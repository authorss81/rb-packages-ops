# ai_markov_chain

Variable-order Markov chain text and sequence generator written in pure Redblue.

## Features

- Variable-order n-gram training (`order >= 1`) with automatic lower-order backoff tables
- Laplace (add-alpha) smoothing for unseen contexts and out-of-vocabulary tokens
- Deterministic seeded PRNG (`next_rand`) for reproducible generation
- Temperature-scaled sampling and `next_distribution(model, context, temperature)`
- `generate_text`, `generate_sequence`, `sequence_log_prob`, and `perplexity`
