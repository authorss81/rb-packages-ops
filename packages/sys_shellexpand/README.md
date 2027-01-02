# sys_shellexpand

Pure Redblue tilde and environment expansion. Everything is driven by a
caller-supplied environment record or `NAME=value` list. The package never
reads the process environment, never starts a shell, and never reads the file
system during expansion. Only prepared-capability registry mutation uses a
process-unique atomic lock file under the system temporary directory.

Concept id: `sys_sys_shellexpand`

## Import

```redblue
import sys_shellexpand to S
```

The entry point is `src/sys_shellexpand.rbl`. `modules/sys_shellexpand.rbl` is a
relative link for the Redblue module loader.

## Public functions

All functions accept an optional third argument. It may be omitted, a `yes`/`no`
strict flag, a policy name (`"strict"`, `"lenient"`, `"full"`, `"single"`), or an
options record:

```redblue
{strict: yes, recursive: yes, full: yes, max_depth: 8, on_missing: "error"}
```

### `expand_tilde(value, environment, options)`

Expands a leading tilde only.

| Form | Source |
| :--- | :--- |
| `~` | `HOME` |
| `~+` | `PWD` |
| `~-` | `OLDPWD` |
| `~user` | exact-case `"~user"`, `home_user`, `HOME_user`, `user:user`, or `users.user` / `USERS.user` / `homes.user` / `HOMES.user` in the supplied map (no bare variable or case-folded fallback) |

By default tilde expansion is the only expansion performed. When
`recursive`/`full` is requested, the tilde-expanded result is then rescanned
for environment references with the same bounded passes, cycle guard and
`on_partial`/`report_partial` handling as `expand_str`; option records no
longer silently ignore those fields.

Home values must be absolute and must not contain a `..` segment. User names
must be single safe path components. A missing user returns a structured
not-found record rather than raising or panicking:

```redblue
expect S.expand_tilde("~/docs", {HOME: "/home/a"}) to be "/home/a/docs"
expect S.expand_tilde("~alice", ["~alice=/home/alice"]) to be "/home/alice"
set missing to S.expand_tilde("~nosuchuser", {HOME: "/home/a"})
expect missing.ok to be no
expect missing.error_code to be "user_not_found"
```

### `expand_env(value, environment, options)`

Expands `$NAME` and `${NAME}` references. Unknown names stay literal by
default. Values are inserted literally and are not rescanned in a single-pass
call:

```redblue
set d to "$"
expect S.expand_env(d + "NAME", {NAME: "red"}) to be "red"
expect S.expand_env(d + "{NAME}", {NAME: "red"}) to be "red"
expect S.expand_env(d + "MISSING", {}) to be d + "MISSING"
```

Path safety is guarded by default (`guard_path: yes`) for every public
expansion function, including `expand_env` and recursive `lookup_var`; pass
`{guard_path: no}` for the legacy unguarded single-pass behavior.

In strict mode a missing name returns a structured record:

```redblue
set result to S.expand_env(d + "MISSING", {}, "strict")
expect result.ok to be no
expect result.error_code to be "undefined_variable"
expect result.name to be "MISSING"
```

### `expand_full(value, environment, options)`

Expands a leading tilde and repeatedly resolves nested environment references
with cycle detection. Escaped dollars and quoted spans stay literal:

```redblue
set d to "$"
set environment to {HOME: "/home/a", A: d + "B", B: "bee"}
expect S.expand_full("~/" + d + "A", environment) to be "/home/a/bee"
expect S.expand_full("\\" + d + "HOME", environment) to be d + "HOME"
expect S.expand_full("'" + d + "HOME'", environment) to be "'" + d + "HOME'"
expect S.expand_full("\"" + d + "HOME\"", environment) to be "\"" + d + "HOME\""
```

### `expand_str(value, environment, options)`

Combined tilde and environment expansion in one pass by default. Passing a
`"full"` policy or `{full: yes}` gives the same recursive behavior as
`expand_full`:

```redblue
expect S.expand_str("~/docs", {HOME: "/home/a"}) to be "/home/a/docs"
expect S.expand_str(d + "A", {A: d + "B", B: "bee"}) to be d + "B"
expect S.expand_str(d + "A", {A: d + "B", B: "bee"}, "full") to be "bee"
```

### `lookup_var(name, environment, options)`

