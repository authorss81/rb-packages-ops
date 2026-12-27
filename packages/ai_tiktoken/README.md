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

The package ships `src/ai_tiktoken.rb` (declared as `main` in `package.json`),
which resolves `import ai_tiktoken` when tests or programs run from the package
root.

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
  vocabulary and for vocabularies that contain a complete 256-token byte
  alphabet, including list-of-pairs and list-of-record shapes. A custom
  vocabulary that carries most non-ASCII byte sentinels but is missing part of
  the alphabet fails closed with a catchable error instead of silently
  switching to plain-text semantics; pass `byte_level` explicitly to choose.

Options must be a record (or, for convenience, a pattern string for
`encode_bpe` and text input to `count_tokens`). Other values raise a catchable
error instead of being silently ignored. Option keys are validated per entry
point: `pattern` / `split_pattern` / `token_pattern` are accepted by
`split_pattern`, `encode_bpe`, and `count_tokens`; `split` / `pre_tokenize` by
`encode_bpe` and `count_tokens`; `mode` / `by` by `split_pattern`; and
`decode_bpe` accepts `byte_level` / `bytes` plus `allow_unknown_tokens`. Text
and token-text inputs are bounded by both a 1,000,000 code point limit and a
4,000,000 byte UTF-8 budget.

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

Text token entries must name a token in the supplied vocabulary. Empty token
text (`""`) is a reserved no-op token under a distinct contract: it is accepted
regardless of vocabulary membership or `allow_unknown_tokens`, contributes no
decoded output bytes, and still counts as one input entry in list-input
`count_tokens`. Every non-empty unknown text token raises a catchable error
with the `ai_tiktoken:` prefix in both byte-level and non-byte-level modes; pass
`{allow_unknown_tokens: yes}` only when raw token text should be trusted as a
passthrough value without vocabulary membership checks.

### `count_tokens(value, vocab, merges, options)`

Returns the number of tokens produced by `encode_bpe`. Text input uses the same
option schema as `encode_bpe`, including the plain-text pattern shorthand. If
`value` is already a list, its length is returned after validating the options
record, vocabulary, yes/no option flags, token types, token-text budgets,
membership, and byte-level representation. Because no encoding or splitting
occurs for list input, `merges` and pattern options (`pattern` /
`split_pattern` / `token_pattern`) are ignored and not validated; malformed or
oversized merge tables and invalid patterns do not reject a pre-tokenized list.
Unknown text tokens in list input are rejected unless
`{allow_unknown_tokens: yes}` is explicitly supplied.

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
- Vocabulary token text may contain spaces, tabs, NULs, or be empty.
- Duplicate vocabulary ids or duplicate token texts are rejected with a
  catchable error across list, pair, and record vocabulary shapes; ambiguous
  vocabularies are never silently collapsed with last-wins semantics.
- Duplicate merge ranks in record-shaped merge tables are rejected. Each heap
  entry also carries its pair key so a stale entry cannot merge a different
  pair that happens to share a rank.
- Record-form merge keys and text merge entries split on one separator kind
  (NUL, tab, or space) into exactly two tokens; ambiguous mixed separators and
  keys with more than two components are refused. Text keys cannot express
  tokens that themselves contain the separator, so whitespace-bearing tokens
  such as `"a "` must use explicit pair entries (`["a ", "b"]`) or record
  fields (`{first: "a ", second: "b"}`) rather than `"a  b"`-style text keys.
- Pair keys are length-prefixed, so tokens that themselves contain NUL bytes
  cannot collide with a different token pair.
- Byte-level detection recognizes a complete 256-token alphabet in list, pair,
  and record vocabulary shapes. For a record, the alphabet must be complete on
  one side (all token keys or all token values); a set of sentinels split across
  keys and values is not treated as byte level. A vocabulary that contains at
  least 144 of the 162 non-ASCII byte sentinels but not the full alphabet is a
  truncated/corrupt byte-level vocabulary and raises a catchable error rather
  than silently changing representation; `{byte_level: yes}` or
  `{byte_level: no}` overrides the detection.
- Record vocabulary direction: all-number values always mean token text -> id
  (keys are token text). Records whose keys are numeric ids and whose values
  are all numbers (for example `{"5": 123}`) are ambiguous between token
  `"5"` -> id 123 and id 5 -> token `"123"`, and are rejected explicitly.
  Express numeric token text with a list of `[token, id]` pairs or
  list-of-record entries instead.
- Pattern-scan sentinel selection collects present codepoints in one bounded
  pass and re-verifies the chosen sentinel's absence, so sentinel choice does
  not depend on the host regex engine's indexing model.
- `split_pattern`, `encode_bpe`, and text input to `count_tokens` accept at most
  1,000,000 characters; larger inputs raise a catchable error.
- A list passed to `count_tokens` validates the options record, vocabulary,
  yes/no flags (`byte_level`/`bytes`, `split`/`pre_tokenize`,
  `allow_unknown_tokens`), token entries, and byte-level representation before
  returning its length, and text tokens must be in the vocabulary unless
  `{allow_unknown_tokens: yes}` is explicit. Merges and pattern options are
  ignored and not validated for pre-tokenized list input.
