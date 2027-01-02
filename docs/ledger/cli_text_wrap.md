# cli_text_wrap — Slice 2 Hardening Ledger

Package: `packages/cli_text_wrap` (pkg-cli-190)
Concept: `cli_cli_text_wrap`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All existing public APIs
(`wrap_text`, `wrap_words`, `indent_text`, `truncate_text`) and the original 25
tests in `tests/cli_text_wrap_test.rb` are preserved. The package remains pure
Redblue with no FFI, native shims, external processes, or placeholder markers.

## Layout changes

- Added canonical `src/cli_text_wrap.rbl`. The original
  `src/cli_text_wrap.rb` remains in place and is byte-identical to the canonical
  module so both import paths behave the same.
- Added `modules/cli_text_wrap.rbl`, `modules/cli_text_wrap.rb` (already
  present), repository-root `modules/cli_text_wrap.rbl`, and repository-root
  `modules/cli_text_wrap.rb` links so `import cli_text_wrap` resolves from both
  the package root and the workspace root.
- Updated `package.json` and `rb.toml` to version `0.2.0`, canonical entry
  `src/cli_text_wrap.rbl`, concept id `cli_cli_text_wrap`, and upstream
  attribution metadata.
- Added a canonical `.rbl` nominal/edge/failure test plus dedicated Slice 2
  hardening, specification, and stress test files. The original `.rb` test file
  is untouched.

## Slice 2 source changes

`src/cli_text_wrap.rbl` (mirrored exactly into `src/cli_text_wrap.rb`):

- Fixed a real trailing-carriage-return crash. The logical-line splitter tested
  `index + 1 < length(value)` and then sliced at `index + 1` in one `and`
  expression. Redblue evaluates both sides, so a final `\r` at the end of the
  input raised an out-of-range slice error. The guard and slice are now nested,
  making `wrap_text("a\r", ...)`, `wrap_words("a\r", ...)`, and
  `indent_text("a\r", ...)` deterministic.
- Added finite-number validation to the shared whole-number helper. `NaN` and
  positive or negative infinity are rejected before floor/minimum checks or
  indentation loops, so a future runtime that can surface non-finite values
  cannot hang an indentation call.
- Extended the C0 word-separator set from space/tab/CR/LF to also include
  vertical tab (`U+000B`) and form feed (`U+000C`), matching the Python
  `textwrap` whitespace convention. CR, LF, and CRLF continue to be hard line
  breaks.
- Replaced non-short-circuit `and` guards around escape-tail slicing with nested
  checks in `_ctw_osc_link_state` and the ANSI-state scanner. Unterminated or
  malformed OSC/CSI tails can no longer evaluate a slice after a failed bounds
  test.
- No public signatures, return shapes, or previously valid inputs were removed
  or altered. All original behavior for greedy wrapping, hard breaks,
  indentation, display-width truncation, East Asian widths, emoji grapheme
  clusters, and ANSI SGR/OSC state is retained.

## Slice 2 tests

Original `tests/cli_text_wrap_test.rb` (25 tests) is untouched and still
passes.

New canonical `tests/cli_text_wrap_test.rbl` (8 tests) provides nominal,
edge, and failure coverage in `.rbl` form for all four public functions,
including C0 whitespace, hard breaks, Unicode widths, ANSI atomicity, and
catchable malformed-input errors.

New `tests/cli_text_wrap_slice2_hardening_test.rbl` (11 tests) adds:

- Trailing CR, lone CR, CRLF, and repeated trailing CR handling across
  `wrap_text`, `wrap_words`, and `indent_text`.
- Very large finite widths that must not split fitting content or allocate
  proportional work, plus integral-float widths and zero-width truncation.
- Width-record precedence (`width` over `columns`), nested width records,
  suffix/ellipsis precedence, nested prefixes, and integral-float prefixes.
- Malformed width and prefix records: missing width, fractional columns,
  negative widths, non-text suffixes, non-text prefixes, booleans, and empty
  records.
- Invalid word entries of every non-text kind (numbers, booleans, `nothing`,
  lists, records, nested lists) and malformed argument types for every API.
- Empty, whitespace-only, newline-only, and CRLF-only inputs, including
  trailing-newline preservation.
