# ai_ngram

Pure Redblue N-gram tokenizer. It produces overlapping character and word
n-grams and counts their frequencies. No capabilities, filesystem access,
network access, or host-language calls are required.

Concept id: `ai_ai_ngram`

## Import

```redblue
import ai_ngram to N
```

The package ships `modules/ai_ngram.rbl` (and its `.rb` alias), which resolves `import ai_ngram` when
tests or programs run from the package root.

## API

### `char_ngrams(value, n, options)`

Returns every overlapping character n-gram of `value` as a list of text. Character
windows index Unicode grapheme clusters, so combining marks, emoji ZWJ families,
flags, keycaps, skin-tone modifiers, and CRLF pairs stay intact. Windows are
emitted left to right. When `n` is larger than the cluster count, the result is
an empty list. `n` defaults to `2` when omitted or `nothing`.

```redblue
N.char_ngrams("hello", 2)   // ["he", "el", "ll", "lo"]
N.char_ngrams("hello", 3)   // ["hel", "ell", "llo"]
N.char_ngrams("abc", 4)     // []
N.char_ngrams("e\u0301x", 1) // ["e\u0301", "x"]
```

Options:

- `lowercase` — lowercase the text before segmenting when set to exactly `yes`
  or `no`.
- `lower` — accepted as an alias for `lowercase`; conflicting aliases fail.
- A text options value is interpreted as a mode and must resolve to `"char"`
  (or `"auto"`). Record options `mode` / `by` must also resolve to `"char"` or
  `"auto"`.

```redblue
N.char_ngrams("ABC", 2, {lowercase: yes})  // ["ab", "bc"]
```

### `word_ngrams(value, n, options)`

Returns every overlapping word n-gram as text joined by a separator. Text input
is split on runs of Unicode whitespace; a whitespace-only text produces an empty
list. A list of non-empty text tokens is used directly and is never mutated.
When `n` is larger than the token count, the result is an empty list. `n`
defaults to `2` when omitted or `nothing`.

```redblue
N.word_ngrams("the quick brown fox", 2)
// ["the quick", "quick brown", "brown fox"]

N.word_ngrams(["alpha", "beta", "gamma"], 2)
// ["alpha beta", "beta gamma"]
```

Options:

- `lowercase` / `lower` — lowercase every token before joining; value must be
  exactly `yes` or `no`, and conflicting aliases fail.
- `separator` — literal valid UTF-8 text placed between tokens; defaults to a
  single space. Empty separators concatenate tokens, and control/format or
  multi-character separators are allowed as literal text.
- `joiner` — accepted as an alias for `separator`; conflicting aliases fail.
- A text options value is interpreted as a mode and must resolve to `"word"`
  (or `"auto"`). Record options `mode` / `by` must also resolve to `"word"` or
  `"auto"`.

```redblue
N.word_ngrams("Alpha BETA", 2, {lowercase: yes})  // ["alpha beta"]
N.word_ngrams("a b c", 2, {separator: "_"})       // ["a_b", "b_c"]
```

#### Separator collision semantics

`word_ngrams` joins tokens with the separator literally and performs no
escaping. Consequently its textual output is intentionally lossy: tokens that
already contain the separator can produce the same joined string, for example
`["a b", "c"]` and `["a", "b c"]` with separator `" "` both yield `"a b c"`,
and with an empty separator `["ab", "c"]` and `["a", "bc"]` both yield `"abc"`.
Control/format separators such as `"\n"`, `"\u0000"`, or `"\u202e"` are also
literal and follow the same rule.

`ngram_frequencies` is the collision-free counting API: token-mode keys use the
structural `~m...` schema and encode each token independently, so ambiguous
separators, empty separators, control separators, and different token splits
never merge counts. Use `ngram_frequencies` (or compare structural keys)
whenever separator/token disambiguation matters.

### `ngram_frequencies(value, n, options)`

Counts n-grams and returns a record whose field names are sanitized n-gram keys
and whose values are their occurrence counts. Field order follows first
appearance.

- `n` defaults to `1` uniformly for text and list inputs when omitted or
  `nothing`. Explicit `n` must be an integer from `1` through `100000`.
  Integral number values such as `2.0` are accepted; fractional, negative,
  non-finite, and unsafe-integer values are rejected.
