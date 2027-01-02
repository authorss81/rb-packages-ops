# net_hostname_validate — Slice 2 / Slice 3 / Slice 3.11 Hardening Ledger

Package: `packages/net_hostname_validate` (pkg-net-178)
Concept: `net_net_hostname_validate`

Scope: Continuous hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All earlier public APIs
(`hostname_normalize`, `hostname_is_valid`, `hostname_split_labels`,
`hostname_to_ascii`) and every earlier test are preserved unchanged. The package
remains pure Redblue with no FFI, native shims, external processes, or
placeholder markers.

## Slice 4 review-hardening record (pkg-net-117)

Review round 1 identified a hand-rolled DISALLOWED table with NFKC-unstable
gaps, no NFC step, per-character regex compilation, character counts used for
documented octet bounds, root acceptance, tautological assertions, and several
minor coverage gaps. This slice fixes every finding while preserving the four
existing public APIs and adding a pinned Unicode-version accessor.

`src/net_hostname_validate.rb`:

- Replaced the ad-hoc DISALLOWED ranges with generated Unicode 16.0 tables
  derived from RFC 5892: an exact 256-range NFKC-unstable set (all code points
  where NFKC(cp) differs from cp, covering U+03D0/U+03D1/U+03D5/U+03F0/U+03F1,
  U+0587, and U+0675..U+0677), plus 29 stable RFC 5892/UTS46 exclusions.
- Added a pure-Redblue Unicode NFC implementation using generated Unicode 16.0
  canonical decomposition, combining-class, and primary-composition tables
  (2081 NFD rows, 393 CCC ranges, 1360 composition pairs). The mapping pipeline
  is now lowercase/special-map -> NFC -> validate, both for direct U-labels and
  decoded A-labels. Canonical equivalents (for example `é` and `e` + U+0301,
  `Ω` and U+2126, `Å` and U+212B, decomposed Hangul, and canonical mark
  ordering) converge before validation; remaining NFKC-unstable or uncomposable
  marks reject.
- Cached all property regex patterns as module constants dispatched by
  `nhv_matches_property`; no pattern text is built per character or call.
- Converted every documented octet bound to UTF-8 byte counts via
  `bytes_from_text`: 1024-octet raw input (all APIs), 63-octet ASCII and
  encoded A-labels, 253-octet encoded whole names, and 59-octet Punycode
  suffix/output bounds. Kept mapped U-label/Punycode input bounds explicitly in
  code points (59) with comments, and removed raw Unicode character-count and
  raw Unicode 253-octet pre-split guards so valid long Unicode names whose
  encoded A-labels fit under 253 octets (for example repeated `é` labels) stay
  accepted.
- Rejected `"."`, padded root forms, and empty-label results across
  `hostname_to_ascii`, `hostname_normalize`, `hostname_split_labels`, and
  `hostname_is_valid`; only an ordinary name's single trailing dot remains
  accepted.
- `hostname_is_valid` now delegates once to `hostname_to_ascii` without
  duplicate UTF-8/length scanning.
- Added `hostname_unicode_version()` returning `"16.0"` to pin the Unicode
  snapshot used by the NFC and DISALLOWED tables.
- Kept whitespace behavior explicit: `hostname_normalize` trims only ASCII
  space/tab/CR/LF; VT, FF, and Unicode whitespace remain non-trimmable and
  rejected by every API.

`tests/` updates:

- Replaced tautological expectations in `net_hostname_validate_edge_test.rbl`
  and `net_hostname_validate_test.rb` with hard-coded A-label lists.
- Updated existing suites for the deliberate root rejection, NFC acceptance of
  canonically equivalent forms and U+212B/U+2126, UTF-8 octet raw-input
  boundaries, and the corrected 1024-octet astral/multibyte boundary cases.
- Extended `net_hostname_validate_slice4_review_hardening_test.rbl` from 4 to
  12 tests with: all reviewed NFKC-unstable code points and raw A-labels;
  NFC-equivalence matrix across Latin/Greek/Cyrillic/Vietnamese/Hangul and
  canonical mark ordering; whitespace policy; octet bounds including a 64-octet
  raw U-label and 327-octet raw / 215-octet encoded long Unicode name; atomic
  root rejection; malformed UTF-8/surrogate no-exception contracts; Unicode
  16.0 version pin; and a deterministic 240-case cross-API property fuzz.
  It also documents that confusable homographs are not collapsed because no
  skeleton pass is part of this package's contract.

All test files pass locally, and package metadata, README, and ledger describe
the Unicode 16.0 RFC 5892/UTS46 pipeline and byte/code-point semantics.

Slice 4 review-hardening verification:

- `rb test tests/net_hostname_validate_slice4_review_hardening_test.rbl`:
  12/12 passing, exit 0.
