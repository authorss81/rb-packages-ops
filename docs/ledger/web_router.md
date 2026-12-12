# web_router — Slice 3 Hardening Ledger

Package: `packages/web_router` (pkg-pkg-150)
Concept: `web.http.router`
Scope: Slice 3 hardening of the existing pure Redblue HTTP route matcher. All
existing public APIs and test files are preserved. No FFI shims, host calls,
placeholders or TODOs are used.

## Source

`src/web_router.rb` (mirrored through `modules/web_router.rb`) contains the
Slice 3 hardening delivered with the package, including the review fixes:

- Raw ASCII control bytes (including NUL) and the complete raw Unicode `Cc`/`Cf`
  control set are rejected in methods, patterns and request targets. In addition
  to C1 U+0080–U+009F, U+2028/U+2029 and the original bidi/zero-width/BOM
  subset, detection now covers U+00AD, U+0600–U+0605, U+061C, U+06DD, U+070F,
  U+0890–U+0891, U+08E2, U+180E, U+200B–U+200F, U+202A–U+202E, U+2060–U+206F,
  U+FFF9–U+FFFB, U+110BD, U+110CD, U+13430–U+1343F, U+1BCA0–U+1BCA3,
  U+1D173–U+1D17A, U+E0001, U+E0020–U+E007F and U+FEFF. Percent-encoded
  controls are decoded and replaced with U+FFFD inside captures.
- Only surrounding ASCII spaces are trimmed from methods, patterns and request
  targets. Non-ASCII whitespace such as U+00A0, U+2003 and U+3000 is neither
  trimmed nor treated as a separator, and raw Unicode whitespace at the edges of
  a method, pattern or request target is rejected. It therefore cannot
  canonicalize a method into a standard method, a pattern into root, or a
  request target into a different path.
- Method/path argument swapping is content based only when the first argument
  is genuinely path-like (leading `/`, or containing `/`, `?` or `#`) and is
  not itself a valid method token, while the second argument is a valid RFC
  9110 method token. A custom method token such as `BREW` or `X#Y` can no
  longer be promoted into a path, and `#`-containing method tokens are not
  mistaken for fragments.
- Percent decoding is byte oriented and linear with a per-octet recovery
  contract: valid escapes decode; an escape that starts a malformed or
  incomplete UTF-8 run is kept literally as its original `%XX` form and the
  next octet is still examined (`%41%C3` -> `A%C3`, `%C3%28` -> `%C3(`).
- Methods are validated against the RFC 9110 `tchar` set before case folding, so
  non-ASCII look-alikes cannot become known methods.
- Static, parameter, optional and catch-all precedence, HEAD fallback, 405/404
  reporting, sorted allowed methods, registry release, id reuse/generation
  detachment and the static-index fast path remain unchanged.

## Tests

Seven suites (173 tests) are kept and extended; no previous test was deleted:

- `tests/web_router_test.rb` (83 tests): adds custom-method/path confusion
  regressions and pins the per-octet malformed-UTF-8 expectations.
- `tests/web_router_hardening_test.rb` (26 tests): adds path-like swap
  regression coverage beside the path-only `method_allowed` tests.
- `tests/web_router_edge_test.rb` (35 tests): adds raw Unicode C1/separator/
  bidi rejection, encoded C1/separator/bidi sanitization, malformed-run
  boundary tests, and replaces the nondeterministic timing assertions with
  deterministic large-payload correctness checks.
- `tests/web_router_slice3_test.rb` (12 tests): extends encoded-control static
  route coverage with C1, separator and bidi cases plus raw rejection.
- `tests/web_router_stress_test.rb` (6 tests): unchanged.
- `tests/web_router_slice3_rbl_test.rbl` (7 tests): canonical `.rbl` suite
  covering method-list deduplication and wildcard expansion, per-octet
  decoding around malformed octets, `clear_routes` index rebuilds, released-id
  reuse without reviving stale handles, malformed patterns/short forms, raw
  control rejection in all three input positions, and bounded deep
  catch-all/optional captures.
- `tests/web_router_review_fixes_test.rb` (4 tests): second-pass regressions for
  ASCII-only trimming of U+00A0/U+2003/U+3000 in methods, patterns and request
  targets; raw rejection and encoded U+FFFD sanitization across the extended
  `Cf` set (Arabic number/letter marks, Mongolian vowel separator, musical and
  tag characters, Egyptian and Kaithi format controls); and `#`-containing
  method tokens in both `match_route` and `method_allowed` argument orders.

## Verification

- `bash ops-core/verify.sh web_router target-repo` (run from the ops root):
  exit 0, `[PASS] Package 'web_router' passed delta verification (7 test
  file(s))` with 173/173 tests passing.
- `rb lint packages/web_router/src/web_router.rb` exits 0.

No `[BLOCKED_BY_CORE]` items.

## Attribution

Route pattern semantics continue to follow Express/path-to-regexp (MIT), Go
`net/http` ServeMux (BSD-3-Clause), the chi router (MIT), and RFC 9110 HTTP
Semantics as recorded in `rb.toml`. The implementation remains original pure
Redblue with no copied upstream source and no FFI.
