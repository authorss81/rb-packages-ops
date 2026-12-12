# net_idna_label

Pure-Redblue IDNA hostname label handling. The package implements the RFC 1034 /
RFC 1123 label rules, UTS46-style mapping, and RFC 3492 Punycode directly in
Redblue, with no C, Rust, or other FFI shims.

- Labels are 1 to 63 octets from the LDH set (`A-Z`, `a-z`, `0-9`, `-`).
- A label cannot begin or end with a hyphen.
- Positions 3 and 4 may not be `--` unless the label is a canonical `xn--`
  A-label; those positions are reserved for the IDNA prefix.
- Unicode labels are UTS46-mapped and encoded as lowercase `xn--` A-labels.
  Thai/Lao SARA AM forms are compatibility-decomposed and Cherokee uses its
  canonical case mapping.
- Already encoded A-labels are decoded, mapped, checked for canonical
  round-tripping, and revalidated as U-labels. Malformed or non-canonical `xn--`
  labels are rejected.
- Unicode validation accepts precomposed letters, decimal digits, and the
  documented decomposable Thai/Lao forms. Controls, spaces, joiners, symbols,
  separators, punctuation, non-NFC combining sequences, private-use characters,
  disallowed compatibility forms, and labels mixing right-to-left and
  left-to-right letters are rejected.
- Leading digits are allowed, as required by RFC 1123 (`3com` is a valid label).

`to_ascii` and `to_unicode` accept a single label and, as a convenience, a
dot-separated hostname. `validate_label` and `normalize_label` operate on a
single label and reject embedded dots.

## Import

```redblue
import net_idna_label
```

## API

### `validate_label(label)`

Returns `yes` when `label` is a valid ASCII, Unicode, or already-encoded IDNA
label of at most 63 octets after encoding, and `no` otherwise.

```redblue
net_idna_label.validate_label("example")        // yes
net_idna_label.validate_label("münchen")        // yes
net_idna_label.validate_label("xn--mnchen-3ya") // yes
net_idna_label.validate_label("-bad")           // no
net_idna_label.validate_label("bad_label")      // no
net_idna_label.validate_label("bad.example")    // no
```

### `to_ascii(name_or_label)`

Converts a label or dot-separated name to lowercase ASCII / IDNA A-label form.
Unicode is Punycode-encoded, ASCII is normalized, and a trailing dot on a name
is preserved. Invalid input returns `nothing`.

```redblue
net_idna_label.to_ascii("münchen")        // "xn--mnchen-3ya"
net_idna_label.to_ascii("MÜNCHEN.DE")     // "xn--mnchen-3ya.de"
net_idna_label.to_ascii("Example.COM.")   // "example.com."
net_idna_label.to_ascii("例え.テスト")     // "xn--r8jz45g.xn--zckzah"
net_idna_label.to_ascii("bad..example")   // nothing
```

### `to_unicode(name_or_label)`

Converts a label or dot-separated name to lowercase Unicode form. `xn--` labels
are Punycode-decoded and verified; plain labels are validated and lowercased. A
trailing dot on a name is preserved. Invalid input returns `nothing`.

```redblue
net_idna_label.to_unicode("xn--mnchen-3ya")       // "münchen"
net_idna_label.to_unicode("XN--MNCHEN-3YA.DE")    // "münchen.de"
net_idna_label.to_unicode("xn--r8jz45g.xn--zckzah") // "例え.テスト"
net_idna_label.to_unicode("Example.COM.")         // "example.com."
net_idna_label.to_unicode("xn--.example")         // nothing
```

### `normalize_label(label)`

Returns the canonical lowercase ASCII A-label for a single label. Surrounding
whitespace is trimmed. Embedded dots, empty labels, and invalid labels return
`nothing`.

```redblue
net_idna_label.normalize_label("  Example  ")   // "example"
net_idna_label.normalize_label("MÜNCHEN")       // "xn--mnchen-3ya"
net_idna_label.normalize_label("XN--MNCHEN-3YA") // "xn--mnchen-3ya"
net_idna_label.normalize_label("bad.label")     // nothing
```

