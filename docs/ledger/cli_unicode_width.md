# cli_unicode_width — Slice 2 Hardening Ledger

Package: `packages/cli_unicode_width` (pkg-cli-235)
Concept: `cli_cli_unicode_width`

Scope: Slice 2 hardening for edge cases, malformed inputs, Unicode/East Asian
Width and ECMA-48 specification compliance, and bounded stress testing. All
existing public APIs (`char_width`, `str_width`, `truncate_width`, `pad_width`,
`is_wide`) and the original 35 tests in
`tests/cli_unicode_width_test.rb` (27) and
`tests/cli_unicode_width_hardening_test.rb` (8) are preserved unchanged. The
package stays pure Redblue with no FFI, native shims, external processes, or
placeholder markers.

## Layout changes

- Added canonical `src/cli_unicode_width.rbl`. The original
  `src/cli_unicode_width.rb` remains and is byte-identical to the canonical
  module, so both import paths behave the same.
- Added `modules/cli_unicode_width.rbl` (package) and repository-root
  `modules/cli_unicode_width.rbl` links beside the existing `.rb` links, so
  `import cli_unicode_width` resolves from both the package root and the
  workspace root.
- Updated `package.json` and `rb.toml` to version `0.2.0`, canonical entry
  `src/cli_unicode_width.rbl`, and richer attribution/metadata.
- Added a canonical `.rbl` test plus dedicated Slice 2 hardening,
  specification, and stress suites. The original `.rb` test files are
  untouched.

## Slice 2 source changes

`src/cli_unicode_width.rbl` (mirrored byte-for-byte into
`src/cli_unicode_width.rb`):

- Fixed an exact-width padding bug caused by malformed CSI sequences. When a
  truncated piece ended with an introducer such as `ESC [` or `ESC [31`,
  appending padding spaces made those spaces part of the still-open sequence,
  so `pad_width` could return one column short. Truncation now trims a trailing
  incomplete escape introducer (ESC and C1 forms) after cutting, and iterates
  with the existing trailing-joiner trimming until the output suffix is stable.
  This preserves all previously documented malformed-CSI measurements, including
  `str_width(ESC + "[" + "世") == 2`, while guaranteeing exact padding.
- Added finite-number validation to the shared whole-number helper and to code
  point normalization. Integral floats such as `5.0` remain accepted, while
  fractions, NaN and positive/negative infinity are rejected before `floor`,
  bound checks, or padding loops.
- Added EC-48 SS3 support for `ESC O <final>` and the C1 SS3 form `U+008F`, with
  the final byte constrained to `0x40`-`0x7E`. Valid SS3 sequences are zero
  width and malformed tails leave the following printable byte visible.
- Tightened control-string termination: OSC may end on BEL or ST; DCS, SOS, PM
  and APC end only on ST. This matches ECMA-48/xterm behaviour and keeps BEL
  inside a DCS payload from exposing hidden text.
- Added a `CUW_VERSION` constant and additive `version()` accessor. No public
  signature, return shape, or previously valid input was removed or altered.

## Slice 2 tests

Original suites untouched and passing:

- `tests/cli_unicode_width_test.rb` — 27 tests.
- `tests/cli_unicode_width_hardening_test.rb` — 8 tests.

New `.rbl` suites:

- `tests/cli_unicode_width_test.rbl` (5 tests): canonical nominal, edge, and
  failure coverage for all five public functions plus `version()`, including
  CJK, combining marks, emoji clusters, ANSI escapes, malformed escape tails,
  exact padding, type errors, code-point errors, and recovery after failure.
- `tests/cli_unicode_width_slice2_hardening_test.rbl` (8 tests):
  - Malformed CSI at truncation boundaries across widths 0 through 8, checking
    padding never under-fills and truncation never exceeds the limit.
  - Trailing joiner plus incomplete escape combinations (`ESC [`, `ESC [31`,
    `ESC ]`), repeated joiners, and emoji followed by a dangling joiner.
  - Width validation for `nothing`, booleans, text, lists, negatives,
    fractions, and widths above the documented maximum.
  - Code point/text validation for non-text values, out-of-range numbers,
    fractional numbers, both surrogate boundaries, and the package error
    message contract.
  - Integral-float acceptance for widths and code points, including `-0.0`.
  - A finite-number guard matrix (numbers, fractions, text, `nothing`, lists,
    booleans).
  - A zero-width mark matrix covering combining marks, format controls,
    variation selectors, keycaps and skin-tone modifiers, asserting stable
    truncation and exact padding.
  - Recovery checks proving every public function still works after a rejected
    call.
