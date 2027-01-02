# cli_ansi_color - Slice 3 Hardening Ledger

Package: `packages/cli_ansi_color` (pkg-cli-160)
Concept: `cli_cli_ansi_color`
Scope: Slice 3 hardening of the existing pure Redblue ANSI colour styling,
stripping, measuring and colour-support detection module. All previously
working public APIs, manifests and tests are preserved unchanged. No FFI
shims, host dependencies, placeholders or TODOs are used.

## Source

`src/cli_ansi_color.rb` (mirrored by `modules/cli_ansi_color.rb`) was extended
in backwards-compatible ways:

- Colour-name normalisation now treats ASCII vertical tab, form feed, NEL,
  non-breaking space, Ogham space, the en/em/thin/hair space family, line and
  paragraph separators, narrow no-break space, medium mathematical space and
  ideographic space as separators in addition to spaces, tabs, newlines,
  carriage returns, hyphens and underscores. Converted runs collapse to one
  underscore and leading/trailing separators are ignored, so values such as
  `"--bright---cyan--"`, `"bright\u00a0red"` and `"\u3000green\u3000"` resolve
  to the documented colours. The same normalisation is used when a colour
  argument is hexadecimal, so separator-padded values such as `"--#0f0--"`
  work.
- Separator detection and collapsing now happen in a single regular-expression
  pass over the name instead of repeatedly scanning and replacing runs of
  separators. Long or hostile separator runs (for example thousands of
  interleaved hyphens and Unicode spaces) normalise in linear time rather than
  quadratic time, while preserving the exact previous results.
- RGB channel validation now rejects non-finite numbers explicitly through a
  shared `_is_finite_number` guard, matching the defensive checks used by the
  numeric packages in this repository. Fractional and out-of-range checks and
  their error messages are unchanged for ordinary values.

No public function names, arguments, return shapes, SGR byte sequences or
error semantics changed.

## Tests

Existing `tests/cli_ansi_color_test.rb` (71 tests) and
`tests/cli_ansi_color_hardening_test.rb` (26 tests) are untouched and still
pass.

New canonical `.rbl` tests:

- `tests/cli_ansi_color_slice3_edge_test.rbl` (16 tests): leading/trailing and
  Unicode separators; malformed names that must not leak text;
  separator-padded hexadecimal forms; malformed hex across `hex_to_ansi`,
  `colorize` and `fg_rgb`; nested background records; overlapping RGB record
  precedence; empty/mixed channel collections; fractional and textual tty
  switches; malformed environment list names; C0/C1 interleaving; UTF-8
  preservation around removed C1 controls; idempotence of malformed sequences;
  reset stability; and three-digit hexadecimal words such as `"bad"`.
- `tests/cli_ansi_color_slice3_boundary_esc_test.rbl` (1 exhaustive test):
  compound CSI/OSC-BEL/DCS-ST/SS3 sequence swept across chunk-boundary offsets
  0 through 18.
- `tests/cli_ansi_color_slice3_boundary_c1_test.rbl` (1 exhaustive test):
  C1 CSI/OSC/DCS plus the legacy double-bracket CSI swept across boundary
  offsets 0 through 14.
- `tests/cli_ansi_color_slice3_stress_test.rbl` (3 tests): deterministic
  mixtures of plain text, valid escapes, malformed/truncated escapes and
  C0/C1 controls; large styled log streams; repeated C1/OSC payloads, each
  asserting idempotence, `visible_len` consistency, no ESC/C1 leaks and exact
  plain-text output.
- `tests/cli_ansi_color_slice3_hardening_extra_test.rbl` (12 tests): truncated
  and malformed ESC handling, CSI private/intermediate/final forms, OSC/DCS/
  SOS/PM/APC termination, CAN/SUB cancellation, SS3 and charset escapes,
  malformed palette/RGB/hex/option records, mixed Unicode and C0/C1
  measurement, and repeated idempotent stripping.
