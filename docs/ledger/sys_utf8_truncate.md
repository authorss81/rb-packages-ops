# sys_utf8_truncate — Slice 2 Hardening Ledger

Package: `packages/sys_utf8_truncate` (pkg-sys-215)
Concept: `sys_sys_utf8_truncate`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and deterministic stress coverage. All existing public APIs
(`byte_len`, `char_count`, `char_width`, `str_width`, `truncate_bytes`,
`truncate_width`), manifests, README contract, and both original `.rb` test
suites are preserved unchanged. New canonical files use the `.rbl` extension;
the existing `.rb` source, tests, and module links remain supported.

No `[BLOCKED_BY_CORE]` items were encountered.

## Canonical `.rbl` entry

- `src/sys_utf8_truncate.rbl` is the canonical package entry; `package.json`
  and `rb.toml` now point `main`/`entry` at it.
- `src/sys_utf8_truncate.rb` is preserved as a byte-for-byte mirror of the
  hardened source for existing callers.
- `modules/sys_utf8_truncate.rbl` resolves to the canonical source, while the
  existing `modules/sys_utf8_truncate.rb` link is retained.
- The original `.rb` test files are preserved; `.rbl` mirrors are added so the
  canonical toolchain runs the same suites.

## Source changes

`src/sys_utf8_truncate.rb` was extended and then mirrored byte-for-byte to the
canonical `src/sys_utf8_truncate.rbl`:

- Variation selectors now include both U+FE0E (text presentation) and U+FE0F
  (emoji presentation) as cluster extenders, so a base never separates from
  its selector under width truncation.
- Emoji tag characters (U+E0020 through U+E007F) are treated as cluster
  extenders. Tag sequences for subdivision flags therefore remain one
  two-column cluster instead of a base followed by independent zero-width
  scalars.
- A ZWJ is consumed only when it actually joins two emoji bases. A non-joining
  or trailing ZWJ is left zero-width and is trimmed from width-truncated output
  by the existing output guard, so unrelated text is never swallowed and no
  result ends with a dangling joiner.
- Existing width tables, regional-indicator pairing, keycap promotion,
  skin-tone handling, combining-mark coverage, error messages, zero-limit
  behaviour, and oversized-limit clamping are unchanged.

## Tests

Existing suites (preserved unchanged):

- `tests/sys_utf8_truncate_test.rb` — 5 tests, all passing.
- `tests/sys_utf8_truncate_hardening_test.rb` — 9 tests, all passing.
- `.rbl` mirrors of both suites — 5 and 9 tests, all passing.

New Slice 2 suites:

- `tests/sys_utf8_truncate_slice2_edge_cases_test.rbl` — 8 tests:
  - every UTF-8 encoder width (1, 2, 3, 4 bytes), NUL, empty text, and the
    maximum Unicode scalar;
  - scalar-width boundaries around controls, combining blocks, Hangul Jamo,
    regional indicators, variation selectors, tag characters and U+10FFFF;
  - zero-width marks across Cyrillic, Hebrew, Arabic, Devanagari, Thai,
    enclosing marks, joiners, ZWSP, BOM, selectors and variation supplement;
  - `truncate_bytes` at every inside-code-point boundary for 2-, 3- and 4-byte
    scalars and at the exact full length;
  - `truncate_width` with controls, CRLF, leading combining marks, selectors,
    keycaps, Hangul Jamo and the maximum scalar;
  - emoji tag-sequence preservation and prefix/idempotence invariants for a
    mixed catalog over every byte and width limit;
  - nested truncation agreement with the tighter of two limits.
- `tests/sys_utf8_truncate_slice2_malformed_test.rbl` — 5 tests:
  - every text-only entry point rejects `nothing`, booleans, numbers, lists,
    and records;
  - `char_width` rejects non-text/non-number values and negative, fractional,
    out-of-range, surrogate and oversized code points while accepting 0,
    U+E000 and U+10FFFF;
  - both truncation entry points reject negative, fractional, text, boolean,
    list, record and `nothing` limits, and keep zero as a valid empty result;
  - package-prefixed error messages are asserted for byte, width, character
    and code-point failures;
  - failed calls do not corrupt subsequent valid calls.
