# web_router

A pure Redblue HTTP route matcher. It registers static, parameter, optional and
catch-all routes, matches a request method and path, captures decoded path
parameters, and distinguishes a missing path (404) from a known path with the
wrong method (405).

No capabilities, filesystem access, network access, or host-language calls are
required.

## Import

The canonical source is `src/web_router.rbl`. The `src/web_router.rb`,
`modules/web_router.rbl` and `modules/web_router.rb` paths are symlinks to that
single canonical source, so `modules/web_router.rb` remains the entry point used
by `rb test` and `rb run` and the artifacts cannot drift.

```redblue
import web_router as R
```

## API

### `new_router(options)`

Creates an empty router. `options` may be omitted. It is a record with these
supported fields:

| Field | Default | Meaning |
| --- | --- | --- |
| `case_sensitive` | `yes` | When `no`, static segments compare without regard to case. |
| `max_pattern_length` | `262144` | Maximum route pattern length in characters. |
| `max_path_length` | `262144` | Maximum request target length in characters. |
| `max_segments` | `1024` | Maximum segments in a pattern or request path. |
| `max_params` | `256` | Maximum parameter captures in one pattern. |
| `max_routes` | `4096` | Maximum routes per router. |
| `max_total_segments` | `65536` | Maximum aggregate route segments/index nodes across the router (`max_index_nodes` accepted as an alias). |
| `max_methods` | `256` | Maximum methods in a route method list. |
| `max_method_length` | `262144` | Maximum method token length. |

Boolean options accept `yes`/`no`, numeric `1`/`0`, or the text words `true`,
`false`, `1`, `0`, `on`, `off`. Limit options must be positive integers within
the documented implementation bounds; zero, fractional and non-numeric values
are rejected. Unknown or misspelled option fields are rejected fail-closed, and
specifying more than one alias for the same limit is rejected as conflicting.
Per-request trie traversal and segment matching use hard caps
(1048577 trie nodes, matching one node per aggregate route segment plus the
root, and 262144 segment work steps) independent of configured maxima, so a
hostile request against a maximally configured router fails closed instead of
performing billions of steps. Request-scoped budget exhaustion returns a
structured `matched: no`, `status: 413`, `budget_exceeded: yes` result (with a
`reason` field naming the exhausted budget) instead of raising an uncaught
runtime failure. Request-target and pattern segment splitting use a bounded
streaming delimiter scan that rejects at `max_segments` without materializing a
full split list, and over-budget percent validation scans without pre-splitting
the target. Boolean options reject oversized text before trimming or
lowercasing. Normal live and released handles resolve in O(1) by authenticating
the capability token and matching the immutable shared route list; only an
unrecognized or rebuilt route list falls back to a bounded structural
verification walk under its cumulative budget. Stale live handles older than the
16-entry live-history window remain valid when their exported route list still
matches its keyed route-list fingerprint; recomputation uses the same bounded
route/payload verifier and rejects tampered old handles. The module registry holds at
most 4096 live routers at once; release routers that are no longer needed so
their ids can be reclaimed.

```redblue
set router to R.new_router({case_sensitive: no})
```

### `add_route(router, method, pattern, handler, name)`

