# web_qs_parse

A pure Redblue query string parser. It decodes `application/x-www-form-urlencoded`
query strings, preserves repeated keys, understands bracket-style nested
parameters, stringifies records and pair lists back into canonical query text,
and merges parameter collections. The package performs no host-language calls,
filesystem access, or network access.

## Import

```redblue
import web_qs_parse
```

## API

### `parse_qs(query, options)`

Decodes a query string into a record. Every value is a list, matching Python
`urllib.parse.parse_qs`; repeated names append to the same list in encounter
order. A leading `?` is optional, an unescaped `#` starts a fragment and is
ignored, `+` becomes a space, empty `&` segments are skipped, and a bare name
becomes an empty value.

Options is an optional record:

- `keep_blank_values` keeps keys whose value is empty. Defaults to `yes`.
- `separator` changes the pair separator. Defaults to `"&"`.

```redblue
set query to web_qs_parse.parse_qs("?q=hello+world&tag=red&tag=blue")
// query.q   -> ["hello world"]
// query.tag -> ["red", "blue"]

set non_empty to web_qs_parse.parse_qs("a=&b=1", {keep_blank_values: no})
// keys(non_empty) -> ["b"]
```

Empty or `nothing` input returns an empty record.

### `stringify_qs(input, options)`

Builds query text from a record, a list of `[key, value]` pairs, a list of
`{key: ..., value: ...}` records, an existing query string, or `nothing`.
Unreserved bytes are kept, a space becomes `+`, every other byte is
percent-encoded as uppercase hexadecimal, and a `nothing` value becomes an
empty value.

List values expand into repeated keys. Records nested inside records or lists
use bracket notation, and an array of records uses numeric bracket indices.
A list containing `nothing` holes (as produced by sparse bracket indexes in
`parse_nested`) switches to numeric bracket indices and omits only the holes,
so the positions of the remaining values survive a later parse.

Options is an optional record:

- `sort` sorts the final encoded pairs. Defaults to `no`.
- `indices` renders scalar lists with numeric bracket indices. Defaults to `no`.
- `separator` selects the separator used when the input is an existing query
  string. Defaults to `"&"`.

```redblue
web_qs_parse.stringify_qs({q: "hello world", tag: ["red", "blue"]})
// "q=hello+world&tag=red&tag=blue"

web_qs_parse.stringify_qs({user: {name: "Ada Lovelace", city: "Paris"}})
// "user%5Bname%5D=Ada+Lovelace&user%5Bcity%5D=Paris"

web_qs_parse.stringify_qs({items: [{id: "a"}, {id: "b"}]})
// "items%5B0%5D%5Bid%5D=a&items%5B1%5D%5Bid%5D=b"
```

### `parse_nested(query, options)`

Like `parse_qs`, but understands bracket notation and returns ordinary nested
Redblue values: records for named keys and lists for numeric or empty brackets.
It accepts the same `keep_blank_values` and `separator` options, plus:

- `max_array_index` caps the largest numeric bracket index that may be
  allocated. Defaults to `10000`; larger indices raise a catchable error before
  any padding occurs.

Supported forms include `name`, `name=value`, `name[]`, `name[index]`,
`name[key]`, and mixed chains such as `user[address][city]`. Repeated scalar
leaves become lists. Encoded bracket names are decoded before they are split.
If a named key is written into an existing list, the list is promoted to a
record whose existing entries use their numeric positions as string keys.
Bracket text without a closing `]` is treated as part of a literal key name.

```redblue
set query to web_qs_parse.parse_nested(
    "user[name]=Ada&user[address][city]=Paris&tag[]=red&tag[]=blue")
// query.user.name             -> "Ada"
// query.user.address.city     -> "Paris"
// query.tag                   -> ["red", "blue"]

set rows to web_qs_parse.parse_nested("rows[][id]=a&rows[][id]=b")
// rows.rows[0].id -> "a"
// rows.rows[1].id -> "b"
```

### `merge_params(base, overlay, options)`

Merges two parameter collections and returns a record. Each argument may be a
record, an ordered pair list, a query string, a list of records/query strings,
or `nothing`. A list of collections is folded from left to right, so later
collections win.

