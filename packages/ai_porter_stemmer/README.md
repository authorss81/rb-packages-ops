# ai_porter_stemmer

Pure Redblue implementation of the classic Porter stemming algorithm. It applies
the full 1980 suffix-stripping rules (steps 1a, 1b, 1c, 2, 3, 4, and 5) with the
original consonant, `m` measure, and CVC calculations. There are no FFI shims,
native extensions, or external dependencies.

Concept id: `ai_ai_porter_stemmer`

The algorithm follows M.F. Porter, "An algorithm for suffix stripping" (1980),
the public-domain reference implementation published by Martin Porter, and the
Snowball English stemmer description (BSD-3-Clause).

## Import

```redblue
import ai_porter_stemmer to P
```

## API

### `porter_stem(word)`

Returns the Porter stem of one ASCII token. ASCII A-Z letters are folded to
lowercase before stemming. Short words of one or two characters are returned
unchanged.

```redblue
expect P.porter_stem("caresses") to be "caress"
expect P.porter_stem("ponies") to be "poni"
expect P.porter_stem("relational") to be "relat"
expect P.porter_stem("running") to be "run"
expect P.porter_stem("as") to be "as"
```

Empty input, non-ASCII input, non-text input, and tokens longer than 65,536
bytes raise a catchable `ai_porter_stemmer:` runtime error. Use
`try_porter_stem` when a structured result is preferred over an exception:

```redblue
set result to P.try_porter_stem("")
expect result.ok to be no
expect result.code to be "empty_input"
```

### `porter_stem_tokens(tokens)`

Stems each token in a list and returns a new list. An empty list returns an
empty list. Every token is validated with the same rules as `porter_stem`.

```redblue
expect P.porter_stem_tokens(["caresses", "ponies", "relational"]) to be ["caress", "poni", "relat"]
```

### `is_consonant(value, previous)`

Reports whether a letter is a Porter consonant. `y` follows the original rule:
at the start of a word it is a consonant, and otherwise it is a consonant when
the preceding letter is a vowel. `value` may be a single letter, a word (the
last letter is inspected), or a word plus a numeric index. `previous` is
optional for a single letter.

```redblue
expect P.is_consonant("b") to be yes
expect P.is_consonant("a") to be no
expect P.is_consonant("y") to be yes
expect P.is_consonant("cry", 2) to be no
```

### `measure_m(word)`

Returns the Porter `m` measure: the number of vowel runs followed by a
consonant.

```redblue
expect P.measure_m("trouble") to be 1
expect P.measure_m("trespass") to be 2
expect P.measure_m("tr") to be 0
```

### `ends_with_cvc(word)`

Reports whether the word ends with consonant-vowel-consonant, where the final
consonant is not `w`, `x`, or `y`.

```redblue
expect P.ends_with_cvc("hop") to be yes
expect P.ends_with_cvc("row") to be no
expect P.ends_with_cvc("cry") to be no
```

### `replace_suffix(word, suffix, replacement)`

Returns `word` with `suffix` replaced by `replacement` when the suffix matches,
otherwise returns the word unchanged. An empty suffix is rejected.

```redblue
expect P.replace_suffix("caresses", "sses", "ss") to be "caress"
expect P.replace_suffix("ponies", "ies", "i") to be "poni"
expect P.replace_suffix("cat", "ies", "i") to be "cat"
```

## Error behavior

The following conditions raise a catchable Redblue runtime error:

- a non-text argument to `porter_stem` or a non-list argument to
  `porter_stem_tokens`
- an empty token
- a token containing a non-ASCII code point
- a token whose UTF-8 byte length exceeds 65,536 bytes

```redblue
set caught to no
try
    P.porter_stem("café")
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

```sh
rb test packages/ai_porter_stemmer/tests/
```
