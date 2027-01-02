# net_hostname_validate

Pure-Redblue hostname validation and normalization. The package implements the
RFC 1034 / RFC 1123 hostname label rules, RFC 3492 Punycode, and an
IDNA2008-style UTS46 map -> NFC -> validate pipeline directly in Redblue, with
no C, Rust, or other FFI shims. Unicode tables are pinned to Unicode 18.0.

- Labels are 1 to 63 octets from the LDH set (`A-Z`, `a-z`, `0-9`, `-`).
- A label cannot begin or end with a hyphen.
- The whole name is limited to 253 octets, excluding an optional trailing dot.
- Names may be relative or absolute. A single trailing dot is accepted; interior
  empty labels, double trailing dots, and empty/root names (including `"."` and
  padded root forms) are rejected.
- Unicode labels are UTS46-mapped, NFC-normalized, and encoded as `xn--`
  A-labels: text is lowercased except for Cherokee, which uses its canonical
  uppercase form, and Thai/Lao SARA AM (U+0E33/U+0EB3) is
  compatibility-decomposed. Canonical composition then makes canonically
  equivalent forms converge (`é` and `e` + U+0301, `Ω` and U+2126, `Å` and
  U+212B, Hangul Jamo and precomposed Hangul). Already encoded A-labels are
  decoded, mapped, NFC-normalized, checked for canonical A-label
  round-tripping, and revalidated as U-labels, so malformed or non-canonical
  `xn--` labels are rejected.
- A non-A-label may not use `--` in positions 3 and 4; those positions are
  reserved for the `xn--` prefix.
- Unicode handling is a documented IDNA2008-style subset applied after mapping
  and NFC: non-ASCII letters, decimal digits, and decomposable Thai/Lao SARA AM
  forms are accepted. Any remaining NFKC-unstable code point (RFC 5892 section
  2.2, including fullwidth forms, ligatures, modifier letters, symbol variants
  such as U+03D0/U+03D1/U+03D5/U+03F0/U+03F1, U+0587, and U+0675..U+0677), stable
  RFC 5892/UTS46 exclusions, combining marks other than the Thai/Lao marks
  produced by SARA AM decomposition, controls, format and private-use
  characters, unassigned code points, symbols, separators, punctuation,
  joiners, compatibility forms, and labels that mix right-to-left and
  left-to-right letters are rejected. Compatibility (NFKC) mapping is
  deliberately not applied to input; those forms are rejected instead.
- Leading digits are allowed, as required by RFC 1123 for host names such as
  `3com.com`.

## Import

```redblue
import net_hostname_validate
```

## API

### `hostname_to_ascii(name)`

Converts a hostname to lowercase ASCII / IDNA A-label form. Unicode labels are
Punycode-encoded and ASCII labels are normalized. A trailing dot is preserved.
Invalid names return `nothing`.

```redblue
net_hostname_validate.hostname_to_ascii("Example.COM.")   // "example.com."
net_hostname_validate.hostname_to_ascii("münchen.de")     // "xn--mnchen-3ya.de"
net_hostname_validate.hostname_to_ascii("例え.テスト")     // "xn--r8jz45g.xn--zckzah"
net_hostname_validate.hostname_to_ascii("e\u0301.example") // "xn--9ca.example"
net_hostname_validate.hostname_to_ascii("bad..example")   // nothing
net_hostname_validate.hostname_to_ascii(".")              // nothing
```

### `hostname_normalize(name)`

Returns a canonical lowercase ASCII hostname for comparisons and cache keys:
the name is converted with `hostname_to_ascii`, and one trailing dot is removed.
Leading or trailing whitespace of any kind is rejected consistently with the
other public APIs; empty/root names (including `"."`) and invalid names return
`nothing`.

```redblue
net_hostname_validate.hostname_normalize("Example.COM.")     // "example.com"
net_hostname_validate.hostname_normalize("  Example.COM  ")  // nothing
net_hostname_validate.hostname_normalize("MÜNCHEN.DE")       // "xn--mnchen-3ya.de"
net_hostname_validate.hostname_normalize("localhost")        // "localhost"
net_hostname_validate.hostname_normalize(".")                // nothing
net_hostname_validate.hostname_normalize("bad..example")     // nothing
```

### `hostname_split_labels(name)`

Validates a hostname and returns its labels as lowercase ASCII strings. Unicode
labels are converted to A-labels first and a trailing dot is omitted. Empty/root
names return `nothing`. Invalid names return `nothing`.

