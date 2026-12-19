# ai_soundex

Pure Redblue implementation of the American Soundex phonetic encoder. It maps
names to a four-character uppercase code so spelling variants that sound alike
share a code, e.g. `Robert` and `Rupert` both encode to `R163`.

## API

```redblue
import ai_soundex to S

S.soundex("Robert")                  // "R163"
S.soundex("Ashcraft")                // "A261"
S.soundex_code("Rupert")             // "R163"
S.soundex_equal("Robert", "Rupert")  // yes
S.normalize_name("  Jose-42  ")      // "JOSE"
S.is_soundex_valid("R163")           // yes
S.max_code_length()                  // 4
```

## Behavior

- The first letter is retained; the result is exactly four characters, padded
  with `0` or truncated as needed.
- Groups: `BFPV` -> 1, `CGJKQSXZ` -> 2, `DT` -> 3, `L` -> 4, `MN` -> 5,
  `R` -> 6.
- Repeated codes collapse. Vowels and `Y` break a repeated-code run; `H` and
  `W` do not, matching the jellyfish reference behavior.
- `normalize_name` uppercases ASCII letters and strips punctuation, whitespace,
  digits, and non-ASCII characters deterministically, so accented or
  mixed-script input never silently corrupts a code.
- Empty, whitespace-only, non-text, or oversized input raises a catchable
  `InvalidInputError` instead of panicking.

## Attribution

The behavior is cross-checked against jellyfish (MIT,
https://github.com/jamesturk/jellyfish) and Apache Commons Codec Soundex
(Apache-2.0, https://github.com/apache/commons-codec). This is an original
pure Redblue implementation with no copied source, FFI, or native shims.
