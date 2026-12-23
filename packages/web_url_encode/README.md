# web_url_encode

A pure Redblue URL component and `application/x-www-form-urlencoded` codec.
It percent-encodes and decodes individual URL components, parses form bodies or
query strings, and builds form-encoded strings without host-language calls,
filesystem access, or network access.

## Import

```redblue
import web_url_encode as F
```

## API

### `url_encode_component(value)`

Percent-encodes a URL component using RFC 3986 rules. The unreserved bytes
`A-Z a-z 0-9 - . _ ~` are kept, every other byte is written as an uppercase
hexadecimal `%XX` escape, and a space becomes `%20`. Text, finite numbers within the IEEE-754 safe integer range
(`-9007199254740991` to `9007199254740991`), booleans, and `nothing` are
accepted and scalar values are converted with `to_text`; lists, records, and
non-finite or out-of-safe-range numbers are rejected with a catchable error. A
literal `+` becomes `%2B`.

```redblue
F.url_encode_component("a b/c?d=e&f")
// "a%20b%2Fc%3Fd%3De%26f"
```

### `url_decode_component(value)`

Decodes `%XX` escapes into text. A `+` is preserved because it is a literal
plus in a generic URL component. Invalid or truncated escapes raise a catchable
Redblue runtime error. Percent escapes must also form valid UTF-8; lone
continuation bytes, overlong forms, surrogate encodings, and truncated
multibyte sequences raise a catchable error instead of being replaced.

```redblue
F.url_decode_component("caf%C3%A9%20a+b")
// "café a+b"
```

### `form_urlencoded_parse(query)`

Parses an `application/x-www-form-urlencoded` string into a record whose fields
are the decoded names. A leading `?` is optional, a missing `=` means an empty
value, `+` becomes a space, empty `&` segments are ignored, and duplicate names
keep the first key position and last value. Empty or `nothing` input returns an
empty record. Decoded names are exact Unicode scalar sequences: no NFC/NFD
normalization is applied, so canonically equivalent inputs such as `caf%C3%A9`
and `cafe%CC%81` remain distinct fields. Field names are data keys: empty names,
punctuation, reserved/prototype-looking names, leading underscores, NULs and
Unicode are validated as text and preserved exactly without invoking host
prototype or member semantics. Parsed records are capped at 10000 distinct
fields, matching the pair limit. Invalid percent escapes raise a catchable
error. The parser rejects raw queries over 1048576 characters (including an optional
leading `?`) or 1048576 UTF-8 bytes, queries with 20000 or more `&` separators
(more than 20000 segments) before splitting, and queries with over 10000
non-empty pairs.

```redblue
set form to F.form_urlencoded_parse("?q=hello+world&name=caf%C3%A9")
// form.q    -> "hello world"
// form.name -> "café"
```

### `form_urlencoded_parse_pairs(query)`

Like `form_urlencoded_parse`, but returns an ordered list of `[key, value]`
pairs and preserves duplicate names in their original order. This is useful
when order or repeated keys matter.

```redblue
F.form_urlencoded_parse_pairs("tag=red&tag=blue")
// [["tag", "red"], ["tag", "blue"]]
```

### `form_urlencoded_build(input)`

Encodes a record, a list of `[key, value]` pairs, or a list of
`{key: ..., value: ...}` records. The result is `key=value` pairs joined by
`&`. Spaces become `+`, unreserved bytes are kept, every other byte is
percent-encoded as uppercase hexadecimal, a list value expands into one pair
per item, and a `nothing` value becomes an empty value. `nothing` input returns
an empty string. Keys may be text, finite
numbers within the IEEE-754 safe integer range, or `nothing`; key `nothing`
is rendered as the literal text `nothing` consistently in pair and record
forms. A list record item must contain a `key` field (`key: nothing` is an
explicit key, while a missing `key` field is malformed); a missing `value`
field is treated as `nothing` and renders an empty value. Duplicate keys in
pair and record-item lists are preserved in order. Top-level records and list
record items are limited to 64 fields. Malformed builder input raises a
catchable error: a pair must have exactly two elements, keys and values may not
be nested lists or records, and the builder emits at most 10000 pairs
(including list-expanded values). Empty list expansions also consume the
10000-item expansion budget and validate/account for the key, so repeated
empty-list values cannot bypass work limits or hide oversized keys.

```redblue
F.form_urlencoded_build({q: "hello world", tag: ["red", "blue"]})
// "q=hello+world&tag=red&tag=blue"
```

### `form_encode_component(value)` / `form_decode_component(value)`

Form-style codec for a single key or value. A space becomes `+` when encoding,
and `+` becomes a space when decoding. Other bytes follow the same
percent-encoding rules as `url_encode_component`.

```redblue
F.form_encode_component("hello world")
// "hello+world"
F.form_decode_component("hello+world")
// "hello world"
```

## Errors

Invalid input raises a catchable Redblue runtime error whose message is
prefixed with `web_url_encode: `: non-text form strings, invalid percent
escapes (reported with a byte offset), percent escapes that decode to invalid
UTF-8, oversized inputs, containers passed to scalar component encoders,
malformed builder input, list record items without a `key` field, pair items
without exactly a key and a value, keys that are not text, a finite number
within the IEEE-754 safe integer range, or `nothing`, and values that are not
text, a finite number within the IEEE-754 safe integer range, a boolean, a
scalar list, or `nothing`. Non-finite numbers, numbers outside the safe integer
range, and nested list or record keys and values are rejected. Use `try`/`catch`
when the input is untrusted.

## Attribution

RFC 3986 percent-encoding and `application/x-www-form-urlencoded` semantics
modeled on Python `urllib.parse` (PSF-2.0), Go `net/url` (BSD-3-Clause), the
Rust `url` crate `form_urlencoded` module (MIT/Apache-2.0), Node.js `querystring`
(MIT), and the WHATWG URL Standard. The implementation is original pure
Redblue.

## Tests

The canonical source is `src/web_url_encode.rbl`; `src/web_url_encode.rb` is a
byte-for-byte mirror for existing callers. The original `.rb` suites are
preserved, mirrored to `.rbl`, and extended by Slice 3 edge-case, malformed
input, specification-compliance, deterministic stress, and exhaustive
two-byte UTF-8 suites.

```sh
rb test packages/web_url_encode/tests/web_url_encode_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_hardening_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_stress_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_additional_edge_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_edge_cases_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_exhaustive_edge_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_extra_hardening_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_final_hardening_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_malformed_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_spec_compliance_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_stress_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_requeue_edge_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_requeue_loophole_test.rbl
rb test packages/web_url_encode/tests/web_url_encode_slice3_requeue2_edge_test.rbl
```
