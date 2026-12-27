# ai_metaphone

Pure Redblue implementation of the original Metaphone phonetic encoder. It maps
words to short uppercase codes so names that sound alike share a code, e.g.
`Smith` and `Smyth` both encode to `SM0`.

## API

```redblue
import ai_metaphone to M

M.metaphone("Smith")              // "SM0"
M.metaphone("Smyth")              // "SM0"
M.metaphone_equal("phone", "fone") // yes
M.normalize_word("café-42")       // "CAF42"
M.encode_tokens(["Smith", "Smyth"]) // ["SM0", "SM0"]
M.max_code_length()                // 4
```

## Behavior

- Output is uppercase, deterministic, case-insensitive, and capped at four
  characters.
- Initial-letter exceptions `AE`, `GN`, `KN`, `PN`, `PS`, `WR`, `WH`, and `X`
  are handled before encoding.
- Digraphs include `TH` -> `0`, `CH`/`SH` -> `X`, `PH` -> `F`, silent-end
  `GH`, and `CK` -> `K`.
- ASCII letters and digits are preserved by `normalize_word`; punctuation,
  whitespace, and non-ASCII letters are dropped without corrupting digits.
- Empty or non-text input raises a catchable `InvalidInputError`.

## Attribution

The algorithm follows Lawrence Philips' original Metaphone description and the
well-tested Apache Commons Codec implementation (Apache-2.0,
https://github.com/apache/commons-codec). This is an original pure Redblue port
with no FFI or native shims.
