# web_cookie_parse

A pure Redblue HTTP cookie parser and `Set-Cookie` serializer. It reads request
`Cookie` headers, builds response `Set-Cookie` values, and parses the attributes
on response cookies.

No capabilities, filesystem access, network access, or host-language calls are
required.

## Import

```redblue
import web_cookie_parse
```

The package ships `modules/web_cookie_parse.rb`, which resolves
`import web_cookie_parse` when tests or programs run from the package root.

## API

### `parse_cookie_header(header)`

Parses a request `Cookie` header into a record whose fields are the cookie
names. An optional `Cookie:` label is removed, surrounding whitespace is
trimmed, and a value wrapped in double quotes loses its quotes and backslash
escapes. Entries without `=` or without a name are ignored, as are `$`-prefixed
reserved entries. A `Set-Cookie:` line is accepted and only its first
`name=value` pair is read, so its attributes are not mistaken for cookies.

Multiple `Cookie` header lines may be passed as a list and are joined in order.
When a name occurs more than once, the default compatibility policy keeps the
last valid value (while preserving first-seen key position). Browsers send
more-specific-path cookies first and Go's `net/http.Request.Cookie` returns the
first match, so auth-sensitive callers should prefer
`parse_cookie_header_first_wins(header)`, which keeps the first valid value for
each name and preserves first-seen key position. Non-text and empty headers
produce an empty record.

```redblue
set cookies to web_cookie_parse.parse_cookie_header("Cookie: session=abc123; theme=dark")
cookies.session   // "abc123"
cookies.theme     // "dark"
keys(cookies)     // ["session", "theme"]
```

### `serialize_cookie(name, value, options)`

Builds a `Set-Cookie` value from a name, a value, and an options record. Pass an
empty record or `nothing` when there are no attributes. Attribute names accept
snake_case and common camelCase spellings. It may also be called with a single
cookie record containing `name`, `value`, and attribute fields.

Cookie names are normalized to RFC 6265 tokens. Control bytes, NUL, CR, LF,
semicolons, double quotes, backslashes, commas, and non-ASCII bytes in values
are percent-encoded before anything is emitted, so serialized values never
contain raw control characters or injected attributes. A literal space is kept
as-is and the whole value is then double-quoted. Percent escapes are never
decoded by this package: a literal `%` in a value is kept as `%` (so `%25`
round-trips unchanged as `%25`), and consumers must never percent-decode values
from these headers before forwarding them. `serialize_cookie` followed by
`parse_set_cookie` round-trips ordinary ASCII values. Pass `raw: yes` to write a
value without automatic quoting; spaces and every other non-cookie-octet byte
are percent-encoded. A name that normalizes to an empty token (including an
empty or `nothing` name) produces an empty string instead of an invalid
`=value` header.

`Path`, `Domain`, `Expires`, `Max-Age`, and explicit attributes are likewise
sanitized: `;`, CR, LF, other control bytes, and non-ASCII bytes are
percent-encoded, and an invalid `Max-Age` is omitted. `SameSite` and `Priority`
only accept their documented values; anything else is omitted rather than
echoed into the header.

Supported options:

| Option | Output |
| --- | --- |
| `path` | `Path=...` |
| `domain` | `Domain=...` |
| `expires` | `Expires=...` (already-formatted date text) |
| `max_age` | `Max-Age=...` |
| `same_site` | `SameSite=Strict`, `Lax`, or `None` |
| `secure` | `Secure` when truthy |
| `http_only` | `HttpOnly` when truthy |
| `partitioned` | `Partitioned` when truthy (also emits `Secure`) |
| `priority` | `Priority=Low`, `Medium`, or `High` |
| `attributes` | Extra attribute strings, pairs, or a record appended in order |
| `raw` | Write the value without automatic quoting |

A truthy flag is `yes`, `"yes"`, `"true"`, `"1"`, `"on"`, a plain decimal
numeric text, or a nonzero number; hexadecimal, exponent, and non-finite text
are not truthy. A `SameSite` or `priority` value is matched case-insensitively
and written in canonical case. `SameSite=None` and `Partitioned` always emit
`Secure`, even when `secure` is false, because browsers reject them without
it. Empty, `nothing`, and disabled attributes are omitted.

Attributes are emitted in this order: `Path`, `Domain`, `Expires`, `Max-Age`,
`SameSite`, `Secure`, `HttpOnly`, `Partitioned`, `Priority`, then explicit
`attributes`.

