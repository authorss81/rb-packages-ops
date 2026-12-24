# net_idna_label — Slice 2 Hardening Ledger

Package: `packages/net_idna_label` (pkg-net-208)
Concept: `net_net_idna_label`

Scope: Slice 2 hardening for edge cases, malformed inputs, specification
compliance, and bounded stress testing. All earlier public APIs
(`validate_label`, `to_ascii`, `to_unicode`, `normalize_label`) and every earlier
test are preserved unchanged. The package remains pure Redblue with no FFI,
native shims, external processes, or placeholder markers.

## Residual run

`ops-core/verify.sh net_idna_label target-repo` already passed before this slice,
so the existing source path and 52-test `.rb` suite were preserved. This slice
adds defense-in-depth bounds, a new canonical `.rbl` suite, and metadata
updates. Version bumped to `0.2.0`, then to `0.2.1` when the edge/stress suite
below was added.

## Source hardening

`src/net_idna_label.rb`:

- Added named limits `IDN_MAX_LABEL_OCTETS` (63), `IDN_MAX_NAME_OCTETS` (253),
  `IDN_MAX_LABEL_INPUT_CHARS` (252), `IDN_MAX_NAME_INPUT_CHARS` (1016),
  `IDN_MAX_NAME_INPUT_CODEPOINTS` (254), and `IDN_MAX_PUNY_SUFFIX_OCTETS` (59).
  All previous magic numbers now use these constants with identical behavior.
- `idn_puny_encode` now stops as soon as a generated suffix exceeds 59 octets.
  Any such suffix would produce an A-label longer than 63 octets and was already
  rejected by every caller, so accepted inputs are unchanged while crafted
  labels no longer build an oversized intermediate string.
- `idn_puny_decode` now rejects an overlong suffix immediately. Valid A-label
  suffixes are at most 59 octets because the full label is capped at 63.
- The non-ASCII branch of `idn_label_to_ascii` now rejects a mapped label that
  becomes entirely ASCII, matching the existing `to_unicode` guard. Non-ASCII
  input is expected to produce a real `xn--` A-label, not an ASCII passthrough.
- `idn_is_forbidden_code` now rejects surrogates, the BMP and astral private-use
  ranges, code points above `U+10FFFF`, and noncharacters in every plane
  (`U+FDD0`–`U+FDEF` plus the final two code points of each 65,536-code-point
  plane). These were already rejected through Unicode general-category checks,
  so this is a defense-in-depth guard that does not change accepted inputs.

## Additional edge/stress suite

`tests/net_idna_label_slice2_edge_stress_test.rbl` (9 tests) uses explicit
UTF-8 byte sequences so forbidden astral code points are tested without relying
on escape parsing. It covers:

- Astral noncharacters (`U+1FFFE`, `U+2FFFF`, `U+3FFFE`, `U+EFFFE`, `U+FFFFE`,
  `U+10FFFF`), BMP/astral private-use ranges, variation selectors, and combining
  enclosing marks, alone and embedded in labels and names.
- Format controls, bidi controls, line/paragraph separators, zero-width
  characters, and DEL/C1 controls across all four public APIs.
- Valid astral letters next to those forbidden planes (Deseret `U+10400` and CJK
  Extension B `U+20000`) to prove the new guard is not over-broad.
- Dot-equivalent separator mixtures with root, empty-label, and trailing-root
  structure.
- Normalization-only whitespace trimming across tab, newline, CR, vertical tab,
  form feed, NBSP, em space, and ideographic space.
- Precomposed Latin-1 label round-tripping and rejection of decomposed
  combining sequences.
- Numeric and leading-digit LDH labels plus hostname/root combinations.
- Bidi hyphenated Hebrew/CJK labels and mixed RTL/LTR or mixed digit rejection.
- Malformed, non-LDH, numeric-overflow, and 200-character oversized A-label
  suffixes, including uppercase canonical round-tripping.

## Test hardening

`tests/net_idna_label_slice2_hardening_test.rbl` (12 tests) adds:

