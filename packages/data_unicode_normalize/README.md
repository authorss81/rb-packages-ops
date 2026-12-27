# data_unicode_normalize

Pure Redblue Unicode normalization for NFC, NFD, NFKC and NFKD. The package
performs canonical and compatibility decomposition, canonical combining-mark
ordering, canonical composition and algorithmic Hangul syllable handling. It
uses no FFI, C shim or host dependency.

Concept id: `data_data_unicode_normalize`

The tables and behavior follow the Unicode Standard UAX #15 and the Unicode
Character Database. They are informed by Python `unicodedata` (PSF-2.0), Rust
`unicode-normalization` (MIT/Apache-2.0) and Go `golang.org/x/text/unicode/norm`
(BSD-3-Clause).

## Import

```redblue
import data_unicode_normalize to N
```

## API

### `normalize_nfc(text)`

Returns canonical composition of the fully canonically decomposed text.
Sequences such as `e` plus U+0301 become U+00E9, and Hangul jamo compose into
syllables.

```redblue
expect N.normalize_nfc("e\u0301") to be "\u00e9"
expect N.normalize_nfc("\u1100\u1161\u11a8") to be "\uac01"
```

### `normalize_nfd(text)`

Returns canonical decomposition followed by canonical ordering. Hangul
syllables and singleton decompositions are expanded.

```redblue
expect N.normalize_nfd("\u00e9") to be "e\u0301"
expect N.normalize_nfd("\u212b") to be "A\u030a"
```

### `normalize_nfkc(text)` and `normalize_nfkd(text)`

Apply compatibility decomposition before composition (NFKC) or without
recomposition (NFKD). Compatibility characters such as the `fi` ligature are
expanded, while canonical forms leave them unchanged.

```redblue
expect N.normalize_nfkc("\ufb01") to be "fi"
expect N.normalize_nfkd("\u2460") to be "1"
expect N.normalize_nfd("\ufb01") to be "\ufb01"
```

### `normalize(text, form)`

Dispatches to one of `"nfc"`, `"nfd"`, `"nfkc"` or `"nfkd"`. Form names are
case-insensitive.

### `is_normalized(text, form)`

Returns `yes` when the text is already in the requested normalization form and
`no` otherwise.

```redblue
expect N.is_normalized(N.normalize_nfd("\u00e9"), "nfd") to be yes
expect N.is_normalized("e\u0301", "nfc") to be no
```

### `quick_check(text, form)`

Returns the UAX #15 quick-check status as `"yes"`, `"no"` or `"maybe"`.
`"maybe"` means a combining mark or Hangul jamo may compose with what precedes
it, so a full check is still required.

```redblue
expect N.quick_check("plain", "nfc") to be "yes"
expect N.quick_check("e\u0301", "nfc") to be "maybe"
expect N.quick_check("\u00e9", "nfd") to be "no"
```

### `version()`

Returns the package version string.

## Errors and validation

Input must be text. UTF-8 decoding is strict: truncated sequences, invalid
continuation bytes, overlong encodings, surrogate code points and values above
U+10FFFF raise a catchable error instead of being replaced. Unknown
normalization-form names and non-text arguments also raise catchable errors.

All forms are deterministic and idempotent: normalizing an already normalized
string returns the same text. Invalid input never causes a panic or a lossy
replacement.