- For text input, word n-grams are counted by default. Pass `"char"` as the
  options value or `{mode: "char"}` to count character n-grams by grapheme
  cluster instead.
- For list input with `n = 1`, each item must be non-empty text and is counted
  directly. With `n > 1`, non-empty token items form word n-grams joined by the
  selected separator and those n-grams are counted. Explicit character mode
  (`"char"`, `chars`, `characters`, `mode: "char"`, `by: "char"`) requires text
  input and is rejected with a typed `InvalidInputError` for list input; `auto`
  and word/token modes keep the list token behavior.
- Precomputed n-gram lists (for example from `char_ngrams`) are counted directly
  when `n` is omitted or `1`.

```redblue
set counts to N.ngram_frequencies("a b a c a b", 1)
expect keys(counts) to be ["~m1:1:61", "~m1:1:62", "~m1:1:63"]
expect collections.field(counts, "~m1:1:61") to be 3

set unigrams to N.ngram_frequencies("a b a", nothing)
expect keys(unigrams) to be ["~m1:1:61", "~m1:1:62"]

set bigrams to N.ngram_frequencies("banana", 2, "char")
expect collections.field(bigrams, "an") to be 2

set grams to N.ngram_frequencies(["he", "el", "he"])
expect collections.field(grams, "~m1:2:6865") to be 2
```

Options are the same as `word_ngrams`, plus:

- `mode` / `by` — `"word"` or `"char"` for text input. Aliases include
  `chars`/`characters` and `words`/`token`/`tokens`; `auto` and the empty mode
  preserve the default. Malformed values and conflicting `mode` / `by` fail.

#### Result key sanitization

Character n-gram keys preserve ordinary text, including spaces such as
`"a b"`, and encode unsafe/reserved names as `~e` followed by UTF-8 hex bytes.

Token n-gram frequencies (`word`/token/list paths) always use one canonical,
self-describing structural key schema independent of `n` and separator:

`~m<token_count>:<token_char_length>:<token_hex>,...`

Each token is encoded as its decimal character length, a colon, and canonical
lowercase UTF-8 hex bytes. This prevents collisions across `n`, separators,
reserved names, or helper paths (for example unigram token `"a b"` vs bigram
tokens `["a", "b"]` with separator `" "`). Keys beginning with `~` or `_`,
reserved namedtuple metadata (`index`, `count`, `_fields`, `_asdict`,
`_replace`, `_make`), and keys containing control or format characters
(including NUL, U+061C Arabic letter mark, U+200B–U+200F zero-width/bidi
controls, and other bidi/joiner controls) are encoded as `~e` plus UTF-8 hex
bytes in character mode.

## Bounds

All limits are enforced before expensive work or large allocation:

| Limit | Value |
| --- | --- |
| Input text characters | 100000 |
| Tokens per list | 100000 |
| Total token characters | 100000 |
| `n` | 1 through 100000 |
| Output n-grams | 200000 |
| Output joined characters | 2000000 |
| Separator characters | 1024 |
| Text options characters | 1024 |

Lowercasing is re-validated after expansion: per-token and total token
character caps, `char_ngrams` input caps, and encoded output-key budgets are
enforced again so Unicode lowercase expansions (for example `İ` or `ﬃ`) cannot
bypass input/output bounds.

## Error behavior

Invalid types, malformed or conflicting options, invalid tokens, unsafe or
non-whole `n`, and resource-bound violations raise a catchable Redblue Runtime
failure whose message contains the typed prefix
`ai_ngram: InvalidInputError:` followed by a reason. Validation uses an
unconditional Runtime failure path rather than assertions, so stripped-assertion
builds fail closed, and a failed call leaves the module usable.

```redblue
set caught to no
set message to ""
try
    N.char_ngrams("abc", 0)
catch error of Runtime failure
    if contains(failure.message, "ai_ngram: InvalidInputError:") then
        set caught to yes
        set message to failure.message
    end
end
expect caught to be yes
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/ai_ngram_test.rb
rb test tests/ai_ngram_hardening_test.rbl
```