- Unterminated and malformed escape tails (`ESC`, `ESC[`, `ESC]...`, DCS, C1
  CSI/OSC), truncated SGR closing, and full-width ANSI passthrough.
- Long-word splitting with wide characters, combining sequences, ZWJ emoji,
  skin-tone modifiers, and keycaps without splitting grapheme clusters.
- Empty and wider-than-width suffixes, wide suffix characters, and SGR reset
  edge cases (`1;0`, `0;31`, and empty parameters).
- C0 NUL/BEL/DEL zero-width handling without treating them as word breaks.
- `wrap_words` list segmentation for leading, trailing, doubled, and embedded
  newlines.

New `tests/cli_text_wrap_slice2_spec_test.rbl` (8 tests) pins:

- The display-width model for ASCII, CJK, combining marks, flags, skin tones,
  keycaps, and variation selectors, including exact wrap boundaries.
- ANSI CSI/OSC zero width, color preservation across wrap, 256-color,
  truecolor, colon-SGR, and OSC 8 hyperlink state closing.
- C0 whitespace collapsing with CR/LF/CRLF hard breaks and blank-line
  preservation.
- Greedy packing at exact width, width minus one, long-word splitting, and
  whitespace normalization.
- `wrap_words` list/text equivalence and default-width behavior.
- Truncation at exact width, one-column deficits, wide and combining clusters,
  empty and wide suffixes, zero width, and full-width passthrough.
- Indentation newline normalization, trailing newline handling, blank lines,
  empty/zero/float prefixes, and wide literal prefixes.
- Default width and record width compatibility with the original contract.

New `tests/cli_text_wrap_slice2_stress_test.rbl` (9 tests) adds:

- A 1,500-word paragraph wrapped at width 40, with every line verified by
  truncation and round-tripped through `wrap_words` and `wrap_text`.
- An 8,000-character single word split into 100 exact 80-column chunks and
  reconstructed without loss.
- 2,000 CJK characters wrapped at width 61 into 67 display-safe lines and
  reconstructed without loss.
- 1,000 ANSI-colored words with balanced SGR spans, wrap idempotence, and line
  width verification.
- An 11,000-character OSC payload kept atomic while the following visible text
  wraps, plus a long OSC 8 hyperlink payload.
- 1,000 blank lines preserved through wrapping and indentation.
- 1,500 token list wrapped and rejoined losslessly.
- Repeated wrap/truncate cycles proving idempotence.
- A deterministic 1,000-iteration mixed-control corpus (C0 whitespace, CR/LF,
  ESC, CSI, OSC/DCS/C1, CJK, emoji, regional indicators, combining marks, ZWJ,
  and skin tones) that must never raise.

## Slice 2 verification

- `rb test tests/cli_text_wrap_test.rb`: 25/25 passing, exit 0 (original suite
  unchanged).
- `rb test tests/cli_text_wrap_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/cli_text_wrap_slice2_hardening_test.rbl`: 11/11 passing,
  exit 0.
- `rb test tests/cli_text_wrap_slice2_spec_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/cli_text_wrap_slice2_stress_test.rbl`: 9/9 passing, exit 0.
- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (5 test file(s)).`
- `rb lint` on the canonical source, mirrored source, and all new `.rbl` tests:
  exit 0. The only warnings are the pre-existing unused `VERSION` constant in
  the source and its mirror.

No core blocker was encountered: the package compiles with Redblue v0.16.1 and
every test file runs to completion.

## Attribution

Behavior and API design are informed by battle-tested MIT, Apache-2.0, BSD and
PSF-licensed implementations: Python `textwrap` (PSF-2.0), Rust `textwrap`
(MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap` (MIT), and
the POSIX `wcwidth`/`fold` conventions. The implementation remains original pure
Redblue with no copied upstream source, C shims, FFI, native extensions,
placeholders, or external processes.

# cli_text_wrap — Slice 3 Hardening Ledger

Package: `packages/cli_text_wrap` (pkg-cli-200)
Concept: `cli_cli_text_wrap`

Scope: Slice 3 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress. Every earlier source file, test file, public
function, and behavior is preserved. The package remains pure Redblue with no
FFI, native shims, external processes, or placeholder markers.

## Source changes

