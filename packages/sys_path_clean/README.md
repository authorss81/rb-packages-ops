# sys_path_clean

Pure Redblue lexical path normalization. `sys_path_clean` resolves `.`, `..`,
and repeated separators without calling `stat`, reading symlinks, or touching
the filesystem in its lexical APIs. Symlink-looking components are ordinary
text and are never dereferenced there. An explicit filesystem-aware containment
API (`canonical_path_within` / `canonical_within_root`) resolves existing
ancestors and rejects symlink/junction escapes.

## API

```redblue
import sys_path_clean as P

P.clean_path(path)
P.clean_path(path, {windows: yes})
P.clean_path_safe(path, options)
P.clean_path_result(path, options)
P.advisory_path_within(path, root, options)
P.advisory_within_root(path, root, options)
P.clean_path_within(path, root, options)   // legacy advisory alias
P.within_root(path, root, options)         // legacy advisory alias
P.canonical_path_within(path, root, options)
P.canonical_within_root(path, root, options)
P.open_path_within(path, root, options)
P.open_within_root(path, root, options)
P.windows_path_check(path, options)
P.is_absolute(path, options)
P.split_path(path, options)
P.path_components(path, options)
P.join_paths(parts, options)
```

### `clean_path(path, options)`

Returns a lexically cleaned path. Omitted `options` follow the host path
grammar: POSIX with `/` on POSIX hosts, and strict Windows with both `/` and
`\` on Windows hosts. Pass `"posix"` or `no` explicitly for POSIX semantics
regardless of host.

- `""` becomes `"."`.
- `"."`, `"./"`, and equivalent dot-only relative forms become `"."`.
- `".."`, `"../"`, and `"../.."` preserve their leading parent components.
- `"..."` is an ordinary filename, not a parent component.
- Duplicate and trailing separators collapse. `"a//b///"` becomes `"a/b"`.
- An absolute path can never escape its root: `"/a/../.."` becomes `"/"`.
- `"a/./b/../../c/"` becomes `"c"`.
- No filesystem lookup is performed. `"link/../target"` becomes `"target"`
  even when `link` would be a symlink on a real filesystem.

Options:

- `nothing` (omitted): host-appropriate mode via `_spc_host_windows()` —
  POSIX on POSIX hosts, strict Windows on Windows hosts.
- `no`: explicit POSIX mode on every host.
- `yes`, `"windows"`, or `"win32"`: strict Windows mode using both `/` and `\`.
- `"posix"` or `"unix"`: POSIX mode.
- `{windows: yes, separator: "/"}`: strict Windows parsing with `/` in output.
- `{separator: "\\"}`: enables strict Windows parsing and selects `\` output.
- Windows mode is strict by default. Callers that explicitly require legacy
  lexical Windows behavior must opt out with
  `{windows: yes, strict_windows: no}`; the shorthand `yes` always enables
  strict validation.
- `{strict_windows: yes}`: implies Windows mode and rejects
  NTFS-hostile components with `unsafe_component`: alternate data stream
  colons, illegal characters (`* ? < > | "` and C0 controls), trailing dots or
  spaces, degenerate `.`/`..` components, components longer than 255 UTF-16
  code units, reserved device names (including
  `COM¹`/`LPT¹` variants, `CONIN$`, `CONOUT$`, and `CLOCK$`, after trimming
  Win32-insignificant trailing spaces/dots from the base before the extension,
  so `CON .txt`, `NUL .log`, and `COM¹ .txt` are rejected), and arbitrary
  device namespace paths (`\\.\PhysicalDrive0`, `\\.\pipe\name`,
  `\\?\GLOBALROOT\...`). Unsafe components are rejected even when a later `..`
  would cancel them. Extended drive paths (`\\?\C:\...`) and extended UNC paths
  (`\\?\UNC\server\share`) remain allowed.
- `{allow_device: yes}` (or alias `allow_devices: yes`): explicitly permits
  device namespace paths in strict Windows mode; `allow_device: no` conflicts
  with `windows: no`.

Windows mode recognizes drive-relative (`C:foo`), drive-absolute (`C:\foo`),
rooted (`\foo`), UNC (`\\server\share`), extended-length (`\\?\C:\...`,
`\\?\UNC\server\share\...`), and device (`\\.\...`, `\\.\UNC\...`) paths.
Extended `UNC` detection and canonicalization are ASCII case-insensitive.
The drive/namespace root and the first two UNC or extended-UNC root components
are positional slots: they are preserved verbatim (including literal `..`) and
can never be popped by later parent components. Malformed UNC roots with fewer
than the required server and share components are rejected with `invalid_path`.
Drive-relative paths with no remaining components normalize to their drive
prefix (`C:` and `C:foo\..` become `C:`), matching Windows lexical cleaners.

Option records reject unknown keys with `invalid_option` (for example
`{wondows: yes}`), and contradictory aliases or values such as
`{windows: no, win32: yes}` or `{windows: no, separator: "\\"}` are rejected
rather than silently resolved by iteration order.