- `tests/sys_utf8_truncate_slice2_spec_compliance_test.rbl` — 9 tests:
  - every documented README example for byte length, scalar count, width and
    both truncation functions;
  - wcwidth categories for ASCII, Latin, CJK, Hangul, kana, fullwidth forms,
    Greek, Cyrillic, Hebrew, Arabic, soft hyphen, ZWSP, BOM and C1 controls;
  - regional-indicator pairing for even and odd counts;
  - keycap, skin-tone, variation-selector, family, couple, eye/balloon and
    astronaut ZWJ clusters;
  - non-emoji joiners, script combining marks and the no-dangling-ZWJ rule;
  - Hangul Jamo and emoji tag sequences;
  - prefix, width-bound, UTF-8 round-trip and dangling-joiner invariants across
    realistic mixed-language samples.
- `tests/sys_utf8_truncate_slice2_stress_test.rbl` — 6 tests:
  - 120,000-character ASCII width and truncation with a time bound;
  - 8,000-scalar combining-mark text with one column per base;
  - repeated wide, emoji, skin-tone and flag clusters sampled at every width
    limit plus explicit boundary limits;
  - 2,000-byte mixed UTF-8 text truncated at every byte boundary;
  - a deterministic mixed-script sweep checking prefix, width, byte, UTF-8 and
    idempotence invariants;
  - 9,000 zero-width scalars with zero width, empty zero limit and full output
    at a positive limit.
- `tests/sys_utf8_truncate_slice2_robustness_test.rbl` — 6 tests:
  - C0 controls and DEL are zero width yet still count as scalars and bytes;
  - lone variation selectors, joiners, zero-width spaces, BOM and tag
    characters are measured and truncated predictably;
  - subdivision tag flags remain valid UTF-8 at every byte limit;
  - long combining chains and stacked emoji modifiers stay one cluster;
  - repeated truncation is stable on mixed control, CJK, emoji and flag text;
  - failed calls leave state clean and scalar boundary values are accepted.
- `tests/sys_utf8_truncate_slice2_additional_test.rbl` — 6 tests:
  - text and emoji presentation selectors adjust width without splitting;
  - control and separator scalars are zero width yet preserved;
  - noncharacters, scalar boundaries and NUL survive truncation;
  - odd regional-indicator runs and joiner tails stay bounded;
  - long combining chains stay attached to one base column;
  - malformed arguments fail through catchable runtime errors.
- `tests/sys_utf8_truncate_slice2_hardening_extra_test.rbl` — 6 tests:
  - NUL bytes are counted but zero width;
  - whole-number float limits and code points are accepted;
  - byte truncation backs up across 2-, 3- and 4-byte boundaries;
  - lone multibyte and ZWJ scalars are never split;
  - surrogate and code-point range boundaries are enforced;
  - malformed calls are catchable and do not corrupt state.
- `tests/sys_utf8_truncate_slice2_grapheme_boundary_test.rbl` — 5 tests:
  - CRLF and Unicode line separators stay zero width and prefix-safe;
  - non-breaking, thin and narrow no-break spaces stay one column;
  - the maximum scalar with combining marks and presentation selectors stays
    intact;
  - failed limits around emoji clusters do not poison later calls;
  - zero-width-only prefixes survive every positive byte and width limit.
