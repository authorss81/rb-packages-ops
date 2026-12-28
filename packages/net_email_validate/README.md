# net_email_validate

Pure-Redblue email address validation, splitting, and normalization. The package
implements the RFC 5321 / RFC 5322 `addr-spec` rules directly in Redblue, with
no C, Rust, or other FFI shims.

Concept id: `net_net_email_validate`

The canonical source is `src/net_email_validate.rbl`. The original
`src/net_email_validate.rb` remains supported and is kept byte-compatible with
the canonical module.

## Scope

- An address is `local-part "@" domain`.
- The local part is either a dot-atom or a quoted-string. Dot-atoms use the
  RFC 5322 `atext` characters and may not start or end with a dot or contain
  consecutive dots. Quoted strings support `\` quoted-pairs, spaces, `@`, and
  embedded dots.
- The domain is a DNS hostname of LDH labels (`A-Z`, `a-z`, `0-9`, `-`). Labels
  are 1 to 63 octets, cannot begin or end with a hyphen, and the domain is at
  most 253 octets. A single-label domain such as `localhost` is accepted.
- Addresses are limited to 254 octets and local parts to 64 octets, following
  RFC 5321 path limits.
- Validation is ASCII-only. SMTPUTF8 local parts, Unicode U-labels, domain
  address literals such as `[127.0.0.1]`, and display-name forms such as
  `Name <user@example.com>` are intentionally out of scope. Use an IDNA
  converter such as `net_hostname_validate` before validating an
  internationalized domain.

## Hardening and limits

Slice 2 hardening keeps every earlier API and test while making malformed
input handling explicit and bounded:

- Every public function rejects non-text input (`nothing`, numbers, booleans,
  lists, and records) without error.
- `is_email` is strict: it rejects C0 controls, DEL, C1 controls, Unicode
  whitespace, format characters, non-ASCII bytes, and surrounding ASCII space
  padding anywhere in the raw input. It validates the exact addr-spec and never
  trims. Use `normalize_email` when ASCII space padding should be tolerated.
- `local_part_valid` accepts the complete RFC 5322 dot-atom `atext` set and
  quoted strings built from printable ASCII plus `\` quoted-pairs. Bare
  quotes, incomplete quoted-pairs, empty quoted strings, and non-printable
  quoted content are rejected.
- `domain_part_valid` accepts only LDH labels with legal interior hyphens.
  Empty labels, leading or trailing dots, consecutive dots, leading or trailing
  hyphens, underscores, and non-ASCII labels are rejected.
- Limits are exact: 64 octets for a local part, 63 octets per DNS label, 253
  octets for the domain, and 254 octets for the complete address.
- `is_email` and `split_email` reject raw text longer than 65,536 characters
  before repeated scanning. This is far above any legal address and any
  practical ASCII padding, but keeps pathological multi-megabyte inputs from
  doing unbounded work.
- Every byte/ASCII gate performs a single byte-safe UTF-8 scan. Non-ASCII and
  malformed UTF-8 fail closed without throwing, and no scanner slices text
  using character indices until strict ASCII has been established.
- `split_email` is a strict ASCII/control-free structural helper: it rejects
  tabs, CR/LF, C0/DEL/C1 controls, and non-ASCII input, and trims only
  surrounding ASCII spaces. It still splits control-free ASCII shapes
  structurally; use `is_email` for full addr-spec validation.
- `normalize_email` is the only API that tolerates padding. It trims only
  surrounding ASCII spaces, validates strictly, and lowercases the domain.

Slice 3 hardening adds further real-world coverage; Slice 4 then locks the
strict, unified byte/ASCII/whitespace contract across all exported APIs:

- Uniform non-text error paths across all five public functions, including
  booleans, floats, nested lists, and nested records.
- Separator matrices for leading, trailing, doubled, tripled, and quoted `@`
  characters, proving `split_email` still selects the last separator outside a
  quoted local part while `is_email` rejects every malformed composition.
- Broader dot-atom, quoted-string, and LDH label matrices, including reserved
  ASCII specials, broken quoting, escaped pairs, and leading/trailing/doubled
  separators.
- Unicode spoofing resistance for bidi controls, zero-width format characters,
  combining marks, Cyrillic/Arabic/Fullwidth look-alikes, and emoji.
- Header-injection, display-name, comment, address-literal, and route-like
  forms rejected as out of scope.
- Exact composition of the local, label, domain, and total-address limits at
  the 254/255 boundary, plus the inclusive 65,536-character raw-input bound
  with a maximum-length address padded on both sides.
- Backslash parity before a closing quote, proving validation and structural
  splitting agree for every even/odd escape run.
- Oversized local parts, domains, quoted locals, repeated dots, repeated `@`,
  and many-label domains rejected without unbounded work or errors.

## Import

```redblue
import net_email_validate
```

The package ships `modules/net_email_validate.rbl` and
`modules/net_email_validate.rb`, either of which resolves
`import net_email_validate` when tests or programs run from the package root.
Both module files are kept byte-identical to the canonical source, so the
hardened behavior is the same regardless of which extension is resolved.
The repository-level `modules/` directory contains matching links for programs
run from the workspace root.

## API

### `is_email(address)`

Returns `yes` when `address` is an exact, valid ASCII addr-spec and `no`
otherwise. It is strict: surrounding ASCII spaces are not accepted, and control
characters, non-ASCII characters, Unicode whitespace, and malformed/truncated
UTF-8 fail closed without throwing.

```redblue
net_email_validate.is_email("User.Name+tag@Example.COM")  // yes
net_email_validate.is_email(" user@example.com ")         // no
net_email_validate.is_email("user@example..com")          // no
```

### `normalize_email(address)`

Returns the address with surrounding ASCII spaces removed, the domain
lowercased, and the local part preserved, or `nothing` when the address is
invalid. Only ASCII space padding is tolerated; tabs, controls, and Unicode
whitespace are rejected. The local part is kept verbatim because RFC 5321
permits it to be case-sensitive.

```redblue
net_email_validate.normalize_email("  User@Example.COM  ")  // "User@example.com"
net_email_validate.normalize_email("\"John.Doe\"@EXAMPLE.COM")  // "\"John.Doe\"@example.com"
net_email_validate.normalize_email("not-an-email")  // nothing
```

### `split_email(address)`

Splits an address at the last `@` that is outside a quoted local part and
returns `{local: ..., domain: ...}`, or `nothing` when there is no local part
or no domain. This is a structural split; use `is_email` for full addr-spec
validation. Input must be ASCII and free of C0/DEL/C1 controls and non-ASCII
UTF-8; only surrounding ASCII spaces are trimmed. Tabs, CR/LF, controls, and
Unicode spaces return `nothing`. Raw input longer than 65,536 characters is
rejected with `nothing` before scanning.

```redblue
net_email_validate.split_email("user@example.com")  // {local: "user", domain: "example.com"}
net_email_validate.split_email("\"john@doe\"@example.com")  // {local: "\"john@doe\"", domain: "example.com"}
net_email_validate.split_email("user")  // nothing
```

### `local_part_valid(local)`

Returns `yes` when `local` is a valid dot-atom or quoted-string of at most 64
ASCII octets, and `no` otherwise.

```redblue
net_email_validate.local_part_valid("user+tag")      // yes
net_email_validate.local_part_valid("\"john doe\"")  // yes
net_email_validate.local_part_valid("us..er")        // no
```

### `domain_part_valid(domain)`

Returns `yes` when `domain` is a valid LDH hostname of at most 253 octets and
`no` otherwise. This helper is exported for callers that need to validate the
domain separately.

```redblue
net_email_validate.domain_part_valid("sub.example.com")  // yes
net_email_validate.domain_part_valid("-example.com")     // no
```

## Tests

Run the canonical suite from the package root:

```sh
rb test tests/net_email_validate_test.rbl
```

The delta gate runs every `tests/*.rbl`, `tests/*.redblue`, and `tests/*.rb`
file:

```sh
ops-core/verify.sh net_email_validate target-repo
```

The original `tests/net_email_validate_test.rb` suite is preserved with its
assertions updated to the strict Slice 4 contract. Slice 2 adds the canonical `tests/net_email_validate_test.rbl` smoke suite plus
exhaustive hardening, specification, residual, edge-matrix, cross-limit,
adversarial-composition, bounded-stress, supplementary, gap-fill, and final
conformance suites covering every printable ASCII byte in local parts and DNS
labels, all C0/DEL/C1 controls, quoted-pair escaping, every local/label length
boundary, exact total-path boundaries, every legal dot and interior-hyphen
position, component-composition invariants, malformed separators and header
injection, cross-limit composition, normalization/split round-trips, Unicode
compatibility look-alikes, structural-control trimming, and oversized inputs.

Slice 3 adds `tests/net_email_validate_slice3_edge_test.rbl` (11 tests),
`tests/net_email_validate_slice3_property_test.rbl` (4 tests),
`tests/net_email_validate_slice3_stress_test.rbl` (5 tests),
`tests/net_email_validate_slice3_hardening_extra_test.rbl` (8 tests),
`tests/net_email_validate_slice3_final_test.rbl` (5 tests), and
`tests/net_email_validate_slice3_addendum_test.rbl` (5 tests). They cover the
error-path, spoofing, composition, round-trip, raw-bound, malformed-quoting,
multi-byte UTF-8, padding, and oversized-input cases described above without
modifying any earlier assertion. The final suite also proves the 254/255 total
boundary for every local-part length from 1 through 64 and checks that the
component helpers never trim padding while `is_email` trims ASCII spaces only.
The addendum walks every 7-bit ASCII byte as a local and label, every printable
byte as quoted content, the maximum escaped quoted local at the 254-octet
boundary, and a deterministic 600-case ASCII corpus against the composed
component verdict.

The Slice 3 gap-fill suite adds `tests/net_email_validate_slice3_gapfill_test.rbl`
(6 tests). It proves the local-part and DNS-label limits are enforced
independently even when the total address length is legal, rejects controls and
non-ASCII content at every position inside a quoted local, composes the
65,536-character raw bound with the control/non-ASCII precheck, and runs a
deterministic 800-case mixed-byte corpus against the documented fail-closed
policy. The quoted-string and dot-atom helpers also keep their own component
bounds as defense in depth, so they fail closed even if a future caller omits
the public length guard.

Slice 4 adds `tests/net_email_validate_slice4_strict_contract_test.rbl` (5
tests). It locks the strict no-trim `is_email` contract, ASCII-space-only
trimming in `normalize_email`, the ASCII/control-free `split_email` boundary,
structural splitting of control-free ASCII shapes, fail-closed behavior of all
public entry points on malformed/Unicode/control inputs, and the exact 254/255
address boundary without padding.

## Attribution

The rules follow RFC 5321 and RFC 5322. Validation behavior was informed by Go
`net/mail` (BSD-3-Clause), `validator.js` `isEmail` (MIT), and Apache Commons
Validator `EmailValidator` (Apache-2.0). The implementation is original pure
Redblue.
