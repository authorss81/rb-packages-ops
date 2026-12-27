# web_range_parser — Implementation Ledger

Package: `packages/web_range_parser` (pkg-web-257)
Concept: `web_web_range_parser`

Scope: pure Redblue HTTP `Range` and `If-Range` parsing, ported semantically
from RFC 7233 and the npm `jshttp/range-parser` package (MIT). The package
supports single, multiple, open-ended, and suffix byte ranges, normalizes and
clamps ranges to a resource length, merges overlapping or adjacent ranges, and
distinguishes malformed syntax from unsatisfiable requests carrying 416
metadata. No FFI, C/Rust shims, placeholders, TODOs, or external processes are
used.

## Layout

- `src/web_range_parser.rbl` — canonical pure Redblue implementation.
- `src/web_range_parser.rb` — symlink mirror for callers expecting `.rb`.
- `modules/web_range_parser.rbl` and `modules/web_range_parser.rb` — package
  import mirrors, matching the repository convention.
- Top-level `modules/web_range_parser.{rbl,rb}` — repository import registrations.
- `tests/web_range_parser_test.rbl` — 41 nominal, boundary, malformed, and
  failure assertions.
- `package.json`, `rb.toml`, and `README.md` — package metadata and API docs.

## Implemented API

- `parse_range_header(header, resource_length)`
- `parse_range_header_strict(header, resource_length)`
- `normalize_ranges(ranges, resource_length)`
- `is_satisfiable(value, resource_length)`
- `merge_ranges(ranges, resource_length)`
- `parse_if_range(value, current_validator)`
- `format_content_range(...)`

Range records expose `start`, `first`, `last`, and an RFC-style `end` field.
Because `end` is a Redblue reserved word, it is created through
`collections.namedtuple` and read with `collections.field(range, "end")`.

## Hardening

- Rejects signed and negative positions, non-decimal digits, empty specs, and
  unsupported range units.
- Rejects integers above `9007199254740991` with a syntax classification.
- Caps a header at 8,192 bytes and a range list at 100 members.
- Rejects NUL, control bytes, non-ASCII, DEL, and CR/LF header injection before
  trimming whitespace.
- Clamps open-ended and overlong ranges to the resource length.
- Resolves suffix ranges, including suffix larger than the resource and
  `bytes=-0` as unsatisfiable even when no resource length is supplied.
- Treats reversed positions such as `bytes=10-5` as unsatisfiable rather than
  returning an inverted range when no resource length is supplied.
- Guards selected-byte totals against safe-integer overflow.
- Drops unsatisfiable members when valid members remain; returns 416 metadata
  when none remain.
- Merges overlapping and adjacent ranges for content-range generation.
- Recognizes weak entity tags but never matches them for `If-Range`.
- Accepts all three RFC 7231 HTTP-date forms for `If-Range` (IMF-fixdate,
  RFC 850, and asctime), normalizes equivalent date forms for comparison,
  and rejects malformed date-like values.
- Rejects entity tags containing characters outside the RFC 7232 `etagc`
  production and malformed or injected `If-Range` values.

## Verification

- `bash ops-core/verify.sh web_range_parser target-repo` — exit 0,
  `[PASS] Package 'web_range_parser' passed delta verification (1 test file(s)).`
- `rb test packages/web_range_parser/tests/web_range_parser_test.rbl` —
  41/41 passing.
- `rb lint packages/web_range_parser/src/web_range_parser.rbl` — clean.

No `[BLOCKED_BY_CORE]` condition was encountered.