- Text-valued options are accepted as a pattern shorthand by `encode_bpe` and
  `count_tokens`; `split_pattern` and `decode_bpe` require a record or
  `nothing`.
- Invalid, overlong, surrogate, out-of-range, and truncated UTF-8 byte
  sequences decode to `U+FFFD` using maximal-subpart replacement without
  dropping bytes.
- Stress tests cover long text round trips, large invalid-byte runs, and
  iterative merge chains of 2,000 merges without quadratic map copies.
- `split_pattern`, `encode_bpe`, and text input to `count_tokens` validate
  custom patterns even when the input text is empty, so malformed regexes and
  non-text pattern-list entries still raise instead of being skipped; list
  input to `count_tokens` ignores pattern options entirely.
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
  `\u202f{2,}`, and `\u3000{3,}` also work. Probe runs are built with a
  doubling repeat helper and capped at 4,096 characters so large quantifier
  probes stay bounded.
- Pattern lists are capped at 64 entries and at 1,024 characters after
  joining wrapped alternatives. Alternation branches are capped at 64, and the
  `branches * pattern_length` work product is capped at 49,152 before host
  regex execution, blocking hundreds-of-branches CPU amplification while
  keeping ordinary custom patterns and the default GPT-2 pattern usable.
- When an option record supplies several aliases, `split` wins over
  `pre_tokenize`, `byte_level` wins over `bytes`, and `pattern` wins over
  `split_pattern` and then `token_pattern`.
- Tokens that contain NUL bytes can be merged safely because pair keys are
  length-prefixed; numeric-key records and list-of-record vocabularies round
  trip through encode and decode.
- Custom regular-expression matches enforce a 100,000-character per-match
  budget, token/zero-width/step caps, and linear marked-text streaming over the
  input cap, so dense and sparse matches up to 1,000,000 characters stay fast
  without cumulative substring rescans. Split-mode result arrays are pre-capped
  for both default and custom patterns before materializing more than 250,000
  entries. Catastrophic nested/alternating quantifier shapes, sequential
  overlapping quantifiers such as `a*a*a*b`, ambiguous unquantified alternation
  (including concatenated groups such as `(a|aa)(a|aa)`), misplaced anchors,
  backreferences, and lookarounds are rejected. The built-in GPT-2 path remains
  a linear scan.
- Text-form merge keys are capped at 200,001 characters before splitting, so
  separator floods cannot allocate unbounded part lists. Numeric ids are capped
  at 16 decimal digits before host conversion, internal misses avoid full key
  list scans, and lossy decoding bounds both input bytes and output characters.
- Vocabulary tables are capped at 250,000 entries, merge tables at 250,000
  entries, internal token/id record maps are aligned with that same 250,000
  field ceiling so real BPE tables larger than 4096 tokens are supported,
  merge temporaries enforce hard push/step budgets, and token pieces
  enforce a 100,000-symbol budget (`MAX_PIECE_SYMBOLS`) so huge single-piece
  `{split: no}` inputs fail early.
- Validation failures abort through one `_tk_fail` helper and are catchable
  Redblue runtime errors with deterministic `ai_tiktoken:` message prefixes;
  messages never echo caller token text. Decode and count validate text token
  vocabulary membership (with an explicit `allow_unknown_tokens: yes` opt-in)
  and the aggregate token-text byte budget.
- Anchors (`^` and `\A`) match only at the absolute input start; `$`, `\z`,
  and `\Z` are only accepted at the end of a pattern. Reference whitespace-carry
  vectors cover CRLF runs, NBSP, and every Unicode whitespace family, and
  whitespace classification avoids a `\z`-dependent whole-string regex.

## Error behavior

Passing a non-text value where text is required, an invalid vocabulary or merge
shape, an unknown token id, or a token/text token that is missing from the
vocabulary raises a catchable Redblue runtime error with an `ai_tiktoken:`
message prefix.
Error messages do not include token text. Use `try`/`catch` when input is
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
for f in tests/*.rbl; do rb test "$f" || exit 1; done
```

The suite includes 291 canonical `.rbl` tests across 49 files (including the
resumed pkg-ai-167 coverage and wip-final hardening sweeps): the
pre-tokenization contract, hardening, stress, edge-case, spec-compliance,
extended contract, invalid-input, BPE-algorithm, final gap-coverage, requeue,
adversarial, review-hardening, review-followup, final-sweep, regex-fuzz, and
pkg-ai-167 review-fix harness tests. The final sweep adds astral literal
delimiters, pair-list byte-level auto-detection, empty-token byte-level
decoding, list-input byte-level counting, and input-immutability checks. The
review-fix suite covers sentinel fallback, ambiguous numeric vocabularies,
reserved and prototype-shadowing keys, bounded non-terminal quantifiers,
capture-group-aware split capping, and package-prefixed failure messages. The
resumed Slice 3 suite covers Python-compatible zero-width split boundaries
after consuming matches, safe single wildcard quantifiers such as `a.*b`,
astral custom-vocabulary merges, and count/encode parity. The dead duplicate
`tests/ai_tiktoken_test.rb` file was removed because it was not executed by
`rb test` and duplicated the `.rbl` suite.
