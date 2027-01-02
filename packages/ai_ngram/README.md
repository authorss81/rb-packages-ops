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
  single space. Empty and multi-character separators are allowed, but unsafe
  control/format/bidi bytes are rejected.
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
`separator` and `joiner` must be valid UTF-8 text of bounded length and must not
contain unsafe control/format/bidi bytes.

`ngram_frequencies` is the collision-free counting API: token-mode keys use the
structural `~m...` schema and encode each token independently, so ambiguous
separators, empty separators, and different token splits never merge counts.
Keys prefixed with `~` are strictly validated as canonical `~e` (empty-encoded
or hex-encoded literal), `~m` structural, or `~c` composed forms; two-character
mutations such as `~x`, `~~`, or `~a` are never emitted or accepted as keys. Use `ngram_frequencies` (or compare structural keys)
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

Unsafe-token policy: raw text APIs (`char_ngrams` and `word_ngrams`) preserve
token payload scalars verbatim in their returned text, including NUL, C0/C1,
format, and bidi controls (for example `word_ngrams(["a\u0000b"], 1)` returns
`["a\u0000b"]` and `char_ngrams("a\u202eb", 1)` keeps the bidi scalar). These
scalars are data, never framing. `separator` and `joiner` option values reject
unsafe control/format/bidi characters consistently because they are literal
join framing rather than token payload. Frequency counting never emits unsafe
scalars as raw keys: character-mode fallback keys use canonical `~e` plus
lowercase UTF-8 hex, and token/list keys always use the structural `~m`
lowercase-hex schema (for example `["a\u0000b"]` becomes `~m1:3:610062`;
character mode encodes the same scalar as `~e00`).

### Unicode grapheme data

Character segmentation follows Unicode 18.0.0 grapheme cluster rules
(GB1–GB13, GB9b, GB9c, GB11, regional indicators, Hangul, controls, and
Extended_Pictographic sequences). The embedded range tables are generated from
pinned Unicode 18.0.0 UCD inputs (`GraphemeBreakProperty.txt`,
`DerivedCoreProperties.txt`, `emoji-data.txt`, and `GraphemeBreakTest.txt`) by
`tools/gen_unicode_tables.py`, which verifies each input's SHA-256. Existing
behavior additionally retains explicit documented compatibility extras for
legacy Gurmukhi/Tamil/Sinhala conjunct linkers/consonants. The generated
`tests/ai_ngram_unicode_18_grapheme_conformance_test.rbl` runs all 853 cases
from the official `GraphemeBreakTest.txt`. Reproduce or check the artifacts
with:

```sh
python3 tools/gen_unicode_tables.py --ucd-dir /path/to/unicode-18.0.0 --check
```

### `decode_ngram_key(key, options)`

Decodes any canonical key emitted by `ngram_frequencies` back to its original
n-gram text and token list. Plain keys return `kind: "plain"`, `~e` keys return
`kind: "encoded"`, and structural/composed token keys return
`kind: "structural"` / `kind: "composed"` with the decoded tokens. Structural
keys do not store the separator; `options.separator` / `options.joiner`
(default `" "`) only controls how `tokens` are joined into `text`. Malformed,
non-canonical, reserved, or unsafe keys fail closed with the same typed
`InvalidInputError`.

```redblue
set counts to N.ngram_frequencies(["index", "a\u0000b"], 1)
set key_names to keys(counts)
set decoded_index to N.decode_ngram_key(key_names[0])
expect decoded_index.kind to be "structural"
expect decoded_index.tokens to be ["index"]
expect decoded_index.text to be "index"

set encoded to N.decode_ngram_key("~e610062")
expect encoded.kind to be "encoded"
expect encoded.text to be "a\u0000b"

set joined to N.decode_ngram_key("~m2:1:61,1:62", {separator: "-"})
expect joined.tokens to be ["a", "b"]
expect joined.text to be "a-b"
```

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
| Encoded or canonical key characters | 2000000 |
| Separator characters | 1024 |
| Text options characters | 1024 |
| Grapheme classification work budget | 103,300,000 units |
| Canonical key and grouping work budget | 100,000,000 units |

The grapheme work budget is the worst-case linear scan for the
100,000-character input cap (`100000 * (8 base + 1 loop + 1024 uncached
classification) = 103,300,000`), so distinct-scalar multilingual inputs within
the public input limit are never rejected. The canonical key/grouping work
budget covers validating, decoding, and grouping every canonical key admitted
by the 2,000,000-character encoded-key and output caps, including maximum-size
structural `~m` keys and 100,000-key result tables.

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

The shared bounded error sanitizer truncates deterministically at the
character cap. Escapes are emitted atomically: when a backslash escape does not
fit the remaining budget it is dropped whole and output stops before it, so no
partial `\uXXXX`/`\UXXXXXXXX` sequence or bare trailing backslash is ever
emitted. Literal runs truncate on scalar boundaries, and the remaining bounded
input is still scanned to validate trailing UTF-8.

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

All tests use the single `.rbl` extension so every runner discovers the full
suite. Run a specific file with `rb test tests/<file>.rbl`, or assert the
expected executed test count with:

```sh
bash tests/check_expected_test_count.sh
```

Unicode table provenance can be re-checked when the pinned Unicode 18.0.0 UCD
files are available with `python3 tools/gen_unicode_tables.py --ucd-dir <dir>
--check`.
