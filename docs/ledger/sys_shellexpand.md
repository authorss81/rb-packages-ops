# sys_shellexpand — Implementation Ledger

Package: `packages/sys_shellexpand` (pkg-sys-245)
Concept: `sys_sys_shellexpand`

Scope: new pure-Redblue package for tilde and environment expansion with
caller-supplied maps. The package does not invoke a shell, does not read the
process environment, and does not touch the file system. Manifests, README,
source, module links, and a canonical `.rbl` test suite were added.

## Public API

- `expand_tilde(value, environment, options)`
- `expand_env(value, environment, options)`
- `expand_full(value, environment, options)`
- `expand_str(value, environment, options)`
- `lookup_var(name, environment, options)`

The optional third argument may be omitted, a yes/no strict flag, a policy name,
or an options record. Redblue binds a missing trailing argument to `nothing`, so
two-argument calls remain supported.

## Behavior

- Leading `~`, `~+`, `~-` and `~user` are expanded from the supplied map.
- `$NAME` and `${NAME}` are expanded. Unknown names stay literal by default.
- Single-pass calls insert values literally. Full mode repeatedly expands with a
  bounded pass count and cycle detection.
- Escaped dollars and single/double quoted spans stay literal during full mode.
- Strict mode returns a structured record with `ok: no`, `code`, `error_code`,
  message and location fields instead of leaving an unknown reference.
- Tilde homes must be absolute and free of parent traversal. Tilde users must be
  safe single path components, so `~nosuchuser` returns a structured
  `user_not_found` record without panicking.
- Records and `NAME=value` lists are accepted as environments; the last
  duplicate list entry wins.
- Input, output and entry counts are bounded. NUL input raises a catchable
  package-prefixed error.

## Tests

`tests/sys_shellexpand_test.rbl` contains 12 tests covering nominal expansion,
all tilde forms, record and list maps, single-pass versus full behavior,
escaping and quoting, strict structured errors, unknown users, traversal and
unsafe-home rejection, malformed inputs, lookup behavior, and supplied-map
isolation from the real process environment.

## Runtime notes

The Redblue runtime uses dynamically scoped variables across recursive calls.
The first implementation used recursive expansion and corrupted outer scanner
state; the final implementation uses an iterative full-expansion loop with
protected escape sentinels, so it avoids recursive re-entry entirely. Unused
intermediate helper state was removed and `rb lint` is clean.

No `[BLOCKED_BY_CORE]` items were encountered.