- Uniform rejection of non-text values and empty/whitespace-only inputs across
  all four public APIs.
- An exhaustive single-code-point sweep over all 128 ASCII values, pinning LDH
  acceptance, case folding, root-dot handling, and rejection of controls,
  spaces, punctuation, underscore, backslash, and DEL.
- An exhaustive hyphen/reserved-position matrix for every 1- to 5-character
  label over `{a, -, 0}` (363 labels), including reserved positions 3 and 4.
- RFC 3492 and real-world IDN vectors: Chinese, Czech, Japanese, Russian,
  Korean, Greek, German, Thai, Lao, Cherokee, Arabic, and Hebrew labels checked
  for canonical A-label output, uppercase round-tripping, normalization, and
  decode/re-encode stability.
- Astral-plane labels from Deseret, Osage, CJK Extension B, Gothic, Old Italic,
  Adlam, and Old Hungarian, plus emoji, private-use, noncharacter, and maximum
  code point rejection alone and inside names.
- An exhaustive two-character printable A-label suffix sweep (excluding dot)
  asserting every accepted suffix is canonical/idempotent and every rejected
  suffix is uniformly rejected.
- Malformed and overflowing Punycode suffixes, including the exact 63/64-octet
  suffix boundary and a 59-octet accepted suffix.
- UTS46 dot-equivalent separator composition with root, trailing-dot, leading
  empty, doubled, and mixed ASCII-dot forms.
- Non-NFC, compatibility, C0/C1 control, zero-width, noncharacter, fullwidth,
  enclosed, Roman-numeral, and ligature rejection, with precomposed Latin
  accents still accepted.
- The exact 127-label (253-octet) hostname boundary with 128-label rejection,
  plus 4,096-character label/Unicode and 2,048-label raw-input stress.
- Bidi numeral matrices for Arabic-Indic, extended Arabic-Indic, European, and
  mixed digit endings, leading-digit rejection, and mixed RTL/LTR rejection.
- Trimming boundaries for normalization and cross-API idempotence over an
  international corpus (ASCII, Latin, Greek, CJK, Korean, Arabic, Hebrew, Thai,
  Lao, Cherokee, and astral labels).

## Auto-remediation residual run

The auto-remediation step re-checked the committed Slice 2 work with
`ops-core/verify.sh`; the existing source and all prior tests already passed, so
no working code or expectation was removed or rewritten. One additional
canonical `.rbl` suite was added to lock in edge behavior that the earlier
suites covered only indirectly:

`tests/net_idna_label_slice2_extra_edge_test.rbl` (5 tests) adds:

- Extended Unicode whitespace trimming (`U+0085`, `U+1680`, `U+2000`–`U+200A`,
  `U+2028`, `U+2029`, `U+202F`, `U+205F`) in `normalize_label` only, plus
  rejection of non-whitespace format controls (`U+180E`, `U+2060`, `U+FEFF`).
- A single-code-point invariant sweep across punctuation, format, symbol,
  fullwidth, and noncharacter ranges: every rejected code point is uniformly
  rejected by all four APIs, every accepted non-separator code point validates,
  normalizes, re-encodes, decodes, and round-trips, and dot equivalents act only
  as the root separator.
- Mixed U-label/A-label hostname canonicalization, including dot-equivalent
  separators and mixed-case A-labels.
- Exact 63/64-octet label shapes with an internal hyphen and digit plus the
  127-label trailing-root hostname boundary and its over-limit rejection.
- Case-insensitive reserved hyphen positions 3 and 4 versus valid interior
  `--` sequences.

## Verification

- `rb test tests/net_idna_label_slice2_hardening_test.rbl`: 12/12 passing, exit 0.
- `rb test tests/net_idna_label_slice2_edge_stress_test.rbl`: 9/9 passing, exit 0.
- `rb test tests/net_idna_label_slice2_extra_edge_test.rbl`: 5/5 passing, exit 0.
- `rb lint src/net_idna_label.rb`,
  `rb lint tests/net_idna_label_slice2_hardening_test.rbl`,
  `rb lint tests/net_idna_label_slice2_edge_stress_test.rbl`, and
  `rb lint tests/net_idna_label_slice2_extra_edge_test.rbl`: exit 0.
