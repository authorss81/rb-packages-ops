# net_dns_name

Pure-Redblue DNS name validation and IDNA Punycode conversion. The package
implements RFC 3492 Punycode directly in Redblue and uses one explicit IDNA
profile:

- **Mapping and normalization:** UTS #46-oriented compatibility mapping
  (NFKC), then full Unicode case folding (transitional-style: `ß` -> `ss`,
  ligatures such as `ﬃ` -> `ffi`, and final sigma `ς` -> `σ`), then NFC.
- **Validity checks:** IDNA2008-derived PVALID/CONTEXTJ/CONTEXTO status,
  ContextJ/ContextO rules, bidi rules, script-mixing checks, and LDH/hyphen
  position rules.
- **Profile boundary:** This is intentionally a transitional/full-folding
  profile, not strict nontransitional UTS #46 or strict IDNA2008. For example,
  `Straße.de` canonically maps to `strasse.de`, while strict-IDNA2008
  A-labels for sharp-s forms such as `xn--strae-oqa.de` (`straße`) and
  `xn--fa-hia.de` (`faß`) are rejected as non-canonical rather than silently
  re-mapped.
- **Size limits:** ASCII labels use the LDH set (`A-Z`, `a-z`, `0-9`, `-`),
  cannot begin or end with a hyphen, and are limited to 63 octets. Unicode
  U-labels are limited to 63 UTF-8 octets after normalization (not just 63
  codepoints), and emitted A-labels are limited to 63 ASCII octets.
- **A-labels:** A-labels are decoded strictly, normalized under the profile
  above, re-encoded, and required to match exactly, so malformed or
  non-canonical `xn--` labels are rejected.
- **Names:** Names may be relative or absolute. A single trailing dot is
  preserved by the conversion functions; interior empty labels are invalid.
  Raw input is capped at 317 codepoints / 1268 UTF-8 bytes before decoding, but
  decomposed labels and names are not rejected merely for exceeding the old raw
  name-length count: DNS length limits (253 octets excluding an optional
  trailing dot) are enforced on the post-normalization A-label form, so a
  decomposed name that normalizes shorter can remain valid.

No capabilities, filesystem access, network access, or host-language calls are
required.

## Import

```redblue
import net_dns_name
```

## API

### `validate_label(label)`

Returns `yes` when `label` is a valid DNS/IDNA label and `no` otherwise. The
function accepts ASCII LDH labels, Unicode labels, and already-encoded
`xn--` A-labels. The label must be between 1 and 63 octets after IDNA encoding.

```redblue
net_dns_name.validate_label("example")        // yes
net_dns_name.validate_label("münchen")        // yes
net_dns_name.validate_label("xn--mnchen-3ya") // yes
net_dns_name.validate_label("-bad")           // no
net_dns_name.validate_label("bad_label")      // no
```

### `to_ascii(name)`

Converts a domain name to lowercase ASCII / IDNA A-label form. Unicode labels
are NFKC-normalized and case-folded, then Punycode-encoded; lowercase ASCII
labels are normalized. A trailing dot is preserved. Invalid names return
`nothing`.

```redblue
net_dns_name.to_ascii("münchen.de")     // "xn--mnchen-3ya.de"
net_dns_name.to_ascii("bücher.example") // "xn--bcher-kva.example"
net_dns_name.to_ascii("Example.COM.")   // "example.com."
net_dns_name.to_ascii("例え.テスト")     // "xn--r8jz45g.xn--zckzah"
net_dns_name.to_ascii("bad..example")   // nothing
```

### `to_unicode(name)`

Converts a domain name to its case-folded Unicode form. `xn--` labels are
Punycode-decoded; plain ASCII labels are passed through after validation. A
trailing dot is preserved. Invalid names return `nothing`.

```redblue
net_dns_name.to_unicode("xn--mnchen-3ya.de")        // "münchen.de"
net_dns_name.to_unicode("xn--bcher-kva.example")    // "bücher.example"
net_dns_name.to_unicode("xn--r8jz45g.xn--zckzah")   // "例え.テスト"
net_dns_name.to_unicode("Example.COM.")             // "example.com."
net_dns_name.to_unicode("xn--.example")             // nothing
```

### `normalize_name(name)`

Returns a canonical lowercase ASCII name for comparisons and cache keys:
surrounding ASCII spaces (U+0020) are trimmed, Unicode is converted with
`to_ascii`, and one trailing dot is removed. Tabs, newlines, other controls, and
Unicode separators are not trimmed and are rejected consistently with
`to_ascii` and `is_valid_name`. The root name normalizes to `"."`. Invalid names
return `nothing`.

```redblue
net_dns_name.normalize_name("  Example.COM.  ") // "example.com"
net_dns_name.normalize_name("MÜNCHEN.DE")       // "xn--mnchen-3ya.de"
net_dns_name.normalize_name(".")                // "."
net_dns_name.normalize_name("bad..example")     // nothing
```

### `is_valid_name(name)`

Returns `yes` when `name` is a valid relative or absolute DNS/IDNA name and `no`
otherwise. It is a strict predicate over `to_ascii`; leading or trailing
whitespace is invalid.

```redblue
net_dns_name.is_valid_name("example.com")        // yes
net_dns_name.is_valid_name("example.com.")       // yes
net_dns_name.is_valid_name("münchen.de")         // yes
net_dns_name.is_valid_name("xn--mnchen-3ya.de")  // yes
net_dns_name.is_valid_name(".")                  // yes
net_dns_name.is_valid_name("bad..example")       // no
net_dns_name.is_valid_name("_sip._tcp.example")  // no
```

## Behavior notes

- IDNA mapping is deliberately conservative. ASCII underscore labels such as
  SRV service prefixes are not host names and are rejected by this package; use
  a DNS wire-level validator for those records.
- Unicode normalization (NFKC/NFC with a 512-codepoint intermediate expansion
  budget, including folded intermediates that can exceed the 317-codepoint raw
  input bound), full Unicode case folding (Unicode 16.0), and Punycode are
  implemented in Redblue. Normalization is linear in the intermediate size
  (with bounded 1..255 combining-class bucketing) rather than quadratic.
- Punycode arithmetic is bounded (`delta`/bias/weight caps, valid Unicode
  scalar checks, and a 59-byte encoded suffix cap so `xn--` stays within 63
  octets). Empty, non-ASCII, truncated, surrogate, out-of-range, and
  overflow-prone encodings fail closed with `nothing` at the converter layer.
- Embedded lookup tables are checked against sealed deep-copy snapshots and
  revalidated on every entry point; there is no cached "validated" flag that a
  mutable aliased table could bypass.
- The total ASCII name length is limited to 253 octets, excluding an optional
  trailing dot, matching RFC 1035 presentation limits. Labels are limited to
  63 octets in both UTF-8 U-label and ASCII A-label form.

## Tests

Run from the package directory:

```bash
rb test tests/net_dns_name_hardening_test.rbl
rb run tests/net_dns_name_test.rb
```

## License

MIT

Punycode follows RFC 3492. IDNA label handling is modeled on Python `idna`
(BSD-3-Clause) and the Rust `idna` crate (Apache-2.0/MIT). The implementation is
original pure Redblue.
