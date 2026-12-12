# ai_tiktoken

Pure Redblue byte-pair encoding (BPE) tokenizer. It implements tiktoken-style
pre-tokenization, merge-rank BPE encoding, decoding, and token counting. No
capabilities, filesystem access, network access, or host-language calls are
required.

Concept id: `ai_ai_tiktoken`

## Import

```redblue
import ai_tiktoken to T
```

The package ships `modules/ai_tiktoken.rb`, which resolves `import ai_tiktoken`
when tests or programs run from the package root.

## API

### `split_pattern(value, pattern, options)`

Splits text into token chunks. `pattern` may be a regular expression, a list of
regular expressions (joined with `|`), or omitted for the default tiktoken
pre-tokenization pattern:

```text
's|'t|'re|'ve|'m|'ll|'d| ?\pL+| ?\pN+| ?[^\s\pL\pN]+|\s+(?!\S)|\s+
```

The default returns the chunks that the pattern matches. Whitespace runs follow
the GPT-2 rule: all but the last space stay in one chunk, and a trailing space
joins the next word, while runs of other whitespace split one character at a
time:

```redblue
T.split_pattern("hello world")   // ["hello", " world"]
T.split_pattern("don't stop")    // ["don", "'t", " stop"]
T.split_pattern("abc123!?")      // ["abc", "123", "!?"]
T.split_pattern("a   b")         // ["a", "  ", " b"]
T.split_pattern("a\n\nb")        // ["a", "\n", "\n", "b"]
```

Literal delimiters and common whitespace patterns are treated as separators, so
the surrounding text is returned without the delimiter:

```redblue
T.split_pattern("a,b,c", ",")        // ["a", "b", "c"]
T.split_pattern("  a  b  ", "\\s+")  // ["a", "b"]
```

Pass `{mode: "match"}` to force chunk matching or `{mode: "split"}` to force
delimiter splitting:

```redblue
T.split_pattern("a1b22c333", "[0-9]+", {mode: "match"})  // ["1", "22", "333"]
T.split_pattern("a1b22c333", "[0-9]+", {mode: "split"})  // ["a", "b", "c"]
```

An empty pattern returns the individual characters. Leading and trailing empty
separator fields are removed; interior empty fields are preserved.

### `encode_bpe(value, vocab, merges, options)`

Encodes text into a list of token ids. BPE repeatedly merges the adjacent pair
with the lowest merge rank, then merges all non-overlapping occurrences of that
pair. Newly created pairs can therefore trigger an earlier-ranked merge.

With no vocabulary, the tokenizer uses a built-in byte-level vocabulary of 256
UTF-8 byte tokens. ASCII text keeps its byte ids, and non-ASCII text is encoded
as its UTF-8 bytes:

```redblue
T.encode_bpe("hello")        // [104, 101, 108, 108, 111]
T.encode_bpe("héllo")        // UTF-8 byte ids for h, é, l, l, o
```

A custom vocabulary may be any of these shapes:

- A record mapping token text to id: `{a: 0, b: 1, ab: 2}`.
- A record mapping id text to token: `{"0": "a", "1": "b", "2": "ab"}`.
- A list of token texts where the index is the id: `["a", "b", "ab"]`.
- A list of records with `token`/`text` and optional `id`/`index` fields.

Merges may be any of these shapes:

- A list of token pairs in rank order: `[["a", "b"], ["ab", "c"]]`.
- A list of strings: `["a b", "ab c"]`.
- A record mapping pair text to rank.
- A list of records with `first`/`second` fields.

```redblue
set vocab to {a: 0, b: 1, c: 2, ab: 3, bc: 4, abc: 5}
set merges to [["a", "b"], ["b", "c"], ["ab", "c"]]
T.encode_bpe("abcabc", vocab, merges)  // [5, 5]
```

Options:

- `pattern` / `split_pattern` / `token_pattern` — pre-tokenization pattern. May
  be a regular expression, a list of regular expressions (joined with `|`), or
  `nothing`. Defaults to the tiktoken pattern above. An empty pattern splits
  into individual characters, matching `split_pattern`.
- `split` / `pre_tokenize` — set to `no` to run BPE over the whole text without
  pre-tokenization.
- `byte_level` / `bytes` — `yes` or `no`. Defaults to `yes` for the built-in
  vocabulary and for vocabularies that look like a 256-token byte alphabet,
  including list-of-pairs and list-of-record shapes.

Options must be a record (or, for convenience, a pattern string). Other values
raise a catchable error instead of being silently ignored.

```redblue
set vocab to {a: 0, b: 1, c: 2, ab: 3}
T.encode_bpe("ab", vocab, [["a", "b"]])  // [3]
```

### `decode_bpe(tokens, vocab, options)`

Decodes a list of token ids, or token text strings, back into text. The same
vocabulary shapes as `encode_bpe` are accepted. With no vocabulary, ids are
interpreted as UTF-8 bytes:

```redblue
T.decode_bpe([104, 101, 108, 108, 111])  // "hello"
T.decode_bpe([5, 5], vocab)              // "abcabc"
```

When byte-level decoding is active, each token character is mapped back through
the GPT-2 bytes-to-unicode alphabet before the byte sequence is converted to
text. Invalid or incomplete UTF-8 byte sequences are replaced with `U+FFFD`
rather than raising, matching tiktoken's streaming-friendly decode behavior. Set
`{byte_level: no}` to join token text directly.

