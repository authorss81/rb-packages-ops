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

The module is resolved from `src/sys_semver_parse.rbl` and exports
`semver_parse`, `semver_parse_strict`, `semver_parse_lax`, `semver_compare`,
`semver_satisfies`, `semver_satisfies_lax`, `semver_satisfies_strict`, and
`semver_bump`. `semver_parse_strict` accepts only canonical SemVer 2.0.0 text
with no surrounding whitespace and no `v`/`=` prefix. The `*_lax` entry points
preserve earlier lenient behaviour for callers that need it; the default entry
points are strict and fail closed.

## Parsed version records

`semver_parse(version)` returns an ordinary record with these fields:

| Field | Kind | Meaning |
| :--- | :--- | :--- |
| `major` | number | Major component |
| `minor` | number | Minor component |
| `patch` | number | Patch component |
| `prerelease` | list of text | Pre-release identifiers in source order |
| `prerelease_ids` | list | Pre-release identifiers with safe numeric ones as numbers and larger numeric ones as canonical digit text |
| `prerelease_text` | text | Raw pre-release text, or `""` |
| `build` | list of text | Build metadata identifiers |
| `build_text` | text | Raw build metadata, or `""` |
| `original` | text | Canonical `major.minor.patch[-pre][+build]` text |
| `source` | text | The input text exactly as supplied |
| `text` / `version` | text | Canonical `major.minor.patch[-pre][+build]` text |

Build metadata is preserved but never participates in comparison, as required
by the specification.

## API

### `semver_parse(version)`

Parses a SemVer 2.0.0 text into a version record. Surrounding whitespace is
ignored, and optional single `v`/`V` and `=` prefixes are accepted in either
order (`v1.2.3`, `=1.2.3`, `v=1.2.3`, `=v1.2.3`). Repeated prefixes such as
`==1.2.3`, `===1.2.3`, or `v==1.2.3` are malformed and raise an error. A version
record may also be passed in to normalise and validate it. When a record
carries a non-empty `text` field, that text is parsed and validated; any
supplied `major`, `minor`, `patch`, `prerelease`, `prerelease_text`, `build`,
`build_text`, or `version` field must agree with it or the record is rejected.
An empty `text` field falls back to the structured fields. A caller-supplied
`prerelease_ids` field is derived rather than trusted, and a non-text `text`
field raises an error instead of being silently skipped. Parsed records keep
the canonical version in `original`, `text`, and `version`, while `source`
preserves the raw input spelling. `semver_parse_lax` restores the older
text-takes-precedence behaviour for compatibility.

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

- exact versions: `1.2.3`, `=1.2.3`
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

Malformed versions and ranges raise an error. `semver_satisfies` and
`semver_satisfies_strict` are strict by default: `==1.2.3`, an empty range, and
empty union branches such as `||` or `1.2.3 ||` raise a reason-specific error
rather than matching nothing or everything. `semver_satisfies_lax` keeps the
legacy behaviour where `==` matches nothing and an empty union branch matches
every non-pre-release version. Ranges receive one up-front ASCII byte pass so
non-ASCII bytes, invalid UTF-8, and embedded separators are rejected before
normalization. Range operands accept lowercase `v` prefixes but reject
uppercase `V` prefixes, and equality-prefixed hyphen bounds such as
`=1.2.3 - 2.0.0` are malformed. Malformed tokens included in diagnostics are
sanitized to the conservative `[A-Za-z0-9._+-]` whitelist; all other
characters become `?`.

All rejection paths emit namespaced `sys_semver_parse:` assertion messages
backed by the fail-closed primitive `_ssp_fail_closed` (an unconditional
division by zero), so rejection still raises even when assertion checks are
disabled. There is no caller-controlled failure helper that can accept an
arbitrary reason and forge a namespaced message. Range parsing holds no shared
mutable cache; every request parses independently and safely for concurrent
hosts.

### `semver_bump(version, part)`

Returns the canonical text of the bumped version. `part` accepts `major`,
`minor`, `patch`, and the aliases `breaking`/`break`, `feature`/`feat`, and
`fix`/`bugfix`. `release`/`none` clears pre-release and build metadata without
changing the core numbers. Any pre-release or build metadata is cleared by a
major, minor, or patch bump.

Bumping follows node-semver's pre-release semantics: a pre-release sorts
immediately before its own release, so bumping a pre-release clears the
pre-release first. `patch` increments only for a release (`1.2.3-alpha` ->
`1.2.3`), `minor` increments for a release or when `patch` is non-zero
(`1.2.3-alpha` -> `1.3.0`, while `1.2.0-alpha` -> `1.2.0`), and `major`
increments for a release or when `minor` or `patch` is non-zero
(`1.2.3-alpha` -> `2.0.0`, while `1.0.0-alpha` -> `1.0.0`).

```redblue
expect sys_semver_parse.semver_bump("1.2.3", "major") to be "2.0.0"
expect sys_semver_parse.semver_bump("1.2.3", "minor") to be "1.3.0"
expect sys_semver_parse.semver_bump("1.2.3", "patch") to be "1.2.4"
expect sys_semver_parse.semver_bump("1.2.3-alpha.1+build.5", "patch") to be "1.2.3"
expect sys_semver_parse.semver_bump("1.2.3-alpha.1+build.5", "minor") to be "1.3.0"
expect sys_semver_parse.semver_bump("1.2.0-alpha", "patch") to be "1.2.0"
expect sys_semver_parse.semver_bump("1.2.3-alpha.1+build.5", "release") to be "1.2.3"
```