- `rb lint src/net_hostname_validate.rb`: clean (no warnings), exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (24 test file(s)).`

## Slice 3.11 padding, matrix, boundary, and fuzz record

Auto-remediation run: `ops-core/verify.sh net_hostname_validate target-repo`
already passed before this slice, so every existing API, source path, and test
suite was preserved unchanged. This slice adds one defense-in-depth encoder
bound plus a new canonical `.rbl` suite and metadata updates.

`src/net_hostname_validate.rb`:

- Added `NHV_MAX_PUNY_OUTPUT_CHARS` (59), the maximum Punycode suffix that can
  fit after the four-octet `xn--` prefix in a 63-octet label. `nhv_puny_encode`
  now returns `nothing` as soon as the growing suffix would exceed that bound,
  instead of building an oversized string only for `nhv_label_to_ascii` to
  reject it afterward. Public results are unchanged: every caller already
  enforced the same 63-octet A-label limit, and a decoded A-label suffix can
  never exceed 59 octets. This bounds the memory and work done on crafted
  labels while keeping every accepted input identical.

`tests/net_hostname_validate_slice3_11_test.rbl` (9 tests) adds:

- A hyphen and reserved-position matrix: leading, trailing, bare, doubled, and
  reserved positions 3/4 rejected in every label position, while legal interior
  forms (`a-b`, `a--b`, `a-b--c`, `a--bc`, `0--9`, `z9-0z`) stay canonical and
  case-insensitive with trailing-dot stability.
- A strict-versus-normalizing padding matrix: `hostname_normalize` trims only
  ASCII space, tab, CR, and LF while the three strict APIs reject the padded
  name, and non-trimmable whitespace look-alikes (NBSP, vertical tab, form feed,
  OGHAM space, EN QUAD, line/paragraph separators, IDEOGRAPHIC space, NNBSP) are
  rejected by every API including normalization.
- Cross-API invariants for a broad international letter corpus (Greek, Cyrillic,
  Chinese, Korean, Arabic, Hebrew, Devanagari, Bengali, Tamil, Telugu, Kannada,
  Malayalam, Gujarati, Gurmukhi, Odia, Sinhala, Thai, Lao, Georgian, Armenian,
  Ethiopic, Cherokee, Canadian Aboriginal, Deseret, Gothic, and CJK Extension
  B), plus the documented combining-mark rejection cases for vowel-signed Indic
  words.
- Pinned bidi digit-ending A-labels (Arabic-Indic, extended Arabic-Indic, and
  European endings, with and without an interior hyphen) and rejection of
  leading-digit, mixed RTL/LTR, and mixed Arabic-Indic/European digit forms.
- Atomic malformed A-label placement: `xn--` truncations, empty and trailing
  hyphen suffixes, reserved `--`, leading/trailing hyphens, and empty-label
  bodies rejected as a single label, in trailing/leading/interior positions, and
  in multi-label names, with canonical uppercase round-tripping kept valid.
- Explicit astral 4-byte boundary encodings for valid Deseret, Gothic, and CJK
  Extension B code points and for emoji, private-use, and noncharacter code
  points rejected alone, embedded, at label edges, and inside `xn--` suffixes.
- The exact 1,024/1,025-character padded raw-input guard for leading and
  trailing ASCII padding, and the exact 127-label (253-octet) boundary with
  128-label rejection, plus relative, absolute, and empty-label dot forms.
- A deterministic 400-case cross-API fuzz over separators, controls, astral
  letters, RTL text, digits, and international letters, asserting uniform
  rejection or idempotent, splittable, normalizable acceptance across every
  public API.

Slice 3.11 verification:

- `rb test tests/net_hostname_validate_slice3_11_test.rbl`: 9/9 passing, exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (18 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3.10 real-world IDN, RFC 3492 vector, authority, and stress record

Auto-remediation run: `ops-core/verify.sh net_hostname_validate target-repo`
already passed before this slice, so every existing API, source path, and test
suite was preserved unchanged. No source change was required; this slice adds a
new canonical `.rbl` suite plus metadata updates that exercise the remaining
real-world and adversarial intersections.

`tests/net_hostname_validate_slice3_10_test.rbl` (6 tests) adds:

- A pinned real-world IDN corpus (Simplified/Traditional Chinese, Hong Kong,
  Korean, Russian, Egyptian/Jordanian/Omani/Pakistani Arabic, Hebrew, Greek,
  Czech, French, Portuguese, Romanian, Bulgarian, Ukrainian, Kazakh, Georgian,
  Armenian, Ethiopic, Cherokee, Canadian Aboriginal, Thai, Lao, and Runic)
  checked for canonical A-label output, validity, label splitting,
  normalization, uppercase A-label round-tripping, and trailing-dot stability
  across every public API.
- RFC 3492 encode vectors (`bücher`, `mañana`, `例え`, `日本語`, `例子`, `中国`,
  `ß`, `é`, `münchen`) pinned to their A-labels, uppercase canonicalization,
  and rejection of malformed suffixes (`xn--`, `xn---`, `xn--a`, `xn--0`,
  `xn--a-`, `xn--ab--`, `xn--a0`, `xn--zz`, `xn--abc`, trailing-hyphen
  variants, emoji, and a symbol A-label) uniformly across all four APIs and
  inside a multi-label name.
- Exact 63/64-octet boundaries for all-digit and internally hyphenated labels,
  plus numeric/version-like host names (`0`, `00`, `007`, `3com.com`,
  `1e100.net`, `0x7f.1`, IPv4-shaped, and multi-part numeric names) and
  rejection of hyphen-edged, empty-label, port, slash, and percent variants.
- URL/authority injection rejection: scheme, userinfo, port, path, query,
  fragment, backslash, IPv6 brackets, wildcard, SRV underscore, percent
  escapes, CRLF/NUL injection, embedded punycode sigil, and embedded spaces.
  ASCII edge padding keeps the documented strict-versus-normalizing split.
- Separator-adjacent control and look-alike placement: C0 NUL/US, DEL, NEL,
  NBSP, zero-width/joiner characters, line/paragraph separators, and Unicode
  dot/slash/fraction-slash look-alikes never split or hide a label, while
  ordinary ASCII, hyphenated, and IDN names remain valid.
- Deep pathological stress: 5,120/5,121-character inputs, 640-dot runs at the
  start/middle, 500-label names with and without a leading label, and the
  documented root-versus-dot-run semantics, all rejected without label
  splitting and within the normal raw-input guard.

Slice 3.10 verification:

- `rb test tests/net_hostname_validate_slice3_10_test.rbl`: 6/6 passing, exit 0.
- `rb lint tests/net_hostname_validate_slice3_10_test.rbl` and
  `rb lint src/net_hostname_validate.rb`: exit 0 with no warnings.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (17 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 3.9 mapping-equivalence, C1, RTL digit, and idempotence record

Auto-remediation run: `ops-core/verify.sh net_hostname_validate target-repo`
already passed before this slice, so every existing API, source path, and test
suite was preserved unchanged. No source change was required; this slice adds a
new canonical `.rbl` suite that exercises the remaining mapping and
input-boundary intersections.

`tests/net_hostname_validate_slice3_9_test.rbl` (7 tests) adds:

- Thai and Lao SARA AM compatibility equivalence: composed `กำ`/`ກຳ` and their
  explicitly decomposed forms map to the same pinned A-labels
  (`xn--12c2h8c`, `xn--p6c2h8c`) with matching validity, ASCII round-trip,
  label split, normalization, and trailing-dot behaviour, while mark-only
  labels are rejected everywhere.
- An exhaustive C1 control sweep (`U+0080`..`U+009F`) placed alone, embedded,
  at label edges, in interior labels, and inside `xn--` suffixes, rejecting
  every position through all four public APIs.
- Astral emoji, regional indicators, musical symbols, language tags, tag
  spaces, CJK compatibility ideographs, private-use code points,
  noncharacters, and variation selectors rejected alone, embedded, at edges,
  and inside `xn--` suffixes, with Linear B, Gothic, Deseret, and CJK
  Extension B letters kept valid as controls.
- A deterministic 500-case four-character `xn--` suffix fuzz asserting that
  every accepted label is canonical, idempotent, case-insensitive, splittable,
  normalizable, and trailing-dot stable, while every rejection is uniform
  across the other three APIs.
- RTL digit-class and bidi matrices pinning Arabic-Indic, extended
  Arabic-Indic, and European digit endings (`مثال-١`, `مثال-۱`, `مثال-1`,
  `א-١`, `۱۲۳`) to canonical A-labels and rejecting leading-digit RTL forms,
  mixed RTL/LTR letters, and mixed Arabic-Indic/European digit runs.
- The exact 1,024/1,025-character padded raw-input boundary, confirming
  `hostname_normalize` trims the in-limit case while the over-limit case is
  rejected before scanning, and that strict APIs reject the padded in-limit
  input.
- A cross-API idempotence corpus spanning ASCII, IDN, astral, RTL, numeric,
  hyphenated, A-label, and trailing-dot names, asserting validity, ASCII
  round-tripping, label splitting, normalization idempotence, and
  trailing-dot behaviour for all four public APIs.

Slice 3.9 verification:

- `rb test tests/net_hostname_validate_slice3_9_test.rbl`: 7/7 passing, exit 0.
- `rb lint tests/net_hostname_validate_slice3_9_test.rbl`: exit 0 with no
  warnings; the suite is also `rb format --check` clean.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (15 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 3.7 mixed-input fuzzing and residual edge-case record

Auto-remediation run: `ops-core/verify.sh net_hostname_validate target-repo`
already passed before this slice, so every existing API, source path, and test
suite was preserved unchanged. No source change was required; this slice adds a
new canonical `.rbl` suite that exercises untested cross-API intersections.

`tests/net_hostname_validate_slice3_7_test.rbl` (4 tests) adds:

- A deterministic 250-name mixed-input fuzz over a pool spanning LDH letters,
  digits, hyphens, dots, precomposed Latin, CJK, Hebrew, Arabic, Arabic-Indic
  and extended Arabic-Indic digits, sharp s, underscore, percent, soft hyphen,
  ZWJ, fullwidth dot, and line separator. For every generated name it asserts
  cross-API consistency: rejection is uniform, while acceptance is idempotent,
  case-stable on the ASCII form, splittable to the same labels, and normalizable
  to the trailing-dot-free canonical body.
- Root and padded-root semantics for every API: `hostname_normalize` trims the
  documented ASCII edge whitespace around `.`, while `hostname_to_ascii`,
  `hostname_is_valid`, and `hostname_split_labels` reject padded roots; interior
  dot runs and dot-adjacent empty labels are rejected everywhere.
- Reserved `--` positions after case folding and Unicode mapping, including
  uppercase ASCII (`AB--CD`, `A--B--CD`), numeric-leading, three-hyphen, and
  Turkish-umlaut forms (`AÜ--X` rejected, `Ü--X` -> `xn----x-goa`).
- Additional format, separator, private-use, and noncharacter code points
  (soft hyphen, Arabic letter mark, Mongolian vowel separator, zero-width and
  bidi controls, word joiner, interlinear annotations, BOM, private use,
  noncharacters, replacement character, line/paragraph separators, Ogham and
  ideographic spaces) rejected alone, embedded, at label edges, and at every
  label position, while ordinary ASCII, Latin, IDN CJK, and Arabic names still
  convert to their canonical A-labels.

Slice 3.7 verification:

- `rb test tests/net_hostname_validate_slice3_7_test.rbl`: 4/4 passing, exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (13 test file(s)).`
- `rb lint tests/net_hostname_validate_slice3_7_test.rbl`: exit 0 with no
  warnings; the new test file is also `rb format --check` clean.

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 3.6 boundary hardening record

