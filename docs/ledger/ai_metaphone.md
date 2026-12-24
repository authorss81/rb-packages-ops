# ai_metaphone delivery ledger

Package `ai_metaphone` implements the original Metaphone phonetic encoder in
pure Redblue with no FFI, native shims, placeholders, or TODOs.

## Surface

- `metaphone(value)` — uppercase code, capped at four characters.
- `metaphone_equal(left, right)` / `is_metaphone_equal(left, right)`.
- `normalize_word(value)` — uppercase ASCII letters and digits only.
- `encode_tokens(tokens)` — list-to-list encoding in order.
- `max_code_length()` — returns `4`.

## Rules covered

Initial exceptions `AE`, `GN`, `KN`, `PN`, `PS`, `WR`, `WH`, and `X`; digraph
handling for `TH` -> `0`, `CH`/`SH` -> `X`, `PH` -> `F`, silent-end and
pre-consonant `GH`, `CK` -> `K`, plus `CIA`, `SIO`, `SIA`, `TIA`, and `TIO`.
Adjacent duplicate letters are suppressed like the reference implementation,
while digits are appended directly and preserved.

## Validation

Non-text, empty, and oversized inputs (over 1 MiB characters) raise a catchable
`Runtime failure` whose message contains `InvalidInputError`. No panic path is
used. The acceptance cases `metaphone("Smith") == metaphone("Smyth")`,
punctuation/non-ASCII dropping, digit preservation, case-insensitivity, and
stable repeated encoding are covered by the canonical test file.

## Attribution

Algorithm: Lawrence Philips, original Metaphone (1990). Behavior ported from
Apache Commons Codec `Metaphone` (Apache-2.0,
https://github.com/apache/commons-codec) as an independent pure Redblue
implementation.

## Verification

`rb test packages/ai_metaphone/tests/` exits 0. No `[BLOCKED_BY_CORE]` issues.
