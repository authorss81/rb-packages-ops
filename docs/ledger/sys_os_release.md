# sys_os_release — Implementation Ledger

Package: `packages/sys_os_release` (pkg-sys-249)
Scope: new pure Redblue package for `/etc/os-release` parsing. No existing
package source or test was modified, and no C/Rust FFI, shim, placeholder, or
TODO was introduced.

## Public surface

- `parse_os_release(content)` — parses text into an ordered key/value record.
- `get_value(release, key, fallback)` — ordered-record lookup with fallback.
- `parse_line(line, line_number)` — parses one assignment or returns `nothing`
  for a blank/comment line.
- `unquote_value(value, line_number)` — unquotes one raw value.
- `parse_file(path)` — reads a file through `files_read` and parses it.
- `ordered_keys(release)` and `version()` — metadata helpers.

## Behavior and failure contract

Blank lines and comment lines whose first non-space character is `#` are
ignored. Each assignment is `KEY=VALUE`; keys are shell-style identifiers.
Values may be unquoted, single quoted, double quoted, escaped, or adjacent
combinations. Unquoted backslashes escape the next byte. Double quotes remove
backslashes before `\`, `"`, `$` and backtick; other backslashes stay literal.
Single quotes are fully literal. `$()`, backticks and semicolons are never
executed and remain text.

CRLF input is normalized by stripping the trailing carriage return before
parsing. Duplicate keys are last-wins while retaining the first occurrence's
position in the returned ordered record. Malformed quoting, missing `=`,
invalid names, NUL bytes, oversized lines and message-safe input limits raise
catchable package-prefixed `Runtime failure`s; line-aware messages include the
one-based line number.

## Source and layout

- `src/sys_os_release.rbl` — canonical pure Redblue implementation.
- `modules/sys_os_release.rbl` — package-local module link.
- `modules/sys_os_release.rbl` at the repository root — root module link used
  by `rb test packages/sys_os_release/tests/...`.
- `tests/sys_os_release_test.rbl` — nominal, edge, security and failure tests.
- `tests/sys_os_release_realworld_test.rbl` — BOM/CRLF/whitespace, real Ubuntu
  image content, inline-hash literalness, duplicate first-position ordering,
  list-form lookup, unreadable-file errors and additional shell-literal cases.
- `package.json`, `rb.toml`, `README.md` — package metadata and documentation.

## Hardening slice (pkg-sys-249)

Existing working source and tests were preserved. Added a byte-length guard to
`unquote_value` so multi-byte text cannot exceed the per-line byte limit while
passing the character-count check, and added real-world/adversarial tests for
BOM-prefixed CRLF input, whitespace around assignments, inline `#` literal
values, escaped dollar/backtick text, adjacent quoted segments, duplicate-key
position stability, list-entry lookup, and unreadable-path failures.

## Verification

`ops-core/verify.sh sys_os_release` passes with exit code 0. Coverage includes
the acceptance examples `ID=debian` and `VERSION="12 (bookworm)"`,
single/double/unquoted/escaped values, comments, blank lines, CRLF input,
duplicate last-wins, literal command-substitution text, NUL rejection,
oversized-line rejection, unterminated quotes with line numbers, and
`parse_file`.

## Review-fix slice (pkg-sys-249)

Hardened all review findings without removing existing behavior:

- List-entry lookup is last-wins and validates text values; record lookup no
  longer rebuilds `keys(release)` on every call, and record construction uses a
  linear unique-key fast path with a duplicate-key fallback.
- `parse_file` resolves paths, rejects traversal, control characters, oversized
  paths and `/proc`/`/sys`/`/dev`, distinguishes directories from missing files,
  and never echoes attacker-controlled paths in errors. Regular-file stat checks
  remain a caller allowlist responsibility because the runtime exposes no stat
  builtin.
- Byte-length limits are authoritative and exact boundaries are tested:
  `MAX_LINE_BYTES` 1048576/1048577 (including multibyte UTF-8),
  `MAX_INPUT_BYTES` 8388608/8388609, and `MAX_KEYS` 100000/100001 plus duplicate
  keys not counting toward the limit.
- Unicode line separators are rejected; reserved runtime/namedtuple field names
  are rejected; key trimming and blank/comment detection use ASCII horizontal
  whitespace only; error fragments are sanitized; `ordered_keys` returns a fresh
  list; `_osr_fail` has an assertion-independent fail-closed fallback.

No `[BLOCKED_BY_CORE]` item was encountered; the Redblue compiler and stdlib
provided everything needed for the pure implementation.

## Final review-fix slice (pkg-sys-249)

- Guarded all `collections.namedtuple` record construction with package-prefixed
  errors and added end-to-end `parse_os_release` coverage for `_A1` and `value`.
- Validated `line_number` as a positive integer at every public/private entry
  (`parse_line`, `unquote_value`, `_osr_parse_line`, `_osr_fail_line`).
- Removed regex-gated control validation; control detection now uses
  deterministic forbidden-character scans, with pre-counted line splits,
  multibyte-safe byte trimming, and large (>4096-byte) control tests.