```redblue
web_cookie_parse.serialize_cookie("session", "abc", {
    path: "/app",
    max_age: 3600,
    same_site: "lax",
    secure: yes,
    http_only: yes
})
// "session=abc; Path=/app; Max-Age=3600; SameSite=Lax; Secure; HttpOnly"
```

`format_set_cookie(name, value, options)` is an alias kept for compatibility
with the earlier `web_cookie` package.

### `parse_set_cookie(header)`

Parses one `Set-Cookie` value into a record with these fields:

| Field | Meaning |
| --- | --- |
| `name` | cookie name |
| `value` | unquoted cookie value |
| `path`, `domain`, `expires` | attribute text, or `nothing` when absent |
| `max_age`, `same_site`, `priority` | attribute text, or `nothing` when absent |
| `secure`, `http_only`, `partitioned` | `yes` or `no` |
| `attributes` | record of the attributes that were present |

Unknown attributes are kept in `attributes` under a normalized snake_case key;
distinct unknown spellings that would collide are preserved under injective
suffixed keys instead of being silently dropped. `Partitioned` is kept only
when `Secure` is also observed, and `SameSite=None` without an observed
`Secure` is omitted rather than reporting a fabricated `Secure` attribute;
structured record attributes follow the same rule. An optional `Set-Cookie:`
label is removed. Headers without `=` or with an empty name are invalid and
produce an empty cookie record with no attributes. Passing a list of header
values returns a list of cookie records.

```redblue
set cookie to web_cookie_parse.parse_set_cookie("Set-Cookie: sid=xyz; Path=/; Secure; HttpOnly")
cookie.name               // "sid"
cookie.value              // "xyz"
cookie.path               // "/"
cookie.secure             // yes
cookie.attributes.http_only // yes
```

### `cookie_attributes(source)`

Returns just the attribute record. `source` may be a labeled `Set-Cookie` value
or header with attributes (`"Set-Cookie: sid=xyz; Path=/; Secure"`), the record
returned by `parse_set_cookie`, a plain attribute record, a list of attribute
pairs, or a list of labeled header strings. Unlabeled text is ambiguous between
a cookie header and an attribute list, so it fails closed: if any unlabeled
segment contains `=` (for example `"Domain=evil.example; Path=/admin"`,
`"sid=xyz; Path=/"`, `"X-Custom=1; Path=/"`, or a nested `attributes` text
field), no attributes are returned. Bare flag-only unlabeled text such as
`"Secure; HttpOnly"` has no `name=value` pair and is accepted. `Cookie:`
request headers contribute no attributes because they contain cookies, not
attributes. A labeled `Set-Cookie:` header that contains only attributes keeps
its first known attribute instead of mistaking it for a cookie pair. Attribute
names are normalized to snake_case, so `HttpOnly`, `http-only`, and `http_only`
all become `http_only`; unknown names are normalized injectively so distinct
spellings do not overwrite each other.

```redblue
set attrs to web_cookie_parse.cookie_attributes("Set-Cookie: sid=xyz; Path=/; SameSite=None; Secure")
attrs.path       // "/"
attrs.same_site  // "None"
attrs.secure     // yes
```

### `get_cookie_value(source, name)`

Convenience lookup. `source` may be a raw header text, the record returned by
`parse_cookie_header`, or a record containing a `cookies` or `pairs` field.
Structured scalar values are canonicalized to trimmed text just like
`parse_cookie_header`, so numeric and boolean values are returned as `"0"`,
`"yes"`, or `"no"` rather than raw host types. Returns `nothing` when the
cookie is absent or its lookup key/value is malformed. A nested `cookies`
record is authoritative: if it contains the requested key but rejects the
value (or exhausts its budget), lookup fails closed with `nothing` instead of
falling through to `pairs`. `get_cookie_value_first_wins(source, name)` uses
the same browser/Go first-valid duplicate policy as
`parse_cookie_header_first_wins` across text, list, record, nested, and pair
sources.

## Hardening and edge cases

The parser is deliberately lenient with untrusted wire input and never raises
for malformed text; it returns empty records or drops invalid attributes.
Specific behaviours:

- A double quote opens a quoted value only when it is the first non-whitespace
  byte after `=`. Stray quotes inside an unquoted value are literal, so they
  cannot hide later cookies or attributes.
- Cookie names are case-sensitive. The default `parse_cookie_header` and
  `get_cookie_value` duplicate policy is last-valid-value-wins for compatibility
  with the legacy package; `parse_cookie_header_first_wins` and
  `get_cookie_value_first_wins` expose the browser/Go first-valid-match policy
  (more-specific-path request cookies arrive first). `$`
  reserved request entries are ignored, while `$` bytes inside values survive.