- `bash ops-core/verify.sh net_idna_label target-repo`: exit 0,
  `[PASS] Package 'net_idna_label' passed delta verification (4 test file(s)).`

No `[BLOCKED_BY_CORE]` condition was encountered.

## Specification-edge residual run

This final residual pass preserves every earlier API, source path, and test. It
adds defense-in-depth checks around A-label decoding and another canonical
`.rbl` suite; it does not remove or rewrite any working behavior.

### Source hardening

`src/net_idna_label.rb`:

- `idn_puny_encode` now rejects an empty code-point list before encoding instead
  of returning an empty payload that callers would have to special-case.
- `idn_puny_decode` now rejects an empty suffix, an overlong suffix, and any
  non-ASCII suffix before running the Punycode state machine. All callers already
  supplied ASCII payloads, so valid inputs are unchanged.
- Both A-label decode branches (`to_ascii` and `to_unicode`) now revalidate the
  original lowercase `xn--` label as an LDH label after the canonical re-encode
  comparison. Both Unicode encode branches likewise revalidate the constructed
  A-label before returning it. These are final guards: they reject only values
  that would already have failed canonical round-tripping or the 63-octet limit.

### Additional spec-edge suite

`tests/net_idna_label_slice2_spec_edge_test.rbl` (8 tests) adds:

- Canonical A-label payloads that mix basic and extended Punycode parts,
  including Hebrew/Arabic labels with hyphens and ASCII digits, checked for
  uppercase canonicalization, decode/re-encode stability, and trailing-root
  hostnames.
- A-label vectors produced independently by Python's Punycode codec whose
  decoded forms are symbols, emoji, combining marks, joiners, noncharacters,
  replacement characters, compatibility forms, Roman numerals, or astral
  compatibility characters. All four public APIs reject them alone and inside a
  hostname.
- An exhaustive three-character suffix matrix over `a`, `b`, `z`, `0`, `9`,
  `-`, `_`, `*`, and `!`, extending the earlier two-character sweep and
  asserting that every accepted suffix is canonical/idempotent and every
  rejected suffix is uniformly rejected.
- Exact 58-, 59-, and 60-octet Punycode suffix boundaries (62-, 63-, and
  64-octet labels), including decoded-length checks.
- The 253-octet/127-label hostname boundary expressed with UTS46 ideographic
  dot-equivalent separators, plus trailing-root and 128-label rejection.
- Extended bidi numeral matrices combining Arabic-Indic, extended Arabic-Indic,
  and European digits with Arabic/Hebrew letters, hyphens, and mixed digit
  systems.
- Normalization trimming of mixed tab, ideographic, and line-ending whitespace,
  with interior whitespace, format controls, decomposed marks, and embedded
  dot-equivalent separators still rejected.
- Bounded 8,192-character ASCII, 4,096-character Unicode, and 8,192-character
  hostname stress inputs rejected consistently without partial conversion.

### Verification

- `rb test tests/net_idna_label_slice2_spec_edge_test.rbl`: 8/8 passing, exit 0.
- `rb lint src/net_idna_label.rb`,
  `rb lint tests/net_idna_label_slice2_spec_edge_test.rbl`: exit 0.
- `bash ops-core/verify.sh net_idna_label target-repo`: exit 0,
  `[PASS] Package 'net_idna_label' passed delta verification (5 test file(s)).`

Version bumped to `0.2.2`. No `[BLOCKED_BY_CORE]` condition was encountered.

## Auto-remediation residual verification

The auto-remediation pass re-ran `ops-core/verify.sh` against the committed
Slice 2 work. The source, all four public APIs, and every earlier test already
passed, so no working code or expectation was removed or rewritten. One
canonical `.rbl` suite was added to lock in residual separator, hyphen, case
mapping, mixed-name, and trimming behavior that the earlier suites covered only
indirectly.