Returns the raw value as text. It does not expand the returned value unless
`recursive` is requested. `$NAME` and `${NAME}` spellings are accepted for
convenience. A missing name always returns a structured `undefined_variable`
not-found record (in default, strict and recursive modes), never a bare
`nothing`:

```redblue
expect S.lookup_var("HOME", {HOME: "/home/a"}) to be "/home/a"
set missing to S.lookup_var("MISSING", {})
expect missing.ok to be no
expect missing.found to be no
expect missing.error_code to be "undefined_variable"
expect S.lookup_var("MISSING", {}, "strict").error_code to be "undefined_variable"
```

## Environment maps

Records use field names as variable names. Finite numeric values are validated
against the same length and total-character bounds as text and canonicalized to
their canonical text form when an environment is prepared, so every lookup and
expansion path observes text consistently. Non-finite numbers are rejected.
Lists use `NAME=value` entries; the last duplicate wins. Malformed entries,
invalid names and non-text list entries raise a catchable package-prefixed
error. Record and list environments are validated and indexed once per call;
lookups then use a direct prepared index (a record field access) rather than a
linear scan over the entry list, giving O(1) lookup time after preparation.

`prepare_environment(nothing, options)` normalizes `nothing` to an empty
prepared environment, consistent with stateless expansion/lookup on `nothing`.

## Control characters and trust boundary

By default this package rejects all C0 and C1 control characters in source text
and environment values, including tab (U+0009), LF (U+000A) and CR (U+000D),
as well as Unicode bidi, zero-width, format and complete astral
`Default_Ignorable_Code_Point` characters (including variation selectors
U+E0100..U+E01EF and the full U+E0000..U+E0FFF range). NUL is always rejected.
This blocks ANSI/terminal escape, log-forging, header and CR/LF command
injection through untrusted values. Pass `{allow_controls: yes}` only when the
caller has already established a trusted boundary and intentionally wants raw
controls preserved; opt-in values are still subject to NUL/sentinel rejection
and path guards. The tilde-selected HOME/user-home value is exempt from generic
control rejection only so it reaches the structured `unsafe_home` path-safety
result, and only the final selected occurrence of a duplicate list key gets
that exemption; earlier duplicates and unselected entries are still rejected.

## Structured errors

Error records contain:

- `ok`, `found` set to `no`
- `kind`, `code`, `error_code` with a stable code
- `message`, `error`, `detail` with a readable description
- `name` / `variable` for environment errors
- `user` for tilde errors
- `position` / `index` for the source offset
- `input` and `value` where relevant
- `details` with the same code, message and location fields

Codes include `undefined_variable`, `cyclic_variable`, `max_depth_exceeded`,
`user_not_found`, `home_not_found`, `pwd_not_found`, `oldpwd_not_found`,
`invalid_user`, `unsafe_home`, `path_traversal`, `partial_expansion`, and
`output_too_large`.

In recursive strict mode, reaching `max_depth` while any active reference
remains returns `max_depth_exceeded` instead of silently reporting a partially
expanded result. Recursive strict errors normally report the resolved source
`position` with `position_unknown: no` and `provenance: "resolved"`. If the
provenance search exhausts its node, reference or character budget, the record
sets `position` and `index` to `nothing`, `position_unknown: yes`, and
`provenance: "truncated"` rather than inventing position `0`. Errors that are
not tied to a source offset (for example `cyclic_variable`,
`max_depth_exceeded`, `undefined_variable` from a positional-less lookup, and
tilde metadata errors) also report `position`/`index` as `nothing` with
`position_unknown: yes`; only a real offset 0 reports `position: 0` with
`position_unknown: no`.

## Escaping and quoting

Outside quotes, a backslash escapes the next character. `\$HOME` expands to the
literal text `$HOME` without resolving it. Single-quoted spans are preserved
literally and their dollar signs are not expanded.

Double-quoted spans are preserved literally in default/lenient mode and apply
the documented backslash escapes for `$`, `` ` ``, `"`, `\` and newline:
`"\$HOME"` becomes `"$HOME"`, `"\`cmd\`"` becomes `` "`cmd`" ``, `"a\"b"`
becomes `"a"b"`, `"a\\b"` becomes `"a\b"`, and a backslash before any other
character is kept. This package does not implement POSIX double-quote
expansion. In `strict` and `full` modes an unescaped double-quoted `$NAME` or
valid `${NAME}` reference is rejected with `invalid_syntax` instead of being
silently parsed and left literal; escaped `\$` and single-quoted text remain
literal. Quoted `$(`, backticks and malformed `${...}` forms keep their
dedicated `command_substitution` and `invalid_parameter_expansion` errors.
`$$` and positional references such as `$1` are left untouched; this package
expands named environment variables only.