```redblue
net_hostname_validate.hostname_split_labels("WWW.Example.COM.") // ["www", "example", "com"]
net_hostname_validate.hostname_split_labels("münchen.de")       // ["xn--mnchen-3ya", "de"]
net_hostname_validate.hostname_split_labels(".")                // nothing
net_hostname_validate.hostname_split_labels("-bad.example")     // nothing
```

### `hostname_is_valid(name)`

Returns `yes` when `name` is a valid relative or absolute hostname and `no`
otherwise. It is a strict predicate: leading or trailing whitespace and
empty/root names are invalid.

```redblue
net_hostname_validate.hostname_is_valid("example.com")       // yes
net_hostname_validate.hostname_is_valid("example.com.")      // yes
net_hostname_validate.hostname_is_valid("3com.com")          // yes
net_hostname_validate.hostname_is_valid("münchen.de")        // yes
net_hostname_validate.hostname_is_valid("xn--mnchen-3ya.de") // yes
net_hostname_validate.hostname_is_valid("bad..example")      // no
net_hostname_validate.hostname_is_valid("_sip._tcp.example") // no
net_hostname_validate.hostname_is_valid(" bad.example")      // no
net_hostname_validate.hostname_is_valid(".")                 // no
```

### `hostname_unicode_version()`

Returns the pinned Unicode snapshot version used by the NFC and RFC 5892
Unstable/DISALLOWED tables.

```redblue
net_hostname_validate.hostname_unicode_version() // "18.0"
```

## Behavior notes

- Underscore labels such as SRV service prefixes are DNS record names, not host
  names, and are rejected.
- A single trailing dot marks an absolute name and is preserved by
  `hostname_to_ascii`; `hostname_normalize` removes it.
- Unicode case mapping, Cherokee canonicalization, Thai/Lao SARA AM
  decomposition, and Punycode are implemented in Redblue.
- Punycode follows RFC 3492. IDNA label handling is modeled on Python `idna`
  (BSD-3-Clause), the Rust `idna` crate (Apache-2.0/MIT), and Go `net`
  (BSD-3-Clause). The implementation is original pure Redblue.
- This package intentionally supports a hostname-focused subset rather than the
  full IDNA2008 repertoire. Input is lowercased/mapped and then NFC-composed
  before validation, so canonically equivalent forms converge on one label.
  Compatibility forms are not mapped by NFKC; they remain NFKC-unstable and are
  rejected as RFC 5892 DISALLOWED. Combining marks that cannot be canonically
  composed remain rejected.
- `hostname_split_labels` applies the same per-label and 253-octet total-name
  limits as `hostname_to_ascii`, including after Unicode labels are encoded.
- Inputs longer than 1024 UTF-8 octets are rejected before label scanning. A
  code-point count check runs before `bytes_from_text()` materializes bytes, so
  multi-megabyte inputs fail fast, followed by the exact UTF-8 octet check on
  the bounded text. This is far above the largest valid hostname and bounds
  work on pathological input. All documented octet bounds use UTF-8 byte counts
  rather than character counts.
- Raw C0, DEL, C1, format, private-use, noncharacter, and bidi control code
  points are rejected inside labels. The UTS46 full-stop variants U+3002,
  U+FF0E, and U+FF61 are mapped to ASCII label separators before splitting;
  other Unicode dot and slash look-alikes are rejected. UTS46 lowercasing is
  simple-style, so capital sigma maps to small sigma rather than final sigma,
  while an explicit final sigma is preserved.
- Punycode decoding bounds the accumulated delta and continuation weight. A
  valid A-label only represents code points in `0..0x10FFFF`, so crafted
  deeply nested digit runs cannot overflow the integer arithmetic or force
  unbounded work. Punycode encoding also rejects any encoded suffix longer than
  59 octets before continuing.
- Named constants enforce the 63-octet label and 253-octet name limits for
  both ASCII labels and encoded Unicode A-labels. A mapped U-label longer than
  59 code points is rejected before Punycode encoding because it cannot fit in
  a 63-octet A-label; this mapped-label bound is deliberately in code points,
  distinct from the 59-octet encoded suffix and 63/253-octet output bounds.
- Root and empty-label results are rejected by every public API rather than
  returning `"."` or an empty label list.