`tests/net_idna_label_slice2_residual_edge_test.rbl` (5 tests) adds:

- UTS46 dot-equivalent separators adjacent to a root dot, including ideographic
  and fullwidth separators, mixed ASCII/fullwidth names, trailing-root
  preservation, and uniform rejection of leading, doubled, and mixed empty
  labels.
- Hyphen and reserved positions 3 and 4 around Unicode labels and A-labels,
  including uppercase reserved forms, interior `--` acceptance, and rejection of
  non-canonical `xn--` hyphen variants and mixed names.
- Greek sigma final/non-final UTS46 case mapping (`Σ`, `σ`, `ς`) with canonical
  A-label round-tripping, normalization, and hostname composition, plus
  rejection of the Turkish dotted capital `İ`, which maps through a combining
  mark.
- Mixed A-label/U-label hostnames with mixed case, dot-equivalent separators,
  and trailing roots, checked for idempotent `to_ascii` and
  `ascii -> unicode -> ascii` stability.
- Surrounding-whitespace trimming for sigma and international labels while
  embedded whitespace, embedded separators, and zero-width controls remain
  rejected.

### Verification

- `rb test tests/net_idna_label_slice2_residual_edge_test.rbl`: 5/5 passing,
  exit 0.
- `rb lint tests/net_idna_label_slice2_residual_edge_test.rbl`: exit 0.
- `bash ops-core/verify.sh net_idna_label target-repo`: exit 0,
  `[PASS] Package 'net_idna_label' passed delta verification (6 test file(s)).`

Version bumped to `0.2.3`. No `[BLOCKED_BY_CORE]` condition was encountered.

## Final Slice 2 residual regression run

The auto-remediation gate was green for the source and the other seven suites,
but `tests/net_idna_label_slice2_residual_hardening_test.rbl` had two incorrect
edge expectations. Both were test bugs, not source regressions, so the working
implementation and all prior tests were preserved:

- `a---b` was expected to be accepted, but octets 3 and 4 are `--`, which RFC
  5891 reserves; the expectation now matches the already-correct rejection.
  `a--b` and `abc--d` remain accepted, proving the check is position-specific.
- The representative A-label vector list also contained `["☃", "xn--n3h"]`
  while the same test asserted `xn--n3h` is rejected. Symbols are rejected by
  design (as the original `.rb` suite already asserted), so the snowman vector
  was removed from the accepted list; the rejection assertions stay.

A new canonical `.rbl` suite was added:

`tests/net_idna_label_slice2_final_edge_test.rbl` (5 tests) locks in:

- Exact reserved-hyphen behavior at positions 3 and 4 across mixed case and
  later interior `--` sequences, via `to_ascii`, `validate_label`, and
  `normalize_label`.
- Uniform rejection of symbol/emoji A-labels (`xn--n3h`, `xn--e28h`, `xn--lsa`,
  `xn--d81h`) and their raw Unicode forms, alone and embedded in labels.
- The 63-octet accepted / 64-octet rejected label boundary with an interior
  hyphen and with a leading digit.
- Trimming versus validation separation: surrounding whitespace trims in
  `normalize_label` only, while embedded whitespace, leading roots, doubled
  dots, and dot-equivalent separators still fail.
- Cross-API idempotence over ASCII, Latin, CJK, Cyrillic, Cherokee, and astral
  Deseret labels plus mixed-case A-label hostnames.

### Verification

- `rb test tests/net_idna_label_slice2_residual_hardening_test.rbl`: 11/11
  passing, exit 0.
- `rb test tests/net_idna_label_slice2_final_edge_test.rbl`: 5/5 passing,
  exit 0.
- `rb lint src/net_idna_label.rb` and lint on both touched suites: exit 0.
- `bash ops-core/verify.sh net_idna_label target-repo`: exit 0,
  `[PASS] Package 'net_idna_label' passed delta verification (8 test file(s)).`

Version bumped to `0.2.4`. No `[BLOCKED_BY_CORE]` condition was encountered.

