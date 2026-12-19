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

Malformed ports, out-of-range ports, malformed IP literals (IPv6, embedded IPv4, and IPvFuture), unclosed IPv6 brackets, and non-text input are rejected with a catchable runtime failure. IPv6 zone identifiers are not supported: any `%` inside a bracketed IPv6 or IPvFuture literal is rejected, including RFC 6874 `%25` zone separators. Incomplete or non-hex percent escapes in user-info, path, query, or fragment are rejected. Decoded path, query, and fragment data is validated strictly by both `parse_uri` and `format_uri`: invalid UTF-8 escapes, C0/DEL/C1 controls, Unicode format/bidi controls, line/paragraph separators, and noncharacters are rejected fail-closed, including double/multi-encoded controls such as `%2500` in path, fragment, or user-info layers, while ordinary percent-encoded printable Unicode and spaces remain valid. Encoded dot-segment traversal in paths, queries, or user-info (for example `%2E%2E` or `..%2F..`) is rejected fail-closed instead of being folded, while literal dot segments remain parseable and normalizable. Hierarchical network schemes (`http`, `https`, `ws`, `wss`, `ftp`) require an explicit authority with a non-empty host: parser differentials such as `http:evil.com`, `http:/evil.com`, and `http:////evil.com` are rejected, as is any empty authority whose path begins with `//` (including `////`). Unicode compatibility/skeleton lookalikes for URI delimiters (for example fullwidth `／`, `：`, `＠`, `？`, `＃`, `．`, division/fraction slashes, and ideographic/small dots) are rejected as raw text and across percent-decode layers. Fragments stay opaque and permit percent-encoded punctuation such as `%60` while still rejecting controls and forbidden Unicode across decode layers. An empty-host authority (`//`) is valid only when it has no userinfo, port, or explicit port delimiter; `//:8080`, `//user@`, `http://user@/x`, and `http://:80/x` are rejected to prevent host confusion. Reg-name hosts also enforce DNS limits: at most 128 labels, 63 bytes per label, and 253 bytes total. Percent-encoded reg-name host bytes use the same allowlist as raw reg-name bytes: encoded controls, whitespace, reserved delimiters (`%00`, `%0A`, `%2F`, `%3A`, `%40`, `%5B`, `%5D`, `%5C`, `%23`, `%3F`, `%25`, `%7F`), and unwise punctuation (`%3C`, `%3E`, `%5E`, `%60`, `%7B`, `%7C`, `%7D`) are rejected so downstream decoders cannot reinterpret them. Reg-name hosts follow an explicit canonical host policy: trailing-dot hosts, empty labels (`example..com`), shorthand/legacy numeric hosts (`127.1`, `2130706433`, `0177.0.0.1`, `0x7f.0.0.1`), and numeric-looking non-IPv4 hosts (`example.123`, `1.2.3.999`, `1.2.3.4.5`) are rejected; only canonical dotted-quad IPv4 (`1.2.3.4`) and ordinary DNS-style reg-names are accepted. Raw spaces, control characters (C0, C1, DEL, Unicode format controls, and Unicode noncharacters), backslashes, and unwise delimiters (`<`, `>`, `"`, `{`, `}`, `|`, `^`, and a backtick) in user-info, path, query, or fragment are rejected too. Raw `#`, `[`, and `]` follow component-specific rules: raw `#` is always a structural delimiter and is rejected inside any component, including fragments (use `%23` for a literal number sign), while `[` and `]` are allowed in path, query, and fragment but rejected in user-info and raw host text. Raw `@` is rejected in user-info; use `%40` instead, although a single raw `@` remains valid in a path, query, or fragment. Percent-encoded `%40` and `%23` are RFC-legal inside user-info and remain accepted for compatibility, but downstream decoders that decode credentials again must treat them as potential delimiter characters; callers that need a strict credential policy should reject decoded `@`/`#` in user-info/user/password fields before forwarding them. Credential/authority consistency checks use ordinary structural equality and are explicitly not constant-time or suitable for protecting cryptographic secrets. Surrounding ASCII space, tab, carriage return, and line feed are trimmed before parsing; other boundary whitespace such as vertical tab, form feed, NBSP, U+1680, U+2000 through U+200A, U+202F, U+205F, U+2028, U+2029, and U+3000 is rejected rather than silently stripped, and the same Unicode whitespace is rejected when it appears inside a component. Reg-name hosts are percent-canonicalized with the same rules as `normalize_uri`, so a parsed host and a normalized host agree. Invalid UTF-8 percent-decoded sequences in queries are rejected fail-closed instead of being rewritten into ASCII `%NN` text, so an invalid byte escape can never alias a literal percent escape (such as `%FF` versus `%25FF`); malformed hex escapes are rejected too. URI text longer than 1,048,576 characters is rejected before parsing, as are queries longer than 1,048,576 characters or with more than 10,000 pairs.

