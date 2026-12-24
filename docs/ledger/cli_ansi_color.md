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
