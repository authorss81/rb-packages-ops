# net_query_string

Pure Redblue query string parsing and serialization. The package decodes
`application/x-www-form-urlencoded` text into deterministically ordered records,
preserves duplicate keys as arrays, understands bracket notation for nested
objects and arrays, and serializes records back to canonical query text.

The implementation is original pure Redblue. It performs no FFI, filesystem,
network, or host-language calls.

## Import

```redblue
import net_query_string
```

## API

### `parse_query(query, options)`

Parses a query string into a record. Keys keep their first encounter order and
duplicate names become arrays in encounter order. A leading `?` is accepted, an
unescaped `#` starts a fragment and is ignored, `+` becomes a space, and empty
`&` segments are skipped.

Bracket forms include `name`, `name[]`, `name[index]`, `name[key]`, and mixed
chains such as `user[address][city]`. Empty or numeric brackets build arrays;
named brackets build nested records.

```redblue
set parsed to net_query_string.parse_query("a=1&a=2&b=x+y")
// parsed.a -> ["1", "2"]
// parsed.b -> "x y"

set nested to net_query_string.parse_query("user[name]=Ada&user[address][city]=Paris")
// nested.user.name          -> "Ada"
// nested.user.address.city  -> "Paris"
```

Options is an optional record:

- `keep_blank_values` keeps empty values. Defaults to `yes`.
- `separator` changes the pair separator. Defaults to `"&"`.
- `max_depth` caps bracket nesting. Defaults to `16`.
- `max_keys` caps parsed pairs and path segments. Defaults to `1024`.
- `max_array_index` caps the largest array index that may be allocated. Defaults
  to `10000`.

Malformed input never panics. The parser returns a typed error record instead:

```redblue
set bad to net_query_string.parse_query("%ZZ=1")
// bad.ok          -> no
// bad.error_code  -> "MalformedEscape"
// bad.error_type  -> "MalformedEscape"
```

Other typed codes include `InvalidInput`, `InvalidUtf8`, `DepthLimit`,
`KeyLimit`, and `ArrayIndexLimit`.

Keys named `__proto__`, `constructor`, or `prototype` are rejected at every
bracket depth, including `__proto__[polluted]=1`. They never become map entries
or executable object properties.

### `stringify_query(input, options)`

Builds query text from a record, a `[key, value]` pair list, a `{key, value}`
record list, an existing query string, or `nothing`. Unreserved bytes are kept,
spaces become `+`, all other bytes use uppercase percent escapes, and scalar
sentinel values are rendered deterministically: `nothing` becomes an empty
value, `yes` becomes `true`, and `no` becomes `false`.

Array values expand into repeated keys in array order. Nested records use
percent-encoded bracket notation. Forbidden keys are skipped.

```redblue
net_query_string.stringify_query({tag: ["red", "blue"], q: "x y"})
// "tag=red&tag=blue&q=x+y"

net_query_string.stringify_query({user: {name: "Ada Lovelace"}})
// "user%5Bname%5D=Ada+Lovelace"
```

Options include `sort` (default `no`), `indices` (default `no`), `separator`,
and `max_depth`. For canonical inputs, `stringify_query(parse_query(text))` is
stable and idempotent.

### `parse_pair(pair, options)`

Decodes exactly one pair given as text, a two-item list, or a `{key, value}`
record. Success returns a record with `key` and `value`; malformed escapes and
forbidden keys return typed errors.

### `decode_component(value)` and `encode_component(value)`

Decode and encode a single form component. Decoding maps `+` to a space and
validates `%HH` escapes. Encoding maps spaces to `+` and percent-encodes all
reserved bytes. Malformed decoding returns a `MalformedEscape` error record.

### `merge_queries(base, overlay, options)`

Converts both arguments to ordered query maps and deeply merges them. Later
records win, nested records merge recursively, arrays are replaced, and new keys
append in overlay order. Query strings, pair lists, records, and `nothing` are
accepted. Forbidden keys in either side are ignored.

```redblue
set merged to net_query_string.merge_queries("a=1&b=2", {b: "3", c: "4"})
// merged.a -> "1"
// merged.b -> "3"
// merged.c -> "4"
```

## Tests

```sh
rb test tests/net_query_string_test.rbl
```
