# web_etag

Pure Redblue HTTP entity-tag generation and comparison, modelled on RFC 7232
and the npm `jshttp/etag` package (MIT).

The package generates strong and weak entity tags from content or filesystem
stat data, parses and validates entity-tag syntax, and implements the strong
and weak comparison rules used by `If-Match`, `If-None-Match`, and `If-Range`.
No FFI, C shim, native dependency, or external process is used.

Concept id: `web_web_etag`

## Import

```redblue
import web_etag to E
```

## `generate_etag(entity, options)`

Generates an entity tag from text, a list of byte values, or a stat record
with `size` and `mtime` fields.

Content tags use the npm-compatible format `"<byte-length hex>-<hash>"`, where
the hash is the first 27 characters of the base64 SHA-1 digest for bodies up to
8 KiB. Larger bodies use a bounded deterministic 64-bit digest so that the
pure Redblue interpreter stays within its step budget; identical content still
gives an identical tag and changed content gives a different tag. Empty
content has the deterministic npm empty-body tag
`"0-2jmj7l5rSw0yVb/vlWAYkK/YBwk"`.

```redblue
set tag to E.generate_etag("hello")
expect tag to be "\"5-qvTGHdzF6KLavt4PO0gs2a6pQ00\""
expect E.generate_etag("hello") to be tag
expect E.generate_etag("hello!") is not tag to be yes

set weak to E.generate_etag("hello", {weak: yes})
expect weak to be "W/\"5-qvTGHdzF6KLavt4PO0gs2a6pQ00\""
```

Stat records use `"<size hex>-<mtime hex>"` and are weak by default, matching
npm `etag`. Pass `{weak: no}` for a strong stat tag.

```redblue
set stat to {size: 1234, mtime: 1600000000000}
expect E.generate_etag(stat) to be "W/\"4d2-174876e8000\""
expect E.generate_etag(stat, {weak: no}) to be "\"4d2-174876e8000\""
```

Only SHA-1 is supported as the selected content hash algorithm. Stat inputs and
content above 1 MiB are rejected with a catchable error. The `weak` option also
accepts `"weak"`, `"strong"`, `yes`, and `no`.

## `parse_etag(value)`

Parses one entity tag. A valid tag is an optional uppercase `W/` prefix
followed by a double-quoted opaque value. The opaque value may contain any
byte except `"`, control characters (0x00-0x1F and 0x7F), and NUL. Non-ASCII
obs-text bytes are accepted, as required by RFC 7232.

`parse_etag` raises a catchable error for an unquoted tag, a missing or extra
quote, a control or NUL byte, an over-long value, or non-text input.

```redblue
set strong to E.parse_etag("\"abc\"")
expect strong.valid to be yes
expect strong.weak to be no
expect strong.opaque to be "abc"

set weak to E.parse_etag("W/\"abc\"")
expect weak.weak to be yes
expect weak.type to be "weak"
expect weak.opaque to be "abc"
expect E.parse_etag("\"\"").opaque to be ""
```

The result record contains `ok`, `valid`, `weak`, `strong`, `quoted`,
`opaque`, `tag`, `etag`, `value`, `raw`, and `type`.

`try_parse_etag(value)` has the same shape but returns `{ok: no, valid: no}`
instead of raising for invalid syntax.

## `is_weak_etag(value)` and `is_strong_etag(value)`

Return `yes` or `no`. They accept tag text or a record returned by
`parse_etag`. Invalid tag text returns `no`.

```redblue
expect E.is_weak_etag("W/\"abc\"") to be yes
expect E.is_weak_etag("\"abc\"") to be no
expect E.is_strong_etag("\"abc\"") to be yes
```

## `compare_etag(first, second, mode)`

Compares two tags. The default mode is strong comparison: both tags must be
strong and their opaque values must be equal. Weak comparison compares only
the opaque values, so `W/"a"` matches `"a"`.

`mode` also accepts `"if-match"` / `"if_none_match"`, `"strong"`, `"weak"`,
`yes` (weak), and `no` (strong).

```redblue
expect E.compare_etag("\"a\"", "\"a\"") to be yes
expect E.compare_etag("W/\"a\"", "\"a\"") to be no
expect E.compare_etag("W/\"a\"", "\"a\"", "weak") to be yes
expect E.compare_etag("W/\"a\"", "\"a\"", "if-none-match") to be yes
expect E.compare_etag("W/\"a\"", "\"a\"", "if-match") to be no
```

## `matches_if_none_match(first, second)`

Returns `yes` when the candidate tag matches an `If-None-Match` field using
weak comparison. The header may be `*`, a single tag, a comma-separated tag
list, or a list of parsed tags. Commas inside quoted opaque values are handled
correctly. Either argument order is accepted; the function detects which
argument looks like a header list.

```redblue
expect E.matches_if_none_match("\"a\"", "W/\"a\"") to be yes
expect E.matches_if_none_match("\"a\"", "\"b\", W/\"a\"") to be yes
expect E.matches_if_none_match("\"a\"", "*") to be yes
expect E.matches_if_none_match("\"a\"", "\"b\"") to be no
```

`matches_if_match(first, second)` uses the same field handling but applies
strong comparison. A weak tag never satisfies `If-Match`.

```redblue
expect E.matches_if_match("\"a\"", "\"a\"") to be yes
expect E.matches_if_match("W/\"a\"", "W/\"a\"") to be no
expect E.matches_if_match("\"a\"", "\"a\", \"b\"") to be yes
expect E.matches_if_match("\"a\"", "*") to be yes
```

## `format_etag(value, weak)`

Formats an opaque value or a parsed tag as a quoted entity tag. An optional
second argument can force weak or strong form. Quotes, control characters, and
NUL bytes in the opaque value are rejected.

```redblue
expect E.format_etag("abc") to be "\"abc\""
expect E.format_etag("abc", yes) to be "W/\"abc\""
expect E.format_etag("abc", "weak") to be "W/\"abc\""
expect E.format_etag(E.parse_etag("W/\"abc\"")) to be "W/\"abc\""
```

Passing an already-quoted tag keeps its weak or strong form unless the second
argument overrides it.

## `parse_etag_list(value)`

Parses a comma-separated entity-tag field into a list of parse records.
`*` is represented as a wildcard record with `type: "wildcard"`. Empty
elements, unbalanced quotes, control bytes, and header-injection bytes are
rejected.

## Attribution

Entity-tag syntax and comparison rules follow RFC 7232. The stat tag format,
content tag format, SHA-1 default, 27-character base64 hash truncation, and
weak-by-default stat behaviour are modelled on the npm `jshttp/etag` package
(MIT). SHA-1 follows FIPS PUB 180-1. The implementation is original pure
Redblue with no copied upstream source and no FFI.