- `tests/sys_utf8_truncate_slice2_final_edge_test.rbl` — 9 tests:
  - empty text and Unicode noncharacters (U+FDD0, U+FFFE, U+FFFF) are counted,
    measured and truncated consistently;
  - text/emoji presentation selectors (U+FE0E/U+FE0F) and keycaps agree across
    `char_width`, `str_width` and both truncation paths for copyright,
    registered, trademark, arrow, smiley and heart bases;
  - astral white-flag and rainbow-flag ZWJ clusters survive every byte and
    width limit with valid UTF-8 and no dangling joiner;
  - regional-indicator runs of length one through six preserve prefix, width
    and idempotence invariants, including the even-run width-3 boundary;
  - combining marks from Latin, Cyrillic, Hebrew, Arabic, Devanagari and Thai
    stay one column and never split from their base;
  - numeric code points and their encoded text report identical widths for
    every control, combining, Jamo, emoji, tag, variation and maximum-scalar
    boundary tested;
  - hostile text values, numeric limits and code points fail through catchable
    runtime errors and leave later calls clean;
  - oversized byte and width limits clamp to the whole input for common text,
    including zero-width-only control text;
  - a mixed catalog of ASCII, CJK, combining, keycap, flag, tag-flag, control
    and ZWJ samples satisfies prefix, width, UTF-8 and idempotence laws.

## Verification

- `bash ops-core/verify.sh sys_utf8_truncate target-repo`: exit 0,
  `[PASS] Package 'sys_utf8_truncate' passed delta verification (13 test file(s)).`
- `rb lint` on the canonical source and all new `.rbl` suites: clean. The
  pre-existing unused `sut_cw_prev_width` counter was removed after confirming
  it was only assigned and never read.
- `rb format --check` on the new Slice 2 edge, malformed, spec, stress,
  robustness, grapheme-boundary and final-edge suites: clean.

No FFI shims, placeholders, native extensions, or external processes were
introduced. All implementation remains original pure Redblue.

## Attribution

Behavior continues to be informed by Unicode TR11, Rust `unicode-width` and
`unicode-segmentation` (MIT/Apache-2.0), Python `wcwidth` (MIT), Go
`go-runewidth` (MIT), and the POSIX `wcwidth` convention. No upstream source
code, C shims, or FFI are used.

# sys_utf8_truncate — Slice 3 Hardening Ledger

Package: `packages/sys_utf8_truncate` (pkg-sys-225)
Concept: `sys_sys_utf8_truncate`

Scope: Slice 3 hardening for the remaining dangling-joiner tail cases, scalar
and encoding boundaries, malformed argument shapes, modern emoji sequences and
bounded deterministic stress. All existing public APIs (`byte_len`,
`char_count`, `char_width`, `str_width`, `truncate_bytes`, `truncate_width`),
manifests, README contract, `.rb` mirrors and every prior test suite are
preserved unchanged. No `[BLOCKED_BY_CORE]` items were encountered.

## Source changes

`src/sys_utf8_truncate.rbl` and its byte-for-byte `.rb` mirror were extended:

- Added `_sut_prev_start(data, finish)`, a UTF-8-aware backward code-point
  scanner used only by the output guard.
- Hardened `_sut_output` so a trailing U+200D is removed together with any
  directly following zero-width cluster extenders, including U+FE0E/U+FE0F
  presentation selectors, combining marks, emoji skin-tone modifiers and tag
  characters. Previously only a bare trailing U+200D was removed, so a
  dangling joiner followed by a selector or mark could survive truncation.
- The extended trim only fires when the joiner is at the start of the output
  or when a real base scalar exists before the trailing run, and it walks
  iteratively so multiple dangling groups are removed without recursion. This
  keeps valid emoji ZWJ sequences, internal non-emoji joiners and the existing
  zero-width-only stress inputs intact.
- Existing width tables, regional-indicator pairing, keycap promotion,
  variation-selector handling, error messages, zero-limit behaviour and
  oversized-limit clamping are unchanged.

## Tests

All prior suites remain untouched and pass, including both `.rb` originals and
the Slice 2 `.rbl` suites. New canonical Slice 3 suites:

- `tests/sys_utf8_truncate_slice3_dangling_joiner_test.rbl` (4 tests): bare
  joiner plus text/emoji presentation selectors, combining-mark tails,
  joiner-plus-mark before emoji, valid family sequences with a dangling tail,
  internal non-emoji joiners that must survive, and prefix, width, UTF-8 and
  idempotence laws for joiner-tail samples.