## Limits

- Input and expanded text are capped at 1,048,576 characters.
- Control characters (including CR, LF and tab) are rejected in source and
  environment values by default; `{allow_controls: yes}` is an explicit trust
  boundary opt-in. The complete astral `Default_Ignorable_Code_Point` range
  (U+1BCA0..U+1BCA3, U+1D173..U+1D17A and U+E0000..U+E0FFF, including
  U+E0100..U+E01EF variation selectors) is classified as controls and guard
  padding.
- Environment maps and lists are capped at 100,000 entries and 8,388,608 total
  characters per call (numeric record values count by their canonical rendered
  length), and are validated and indexed once per call. Environment keys are
  capped at 1,024 characters each and 8,388,608 characters in total, including
  plain keys in list environments. The prepared lookup stores already-validated
  canonical text values, so repeated lookups do not rescan values and large or
  aliased maps cannot amplify validation work.
- Nested `users`/`USERS`/`homes`/`HOMES` records are retained as tilde user
  containers and kept separate from scalar variables, so a scalar `users` value
  remains usable as `$users`.
- Unclosed `${` runs are scanned once, not rescanned per dollar sign. In lenient
  mode an unclosed `${` leaves that dollar and the remainder of the input
  literal, including later braced references such as `${A}`, instead of
  rescanning bytes that belong to the unclosed expansion; strict and full modes
  return `invalid_parameter_expansion`.
- Full expansion is capped at 8 passes by default; `max_depth` must be a whole
  number from 1 through 8. Strict mode fails with `max_depth_exceeded` when
  unresolved references remain after the pass budget. Recursive/full
  expansion fails closed by default on truncation or cycle breaks, returning a
  structured `partial_expansion` (or `cyclic_variable`) error whose `value`
  does not echo unresolved `$REF` text. Explicit `on_partial: "keep"` or
  `report_partial: yes` opts into a structured record
  `{ok: yes, found: yes, partial: yes, value, text, unresolved}` instead of a
  bare unresolved string.