- This package does not perform confusable/skeleton or cross-script homograph
  analysis beyond bidi and script-direction checks. Consumers that need
  anti-spoofing should apply a confusables/skeleton comparison policy.
- Property regexes are compiled once at module load rather than per character.
- UTF-8 decoding validates lead and continuation bytes, rejects overlong
  sequences and surrogate code points, and treats any invalid code unit as a
  forbidden character instead of decoding it into an LDH byte.

## Tests

Run from the package directory:

```bash
rb test tests/net_hostname_validate_test.rbl
rb test tests/net_hostname_validate_hardening_test.rbl
rb test tests/net_hostname_validate_edge_test.rbl
rb test tests/net_hostname_validate_slice2_core_test.rbl
rb test tests/net_hostname_validate_slice2_hardening_test.rbl
rb test tests/net_hostname_validate_slice2_requeue2_test.rbl
rb test tests/net_hostname_validate_slice2_requeue_hardening_test.rbl
rb test tests/net_hostname_validate_slice3_test.rbl
rb test tests/net_hostname_validate_slice3_matrix_test.rbl
rb test tests/net_hostname_validate_slice3_extra_test.rbl
rb test tests/net_hostname_validate_slice3_stress_test.rbl
rb test tests/net_hostname_validate_slice3_utf8_test.rbl
rb test tests/net_hostname_validate_slice3_4_spec_test.rbl
rb test tests/net_hostname_validate_slice3_residual_test.rbl
rb test tests/net_hostname_validate_slice3_6_boundary_test.rbl
rb test tests/net_hostname_validate_slice3_7_test.rbl
rb test tests/net_hostname_validate_slice3_8_test.rbl
rb test tests/net_hostname_validate_slice3_9_test.rbl
rb test tests/net_hostname_validate_slice3_10_test.rbl
rb test tests/net_hostname_validate_slice3_11_test.rbl
rb test tests/net_hostname_validate_slice3_12_test.rbl
rb test tests/net_hostname_validate_slice3_requeue_test.rbl
rb test tests/net_hostname_validate_slice3_hardening_final_test.rbl
rb test tests/net_hostname_validate_slice4_review_hardening_test.rbl
rb test tests/net_hostname_validate_slice2_resume_hardening_test.rbl
rb test tests/net_hostname_validate_slice2_final_edges_test.rbl
rb test tests/net_hostname_validate_slice2_requeue_edge_test.rbl
```

The edge suite additionally covers a broad international script corpus (Greek,
Cyrillic, CJK, Hangul, Vietnamese, Thai), bidi first-strong and
digit-context rules, Unicode dash/punctuation/symbol and control/format
rejection, trailing-dot handling for IDNs, normalization idempotence, and
multi-label Unicode stress against the 253-octet total-name limit.

The slice 2 hardening suite adds uniform non-text and empty-input rejection
across every public API, an exhaustive printable two-character A-label suffix
fuzz for internal consistency and error-path safety, label hyphen/separator
edge placement, root rejection and trailing-dot semantics, mixed-case A-label
canonicalization, and consistent rejection of surrounding whitespace and raw control bytes.

The slice 3 suite adds label/name boundary matrices (including the maximum
127-label name), reserved-hyphen and A-label canonicality checks, Punycode
overflow/long-suffix resistance, combining-mark and canonical-composition behavior, URL and
authority metacharacter rejection, bidi digit-class edges, sigma
canonicalization, and raw-input size guards across every public API.

The slice 3 matrix suite pins encoded-label and encoded-name octet boundaries
(63/64 and 253/254 after Punycode), canonical versus non-canonical A-label
round-tripping, reserved hyphen positions after Unicode mapping, numeric
dotted host names, authority metacharacter and embedded-whitespace rejection,
and a multi-label Unicode total-length stress case against all public APIs.

The slice 3 extra suite decodes canonical A-labels for raw format, bidi,
private-use, noncharacter, separator, compatibility, and symbol code points and
verifies every public API rejects them. It also pins hyphenated 63/64-octet
label boundaries, the exact 1,024/1,025-octet padded raw-input boundary,
Unicode dot/slash injection positions, and canonical uppercase round-tripping
at the 253-octet encoded-name limit.