## Behaviour and edge cases

- Core components must be non-negative integers without leading zeros.
- Core components must be within the IEEE-754 safe integer range
  (`9007199254740991`). Larger core values raise an error instead of being
  silently rounded, and bumping past the ceiling also raises an error.
- Numeric pre-release identifiers follow SemVer 2.0.0 arbitrary precision:
  all-digit identifiers above `9007199254740991` are accepted, compared by
  canonical digit length then lexicographic order, and exposed in
  `prerelease_ids` as canonical digit text when they cannot be represented
  exactly as a safe runtime number. Input length caps still apply.
- Exactly three core components are required for a version; ranges accept
  partial versions and wildcard components.
- Pre-release identifiers may contain ASCII letters, digits, and hyphens, but
  no empty identifiers or leading zeros in numeric identifiers.
- Build metadata follows the same character rules and is ignored by
  `semver_compare` and `semver_satisfies`. Numeric build identifiers may keep
  leading zeros (`1.2.3+007` is valid); the leading-zero restriction applies
  only to core components and numeric pre-release identifiers.
- A version record's `prerelease` and `build` fields must be text, a list, or
  `nothing`; any other type raises an error. Numeric list items must be
  non-negative whole numbers within the safe integer range, and text items are
  validated directly so a `+` cannot smuggle build metadata into a pre-release.
  Explicit `nothing` aliases count as absent. In strict record validation,
  present non-null prerelease/build aliases must agree with their text aliases,
  including explicit empty strings and empty lists contradictory to non-empty
  values.
- Range upper bounds that would increment past the safe integer ceiling carry
  into the next representable component, or are omitted when no larger major
  version can exist, so valid ceiling versions remain satisfiable.
- `*` , `x`, and `X` match every non-pre-release version. An empty range is
  malformed in strict mode; `semver_satisfies_lax` treats it as any-version.
- A `>=0.0.0` comparator, including partial forms such as `>=0`, `>=0.0`, and
  hyphen lower bounds that reduce to `>=0.0.0`, is normally unconstrained
  inside a comparator set. When the same set also contains a pre-release
  comparator for the `0.0.0` core tuple, however, the lower bound is retained
  so `0.0.0` pre-releases cannot slip past it and are rejected as semantics
  require.
- Empty union branches (`||`, `1.2.3 ||`, `|| 1.2.3`) are malformed in strict
  mode. In `semver_satisfies_lax` they are explicit any-version branches.
  Every union branch is evaluated independently, so an any-version branch
  matches only non-pre-release versions and never hides an explicit
  pre-release branch in the same union. Any-version branches still reject
  pre-release versions on their own.
- `>` and `<` with an entirely wildcard operand match nothing.
- Range operators must be well formed. Doubled or stacked operators such as
  `<==1.2.3`, `>==1.2.3`, `===1.2.3`, `<<1.2.3`, and `~~1.2.3` raise an error
  instead of being reinterpreted as a different comparator. A doubled equality
  sign is never an alias: strict parsing rejects `==1.2.3`, while
  `semver_satisfies_lax` treats it as a matcher that returns no. Only `1.2.3`
  and `=1.2.3` are exact forms.
- Only ASCII space, tab, carriage return, and newline are treated as
  surrounding or separating whitespace. Non-ASCII whitespace and control
  bytes are rejected rather than silently trimmed.
- Versions are capped at 4096 characters and ranges at 16384 characters.
  A parsed range may contain at most 1024 comparators and at most 1024 OR
  branches, with the OR branch count checked before comparator expansion. A version record's
  pre-release and build metadata, whether supplied as text or as a list, is
  capped at 1024 identifiers and 4096 characters. These bounds keep adversarial
  input from consuming unbounded memory or CPU.
- Attacker-controlled fragments included in error messages are restricted to
  the `[A-Za-z0-9._+-]` whitelist, with every other character replaced by `?`,
  and are truncated, so malformed input cannot inject control bytes or amplify
  error output.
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
rb test tests/sys_semver_parse_slice6_deterministic_vectors_test.rbl
rb test tests/sys_semver_parse_slice7_review_hardening_test.rbl
rb test tests/sys_semver_parse_review_fixes_test.rbl
rb test tests/sys_semver_parse_review_final_test.rbl
```

`ops-core/verify.sh` runs every `.rbl`, `.redblue`, and `.rb` file in this
directory, so all hardening suites are executed.

## Attribution

The semantics follow the Semantic Versioning 2.0.0 specification and the
battle-tested npm `node-semver` package (ISC). Comparison and range behaviour
are also informed by the Rust `semver` crate (MIT OR Apache-2.0), Go's
`github.com/Masterminds/semver` (MIT), and Python's `packaging` library
(Apache-2.0 OR BSD-2-Clause). This package is an independent pure-Redblue
reimplementation and contains no upstream source code, FFI, or native shim.

## License

MIT