- Headers longer than 131,072 characters are rejected entirely. Parsing also
  caps a header at 32,768 cookies and each Set-Cookie at 1,024 attributes;
  names over 1,024 characters and values over 65,536 characters are dropped.
  Serialization omits individual `Path`, `Domain`, `Expires`, or extra attribute
  values longer than 16,384 characters, in textual, pair, record, and option
  record forms. Structured attribute entries whose `name` and `key` aliases
  disagree are dropped, a `nothing` alias falls through to the concrete one,
  and an ambiguous alias mentioning `Domain` still disqualifies `__Host-`.
- Empty headers, attribute-only Set-Cookie text, non-text list entries, and
  headers without `=` produce empty records. A request `Cookie:` label is never
  parsed as a Set-Cookie value.
- Parsed `Max-Age` must be an integer with an optional leading `-`; invalid
  values are omitted. `SameSite` and `Priority` accept only their documented
  values, are canonicalised, and are omitted when invalid. Flag words and enum
  values reject non-OWS edge whitespace (including NBSP and Unicode spaces)
  consistently with adjacent name/path/domain guards instead of silently
  trimming and accepting it.
- Empty `Path`, `Domain`, `Expires`, `Max-Age`, `SameSite`, and `Priority`
  attributes are dropped on parse. A bare `Path`, `Domain`, or `Expires`
  attribute name with no `=` is likewise ignored instead of raising. Unknown
  empty attributes are retained.
- `serialize_cookie` trims the name and textual `Path`/`Domain`/`Expires`,
  omits whitespace-only values, validates textual extra attributes, and stops
  textual extras from duplicating an explicitly emitted option. Repeated extras
  keep the first valid value for a key, and explicit options take precedence.
  Bare value-required extras are omitted; bare flags and unknown extension
  tokens are kept.
- Structured attribute sources (records, `{name, value}` entries, and
  `[name, value]` pairs) are validated like wire text: invalid `Max-Age`,
  `SameSite`, and `Priority` values and blank `Path`/`Domain`/`Expires` values
  are dropped, flags become `yes`/`no`, and invalid entries do not consume the
  1,024-attribute cap. `parse_set_cookie` canonicalises structured `SameSite`
  and `Priority` spellings; `cookie_attributes` validates them but preserves a
  valid `Priority` spelling.
- A malformed pair in a `pairs` list is skipped when the same name has an
  earlier or later real value, and nested lists inside a header list are
  ignored without discarding the surrounding headers.
- Header labels are exact `Cookie:` / `Set-Cookie:` tokens (case-insensitive)
  with no whitespace before the colon; `Cookie : x` is not treated as a labeled
  request header.
- Labeled request `Cookie:` lines do not use quote/escape semantics, so a
  DQUOTE cannot hide a semicolon-separated cookie from a downstream server;
  quoted and escaped values remain supported for `Set-Cookie` and legacy
  unlabeled inputs.
- Wire values and structured values reject C0 controls, DEL, Unicode line and
  paragraph separators (NEL, U+2028, U+2029), semicolons, quotes, and
  backslashes; structured cookie/attribute values also reject commas and
  non-ASCII bytes. `get_cookie_value` applies the same structured value rules
  and trims record keys like structured parsing does.
- Cookie-prefix and `Partitioned` checks use wire-observed attributes without
  auto-repair: `SameSite=None` cannot satisfy `__Secure-`/`__Host-` on its own,
  any observed `Domain` (even empty or malformed) disqualifies `__Host-`, and
  parsed wire or structured `Partitioned` without `Secure` is dropped. Parsed
  `SameSite=None` without observed `Secure` is also omitted instead of
  fabricating `Secure`; serialization adds `Secure` whenever `Partitioned` or
  `SameSite=None` is emitted.
- Malformed or oversized attribute text inside attribute lists and nested
  `attributes` containers fails closed for the whole call instead of silently
  dropping security-relevant attributes and returning a partial record.
- Bare value-required known extras (`Path`, `Domain`, `Expires`, `Max-Age`,
  `SameSite`, `Priority`) fail closed instead of silently disappearing, while
  flags and unknown extension tokens remain valid. Requested options made only
  of forbidden control bytes (`CR`, `LF`, `VT`, `FF`) fail closed. Oversized raw names are rejected before trimming, and the
  raw-node budget is an immutable per-call state threaded explicitly through
  parser phases (no module-global counters), so repeated aliases cannot multiply
  traversal work and interleaved/re-entrant calls cannot reset or corrupt each
  other. Every cookie-count overflow path (single header, header list,
  Set-Cookie list, and structured record) fails closed and returns an empty
  result; exact-cap inputs are still accepted.