The slice 3 stress suite sweeps every ASCII byte at the start, middle, and end
of a label to pin the exact LDH and edge-hyphen rules (including the `.`
separator and the absolute `a.` form), fuzzes every single-byte and a curated
set of multi-byte `xn--` suffixes for internal consistency and error-path
safety, exercises an international valid corpus across Armenian, Georgian,
Ethiopic, Thai, Lao, Hebrew, Arabic, Greek, Cyrillic, CJK, and Hangul names,
and rejects a matching invalid corpus of combining marks, astral symbols,
compatibility forms, unassigned code points, and controls. It also canonicalizes
a maximum 127-label uppercase name and mixed hyphenated labels at the exact
253/254-octet total-name boundary, plus deterministic one-to-three-character
LDH label combinations.

The slice 3 UTF-8 suite drives the package's own code-point scanner with
explicit 2-byte, 3-byte, and 4-byte boundary encodings. It verifies valid
multi-byte text matches its literal form, and that C1 controls, Unicode spaces,
format characters, private-use and noncharacter code points, symbols, and
disallowed astral letters are rejected at label edges, in the middle of a name,
and inside `xn--` suffixes by every public API.

The slice 3.4 spec suite locks in Unicode case-fold behavior (`ß`/`ẞ` collapse
to one A-label while dotted capital I and decomposed combining sequences are
canonically composed), valid astral letters versus astral symbols and tags, compatibility
and confusable code points, contextual joiners, bidi controls and presentation
forms, canonical uppercase astral A-labels, the exact 63-octet encoded astral
label boundary, single overlong Unicode label rejection, and non-RTL Unicode
decimal digit bidi context.

The slice 3.8 final suite sweeps every label length from 1 through 65 to pin
the exact 63/64-octet boundary, exercises all-numeric and dotted numeric host
names at the same boundary, fuzzes 400 deterministic three-character `xn--`
suffixes for internal consistency, stresses dot runs through the 1,024/1,025
raw-input guard plus empty-label combinations, and rejects structured non-text
values (lists and maps) uniformly. It also verifies atomic failure when any
label in a multi-label name is malformed, uniform padding rejection across every
API, and that confusable Unicode dot, dash, and separator look-alikes never split labels.

The slice 3.9 suite adds Thai/Lao SARA AM compatibility-equivalence checks,
an exhaustive C1 control-position sweep, astral symbol/tag/private-use and
noncharacter rejection with astral-letter controls, deterministic
four-character `xn--` suffix fuzzing, RTL digit-class and bidi matrices,
the exact 1,024/1,025-octet padded raw-input boundary, and a cross-API
idempotence corpus spanning ASCII, IDN, astral, RTL, numeric, and A-label
inputs.

The slice 3.10 suite pins a real-world IDN corpus (CJK, Hangul, Cyrillic,
Arabic, Hebrew, Greek, Latin, Georgian, Armenian, Ethiopic, Cherokee,
Canadian Aboriginal, Thai, Lao, and Runic) to canonical A-labels, checks
RFC 3492 encode vectors and malformed A-label suffixes, locks the exact
63/64-octet numeric and hyphenated label boundaries, rejects URL/authority
injection forms (scheme, userinfo, port, path, query, fragment, IPv6
brackets, percent escapes, and CRLF/NUL injection), verifies that
separator-adjacent controls and Unicode dot/slash look-alikes never split
labels, and stresses multi-kilobyte inputs, 640-dot runs, and 500-label
names through every public API.

The slice 3.11 suite adds a uniform padding-rejection matrix around
ASCII, Unicode, and root cases plus rejection of whitespace look-alikes; a hyphen and reserved-position matrix; cross-API invariants for a
broad international letter corpus with the documented combining-mark rejection
cases after NFC composition; pinned bidi digit-ending A-labels and mixed-direction rejection; atomic
malformed A-label placement in every label position; explicit astral 4-byte
boundary encodings for valid and forbidden code points; the exact
1,024/1,025-octet padded raw-input guard; the exact 127-label (253-octet)
boundary with dot-form checks; and a deterministic 400-case cross-API fuzz over
separators, controls, astral letters, and international text.

