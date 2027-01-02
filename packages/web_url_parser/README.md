# web_url_parser

A pure Redblue URL and query-string parser and builder. It splits browser-style
URL components, encodes and decodes `application/x-www-form-urlencoded` query
strings, and resolves references against an absolute base URL using the
RFC 3986 path rules.

No capabilities, filesystem access, network access, or host-language calls are
required.

## Import

```redblue
import web_url_parser
```

The package ships `modules/web_url_parser.rb`, which resolves `import
web_url_parser` when tests or programs run from the package root.

## API

### `parse(raw)`

Parses a URL and returns a record with these fields:

| Field | Meaning |
| --- | --- |
| `scheme` | Lowercase scheme, or `nothing` when absent |
| `username` | Userinfo name, or `nothing` when absent |
| `password` | Userinfo password, or `nothing` when absent |
| `host` | Lowercase host, `""` for an empty authority, or `nothing` when absent |
| `port` | Numeric port in `0..65535`, or `nothing` when absent |
| `path` | Path text, possibly empty |
| `query` | Query text without `?`, or `nothing` when absent |
| `fragment` | Fragment text without `#`, or `nothing` when absent |
| `href` | The URL rebuilt with `format` |

Parsing distinguishes a missing component from a present-but-empty one:
`https://example.com/path?#` has `query` and `fragment` both set to `""`.
Surrounding whitespace is trimmed. The scheme and host are lowercased; the
userinfo, path, query, and fragment text is otherwise preserved. IPv6 hosts keep
their enclosing brackets. A numeric port is stored as a number.

```redblue
set url to web_url_parser.parse("HTTPS://User:pw@Example.COM:8443/a/b?x=1#top")
// url.scheme   -> "https"
// url.host     -> "example.com"
// url.port     -> 8443
// url.query    -> "x=1"
// url.href     -> "https://User:pw@example.com:8443/a/b?x=1#top"
```

### `format(parts)`

Builds a URL from a record in the shape `parse` returns. Missing fields are
omitted; empty fields are kept. A query supplied as a record or list of pairs is
encoded with `encode_query`.

```redblue
set url to web_url_parser.format({
    scheme: "https",
    host: "example.com",
    path: "/search",
    query: {q: "a b"}
})
// "https://example.com/search?q=a+b"
```

### `encode_query(input)`

Encodes a record, a list of `[key, value]` pairs, or a list of
`{key: ..., value: ...}` records. The result is `key=value` pairs joined by `&`.
Spaces become `+`; unreserved bytes are kept; every other byte is percent-encoded
as uppercase hexadecimal. A list value is expanded into one pair per item, and a
`nothing` value becomes an empty value.

```redblue
web_url_parser.encode_query({q: "hello world", tag: ["red", "blue"]})
// "q=hello+world&tag=red&tag=blue"
```

### `decode_query(query)`

Decodes a query string into a record whose fields are the decoded names.
Missing `=` means an empty value, `+` becomes a space, and duplicate names keep
the last value. Empty separators are ignored.

```redblue
set query to web_url_parser.decode_query("q=hello+world&name=caf%C3%A9")
// query.q    -> "hello world"
// query.name -> "café"
```

### `resolve(base, reference)`

Resolves `reference` against an absolute `base` and returns the absolute URL as
text. It handles absolute references, scheme-relative references, query-only and
fragment-only references, path merging, and `.`/`..` segment removal. The base
must include a scheme.

```redblue
web_url_parser.resolve("http://a/b/c/d;p?q", "../g?x=1")
// "http://a/b/g?x=1"
```

## Errors

Invalid input raises a catchable Redblue runtime error: non-text URLs, malformed
or out-of-range ports, unclosed IPv6 brackets, invalid percent escapes, and
query values that are neither records nor pair lists. Use `try`/`catch` when the
input is untrusted.

## Scope

The package does not perform IDNA/punycode conversion, default-port removal, or
automatic percent-encoding of the path and userinfo. `parse` keeps those
components as text; `encode_query` and `decode_query` handle form encoding
explicitly.

## Tests

Run from the package directory so the module search path finds
`modules/web_url_parser.rb`:

```sh
rb test tests/web_url_parser_test.rb
```