- Oversized text is rejected by character count before `bytes.from_text` or
  byte-list materialisation on every list, record, and guard path, so a single
  multi-megabyte item cannot force a large allocation before the 1 MiB total
  input budget applies.
- Record-form `serialize_cookie` merges record, nested `options`, and explicit
  option layers and fails closed on conflicting concrete values.
- Raw input byte accounting uses a bounded iterative node budget so aliased or
  deeply nested containers cannot cause fan-out work, while deeply nested but
  small containers drop only the invalid attribute rather than rejecting the
  whole record. A single header, list, or attribute source that overflows the
  byte or cookie count caps fails closed instead of returning a partial record,
  and attribute maps use direct key lookup rather than linear scans.

The test suite exercises large Cookie headers, thousands of duplicate names,
20 KB values, hundreds of attributes, and large Set-Cookie lists. Slice 3 adds
canonical `.rbl` suites for malformed attribute forms, quote and escape
boundaries, control-byte injection, RFC 6265 attribute validation, exact size
caps, attribute-count caps, and repeated round-trip stability. An additional
audit suite covers quoted attribute validation, case-insensitive header labels,
duplicate ordering, `SameSite=None` enforcement, option aliases, the exact
131,072-character header boundary, and safe reserialization of hostile
parse-derived text. A Slice 4 suite covers nested header-list entries, exact
serialization boundaries, junk Set-Cookie lists, labeled attribute-only
headers, and malformed pair fallbacks.

## Tests

Run from the package directory so the module search path finds
`modules/web_cookie_parse.rb`:

```sh
rb test tests/web_cookie_parse_test.rb
rb test tests/web_cookie_parse_hardening_test.rb
rb test tests/web_cookie_parse_slice3_test.rbl
rb test tests/web_cookie_parse_slice3_extra_test.rbl
rb test tests/web_cookie_parse_slice3_stress_test.rbl
rb test tests/web_cookie_parse_slice3_audit_test.rbl
rb test tests/web_cookie_parse_slice3_agent_hardening_test.rbl
rb test tests/web_cookie_parse_slice3_edge_test.rbl
rb test tests/web_cookie_parse_slice3_final_test.rbl
rb test tests/web_cookie_parse_slice3_hardening2_test.rbl
rb test tests/web_cookie_parse_slice3_hardening3_test.rbl
rb test tests/web_cookie_parse_slice3_precision_injection_test.rbl
rb test tests/web_cookie_parse_slice3_final_resume_test.rbl
rb test tests/web_cookie_parse_slice3_resume_edge_test.rbl
rb test tests/web_cookie_parse_slice4_edge_test.rbl
rb test tests/web_cookie_parse_slice5_review_hardening_test.rbl
rb test tests/web_cookie_parse_slice6_review_fixes_test.rbl
rb test tests/web_cookie_parse_slice7_review_hardening_test.rbl
rb test tests/web_cookie_parse_slice8_review_hardening_test.rbl
rb test tests/web_cookie_parse_slice9_review_hardening_test.rbl
rb test tests/web_cookie_parse_slice10_edge_hardening_test.rbl
rb test tests/web_cookie_parse_slice11_deep_edge_test.rbl
rb test tests/web_cookie_parse_slice12_resume_edge_test.rbl
rb test tests/web_cookie_parse_slice13_resume_hardening_test.rbl
rb test tests/web_cookie_parse_slice14_resume_hardening_test.rbl
rb test tests/web_cookie_parse_slice15_alias_edge_test.rbl
rb test tests/web_cookie_parse_slice16_review_hardening_test.rbl
rb test tests/web_cookie_parse_slice17_review_hardening_test.rbl
```

Each public function has dedicated edge/failure coverage in the resumed Slice 3
suites (`slice3_final_resume_test.rbl` and `slice3_resume_edge_test.rbl`), plus
review-hardening suites for Unicode byte caps, structured-input validation,
control-byte rejection, cookie-prefix invariants, overflow boundaries, and
adversarial input budgets. Slice 11 adds ambiguous alias-record rejection and
cross-checking for every public function. The resumed Slice 24 suite adds
quoted empty/whitespace preservation, raw option aliases, `__Host-` positive
and invalid-Domain paths, Partitioned wire filtering, record-form formatting
round trips, and malformed nested lookup fallbacks.

## License

MIT