- `tests/cli_unicode_width_slice2_spec_test.rbl` (6 tests): East Asian
  Width/fullwidth/Hangul jamo boundaries, control/mark/format/variation-selector
  boundaries, emoji presentation/keycap/flag/modifier/ZWJ vectors, ECMA-48
  escape families (CSI, OSC, DCS, SOS, PM, APC, SS3, ESC designations and C1
  forms, plus BEL-vs-ST termination), display-column truncation/padding versus
  bytes/code points, and real-world table-row alignment.
- `tests/cli_unicode_width_slice2_stress_test.rbl` (5 tests): 65,536-byte plain
  ASCII, 5,000 CJK scalars, 1,000 ZWJ family emoji, 5,000 combining sequences,
  the 1,000,000-column maximum and rejection at 1,000,001, 1,000-iteration
  joiner chains, 2,000 flags, and a deterministic 40-sample Park-Miller
  malformed corpus asserting truncate/pad invariants only.
- `tests/cli_unicode_width_slice2_edge_contracts_test.rbl` (5 tests): C1
  DCS/SOS/PM/APC/OSC termination rules (including BEL-vs-ST and swallowed
  payload text), malformed C1 and ESC tails across every boundary from 0 to 6,
  systematic prefix/idempotence/exact-padding invariants for mixed CJK, emoji,
  flag, joiner, combining and escape samples, scalar surrogate/out-of-range
  boundaries with recovery, and zero-width-only plus wide-plus-mark cluster
  contracts.

## Verification

- `rb test tests/cli_unicode_width_test.rb`: 27/27 passing, exit 0 (original
  suite unchanged).
- `rb test tests/cli_unicode_width_hardening_test.rb`: 8/8 passing, exit 0
  (original hardening suite unchanged).
- `rb test tests/cli_unicode_width_test.rbl`: 5/5 passing, exit 0.
- `rb test tests/cli_unicode_width_slice2_hardening_test.rbl`: 8/8 passing,
  exit 0.
- `rb test tests/cli_unicode_width_slice2_spec_test.rbl`: 6/6 passing, exit 0.
- `rb test tests/cli_unicode_width_slice2_stress_test.rbl`: 5/5 passing, exit 0.
- `rb test tests/cli_unicode_width_slice2_edge_contracts_test.rbl`: 5/5
  passing, exit 0.
- `rb lint` on the canonical source and all new `.rbl` tests: exit 0.
- `rb format --check` on the canonical source and all new `.rbl` tests: exit 0.
- `ops-core/verify.sh cli_unicode_width target-repo`: exit 0,
  `[PASS] Package 'cli_unicode_width' passed delta verification (8 test file(s)).`

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, or external process calls
were introduced.

## Attribution

Behaviour and range coverage are informed by battle-tested MIT / Apache-2.0
implementations: Go `go-runewidth` (MIT), Rust `unicode-width`
(MIT/Apache-2.0), Python `wcwidth` (MIT), Unicode Standard Annex #11 (East Asian
Width), and the ECMA-48 / xterm control-sequence reference. The implementation
is original pure Redblue with no copied upstream source code, C shims, FFI,
native extensions, placeholders, or external processes.

## Slice 3 hardening (`pkg-cli-300`)

Scope: further edge-case, malformed-input, ECMA-48 compliance and bounded
stress coverage. Every Slice 1/2 public API, behavior and test file is
preserved; the canonical source is still `src/cli_unicode_width.rbl` and the
mirrored `src/cli_unicode_width.rb` remains byte-identical. No public
signature, return shape, documented validation limit, version string or error
prefix changed.

### Source changes

- `_cuw_ansi_ss3_end` now returns `-1` when an SS3 introducer (`ESC O` or C1
  `U+008F`) is followed by no final byte. Previously the missing tail was
  treated as a complete sequence, so `truncate_width` could return a dangling
  `ESC O`. Incomplete SS3 tails are now trimmed before padding exactly like
  incomplete CSI/OSC/DCS tails.
- `_cuw_ansi_end` no longer consumes a C0 control, DEL or non-ASCII scalar as
  the final byte of a malformed two-character ESC designation. Valid
  `0x30`-`0x7E` finals still consume the sequence; invalid tails leave the
  following control or Unicode scalar visible so CJK/emoji text is never
  silently hidden by a stray ESC.
- `_cuw_ansi_string_end` treats CAN (`U+0018`) and SUB (`U+001A`) as ECMA-48
  cancellation for OSC/DCS/SOS/PM/APC strings, stopping the control string and
  leaving the cancelling control (zero width) plus all following text visible.
  BEL still terminates only OSC, and ST still terminates every string family.
