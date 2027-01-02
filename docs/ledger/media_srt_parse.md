# media_srt_parse — Slice 2 Hardening Ledger

Package: `packages/media_srt_parse` (pkg-media-213)
Concept id: `media_media_srt_parse`

Scope: Slice 2 hardening for edge cases, malformed inputs, SubRip
serialization safety, and deterministic stress coverage. All existing public
APIs and the original 35-test `.rb` suite are preserved unchanged. The package
stays pure Redblue with no FFI, native shims, external processes, or
placeholder markers.

## Source changes

Canonical source: `src/media_srt_parse.rbl`. The original
`src/media_srt_parse.rb` remains in place for compatibility, and the package
loader prefers `.rbl`. `package.json` and `rb.toml` now point at the canonical
`.rbl` entry point.

- Added `_msp_safe_text_lines`, an injection guard used by `format_srt`,
  `shift_timing`, and `merge_cues`. It rejects cue text containing a numeric
  line immediately followed by a valid timing line. The parser deliberately
  accepts cues without a blank separator, so this text shape could otherwise
  serialize as one cue but read back as two cues.
- `format_srt` validates each cue's text before emitting a block.
- `shift_timing` validates cue text before rebuilding cue records.
- `merge_cues` validates every input cue and revalidates the combined text after
  merging, so two individually safe cues cannot produce an unsafe merged cue.
- Existing hardening is retained: BOM stripping; CR, CRLF, NEL, U+2028, and
  U+2029 line-ending normalization; optional/padded indexes; comma or dot
  fractions with one to three digits; long hours; cue settings; safe-integer
  timestamp bounds; blank-line rejection; settings line-break and `-->`
  rejection; offset clamping; nested-track flattening; stable sorting; and
  identical-adjacent-text de-duplication.

No public function signatures, return shapes, or documented valid inputs were
removed.

## Tests

- `tests/media_srt_parse_test.rb` — preserved original suite (35 tests).
- `tests/media_srt_parse_test.rbl` — canonical Slice 2 suite (26 tests):
  nominal field/round-trip coverage; BOM and mixed line endings; optional,
  padded, zero, and large indexes; multiline text and settings; empty and
  BOM-only documents; missing blank separators; malformed document matrices;
  timestamp precision, padding, rejection, and safe-integer boundaries;
  `format_srt` aliases, lists, CRLF, empty text, malformed cues, malformed
  options, and injection guards; shift offset forms, clamping, and failures;
  merge overlap, gap, sorting, tracks, duplicates, empty text, zero-length
  cues, malformed inputs, and cross-cue injection; final-newline and
  separator/Unicode boundary probes; plus 1,000-cue parse/format and
  1,500-cue shift/merge stress gates.

## Verification