`query_params` record keys are escaped injectively: an empty name becomes `%`, literal `%` and ASCII controls/DEL are escaped as `%XX`, and hostile structural names are fully hex-escaped. Diagnostic messages are bounded in length and attacker-controlled fragments are escaped. Structural escaping covers every name containing `_` or an upper-case ASCII letter, including all leading-underscore/dunder/private names such as `__proto__`, `__getattribute__`, `__setattr__`, `_fields`, and camel-case prototype members such as `toString` and `hasOwnProperty`, without relying on a dunder denylist. Bare runtime/prototype words (`constructor`, `prototype`, `keys`, `values`, `fields`, `field`, `href`, `key`, `length`, `split`, `join`, `lowercase`, `uppercase`, `trim`, `starts_with`, and the full current Redblue keyword/builtin/module vocabulary) are also fully escaped case-insensitively. New names containing `_` or uppercase letters are protected structurally even if they are not in any runtime vocabulary snapshot. Ordinary flat names such as `tag`, `q`, `k0`, `a-b`, `a.b`, and printable Unicode stay unchanged. Use `query_pairs` when the original decoded names are needed.

### `normalize_uri(uri_or_record)`

Applies RFC 3986 syntax-based normalization to a text URI or to a record returned by `parse_uri`:

- lowercases the scheme and host;
- canonicalizes percent-encoded reg-name hosts the same way as `parse_uri`, and applies the same canonical host policy (rejecting trailing dots, empty labels, and noncanonical numeric/IPv4-like hosts);
- removes the default port for `http`, `https`, `ftp`, `ws`, and `wss`;
- decodes percent-encoded unreserved characters and uppercases remaining escapes, except that percent-encoded dots in paths (`%2E`/`%2e`) stay encoded as `%2E` so normalization cannot create or remove dot segments that `parse_uri` still sees encoded (parse/normalize differential prevention);
- removes literal `.` and `..` path segments while preserving leading `../`, essential leading `./` segments, and trailing separators in relative paths, and clamps `..` at the root of rootless scheme paths; percent-encoded dot-segment traversal such as `%2E%2E` is rejected fail-closed rather than folded;
- preserves relative references that begin with an empty segment after parent removal by inserting a leading `.` segment, so `normalize_uri("a/..//evil")` returns `.//evil` and `normalize_uri("a/..///evil")` returns `.///evil` instead of becoming rooted;
- guards a normalized path that would begin with `//` when no authority is present by inserting a leading `.` segment, so `normalize_uri("urn:/a/..//x")` returns `urn:/.//x` and reparsing cannot mistake the path for an authority;
- guards a relative path whose first segment would be read as a scheme after dot-segment removal, so `normalize_uri("a/../b:c")` returns `./b:c` and `normalize_uri("a/../http://evil")` returns `./http://evil` instead of becoming an absolute URI;
- applies the same forbidden raw character checks as `parse_uri`;

### `join_uri(base, reference)`

Resolves a URI reference against a base URI using RFC 3986 section 5.2, including authority replacement, query inheritance, fragment replacement, and dot-segment removal. Both arguments are parsed and validated; an empty base is no longer passed through verbatim. When the base has no scheme or authority, excess `..` segments are clamped at the root while preserving whether the base was rooted. Rooted relative bases retain their leading `/` after clamping, so `join_uri("/a", "../d")` returns `/d`; an empty rootless base resolves `join_uri("", "g")` to `g` and `join_uri("", "a/../b")` to `b`. Absolute reference paths preserve their leading `/` even when clamping `..` against a relative base (`join_uri("a/b", "/../x")` returns `/x`). When the resolved target has no authority but its path would begin with `//`, a leading `.` segment is inserted so the result cannot be reparsed with an unintended host; for example, `join_uri("urn:a", "/.//evil")` returns `urn:/.//evil`.

### `query_pairs(query)`

Decodes an `application/x-www-form-urlencoded` query into an ordered list of `[name, value]` pairs. A leading `?` is accepted, `+` becomes a space, duplicate names are preserved, bare names become empty values, and malformed percent escapes are rejected. The query text is validated against the same forbidden-character policy as `parse_uri` (raw controls, raw spaces, raw `#`, backslashes, and the unwise delimiters listed above are rejected before decoding), so `query_pairs(query)` and `parse_uri("?" + query).query_pairs` agree. Empty `&` components are omitted (for example `a=1&&b=2` yields `a=1` and `b=2`, matching WHATWG `URLSearchParams` and Python `parse_qsl`); `&&&` therefore yields an empty list, while `?&=&` yields one empty-name/empty-value pair. Percent-decoded sequences must be valid UTF-8; invalid byte escapes (for example `%FF`, `%C0%80`, `%E2%82`, or `%ED%A0%80`) are rejected fail-closed rather than rewritten as `%NN` text, so `%FF` cannot alias `%25FF`. This decoder remains permissive about valid decoded controls (such as `%00` or `%0D`) for compatibility. `query_pairs_strict` (and the decoded query validation in `parse_uri` and `format_uri`) recursively tracks embedded percent-encoding layers with a bounded pass limit and rejects controls, format/bidi characters, and noncharacters at every layer, including double- and triple-encoded payloads. `validate_decoded_query_component` checks an already-decoded value without re-decoding it. Both are only Unicode/control filters, not a filename/header/HTML/command boundary. Use `query_pairs_safe` or `validate_decoded_boundary_component` when decoded text will cross those boundaries; they additionally reject decoded path separators, traversal sequences, angle brackets, quotes, shell metacharacters, and other delimiter bytes across bounded decode layers. Queries longer than 1,048,576 characters or containing more than 10,000 pairs are rejected.