- `tests/sys_utf8_truncate_slice3_spec_test.rbl` (4 tests): C0/C1 controls,
  soft hyphen, zero-width spaces, bidi controls, line separators, BOM,
  interlinear annotation and tag boundaries; modern heart-on-fire, astronaut,
  rainbow-flag, pirate-flag, eye/balloon and keycap sequences; every UTF-8
  encoder width from one to four bytes; and oversized byte/width limits for
  empty, ASCII, combining, CJK, emoji, flag and Hangul samples.
- `tests/sys_utf8_truncate_slice3_malformed_test.rbl` (5 tests): whole-number
  float limits and code points obtained through arithmetic, huge limits,
  surrogate and scalar range boundaries, hostile limit shapes, package-prefixed
  error messages, and clean state after failed calls.
- `tests/sys_utf8_truncate_slice3_stress_test.rbl` (3 tests): a 720-column
  joiner-heavy mixed catalog checked across width limits; 500 base characters
  followed by 100 dangling zero-width groups; and a deterministic three-scalar
  sweep over ASCII, controls, wide text, combining marks, joiners, selectors,
  keycaps, modifiers, regional indicators and emoji that verifies prefix,
  width, byte, UTF-8 and idempotence laws at every boundary.

## Verification

- `bash ops-core/verify.sh sys_utf8_truncate target-repo`: exit 0,
  `[PASS] Package 'sys_utf8_truncate' passed delta verification (18 test file(s)).`
- `rb test` on every `.rbl` package test file (including the four new suites)
  exits 0; all 98 `.rbl` package tests pass (16 new Slice 3 tests).
- `rb lint` on the canonical source, `.rb` mirror and all four new suites is
  clean.
- `rb format --check` on all four new suites is clean.
- `src/sys_utf8_truncate.rb` and `src/sys_utf8_truncate.rbl` remain
  byte-for-byte identical.

No FFI shims, placeholders, native extensions or external processes were
introduced. All implementation remains original pure Redblue.

# sys_utf8_truncate — Slice 2 Re-Hardening (pkg-sys-215)

Package: `packages/sys_utf8_truncate` (pkg-sys-215)
Concept: `sys_sys_utf8_truncate`

Scope: re-verify the existing Slice 2/Slice 3-hardened package and close a
remaining keycap edge case without deleting or weakening any existing code,
API, manifest, README contract or test suite. No `[BLOCKED_BY_CORE]` items were
encountered.

## Source change

- Added `_sut_is_keycap_base(code)` and restricted U+20E3 combining enclosing
  keycap promotion to the real keycap bases `#` (U+0023), `*` (U+002A) and
  digits `0`-`9` (U+0030 through U+0039).
- Previously any non-empty base followed by U+20E3 was promoted to two
  columns, so unrelated text such as `a` + U+20E3 was incorrectly widened even
  though it is not a keycap sequence. The stray enclosing mark now stays zero
  width and the base keeps its normal width.
- Valid keycaps (`0`-`9`, `#`, `*`), optional U+FE0F/U+FE0E selectors, word
  joiners, variation selectors, flags, skin tones, tags, dangling-joiner
  trimming, error paths and every other existing width rule are unchanged.
- `src/sys_utf8_truncate.rb` remains a byte-for-byte mirror of the canonical
  `src/sys_utf8_truncate.rbl`.

## Tests

New suite `tests/sys_utf8_truncate_slice2_keycap_scalar_edge_test.rbl`
(6 tests, all passing):

- valid keycap bases `0`-`9`, `#` and `*` promote to two columns both with and
  without U+FE0F, and stay whole under width and byte truncation;
- unrelated bases (`a`, `A`, `+`, `-`, space, `é`, `→`, `☺`, `世`, `🙂`) do not
  gain an emoji column from U+20E3, and truncation keeps the mark attached;