## Behavior notes

- Full hostname limits are applied by `to_ascii` and `to_unicode`: names are
  limited to 253 ASCII octets excluding an optional trailing dot.
- UTS46 dot-equivalent separators (`U+3002`, `U+FF0E`, and `U+FF61`) are mapped
  to `.` for hostnames, so `例え。テスト`, `例え．テスト`, and `例え｡テスト`
  all convert to `xn--r8jz45g.xn--zckzah`. Those characters still make a single
  label invalid.
- Compatibility code points whose NFKC form differs from the input are rejected
  rather than transliterated. Labels must already be in NFC; decomposed,
  non-NFC, and otherwise non-canonical input is rejected.
- Punycode follows RFC 3492. IDNA label handling is modeled on Python `idna`
  (BSD-3-Clause), the Rust `idna` crate (Apache-2.0/MIT), and Go `net`
  (BSD-3-Clause). The implementation is original pure Redblue.
- This package intentionally supports a hostname-focused subset rather than the
  full IDNA2008 repertoire. Scripts that depend on combining marks (for example
  Devanagari labels such as `उदाहरण.भारत`) are outside this subset and are
  rejected.
- Hardening bounds reject oversized raw labels and names before mapping, cap
  Punycode suffixes at the 59 octets that fit after `xn--` in a 63-octet label,
  and reject labels that a non-ASCII input maps entirely to ASCII. These checks
  only cut off inputs that would already be invalid.
- A-label decoding requires an ASCII Punycode payload, a non-empty suffix, and
  a canonical re-encode; the decoded U-label and the resulting A-label are
  revalidated as LDH labels before either conversion returns.
- Unicode noncharacters in every plane (`U+FDD0`–`U+FDEF` and the final two code
  points of each plane), surrogates, and the BMP/astral private-use ranges are
  rejected explicitly, as are variation selectors, combining enclosing marks,
  format controls, line/paragraph separators, and bidi controls.
- Astral-plane letters (Deseret, Osage, Gothic, Old Italic, CJK Extension B,
  Adlam, and others), RFC 3492 vectors, uppercase A-labels, and trailing-dot
  names round-trip through the same canonicalization path.

## Tests

Run from the package directory:

```bash
rb test tests/net_idna_label_test.rb
rb test tests/net_idna_label_slice2_hardening_test.rbl
rb test tests/net_idna_label_slice2_edge_stress_test.rbl
rb test tests/net_idna_label_slice2_extra_edge_test.rbl
rb test tests/net_idna_label_slice2_spec_edge_test.rbl
rb test tests/net_idna_label_slice2_residual_edge_test.rbl
rb test tests/net_idna_label_slice2_residual_hardening_test.rbl
rb test tests/net_idna_label_slice2_final_edge_test.rbl
rb test tests/net_idna_label_slice2_ops_regression_test.rbl
rb test tests/net_idna_label_slice2_property_invariant_test.rbl
rb test tests/net_idna_label_slice3_spec_compliance_test.rbl
rb test tests/net_idna_label_slice3_malformed_test.rbl
rb test tests/net_idna_label_slice3_stress_test.rbl
rb test tests/net_idna_label_slice3_extra_hardening_test.rbl
```

The Slice 3 suites add RFC 3492 / UTS46 vector coverage, exact 63-octet label
and 253-octet hostname boundaries, canonical A-label case folding, malformed
non-text/structural/A-label inputs, compatibility and control code points, bidi
numeral direction rules, and deterministic length/label-sweep invariants. They
are additive and do not change any public API or earlier expectation. The extra
hardening suite widens script and digit-script coverage, pins case-folding
exceptions (Deseret, Cherokee, Georgian, Armenian, Greek, sharp S), scans every
Unicode noncharacter and private-use boundary, and sweeps deterministic
malformed A-label payloads through all four public entry points.

## License

MIT