Records are merged deeply. Values in `overlay` replace values with the same name
in `base`; keys from `base` keep their order and new keys are appended in
`overlay` order. List values are replaced rather than concatenated. Query
strings and pair lists use the same bracket notation as `parse_nested`, and
repeated keys inside a single collection become lists (for example,
`merge_params("a=1&a=2", {})` gives `a` as `["1", "2"]`). The
`max_array_index` option is accepted here as well.

```redblue
set merged to web_qs_parse.merge_params(
    {user: {name: "Ada", role: "admin"}},
    "?user[role]=user&user[city]=London")
// merged.user.name -> "Ada"
// merged.user.role -> "user"
// merged.user.city -> "London"

set combined to web_qs_parse.merge_params([{a: "1", b: "2"}, "?b=20&c=3"])
// combined.a -> "1"
// combined.b -> "20"
// combined.c -> "3"
```

## Errors

Invalid input raises a catchable Redblue runtime error. This includes non-text
query strings, invalid percent escapes, invalid UTF-8 produced by valid percent
escapes such as `%FF`, array indices larger than `max_array_index`, malformed
parameter lists, pair items that are not exactly a key and a value, non-scalar
pair keys, non-text separators, a non-whole or negative `max_array_index`, and
non-text parameter collections. Use `try`/`catch` when the input is untrusted.

## Attribution

`application/x-www-form-urlencoded` and `parse_qs` semantics are modeled on
Python `urllib.parse` (PSF-2.0). Bracket nesting is modeled on Node.js `qs`
(BSD-3-Clause) and PHP `parse_str` (PHP-3.01). Query construction is modeled on
Go `net/url` (BSD-3-Clause) and the WHATWG URL Standard. The implementation is
original pure Redblue.

## Slice 2 hardening

`src/web_qs_parse.rbl` is the canonical entry point and `src/web_qs_parse.rb`
remains as a byte-for-byte mirror for existing callers. Hardening keeps the
public API and documented valid-input behavior unchanged while adding:

- strict parameter-pair arity and scalar key validation in `stringify_qs` and
  `merge_params`, including explicit `nothing` keys in `{key, value}` records;
- text-only `separator` validation, checked before empty or fragment-only input
  is short-circuited, with an empty separator falling back to `"&"`;
- whole-number validation for `max_array_index` (negative, fractional, boolean,
  and non-numeric values raise catchable errors);
- package-prefixed errors when percent-decoded bytes are not valid UTF-8.

## Slice 3 hardening

Slice 3 keeps the public API, documented valid-input behavior, and every
existing test intact while tightening consistency and filling remaining
round-trip gaps:

- `separator` validation now runs for every input shape, including `nothing`,
  records, and pair lists, not only non-empty query text. A text separator of
  `""` still falls back to `"&"`; a non-text separator always raises a catchable
  package error.
- Sparse lists promoted to records (for example `a[1]=x&a[b]=y`) no longer
  materialize padding holes as explicit empty values. Only real entries become
  numeric record keys, so parse/build/parse preserves the surviving positions.
- Pair records are recognized only when their fields are `key` and an optional
  `value`. A record such as `{key: ..., extra: ...}` is treated as an ordinary
  collection instead of silently dropping the extra fields.
- Empty nested collections, such as `[[]]` or `[[], {a: "1"}]`, are accepted and
  ignored by `stringify_qs` and `merge_params` instead of failing as ambiguous
  pair/collection lists.
- Text between bracket segments is treated as structural noise, so
  `a[b]c[d]=1` parses as `a[b][d]` like Node.js `qs`, and trailing text after
  the final bracket is ignored. Bracket text without any closing `]` remains a
  literal part of the key name.
- The canonical `src/web_qs_parse.rbl`, its `.rb` mirror, and the module
  symlinks resolve to the same implementation.

## Tests

```sh
rb test packages/web_qs_parse/tests/web_qs_parse_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice2_autoremediation_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice2_edge_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice2_hardening_extra_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice2_hardening_regression_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice2_malformed_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice2_sparse_oracle_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice2_spec_compliance_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice2_stress_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice3_edge_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice3_malformed_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice3_spec_compliance_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice3_stress_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice3_realworld_hardening_test.rbl
rb test packages/web_qs_parse/tests/web_qs_parse_slice3_separator_collections_test.rbl
```