Adds a route and returns the updated router. `method` is text or a list of
methods; for registration only, surrounding ASCII spaces (U+0020) are trimmed,
then method names are uppercased. Request methods passed to `match_route` are
never trimmed; raw spaces at their edges are rejected. `ANY`, `ALL` and `*`
become a wildcard method. Method tokens may use the full RFC 9110 `tchar` set
(letters, digits, and `!#$%&'*+-.^_`|~`), so custom methods such as `X+JSON`,
`X.Y` and `X#Y` are accepted. Methods must be ASCII: non-ASCII code points are
rejected before case folding, so Unicode look-alikes such as `poſt` cannot
become `POST`. Non-ASCII whitespace such as U+00A0, U+2003 or U+3000 is not
trimmed away; raw Unicode whitespace at the edges of a method, pattern or
request target is rejected rather than silently canonicalized. `pattern`
is a slash separated path; a missing leading slash is
added. `handler` and `name` may contain only `nothing`, `yes`/`no`, text,
numbers, lists, and records, nested within the documented copy limits; opaque
or mutable runtime values such as functions and collection objects are rejected.
`name` is optional metadata.

Two shorter forms are also accepted:

```redblue
R.add_route(router, "/health", "ok")             // GET route
R.add_route(router, {method: "GET", path: "/", handler: "home"})
```

The two-argument form treats the first argument as the pattern and the second as
the handler whenever the first argument looks like a path. The handler may be
any supported copied value, including text that itself looks like a path, such as
`views/home.html`, `https://example.com/x`, `""`, or `/`. A handler is required
in that form.

Route-record form fields are a strict schema: only `method`, `path`/`pattern`,
`handler` and optional `name` are accepted. Unknown or misspelled fields are
rejected fail-closed, and specifying both `path` and `pattern` in the same
record is rejected as conflicting rather than silently preferring one.

The returned router should normally be assigned back. A module registry keeps
the latest value for each router id, so later `match_route` calls also observe a
route that was added without assigning the result. Call `release_router` (or
its `forget_router` alias) when a router is no longer needed; the registry entry
is removed and the handle then behaves as a stable snapshot that is no longer
updated by later adds. The released id may be reused for a future router, but
the old handle keeps its original generation and is never revived by that reuse.
This keeps long-lived processes and tests from accumulating routers or retired
ids indefinitely. Released snapshots are kept in a bounded fixed-capacity
registry that evicts the oldest derived snapshots first and then the oldest
root snapshots, so repeated released-handle mutation cannot grow memory without
bound while a healthy retained window stays stable. Internal registries grow
dynamically with bounded fail-closed capacity. Exported route records and match
handlers remain isolated from caller-side mutation.

```redblue
set router to R.new_router()
set router to R.add_route(router, "GET", "/users/:id", "show-user")
set router to R.add_route(router, ["GET", "HEAD"], "/health", "healthy")
R.release_router(router)
```

Pattern segments:

| Segment | Meaning |
| --- | --- |
| `users` | Static text. |
| `:id` | Named parameter that captures exactly one segment. |
| `:id?` | Optional named parameter. It must be the final segment. |
| `*path` | Catch-all that captures the remaining segments, joined by `/`. It must be the final segment. |
| `*` | Catch-all with the default parameter name `wildcard`. |

Patterns normalize repeated and trailing slashes, while request targets must
use strict origin-form: a leading `/` is required and repeated or trailing
slashes are rejected so they cannot alias another route. As with route methods,
surrounding ASCII spaces are trimmed before pattern validation and configured
length bounds are enforced before that trim, so oversized inputs cannot force
large temporary copies or scans. A catch-all may
capture zero segments, in which case its value is `""`. With
`decode_separators: yes`, all captures reject decoded separator bytes that
would collapse segment boundaries: single parameters, optional parameters and
wildcards remain separator-invariant rather than acquiring `/` or `\`. Static
segments take precedence over
parameters, and parameters take precedence over a catch-all. When the match
score and static-segment count tie, routes with fewer parameters and no
catch-all win, so an exact route is never shadowed by a zero-length catch-all or
optional route; remaining ties are resolved by insertion order. An explicit
method route takes precedence over a wildcard method route. For a `HEAD`
request, an explicit `HEAD` route wins, then a `HEAD`-to-`GET` fallback, and
only then a wildcard method route; this keeps a wildcard handler from silently
hijacking HEAD requests that already have a GET handler.

### `split_segments(path)`

Splits a strict origin-form path into its segments. A leading `/` is required
and repeated or trailing slashes are rejected. The root path `/` returns an
empty list. Dot segments, including dot segments hidden behind repeated
percent-encoding, are rejected rather than preserved. The function does not
percent-decode captured text and does not remove a query string or fragment.
It does not trim surrounding ASCII spaces and rejects raw spaces or
backslashes.

```redblue
R.split_segments("/users/42")   // ["users", "42"]
R.split_segments("/")           // []
```

### `match_route(router, method, path)`

Matches a request and returns a result record:

| Field | Meaning |
| --- | --- |
| `matched` | `yes` when a route matched the method and path. |
| `status` | `200` on a match, `405` when the path exists for another method, `404` otherwise, and `413` when a per-request matching budget is exhausted. |
| `method_allowed` | `yes` when the request method is allowed for the path. |
| `path` | The slash-normalized request path used for matching. Percent escapes are retained (decoding happens per segment), so `path` may differ textually from decoded captures. |
| `method` | The normalized request method. |
| `route_method` | The method of the winning route (`GET` for a HEAD fallback). |
| `head_fallback` | `yes` when a `HEAD` request used a `GET` route. |
| `route` | The winning route record, or `nothing`. |
| `handler` | The winning handler, or `nothing`. |
| `params` | A record of decoded captured parameters. |
| `allowed_methods` | Sorted methods allowed for the path; includes `HEAD` when `GET` exists. Empty on a budget result. |
| `budget_exceeded` | `yes` on a `413` budget-exhaustion result; `no` on ordinary match, `404` and `405` results. |
| `reason` | Budget diagnostic text on a `413` result; `""` otherwise. |

Query strings and fragments are ignored. Captured parameter values are
percent-decoded with a byte-oriented, per-octet recovery contract: every valid
escape is decoded, and when a run of escaped bytes does not form valid UTF-8 the
offending escape is rejected rather than passed through ambiguously. Malformed
or partial escapes (for example `%`, `%2`, `%G1`, `%ZZ`, or `%2%65` that could
compose differently in a downstream decoder) are rejected in request targets,
route patterns and `split_segments`. Decoded NUL bytes and decoded
Unicode `Cc`/`Cf` control characters are replaced with U+FFFD. This includes C1
controls U+0080–U+009F, the line/paragraph separators U+2028/U+2029, and the
complete Unicode `Cf` format set: U+00AD, U+0600–U+0605, U+061C, U+06DD, U+070F,
U+0890–U+0891, U+08E2, U+180E, U+200B–U+200F, U+202A–U+202E, U+2060–U+206F,
U+FFF9–U+FFFB, U+110BD, U+110CD, U+13430–U+1343F, U+1BCA0–U+1BCA3,
U+1D173–U+1D17A, U+E0001, U+E0020–U+E007F and U+FEFF. Unicode variation
selectors (for example U+FE00–U+FE0F and U+E0100–U+E01EF) are `Mn`, not `Cf`,
and remain valid text. Static pattern segments are also
percent-decoded for comparison, as is the request target, so `/café` matches
`/caf%C3%A9` and encoded pattern segments such as `/a%3Fb`, `/a%23b`, and
`/a%2Fb` can be registered and matched. Canonical static keys use
collision-free token encoding, so nested percent escapes do not alias an
encoded slash: `/a%252Fb` matches only `/a%252Fb`, while `/a%2Fb` matches only
`/a%2Fb`. An encoded slash such as `%2F` stays within one segment, so `/a%2Fb`
does not match `/a/b`. Request targets must be strict origin-form: a path
without a leading slash, or with repeated or trailing slashes, is rejected.
Deep-copy node budgets are checked before child tasks are enqueued.

```redblue
set router to R.new_router()
set router to R.add_route(router, "GET", "/users/:id", "show")
set result to R.match_route(router, "GET", "/users/42?tab=posts")
// result.matched        -> yes
// result.status         -> 200
// result.handler        -> "show"
// result.params.id      -> "42"
```

For an unknown path:

```redblue
set missing to R.match_route(router, "GET", "/nope")
// missing.matched -> no
// missing.status  -> 404
```

For a known path with an unsupported method:

```redblue
set blocked to R.match_route(router, "POST", "/users/42")
// blocked.matched         -> no
// blocked.status          -> 405
// blocked.allowed_methods -> ["GET", "HEAD"]
```

`match_route` also accepts the path-only form `match_route(router, path)`, which
assumes `GET`. A valid method token supplied without a path, including a custom
method such as `match_route(router, "BREW")`, is rejected as a missing path
rather than reinterpreted as a path. Two-argument forms are strictly positional
`(method, path)`; swapped arguments such as `match_route(router, "/x", "GET")`
or an empty method paired with a method-looking target are rejected rather than
reinterpreted.
Raw ASCII spaces, backslashes, controls and Unicode whitespace are validated
uniformly across the complete request target before the query string or
fragment is stripped, so malformed bytes cannot hide in `?query` or `#fragment`.
Leading and trailing spaces in a request target are not trimmed. Because a
valid method token is never treated as a path, methods containing `#` such as
`X#Y` stay methods while request targets such as `/a#frag` still lose their
fragment. Encoded spaces such as `/a?q=hello%20world` remain valid because the
raw target is well formed.

### `method_allowed(router, method, path)`

Returns `yes` or `no` for a method and path. Three-argument calls are strictly
positional `(method, path)`; swapped argument orders are rejected. A
one-argument call is accepted only for a known method at `/` (for example
`method_allowed(router, "GET")`) or for an unambiguous path-like value beginning
with `/` or containing `/`, `?` or `#` (which assumes `GET`). An ambiguous
custom method token in a one-argument call, such as `method_allowed(router,
"BREW")`, is rejected; pass `method_allowed(router, "BREW", "/")` explicitly.
Because this helper returns a boolean rather than a match record, request
budget exhaustion (the condition under which `match_route` returns structured
`413`/`budget_exceeded: yes`) raises a catchable `web_router:` runtime failure
naming `method_allowed` and the exhausted budget instead of returning a
misleading boolean.

```redblue
R.method_allowed(router, "GET", "/users/42")  // yes
R.method_allowed(router, "POST", "/users/42") // no
```

### `allowed_methods(router, path)`

Returns the sorted method list for a path. It is the same list reported by
`match_route`. Like `method_allowed`, request budget exhaustion raises a
catchable `web_router:` runtime failure naming `allowed_methods` and the
exhausted budget (rather than returning an empty list that could be confused
with a 404). Use `match_route` directly when a structured `413` result is
required.

### `route_count(router)` and `clear_routes(router)`

`route_count` reports the number of registered routes. `clear_routes` removes
all routes and returns the updated router.

### `release_router(router)` / `forget_router(router)`

Removes the router from the module registry. The handle is returned unchanged
and continues to work as an immutable, integrity-bound snapshot; its state is
held internally under a MAC-bound capability and exported record fields are
verified rather than trusted. Capabilities use the canonical
`wr2|<id>|<generation>|<serial>|<hmac>` form with strict decimal fields and a
fixed-length MAC comparison; malformed or fabricated tokens are rejected. Later `add_route` or `clear_routes` calls through
a released handle return a new handle with a fresh capability and no longer
affect the original snapshot or live routers. Snapshot retention is bounded:
derived snapshots from repeated mutation are evicted oldest-first before
original released roots, and both queues share a fixed registry capacity. The id may later be reused for a
new router, but the released handle keeps its original generation, so it remains
detached from that new router. Call this in long-lived servers and test suites to
avoid keeping every router alive for the lifetime of the process. Mutating
exported configuration or route fields on a snapshot handle causes integrity
rejection.

```redblue
set router to R.new_router()
set router to R.add_route(router, "GET", "/health", "healthy")
R.release_router(router)
```

## Errors

Malformed input raises a catchable Redblue runtime error. This includes
non-text routers, paths, methods or patterns; NUL and other raw ASCII control
characters; raw ASCII space U+0020 inside patterns and request targets (raw
method-edge spaces are rejected rather than trimmed; route patterns trim only
their surrounding ASCII spaces); raw Unicode `Cc`/`Cf` controls (C1 U+0080–U+009F, U+2028/U+2029 and
the complete `Cf` set listed under `match_route`, including U+0600, U+061C,
U+180E, tag characters and a leading BOM); invalid method characters; a missing
handler in the two-argument short form;
empty or duplicate parameter names; misplaced optional or catch-all segments;
and patterns containing `#`; non-finite, fractional or out-of-range limits;
values exceeding configured length, segment, parameter, method, route or
registry limits; ambiguous argument forms; and traversal hidden behind repeated
percent-encoding. Raw control characters and percent-encoded controls such as
`%09`, `%7F`, `%C2%85`, `%E2%80%AE`, `%00` or encoded Cf sequences are rejected
in methods, patterns and request targets/decoding contexts before
canonicalization, rather than being rewritten to U+FFFD inside captures.
Percent-encoded ASCII space `%20` is the single explicit ASCII whitespace
exception: it is supported consistently as path-segment data in static route
patterns, request paths and decoded captures (while raw spaces remain
rejected), and it is never treated as a segment separator or dot-segment token.
Double-encoding `%2520` decodes exactly once to the literal text `%20`. Other
ASCII whitespace escapes (`%09`, `%0A`, `%0B`, `%0C`, `%0D`) are controls and
are rejected.
NFKC compatibility slash, backslash, dot and percent lookalikes are rejected in
patterns, captures and static keys (including raw and percent-encoded forms).
The internal keyed route index uses HMAC-SHA256 with the process secret over
canonical key bytes and derives 32 bits of bucket entropy across a radix-16
persistent map, not a seed-parameterized polynomial, so equal-length key
collisions cannot be constructed offline. Route integrity fingerprints use
type-tagged, length-prefixed canonical encoding rather than JSON, so scalar
type confusions cannot collide; every fingerprint MAC and empty-router
fingerprint is bound to the specific capability (and therefore its id,
generation and serial), preventing cross-router transplant or universal empty
fingerprints; the Redblue runtime canonicalizes `-0` to `0`
before values reach the package. Capability tokens are bounded to 128 bytes and
validated before hashing or splitting, and deep-copy handler/name payloads bound
scalar and total bytes, at most 4096 fields per payload record.
Only route registration methods and patterns trim
surrounding ASCII spaces; request methods and request targets never trim them,
so `" GET "`, `" /admin"` and `"/admin "` are rejected. Other Unicode whitespace
is neither trimmed nor treated as a separator, and leading or trailing Unicode
whitespace is rejected, so `GET` followed by U+00A0 is rejected and `/admin`
followed by U+00A0 does not silently match `/admin`. Use `try`/`catch` when
input is untrusted.

## Scope

The package matches routes only. It does not parse full URLs, serve HTTP,
perform host lookups, or invoke handlers. Use `web_url_parse` or
`web_query_string` when a request target needs full URL or query decoding.

## Attribution

Route pattern semantics are modeled on Express/path-to-regexp (MIT), Go
`net/http` ServeMux (BSD-3-Clause), the chi router (MIT), and RFC 9110 HTTP
Semantics. The implementation is original pure Redblue.

## Tests

```sh
rb test packages/web_router/tests/web_router_test.rb
rb test packages/web_router/tests/web_router_hardening_test.rb
rb test packages/web_router/tests/web_router_edge_test.rb
rb test packages/web_router/tests/web_router_review_fixes_test.rb
rb test packages/web_router/tests/web_router_review2_test.rbl
rb test packages/web_router/tests/web_router_stress_test.rb
rb test packages/web_router/tests/web_router_slice3_test.rb
rb test packages/web_router/tests/web_router_slice3_rbl_test.rbl
```