- Real-world fixture resolution no longer depends on the caller's cwd.
- Removed the stray package-root benchmark script and tightened `parse_file`
  size/re-resolution checks; the runtime exposes no stat or nonblocking file
  reader, so FIFO/pre-read size limits remain bounded by the runtime primitive.

## Edge-case hardening slice (pkg-sys-249)

- Bounded `line_number` to `1..2147483647` and rejected non-finite/large float
  values at every public/private entry; added boundary tests.
- Replaced the 31-pass control pre-scan with a single-pass native control scan
  and kept per-line reporting for controls while preserving step budget on
  large valid inputs.
- Made byte/character index domains explicit in line parsing; delimiter and
  slice operations use character indices consistently, while byte helpers own
  their own byte-index conversions.
- Duplicate-key merging now processes entries in `MAX_KEYS` windows, bounding
  per-entry record allocation to `O(MAX_KEYS)`; added a direct 1,000,200-entry
  duplicate-path test and an over-`MAX_KEYS` duplicate rejection test.
- Hardened `parse_file` with a pre-read canonical re-resolution check, added
  symlink fixture coverage (valid symlink, broken symlink), explicit fixture
  resolution failures, and device/proc-fd rejection tests.

## Final review-blocker slice (pkg-sys-249)

- Control-character validation is now unconditional for blank and `#` comment
  lines as well as assignments/values, while still reporting the exact
  one-based line number; tab remains legal.
- `parse_file` now uses the runtime's `path.lstat`, `path.realpath` and
  `path.same_file` primitives: canonical targets must be regular files whose
  pre-read size is within `MAX_INPUT_BYTES`, so FIFOs/devices/directories are
  rejected before `files_read` can block and oversized files are rejected before
  allocation. Post-read identity, realpath, kind and size checks detect target
  replacement or growth during the read. The Redblue runtime still exposes no
  fd-pinned open/fstat/read primitive, so the residual concurrent path-swap race
  is documented as a trusted-directory caller requirement rather than claimed
  as eliminated.

## Review hardening: reserved namespace, allowlist, merge overflow

- Reserved keys now cover `_fields`, `_field_defaults`, `_asdict`, `_replace`,
  `_make`, `_tuplegetter`, `__class__` and Redblue language keywords, rejected
  with line-numbered `invalid variable name` errors both in `parse_line`/
  `parse_os_release` and defense-in-depth in `_osr_build_record`.
- `parse_file` replaces the `/proc`/`/sys`/`/dev` denylist with an allowlist:
  exact standard os-release locations, the current working directory tree, and
  `/tmp`; arbitrary `/etc`, `/bin`, `/root` paths are rejected. Added a
  byte-length/stat-size equality check and an independent second read with
  final identity/type/size validation to narrow same-size replacement races.
- Duplicate merge keeps the bounded chunk loop and adds a fast distinct-key
  overflow precheck that reports the same first-occurrence line without a full
  token scan; tests cover 256/257 unique-key switch, >100k-entry multi-chunk
  overflow line reporting, `MAX_ENTRIES` rejection, and reserved keyword/
  namedtuple shadowing.

## Resumed verification slice (pkg-sys-249)

- Added `tests/sys_os_release_uncovered_edges_test.rbl` with previously
  uncovered edge/failure cases for every public function: NUL in comments and
  last-wins empty values (`parse_os_release`), empty/reserved keys and malformed
  list entries (`get_value`), tab trimming/empty keys/bare-CR blanks
  (`parse_line`), non-text/NUL/CR rejection (`unquote_value`), non-text/empty/
  Unicode-separator paths and NUL file content (`parse_file`), and duplicate/
  extra-field list handling plus version (`ordered_keys`, `version`).
- Fixed the `MAX_KEYS` exact-boundary regression under the interpreter step
  budget: added a validated clean-content fast path for plain ASCII assignments
  (with full fallback for all other lines), hoisted Unicode line-separator
  detection to one content-level scan, and skipped the redundant reserved-name
  rescan when `parse_os_release` builds a record from already-validated keys.
  Direct `_osr_build_record` callers still get the defense-in-depth check.

## Review round 5 hardening (pkg-sys-249)

- `parse_file_trusted` now rejects denied shared-writable/pseudo-filesystem
  subtrees on both resolved and canonical target paths (including normalized
  duplicate-slash forms and explicit `..` traversal), and anchors the canonical
  trusted root to the caller's working tree so unrelated absolute roots such as
  `/var` or `/home` are rejected.
- Public allowlist validation now goes through a testable resolved/canonical
  pair helper; tests unconditionally verify `/etc/os-release` ->
  `/usr/lib/os-release` symlink acceptance and reject disallowed pairs.
- Added C1 control coverage across lines, values, documents, comments, blank
  lines and keys, special line-number checks, bounded
  invalid-key token diagnostics, and atomic rename-swap read coverage.
- Residual runtime limit: the Redblue runtime exposes no fd-pinned
  open/fstat/read primitive, so path-swap TOCTOU and blocking-device races
  cannot be eliminated completely at language level; type/size/identity checks
  before, between and after reads narrow the window and fail closed.