`src/cli_text_wrap.rbl` (mirrored byte-for-byte into `src/cli_text_wrap.rb`):

- Fixed a real grapheme/escape adjacency bug. A zero-width joiner (U+200D) at a
  cluster boundary unconditionally consumed the next code point, even when that
  code point started an ANSI/C1 escape sequence. The consumed escape start then
  lost its escape semantics, so following payload text (and sometimes an
  emoji/wide character) became visible and could be wrapped or truncated. This
  made wrapping non-idempotent for inputs such as `"^\u200d\u009f🙂"` or
  `"😀\u200d\u001b[31mx"`. `_ctw_cluster_end` now checks whether the code point
  after the joiner starts an escape sequence and, if so, ends the cluster at the
  joiner without consuming the escape. Escape payloads stay atomic, true emoji
  ZWJ sequences (family, skin tone, keycap, variation selector) still stay
  intact, and wrap/truncate are idempotent again.
- Replaced the repeated-concatenation indentation loop with doubling
  (`_ctw_repeat` uses binary exponentiation), so large indentation counts are
  expanded in logarithmic iterations instead of one iteration per space.
- Added `MAX_INDENT = 1048576` and a catchable validation error for numeric
  indentation above the cap, including record forms `{indent: ...}` and
  `{prefix: ...}`. Absurd finite values such as `1.0e18` now fail immediately
  rather than allocating or looping without bound.
- Added an additive `version()` accessor returning the module `VERSION`
  constant, which also removes the previous lint warning about an unused
  constant.
- Bumped `VERSION`, `rb.toml`, and `package.json` to `0.3.0`.

No public functions, signatures, return shapes, constants, or previously valid
inputs were removed, renamed, or altered.

## Slice 3 tests

New additive `.rbl` files (existing tests untouched):

- `tests/cli_text_wrap_slice3_hardening_test.rbl` (6 tests): joiner-preceded
  ESC/C1/OSC sequences stay atomic and idempotent across wrap, wrap_words and
  truncate; true emoji joiners/modifiers remain intact; indentation is exact for
  counts 0 through 64 and at the cap through the literal, `{indent: ...}` and
  `{prefix: ...}` forms; the cap rejects 1,048,577 and `1.0e18` without looping;
  a malformed argument matrix exercises every public entry point; control, wide
  and escape adjacency round-trips losslessly.
- `tests/cli_text_wrap_slice3_compliance_test.rbl` (7 tests): `version()`
  contract; default width 80 boundary; display-width model for wide,
  combining, emoji and escape content; hard breaks around controls and escapes;
  truncation never exceeding the requested width with suffix precedence;
  indentation normalization for spaces, text, records and zero; `wrap_words`
  text/list agreement.
- `tests/cli_text_wrap_slice3_stress_test.rbl` (5 tests): exhaustive 20x20
  adjacency combinations across four widths; a 400-iteration deterministic
  mixed-control corpus with idempotence, lossless round trip and truncation
  stability; indentation at the full cap; a 6,000-character OSC payload next to
  a joiner stays atomic; 400 colored and joined words keep balanced SGR state.

## Slice 3 verification

- Original `tests/cli_text_wrap_test.rb`: 25/25 passing, exit 0 (unchanged).
- All Slice 2 suites: 45/45 passing, exit 0 (unchanged).
- `tests/cli_text_wrap_slice3_hardening_test.rbl`: 6/6 passing, exit 0.
- `tests/cli_text_wrap_slice3_compliance_test.rbl`: 7/7 passing, exit 0.
- `tests/cli_text_wrap_slice3_stress_test.rbl`: 5/5 passing, exit 0.
- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (10 test file(s)).`
- `rb lint` on the canonical source, mirrored source, and all Slice 3 `.rbl`
  tests: exit 0 with no warnings.

No core blocker was encountered: the package compiles and runs with Redblue
v0.16.1, so no `[BLOCKED_BY_CORE]` entry is required.

## Attribution

Follow-up behavior continues to be informed by Python `textwrap` (PSF-2.0), Rust
`textwrap` (MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap`
(MIT), and POSIX `wcwidth`/`fold` conventions. The implementation remains
original pure Redblue with no copied upstream source, C shims, FFI, native
extensions, placeholders, or external processes.

