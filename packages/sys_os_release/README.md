# sys_os_release

Pure Redblue parser for the freedesktop.org `/etc/os-release` format. It returns
an ordered key/value record and supports unquoted, single-quoted, double-quoted
and escaped values without using a shell, FFI, or external dependencies.

Concept id: `sys_sys_os_release`

## Import

```redblue
import sys_os_release as osr
```

The package entry point is `src/sys_os_release.rbl`. The `modules/` directory
contains a relative link so the Redblue module loader can resolve the import.

## Format rules

| Input | Behavior |
| :--- | :--- |
| Blank line | Ignored. |
| Line whose first non-space character is `#` | Ignored. |
| `ID=debian` | Unquoted value `debian`. |
| `VERSION="12 (bookworm)"` | Double-quoted value `12 (bookworm)`. |
| `NAME='Debian GNU/Linux'` | Single-quoted value, with backslashes literal. |
| `PRETTY="Debian \"GNU/Linux\""` | `\"` becomes `"`. |
| `PATH=a\ b` | Unquoted backslash escapes the next byte. |
| `A=a'b'c"d"` | Adjacent segments concatenate to `abcd`. |
| `A=$(rm -rf /)` | Literal text; command substitution is never executed. |
| `A=` | Empty value. |
| Leading UTF-8 BOM | Ignored only at content offset 0 of `parse_os_release`. |
| CRLF line ending | The trailing carriage return is removed before parsing. |
| Escaped trailing space/tab | Preserved (`A=value\ ` yields `value `). |
| Interior BOM or embedded newline | Rejected, never treated as syntax. |
| Duplicate key | Last value wins; the key keeps its first position. |
| `A=value # note` | The `#` is literal; only whole-line comments are ignored. |

Comments are whole lines only. An inline `#` is part of the value, matching the
os-release rule that only lines beginning with `#` are comments. Keys are
shell-style identifiers (`[A-Za-z][A-Za-z0-9_]*`). Leading underscores and
double-underscore names are rejected so record fields can never shadow
runtime/record internals.

## Public functions

### `parse_os_release(content)`

Parses text into an ordered record whose fields are the variable names. Field
access and `get_value` both work.

```redblue
set release to osr.parse_os_release("ID=debian\nVERSION=\"12 (bookworm)\"")
expect release.ID to be "debian"
expect release.VERSION to be "12 (bookworm)"
expect osr.get_value(release, "ID") to be "debian"
expect keys(release) to be ["ID", "VERSION"]
```

### `get_value(release, key, fallback)`

Returns the value for a key, or `fallback` when the key is absent. The fallback
is optional and defaults to `nothing`. A list of `{key, value}` records is also
accepted.

```redblue
expect osr.get_value(release, "MISSING") to be nothing
expect osr.get_value([{key: "ID", value: "debian"}], "ID") to be "debian"
```

### `parse_line(line, line_number)`

Parses one single-line assignment and returns `{key, value}`. Blank and comment
lines return `nothing`. Embedded `\n` and interior `\r` are rejected, and BOM
stripping is not performed here. The optional one-based line number is used in
error messages.

```redblue
expect osr.parse_line("ID=debian") to be {key: "ID", value: "debian"}
expect osr.parse_line("# comment") to be nothing
```

### `unquote_value(value, line_number)`

Unquotes one raw value using the same rules as `parse_line`.

```redblue
expect osr.unquote_value("\"12 (bookworm)\"") to be "12 (bookworm)"
expect osr.unquote_value("a\\ b") to be "a b"
```

### `parse_file(path)`

Reads a standard OS release file through bounded line streaming from a pinned
file descriptor and parses its content. The path is resolved with
`path_resolve`/`path.realpath`,
must not contain NUL/control characters, Unicode line separators, or `..`
segments, and both the resolved and canonical paths below must be exactly one
of the standard locations: `/etc/os-release`, `/usr/lib/os-release`,
`/usr/local/lib/os-release`, `/etc/initrd-release`.
World-writable `/tmp` paths, the boot-writable `/run` tmpfs, the current
working directory and arbitrary `/etc`, `/proc`, `/sys` or `/dev` paths are
not implicitly trusted.