## Operations regression pass

Preserved the source and all eight earlier suites, then added a ninth canonical
`.rbl` suite, `tests/net_idna_label_slice2_ops_regression_test.rbl` (5 tests),
which locks in:

- URL, email, authority, path, query, fragment, and punctuation delimiters
  (`@`, `:`, `/`, `?`, `#`, `&`, `=`, `+`, `~`, `%`, brackets, backslash-like
  separators, and quotes) are rejected by all four public APIs, including when
  mixed with Unicode labels.
- Whitespace trimming remains exclusive to `normalize_label`; `to_ascii`,
  `to_unicode`, and `validate_label` never silently trim surrounding ASCII or
  Unicode spaces.
- A-label case folding composes correctly with trailing roots and all three
  UTS46 dot equivalents, while malformed root/separator combinations fail.
- RFC 5891 reserved-hyphen positions remain exact for digit-only and mixed-case
  labels, including interior and repeated hyphen sequences.
- Cross-API idempotence over mixed-case U-label/A-label hostnames with roots.

### Verification

- `rb test tests/net_idna_label_slice2_ops_regression_test.rbl`: 5/5 passing,
  exit 0.
- `bash ops-core/verify.sh net_idna_label target-repo`: exit 0,
  `[PASS] Package 'net_idna_label' passed delta verification (9 test file(s)).`

Version bumped to `0.2.5`. No `[BLOCKED_BY_CORE]` condition was encountered.

## Property/invariant stress pass

The source, all four public APIs, and the previous nine test suites were
preserved unchanged. One final canonical `.rbl` suite was added to assert
cross-API relationships over deterministic corpora rather than only fixed
vectors:

`tests/net_idna_label_slice2_property_invariant_test.rbl` (6 tests) locks in:

- Label agreement between `validate_label`, `to_ascii`, and `normalize_label`
  across ASCII, Unicode, A-label, hyphen, malformed, and whitespace inputs,
  including `ascii -> unicode -> ascii` and `unicode -> ascii -> unicode`
  stability.
- Hostname round-tripping for roots, trailing roots, dot-equivalent separators,
  mixed A/U labels, IPv4-shaped text, the exact 253-octet body, and the
  127-label boundary, plus rejection of empty labels and a 128-label name.
- Separation of trimming from validation: `normalize_label` trims surrounding
  ASCII and Unicode whitespace while `to_ascii`, `to_unicode`, and
  `validate_label` remain strict.
- An exact ASCII label boundary sweep from 1 through 65 octets, proving every
  accepted label is at most 63 octets, idempotent, and reversible.
- A Punycode output sweep over 1 through 60 repeated `ü` code points, proving
  every accepted A-label stays within 63 octets, starts with `xn--`, and
  decodes back to the same U-label.
- Identical case folding for plain ASCII labels plus rejection of reserved
  `--` at positions 3 and 4 after folding.

### Verification

- `rb test tests/net_idna_label_slice2_property_invariant_test.rbl`: 6/6
  passing, exit 0.
- `rb lint tests/net_idna_label_slice2_property_invariant_test.rbl`: exit 0.
- `bash ops-core/verify.sh net_idna_label target-repo`: exit 0,
  `[PASS] Package 'net_idna_label' passed delta verification (10 test file(s)).`

