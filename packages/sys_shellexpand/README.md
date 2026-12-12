# sys_shellexpand

Pure Redblue tilde and environment expansion. Everything is driven by a
caller-supplied environment record or `NAME=value` list. The package never
reads the process environment, never starts a shell, and never touches the file
system.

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
| `~user` | `"~user"`, `user`, `home_user`, `HOME_user`, `user:user`, or `users.user` / `homes.user` in the supplied map |

Home values must be absolute and must not contain a `..` segment. User names must
be single safe path components. A missing user returns a structured not-found
record rather than raising or panicking:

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

Returns the raw value as text, or `nothing` when the name is absent. It does not
expand the returned value unless `recursive` is requested. `$NAME` and
`${NAME}` spellings are accepted for convenience.

```redblue
expect S.lookup_var("HOME", {HOME: "/home/a"}) to be "/home/a"
expect S.lookup_var("MISSING", {}) to be nothing
```

## Environment maps

Records use field names as variable names. Numeric values are converted to text.
Lists use `NAME=value` entries; the last duplicate wins. Malformed entries and
non-text list entries raise a catchable package-prefixed error.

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

Codes include `undefined_variable`, `cyclic_variable`, `user_not_found`,
`home_not_found`, `pwd_not_found`, `oldpwd_not_found`, `invalid_user`,
`unsafe_home`, `path_traversal`, and `output_too_large`.

## Escaping and quoting

Outside quotes, a backslash escapes the next character. `\$HOME` expands to the
literal text `$HOME` without resolving it. Single-quoted and double-quoted spans
are preserved literally and their dollar signs are not expanded. `$$` and
positional references such as `$1` are left untouched; this package expands
named environment variables only.

## Limits

- Input and expanded text are capped at 1,048,576 characters.
- Environment maps and lists are capped at 100,000 entries.
- Full expansion is capped at 8 passes by default; `max_depth` may be 1 through 8.
- NUL input is rejected with a catchable error.

## Tests

```bash
rb test tests/sys_shellexpand_test.rbl
rb test tests/sys_shellexpand_hardening_test.rbl
```

The original suite covers the nominal tilde and environment forms, structured
not-found records, traversal rejection, single-pass and full expansion, strict
mode, escaped and quoted spans, list environments and malformed arguments. The
hardening suite adds root and trailing-slash tilde homes, embedded tildes,
tilde error names, unsafe `PWD`/`OLDPWD`, adjacent/empty/numeric variable
forms, precise strict-mode positions, cycles, quoted and escaped values
introduced by the environment, duplicate list entries, eager environment
validation, and proof that expansion never reads the real process environment.

## Attribution

Behavior follows the MIT licensed Rust `shellexpand` crate, Python `os.path`
(PSF-2.0), Go `os.ExpandEnv` (BSD-3-Clause), Node `shell-path` (MIT), and the
POSIX tilde and parameter expansion rules. The implementation is original pure
Redblue with no upstream source code, no shell invocation, and no FFI.