The canonical target is validated with `path.lstat` as a regular file and its
size is bounded by the 8 MiB content limit before reading, so directories,
FIFOs, sockets and devices are rejected without blocking or loading bytes.
When the host exposes optional `nlink`/`mode` stat fields, hard links
(`nlink != 1`) and group/other-writable modes are rejected fail-closed.
Strict private-directory validation (`_osr_validate_directory_stat_records`)
requires verifiable `mode` and `nlink` metadata and fails closed when absent;
on the current runtime `path.lstat` exposes no mode/nlink, so
`parse_file_trusted` is explicitly **trusted fixture mode** (see below) and
does not claim to enforce POSIX directory ownership/mode privacy.
After accounting for the single trailing CR that CRLF handling strips, the
8 MiB/1 MiB limits apply to CR-stripped content. The reader pins an initial
descriptor, captures a baseline SHA-256 digest of its bounded content, and
then performs two independent pinned reads requiring both reads to match each
other and the baseline digest; final `path.realpath`/`path.same_file`/
`path.lstat` identity, type, size and digest checks detect rename swaps and
same-inode, same-size in-place rewrites. The runtime exposes no
nonblocking-open/openat primitive, so the reader uses equivalent fail-closed
hardening: `parse_file_trusted` revalidates fixture root components
(structurally, plus optional mode/nlink when exposed) immediately before the
final lstat/open sequence, keeps that lstat adjacent to the open, validates
the freshly opened descriptor's identity, type and size before any line read,
and rejects pinned snapshot/expected-size mismatches fail-closed. Exact raw
disambiguation is performed in memory from a bounded `/proc/self/fd/<n>`
reread with pre/post regular-file, identity and exact-size checks; no
temporary file or shared-directory copy is created. This package therefore
requires Linux `/proc` (procfs); environments without `/proc` fail closed.
The public API limits exposure to standard os-release locations and
`parse_file_trusted` rejects known world-writable/pseudo-filesystem roots.
Callers must still not place attacker-writable symlinks or files inside a
trusted root; the trusted fixture tree must be private to the caller. Missing
paths, non-regular files and read failures return sanitized errors that do
not echo the supplied path.

```redblue
set release to osr.parse_file("/etc/os-release")
```

### `parse_file_trusted(path, trusted_root)`

Opt-in variant for private fixtures and test files. `trusted_root` is an
explicit caller-supplied directory (resolved with `path.realpath`, must not be
empty, the filesystem root, contain `..` segments, or be a known shared-
writable or pseudo-filesystem location such as `/tmp`, `/var/tmp`, `/dev`,
`/proc`, `/sys`, `/run/lock` or `/run/user`; a private dedicated fixture root
below `/tmp` or `/var/tmp` is accepted only when it is itself anchored under
the caller's working directory, such as a CI checkout at `/tmp/ci/work`).
Both the resolved and canonical
file paths must stay under `trusted_root`, so symlinks escaping the root are
rejected. The same bounded regular-file read checks as `parse_file` apply.
This API is explicit trusted fixture mode, not a filesystem privacy
guarantee on hosts without stat metadata. When the host exposes optional stat
mode/nlink metadata, the trusted root and every directory component must be
non-symlinked private directories with no group/other write bits; otherwise
the caller must choose a private root that untrusted users cannot write to.
Denied roots such as `/var/tmp`, `/run/lock` and `/run/user`
are rejected for the trusted root and for both the resolved and canonical
target paths, and the canonical trusted root must stay inside the caller's
working tree (which blocks unrelated absolute roots such as `/var` or `/home`).
Target basenames must be checked-in fixture names (such as `os-release` or
`ubuntu_22_04_os-release`) or tightly bounded generated names of the form
`sys_os_release_<lowercase_stem>_<digits>.txt`.

```redblue
set release to osr.parse_file_trusted("tests/fixtures/release", ".")
```

### `ordered_keys(release)` and `version()`

`ordered_keys` returns the record's key order. `version()` returns the package
version.

## Errors and limits

NUL bytes, Unicode line separators (U+0085/U+2028/U+2029), lines longer than
1,048,576 bytes, input longer than 8,388,608 bytes, more than 100,000 unique
keys, missing `=`, reserved runtime field names, invalid variable names,
unterminated quotes, and dangling value backslashes raise catchable,
package-prefixed `Runtime failure`s. Attacker-controlled error fragments are
sanitized to printable ASCII. Line-aware failures include the one-based
offending line number, for example:

```text
sys_os_release: line 2: unterminated double quote
```

`get_value` uses constant-time record field access without rebuilding the key
list, and list-entry duplicate lookup follows the same last-wins semantics as
parsed records while requiring text values. List inputs to `get_value` and
`ordered_keys` are bounded to at most 100,000 entries (`MAX_KEYS`); raw lists
larger than 200,000 entries (`MAX_ENTRIES`, also the parser line/entry cap)
report the entry limit first. Both reject with package-prefixed errors.
`ordered_keys` refuses caller-constructed records that were not returned by
this package instead of enumerating an arbitrary external record before caps
can be checked; records produced by `parse_os_release` are registered in an
append-only provenance ledger as bounded snapshots and remain limited to
`MAX_KEYS`. Entries are never evicted, so earlier valid records remain usable
regardless of later parse history.

## Attribution

Behavior follows the freedesktop.org os-release specification and systemd
environment-file parsing semantics. API and error-handling decisions are
informed by Python configparser (PSF-2.0), Rust os-release crates
(MIT/Apache-2.0), Go os-release readers (MIT/BSD-3-Clause), and the MIT
`sys_env_path` package in `authorss81/rb-packages`. The implementation is
original pure Redblue.