### `clean_path_safe(path, options)` and `clean_path_result(path, options)`

Returns a structured record instead of raising:

```redblue
{ok: yes, value: "a/b", error: nothing}
{ok: no, value: nothing, error: {code: "clean_failed", message: "..."}}
```

`clean_path_safe` (and its alias `clean_path_result`) means **non-raising**,
not confined or traversal-safe: `clean_path_safe("../../etc/passwd")` succeeds
with `value: "../../etc/passwd"`. Use `advisory_path_within` or the descriptor-verified
`open_path_within` when containment is needed.

### Advisory containment: `advisory_path_within`, `advisory_within_root`, and legacy `clean_path_within` / `within_root`

`advisory_path_within(path, root, options)` returns
`{ok: yes, value: <absolute cleaned path>, error: nothing}` or an error record
with code `invalid_root` (root is not absolute or invalid), `outside_root`
(path escapes), or the same error as `clean_path_safe`.
`advisory_within_root` returns a yes/no boolean. The legacy names
`clean_path_within` and `within_root` are compatibility wrappers for these
advisory functions; new code should use the explicit `advisory_*` names or the
descriptor-verified `open_path_within` API.

These helpers are filesystem-aware **advisory** aliases of
`canonical_path_within` / `canonical_within_root` and are subject to the TOCTOU
limitation below: they return a pathname after separate `lstat`/`realpath`
checks and are not an authorization primitive or OS sandbox. Explicit
`lexical_path_within`, `lexical_within_root`, and `lexical_contained` preserve
the pure lexical algebra. Windows containment comparison uses parsed root
identity checks (rooted roots cannot contain UNC, extended, drive, or device
paths), compares path text case-sensitively by default (no filesystem
case-sensitivity assumptions are made), and always enforces strict Windows
validation on the root and candidate path even when `strict_windows` is
omitted; default Windows mode is itself strict.

### `canonical_path_within(path, root, options)` and `canonical_within_root(path, root, options)`

Filesystem-aware containment check. These first apply the lexical containment
rules above, then canonicalize both the root and candidate through the host
filesystem: existing ancestors are resolved with `realpath`, symlinks/internal
links are followed, and any non-existing tail is appended lexically. A symlink,
junction, or reparse point that resolves outside the canonical root is
rejected with `outside_root`; broken or cyclic links fail closed with the same
code. A symlink passed as the root is resolved before comparison, and internal
links whose canonical target remains inside the resolved root are allowed. The
root itself must exist and resolve (a nonexistent root fails with
`invalid_root`), while non-existing descendant tails of the candidate are
allowed. Popping a missing tail with `..` resumes filesystem resolution for
subsequent components. `canonical_path_within` returns `{ok: yes, value: <canonical absolute path>,
error: nothing}` or `{ok: no, value: nothing, error: {code, message}}`, where
codes include `invalid_root`, `outside_root`, `component_limit`, `text_limit`,
and the same errors as `clean_path_safe`. Canonical resolution walks existing
components incrementally from the root without materializing cumulative prefix
lists, treats only genuine ENOENT as a non-existing tail, and fails closed on
ENOTDIR and every other `lstat`/`realpath` error, and caps canonical paths at
256 components and 32768 characters. Io missing-path classification is
platform-scoped and trusts only a trailing `(os error N)` suffix (or an exact
whole-message fallback): POSIX ENOENT=2, Windows ERROR_FILE_NOT_FOUND=2 and
ERROR_PATH_NOT_FOUND=3 on Windows hosts only. POSIX `ESRCH`=3 and
ENOTDIR-equivalent codes (POSIX 20, Windows 267) fail closed, so attacker-text
inside a path cannot spoof EACCES/ELOOP/EIO/ENOTDIR as a missing tail.
`canonical_within_root` returns a yes/no boolean.

**Advisory-only / TOCTOU limitation:** these canonical helpers return a plain
path string after an `lstat`/`realpath` check-then-use sequence. They are
advisory containment checks, **not** atomic authorization primitives or an OS
sandbox: an ancestor symlink or junction can be swapped after validation and
before a caller opens the returned path. Callers requiring atomic confinement
must re-open the target through an OS handle/fd-relative API (`openat2`-style
`RESOLVE_BENEATH`/`NO_SYMLINKS` or component-wise `openat` plus final open)
and verify the opened descriptor/inode.

### `open_path_within(path, root, options)` and `open_within_root(path, root, options)`

Descriptor-verified handle-confinement API. On success it returns
`{ok: yes, value: <canonical absolute path>, handle: <file_reader>, fd: "<n>",
ino: "<inode>", mnt_id: "<mount id>", error: nothing}`. The caller owns the
handle and must close it with `files.close` (or `F.close`). `open_within_root`
is an alias.

