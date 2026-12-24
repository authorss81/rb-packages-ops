# web_content_type

## Delivery (pkg-web-255)

- Implemented a pure Redblue RFC 7231 Content-Type parser/formatter in `src/web_content_type.rbl`.
- Public API: `parse_content_type`, `format_content_type`, `get_mime_type`, `get_charset`, `get_parameter`, `has_parameter`.
- Media types and parameter names are lowercased; parameter lookup is case-insensitive; duplicate parameters keep the first value and are reported in `duplicates` (opt-in strict mode raises `duplicate_parameter`).
- Quoted strings, quoted-pair unescaping, token validation, and deterministic formatting/quoting are covered.
- CR/LF, NEL, Unicode line separators, unsafe controls, invalid tokens, malformed quotes, and header-injection shapes raise typed catchable errors.
- Verified: `ops-core/verify.sh web_content_type target-repo` -> PASS (1 test file, 11 tests, 0 failed).

## Status

- No `[BLOCKED_BY_CORE]` items.