- `tests/cli_ansi_color_slice3_hardening_more_test.rbl` (10 tests): empty and
  non-colour specifications, out-of-range/fractional palette indexes, missing
  and malformed `fg_rgb` channels, malformed hexadecimal lengths/prefixes and
  `hex_to_ansi` options, invalid `supports_color` option/env shapes, ESC final
  bytes and unknown dispatch, C0 preservation with C1 removal, stable/composable
  style helpers, default/explicit `hex_to_ansi` switches, and list environment
  forms with case-insensitive keys.
- `tests/cli_ansi_color_slice3_spec_test.rbl` (14 tests): documented spec
  vectors from the upstream projects, covering canonical SGR/truecolor,
  cursor/erase/mode controls, OSC hyperlinks and titles, DCS/SOS/PM/APC, C1
  equivalents, legacy double-bracket CSI, C0 and Unicode preservation, CAN/SUB
  cancellation, 250000-byte boundary sweeps, the complete named-colour table,
  palette/hex/RGB/record equivalence across entry points, `hex_to_ansi`
  switch handling and non-text/malformed failure paths for every textual
  entry point.
- `tests/cli_ansi_color_slice3_final_edge_test.rbl` (6 tests): default and
  nested background-record fallbacks, every accepted textual/numeric `is_tty`
  switch, numeric `CLICOLOR`/`CLICOLOR_FORCE` coercion, DEL and non-C1 high
  bytes around aborted escapes, all 26 Unicode separator characters, and a
  deterministic 2000-case fuzz sweep asserting strip idempotence,
  `visible_len` consistency and the absence of leaked ESC/C1 bytes.
- `tests/cli_ansi_color_slice3_linear_normalization_test.rbl` (3 tests):
  adversarial runs of hyphens, ASCII whitespace and Unicode separators around
  valid colour names and hexadecimal text normalise correctly within a strict
  time bound; separator-only names fail quickly with a catchable runtime
  error; and malformed colour structures (unknown names, misplaced
  underscores, bad hex prefixes and lengths) still fail after separator
  collapse.
- `tests/cli_ansi_color_slice3_catalog_stress_test.rbl` (9 tests): exhaustive
  catalogs for every standalone C0 control (except ESC), every standalone C1
  control and every C1 introducer family (CSI/SS3/OSC/DCS/SOS/PM/APC), C0 and
  C1 payload controls embedded in OSC strings, all 256 palette indexes with a
  multibyte payload, the complete grayscale range across palette/list/record
  entry points, a channel-boundary matrix, and malformed catalog inputs that
  must fail cleanly. No existing test or public API was modified.
- `tests/cli_ansi_color_slice3_remediation_test.rbl` (8 tests): added during
  the verify-existing-code remediation pass; pins explicit/nested/empty
  `hex_to_ansi` foreground options, padded hexadecimal records across
  `colorize`/`fg_rgb`, record field precedence, empty payloads across every
  API, colour-support precedence fall-through, malformed environment list
  entries, truncated ESC/CSI/C1/string controls, OSC BEL/ST termination,
  CAN/SUB cancellation, and mixed-input stripping idempotence with no ESC/C1
  leakage.

## Verification

Run from the ops workspace root:

```bash
ops-core/verify.sh cli_ansi_color target-repo
```

Expected and observed: exit code `0` with every `.rb` and `.rbl` test file
passing.

## Slice 43 review hardening

- Added explicit `bounded` enforcement to `_ac_csi_is_allowed` in addition to
  the scanner clearing `sgr_safe`; oversized caller CSI is dropped whole across
  `colorize`, `style_bold`, `bold`, `dim` and `fg_rgb`, including C1 `U+009B`
  forms, colon-separated parameter lists and fast-path `strip_ansi` inputs.
- Hardened `_ac_fd_snapshot` to omit the stale unreadable descriptor left by
  the internal `/proc/self/fd` directory listing, and tightened
  `_ac_fd_find_opened` to reject unreadable, additional, missing or ambiguous
  descriptor changes so a concurrent process-internal open cannot mask the
  reader handle. Added `_ac_reader_handle_ok` to validate the opaque
  `file_reader` handle (`kind`, numeric `id`, non-empty `token`, canonical
  `path`) and a final pre-open `lstat` size/type recheck inside
  `_ac_read_pinned_bounded`.