- `rb test tests/media_srt_parse_test.rbl`: 26/26 passing, exit 0.
- `rb test tests/media_srt_parse_test.rb`: 35/35 passing, exit 0.
- `bash ops-core/verify.sh media_srt_parse target-repo`: exit 0,
  `[PASS] Package 'media_srt_parse' passed delta verification (2 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.

---

# media_srt_parse — Slice 3 Hardening Ledger

Package: `packages/media_srt_parse` (pkg-media-223)
Concept id: `media_media_srt_parse`

Scope: Slice 3 hardening for edge cases, malformed inputs, SubRip
specification compliance, error paths, and deterministic stress testing. All
existing public APIs and every existing test file are preserved unchanged. The
package remains pure Redblue with no FFI, native shims, external processes,
placeholders, or TODOs.

## Source changes

Canonical source: `src/media_srt_parse.rbl`. The original
`src/media_srt_parse.rb` remains in place for compatibility.

- Timestamp field widths are now explicit. Hours remain unbounded by digit
  count (subject to the safe-integer limit), while minutes and whole seconds
  must use one or two digits. Over-wide fields such as `00:000:01,000` and
  `00:00:001,000` are rejected instead of being silently read as zeroes.
- Negative fractional cue times are rejected before rounding. Values such as
  `-0.4` can no longer round to zero and pass validation.
- A present `text` field is validated even when a separate `lines` field is
  supplied. Malformed primary text (`text: 7` plus valid `lines`) is rejected
  rather than silently ignored. Valid text still takes precedence over
  `lines`, and an absent or `nothing` text field still falls back to `lines`.
- Merge gap comparison no longer computes `finish + gap` directly. The new
  `_msp_within_gap` helper compares `start - finish` only when needed, avoiding
  unsafe-adjacent addition while preserving the existing touching/overlap
  semantics.
- Removed a redundant internal variable assignment in the merge result loop so
  the canonical source lints without warnings.

No public function names, signatures, return shapes, or documented valid inputs
were removed or changed.

## Tests

- `tests/media_srt_parse_test.rb` — preserved original suite (35 tests).
- `tests/media_srt_parse_test.rbl` — preserved Slice 2 suite (26 tests).
- `tests/media_srt_parse_slice3_malformed_test.rbl` — 8 tests:
  malformed document matrices (missing arrows, duplicate arrows, missing
  endpoints, backwards cues, over-wide fields, unsafe indexes, repeated BOMs,
  whitespace-only injections); malformed timestamp matrices; malformed cue
  records covering time aliases, text/lines shapes, settings, blank-line
  injections, and numeric-line-plus-timing injections; format option matrices;
  shift offset and overflow failures; merge gap, nested-track, and cue
  failures; cross-cue and combined-text injection; and caller-container
  immutability after rejected and successful calls.
- `tests/media_srt_parse_slice3_spec_test.rbl` — 9 tests:
  legal timestamp widths and fraction scaling; rollover boundaries through the
  full day and safe-integer maximum; LF, CRLF, CR, NEL, LS, and PS
  normalization plus BOM placement; optional, padded, tab-wrapped, zero,
  leading-zero, and maximum-safe indexes; settings spacing and multiline text
  preservation; start/time/text/lines alias precedence and renumbering;
  numeric, timestamp, millisecond, short-`ms`, second, fractional-second, and
  conflicting offset forms; merge thresholds, sorting, settings precedence,
  duplicate de-duplication, empty text, and nested tracks; and Unicode,
  normalized-separator, and empty-cue round trips.
- `tests/media_srt_parse_slice3_stress_test.rbl` — 5 tests:
  2,500 varied cues through format/parse/format without structural drift; a
  576-point hours/minutes/seconds/milliseconds timestamp grid plus safe-integer
  endpoints; 2,000-cue overlapping and disjoint shift/merge stress; four
  500-cue nested tracks with two gap thresholds and 20 empty tracks; and a
  6,561-case generated malformed-timestamp corpus that must either raise a
  catchable error or round trip exactly through `format_timestamp` and
  `parse_timestamp`.

## Verification

- `rb test tests/media_srt_parse_slice3_malformed_test.rbl`: 8/8 passing,
  exit 0.
- `rb test tests/media_srt_parse_slice3_spec_test.rbl`: 9/9 passing, exit 0.
- `rb test tests/media_srt_parse_slice3_stress_test.rbl`: 5/5 passing, exit 0.
- `rb test tests/media_srt_parse_test.rbl`: 26/26 passing, exit 0.
- `rb test tests/media_srt_parse_test.rb`: 35/35 passing, exit 0.
- `rb lint` passes for the canonical source and every test file.
- `bash ops-core/verify.sh media_srt_parse target-repo`: exit 0,
  `[PASS] Package 'media_srt_parse' passed delta verification (5 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.

---

# media_srt_parse — Slice 2 Follow-Up Hardening

Scope: close the remaining settings-boundary gap and extend the preserved Slice
2 surface with more edge, overflow, and mixed round-trip probes. No existing
test or public API was removed or changed.

## Source changes

- Cue settings are now checked for line breaks before whitespace trimming.
  Previously a sanitized-looking value such as `"\nX1:1"` or `"X1:1\n"` was
  trimmed to `"X1:1"` and accepted even though the documented contract forbids
  any line break in settings. The raw value is rejected instead, while ordinary
  leading/trailing spaces and tabs are still trimmed from valid settings.
- `_msp_has_line_break` also recognizes vertical tab (`U+000B`) and form feed
  (`U+000C`) as line-break characters, so settings cannot smuggle in other
  Unicode line separators.

## Tests

- `tests/media_srt_parse_slice2_hardening_test.rbl` — 6 tests:
  leading/trailing line-break and control-separator settings rejection while
  valid spacing still trims; the same settings guard enforced through
  `shift_timing` and `merge_cues`; exact fractional offset/gap rounding at
  0.001-second and 0.5-millisecond boundaries plus overflow rejection;
  safe-integer timestamp formatting/parsing and maximum-gap merging; BOM
  ownership inside cue text plus trailing-numeric and timing-text boundaries;
  and a 600-cue mixed empty-text/settings round trip.

## Verification

- `rb test tests/media_srt_parse_slice2_hardening_test.rbl`: 6/6 passing,
  exit 0; `rb lint` passes for the new source and test file.
- `bash ops-core/verify.sh media_srt_parse target-repo`: exit 0,
  `[PASS] Package 'media_srt_parse' passed delta verification (6 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.

## Attribution

SubRip parsing and serialization semantics remain modelled on the npm `srt`
package (MIT) and go-astisub (MIT), as recorded in `rb.toml`. This package is an
original pure Redblue implementation with no copied upstream source code and no
FFI shims.

---

# media_srt_parse — Slice 2 Edge Follow-Up (pkg-media-213)

Scope: auto-remediated hardening pass. Every existing public API and test file
is preserved. The pass adds regression coverage, makes the line-separator
handling consistent, and documents the result.

## Source changes

- `_msp_normalize_newlines` now treats vertical tab (`U+000B`) and form feed
  (`U+000C`) as line separators. `_msp_has_line_break` already rejected them in
  cue settings, so input documents and cue text now recognize the same set of
  line separators instead of passing those control characters through verbatim.
- `_msp_make_cue` now stores the normalized text produced by
  `_msp_split_text_lines`, so `parse_srt`, `shift_timing`, and `merge_cues`
  all return the documented `text` shape (lines joined by `\n`) rather than
  retaining CR, NEL, U+2028, U+2029, vertical tab, or form feed bytes. The
  `lines` field was already normalized; this makes `text` consistent with it.
- Blank-line injection through control separators remains rejected in
  `format_srt`, `shift_timing`, and `merge_cues`.

No public function signatures, return shapes, or documented valid inputs were
removed.

## Tests

- `tests/media_srt_parse_slice2_edge_test.rbl` — 8 tests:
  separator-free indexed cues with padded/zero indexes and empty text;
  tab/space tolerance around the timing arrow plus whitespace-tolerant
  `parse_timestamp` fields; default/`nothing` format options and unrelated
  option keys; merge chains that retain the first non-empty settings and
  de-duplicate repeated text; nested tracks with empty tracks around real
  cues; fully negative shift clamping and timestamp/`ms` offsets; trailing or
  leading cue-text newlines, blank line lists, vertical-tab/form-feed
  settings, non-integer indexes, and whitespace orphan blocks all rejected
  with catchable errors; and a deterministic 400-cue separator-free
  format/parse round trip.
- `tests/media_srt_parse_slice2_edge_followup_test.rbl` — 4 tests:
  vertical-tab and form-feed input documents with BOM and blank separators;
  control separators normalized through `parse_srt`, `format_srt`,
  `shift_timing`, and `merge_cues`; blank-line injection attempts through
  control separators rejected with catchable errors in all three writers; and
  a deterministic 250-cue round trip for each control separator.

## Verification

- `rb test tests/media_srt_parse_slice2_edge_test.rbl`: 8/8 passing, exit 0.
- `rb test tests/media_srt_parse_slice2_edge_followup_test.rbl`: 4/4 passing,
  exit 0.
- `rb lint tests/media_srt_parse_slice2_edge_test.rbl`: exit 0.
- `rb lint tests/media_srt_parse_slice2_edge_followup_test.rbl`: exit 0.
- `rb lint src/media_srt_parse.rbl`: exit 0.
- `bash ops-core/verify.sh media_srt_parse target-repo`: exit 0,
  `[PASS] Package 'media_srt_parse' passed delta verification (8 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.