- presentation selectors on non-keycap text stay one column;
- scalar and noncharacter boundaries (U+10FFFE/U+10FFFF) stay measurable when
  a keycap mark follows;
- a deterministic keycap/selector/emoji/joiner sweep over three-scalar samples
  asserts prefix, width-bound, no-dangling-joiner, idempotence, byte-bound and
  UTF-8 round-trip laws;
- zero limits and whole-number float limits remain stable.

All prior `.rb` and `.rbl` suites are preserved unchanged and continue to pass.

## Verification

- `bash ops-core/verify.sh sys_utf8_truncate .`: exit 0,
  `[PASS] Package 'sys_utf8_truncate' passed delta verification (20 test file(s)).`
- `rb lint` is clean on the canonical source, the `.rb` mirror and the new
  suite.
- Source and mirror are byte-for-byte identical.

# sys_utf8_truncate — Slice 2 Auto-Remediation (pkg-sys-215)

Package: `packages/sys_utf8_truncate` (pkg-sys-215)
Concept: `sys_sys_utf8_truncate`

Scope: re-run the delta gate against the already hardened Slice 2/Slice 3
package, confirm every existing API and suite still passes, and add one more
canonical `.rbl` edge-case suite without deleting or weakening any existing
code, manifest, README contract or test. No `[BLOCKED_BY_CORE]` items were
encountered.

## Changes

- No source changes were required: `src/sys_utf8_truncate.rbl` and its `.rb`
  mirror already satisfy the acceptance contract, including byte-safe
  truncation, grapheme-aware width limits, keycap restriction, presentation
  selectors, dangling-joiner trimming and package-prefixed error paths.
- Added `tests/sys_utf8_truncate_slice2_autoremediation_test.rbl` (6 tests):
  - text/emoji presentation selectors and keycaps across `char_width`,
    `str_width`, `truncate_width` and `truncate_bytes`, including U+FE0E on a
    valid keycap base;
  - whole-number float code points compared against their encoded text widths,
    plus U+10FFFF and noncharacter byte/width boundaries;
  - leading zero-width marks, ZWSP/ZWNJ, CRLF, NUL and non-emoji joiners
    staying prefix-safe under both truncation paths;
  - wide text joined by a non-emoji ZWJ never merging clusters, with trailing
    joiners trimmed and internal joiners preserved;
  - package-prefixed catchable runtime errors for hostile text, code-point and
    limit shapes, followed by valid calls to prove state is clean;
  - a deterministic 1,000-sample three-scalar cross-product asserting prefix,
    width-bound, byte-bound, UTF-8 round-trip, no-dangling-joiner and
    idempotence laws.

## Verification

- `bash ops-core/verify.sh sys_utf8_truncate target-repo`: exit 0,
  `[PASS] Package 'sys_utf8_truncate' passed delta verification (22 test file(s)).`
- All prior `.rb` and `.rbl` suites remain unchanged and pass; the new suite
  passes 6/6. No FFI shims, placeholders, native extensions or external
  processes were introduced.
- `rb lint` and `rb format --check` are clean on the new suite; the canonical
  source still lints clean and `src/sys_utf8_truncate.rb` remains a
  byte-for-byte mirror of `src/sys_utf8_truncate.rbl`.

# sys_utf8_truncate — Slice 2 Format-Control Hardening (pkg-sys-215)

Package: `packages/sys_utf8_truncate` (pkg-sys-215)
Concept: `sys_sys_utf8_truncate`

Scope: close remaining wcwidth gaps for Unicode format-control scalars while
preserving every existing API, manifest, README contract, `.rb` mirror and test
suite. No `[BLOCKED_BY_CORE]` items were encountered.

## Source change

- Cross-checked `SUT_ZERO_RANGES` against the Unicode `Mn`, `Mc`, `Me` and `Cf`
  categories. The table already covered the combining-mark and most format
  ranges, but seven format-control ranges fell outside it and were measured as
  one column.
