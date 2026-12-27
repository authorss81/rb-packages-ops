# data_human_bytes — Implementation Ledger

Package: `packages/data_human_bytes` (pkg-data-281)
Concept: `data_data_human_bytes`

## Scope

Implemented a pure-Redblue byte-size formatter and parser with IEC base 1024
and SI base 1000 units. No FFI, native shims, placeholders, or external
processes are used.

## API

- `format_bytes(value, options, precision)` — default IEC/base 1024 output;
  accepts an options record, numeric base, or option text; deterministic
  half-up rounding with precision capped at 12.
- `format_bytes_binary(value, options)` — always IEC/base 1024.
- `humanize_size(value, options, precision)` — alias for `format_bytes`.
- `parse_bytes(text, options)` — infers units from text and returns an integer
  byte count; options can force the base for ambiguous SI symbols.
- `parse_bytes_binary(text, options)` — forces base 1024 for ambiguous symbols.

## Edge behaviour

- Rejects negative, empty, non-text, non-numeric, unknown-unit, malformed, and
  overflowing inputs.
- Exact integer range is `0..9007199254740991` (`2^53 - 1`).
- Non-integral valid sizes round deterministically to the nearest byte.
- Exact unit multiples round-trip through format and parse at any supported
  precision. Non-multiples document the lossy boundary in the README.

## Tests

`tests/data_human_bytes_test.rbl` contains 12 tests covering nominal both-base
formatting, precision and rounding, aliases, parsing, option overrides,
exact-multiple round-trips, lossy non-multiple rounding, and rejection paths.

## Verification

```
ops-core/verify.sh data_human_bytes exits 0
rb test tests/data_human_bytes_test.rbl -> 12 passed, 0 failed
```

No core blockers were encountered.