# cli_text_wrap — Slice 3 Joiner-Base / Width-Bound Follow-up

Package: `packages/cli_text_wrap` (pkg-cli-200)
Concept: `cli_cli_text_wrap`

Scope: additive final Slice 3 hardening found by deterministic idempotence,
width-bound, and malformed-input fuzzing. Every earlier source file, test file,
public function, constant, and behavior is preserved.

## Defect

The zero-width joiner (`U+200D`) cluster scanner checked only that the code
point after the joiner was an emoji base. It did not check that the code point
before the joiner was also an emoji base, so a sequence such as
`"a\u200d🙂"` or `"m\u200d🇺"` was treated as one unsplittable cluster with the
combined width of the ordinary character and the emoji. At narrow widths the
long-word splitter could therefore emit a line wider than the requested limit,
breaking the wrap idempotence and width-bound contract.

## Source changes

`src/cli_text_wrap.rbl` (mirrored byte-for-byte into `src/cli_text_wrap.rb`):

- `_ctw_cluster_end` now tracks the current cluster base code point. A joiner is
  still attached to the preceding character as an extending mark, but it only
  continues the cluster into a following emoji when that base is itself an emoji
  base. Genuine emoji ZWJ sequences, variation selectors, skin-tone modifiers,
  keycap sequences, and ANSI/C1 escape adjacency keep their existing behavior.
- After extending into a new emoji, the base updates so multi-emoji ZWJ chains
  continue to form one zero-width-joiner cluster.
- No public signatures, return shapes, constants, or previously valid input
  behaviors were removed or altered.

## Tests

New additive `tests/cli_text_wrap_slice3_joiner_base_test.rbl` (4 tests):

- Joiners after ordinary text never absorb a following emoji; wrapping,
  `wrap_words`, and truncation stay within the requested width.
- Genuine emoji ZWJ chains, skin-tone and variation-selector extenders, keycaps,
  regional indicators, and escape adjacency remain atomic.
- Additional malformed width, column, prefix, and suffix records raise catchable
  errors while documented valid aliases still work.
- A deterministic 250-iteration joiner/emoji/escape corpus verifies wrap
  idempotence, `wrap_words` round-trip agreement, truncate idempotence, and
  per-line width bounds.

## Verification

- New joiner-base suite: 4/4 passing, exit 0.
- Original `tests/cli_text_wrap_test.rb`: 25/25 passing, exit 0 (unchanged).
- All prior canonical, Slice 2, Slice 3, Slice 4, and Slice 5 suites remain
  passing.
- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (19 test file(s)).`
- `cmp` confirms the canonical `.rbl` source and `.rb` mirror are identical;
  `rb lint` reports no warnings for the source or the new test file.

No core blocker was encountered: the package compiles and runs with Redblue
v0.16.1, so no `[BLOCKED_BY_CORE]` entry is required.

## Attribution

Behavior continues to be informed by Python `textwrap` (PSF-2.0), Rust
`textwrap` (MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap`
(MIT), and POSIX `wcwidth`/`fold` conventions. The implementation remains
original pure Redblue with no copied upstream source, C shims, FFI, native
extensions, placeholders, or external processes.

# cli_text_wrap — Slice 2 Follow-up Edge Hardening

Package: `packages/cli_text_wrap` (pkg-cli-190)
Concept: `cli_cli_text_wrap`

Scope: additive follow-up hardening after re-running the package verification
gate. All earlier source files, test files, public functions, constants and
behaviors are preserved. No test or public API was deleted or renamed.

## Source changes

`src/cli_text_wrap.rbl` (mirrored byte-for-byte into `src/cli_text_wrap.rb`):

- Extended the zero-width-joiner boundary rule in `_ctw_cluster_end`. A joiner
  now stops a grapheme cluster before a following C0/C1 control character (such
  as CR, LF, NUL or BEL) as well as before an ANSI/C1 escape sequence. A hard
  line break or control can no longer be absorbed into the preceding cluster in
  width-sensitive truncation paths, so cluster widths and truncation boundaries
  stay deterministic without changing true emoji joiners/modifiers.
- Closed ANSI state on the truncation branch where the user-supplied suffix
  alone fills the requested width. SGR colors and OSC 8 hyperlink openings
  inside a suffix are now terminated before returning, matching the normal
  truncation path and preventing state leaks into the surrounding terminal.