- Path traversal checks normalize both `/` and `\` separators, so mixed-slash
  `..` segments in tilde homes, tilde remainders and environment values inserted
  into tilde paths are rejected with `path_traversal` (non-tilde environment
  expansion keeps backslashes literal).
- With `guard_path: yes` (the default for all expansion functions), any colon in
  a path segment is rejected as a Windows alternate data stream / drive marker
  (`unsafe_home`), so `/home/a/file:secret` and `C:/x` cannot slip past the
  guard; reserved Windows device names (`CON`, `PRN`, `AUX`, `NUL`, `COM1`-`COM9`,
  `LPT1`-`LPT9`, including case variants, extensions and trailing dots/spaces)
  are rejected the same way. `guard_path: no` consistently disables all
  optional path guards (traversal, ADS/drive, reserved names, UNC and device
  paths) across `expand_tilde`, `expand_env`, `expand_str`, `expand_full` and
  `lookup_var`; structural argument validation (for example absolute-home and
  control character checks) and NUL/sentinel rejection remain enforced.
- NUL input and the reserved private-use sentinel characters U+E000 through
  U+E004 are rejected with a catchable error so escape sentinels can never
  corrupt output.
- Tilde user names are restricted to `[A-Za-z0-9_][A-Za-z0-9_.-]*` (at most 255
  characters, never `.` or `..`) and list entry names must be valid environment
  variable names, `~user` or `user:user` keys; malformed entries raise a
  catchable error instead of becoming unreachable keys.
- Strict errors produced during recursive passes report `position` and `input`
  relative to the original call, not to an intermediate expansion value.
- When a value starts with a tilde, parent traversal introduced by later
  environment expansion is rejected with `path_traversal`.

## Tests

```bash
rb test tests/sys_shellexpand_test.rbl
rb test tests/sys_shellexpand_hardening_test.rbl
rb test tests/sys_shellexpand_adversarial_test.rbl
```

The original suite covers the nominal tilde and environment forms, structured
not-found records, traversal rejection, single-pass and full expansion, strict
mode, escaped and quoted spans, list environments and malformed arguments. The
hardening suite adds root and trailing-slash tilde homes, embedded tildes,
tilde error names, unsafe `PWD`/`OLDPWD`, adjacent/empty/numeric variable
forms, precise strict-mode positions, cycles, quoted and escaped values
introduced by the environment, duplicate list entries, eager environment
validation, and proof that expansion never reads the real process environment.
The fifth-round review suite covers multi-thousand-entry indexed lookup structure, alternate
data streams and reserved Windows names, explicit unknown error positions,
`expand_tilde` recursive/partial options, strict missing `lookup_var` records,
aligned `guard_path` defaults and fail-closed argument validation. The final
review-edge suite covers fail-closed recursive partial records, exact-case tilde
user keys, structured `lookup_var` misses, exact unresolved-budget accounting,
and linear guard/sanitize classifiers.

## Public contract

Public entries (`expand_tilde`, `expand_env`, `expand_full`, `expand_str`,
`lookup_var`) never leak host-specific exceptions: validation failures return a
structured record with `ok: no`, a stable `error_code` (for example
`invalid_argument`, `conflicting_options` or `capability_invalid`) and a
sanitized `message`. Options resolve order-independently: aliases on the same
semantic axis (such as `mode`, `policy`, `strict` and `on_missing`) must agree,
and disagreeing values fail closed with `conflicting_options`.

Drive-path detection is anchored to the start of a path segment and permits
label-like non-path text such as `note:value`, `a:b` and `mailto:user@example.com` while
rejecting `C:/x`, `c:/x`, `a:/b` and `/home/C:/Windows`. Numbers use a
canonical text form (plain decimal where the host agrees, lowercase `e` without
`+` or leading exponent zeros otherwise). Astral ignorable characters sanitize
to the braced escape shape `\u{E0021}` in error records, while BMP controls keep
four-hex escapes.

Prepared environments can be created and used through the public capability
API: `prepare_environment(environment, options)` returns an authenticated
record, `lookup_prepared(prepared, name, options)` returns `{ok: yes, found:
yes, name, value}` or a structured miss, and `release_prepared(prepared)`
revokes the capability. Forged, mutated or revoked capabilities fail closed
with `capability_invalid`.

Prepared environments are valid **only** with `lookup_prepared` and
`release_prepared`. Passing a valid prepared record to `expand_tilde`,
`expand_env`, `expand_full`, `expand_str` or `lookup_var` is a boundary misuse:
it fails closed with `capability_invalid` and revokes that misused token.
Unrelated live capabilities survive ordinary expansion calls and are not
cleared by them; they remain usable until explicitly released. Each prepared
scope is capped at 16 MiB of serialized retained state. Capabilities are
isolated per caller: token or byte pressure from one caller never evicts,
revokes, or reallocates another caller's live capability. A failed preparation
completes validation and secret/token derivation before its single atomic
commit, so failures never disturb existing handles. Stateless `expand_tilde`,
`expand_env`, `expand_full`, `expand_str` and `lookup_var` do not mint
capabilities, use the registry, or call the CSPRNG, so registry pressure and
CSPRNG failure cannot break them. Registry mutations serialize through a
process-unique host atomic `O_CREAT|O_EXCL` lock file plus an epoch/token
ownership lease, so simultaneous or reentrant callers fail closed instead of
interleaving. The production CSPRNG contract validates four distinct canonical
UUIDv4 samples for per-sample diversity, repetition, combined coverage and
pairwise positional independence before deriving any secret or token.
Internal helpers and test hooks are hidden module functions, not exported API.
Capability validation is O(1): the immutable private state is held in the
registry slot, record flags are checked directly against it, and the presented
capability is compared with its bound token in constant time; the dead
cached-digest contract has been removed rather than trusted without
verification. Numeric environment values serialize to one canonical
plain-decimal form (no exponent notation, no negative zero, no trailing `.0`).
Numeric indices are accepted only as whole finite integers in range; text
sanitization uses linear O(1) codepoint classifiers for control and astral
Default_Ignorable characters.

## Attribution

Behavior follows the MIT licensed Rust `shellexpand` crate, Python `os.path`
(PSF-2.0), Go `os.ExpandEnv` (BSD-3-Clause), Node `shell-path` (MIT), and the
POSIX tilde and parameter expansion rules. The implementation is original pure
Redblue with no upstream source code, no shell invocation, and no FFI.