- Added the missing zero-width format-control ranges to both
  `src/sys_utf8_truncate.rbl` and its byte-for-byte `.rb` mirror:
  - U+0600–U+0605 ARABIC NUMBER SIGN through ARABIC FOUR DOTS BELOW;
  - U+06DD ARABIC END OF AYAH;
  - U+070F SYRIAC ABBREVIATION MARK;
  - U+0890–U+0891 ARABIC POUND MARK ABOVE/BELOW;
  - U+08E2 ARABIC DISPUTED END OF AYAH;
  - U+110BD KAITHI NUMBER SIGN;
  - U+110CD KAITHI NUMBER SIGN ABOVE.
- These scalars are now zero width, count as one scalar and keep their UTF-8
  bytes. Because they sit in the zero table, they also behave as cluster
  extenders, so they stay attached to a preceding narrow or wide base and are
  never split by width truncation.
- Existing soft-hyphen, Syriac, Arabic combining-mark, emoji, keycap, flag,
  joiner-trimming and error-path behaviour is unchanged. The range table stays
  sorted with no duplicate entries, so binary lookup remains valid.

## Tests

New suite `tests/sys_utf8_truncate_slice2_format_control_edge_test.rbl`
(5 tests, all passing):

- every newly covered format control is zero width as text and as a numeric
  code point, counts as one scalar, preserves its byte length, survives a zero
  width limit as empty, and is returned whole at positive limits;
- format controls stay attached to Arabic, CJK-wide and emoji bases without
  widening them; zero-width-only prefixes remain prefix-safe;
- a mixed control/Arabic/CJK/emoji/flag catalog is swept at every byte limit
  and across width limits, checking prefix, width-bound, UTF-8 round-trip,
  no-dangling-joiner and idempotence laws;
- oversized whole-number limits and whole-number float limits clamp to the
  whole input, while float code points and control-only strings stay zero
  width;
- hostile negative/fractional limits and out-of-range code points still raise
  package-prefixed catchable errors, with valid calls proving clean state.

All prior `.rb` and `.rbl` suites are preserved unchanged and continue to pass.

## Verification

- `bash ops-core/verify.sh sys_utf8_truncate target-repo`: exit 0,
  `[PASS] Package 'sys_utf8_truncate' passed delta verification (23 test file(s)).`
- The new suite passes 5/5; all prior suites remain unchanged and pass.
- `rb lint` is clean on the canonical source, the `.rb` mirror and the new
  suite. `rb format --check` is clean on the new suite; the pre-existing
  canonical source formatting is left untouched to avoid unrelated churn.
- `src/sys_utf8_truncate.rb` remains a byte-for-byte mirror of
  `src/sys_utf8_truncate.rbl`.

No FFI shims, placeholders, native extensions or external processes were
introduced. All implementation remains original pure Redblue.

# sys_utf8_truncate — Slice 2 Final Acceptance (pkg-sys-215)

Package: `packages/sys_utf8_truncate` (pkg-sys-215)
Concept: `sys_sys_utf8_truncate`

Scope: re-run the Slice 2 hardening acceptance checks against the already
hardened package, preserve every existing API, manifest, README contract, `.rb`
mirror and test suite, and add one more canonical `.rbl` edge-case suite. No
`[BLOCKED_BY_CORE]` items were encountered, so no source changes were needed.

## Changes

- No source changes were required. `src/sys_utf8_truncate.rbl` and its `.rb`
  mirror already implement byte-safe truncation, grapheme-aware width limits,
  keycap restriction, presentation selectors, tag flags, dangling-joiner
  trimming and package-prefixed catchable error paths. They remain
  byte-for-byte identical.
