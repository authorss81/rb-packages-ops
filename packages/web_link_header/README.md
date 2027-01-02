# web_link_header

A pure Redblue RFC 8288 Link header parser and serializer. It parses and writes
`Link` headers, looks up relation types, reads arbitrary parameters, and
resolves relative link targets against an absolute base URL. There are no host
language calls, filesystem access, network access, or FFI shims.

## Import

```redblue
import web_link_header as L
```

## API

### `parse_link_header(header)`

Parses a Link header into a list of link records. A leading `Link:` field name
is accepted. Each record has `uri` (also available as `href`), `rel`, `rels`,
`title`, `type`, and `params`. `params` preserves every parameter in order,
including duplicates, as `{name, value, bare}` records.

Commas inside quoted strings and angle-bracket URI references do not split
entries. Duplicate relation values are retained in `rels`; multiple `rel`
parameters are joined with a space in `rel`.

```redblue
set links to L.parse_link_header("<https://a/x>; rel=\"next\", </b>; rel=prev")
// length(links) => 2
// links[0].uri  => "https://a/x"
// links[1].uri  => "/b"
```

Malformed angle brackets, unterminated quotes, invalid percent escapes,
double-encoded traversal escapes, dot segments carrying matrix parameters
(`.;x`, `..;x`, including `%3b` forms), dangerous URI schemes (`javascript:`,
`data:`, `file:`, `blob:`, `vbscript:`, and similar script/document schemes),
and CR/LF/NUL header injection raise a catchable Redblue runtime error. RFC-valid
literal `%25` escapes are accepted and preserved.

### `format_link_header(links, base)`

Serializes one link record or a list of link records. Values are emitted as
tokens when safe and quoted with backslash escaping otherwise. An optional base
URL resolves relative URIs before writing; `nothing` or an empty string base
means no resolution. Injection characters, invalid percent escapes, matrix-parameter
dot segments, and dangerous URI schemes are rejected. A record carrying only
`rels` (or `rels` alongside `rel`) formats its relation list losslessly;
inconsistent `rel`/`rels` pairs are rejected. Bare parameters (`bare: yes`)
must not carry a non-empty value. A non-empty base URL is syntax-validated even
when formatting an empty or `nothing` link list.

```redblue
L.format_link_header(links)
// "<https://a/x>; rel=next, </b>; rel=prev"
```

### `find_link_by_rel(links, rel)`

Returns every link whose `rel` carries the requested relation type. Matching is
case-insensitive and handles space-separated relation lists.

### `has_link_rel(links, rel)`

Returns `yes` when any link carries the relation, otherwise `no`.

### `get_link_param(link, name, fallback)`

Reads one parameter from a link record (or the first link of a header string).
Parameter names are matched case-insensitively. The optional fallback is
returned when the parameter is absent; an explicitly present empty `rel`,
`title`, or `type` field returns the empty string.

### `resolve_link_url(link, base)`

Resolves a link record or URI text against an absolute base URL using RFC 3986
section 5.2. It handles relative paths, absolute paths, network-path
references, queries, fragments, and `.`/`..` segments.

```redblue
L.resolve_link_url("</c?x=1#top>", "https://example.com/a/b/")
// "https://example.com/a/c?x=1#top"
```

## Notes

Behaviour is modelled on the npm `http-link-header` package (MIT) and the
RFC 8288 Web Linking specification. The implementation is original pure
Redblue.