The slice 4 review hardening suite adds the RFC 5892/UTS46 regression
contract: every reviewed NFKC-unstable gap (U+03D0/U+03D1/U+03D5/U+03F0/U+03F1,
U+0587, U+0675..U+0677, fullwidth forms, ligatures, modifier letters, and astral
compatibility forms) is rejected across every API, including raw punycode
A-label forms; the NFC map-before-validate equivalence matrix covers Latin,
Greek, Cyrillic, Vietnamese, Hangul, and canonical mark ordering; raw label and
total-name octet checks prove valid long Unicode labels/names still fit encoded
limits; exact 1,024/1,025-octet boundaries use multi-byte text; root/empty
forms reject atomically; whitespace policy rejects all leading and trailing
spaces, including ASCII padding and VT/FF/Unicode spaces; malformed UTF-8 and
surrogate byte sequences prove the no-exception contract; the Unicode 18.0 snapshot version is
pinned; and a deterministic 240-case cross-API property fuzz checks
validity/normalization/label-splitting invariants. It also pins the documented
non-goal that visually confusable homographs remain distinct because no
confusables/skeleton pass is performed.

The slice 2 resumed hardening suite adds Unicode 18.0 script coverage (Khmer,
Myanmar, Sinhala, Tibetan, Ethiopic, Georgian, Armenian, Thaana, NKo, Syriac,
Runic, Canadian Aboriginal, Mongolian, Tifinagh, Kannada, Telugu, Malayalam,
Oriya, Gurmukhi, Gujarati, Tamil, and the Unicode 18.0 Tje, Todhri, Ol Onal,
and Garay letters), rejects combining-mark script spellings and unassigned,
format, modifier, and sign code points, pins the 1,023/1,024-octet padded
normalization guard, splits a 127-label absolute name while proving result
isolation, checks the absolute 127-label and strict-whitespace validity
boundaries, and verifies Unicode 18.0 version consistency.

## License

MIT

The host-category predicates share one documented tri-state contract and one
canonicalization/trailing-root-dot policy:

- `hostname_is_ip_literal` / `hostname_is_valid_ip_literal` (IPv4 dotted
  quads, legacy leading-zero/octal IPv4 on the compatibility classifier,
  and IPv6 text/bracketed forms), `hostname_is_numeric_host` /
  `hostname_is_numeric_host_strict` (integer, hex, octal, and abbreviated
  inet_aton forms such as `2130706433`, `0x7f.1`, `0177.0.0.1`, `127.1`),
  `hostname_is_single_label` / `hostname_is_single_label_strict` (internal
  names such as `localhost`), `hostname_is_fqdn` /
  `hostname_is_fqdn_strict` (multi-label DNS names that are none of the
  above and do not end in a numeric-only label), and
  `hostname_is_ipv4_like_syntax` all return `yes` for a canonical member,
  `no` for syntactically malformed text or a non-member, and `nothing` for
  unusable input (non-text values, empty strings, over-bound input, malformed
  UTF-8, control characters, or surrounding whitespace). Legacy predicate
  names are exact aliases of the strict classifiers and never positively
  classify malformed input. The existing permissive `hostname_is_valid`
  contract remains boolean (`yes`/`no`).
- Canonicalization is identical everywhere: UTS46 full-stop variants
  (U+3002, U+FF0E, U+FF61) map to ASCII `.`, labels are IDNA/lowercased, and
  one optional trailing root dot is accepted and stripped for classification
  and suffix matching (`hostname_to_ascii` preserves it;
  `hostname_normalize` removes it). Mapped-dot, fullwidth-digit, trailing-dot,
  and plain forms therefore produce one canonical result across hostname
  validation, IP-literal classification, FQDN/single-label checks, and SSRF
  suffix matching.
- The consolidated `hostname_is_ssrf_denied` /
  `hostname_is_ssrf_denied_with_suffixes` predicates are the only fail-closed
  deny guards: they return `yes` for malformed, over-bound, control,
  whitespace-padded, and non-text input. `hostname_is_ssrf_denied_strict`
  returns the same tri-state classification as the other strict predicates
  (`nothing` on unusable input). Security-sensitive callers should prefer the
  consolidated SSRF predicates rather than composing per-axis predicates by
  hand. Host-category predicates are audited against URL/SSRF parser
  differentials: fullwidth and UTS46-mapped separators/brackets, ignored soft
  hyphens, trailing root dots, IPv6 compression weight rules (including
  embedded IPv4 tails), malformed brackets, zone identifiers, hex/octal/short
  numeric forms, and numeric final labels are all pinned in the final-review
  and slice-11 differential suites.