Auto-remediation run: `ops-core/verify.sh net_hostname_validate target-repo`
already passed before this slice, so every existing API, source path, and test
suite was preserved. This slice adds defense-in-depth bounds and a new canonical
`.rbl` edge/boundary suite.

`src/net_hostname_validate.rb`:

- `nhv_puny_decode` now rejects non-text, empty, and over-59-character suffixes
  up front. The public A-label path already enforces the same bound through the
  63-octet label limit, so accepted inputs and all public results are unchanged;
  the guard keeps any internal caller from forcing unbounded Punycode arithmetic.
- `nhv_label_to_ascii` rejects labels whose character count exceeds the 63-octet
  label limit before UTS46 mapping or Punycode work. Any label longer than 63
  characters is necessarily longer than 63 octets and cannot round-trip, so this
  is a performance and malformed-input guard with no behavior change for valid
  names.
- Version bumped to 0.3.6.

`tests/net_hostname_validate_slice3_6_boundary_test.rbl` (6 tests) adds:

- Precomposed Latin-extended letters (`ế`, `Ł`, `Đ`, `Æ`, `Œ`, `ø`, `ħ`, `ŧ`,
  `į`, `ų`, `ž`, `ő`, and a multi-letter label) pinned to canonical A-labels and
  checked through every API, uppercase mapping, trailing dot, and normalization.
