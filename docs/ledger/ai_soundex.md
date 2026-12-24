# ai_soundex delivery ledger

Package `ai_soundex` implements American Soundex in pure Redblue with no FFI,
native shims, placeholders, or TODOs.

## Surface

- `soundex(value)` / `soundex_code(value)` — four-character uppercase code.
- `soundex_equal(left, right)` / `is_soundex_equal(left, right)`.
- `normalize_name(value)` — uppercase ASCII letters only.
- `is_soundex_valid(value)` — validates a four-character letter-digit code.
- `max_code_length()` — returns `4`.

## Rules covered

Groups `BFPV` -> 1, `CGJKQSXZ` -> 2, `DT` -> 3, `L` -> 4, `MN` -> 5, `R` -> 6.
The first letter is retained, repeated codes collapse, vowels and `Y` reset a
repeated-code run, and `H`/`W` do not. Codes are padded or truncated to exactly
four characters.

## Validation

Non-text, empty, whitespace-only, letterless, and oversized inputs (over 1 MiB
characters) raise a catchable `Runtime failure` whose message contains
`InvalidInputError`. Non-ASCII characters are stripped deterministically after
ASCII uppercasing, so they cannot silently corrupt a code. The acceptance cases
`Robert`/`Rupert` -> `R163`, `Ashcraft`/`Ashcroft` -> `A261`, and the additional
jellyfish examples `Tymczak` -> `T522`, `Pfister` -> `P236`, and `Honeyman` ->
`H555` are covered by the canonical test file.

## Attribution

Behavior cross-checked against jellyfish (MIT,
https://github.com/jamesturk/jellyfish) and Apache Commons Codec Soundex
(Apache-2.0, https://github.com/apache/commons-codec). Original pure Redblue
implementation.

## Verification

`rb test packages/ai_soundex/tests/` exits 0. No `[BLOCKED_BY_CORE]` issues.
