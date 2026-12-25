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
  duplicate list entry wins. Entry names are validated (environment names,
  `~user` or `user:user`) and the environment is indexed once per call.
- Source text and environment values reject all C0/C1 controls (including CR,
  LF and tab) and full BMP/astral `Default_Ignorable_Code_Point` characters by
  default; `{allow_controls: yes}` is an explicit caller trust boundary. The
  tilde-selected home is exempt only from generic control rejection so it
  reaches structured `unsafe_home`; only the final selected occurrence of a
  duplicate list key is exempt.
- `prepare_environment(nothing, options)` normalizes to an empty prepared
  environment consistent with stateless expansion/lookup on `nothing`.
- Stateless public expansion/lookup uses an internal ephemeral state and never
  touches the prepared-capability registry or CSPRNG, so registry pressure or
  CSPRNG failure cannot break stateless APIs. Prepared capabilities are bounded
  by per-scope, global-byte and token caps; under token or byte pressure minting
  evicts the least-recently-used capability (LRU), lookups refresh recency, and
  evicted handles fail closed with `capability_invalid`. Registry mutations are
  wrapped in an internal ownership guard that re-checks slot/free-list/version
  and epoch state before committing and fails closed on interleaved changes.
  Internal helpers and test hooks are hidden module functions, not exported API.
- Numeric index lookups and mutations accept only finite whole integers in
  range (rejecting NaN, infinities, fractions and huge values), and text
  sanitization/escaping uses linear time with O(1) codepoint classifiers for
  C0/C1 and astral Default_Ignorable ranges.
- Input, output and entry counts are bounded. NUL input and reserved
  private-use sentinel characters U+E000..U+E003 raise catchable errors.
- Double-quoted spans follow shell escaping for `$`, backtick, `"` and `\`.
- Recursive strict errors report `position` and `input` relative to the
  original call. Environment expansion cannot introduce parent traversal into
  a tilde-expanded path, including backslash-separated traversal forms.
- Environment validation enforces an aggregate character budget before
  rescanning values, and prepared lookups reuse validated text. Strict
  recursive expansion fails with `max_depth_exceeded` when references remain at
  the depth limit, and provenance budget exhaustion reports an explicit unknown
  truncated marker instead of position 0.
- Tilde trailing-slash trimming and brace scanning are linear/bounded; the
  binary lookup comparator compares UTF-8 bytes directly without per-comparison
  temporary sorts. `users`/`homes` containers are retained separately from
  scalar environment variables.

## Tests

`tests/sys_shellexpand_test.rbl` contains 12 tests covering nominal expansion,
all tilde forms, record and list maps, single-pass versus full behavior,
escaping and quoting, strict structured errors, unknown users, traversal and
unsafe-home rejection, malformed inputs, lookup behavior, and supplied-map
isolation from the real process environment. `tests/sys_shellexpand_adversarial_test.rbl`
adds regression coverage for recursive error-origin mapping, malformed user and
list names, double-quote escapes, traversal after environment expansion,
unclosed-brace scale, large-environment lookup, whole-number `max_depth`, and
sentinel rejection.

## Runtime notes

The Redblue runtime uses dynamically scoped variables across recursive calls.
The first implementation used recursive expansion and corrupted outer scanner
state; the final implementation uses an iterative full-expansion loop with
protected escape sentinels, so it avoids recursive re-entry entirely. Unused
intermediate helper state was removed and `rb lint` is clean.

No `[BLOCKED_BY_CORE]` items were encountered.