- Ten Unicode dash/hyphen look-alikes (U+2010 through U+FF0D) rejected alone,
  embedded, leading, trailing, and as label edges, while ASCII `a-b` stays valid.
- Unicode labels with leading or trailing hyphens after mapping rejected by every
  API, plus the canonical interior-hyphen form `a-ü` -> `xn--a--yka`.
- Numeric and version-like host names (`1.2.3.4`, `999.999.999.999`,
  `256.256.256.256`, `1.2.3.4.5`, `0x7f.1`, `1e100.net`, `a.0.b`, `0.0`,
  `00.00`) kept valid and canonical, including an astral-letter control.
- Astral noncharacters U+10FFFE/U+10FFFF and private-use U+10FFFD/U+10FFF0
  rejected alone and at every label position, while valid Deseret U+10400 still
  encodes to `xn--hj8c`.
- RTL labels with Arabic-Indic, extended Arabic-Indic, and European digits,
  including interior hyphens (`مثال-١`, `مثال-1`, `א-١`), pinned to canonical
  A-labels with trailing-dot stability, and leading-digit RTL forms rejected.

Slice 3.6 verification:

- `rb test tests/net_hostname_validate_slice3_6_boundary_test.rbl`: 6/6 passing,
  exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (12 test file(s)).`
- `rb lint src/net_hostname_validate.rb` and
  `rb lint tests/net_hostname_validate_slice3_6_boundary_test.rbl`: exit 0 with no
  warnings; the new test file is also `rb format --check` clean.

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 3.5 residual edge-case verification record

Auto-remediation run: `ops-core/verify.sh net_hostname_validate target-repo`
already passes against all ten pre-existing test files, so no public behavior or
source file was changed. A new canonical `.rbl` suite was added to cover the
remaining digit-script and padding intersections without touching any working
code.

`tests/net_hostname_validate_slice3_residual_test.rbl` (4 tests) adds:

- Non-RTL digit scripts (Bengali, Thai, Myanmar) and RTL labels ending in
  Arabic-Indic, extended Arabic-Indic, and European digits, each pinned to its
  canonical A-label and checked for validity, ASCII round-tripping, label
  splitting, normalization, and trailing-dot stability. Mixed
  RTL-Devanagari and digit-leading RTL forms are rejected by every API.
- Strict-versus-normalizing ASCII padding behavior around ordinary names and
  the root: `hostname_normalize` trims only space, tab, CR, and LF, while
  `hostname_to_ascii`, `hostname_split_labels`, and `hostname_is_valid` reject
  padded inputs. Embedded tab/newline/CR/space, vertical tab, and form feed are
  rejected by every API.
- RTL and sharp-s A-label canonical matrices (`xn--mgbh0fb`, `xn--9dbne9b`,
  `xn--bcher-kva`, `xn--zca`): uppercase round-tripping, trailing-dot handling,
  normalization of padded A-labels, and strict rejection of padded A-labels.
- Precomposed `é` acceptance versus decomposed/combining `e` + U+0301,
  leading/trailing/interior combining marks, Arabic harakat, and Hebrew points,
  all rejected consistently.

Slice 3.5 verification:

- `rb test tests/net_hostname_validate_slice3_residual_test.rbl`: 4/4 passing,
  exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (11 test file(s)).`
- `rb lint tests/net_hostname_validate_slice3_residual_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 2 edge-case acceptance hardening record

`src/net_hostname_validate.rb`:

- Mirrored the mapped-length bound on the A-label decode path. After an `xn--`
  suffix is decoded and UTS46-mapped, a mapped label longer than
  `NHV_MAX_PUNY_INPUT_CHARS` is rejected before the Punycode canonicality
  re-encode. This is defense in depth for the same 59-character bound already
  enforced on the U-label path and keeps decoder-to-encoder work bounded.
  Public behavior and every accepted input are unchanged. Version bumped to
  0.3.5.

`tests/net_hostname_validate_slice2_hardening_test.rbl` (6 tests) adds:

- Uniform non-text (`nothing`, integers, decimal, booleans) and empty or
  whitespace-only rejection across all four public APIs.
- An exhaustive printable two-character `xn--` suffix fuzz (all non-dot ASCII
  pairs in `0x20..0x7E`) asserting that every accepted label is canonical,
  idempotent, case-insensitive, splittable, and normalizable, and that every
  rejection is consistent across the other three APIs.
- Label edge-hyphen and separator placement, including reserved positions 3/4,
  dot-adjacent hyphens, bare `-`/`--`, and valid interior hyphen forms.
- Root and trailing-dot semantics for relative, absolute, ASCII, and IDN names,
  including double-trailing-dot rejection across every API.
- Mixed-case ASCII and A-label canonicalization/idempotence, including a
  mixed-case `xn--Bcher-KVA` suffix.
- Narrow ASCII whitespace trimming (space, tab, CR, LF only) with vertical tab,
  form feed, non-breaking space, NUL, DEL, C0 controls, and embedded tab/newline
  rejection.

Slice 2 acceptance verification:

- `rb test tests/net_hostname_validate_slice2_hardening_test.rbl`: 6/6 passing,
  exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (10 test file(s)).`