Before opening, the path must canonicalize inside the resolved root and pass
`lstat` as an existing non-symlink regular file. The runtime still lacks
fd-relative `openat`/`openat2` and `O_NOFOLLOW`/`O_NONBLOCK`, so the final
pathname open is followed immediately by descriptor-level verification on
Linux `/proc`: the freshly created descriptor is identified by before/after fd
snapshot, its `/proc/self/fd/<n>` target must still equal the canonical pathname
and stay under the canonical root, `path.same_file` must tie the descriptor to
that pathname/inode, the opened target must be a regular non-symlink file, and
`/proc/self/fdinfo/<n>` inode and mount id must remain unchanged. Any mismatch
(symlink/device/FIFO swap, same-path replacement, unlink/deleted target,
unverifiable descriptor, malformed input, or runtime failure) closes the
handle and returns a structured error with no `handle` key. The pre-open
`lstat` rejects FIFOs/devices without blocking; a malicious swap in the tiny
window between that check and the open syscall remains bounded by descriptor
validation immediately after open and by caller-side trusted root permissions.
On hosts without Linux `/proc` descriptor identity metadata the API fails
closed with `unsupported` rather than issuing an unverified handle.

### `windows_path_check(path, options)`

Explicitly validates a Windows path for NTFS-hostile components (including
when a caller explicitly passed a non-strict option). Returns
`{ok: yes, value: <cleaned path>, error: nothing}` or a structured error with
code `unsafe_component`. Default Windows mode already enforces the same
checks. Invalid options or non-Windows mode return a
structured `invalid_option` result instead of raising. Device namespace paths
are rejected unless `allow_device: yes` is supplied.

### `is_absolute(path, options)`

Returns `yes` for POSIX paths beginning with `/`, and in Windows mode for
drive-absolute, rooted, and UNC paths. Drive-relative paths such as `C:foo` are
not absolute. Malformed roots are rejected with `invalid_path`, and
`strict_windows: yes` enforces the same NTFS component checks as `clean_path`.

### `split_path(path, options)`

Returns lexical components, dropping empty components created by repeated or
trailing separators. `.` and `..` components are preserved and the root itself
is not included. Malformed roots are rejected with `invalid_path`, and
`strict_windows: yes` enforces the same NTFS component checks as `clean_path`.
Use `is_absolute` to test for a root.

```redblue
P.split_path("/a//b/./")  // ["a", "b", "."]
P.split_path("a/b/")      // ["a", "b"]
P.split_path("")          // []
```

### `path_components(path, options)`

Returns the resolved non-root components from the same lexical cleaning used by
`clean_path`, including `strict_windows: yes` validation. Leading relative
parent components are retained.

```redblue
P.path_components("a/./b/../c")  // ["a", "c"]
P.path_components("a/../../b")   // ["..", "b"]
P.path_components("/a/../..")    // []
```

### `join_paths(parts, options)`

Joins a list of text parts with the selected separator and cleans the result.
An empty list returns `""`. Empty entries do not add separators.

Unlike `os.path.join`, Node `path.join`, and Go `filepath.Join`, later absolute
parts do **not** reset the result: all parts are concatenated with the selected
separator and then lexically cleaned. For example `join_paths(["a", "/b"])`
returns `"a/b"`, and `join_paths(["a", "\\b"], yes)` returns `"a\\b"`.

```redblue
P.join_paths(["a", "b"])        // "a/b"
P.join_paths(["/a", "b"])       // "/a/b"
P.join_paths(["a", "/b"])       // "a/b"
P.join_paths(["a", ".."])       // "."
P.join_paths([])                // ""
```

## Errors and limits

Errors are raised through Redblue's catchable runtime path with stable
`[code]` prefixes: `invalid_type`, `invalid_option`, `nul_byte`, `text_limit`,
`component_limit`, `dotdot_limit`, `invalid_path`, and `unsafe_component`.

- NUL bytes are rejected before any normalization.
- Text is limited to 8,388,608 characters.
- Strict Windows components are limited to 255 UTF-16 code units (NTFS
  per-component limit); this is enforced in addition to the overall text
  limit. No separate Win32 extended-path total-length cap (such as 32,767) is
  enforced beyond the overall text limit.
- A path is limited to 262,144 components; separator counts are scanned
  before splitting so separator floods fail without allocating huge lists.
  `join_paths` enforces the same 262,144-entry ceiling before joining.
- Strict Windows paths are limited to 65,536 components, enforced before
  segment expansion and resolution.
- Surviving relative parent components are limited to 100,000 per call across
  `clean_path`, `is_absolute`, `split_path`, and `path_components`. Benign
  `a/..` cancellations spend no parent budget, and `..` operations clamped at
  an absolute root also spend none.
- Validation failures abort unconditionally even if a host compiles assertions
  out; `clean_path_safe` catches all Runtime failures and maps unknown ones to
  `clean_failed`.

## Attribution

Semantics are informed by POSIX.1-2017 pathname rules, Python `posixpath`
(PSF-2.0), the Rust `path-clean` crate (MIT), Node.js `path` (MIT), and Go
`path/filepath` (BSD-3-Clause). The implementation is original pure Redblue and
uses no upstream source code, FFI, or external processes.
