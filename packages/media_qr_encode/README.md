# media_qr_encode

Pure Redblue QR Code Model 2 encoder. It produces byte-mode QR symbols for
versions 1 through 10 with error-correction levels `L`, `M`, `Q`, and `H`, all
eight data masks, automatic version selection, and automatic or forced mask
selection. No C or Rust FFI is used.

## Layout

```
packages/media_qr_encode/
  package.json
  rb.toml
  README.md
  src/media_qr_encode.rbl
  src/media_qr_encode.rb      (preserved for compatibility)
  modules/media_qr_encode.rbl
  tests/media_qr_encode_test.rb
  tests/media_qr_encode_test.rbl  (canonical copy)
  tests/_dump_test.rb
  tests/simple_test.rb
  tests/media_qr_encode_slice2_hardening_test.rbl
  tests/media_qr_encode_slice2_spec_compliance_test.rbl
  tests/media_qr_encode_slice2_stress_test.rbl
  tests/media_qr_encode_slice2_edge_cases_test.rbl
  tests/media_qr_encode_slice2_extra_edge_cases_test.rbl
  tests/media_qr_encode_slice2_resource_unicode_test.rbl
  tests/media_qr_encode_slice3_hardening_test.rbl
  tests/media_qr_encode_slice3_spec_compliance_test.rbl
  tests/media_qr_encode_slice3_stress_test.rbl
  tests/media_qr_encode_slice3_extra_edge_cases_test.rbl
  tests/media_qr_encode_slice3_additional_edge_cases_test.rbl
  tests/media_qr_encode_slice3_final_edge_cases_test.rbl
  tests/media_qr_encode_slice3_regression_test.rbl
```

The canonical source is `src/media_qr_encode.rbl`; the original `.rb` source is
kept unchanged so existing importers and the original test suite keep working.

## API

```redblue
import media_qr_encode to Q
```

### `Q.qr_encode(data, options)`

Encodes `data` and returns a record:

- `version` - chosen QR version, 1 through 10
- `mask` - chosen or forced data mask, 0 through 7
- `ecc` - normalized error-correction level (`L`, `M`, `Q`, or `H`)
- `size` - matrix width and height in modules
- `matrix` / `modules` - square list of rows; each cell is `0` or `1`
- `text` - deterministic ASCII-art rendering (`##` for dark modules)
- `svg` - deterministic SVG document
- `quiet` - quiet-zone width in modules

`data` may be text or a list of whole-number byte values from 0 to 255.
`options` may be an ECC string (`"L"`, `"M"`, `"Q"`, `"H"`) or a record with
any of these optional fields:

| Field     | Default | Meaning                                  |
|-----------|---------|------------------------------------------|
| `ecc`     | `"M"`   | Error-correction level                   |
| `version` | auto    | Forced version, 1 through 10             |
| `mask`    | auto    | Forced mask, 0 through 7                 |
| `quiet`   | `4`     | Quiet-zone width in modules, 0 to 1024   |

Automatic version selection chooses the smallest version whose byte-mode
capacity fits the payload at the requested ECC level. Automatic mask selection
evaluates all eight masks with the ISO/IEC 18004 penalty rules and picks the
lowest score.

### `Q.qr_matrix(data, options)`

Convenience wrapper that returns only the `matrix` field of `qr_encode`.

### `Q.qr_version(data, options)`

Returns the selected (or forced) version number without building the matrix.

### `Q.qr_mask(data, options)`

Returns the forced mask when one is supplied, otherwise computes the best mask.

## Example

```redblue
import media_qr_encode to Q

set result to Q.qr_encode("HELLO WORLD", {ecc: "M", quiet: 4})
say result.version
say result.mask
say result.text

set modules to Q.qr_matrix([72, 73], {ecc: "H", version: 2, mask: 3})
say length(modules)
```

Invalid input raises an assertion error. This includes unsupported ECC names,
versions outside 1-10, masks outside 0-7, unknown option keys, negative quiet
zones, quiet zones above the 1024-module safety limit, non-byte list entries,
and payloads that exceed the version 10 capacity. Whole-number numeric options
and byte values written as floats (for example `2.0` or `65.0`) are accepted
when they are exactly integral.

## Hardening (Slice 2)

The canonical `.rbl` test suites extend the original coverage without removing
or weakening any existing test:

- `media_qr_encode_slice2_hardening_test.rbl` exercises malformed option
  records, invalid data types, every ECC/mask boundary, forced versions, empty
  and maximum-size payloads, UTF-8 versus explicit bytes, quiet-zone extremes,
  and deterministic auto-mask selection.
- `media_qr_encode_slice2_spec_compliance_test.rbl` pins independent
  `python-qrcode` (BSD-2-Clause) byte-mode checksums for all ECC levels and all
  eight masks, maximum-capacity payloads for versions 1-10, format-information
  placement, version-information placement, function patterns, and module
  validity.