- No public signatures, return shapes, constants, or previously valid input
  behaviors were removed or altered.

## Tests

New additive `tests/cli_text_wrap_slice2_edge_hardening_test.rbl` (6 tests):

- Joiners before LF, CRLF, tab, NUL and BEL do not absorb the control; wrap,
  wrap_words and truncate remain line-aware and idempotent at tight widths.
- ANSI/OSC suffixes that fill or exceed the requested width are closed exactly
  once, including plain SGR, OSC 8 links, combined openers, empty suffixes and
  `ellipsis`/`suffix` precedence.
- Combined SGR and OSC 8 state is closed exactly once, including already-closed
  spans.
- Extreme finite widths (1e18) are accepted without proportional work, and the
  1,048,576-space indentation cap still rejects 1,048,577.
- Option-record precedence, nested prefix records, and malformed nested records
  raise catchable errors.
- A deterministic 300-iteration joiner/control corpus keeps wrap, wrap_words,
  truncate and indent idempotent.

## Verification

- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (12 test file(s)).`
- New edge-hardening suite: 6/6 passing, exit 0.
- All prior canonical, Slice 2 and Slice 3 suites remain passing.
- `rb lint` on the canonical source, mirrored source, and new test file: exit 0.

No core blocker was encountered: the package compiles and runs with Redblue
v0.16.1, so no `[BLOCKED_BY_CORE]` entry is required.

## Attribution

Follow-up behavior continues to be informed by Python `textwrap` (PSF-2.0), Rust
`textwrap` (MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap`
(MIT), and POSIX `wcwidth`/`fold` conventions. The implementation remains
original pure Redblue with no copied upstream source, C shims, FFI, native
extensions, placeholders, or external processes.

# cli_text_wrap — Slice 3 Zero-Width Width-Bound Follow-up

Package: `packages/cli_text_wrap` (pkg-cli-200)
Concept: `cli_cli_text_wrap`

Scope: additive follow-up hardening discovered while auditing the long-word
splitter against the documented display-width contract. Every earlier source
file, test file, public function, constant, and behavior is preserved.

## Source changes

`src/cli_text_wrap.rbl` (mirrored byte-for-byte into `src/cli_text_wrap.rb`):

- Fixed a long-word splitter width overflow when a zero-width prefix precedes a
  wider cluster. The split condition previously required the used width to be
  greater than zero before breaking, so a leading C0 control, zero-width space,
  combining mark, or ANSI escape kept the used width at zero and allowed a
  following wide cluster to be appended, producing a line wider than the
  requested width. The splitter now breaks when the current chunk is non-empty
  and a positive-width cluster would overflow, so `wrap_text("\u0000世", 1)`
  becomes `"\u0000\n世"` instead of a two-column first line.
- Zero-width clusters are still appended without forcing a break. A trailing
  zero-width character therefore stays attached to the preceding wide cluster
  rather than starting a zero-width-only line, preserving current behavior for
  inputs such as `"\u0000世\u0000"`.
- No public signatures, return shapes, constants, or previously valid input
  behaviors were removed or altered. Truncation already bounded width
  correctly and is unchanged.

## Tests

New additive `tests/cli_text_wrap_slice3_zero_width_bounds_test.rbl` (4 tests):

- Zero-width and ANSI prefixes before wide clusters split at the boundary for
  `wrap_text` and `wrap_words` at width 1.
- Zero-width trailing characters stay attached, and the same inputs fit without
  splitting when the width allows the wide cluster.
- Truncation remains within the requested display width after zero-width and
  SGR prefixes.
- A deterministic zero-width overflow corpus across widths 1 through 4 stays
  idempotent for wrap and truncate and round-trips through `wrap_words`.

## Verification

- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (14 test file(s)).`
- New zero-width bounds suite: 4/4 passing, exit 0.
- All prior canonical, Slice 2, Slice 3, and Slice 4 suites remain passing.
- `rb lint` on the canonical source, mirrored source, and new test file: exit 0.

No core blocker was encountered: the package compiles and runs with Redblue
v0.16.1, so no `[BLOCKED_BY_CORE]` entry is required.

## Attribution

Follow-up behavior continues to be informed by Python `textwrap` (PSF-2.0), Rust
`textwrap` (MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap`
(MIT), and POSIX `wcwidth`/`fold` conventions. The implementation remains
original pure Redblue with no copied upstream source, C shims, FFI, native
extensions, placeholders, or external processes.