### `count_tokens(value, vocab, merges, options)`

Returns the number of tokens produced by `encode_bpe`. If `value` is already a
list, its length is returned.

```redblue
T.count_tokens("hello")                  // 5
T.count_tokens("abcabc", vocab, merges)  // 2
T.count_tokens([1, 2, 3])                // 3
```

## Hardened edge cases

The Slice 2 and Slice 3 hardening passes add explicit handling for inputs that
are easy to get wrong:

- Empty, whitespace-only, combining-mark, emoji, non-breaking-space, and
  contraction text in `split_pattern`.
- Empty patterns and empty pattern lists, plus explicit `match`/`split` mode
  aliases (`findall`, `tokens`, `delimiter`, `separator`).
- Pattern lists in `encode_bpe` options, with entries validated as text.
- Malformed options, mode names, patterns, numeric ids, merge ranks, and merge
  key shapes raise catchable errors instead of being ignored.
- Vocabulary token text may contain spaces, tabs, NULs, or be empty; duplicate
  ids keep the last mapping.
- Merge pair records accept space, tab, or NUL separators between the two
  tokens. A key with more than two components is refused instead of silently
  truncating it.
- Pair keys are length-prefixed, so tokens that themselves contain NUL bytes
  cannot collide with a different token pair.
- Byte-level detection recognizes a complete 256-token alphabet in list, pair,
  and record vocabulary shapes. For a record, the alphabet must be complete on
  one side (all token keys or all token values); a set of sentinels split across
  keys and values is not treated as byte level.
- `split_pattern`, `encode_bpe`, and text input to `count_tokens` accept at most
  1,000,000 characters; larger inputs raise a catchable error.
- A list passed to `count_tokens` still validates the vocabulary, merges, and
  byte-level option before returning its length.
- Text-valued options are accepted only by `encode_bpe`; `split_pattern`,
  `decode_bpe`, and `count_tokens` require a record or `nothing`.
- Invalid, overlong, surrogate, out-of-range, and truncated UTF-8 byte
  sequences decode to `U+FFFD` without raising.
- Stress tests cover long text round trips, large invalid-byte runs, and
  iterative merge chains of 2,000 merges without quadratic map copies.
- `split_pattern`, `encode_bpe`, and text input to `count_tokens` validate
  custom patterns even when the input text is empty, so malformed regexes and
  non-text pattern-list entries still raise instead of being skipped.
- Yes/no options such as `split`, `pre_tokenize`, `byte_level`, and `bytes`
  reject non-boolean values, including on empty inputs and list-input
  `count_tokens` calls.
- Option aliases are case-insensitive, `mode` takes precedence over `by`, and an
  explicit pattern argument takes precedence over an option pattern. Text
  patterns and pattern lists are accepted by `encode_bpe` alongside records.
- Whitespace separator patterns with quantifiers such as `\s{2,}`, `[ ]{2,}`,
  `\t{2,}`, and `\n{2,}` are auto-detected as separators, while an explicit
  `match` mode still returns the matched delimiters. Detection probes runs of
  every Unicode `White_Space` character (space, tab, newline, carriage return,
  CRLF, vertical tab, form feed, NEL, NBSP, ogham space, en/em and other
  typographic spaces, line/paragraph separators, narrow and medium no-break
  spaces, ideographic space), so longer quantifiers such as `\s{5,}`,
  `\u202f{2,}`, and `\u3000{3,}` also work.
- When an option record supplies several aliases, `split` wins over
  `pre_tokenize`, `byte_level` wins over `bytes`, and `pattern` wins over
  `split_pattern` and then `token_pattern`.
- Tokens that contain NUL bytes can be merged safely because pair keys are
  length-prefixed; numeric-key records and list-of-record vocabularies round
  trip through encode and decode.

## Error behavior

Passing a non-text value where text is required, an invalid vocabulary or merge
shape, an unknown token id, or a token that is missing from the vocabulary
raises a catchable Redblue runtime error. Use `try`/`catch` when input is
untrusted.

```redblue
set caught to no
try
    T.encode_bpe("b", {a: 0}, [])
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package tests from this directory:

```sh
rb test tests/ai_tiktoken_test.rb
rb test tests/ai_tiktoken_test.rbl
rb test tests/ai_tiktoken_slice3_hardening_test.rbl
rb test tests/ai_tiktoken_slice3_edgecases_test.rbl
rb test tests/ai_tiktoken_slice3_stress_test.rbl
rb test tests/ai_tiktoken_slice3_spec_test.rbl
rb test tests/ai_tiktoken_slice3_contract_test.rbl
rb test tests/ai_tiktoken_slice3_extra_test.rbl
rb test tests/ai_tiktoken_slice3_bpe_algorithm_test.rbl
rb test tests/ai_tiktoken_slice3_edges_extra_test.rbl
rb test tests/ai_tiktoken_slice3_final_edge_test.rbl
rb test tests/ai_tiktoken_slice3_requeue_test.rbl
rb test tests/ai_tiktoken_slice3_requeue_extra_test.rbl
rb test tests/ai_tiktoken_slice3_requeue_hardening_test.rbl
```

The suite includes the original `.rb` contract tests plus canonical `.rbl`
pre-tokenization, hardening, stress, edge-case, spec-compliance, extended
contract, invalid-input, BPE-algorithm, final gap-coverage, and requeue tests
(129 tests total).