- `media_qr_encode_slice2_stress_test.rbl` runs repeated deterministic encodes,
  published byte-capacity boundary sweeps for every version/ECC pair, mixed
  byte-list/text payloads, and monotonic version growth.
- `media_qr_encode_slice2_edge_cases_test.rbl` pins automatic mask selection
  against Project Nayuki's `qrcodegen` (MIT) reference, verifies that absent
  options equal an empty options record, checks auto-mask
  `qr_matrix`/`qr_encode` equivalence, covers a single-module quiet zone,
  confirms forced-mask helpers still validate payloads, exercises explicit
  null options through every entry point, and checks the version 10
  sixteen-bit byte-count boundary.
- `media_qr_encode_slice2_resource_unicode_test.rbl` proves Unicode text
  (including astral, combining, and NUL characters) matches explicit UTF-8
  byte lists, accepts exactly integral numeric options, exercises quiet zones
  up to 256 modules plus the 1024-module maximum, rejects pathological quiet
  zones before any rendering work, and confirms failed encodes never corrupt
  later deterministic results.

## Hardening (Slice 3)

Slice 3 keeps every existing API and test and adds deeper edge, error-path,
specification, and stress coverage:

- `media_qr_encode_slice3_hardening_test.rbl` rejects malformed option keys and
  non-text ECC values, checks per-field `nothing` defaults, rejects fractional
  and non-finite (infinity) `version`/`mask`/`quiet` values, validates exact
  quiet-zone text/SVG dimensions from 0 to 16 modules, proves quiet zones never
  change modules, checks text/byte equivalence at forced high versions, covers
  exact byte-list capacity transitions, verifies every entry point rejects an
  oversized forced-version payload, distinguishes empty and NUL payloads, and
  confirms option key order and prior calls never affect results.
- `media_qr_encode_slice3_spec_compliance_test.rbl` pins independent
  `python-qrcode` (BSD-2-Clause) byte-mode checksums for every version 1-10 at
  all four ECC levels, all eight masks at versions 2 and 7, both format
  information copies, version information words for versions 7-10, alignment
  patterns, finder separators, timing patterns, and the dark module.
- `media_qr_encode_slice3_stress_test.rbl` encodes large symbols at exact
  capacity for versions 4 H, 7 Q, and 10 L, rejects one byte above capacity,
  repeats deterministic version 2 encodes across all masks with interleaved
  noise, confirms automatic mask selection matches `qr_mask` and forced
  re-encoding for mixed text/byte payloads, and sweeps automatic version
  selection across every byte length for M and Q.
- `media_qr_encode_slice3_extra_edge_cases_test.rbl` exercises non-finite
  numeric options through all four entry points, non-finite byte-list entries,
  huge finite values outside the supported ranges, whole-number float options
  at version 10, forced boundary versions at every ECC level, text/byte
  capacity boundaries for version 10 L and H, byte-count accounting for
  multibyte text at the version 10 L limit, and recovery after failed
  non-finite encodes.
- `media_qr_encode_slice3_additional_edge_cases_test.rbl` covers omitted
  trailing options, signed-zero and exponent-spelled numeric spellings, exact
  text/SVG bounds at the maximum 1024-module quiet zone, forced-capacity
  rejection for additional mid-range and high versions, and mask-helper
  stability across quiet-zone extremes.
- `media_qr_encode_slice3_final_edge_cases_test.rbl` proves empty-list versus
  empty-text equivalence at every ECC level, encodes the complete 0..255 byte
  alphabet at version 10, rejects non-coercible/null/fractional/out-of-range
  data through all four entry points, normalizes ECC spellings, and checks
  quiet-zone boundary plus signed-zero normalization.
- `media_qr_encode_slice3_regression_test.rbl` verifies automatic selection
  against forced re-encoding for every version and ECC level, sweeps automatic
  version growth across L and H capacity ranges, rejects oversized valid lists
  before scanning, validates finder/timing/alignment/dark-module structure for
  every version, and confirms malformed payloads leave the encoder reusable.
  The high-version sweeps are split into separate test cases so each stays
  below the VM step budget without dropping any version or assertion.

The canonical source additionally rejects non-finite numeric values explicitly
before any `math.floor()` call, so the package raises its own assertion instead
of leaking a raw VM error.

## Compatibility

- Java, Python, and other ISO/IEC 18004 byte-mode encoders produce the same
  module matrix for the same payload, version, ECC level, and mask.
- Golden matrices for versions 1, 7, and 10 are covered by
  `tests/_dump_test.rb`; additional independent checksums for all versions and
  masks are covered by the Slice 2 spec-compliance suite.

## Attribution

This is an original pure-Redblue implementation based on the public QR Code
Model 2 specification and the algorithms documented by these permissively
licensed projects:

- Project Nayuki, `qrcodegen` (MIT) -
  <https://www.nayuki.io/page/qr-code-generator-library>
- Kazuhiko Arase, `qrcode-generator` (MIT) -
  <https://github.com/kazuhikoarase/qrcode-generator>

The package itself is released under the MIT license.