# cli_text_wrap — Slice 3 Malformed C1 Adjacency Follow-up

Package: `packages/cli_text_wrap` (pkg-cli-200)
Concept: `cli_cli_text_wrap`

Scope: additive follow-up discovered by deterministic idempotence fuzzing of
malformed escape/control adjacency. Every earlier source file, test file,
public function, constant, and behavior is preserved.

## Source changes

`src/cli_text_wrap.rbl` (mirrored byte-for-byte into `src/cli_text_wrap.rb`):

- `_ctw_ansi_csi_end` now stops an unterminated CSI scan at a following C1
  control (`U+0080` through `U+009F`) as well as at C0 controls and DEL. C1
  control bytes are not valid CSI parameter/intermediate bytes, so without this
  guard a malformed C1 CSI could swallow a following C1 DCS/OSC/PM/APC/ST.
  The same byte string then parsed differently on a second wrap, because
  whitespace normalization changed where the CSI scan ended. The result was a
  real idempotence break for inputs such as
  `"\u009b \t\u0090\r\n\u009f_a"`: the first wrap kept the `\r\n`, while the
  second wrap normalized it to `\n`. CSI scans now stop before the next C1
  control, so wrapping and truncation are idempotent again and each C1 control
  keeps its own escape semantics.
- No public signatures, return shapes, constants, or previously valid input
  behaviors were removed or altered. Well-formed CSI sequences, SGR colors,
  OSC 8 links, and all earlier C0 hard-break handling are unchanged.

## Tests

New additive `tests/cli_text_wrap_slice3_malformed_c1_test.rbl` (3 tests):

- A malformed C1 CSI followed by another C1 control no longer swallows it;
  wrap, wrap_words and truncate stay idempotent for the exact fuzz case and for
  CSI/ST/OSC interleavings with CR and CRLF hard breaks.
- Unterminated C1 DCS/SOS/OSC/PM/APC payloads remain atomic across hard breaks,
  and a complete C1 CSI with a final byte is preserved.
- A deterministic 120-iteration malformed C1 adjacency corpus keeps wrap,
  wrap_words, truncate and their repeated application stable.

## Verification

- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (16 test file(s)).`
- New malformed C1 suite: 3/3 passing, exit 0.
- All prior canonical, Slice 2, Slice 3, Slice 4, and Slice 5 suites remain
  passing.
- `rb lint` on the canonical source, mirrored source, and new test file: exit 0
  with no warnings.

No core blocker was encountered: the package compiles and runs with Redblue
v0.16.1, so no `[BLOCKED_BY_CORE]` entry is required.

## Attribution

Follow-up behavior continues to be informed by Python `textwrap` (PSF-2.0), Rust
`textwrap` (MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap`
(MIT), and POSIX `wcwidth`/`fold` conventions. The implementation remains
original pure Redblue with no copied upstream source, C shims, FFI, native
extensions, placeholders, or external processes.

# cli_text_wrap — Slice 3 Malformed CSI / Non-ASCII Follow-up

Package: `packages/cli_text_wrap` (pkg-cli-200)
Concept: `cli_cli_text_wrap`

Scope: additive hardening for malformed CSI introducers followed by non-ASCII
text. Every earlier source file, test file, public function, constant, and
behavior is preserved.

## Defect

A CSI introducer is the two-byte `ESC "["` form or the single C1 `U+009B`.
Valid CSI payload bytes are ASCII parameter bytes (`0x30`-`0x3F`), intermediate
bytes (`0x20`-`0x2F`), and one final byte (`0x40`-`0x7E`). The scanner previously
stopped only at C0 controls, DEL and C1 controls, so a malformed unterminated CSI
followed by wide text such as `"\u009b世"` consumed the wide character as escape
payload. That character then measured as zero columns. For example,
`truncate_text("\u009b世 \tx", 1)` returned the entire input instead of a
one-column ellipsis, and wrapping hid visible wide text inside the escape.

