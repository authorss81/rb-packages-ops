# data_semver_parse

Pure Redblue implementation of [Semantic Versioning 2.0.0](https://semver.org/).
The package parses versions into structured records, compares precedence,
evaluates npm-style ranges, sorts version lists, and selects the highest
satisfying version without host FFI, native shims, or external processes.

Concept id: `data_data_semver_parse`

## Installation and imports

```redblue
import data_semver_parse
```

The module is resolved from `src/data_semver_parse.rb` and exports
`semver_parse`, `semver_compare`, `semver_satisfies`, `semver_is_valid`,
`semver_sort`, and `semver_max_satisfying`.

## Parsed version records

`semver_parse(version)` returns an ordinary record with these fields:

| Field | Kind | Meaning |
| :--- | :--- | :--- |
| `major`, `minor`, `patch` | number or `nothing` | Numeric core components when exactly representable (`0` through `2^53-1`); `nothing` above that limit |
| `major_text`, `minor_text`, `patch_text` | text | Exact decimal core components |
| `prerelease` | list of text | Pre-release identifiers in source order |
| `prerelease_ids` | list | Pre-release identifiers; numeric ones are numbers through `2^53-1` and exact decimal text above that limit |
| `prerelease_numeric` | list of yes/no | Numeric marker per pre-release identifier |
| `prerelease_text` | text | Raw pre-release text, or `""` |
| `build` | list of text | Build metadata identifiers |
| `build_text` | text | Raw build metadata, or `""` |
| `original` | text | The input text exactly as supplied |
| `text` / `version` | text | Canonical `major.minor.patch[-pre][+build]` text |

Build metadata is preserved but never participates in comparison, as required
by the specification.

## API

### `semver_parse(version)`

Parses a SemVer 2.0.0 text into a version record. Surrounding whitespace is
ignored, and a leading `v`, `V`, or `=` is accepted for convenience. A version
record may also be passed in to normalise and validate it.

```redblue
set release to data_semver_parse.semver_parse("1.2.3")
expect release.major to be 1
expect release.prerelease to be []
expect release.build to be []

set preview to data_semver_parse.semver_parse("1.2.3-alpha.1+build.5")
expect preview.prerelease to be ["alpha", "1"]
expect preview.build to be ["build", "5"]
expect preview.text to be "1.2.3-alpha.1+build.5"
```

Malformed input raises an error instead of returning a partial record.

### `semver_compare(first, second)`

Returns `-1`, `0`, or `1` following SemVer 2.0.0 precedence. Pre-release
versions sort before their release, numeric identifiers sort numerically,
non-numeric identifiers sort lexically, and build metadata is ignored. Both
arguments may be text or parsed records.

```redblue
expect data_semver_parse.semver_compare("1.0.0", "2.0.0") to be -1
expect data_semver_parse.semver_compare("1.0.0-alpha", "1.0.0") to be -1
expect data_semver_parse.semver_compare("1.0.0-alpha.1", "1.0.0-alpha.beta") to be -1
expect data_semver_parse.semver_compare("1.2.3+build.1", "1.2.3+build.2") to be 0
```

### `semver_is_valid(version)`

Returns `yes` for a valid version and `no` for malformed input, without
raising.

```redblue
expect data_semver_parse.semver_is_valid("1.2.3") to be yes
expect data_semver_parse.semver_is_valid("1.2") to be no
expect data_semver_parse.semver_is_valid("01.2.3") to be no
expect data_semver_parse.semver_is_valid("1.2.3-01") to be no
```

### `semver_satisfies(version, range)`

Returns `yes` when `version` satisfies `range`, otherwise `no`. Supported range
forms:

- exact versions: `1.2.3`, `=1.2.3`, `==1.2.3`
- comparisons: `>1.2.3`, `>=1.2.3`, `<2.0.0`, `<=2.0.0`
- caret ranges: `^1.2.3`, `^1.2`, `^0.2.3`, `^0.0.3`, `^0`
- tilde ranges: `~1.2.3`, `~1.2`, `~1`, `~>1.2.3`
- wildcards and partials: `*`, `x`, `X`, `1`, `1.2`, `1.x`, `1.2.x`
- hyphen ranges: `1.2.3 - 2.3.4`
- intersections: `>=1.2.3 <2.0.0`
- unions: `1.0.0 || >=2.0.0`

```redblue
expect data_semver_parse.semver_satisfies("1.9.0", "^1.2") to be yes
expect data_semver_parse.semver_satisfies("2.0.0", "^1.2") to be no
expect data_semver_parse.semver_satisfies("1.2.9", "~1.2.3") to be yes
expect data_semver_parse.semver_satisfies("1.3.0", "~1.2.3") to be no
```

Pre-release versions are admitted only when a comparator in the matching set
names a pre-release with the same `major.minor.patch` tuple, matching
node-semver behaviour. Malformed ranges and a lone contradictory comparator set
such as `>=2.0.0 <1.0.0` raise an explicit error. Inside a union, a
contradictory branch matches nothing and does not poison the other branches, so
`>=2.0.0 <1.0.0 || 3.0.0` still accepts `3.0.0`; a union whose every branch is
contradictory raises the explicit error.

### `semver_sort(versions)`

Returns a new list of canonical version texts sorted from lowest to highest
precedence. Inputs may be text or parsed records. Duplicate precedence values
are retained in stable input order.

```redblue
expect data_semver_parse.semver_sort(["1.10.0", "1.2.3", "1.0.0"]) to be ["1.0.0", "1.2.3", "1.10.0"]
expect data_semver_parse.semver_sort(["1.0.0", "1.0.0-alpha"]) to be ["1.0.0-alpha", "1.0.0"]
```

### `semver_max_satisfying(versions, range)`

Returns the canonical text of the highest version that satisfies `range`, or
`nothing` when no version matches.

```redblue
expect data_semver_parse.semver_max_satisfying(["1.2.3", "1.9.0", "2.0.0"], "^1.2") to be "1.9.0"
expect data_semver_parse.semver_max_satisfying(["1.2.3"], "^2") to be nothing
```

## Behaviour and edge cases

- Core components must be non-negative integers without leading zeros.
- Core components and numeric pre-release identifiers must fit in an unsigned
  64-bit integer (`0` through `18446744073709551615`). Larger values are
  rejected instead of being rounded. Decimal text comparison keeps the full
  u64 range exact.
- Host numbers are only exact through `2^53-1` (`9007199254740991`). Parsed
  records expose `major`, `minor`, and `patch` as numbers within that range and
  as `nothing` above it; use `major_text`, `minor_text`, and `patch_text` for
  exact values. `prerelease_ids` use numbers within the safe range and exact
  decimal text above it.
- Version records may supply numeric `major`, `minor`, and `patch` fields only
  through `2^53-1`. Larger record components must use the exact `major_text`,
  `minor_text`, and `patch_text` fields. Numeric record components and numeric
  list identifiers above the safe range are rejected instead of being rounded.
- Exactly three core components are required for a version; ranges accept
  partial versions and wildcard components.
- A version may be at most 4096 characters, a range at most 16384 characters,
  and a range may expand to at most 1024 comparators in total across all
  `||` branches (each comparator set is also limited to 1024 tokens).
- Pre-release and build metadata each contain at most 1024 identifiers.
- `semver_sort` and `semver_max_satisfying` accept at most 100000 versions and
  at most 131072 characters in total; larger lists raise a catchable error
  before any version is parsed. Every list entry, including numeric record
  identifiers, contributes to that budget. Sorting and comparison use byte
  scanning and cached pre-release bytes so long identifiers stay linear rather
  than quadratic.
- A version record's expanded `prerelease` and `build` lists must join to at
  most 4096 characters and contain at most 1024 list entries; expansion is
  bounded before the joined text is built.
- Comparator operators are strict: `==1.2.3` and `=1.2.3` are accepted, but
  doubled operator forms such as `<==1.2.3`, `>==1.2.3`, and `===1.2.3` are
  rejected, as are mixed spellings such as `~=1.2.3` and `^=1.2.3`.
- Partial upper bounds follow npm and carry an implicit `-0` pre-release
  ceiling, so `<1.2` expands to `<1.2.0-0`. A `||` union containing an
  any-version branch (`*`, `x`, `X`, or an empty branch) collapses to that
  unconstrained branch, which does not admit pre-release versions by itself.
- Pre-release identifiers may contain ASCII letters, digits, and hyphens, but
  no empty identifiers or leading zeros in numeric identifiers.
- Build metadata follows the same character rules and is ignored by
  `semver_compare` and `semver_satisfies`.
- A version record's `prerelease` and `build` fields must be text, a list, or
  `nothing`; any other type raises an error. List entries are single
  identifiers, so an entry containing the `.` separator is rejected instead of
  silently expanding into multiple identifiers. A `+` cannot smuggle build
  metadata into a pre-release record field. A record's `text` field must be
  text when present; a non-text `text` field is rejected rather than ignored.
- Only ASCII whitespace (space, tab, LF, CR) is trimmed. Non-ASCII whitespace
  such as a non-breaking space is rejected rather than silently accepted.
- An empty range, `*`, `x`, or `X` matches every non-pre-release version.
- Contradictory ranges and malformed versions raise catchable errors and never
  panic. Impossible wildcard comparators such as `>*` raise the explicit
  "range is contradictory" error. A full comparator beyond the u64 ceiling,
  such as `>18446744073709551615.0.0`, and a partial lower bound that would
  require incrementing past the ceiling, such as `>18446744073709551615`,
  simply match no version instead of raising. Such an unsatisfiable branch is
  isolated inside a union, so `>18446744073709551615 || 1.2.3` still accepts
  `1.2.3`.

## Tests

Run from the package directory:

```bash
for file in tests/*.rb tests/*.rbl; do
    rb test "$file" || exit 1
done
```

The suite covers the core API, the official SemVer 2.0.0 example vectors,
malformed-input sweeps, embedded control bytes, u64 boundaries, range grammar
corners, contradictory unions, record normalization, budget limits, and
larger sorting/matching stress checks.

## Attribution

The semantics follow the Semantic Versioning 2.0.0 specification and the
battle-tested npm `node-semver` package (ISC). Comparison and range behaviour
are also informed by the Rust `semver` crate (MIT OR Apache-2.0), Go's
`github.com/Masterminds/semver` (MIT), and Python's `packaging` library
(Apache-2.0 OR BSD-2-Clause). This package is an independent pure-Redblue
reimplementation and contains no upstream source code, FFI, or native shim.

## License

MIT