- Added `tests/cli_ansi_color_slice43_review_hardening_test.rbl` (4 tests)
  covering sensitive profile tokens in every basename branch and public API,
  oversized CSI across all styling entry points and stripping paths, reader
  handle validation, and descriptor-diff ambiguity/removal rejection.
- Residual TOCTOU note remains: the Redblue host exposes only pathname-based
  `files.open_lines(path)` with no atomic `O_NOFOLLOW`/`O_NONBLOCK` open
  returning fd/inode identity, so a pre-open FIFO/symlink swap can still block
  or briefly open an unintended object before `/proc/self/fd` binding rejects
  it. Closing that residual window requires the host primitive documented
  below.

## Blockers

None. No `[BLOCKED_BY_CORE]` items were encountered.

## Second remediation pass

A follow-up hardening pass closed a consistency gap in hexadecimal prefix
handling. `_hex_rgb` now trims separator runs on either side of an explicit
`#` or `0x` prefix, so values such as `"--#abc--"`, `"-0XAbC-"` and
`"\u2003#010203\u2003"` produce the same truecolor output through
`colorize`, `fg_rgb`, `hex_to_ansi` and `{hex: ...}` records. Separators
inside the digits (`"#a-bc"`, `"0x1_2_3"`) and edge separators on unprefixed
values (`"-123"`, `"--fff--"`) continue to raise catchable runtime errors, so
the change only widens acceptance for prefixed values.

New `tests/cli_ansi_color_slice3_remediation2_test.rbl` (5 tests) covers:

- padded prefixed hex across every entry point, including background output;
- interior separators and multi-prefix malformed values still failing;
- strictly bounded unprefixed hex edge handling;
- numeric and boolean `FORCE_COLOR`/`CLICOLOR`/`CLICOLOR_FORCE` switches;
- a deterministic 1500-case generated padded-hex stress matrix.

Verification remains `ops-core/verify.sh cli_ansi_color target-repo` exiting
`0` with all 14 test files passing.

## Third hardening pass: CSI final-byte contract

The CSI scanner used a prefix-byte list to preserve the legacy Linux-console
`ESC[[` introducer, but the list also contained the valid final byte `]`
(`0x5D`). A sequence such as `ESC[]` therefore stayed in CSI mode and consumed
printable text until the next final byte, so `"a" + ESC + "[]Hello"` stripped
to `"aello"` instead of `"aHello"`. The list now contains only `[` (`0x5B`),
which keeps every legacy double-bracket form working while making `]` terminate
the sequence immediately. Parameter, intermediate and private bytes no longer
need to be listed because they already continue CSI scanning through the normal
parameter/intermediate branch.

New `tests/cli_ansi_color_slice3_csi_final_contract_test.rbl` (7 tests) covers:

- bracket-final sequences preserving all following text for ESC and C1 CSI;
- every final byte `0x40..0x7E` (except the legacy `[[` introducer) for both
  ESC-prefixed and C1 forms;
- legacy `ESC[[`, `ESC[[5A`, `ESC[[?25h` and C1 equivalents staying stripped;
- intermediate, private and colon-parameter CSI forms not over-stripping;
- aborted CSI sequences preserving CAN/BEL/NUL-style control bytes and
  resuming normal scanning;
- a deterministic 700-case final-byte/tail matrix;
- bracket-final sequences split across a 250000-byte scan boundary.

Verification remains `ops-core/verify.sh cli_ansi_color target-repo` exiting
`0` with all 15 test files passing.

## Fourth hardening pass: remaining per-function edge gaps

New `tests/cli_ansi_color_slice3_gaps_test.rbl` (9 tests) adds direct coverage
for the remaining per-public-function gaps without modifying any earlier test:

- `colorize` rejects embedded NUL, ESC, DEL and other control bytes in colour
  names while still trimming ordinary whitespace separators;
- `strip_ansi` aborts C1 CSI at NUL/DEL without swallowing the C0/DEL byte and
  handles C1 SS3 finals and truncation;
- `hex_to_ansi` rejects interior controls and resolves nested/text background
  switches including `nothing`, `false`, `0` and `NO`;