## Source changes

`src/cli_text_wrap.rbl` (mirrored byte-for-byte into `src/cli_text_wrap.rb`):

- `_ctw_ansi_csi_end` now stops as soon as a scanned code point falls outside
  the complete valid CSI byte range, i.e. below `0x20` or above `0x7E`. This
  generalizes the earlier C1-only guard to DEL and every non-ASCII character
  (NBSP, wide CJK, emoji, combining marks, and so on), so malformed CSI scans
  can never swallow visible text.
- Well-formed CSI/SGR sequences, C1 sequences, OSC/DCS strings, hard breaks, and
  every previous public signature or return shape are unchanged.

## Tests

New additive `tests/cli_text_wrap_slice3_malformed_csi_nonascii_test.rbl`
(3 tests):

- Malformed C1 and `ESC "["` CSI introducers stop before wide text; wrap,
  wrap_words and truncate keep the correct display-width boundaries.
- Malformed CSI before whitespace, NBSP and emoji remains bounded and
  idempotent across repeated wrap and truncate calls.
- A deterministic 120-iteration corpus mixing C1/ESC introducers, DEL, C1
  controls, ASCII finals, NBSP, combining marks, zero-width characters and wide
  text stays idempotent and lossless through wrap, wrap_words and truncate.

The pre-existing additive malformed C1 suite from the previous follow-up is
also retained and passing.

## Verification

- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (17 test file(s)).`
- New malformed CSI/non-ASCII suite: 3/3 passing, exit 0.
- All prior canonical, Slice 2, Slice 3, Slice 4, and Slice 5 suites remain
  passing.
- `cmp` confirms the canonical `.rbl` source and `.rb` mirror are identical.

No core blocker was encountered: the package compiles and runs with Redblue
v0.16.1, so no `[BLOCKED_BY_CORE]` entry is required.

## Attribution

Follow-up behavior continues to be informed by Python `textwrap` (PSF-2.0), Rust
`textwrap` (MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap`
(MIT), and POSIX `wcwidth`/`fold` conventions. The implementation remains
original pure Redblue with no copied upstream source, C shims, FFI, native
extensions, placeholders, or external processes.

# cli_text_wrap — Slice 3 Keycap / ZWJ Width Follow-up

Package: `packages/cli_text_wrap` (pkg-cli-200)
Concept: `cli_cli_text_wrap`

Scope: additive follow-up hardening discovered by deterministic idempotence and
width-bound fuzzing of grapheme clusters. Every earlier source file, test file,
public function, constant, and behavior is preserved.

## Defects

- The combining enclosing keycap (`U+20E3`) unconditionally promoted the
  preceding code point to two display columns. That is only correct for real
  keycap bases (`#`, `*`, and `0`-`9`). Inputs such as `"a\u20e3b"` or a
  whitespace base therefore measured one column too wide, so `wrap_text` split
  fitting text and `truncate_text` shortened text that already fit.
- A zero-width joiner (`U+200D`) extended a grapheme cluster into any following
  non-control code point. A joiner before ordinary text such as `"a\u200db"`
  created a two-column cluster that the long-word splitter could not break,
  producing a line wider than the requested wrap width. Per the Unicode
  grapheme rules, a joiner only continues a cluster into an Extended
  Pictographic/emoji code point.

## Source changes

`src/cli_text_wrap.rbl` (mirrored byte-for-byte into `src/cli_text_wrap.rb`):

- Added `_ctw_is_keycap_base`, which recognizes `#`, `*`, and ASCII digits.
  `U+20E3` now widens a cluster to two columns only after one of those bases
  (including a preceding variation selector), and stays zero-width after any
  other code point.
- `_ctw_cluster_end` now continues past a zero-width joiner only when the next
  code point is an emoji base. The joiner still belongs to the preceding
  cluster and remains zero-width, but ordinary text and control/escape starts
  begin their own clusters. Real emoji ZWJ sequences (family, profession, skin
  tone, variation selector) continue to render as a single two-column cluster.
- No public signatures, return shapes, constants, or previously valid input
  behaviors were removed or altered.

## Tests

New additive `tests/cli_text_wrap_slice3_keycap_zwj_test.rbl` (3 tests):