`hostname_is_ssrf_denied(name)` is the consolidated fail-closed SSRF deny
predicate. In addition to malformed/control/whitespace inputs, IP literals,
legacy numeric hosts, and single-label names, it denies reserved
loopback/localhost subdomains such as `foo.localhost` (RFC 6761),
private/internal suffixes (`localhost`, `local`, `localdomain`, `internal`,
`home.arpa`, `lan`, `corp`, `intranet`, `private`), and well-known cloud
metadata hostnames such as `metadata.google.internal`, `metadata.goog`,
`instance-data`, and `instance-data.ec2.internal`. Callers that need an
application-specific internal domain can use
`hostname_is_ssrf_denied_with_suffixes(name, extra_suffixes)`, which extends
the default deny policy with caller-supplied suffixes (leading dots are
accepted), and `hostname_ssrf_default_suffixes()` returns an independent list
of the built-in suffixes.

**Syntactic-only SSRF limitation:** `hostname_is_ssrf_denied` and
`hostname_is_ssrf_denied_strict` inspect host syntax and do not perform DNS
resolution or establish a network connection. Public-looking wildcard-DNS
names such as `localtest.me`, `lvh.me`, `127.0.0.1.nip.io`, and
`10.0.0.1.sslip.io` intentionally pass as ordinary FQDNs. Callers that fetch
URLs or open sockets must resolve the hostname, reject every resolved IPv4 or
IPv6 address for which `ip_address_is_ssrf_denied(address)` returns `yes`,
connect only to the validated address (no second resolution), and repeat the
check after redirects. Re-validate the peer address actually connected to in
order to close DNS-rebinding gaps. `ip_address_is_ssrf_denied` fails closed
(`yes`) on malformed or non-text input and denies loopback, private, link-local,
CGNAT, multicast, documentation, benchmarking, unspecified, unique-local,
IPv4-mapped/compatible/translated embedded private IPv4, 6to4, and NAT64
embedded private IPv4 addresses; only globally routable unicast addresses
return `no`.

The strict typed predicates (`hostname_is_valid_ip_literal`,
`hostname_is_ipv4_like_syntax`, `hostname_is_numeric_host_strict`,
`hostname_is_single_label_strict`, `hostname_is_fqdn_strict`, and
`hostname_is_ssrf_denied_strict`) uniformly return `nothing` for malformed
input, including non-text values, empty strings, whitespace-only or padded
text, embedded NUL/control bytes, malformed UTF-8 byte seams, and inputs over
the raw octet bound. Host-class matching applies UTS46 mapping per label so
multi-label names whose total code point count exceeds the per-label bound do
not skip the mapped-form classification path.

Unicode tables are module-private immutable constants; importers cannot access
constant properties, and returned rows are independent copies, so caller
mutation cannot alter validation tables. Production exports contain only the
public hostname/IP APIs; deterministic test seams (`hostname_test_*` and the
table-row probes) live exclusively in the test-only module
`tests/modules/nhv_test_seams.rbl` and are not part of the production package
surface. Every returned row, checksum map, suffix list, and test result is an
independent value so caller mutation cannot alter validation tables or cached
results. Tests pin explicit golden values plus fixed IDNA differential vectors
rather than relying only on a self-referential integrity predicate.

Malformed UTF-8 limitation: Redblue's `bytes_text` refuses invalid UTF-8 before
a Text value can exist, so public hostname APIs cannot receive malformed bytes
as Text; they reject byte-list payloads at the `is_text` type guard and
fail-closed on the bounded decoder seams. Every exported entry point is tested
with truncated multi-byte byte lists, overlong encodings, UTF-16 surrogates,
above-Unicode lead bytes, embedded NUL/C0/DEL/C1 controls, and Unicode
whitespace, asserting `nothing`/`no` for allow pipelines and `yes` for
fail-closed deny predicates. Deterministic test seams
(`hostname_test_utf8_bytes_valid`, `hostname_test_char_code_from_bytes`,
`hostname_test_unicode_lowercase`, `hostname_test_codepoints`,
`hostname_test_char_code`, `hostname_test_unicode_table_checksums`, and the
table-row probes) exist only in the test-only module
`tests/modules/nhv_test_seams.rbl`, are absent from production exports, and
enforce the same 1,024-octet input bound and explicit UTF-8 validation as
public APIs and fail closed above it. The UTF-8 decoder and
`nhv_char_code`/`nhv_codepoints` seam are fuzzed directly against independent
encoding boundaries, and SSRF suffix normalization equivalence covers
uppercase, mapped full stops, ignored characters, trailing dots,
U-label/A-label pairs, and malformed policy input.