Version bumped to `0.2.6`. No `[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 hardening pass

Package: `packages/net_idna_label` (pkg-net-218)
Concept: `net_net_idna_label`

Scope: Slice 3 edge cases, malformed inputs, specification compliance, and
bounded stress. All earlier public APIs (`validate_label`, `to_ascii`,
`to_unicode`, `normalize_label`), the existing source path, and all ten earlier
test suites were preserved unchanged. The package remains pure Redblue with no
FFI, native shims, external processes, or placeholder markers.

### Repository state found

`ops-core/verify.sh net_idna_label target-repo` already exited 0 with the ten
Slice 1/2 suites (10 test files, 118 tests). No failing edge-case test or source
blocker was present, so no working code or expectation was deleted or rewritten.
The source was additionally cross-checked against Python's `idna` 3.11 codec
over contract, real-world IDN, single-code-point, and 2,312-input randomized
corpora: every accepted label produced the same canonical A-label and U-label as
the reference codec, and the only `to_ascii` acceptance differences were the
documented root-dot forms (`.`, `。`, `．`, `｡`). Rejections beyond the
reference are the documented hostname-focused subset (combining-mark scripts,
NFKC-unstable compatibility forms, joiners, and symbols).

### Additive Slice 3 suites

`tests/net_idna_label_slice3_spec_compliance_test.rbl` (8 tests) pins:

- Canonical RFC 3492 / UTS46 vectors across Latin, Greek, Cyrillic, CJK, Korean,
  Arabic, Hebrew, Thai, Lao, Cherokee, and astral Deseret labels, including
  uppercase-to-lowercase casefold vectors (`Россия`, `𐐀`, Mtavruli `ᲐᲑ`) and
  Cherokee canonical uppercase.
- A-label case folding and basic-part canonicalization for mixed-case `xn--`
  payloads over Latin, CJK, Hebrew, and astral labels.
- Exact 63-octet accepted / 64-octet rejected ASCII labels, including plain,
  interior-hyphen, leading-digit, and trailing-digit shapes.
- Exact 59-octet Punycode suffix boundary: 57 repeated `ü` accepted at exactly
  63 octets and 58 repeated `ü` rejected, with round-trip and idempotence.
- Exact 253-octet hostname body and 127-label boundaries, with trailing root
  accepted and 254-octet / 128-label names rejected.
- UTS46 dot-equivalent (`U+3002`, `U+FF0E`, `U+FF61`) composition with roots and
  mixed case, plus rejection of leading, doubled, and mixed empty labels.
- RFC 5891 reserved-hyphen positions 3 and 4 for mixed case, digits, interior
  `--`, and `xn---`/`----` malformed forms.
- Bidi numeral direction rules: extended Arabic-Indic, Arabic-Indic, European,
  and mixed digit systems with Arabic/Hebrew letters, matching the reference
  codec's accept/reject split.

`tests/net_idna_label_slice3_malformed_test.rbl` (7 tests) pins:

- Uniform non-text rejection (`nothing`, booleans, numbers, lists, records) at
  every public API.
- Empty and structure-only roots, leading/trailing/doubled dots, and
  dot-equivalent empty-label forms.
- Malformed and non-canonical A-labels (`xn--`, `xn---`, numeric overflow,
  overlong suffixes, underscore/star/bang payloads, polar vectors), plus
  URL/email-wrapped A-labels.
- NFKC-unstable fullwidth, enclosed, Roman-numeral, ligature, and compatibility
  forms rejected rather than transliterated, while precomposed `Å`/`münchen`
  still encode.
- C0/C1 controls, DEL, whitespace, NBSP, soft hyphen, joiners, format controls,
  line/paragraph separators, BMP noncharacters, astral noncharacters, emoji, and
  astral private-use code points, alone and embedded in labels/A-labels, while
  a valid astral Deseret letter still round-trips.
- URL, email, authority, path, query, fragment, and ASCII punctuation
  delimiters rejected at every API.
- Bounded 4,096-character ASCII/Unicode and 2,048-label stress inputs rejected
  without partial conversion, including whitespace-padded variants.

`tests/net_idna_label_slice3_stress_test.rbl` (6 tests) adds deterministic
sweeps and invariants:

- ASCII length sweep from 1 through 130 octets: acceptance is exactly `<= 63`,
  and every accepted label is idempotent and reversible.
- Repeated-`ü` sweep from 1 through 60 code points: acceptance is exactly
  `<= 57`, every accepted A-label starts with `xn--`, stays `<= 63` octets, and
  round-trips.
- Exhaustive 343-suffix sweep over `{a,b,z,0,9,-,_}` for three-character
  A-label payloads: every accepted suffix is canonical/idempotent and every
  rejected suffix is uniformly rejected by all four APIs.
- Cross-script label combinations (Latin, CJK, Cyrillic, Greek, Thai, Lao,
  Cherokee, Korean, astral Deseret) either fail closed or remain canonical,
  with `ascii -> unicode -> ascii` stability.
- A 100-pair hostname corpus with exact expected A-labels, trailing roots, and
  the 253-octet/254-octet boundary.
- Twenty repeated mixed-call rounds over a 22-value valid/invalid corpus,
  asserting validation, normalization, and cross-API idempotence stay stable.

### Verification

- `rb test tests/net_idna_label_slice3_spec_compliance_test.rbl`: 8/8 passing,
  exit 0.
- `rb test tests/net_idna_label_slice3_malformed_test.rbl`: 7/7 passing, exit 0.
- `rb test tests/net_idna_label_slice3_stress_test.rbl`: 6/6 passing, exit 0.
- `rb lint src/net_idna_label.rb` and lint on all three new suites: exit 0.
- `bash ops-core/verify.sh net_idna_label target-repo`: exit 0,
  `[PASS] Package 'net_idna_label' passed delta verification (13 test file(s)).`

Version bumped to `0.3.0`. No source behavior changed and no
`[BLOCKED_BY_CORE]` condition was encountered.

## Slice 3 final residual pass

The source, all four public APIs, and every earlier test suite were preserved.
Only additive hardening and tests were applied; no working expectation was
deleted or rewritten. The previously unreported
`tests/net_idna_label_slice3_extra_hardening_test.rbl` suite (8 tests) was
re-verified and is recorded here alongside the new final-edge suite.

### Source hardening

`src/net_idna_label.rb`:

- `idn_label_input_size_ok` now also rejects inputs whose UTF-8 byte length
  exceeds `IDN_MAX_LABEL_INPUT_CHARS` (252). For valid text this is redundant
  with the 63-code-point cap, but it fails oversized multibyte input before the
  code-point scan.
- `idn_hostname_input_size_ok` now also rejects inputs whose UTF-8 byte length
  exceeds `IDN_MAX_NAME_INPUT_CHARS` (1016). This matches the existing
  character/code-point caps and adds a direct encoded-size guard.

Accepted labels and hostnames are unchanged.

### Additive final-edge suite

`tests/net_idna_label_slice3_final_edge_test.rbl` (6 tests) locks in:

- Root and dot-equivalent structure: `.`, `U+3002`, `U+FF0E`, and `U+FF61`
  roots; trailing-root preservation; and rejection of leading, doubled, mixed,
  and embedded empty labels.
- Mixed-case A-label canonicalization (`XN--MNCHEN-3YA`, `XN--FIQS8S`,
  `Xn--Wj8c`), normalization whitespace trimming, and hostname composition with
  dot-equivalent separators.
- LDH digit-only and leading-digit labels, interior `--` acceptance, and exact
  rejection of reserved hyphens at positions 3 and 4 plus malformed A-label
  hyphen forms.
- Exact 63-octet accepted / 64-octet rejected ASCII labels, the 57/58 repeated
  `ü` Punycode suffix boundary (63-octet accepted A-label), and the 253-octet /
  127-label hostname boundary with trailing-root and 128-label rejection.
- Crafted Punycode payloads with long numeric and alphabetic suffixes that would
  overflow the decoder, rejected uniformly by all four APIs.
- Cross-API idempotence over an ASCII, Latin, Cyrillic, CJK, Korean, Arabic,
  Hebrew, Cherokee, astral, and mixed-case A-label corpus.

### Verification

- `rb test` over all 14 canonical `.rbl` suites: 108/108 passing, exit 0 for
  every file.
- `rb test tests/net_idna_label_test.rb`: 52/52 passing, exit 0.
- `rb lint src/net_idna_label.rb` and lint on
  `net_idna_label_slice3_final_edge_test.rbl`: exit 0.
- Combined package suite: 160 tests passing, 0 failed.

Version bumped to `0.3.1`. No `[BLOCKED_BY_CORE]` condition was encountered.
