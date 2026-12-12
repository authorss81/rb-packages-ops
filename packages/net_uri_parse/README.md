# net_uri_parse

Pure Redblue RFC 3986 URI parsing, normalization, reference joining, and query decoding.

## Install

```toml
[dependencies]
net_uri_parse = "0.1.0"
```

## Usage

```redblue
import net_uri_parse as URI

set parsed to URI.parse_uri("HTTPS://user:pw@Example.COM:443/a/./b/../c?x=1&y=two#top")
expect parsed.scheme to be "https"
expect parsed.host to be "example.com"
expect parsed.path to be "/a/./b/../c"

expect URI.normalize_uri("HTTPS://Example.COM:443/a/./b/../c?x=%41") to be "https://example.com/a/c?x=A"
expect URI.join_uri("http://a/b/c/d;p?q", "../g?x=1") to be "http://a/b/g?x=1"
expect URI.query_pairs("?tag=red&tag=blue&q=hello+world") to be [["tag", "red"], ["tag", "blue"], ["q", "hello world"]]
```

## API

### `parse_uri(uri)`

Parses a URI reference into a record with these fields:

| Field | Meaning |
| --- | --- |
| `scheme` | Lowercase scheme, or `nothing` |
| `authority` | Raw authority, or `nothing` when no `//` was present |
| `userinfo` | Raw user-info component, or `nothing` |
| `username` | User name portion of user-info, or `nothing` |
| `password` | Password portion of user-info, or `nothing` |
| `host` | Lowercase host, with IPv6 brackets preserved, or `nothing` |
| `port` | Numeric port in `0..65535`, or `nothing` |
| `path` | Path component (may be empty) |
| `query` | Query without the leading `?`, or `nothing` |
| `fragment` | Fragment without the leading `#`, or `nothing` |
| `query_params` | Record of decoded query names to their last value |
| `query_pairs` | Ordered list of decoded `[name, value]` pairs |
| `href` | Re-serialized URI |

Malformed ports, out-of-range ports, malformed IP literals (IPv6, embedded IPv4, zone identifiers, and IPvFuture), unclosed IPv6 brackets, and non-text input are rejected with a catchable runtime failure. IPv6 zone identifiers require the RFC 6874 `%25` separator followed by one or more unreserved characters or percent-encoded octets, and incomplete or non-hex percent escapes in user-info, path, query, or fragment are rejected. Raw spaces, control characters (C0, C1, DEL, Unicode format controls, and Unicode noncharacters), backslashes, and unwise delimiters (`<`, `>`, `"`, `{`, `}`, `|`, `^`, and a backtick) in user-info, path, query, or fragment are rejected too. Raw `#`, `[`, and `]` are rejected outside their structural roles. Raw `@` is rejected in user-info; use `%40` instead, although a single raw `@` remains valid in a path, query, or fragment. Surrounding ASCII space, tab, carriage return, and line feed are trimmed before parsing; other boundary whitespace such as vertical tab, form feed, NBSP, U+1680, U+2000 through U+200A, U+202F, U+205F, U+2028, U+2029, and U+3000 is rejected rather than silently stripped, and the same Unicode whitespace is rejected when it appears inside a component. Reg-name hosts are percent-canonicalized with the same rules as `normalize_uri`, so a parsed host and a normalized host agree. Invalid UTF-8 percent escapes in decoded query names and values are replaced with U+FFFD instead of failing; malformed hex escapes are still rejected.

### `normalize_uri(uri_or_record)`

Applies RFC 3986 syntax-based normalization to a text URI or to a record returned by `parse_uri`:

- lowercases the scheme and host;
- canonicalizes percent-encoded reg-name hosts the same way as `parse_uri`;
- removes the default port for `http`, `https`, `ftp`, `ws`, and `wss`;
- decodes percent-encoded unreserved characters and uppercases remaining escapes;
- removes `.` and `..` path segments while preserving leading `../`, essential leading `./` segments, and trailing separators in relative paths, and clamps `..` at the root of rootless scheme paths;
- guards a normalized path that would begin with `//` when no authority is present by inserting a leading `.` segment, so `normalize_uri("urn:/a/..//x")` returns `urn:/.//x` and reparsing cannot mistake the path for an authority;
- guards a relative path whose first segment would be read as a scheme after dot-segment removal, so `normalize_uri("a/../b:c")` returns `./b:c` and `normalize_uri("a/../http://evil")` returns `./http://evil` instead of becoming an absolute URI;
- applies the same forbidden raw character checks as `parse_uri`;

### `join_uri(base, reference)`

Resolves a URI reference against a base URI using RFC 3986 section 5.2, including authority replacement, query inheritance, fragment replacement, and dot-segment removal. Both arguments are parsed and validated; an empty base is no longer passed through verbatim. When the base has no scheme or authority, excess `..` segments are clamped at the root. If no parent segment remains, the result uses `/` (for example, `join_uri("", "a/../b")` returns `/b`). Rooted relative bases retain their leading `/` after clamping, so `join_uri("/a", "../d")` returns `/d`. When the resolved target has no authority but its path would begin with `//`, a leading `.` segment is inserted so the result cannot be reparsed with an unintended host; for example, `join_uri("urn:a", "/.//evil")` returns `urn:/.//evil`.

### `query_pairs(query)`

Decodes an `application/x-www-form-urlencoded` query into an ordered list of `[name, value]` pairs. A leading `?` is accepted, `+` becomes a space, duplicate names are preserved, bare names become empty values, and malformed percent escapes are rejected. Validly formatted escapes that do not form valid UTF-8 are decoded lossily with U+FFFD replacement characters.

### `format_uri(record)`

Serializes a record with the component fields used by `parse_uri`. This is a formatter, not a validator or sanitizer: callers are responsible for supplying well-formed fields, and malformed records may produce malformed URIs. When `username`, `userinfo`, `host`, and `port` are all `nothing`, the raw `authority` field is serialized as-is; otherwise the individual component fields take precedence. If no authority is serialized and the path begins with `//`, a leading `.` segment is inserted so the path cannot be reparsed as an authority. If no scheme or authority is serialized and the first path segment would be read as a scheme, a leading `./` is inserted so the path cannot be reparsed as an absolute URI. Records returned by `parse_uri` round-trip through `format_uri`.

## License

MIT. See `rb.toml` for upstream attribution.