- Added `tests/sys_utf8_truncate_slice2_final_acceptance_test.rbl` (6 tests):
  - numeric code-point widths agree with the width of the same scalar encoded
    as text across controls, combining marks, wide text, flags, selectors,
    tag characters, format controls and U+10FFFF;
  - every keycap base (`0`-`9`, `#`, `*`) stays two columns with or without
    U+FE0E/U+FE0F, and regional-indicator, odd-flag, RI-selector and tag-flag
    sequences stay whole under byte and width limits;
  - dangling ZWJ tails are trimmed in every selector, mark, tag, skin-tone and
    mixed order, including a mark retained before the joiner;
  - non-joiner zero-width tails (ZWNJ, ZWSP, BOM, combining marks, selectors
    and tag characters) remain attached to their base;
  - hostile text, limit and code-point shapes fail through package-prefixed
    catchable runtime errors, while zero limits, whole-number float limits,
    oversized limits and later valid calls stay clean;
  - a deterministic 900-sample, 1-6 scalar law sweep over controls, combining
    marks, joiners, selectors, keycaps, modifiers, flags, tags, wide text and
    emoji checks prefix, width-bound, byte-bound, UTF-8 round-trip, idempotence
    and no-dangling-joiner invariants.

## Verification

- `rb test` on all 24 package test files (both `.rb` originals and every
  `.rbl` suite) exits 0; the new suite passes 6/6.
- `rb lint` and `rb format --check` are clean on the new suite.
- `src/sys_utf8_truncate.rb` remains a byte-for-byte mirror of
  `src/sys_utf8_truncate.rbl`.
- Note: `ops-core/verify.sh` is not present in this checkout, so verification
  was performed directly with the equivalent `rb test` sweep.

No FFI shims, placeholders, native extensions or external processes were
introduced. All implementation remains original pure Redblue.

# sys_utf8_truncate — Slice 3 Conformance Matrix (pkg-sys-225)

Package: `packages/sys_utf8_truncate` (pkg-sys-225)
Concept: `sys_sys_utf8_truncate`

Scope: re-run the delta gate against the already hardened package, preserve
every existing API, manifest, README contract, `.rb` mirror and test suite, and
add one more canonical `.rbl` conformance suite. No source changes were
required and no `[BLOCKED_BY_CORE]` items were encountered.

## Changes

- No source changes: `src/sys_utf8_truncate.rbl` and its byte-for-byte `.rb`
  mirror already implement byte-safe truncation, grapheme-aware width limits,
  keycap restriction, presentation selectors, tag flags, dangling-joiner
  trimming and package-prefixed catchable error paths.
- Added `tests/sys_utf8_truncate_slice3_conformance_matrix_test.rbl` (6 tests):
  - numeric and encoded scalar widths agree for every scalar in the core,
    combining, Jamo, CJK, variation/tag and emoji buckets, including byte
    length, scalar count, full-byte truncation and inside-scalar backup;
  - truncation is monotone, prefix-safe, width/byte bounded, UTF-8 round-trip
    stable, idempotent and free of dangling joiners across a mixed corpus;
  - exact display-width boundaries keep the whole sample at `width` and
    `width + 1`, and `width - 1` only removes whole clusters;
  - empty, space, tab, LF, CR, CRLF and mixed-whitespace inputs stay
    predictable for every length, width and truncation entry point;
  - valid, surrogate, out-of-range, fractional and hostile code points plus
    hostile limit/value shapes follow the documented error contract, and
    whole-number floats behave like integers;
  - a deterministic mixed-cluster cross-product sweep over ASCII, control,
    NUL, Latin, CJK, combining, joiner, selector, keycap, modifier, flag and
    emoji scalars verifies every truncation law at every byte and width limit.

## Verification

- `bash ops-core/verify.sh sys_utf8_truncate target-repo`: exit 0,
  `[PASS] Package 'sys_utf8_truncate' passed delta verification (25 test file(s)).`
- The new suite passes 6/6; every prior `.rb` and `.rbl` suite remains
  unchanged and passes.
- `rb lint` and `rb format --check` are clean on the new suite; the canonical
  source and its `.rb` mirror remain byte-for-byte identical.
- No FFI shims, placeholders, native extensions or external processes were
  introduced. All implementation remains original pure Redblue.
