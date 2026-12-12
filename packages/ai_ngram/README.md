# ai_ngram

Pure Redblue N-gram tokenizer. It produces overlapping character and word
n-grams and counts their frequencies. No capabilities, filesystem access,
network access, or host-language calls are required.

Concept id: `ai_ai_ngram`

## Import

```redblue
import ai_ngram to N
```

The package ships `modules/ai_ngram.rb`, which resolves `import ai_ngram` when
tests or programs run from the package root.

## API

### `char_ngrams(value, n, options)`

Returns every overlapping character n-gram of `value` as a list of text. Windows
are emitted left to right. When `n` is larger than the text, the result is an
empty list. `n` defaults to `2` when omitted.

```redblue
N.char_ngrams("hello", 2)   // ["he", "el", "ll", "lo"]
N.char_ngrams("hello", 3)   // ["hel", "ell", "llo"]
N.char_ngrams("abc", 4)     // []
```

Options:

- `lowercase` — lowercase the text before slicing when set to `yes`.
- `lower` — accepted as an alias for `lowercase`.

```redblue
N.char_ngrams("ABC", 2, {lowercase: yes})  // ["ab", "bc"]
```

### `word_ngrams(value, n, options)`

Returns every overlapping word n-gram as text joined by a separator. Text input
is split on runs of whitespace; a list of tokens is used directly. When `n` is
larger than the token count, the result is an empty list. `n` defaults to `2`
when omitted.

```redblue
N.word_ngrams("the quick brown fox", 2)
// ["the quick", "quick brown", "brown fox"]

N.word_ngrams(["alpha", "beta", "gamma"], 2)
// ["alpha beta", "beta gamma"]
```

Options:

- `lowercase` / `lower` — lowercase every token before joining.
- `separator` — text placed between tokens; defaults to a single space.
- `joiner` — accepted as an alias for `separator`.

```redblue
N.word_ngrams("Alpha BETA", 2, {lowercase: yes})  // ["alpha beta"]
N.word_ngrams("a b c", 2, {separator: "_"})       // ["a_b", "b_c"]
```

### `ngram_frequencies(value, n, options)`

Counts n-grams and returns a record whose field names are the n-grams and whose
values are their occurrence counts. Field order follows first appearance.

- For text input, word n-grams are counted by default. Pass `"char"` as the
  options value or `{mode: "char"}` to count character n-grams instead.
- For list input, each item is counted when `n` is omitted or `1`. Larger `n`
  builds word n-grams across the list and counts those.
- A list of already computed n-grams (for example from `char_ngrams`) is counted
  directly.

```redblue
set counts to N.ngram_frequencies("a b a c a b", 1)
expect keys(counts) to be ["a", "b", "c"]
expect collections.field(counts, "a") to be 3

set bigrams to N.ngram_frequencies("banana", 2, "char")
expect collections.field(bigrams, "an") to be 2

set grams to N.ngram_frequencies(["he", "el", "he"])
expect collections.field(grams, "he") to be 2
```

Options are the same as `word_ngrams`, plus:

- `mode` / `by` — `"word"` or `"char"` for text input.

## Error behavior

Passing a non-text value, an invalid token list, a non-positive `n`, a fractional
`n`, or a non-text separator raises a catchable Redblue runtime error. Use
`try`/`catch` when input is untrusted.

```redblue
set caught to no
try
    N.char_ngrams("abc", 0)
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/ai_ngram_test.rb
```