- `style_bold`, `bold` and `dim` preserve multiline, tab and CRLF payloads
  verbatim and compose with `reset`;
- `fg_rgb` rejects truncated text hex and honours the documented record/hex
  precedence;
- `supports_color` treats fractional, missing and negative tty hints as
  disabled, accepts textual `TRUE`, and trims newline-suffixed `TERM`;
- `reset` is a single isolated reset sequence under stripping and measurement;
- `visible_len` counts preserved C0 controls and returns zero for reset and
  CSI-only input.

All 16 test files now pass individually and through the package test sweep.

## Slice 40 review hardening

- Palette name normalisation now lowercases ASCII letters only, so U+212A
  KELVIN SIGN cannot Unicode-fold into an ASCII alias such as `black`.
- Added `tests/cli_ansi_color_slice40_review_hardening_test.rbl` with 11
  edge/failure tests (one per exported function), covering homoglyph palette
  rejection, non-scalar OSC opt-ins, numeric opt-in rejection, C1 stripping
  with astral scalar preservation, RGB record precedence, invalid UTF-8 hex
  rejection, wide-glyph tab stops, ZWJ scalar counts and control-laden
  `env_file` paths.
- `ops-core/verify.sh cli_ansi_color .` passes all 65 test files.

## Slice 41 review fixes

- Removed `secret`, `secrets` and `secure` from `ENV_FILE_PROFILE_SUFFIXES`
  and added an explicit sensitive-token deny helper used by every env_file
  basename grammar branch (`_ac_env_token_sensitive`). Names such as
  `.env.secret`, `env.secret`, `env_snapshot_secret.snapshot`, `secret.env`
  and `app_secret.env` now fail closed while ordinary profiles remain allowed.
- Bounded caller-supplied CSI sequences with `CSI_MAX_BYTES = 4096` and
  `CSI_MAX_PARAMS = 256`. `_ac_csi_scan` marks oversized sequences unsafe so
  `_ac_sanitize_caller_text` consumes and drops them whole without leaking
  following text. Inputs containing a CSI body over the byte cap bypass the
  regex fast path in `strip_ansi` so stripping uses the same bounded reference
  scanner; both short and fast-path stripping still remove oversized CSI.
- Tightened `_ac_fd_find_opened` to require exactly one changed descriptor and
  to reject any changed descriptor whose target does not match the validated
  canonical path, preventing a concurrent process-internal open from masking
  the newly opened reader handle.
- Added `tests/cli_ansi_color_slice41_review_race_limits_test.rbl` (4 tests)
  covering sensitive env_file basenames through the public API, CSI byte and
  parameter boundaries (including C1 and truncated forms), fast-path strip
  parity, and fd-binding failure paths.

`ops-core/verify.sh cli_ansi_color target-repo` exits `0` over all 66 test
files, and `rb lint` is clean for the source and new test file.

## Slice 43 review hardening

- Added explicit `bounded` enforcement to `_ac_csi_is_allowed` in addition to
  the scanner clearing `sgr_safe`; oversized caller CSI is dropped whole across
  `colorize`, `style_bold`, `bold`, `dim` and `fg_rgb`, including C1 `U+009B`
  forms, colon-separated parameter lists and fast-path `strip_ansi` inputs.
- Hardened `_ac_fd_snapshot` to omit the stale unreadable descriptor left by
  the internal `/proc/self/fd` directory listing, and tightened
  `_ac_fd_find_opened` to reject unreadable, additional, missing or ambiguous
  descriptor changes so a concurrent process-internal open cannot mask the
  reader handle. Added `_ac_reader_handle_ok` to validate the opaque
  `file_reader` handle (`kind`, numeric `id`, non-empty `token`, canonical
  `path`) and a final pre-open `lstat` size/type recheck inside
  `_ac_read_pinned_bounded`.
- Added `tests/cli_ansi_color_slice43_review_hardening_test.rbl` (4 tests)
  covering sensitive profile tokens in every basename branch and public API,
  oversized CSI across all styling entry points and stripping paths, reader
  handle validation, and descriptor-diff ambiguity/removal rejection.