- `rb lint src/net_hostname_validate.rb` and
  `rb lint tests/net_hostname_validate_slice2_hardening_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3.4 spec-compliance hardening record

`src/net_hostname_validate.rb`:

- Added `NHV_MAX_PUNY_INPUT_CHARS` (59). A mapped U-label longer than 59
  characters cannot produce an A-label within the 63-octet limit because an
  A-label is `xn--` plus a Punycode suffix that is never shorter than the
  mapped label. The Unicode path now rejects such labels before calling
  `nhv_puny_encode`, bounding Punycode work on very long mapped labels while
  leaving every previously accepted input unchanged. Version bumped to 0.3.4.

`tests/net_hostname_validate_slice3_4_spec_test.rbl` (8 tests) adds:

- Unicode case-fold expansion: `ß` and `ẞ` canonicalize to the same A-label in
  labels, names, normalization, and trailing-dot forms, while dotted capital I,
  dotted lowercase/uppercase I plus U+0307, and decomposed combining sequences
  are rejected by every API.
- Valid astral letters (Deseret, Gothic, CJK Extension B) encode to pinned
  A-labels and satisfy every API invariant, while emoji, mathematical
  alphanumerics, the maximum code point, tag characters, and variation
  selectors are rejected.
- Compatibility and confusable code points (Kelvin sign, micro sign, long s,
  modifier letters, ligatures, Roman numerals, enclosed alphanumerics,
  fullwidth forms, Ohm sign, Angstrom sign) are rejected, while their plain
  base-letter equivalents remain valid and canonical.
- Contextual joiners (ZWNJ/ZWJ), Arabic tatweel, bidi embedding/override
  controls, and Arabic presentation forms are rejected without affecting valid
  Arabic and Hebrew labels.
- Astral A-labels are canonical, case-insensitive, idempotent, and
  trailing-dot stable for Deseret, Gothic, and CJK Extension B code points.
- The astral encoded-label boundary is exactly 63 octets: 56 repeated CJK-B
  letters encode to `xn--` plus 59 suffix octets and are accepted, while 57
  letters are rejected by every API.
- A single 300-character Unicode label is rejected before Punycode encoding,
  exercising the new mapped-length guard and the raw-input/name limits.
- Non-RTL Unicode decimal digits (Devanagari) are accepted, canonical, and
  idempotent, while Arabic-Indic-only labels and labels mixing RTL letters with
  Devanagari digits are rejected by the bidi context rules.

Slice 3.4 verification:

- `rb test tests/net_hostname_validate_slice3_4_spec_test.rbl`: 8/8 passing,
  exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (9 test file(s)).`
- `rb lint src/net_hostname_validate.rb` and
  `rb lint tests/net_hostname_validate_slice3_4_spec_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 3.3 UTF-8 boundary hardening record

`src/net_hostname_validate.rb`:

- `nhv_label_to_ascii` now treats a `nothing` result from
  `nhv_uts46_map_text` as an invalid label on both the A-label and U-label
  paths, before calling `nhv_codepoints`. This is defense in depth: the mapper
  already returns `nothing` when it cannot emit valid UTF-8, and the guard keeps
  any future internal invariant break from reaching the code-point scanner.
  Public behavior and all accepted inputs are unchanged.

`tests/net_hostname_validate_slice3_utf8_test.rbl` (5 tests) adds:

- Explicit 2-byte (`é`) and 3-byte (`一`) boundary encodings constructed with
  `bytes_text`, confirming they match the equivalent literals and stay
  canonical across `hostname_to_ascii`, `hostname_is_valid`,
  `hostname_split_labels`, and `hostname_normalize`.
- Explicit 2-, 3-, and 4-byte encodings of forbidden C1 controls, Unicode
  spaces, line separators, BOM, replacement/noncharacter code points,
  private-use code points, emoji symbols, disallowed astral letters, and the
  maximum code point. Every public API rejects them.
- Explicit forbidden encodings inside `xn--` A-label suffixes and at the start,
  middle, end, and separator positions of a name, while `example.com` remains
  valid.

Slice 3.3 verification:

- `rb test tests/net_hostname_validate_slice3_utf8_test.rbl`: 5/5 passing,
  exit 0.
- Full package via `bash ops-core/verify.sh net_hostname_validate target-repo`:
  8 test files passing, exit 0.
- `rb lint src/net_hostname_validate.rb` and
  `rb lint tests/net_hostname_validate_slice3_utf8_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 3.2 stress hardening record

`src/net_hostname_validate.rb`:

- `nhv_puny_encode` now rejects any scalar below `0`, above `0x10FFFF`, or in
  the UTF-16 surrogate range before encoding, mirroring `nhv_utf8_encode` and
  `nhv_puny_decode`. Public behavior is unchanged because every existing caller
  already validates its code points first; this is defense in depth so the
  encoder can never emit invalid UTF-8 even if an internal invariant is broken.

`tests/net_hostname_validate_slice3_stress_test.rbl` (7 tests) adds:

- An exhaustive ASCII byte sweep (`0..127`) placing every byte at the start,
  middle, and end of a label and pinning the exact LDH / edge-hyphen rules,
  including the `.` separator (`a.b`) and the absolute trailing-dot form
  (`a.`).
- A fuzz sweep over every single-byte `xn--` suffix (`0x20..0x7E`) plus a
  curated multi-byte suffix set, asserting that every accepted A-label is
  idempotent, normalizes to itself, and splits to a single label, while every
  rejected label returns `nothing`/`no` from every public API.