### `query_pairs_strict(query)`

Same as `query_pairs`, but additionally rejects any decoded name or value containing C0 controls, DEL, C1 controls, Unicode line/paragraph separators (U+2028, U+2029), bidi and format controls (such as U+200B through U+200F, U+202A through U+202E, U+2060 through U+206F, and U+FEFF), tag characters, or Unicode noncharacters, including when those payloads are hidden behind double/triple percent-encoding, failing with a catchable runtime failure while still allowing ordinary printable Unicode and safe single-decoded literal `%` text. This is a control/Unicode filter, not a filename/header/HTML/command boundary; use `query_pairs_safe` for that.

### `validate_decoded_query_component(value, component)`

Validates an already-decoded text component (for example a value obtained from `query_pairs`) and returns it unchanged when it contains no control or dangerous format/bidi/noncharacter code points rejected by `query_pairs_strict`; `component` is included in the diagnostic message on failure. It is a control/Unicode filter only; it does not reject decoded path separators, traversal, HTML, or shell delimiters and is not a filename/header/HTML/command boundary by itself.

### `validate_decoded_boundary_component(value, component)` and `query_pairs_safe(query)`

Recursive bounded boundary helpers for decoded text that may flow into filenames, headers, HTML, or commands. They reject the same controls/Unicode as `query_pairs_strict` plus decoded `/`, `\`, `<`, `>`, quotes, braces, pipes, carets, backticks, shell metacharacters, and `.`/`..` traversal sequences, including double/multi-encoded forms. `query_pairs_safe` applies this boundary to both names and values and returns the ordered `[name, value]` pairs.

### `format_uri(record)`

Serializes a record with the component fields used by `parse_uri` and validates it as a trust boundary. Supplied optional fields must be text (`port` must be text or an integer numeric value in `0..65535`); numbers, fractional or out-of-range numeric ports, booleans, non-finite floats, and records are rejected instead of stringified. Schemes are validated against RFC 3986 and lowercased; hosts are validated and canonicalized (reg-name hosts are lowercased and percent-canonicalized, and bracketed IP literals must end at their closing `]` and contain no `%`); ports are validated and emitted in canonical numeric form; and a `password` without a `username` is refused instead of silently dropped. Paths, queries, fragments, and credentials are checked for forbidden characters, malformed percent escapes, double-encoded controls, percent-encoded credential delimiters (`%2F`, `%3F`, and disallowed `%3A`), and strict decoded control/bidi/noncharacter payloads, and each supplied component is bounded by the same URI/query length limits and query pair/separator limits as parsing (queries with more than 10,000 pairs or separators are refused, and raw `#` is rejected in fragments as well as in other components). Host label, IPv6 literal, and path segment counts are also bounded before splitting to prevent resource amplification on hostile delimiter runs. Component fields that would synthesize an empty-host authority with userinfo or a port (for example `{username: "u", path: "/"}`, `{port: 80, path: "/"}`, or `{authority: ":8080", path: "/"}`) are refused. When `username`, `userinfo`, `host`, and `port` are all `nothing`, the raw `authority` field is parsed, validated, and serialized in canonical form (lowercase/percent-canonical host and numeric port), so `format_uri({authority: "EXAMPLE.COM:080", path: "/"})` yields `//example.com:80/`. When both `authority` and component fields are supplied, the canonical authority form of the components must agree with the canonicalized `authority` or the call is refused as a conflict, and conflicting `userinfo` versus `username`/`password` combinations are refused instead of one silently overriding another; the individual component fields are serialized. If no authority is serialized and the path begins with `//`, a leading `.` segment is inserted so the path cannot be reparsed as an authority. If no scheme or authority is serialized and the first path segment would be read as a scheme, a leading `./` is inserted so the path cannot be reparsed as an absolute URI. Hierarchical schemes (`http`, `https`, `ws`, `wss`, `ftp`) require an authority with a non-empty host, and an empty authority cannot serialize a path beginning with `//`. Records returned by `parse_uri` round-trip through `format_uri`. Credential delimiter validation runs early in both `parse_uri` and `format_uri` using the same validator (encoded `/`, `?`, and disallowed `:` are rejected immediately); decoded `%40`/`%23` remain permitted in credentials as documented above.

## License

MIT. See `rb.toml` for upstream attribution.