- The scanning helpers continue to advance monotonically; cancellation returns
  the control's own offset so truncation results remain contiguous input
  prefixes and exact-width padding stays correct.

### Slice 3 tests

- `tests/cli_unicode_width_slice3_hardening_test.rbl` (10 tests): incomplete
  SS3 trimming, malformed ESC designations before CJK text, CAN/SUB
  cancellation across ESC/C1 families with prefix/idempotence/exact-padding
  invariants, every C0 control and DEL as a zero-width scalar, every C1 control
  as zero width, the full width-shape rejection matrix, the text/code-point
  error matrix with package-prefixed messages, recovery after every rejected
  call, and an adversarial mixed-cluster width sweep.
- `tests/cli_unicode_width_slice3_spec_test.rbl` (6 tests): printable ASCII and
  C0/C1 boundaries, East Asian Width range boundaries including CJK, Hangul,
  emoji and supplementary planes, zero-width mark/format/variation-selector and
  Hangul-jamo ranges, emoji selectors/keycaps/modifiers/flags/ZWJ clusters,
  ECMA-48 escape families with CAN/SUB cancellation and malformed designations,
  and column-accurate real-world terminal layout including ANSI colour and
  hyperlinks.
- `tests/cli_unicode_width_slice3_extra_hardening_test.rbl` (3 tests):
  C1 CSI/OSC/DCS/SOS/PM/APC termination, BEL-versus-ST and CAN/SUB cancellation,
  standalone and trailing introducer trimming with exact padding, and cluster
  boundaries for variation selectors, non-emoji joiners and combining marks.
- `tests/cli_unicode_width_slice3_stress_test.rbl` (5 tests): 100,000-byte ASCII
  and 100,000-column padding, 4,000 wide CJK scalars, 800 ZWJ family emoji,
  2,000 combining sequences, 800 flags, a 1,000-step joiner chain, a
  deterministic malformed corpus containing CAN/SUB, incomplete SS3/CSI/OSC
  tails and ESC-before-Unicode fragments, and 150 repeated exact-width calls
  across width classes. All cases assert only prefix, width-bound and
  exact-padding invariants.

### Slice 3 verification

- `rb test tests/cli_unicode_width_slice3_hardening_test.rbl`: 10/10 passing.
- `rb test tests/cli_unicode_width_slice3_extra_hardening_test.rbl`: 3/3 passing.
- `rb test tests/cli_unicode_width_slice3_spec_test.rbl`: 6/6 passing.
- `rb test tests/cli_unicode_width_slice3_stress_test.rbl`: 5/5 passing.
- All original Slice 1/2 `.rb` and `.rbl` suites remain passing unchanged.
- `ops-core/verify.sh cli_unicode_width target-repo`: exit 0.

No `[BLOCKED_BY_CORE]` items. No FFI, placeholders, external process calls or
new dependencies were introduced.

## Slice 3 extended hardening (`pkg-cli-300`)

Additional edge-case and specification coverage was layered onto the Slice 3
work; all earlier public APIs, return shapes, validation limits and test files
remain unchanged.

### Source changes

- Grapheme clustering now consumes the text-presentation selector `VS15`
  (`U+FE0E`) alongside `VS16`; presentation selectors remain attached to their
  base scalar without changing the documented VS15/VS16 widths.
- Emoji tag sequences (`U+E0020`..`U+E007F`, including the tag terminator) are
  consumed into the preceding emoji cluster when the base is an emoji scalar,
  so subdivision flags such as `🏴󠁧󠁢󠁥󠁮󠁧󠁿` stay one two-column cluster through
  truncation and padding. The mirrored `src/cli_unicode_width.rb` remains
  byte-identical to `src/cli_unicode_width.rbl`.

### Extended tests

- `tests/cli_unicode_width_slice3_extended_test.rbl` (7 tests): VS15/VS16
  atomicity across every width, emoji tag-sequence subdivision flags and their
  zero-width tag scalars, malformed ESC designations with multiple
  intermediates before CJK text, CAN/SUB cancellation around CJK/emoji columns,
  the full width/code-point acceptance and rejection matrix, a deterministic
  mixed malformed corpus, and bounded repeats of tag flags, text hearts and
  emoji-presentation hearts.
- `ops-core/verify.sh cli_unicode_width target-repo` passes all 13 test files
  (including the preserved `.rb` suites) with exit 0.

No `[BLOCKED_BY_CORE]` items and no placeholder markers were introduced during
this extension.
