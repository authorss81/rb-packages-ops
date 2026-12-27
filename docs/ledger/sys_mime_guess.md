# sys_mime_guess — Implementation Ledger

Package: `packages/sys_mime_guess` (pkg-sys-248)

Scope: new pure Redblue package for deterministic file-extension MIME lookup.
No existing package source or test was modified, and no C/Rust FFI, shim,
placeholder, or TODO was introduced.

## Public surface

- `guess_mime(value)` — path lookup first, then a bare extension when the input
  has no separator and does not start with a dot.
- `from_extension(value)` — extension-only lookup with optional leading dots,
  case-insensitive matching and dotted-name suffix support.
- `mime_by_path(value)` — final-component lookup with query/fragment removal.
- `extension_of(value)` — lower-case final extension, or `""` when unusable.
- `is_known_extension(value)` — boolean registry membership.
- `unknown_mime()` / `mime_unknown()` — `"application/octet-stream"`.
- `max_extension_length()` = 64, `max_extension_input()` = 256,
  `max_basename_length()` = 1024.

## Behavior decisions

The registry is an immutable ordered table. Unknown input returns
`application/octet-stream` explicitly; there is no content sniffing or
heuristic guessing. Case folding is applied only to candidates.

For paths, candidate suffixes are tested from longest to shortest, so
`archive.tar.gz` selects the `tar.gz` row and returns `application/gzip`.
Duplicate extension rows resolve first-row-wins. Compound rows are listed
before single-extension rows.

Hidden names such as `.bashrc` and `.json`, trailing-dot names, extensionless
names, empty names, `.`, and `..` all return unknown. A dotfile with a further
dot, such as `.config.json`, uses its real final extension.

`from_extension` rejects path separators, query/fragment markers and control
bytes. `mime_by_path` treats both `/` and `\` as separators and removes query
and fragment text before choosing the final component. Percent escapes are
never decoded, so `%2E` is not a dot and `%2F` is not a separator.

Extension input longer than 256 characters is rejected after a constant-time
length check. Path basenames longer than 1024 characters are rejected before
suffix scanning. The table is static, so lookups cannot grow it.

## Source and layout

- `src/sys_mime_guess.rbl` — canonical pure Redblue implementation.
- `modules/sys_mime_guess.rbl` — package-local module link.
- `modules/sys_mime_guess.rbl` at the repository root — root module link.
- `tests/sys_mime_guess_test.rbl` — nominal, edge, security and failure tests.
- `package.json`, `rb.toml`, `README.md` — package metadata and documentation.

## Verification

`rb test packages/sys_mime_guess/tests/` passes with exit code 0. Coverage
includes the required HTML cases, compound `archive.tar.gz` gzip precedence,
hidden files, trailing dots, multi-dot names, path separators, percent escapes,
control bytes, invalid values, known/unknown distinction, and the 10,000
character extension bound.

No `[BLOCKED_BY_CORE]` item was encountered.