- Residual TOCTOU note remains: the Redblue host exposes only pathname-based
  `files.open_lines(path)` with no atomic `O_NOFOLLOW`/`O_NONBLOCK` open
  returning fd/inode identity, so a pre-open FIFO/symlink swap can still block
  or briefly open an unintended object before `/proc/self/fd` binding rejects
  it. Closing that residual window requires the host primitive documented
  below.

## Blockers

[BLOCKED_BY_CORE] `env_file` reads still cannot be made completely race-free
without a host open primitive. The Redblue files API only exposes
`files.open_lines(path)`, which performs a pathname open with no atomic
`O_NOFOLLOW`/`O_NONBLOCK` flags and does not return the opened fd/inode to the
language. The module now validates lstat/realpath/parent identity before and
after reading, pins the open descriptor through `/proc/self/fd`, requires
exactly one changed descriptor, and fails closed without `/proc`. A malicious
same-process swap between the pre-open check and `files_open_lines` can still
make the pathname open block on a FIFO or briefly open an unintended object
before post-open checks reject it. Closing this residual TOCTOU window
requires a core/stdlib primitive such as `files.open(path, {no_follow: yes,
nonblock: yes})` returning a handle with descriptor/inode identity.

## Slice 44 resumed review fixes

- Closed the middle-marker sensitive-prefix bypass in `_ac_is_env_basename`:
  `_ac_env_token_sensitive` now runs on the whole lowercased basename before
  any grammar branch, so names such as `app_secret_env_local.snapshot`,
  `secret-env-prod.snapshot`, `app_secure-env-local.snapshot` and
  `x.env.secure.snapshot` fail closed even when the suffix after the final
  marker is benign. Extended the slice 43 basename and end-to-end
  `supports_color` regression lists accordingly.
- Added `_ac_text_high_bytes_valid` and guarded both `strip_ansi` early and
  fast/early returns with full UTF-8 scalar validation (rejecting raw C1
  ranges, inconsistent spans and non-text values) so malformed high bytes can
  never bypass the reference byte scanner's filtering contract.
- Added `tests/cli_ansi_color_slice44_resumed_hardening_test.rbl` (7 tests)
  with new edge/failure coverage for all public functions: middle-marker
  env_file rejection end to end, fast-path UTF-8/C1 stripping, `colorize` and
  `style_bold` malformed shapes and control stripping, `bold`/`dim`/`reset`
  control-only edges, `supports_color` non-empty whitespace NO_COLOR and off
  switches, `hex_to_ansi`/`fg_rgb` boundaries and failures, and
  `visible_len`/`codepoint_len` fast-path boundaries.
- Residual `files.open_lines` pre-open TOCTOU remains tracked under
  `[BLOCKED_BY_CORE]` above; no new host primitive was available.

## Slice 45 review hardening

- Added raw byte-level UTF-8 validation `_ac_bytes_high_bytes_valid` shared by
  every `strip_ansi` early/fast return, including the leftover OSC helper.
  Regression vectors cover overlong, surrogate, truncated, continuation,
  out-of-range and raw C1 bytes as well as valid 2/3/4-byte scalars.
- Added `_ac_fd_opened_regular` post-open proof gate: before any
  `files_next_line` consumption and after each accepted line it verifies the
  pinned descriptor is live via `/proc/self/fdinfo`, the canonical path is
  still a regular file of the validated size, and `/proc/self/fd` identity
  matches the path. Synthetic, non-regular, symlink, missing-size and
  descriptor-swap cases fail closed.
- Extended slice 43 tests with sensitive middle-marker prefixes through the
  public `supports_color({env_file: ...})` API, malformed raw UTF-8 vectors and
  post-open descriptor proof failures. `ops-core/verify.sh cli_ansi_color .`
  exits `0` over all 69 test files.
- Residual pre-open `files.open_lines(path)` TOCTOU/blocking window remains
  tracked under `[BLOCKED_BY_CORE]`; the host still exposes no atomic
  `O_NOFOLLOW|O_NONBLOCK` or fd-pinned open primitive.