- An international valid corpus (Latin accents, Greek, Cyrillic, Thai, Lao,
  Armenian, Georgian, Ethiopic, CJK, Hangul, Hebrew, Arabic) verified for
  validity, ASCII round-tripping, normalization idempotence, split equality,
  and one preserved trailing dot.
- A matching invalid Unicode corpus (Indic combining sequences, Arabic
  harakat, astral math/symbol/emoji code points, vulgar fractions, enclosure
  and full-width forms, line separators, private-use, noncharacters,
  unassigned code points, Hebrew points, Thai tone marks) rejected by all APIs.
- A maximum 127-label uppercase name (253 octets) canonicalized to lowercase
  with and without a trailing dot, plus rejection of 255-octet and doubled-dot
  variants.
- Mixed internally hyphenated labels at the exact 253/254-octet total-name
  boundary, including uppercase canonicalization and trailing-dot handling.
- Deterministic one-, two-, and three-character combinations of `a`, `Z`, `0`,
  and `-`, checking edge-hyphen rejection and canonical acceptance invariants.

Slice 3.2 verification:

- `rb test packages/net_hostname_validate/tests/net_hostname_validate_slice3_stress_test.rbl`:
  7/7 passing, exit 0.
- Full package: 9/9 (edge), 15/15 (hardening), 6/6 (slice 3 extra), 8/8
  (slice 3 matrix), 10/10 (slice 3), 7/7 (slice 3 stress), and 22/22
  (original) passing.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification`.
- `rb lint src/net_hostname_validate.rb` and
  `rb lint tests/net_hostname_validate_slice3_stress_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 3.1 extra hardening record

`src/net_hostname_validate.rb`:

- Hardened UTF-8 scalar decoding in `nhv_char_code`. Lead bytes must be in the
  correct range, every continuation byte must be `0x80..0xBF`, overlong `C0/C1`
  forms are rejected, `ED` surrogate sequences are rejected, and `F0/F4`
  overlong/out-of-range forms are rejected. Invalid code units return `-1`
  instead of being decoded into a plausible LDH byte.
- `nhv_is_ascii_text` and `nhv_all_ascii_codepoints` now treat negative decoded
  code points as non-ASCII, closing the remaining path where an invalid byte
  could be mistaken for ASCII.
- No public signatures, return shapes, or documented valid inputs changed.

`tests/net_hostname_validate_slice3_extra_test.rbl` (6 tests) adds:

- Canonical A-labels that decode to raw format, bidi, private-use,
  noncharacter, separator, compatibility, symbol, and combining code points,
  asserting rejection by every public API.
- Canonical A-labels for bidi/format controls (LRM, RLM, embeddings,
  overrides, isolates, BOM, word joiner, ZWSP, ZWNJ, ZWJ) with a valid A-label
  control case.
- 63/64-octet hyphenated ASCII label boundaries with legal internal hyphen
  positions, including append-one-octet rejection.
- The exact 1,024/1,025-character padded raw-input boundary for leading and
  trailing ASCII space, confirming `hostname_normalize` trims the in-limit case
  while the over-limit case is rejected before scanning.
- Unicode dot, fullwidth dot, halfwidth dot, one-dot leader, small fullwidth
  full stop, slash, fraction slash, fullwidth slash, and fullwidth reverse
  solidus injection at the start, middle, and end of labels.
- Canonical uppercase round-tripping and trailing-dot handling at the
  253-octet encoded-name limit, plus 254-octet rejection by every API.

Slice 3.1 verification:

- `rb test packages/net_hostname_validate/tests/net_hostname_validate_slice3_extra_test.rbl`:
  6/6 passing, exit 0.
- Full package: 9/9 (edge), 15/15 (hardening), 6/6 (slice 3 extra), 8/8
  (slice 3 matrix), 10/10 (slice 3), and 22/22 (original) passing.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (6 test file(s)).`
- `rb lint src/net_hostname_validate.rb` and
  `rb lint tests/net_hostname_validate_slice3_extra_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

---

## Slice 3 source changes

`src/net_hostname_validate.rb`:

- Added named limit constants `NHV_MAX_LABEL_OCTETS` (63) and
  `NHV_MAX_NAME_OCTETS` (253), and routed the ASCII label, A-label, total-name,
  and split-label checks through them. Behavior is unchanged; the limits are no
  longer duplicated as magic numbers.
- Added `NHV_PUNY_MAX_INDEX` and `NHV_PUNY_MAX_WEIGHT` guards inside
  `nhv_puny_decode`. A valid A-label can only represent a code point in
  `0..0x10FFFF`, so an accumulated Punycode delta above the guard can never
  decode to a valid label. This keeps crafted, deeply nested digit runs (for
  example `xn--` followed by 59 `9`/`z` bytes or a 500-byte suffix) from
  overflowing the integer arithmetic or doing unbounded work.
- `nhv_puny_decode` now rejects any non-ASCII byte in a Punycode suffix before
  constructing a digit character. The ASCII call path already guarantees this;
  the explicit guard is defense in depth for future callers.
- No public signatures, return shapes, or documented valid inputs changed.

## Slice 3 tests

New canonical `tests/net_hostname_validate_slice3_test.rbl` (10 tests):

- ASCII label length boundaries at 63 and 64 octets; hyphen placement at the
  label edges and at the reserved positions 3/4 (`ab--c` rejected, `a--b`
  accepted) across all public APIs.
- The maximum 127-label name (exactly 253 octets) is accepted with and without
  a trailing dot, while a 128-label name (255 octets) is rejected everywhere.
- Malformed/non-canonical A-labels (`xn--`, `xn--a0`, `xn--zz`, `xn--abc`,
  trailing-hyphen suffixes, reserved `--`, known non-canonical rounds) plus
  canonical A-label acceptance and uppercase round-tripping.
