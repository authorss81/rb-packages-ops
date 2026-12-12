# sys_semver_parse

Pure Redblue implementation of [Semantic Versioning 2.0.0](https://semver.org/).
The package parses versions into structured records, compares precedence,
evaluates npm-style version ranges, and bumps release components without host
FFI, native shims, or external processes.

Concept id: `sys_sys_semver_parse`

## Installation and imports

```redblue
import sys_semver_parse
```

The module is resolved from `src/sys_semver_parse.rb` and exports
`semver_parse`, `semver_compare`, `semver_satisfies`, and `semver_bump`.

## Parsed version records

`semver_parse(version)` returns an ordinary record with these fields:

| Field | Kind | Meaning |
| :--- | :--- | :--- |
| `major` | number | Major component |
| `minor` | number | Minor component |
| `patch` | number | Patch component |
| `prerelease` | list of text | Pre-release identifiers in source order |
| `prerelease_ids` | list | Pre-release identifiers with numeric ones as numbers |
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
record may also be passed in to normalise and validate it. When a record carries
a non-empty `text` field, that text is parsed and validated and the remaining
fields are ignored; an empty `text` field falls back to the structured fields.
A non-text `text` field raises an error instead of being silently skipped.

```redblue
set release to sys_semver_parse.semver_parse("1.2.3")
expect release.major to be 1
expect release.minor to be 2
expect release.patch to be 3
expect release.prerelease to be []
expect release.build to be []

set preview to sys_semver_parse.semver_parse("v2.0.0-rc.1+build.007")
expect preview.prerelease to be ["rc", "1"]
expect preview.prerelease_ids to be ["rc", 1]
expect preview.build to be ["build", "007"]
expect preview.text to be "2.0.0-rc.1+build.007"
```

Malformed input raises an error instead of returning a partial record.

### `semver_compare(first, second)`

Returns `-1`, `0`, or `1` following the precedence rules of SemVer 2.0.0.
Pre-release versions sort before their release, numeric identifiers sort
numerically, non-numeric identifiers sort lexically, and build metadata is
ignored. Both arguments may be text or parsed records.

```redblue
expect sys_semver_parse.semver_compare("1.0.0", "2.0.0") to be -1
expect sys_semver_parse.semver_compare("1.0.0-alpha", "1.0.0") to be -1
expect sys_semver_parse.semver_compare("1.0.0-beta.2", "1.0.0-beta.11") to be -1
expect sys_semver_parse.semver_compare("1.2.3+build.1", "1.2.3+build.2") to be 0
```

### `semver_satisfies(version, range)`

Returns `yes` when `version` satisfies `range`, otherwise `no`. The range
grammar follows npm/node-semver:

- exact versions: `1.2.3`, `=1.2.3`, `==1.2.3`
- comparisons: `>1.2.3`, `>=1.2.3`, `<2.0.0`, `<=2.0.0`
- caret ranges: `^1.2.3`, `^0.2.3`, `^0.0.3`, `^0`, `^0.0`
- tilde ranges: `~1.2.3`, `~1.2`, `~1`, `~>1.2.3`
- wildcards and partials: `*`, `x`, `X`, `1`, `1.2`, `1.x`, `1.2.x`
- hyphen ranges: `1.2.3 - 2.3.4`, `1.2 - 2.3`, `1.2.3 - 2`
- intersections separated by whitespace: `>=1.2.3 <2.0.0`
- unions separated by `||`: `1.0.0 || >=2.0.0`

Runs of spaces, tabs, carriage returns, and newlines are normalised before the
range is parsed, so `1.2.3\t-\t2.3.4` and `>=1.0.0\n<2.0.0` behave like their
single-space forms.

Pre-release versions are only admitted when at least one comparator in the
matching set names a pre-release with the same `major.minor.patch` tuple, which
mirrors node-semver and prevents accidental pre-release upgrades. Partial
upper bounds expand the way npm does: `<1.2` becomes `<1.2.0-0` and `<1`
becomes `<1.0.0-0`, so boundary pre-releases are excluded, while a full
`<1.2.0` keeps ordinary precedence.

```redblue
expect sys_semver_parse.semver_satisfies("1.5.0", "^1.2.3") to be yes
expect sys_semver_parse.semver_satisfies("2.0.0", "^1.2.3") to be no
expect sys_semver_parse.semver_satisfies("1.2.9", "~1.2.3") to be yes
expect sys_semver_parse.semver_satisfies("1.5.0", "1.2.3 - 1.6.0") to be yes
expect sys_semver_parse.semver_satisfies("1.2.3-alpha", ">=1.0.0") to be no
expect sys_semver_parse.semver_satisfies("1.2.3-beta", ">=1.2.3-alpha") to be yes
```

Malformed versions and ranges raise an error.

### `semver_bump(version, part)`

Returns the canonical text of the bumped version. `part` accepts `major`,
`minor`, `patch`, and the aliases `breaking`/`break`, `feature`/`feat`, and
`fix`/`bugfix`. `release`/`none` clears pre-release and build metadata without
changing the core numbers. Any pre-release or build metadata is cleared by a
major, minor, or patch bump.

```redblue
expect sys_semver_parse.semver_bump("1.2.3", "major") to be "2.0.0"
expect sys_semver_parse.semver_bump("1.2.3", "minor") to be "1.3.0"
expect sys_semver_parse.semver_bump("1.2.3", "patch") to be "1.2.4"
expect sys_semver_parse.semver_bump("1.2.3-alpha.1+build.5", "patch") to be "1.2.4"
expect sys_semver_parse.semver_bump("1.2.3-alpha.1+build.5", "release") to be "1.2.3"
```

## Behaviour and edge cases

- Core components must be non-negative integers without leading zeros.
- Core components and numeric pre-release identifiers must be within the
  IEEE-754 safe integer range (`9007199254740991`). Larger values raise an
  error instead of being silently rounded, and bumping past the ceiling also
  raises an error.
- Exactly three core components are required for a version; ranges accept
  partial versions and wildcard components.
- Pre-release identifiers may contain ASCII letters, digits, and hyphens, but
  no empty identifiers or leading zeros in numeric identifiers.
- Build metadata follows the same identifier rules and is ignored by
  `semver_compare` and `semver_satisfies`.
- A version record's `prerelease` and `build` fields must be text, a list, or
  `nothing`; any other type raises an error. Numeric list items must be
  non-negative whole numbers within the safe integer range, and text items are
  validated directly so a `+` cannot smuggle build metadata into a pre-release.
- Range upper bounds that would increment past the safe integer ceiling carry
  into the next representable component, or are omitted when no larger major
  version can exist, so valid ceiling versions remain satisfiable.
- An empty range, `*`, `x`, or `X` matches every non-pre-release version.
- A `>=0.0.0` comparator, including partial forms such as `>=0`, `>=0.0`, and
  hyphen lower bounds that reduce to `>=0.0.0`, is unconstrained inside a
  comparator set, matching npm. It therefore does not exclude pre-release
  versions that another comparator in the same set admits.
- If any union branch is an any-version branch (`*`, `x`, `X`, `>=0.0.0`, or an
  empty branch), the whole union collapses to that any-version range. As
  elsewhere, an any-version range still matches only non-pre-release versions.
- `>` and `<` with an entirely wildcard operand match nothing.
- Range operators must be well formed. Doubled or stacked operators such as
  `<==1.2.3`, `>==1.2.3`, `===1.2.3`, `<<1.2.3`, and `~~1.2.3` raise an error
  instead of being reinterpreted as a different comparator.
- Only ASCII space, tab, carriage return, and newline are treated as
  surrounding or separating whitespace. Non-ASCII whitespace and control
  bytes are rejected rather than silently trimmed.
- Versions are capped at 4096 characters and ranges at 16384 characters.
  A parsed range may contain at most 1024 comparators. A version record's
  pre-release and build metadata, whether supplied as text or as a list, is
  capped at 1024 identifiers and 4096 characters. These bounds keep adversarial
  input from consuming unbounded memory or CPU.
- Attacker-controlled fragments included in error messages are restricted to
  printable ASCII and truncated, so malformed input cannot inject control bytes
  or amplify error output.
- Contradictory but syntactically valid comparator sets, such as
  `>2.0.0 <1.0.0`, simply match nothing and return `no`; only malformed ranges
  raise an error.
- Invalid versions, records, ranges, and bump parts raise an error.

## Tests

Run from the package directory:

```bash
rb test tests/sys_semver_parse_test.rb
rb test tests/sys_semver_parse_hardening_test.rbl
rb test tests/sys_semver_parse_slice2_edge_test.rbl
rb test tests/sys_semver_parse_slice3_test.rbl
rb test tests/sys_semver_parse_slice3_hardening_extra_test.rbl
rb test tests/sys_semver_parse_slice3_partial_bound_test.rbl
rb test tests/sys_semver_parse_slice3_edge_matrix_test.rbl
rb test tests/sys_semver_parse_slice3_final_edge_test.rbl
rb test tests/sys_semver_parse_slice4_hardening_test.rbl
rb test tests/sys_semver_parse_slice5_hardening_test.rbl
rb test tests/sys_semver_parse_slice6_hardening_test.rbl
```

## Attribution

The semantics follow the Semantic Versioning 2.0.0 specification and the
battle-tested npm `node-semver` package (ISC). Comparison and range behaviour
are also informed by the Rust `semver` crate (MIT OR Apache-2.0), Go's
`github.com/Masterminds/semver` (MIT), and Python's `packaging` library
(Apache-2.0 OR BSD-2-Clause). This package is an independent pure-Redblue
reimplementation and contains no upstream source code, FFI, or native shim.

## License

MIT