- Added `tests/cli_ansi_color_slice45_resumed_edges_test.rbl` (9 tests) with
  an additional edge/failure case for every exported function, including
  control-laden styling payloads, RGB/hex record precedence, malformed
  `hex_to_ansi` values, exact reset and trailing-ESC stripping, combining and
  fullwidth display-width boundaries, astral code-point counts, and documented
  colour-support precedence plus malformed `env`/`env_file` containers.
  `ops-core/verify.sh cli_ansi_color .` passes all 70 test files.

## Slice 46 resumed review fixes

- Added `tests/modules/cli_ansi_color.rb` so `rb test tests/<file>` resolves the
  package module consistently inside the package working directory.
- Default process-environment discovery no longer fails open when a legal
  `/proc/self/environ` value contains LF/CR or an unrelated malformed entry.
  `_ac_parse_process_environment` parses NUL-delimited entries independently
  under the existing byte/entry caps, while structurally invalid present
  snapshots return a fail-closed sentinel that makes `supports_color` return
  `no`. Explicit `env_file` snapshots retain the strict NUL grammar.
- Caller-text sanitisation now applies `_ac_is_unsafe_code` to high Unicode
  scalars, dropping bidi overrides, paragraph separators, BOM/zero-width
  format controls and tag characters from all styling entry points while
  preserving valid combining marks and astral emoji scalars. Affected legacy
  expectations in slices 8, 16 and 40 were updated (assertions expanded, none
  removed).
- Replaced the hardcoded fd `"3"` assertions in
  `tests/cli_ansi_color_slice43_review_hardening_test.rbl` with a real opened
  `/dev/null` descriptor discovered by snapshot diff, and verified the
  symlink fixture actually exists as a symlink before asserting rejection.
- Added `tests/cli_ansi_color_slice46_resumed_review_edges_test.rbl` with new
  process-environment, sanitisation and per-public-function edge/failure
  assertions. `ops-core/verify.sh cli_ansi_color target-repo` exits `0` over
  all 71 test files.
- The pathname-open `files.open_lines` TOCTOU/blocking window remains tracked
  under the existing `[BLOCKED_BY_CORE]` entry because the host still exposes
  no atomic `O_NOFOLLOW|O_NONBLOCK` fd-pinned open primitive.

## Slice 47 final public-API edge matrix

- Added `tests/cli_ansi_color_slice47_final_public_edges_test.rbl` with one new
  edge/failure vector per exported function: raw C1 and Unicode bidi control
  sanitisation across every styling entry point plus `_safe_label` diagnostic
  sanitisation; opt-in OSC 8 URI bidi rejection, safe hyperlink closure,
  background switch nesting at and beyond `BACKGROUND_MAX_DEPTH`, and `reset`
  stability; enormous and fractional RGB channel failures, charset ESC
  designation stripping, tab stops after LF and wide glyphs, C1 CSI final-byte
  consumption, and exact vs ambiguous case-variant environment keys.
- `ops-core/verify.sh cli_ansi_color` passes all 72 test files with exit code `0`.

## Slice 48 resumed public edge/failure matrix

- Added `tests/cli_ansi_color_slice48_resumed_public_edges_test.rbl` covering
  one new edge/failure path for every exported function: malformed colour
  specs and option containers for `colorize`/`style_bold`, non-text and mixed
  control/CSI residue for `strip_ansi`, malformed hex lengths and background
  options for `hex_to_ansi`, non-record options and invalid `env`/`env_file`
  containers for `supports_color`, non-text input for `bold`/`dim`/`fg_rgb`,
  exact reset stability, and non-text plus tab/CR/CJK width boundaries for
  `visible_len`/`codepoint_len`.
- Hardened the env snapshot sweep fixture: temp-root probe and snapshot writes
  are attempted together across `/tmp/opencode`, `/tmp` and `/var/tmp`, with
  explicit failure if no writable root exists, while relative fixture paths
  resolve from either package or repository root. This removes the transient
  `/tmp/opencode` write failure when the preferred temp directory is absent.
- `ops-core/verify.sh cli_ansi_color .` exits `0` across all package test
  files. Residual pre-open `files.open_lines` TOCTOU remains tracked under the
  existing `[BLOCKED_BY_CORE]` entry.