- Punycode overflow resistance: 59-byte all-`9` and all-`z` suffixes (maximum
  63-octet A-label) and a 500-byte suffix are rejected quickly by every API.
- Leading/trailing combining marks, non-NFC sequences, Thai/Lao mark-only
  labels, and Devanagari ZWJ sequences are rejected, while precomposed `é`
  still encodes.
- URL and authority metacharacters (`%`, `@`, `:`, `/`, `\`, `[`, `]`, `*`,
  `?`, `#`, `;`, `,`, `&`, `=`, space) are rejected in hostnames.
- Bidi first-strong and digit-class rules: Hebrew/Arabic LTR digit endings,
  Arabic-Indic digits, Hebrew + Arabic-Indic mixes, and rejection of labels
  beginning with a digit or mixing RTL and LTR letters.
- Mixed Latin/Greek letters and Greek sigma (`Σ`, `ς`, `σ`) canonicalization
  remain stable and idempotent.
- Broad international corpus invariants (Greek, Cyrillic, CJK, Hangul, German
  sharp s, Japanese): validity, ASCII round trips, normalization idempotence,
  and label splitting.
- Raw-input guards at exactly 1,024, 1,025, and 2,048 characters across every
  public API, confirming oversized names are rejected before label scanning.

`tests/net_hostname_validate_slice3_matrix_test.rbl` (8 tests) adds:

- Encoded-label octet boundaries: a Unicode label whose Punycode A-label is
  exactly 63 octets is accepted by every API, while the next length (64) is
  rejected before canonical comparison and in every public operation.
- Encoded total-name boundaries: a Unicode name whose joined A-label body is
  exactly 253 octets is accepted with and without a trailing dot, label
  splitting returns all four encoded labels, and the 254-octet body is
  rejected everywhere.
- Canonical/non-canonical A-label matrix including uppercase input, basic-plus
  encoded labels (`xn--mnchen-3ya`), delimiter-prefixed canonical rounds
  (`xn----x-goa`), and rejection of extra leading delimiters, trailing
  hyphens, and empty suffixes.
- Reserved `--` positions after Unicode mapping (`aü--x`, `üx--y` rejected)
  while legal hyphen placements (`ü--x`, `a-b--c`, `a--bc`) stay valid.
- Numeric dotted host names (`127.0.0.1`, `0.0.0.0`, `255.255.255.255`),
  leading-digit labels, wildcard/authority metacharacters, port/userinfo,
  brackets, scheme slashes, percent escapes, and query/fragment markers.
- Strict rejection of leading, trailing, and embedded ASCII whitespace,
  including tab, CR, LF, vertical tab, and form feed, while
  `hostname_normalize` still trims only the documented edge whitespace.
- Multi-label Unicode total-length stress: 30 `ü` labels (239 encoded octets)
  stay valid with trailing-dot handling, while 40 labels exceed 253 and are
  rejected by every API.
- Idempotent ASCII round-tripping and normalization across Unicode, A-label,
  numeric, hyphenated, and trailing-dot host names.

## Slice 3 verification

- `rb test packages/net_hostname_validate/tests/net_hostname_validate_slice3_test.rbl`:
  10/10 passing, exit 0.
- `rb test packages/net_hostname_validate/tests/net_hostname_validate_slice3_matrix_test.rbl`:
  8/8 passing, exit 0.
- Full package: 22/22 (original), 15/15 (hardening), 9/9 (edge), 10/10
  (slice 3), and 8/8 (slice 3 matrix) passing.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (5 test file(s)).`
- `rb lint src/net_hostname_validate.rb`,
  `rb lint tests/net_hostname_validate_slice3_test.rbl`, and
  `rb lint tests/net_hostname_validate_slice3_matrix_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

---

# Slice 2 Hardening Record (preserved)

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All 22 original tests and every public
API (`hostname_normalize`, `hostname_is_valid`, `hostname_split_labels`,
`hostname_to_ascii`) are preserved unchanged. The package remains pure Redblue
with no FFI, native shims, external processes, or placeholder markers.

## Slice 2 source changes

`src/net_hostname_validate.rb` (mirrored through the
`modules/net_hostname_validate.rb` symlink):

- Added `NHV_MAX_INPUT_TEXT` (1024 characters) and `NHV_ASCII_WHITESPACE`
  (`" \t\n\r"`) constants plus `nhv_is_ascii_whitespace` and `nhv_trim_ascii`
  helpers.
- `hostname_normalize` now trims only ASCII space, tab, carriage return, and
  line feed at the input edges. Previously the generic `text.trim` silently
  stripped NBSP, OGHAM SPACE MARK, the EN QUAD through HAIR SPACE run, line and
  paragraph separators, NARROW NO-BREAK SPACE, MEDIUM MATHEMATICAL SPACE,
  IDEOGRAPHIC SPACE, vertical tab, and form feed. Those characters now reach
  the strict label validators and are rejected instead of being hidden.
  Existing ASCII-padded inputs such as `"  Example.COM  "` and
  `"\tExample.COM\n"` continue to normalize successfully.
- `hostname_normalize` rejects raw input longer than `NHV_MAX_INPUT_TEXT`
  before trimming or label scanning.
- `nhv_split_hostname` rejects raw input longer than `NHV_MAX_INPUT_TEXT`
  before the trailing-dot checks, interior-dot scan, and `split`. This bounds
  work on pathological names with thousands of labels or a multi-kilobyte
  label while remaining far above the largest valid hostname (253 octets, or
  at most 253 input characters after Unicode encoding constraints).
- Every existing validation, mapping, Punycode, IDNA label, bidi, length, and
  return-shape behavior is unchanged.

No public signatures, return shapes, or documented valid inputs were removed.

## Slice 2 tests

Existing `tests/net_hostname_validate_test.rb` (22 tests) is untouched and
still passes.

`tests/net_hostname_validate_hardening_test.rbl` (15 tests) and
`tests/net_hostname_validate_edge_test.rbl` (9 tests):

- ASCII-only normalization trimming around ASCII and Unicode names, root, and
  whitespace-only input, plus rejection of vertical tab, form feed, NBSP,
  OGHAM space, U+2000/U+200A spaces, line/paragraph separators, NNBSP,
  ideographic space, and strict rejection by `hostname_to_ascii` /
  `hostname_is_valid`.
- Oversized raw input rejection for 2,048-character names and 1,100-character
  ASCII padding, covering every public API.
- A complete C0 (U+0000..U+001F), DEL (U+007F), and C1 (U+0080..U+009F)
  control-character sweep inside labels, asserting `nothing`/`no` from all
  public APIs.
- Unicode whitespace and separator rejection inside labels and at normalized
  input edges.
- Format, zero-width, joiner, BOM, bidi embedding/override/isolate,
  private-use, and noncharacter rejection.
- Unicode dot and slash look-alike rejection (`。`, fullwidth dot/slash,
  halfwidth ideographic dot, fullwidth reverse solidus, fraction slash, and
  division slash) while ordinary `example.com` stays valid.
- Idempotence and case canonicalization across an ASCII/Unicode/A-label corpus,
  including `faß.de`, Japanese, Greek, Cherokee, and canonical A-label
  round-trips.
- Root and trailing-dot matrices: `"."`, `"a."`, `".."`, `"..."`, `"a.."`,
  `".a"`, and normalization/strict-predicate differences.
- Malformed and non-canonical A-label rejection (`xn--`, truncated/overflowing
  suffixes, empty encodings, non-canonical rounds, reserved `--` positions),
  plus canonical A-label acceptance.
- Consistent non-text handling (`0`, `1`, `-1`, `3.5`, booleans, `nothing`,
  lists, and records) across all public APIs.
- Total-name boundary checks at 253 and 254 octets with and without a trailing
  dot.
- Pathological stress: 400-label and 600-label names, a 4,096-character label,
  and a 2,048-character name all reject quickly while valid boundary names
  still pass.
- A broad international script corpus (Greek, Cyrillic, CJK, Hangul,
  Vietnamese, Thai), bidi first-strong and digit-context rules, Unicode
  dash/punctuation/symbol and control/format rejection, trailing-dot handling
  for IDNs, normalization idempotence, and multi-label Unicode stress against
  the 253-octet total-name limit.

## Slice 2 verification

- `rb test packages/net_hostname_validate/tests/net_hostname_validate_test.rb`:
  22/22 passing, exit 0 (original suite unchanged).
- `rb test packages/net_hostname_validate/tests/net_hostname_validate_hardening_test.rbl`:
  15/15 passing, exit 0.
- `rb test packages/net_hostname_validate/tests/net_hostname_validate_edge_test.rbl`:
  9/9 passing, exit 0.
- `bash ops-core/verify.sh net_hostname_validate target-repo`: exit 0,
  `[PASS] Package 'net_hostname_validate' passed delta verification (3 test file(s)).`
- `rb lint src/net_hostname_validate.rb` and
  `rb lint tests/net_hostname_validate_hardening_test.rbl`: exit 0 with no
  warnings.

No `[BLOCKED_BY_CORE]` condition was encountered.

## Final review hardening record (pkg-net-117)

- `nhv_canonical_order` now enforces its own `NHV_MAX_NFD_CODEPOINTS` bound and
  a 16-bit segment-position guard, returning `nothing` fail-closed on bypass;
  `nhv_nfc_codepoints` propagates that failure.
- Generated Unicode/IDNA/bidi tables are documented module-private immutable
  constants; regression tests prove importer constant access is blocked and
  mutations of returned rows/caller lists never alter tables or later lookups.
- Removed scratch probe artifacts `tests/_probe_test.rbl`,
  `tests/_probe_gen_test.rbl`, and package-root `_scan.rb`.
- Replaced vacuous slice 9 assertions with fixed version parts, pinned
  independent checksums for all 18 generated tables, and fixed public mapping
  outputs across every table family.
- Added bounded `nhv_codepoints`/`nhv_char_code` seams and a final-review suite
  fuzzing malformed UTF-8 boundaries, single-byte space, scalar boundaries,
  NUL handling, and the explicit Redblue no-malformed-Text limitation.
- Audited host-category predicates against differential URL/SSRF edge forms
  (fullwidth/mapped separators and brackets, mapped IPv6, compression weight,
  embedded IPv4 leading zeros, zone IDs, trailing dots, numeric/hex/octal
  forms, and numeric final labels) and pinned the matrix in tests.

## Resumed Slice 2 hardening verification (2026-12-25)

- Confirmed the final-review exports (`hostname_test_unicode_table_checksums`,
  `hostname_test_utf8_bytes_valid`, `hostname_test_char_code_from_bytes`,
  `hostname_test_char_code`, `hostname_test_codepoints`) are present and
  exported by `src/net_hostname_validate.rb`; the previously failing final
  review assertions now pass (`5/5`).
- Added `tests/net_hostname_validate_slice2_resumed_final_edges_test.rbl`
  with fresh edge/failure coverage for the public pipeline, strict and
  fail-closed host predicates, Unicode table copy isolation, astral scalar and
  multi-byte UTF-8 octet bounds (1024/1025 and 256x4/257x4), and malformed
  byte-seam rejection (`3/3` passing).
- Existing source and test files were preserved without deletion.