- Enclosing keycaps after letters, separate combining marks and whitespace do
  not inflate display width, while `#`, `*` and digit bases still measure two
  columns and wrap on the expected boundary.
- Joiners before ordinary text, controls and ANSI escapes end the cluster
  without absorbing the next code point, while true emoji ZWJ sequences stay
  intact and escapes remain atomic across wrapping.
- A deterministic 300-iteration corpus over keycaps, joiners, controls, escapes,
  wide text and combining marks verifies wrap idempotence, `wrap_words`
  agreement, truncate idempotence, and per-line width bounds.

## Verification

- New keycap/ZWJ suite: 3/3 passing, exit 0.
- Original `tests/cli_text_wrap_test.rb`: 25/25 passing, exit 0 (unchanged).
- All prior canonical, Slice 2, Slice 3, Slice 4, and Slice 5 suites remain
  passing.
- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (18 test file(s)).`
- `cmp` confirms the canonical `.rbl` source and `.rb` mirror are identical;
  `rb lint` reports no warnings.

No core blocker was encountered: the package compiles and runs with Redblue
v0.16.1, so no `[BLOCKED_BY_CORE]` entry is required.

## Attribution

Follow-up behavior continues to be informed by Python `textwrap` (PSF-2.0), Rust
`textwrap` (MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap`
(MIT), and POSIX `wcwidth`/`fold` conventions. The implementation remains
original pure Redblue with no copied upstream source, C shims, FFI, native
extensions, placeholders, or external processes.

# cli_text_wrap — Slice 3 Final Verification Follow-up

Package: `packages/cli_text_wrap` (pkg-cli-200)
Concept: `cli_cli_text_wrap`

Scope: final Slice 3 confirmation pass after the earlier hardening follow-ups.
No source defect remains: `ops-core/verify.sh cli_text_wrap` exits 0 and every
existing file, public function, constant, and test is preserved unchanged.

## Audit

A deterministic fuzz pass over 2,500 mixed samples (C0/C1 controls, malformed
CSI/OSC/DCS tails, zero-width and combining characters, keycaps, regional
indicators, ZWJ emoji, wide text) found no wrap, wrap_words, truncate, or indent
idempotence or width-bound regressions. No source change was required, so
`src/cli_text_wrap.rbl` and its byte-identical `src/cli_text_wrap.rb` mirror are
untouched.

## Tests

New additive `tests/cli_text_wrap_slice3_final_edge_test.rbl` (4 tests):

- Pathological zero-width-only streams (ZWSP, ZWJ, combining marks, keycap and
  variation selectors) stay one bounded line at width 1, including a 1,800-code
  point all-zero-width word, and truncate exactly at widths 0 and 1.
- A malformed C1 DCS payload containing a hard break stays atomic while the
  visible text after its terminator still wraps and truncates correctly, and
  wrapping is idempotent.
- OSC 8 hyperlink state is reopened/closed deterministically across wrapping
  and truncation, with truncate idempotent at the boundary width.
- A deterministic 200-iteration corpus over controls, malformed C1/CSI/OSC
  sequences, zero-width characters, wide text and emoji keeps wrap, wrap_words,
  truncate and indent stable.

## Verification

- New final-edge suite: 4/4 passing, exit 0.
- Original `tests/cli_text_wrap_test.rb`: 25/25 passing, exit 0 (unchanged).
- All prior canonical, Slice 2, Slice 3, Slice 4, and Slice 5 suites remain
  passing.
- `bash ops-core/verify.sh cli_text_wrap target-repo`: exit 0,
  `[PASS] Package 'cli_text_wrap' passed delta verification (20 test file(s)).`
- `cmp` confirms the canonical `.rbl` source and `.rb` mirror remain identical.

No core blocker was encountered, so no `[BLOCKED_BY_CORE]` entry is required.

## Attribution

Behavior continues to be informed by Python `textwrap` (PSF-2.0), Rust
`textwrap` (MIT/Apache-2.0), Go `muesli/reflow/wordwrap` (MIT), npm `wordwrap`
(MIT), and POSIX `wcwidth`/`fold` conventions. The implementation remains
original pure Redblue with no copied upstream source, C shims, FFI, native
extensions, placeholders, or external processes.
