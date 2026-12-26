# sys_which

Pure Redblue executable path resolver. The package implements the PATH search,
empty-entry, direct-path, execute-bit and symbolic-link rules used by
`which`-style tools without using FFI, external processes, or host file-system
calls.

Concept id: `sys_sys_which`

## Installation and imports

The package exposes the module `sys_which`. All paths, command names, PATH
entries, metadata keys, and symlink targets are matched by exact UTF-8 text and
byte spelling: there is no Unicode normalization, case folding, or whitespace
trimming. Canonically equivalent spellings such as precomposed `é` and
decomposed `e\u0301` are distinct paths.

```redblue
import sys_which

set files to [
    {path: "/", kind: "directory", mode: "755"},
    {path: "/bin", kind: "directory", mode: "755"},
    {path: "/bin/tool", kind: "file", mode: "755"}
]
expect sys_which.which("tool", {PATH: "/bin"}, files) to be "/bin/tool"
```

Redblue resolves the module through `modules/sys_which.rb` or
`modules/sys_which.rbl` (both package-local symlinks point at `src/sys_which.rbl`).

## File system snapshots

Redblue does not expose host environment variables or file metadata such as
permission bits. The resolver therefore works on a caller-supplied snapshot of
the file system. A snapshot is a list of entries, a record map from path to
metadata, a single entry record, or a record with an `entries` list. The package
never reads or writes the host file system.

A list entry may be a text path (treated as a regular file with unknown execute
permission, which fails closed) or a record with these fields:

| Field | Meaning |
| :--- | :--- |
| `path` (or `name`, `filename`) | Required path text. |
| `kind` (or `type`) | `file`, `directory`, `symlink`, `fifo`, `socket`, `device`, `block`, or `char`. Defaults to `file`. |
| `mode` (or `permissions`) | Octal text such as `"755"`, `"0755"`, or `"0o755"`, or a numeric permission mask such as `493`. |
| `executable` (or `is_executable`, `x`) | `yes`/`no` or a textual boolean. Overrides `mode` when present. |
| `uid`, `gid` | Optional numeric owner identity for this entry; absent values are unresolved and cannot match owner/group execute bits. |
| `exists` | `yes`/`no`; entries with `no` are ignored. |
| `target` (or `destination`, `points_to`) | Required for `symlink` entries; absolute or relative to the link's directory. |
| `directory` (or `is_directory`, `dir`) | Boolean convenience for marking a directory. |

A file entry with neither `executable` nor `mode` fails closed and is treated
as non-executable. Use `executable: yes` or an effective execute bit to opt in.
A directory entry used for traversal must have an effective execute/search bit
via `mode` or `executable: yes`; a recorded directory with mode `000`, no
effective execute bit, `executable: no`, or no permission metadata is not
traversable. Traversal is fail-closed: every traversed ancestor, including `/`
when it is the containing directory, must be present in the snapshot as a
searchable directory. Sparse snapshots that omit intermediate ancestors are
denied. Raw snapshot paths containing `..` components are also checked against
their actual traversed parent chain: every real ancestor named before (and
reached through) the `..` must be present as a searchable directory, otherwise
that snapshot entry is excluded fail-closed rather than lexically collapsed
into a grant. A relative path without a slash resolves against the current
directory `.` and `./tool` uses `.` as its implicit anchor; every named ancestor
still requires explicit directory metadata.

```redblue
set files to [
    {path: "/", kind: "directory", mode: "755"},
    {path: "/bin", kind: "directory", mode: "755"},
    {path: "/bin/tool", kind: "file", mode: "755"},
    {path: "/bin/old", kind: "file", mode: "644"},
    {path: "/bin/tool-link", kind: "symlink", target: "tool"}
]

expect sys_which.is_executable("/bin/tool", files) to be yes
expect sys_which.is_executable("/bin/old", files) to be no
expect sys_which.is_executable("/bin/tool-link", files) to be yes
expect sys_which.is_executable("/tool", [{path: "/tool", kind: "file", mode: "755"}]) to be no
```

A record map uses paths as keys. Values may be metadata records, `yes`/`no`,
text kinds, or octal/numeric modes. If a map metadata record contains any of
the path alias fields `path`, `name`, or `filename`, the normalized value must
equal the map key; conflicting or empty path aliases fail closed instead of
being silently overridden. A record containing any of the field names
`path`, `name`, or `filename` is always treated as a single entry record rather
than a map; use a list snapshot when a map key would collide with those reserved
field names. A record whose `entries` field is a list is treated as a wrapper,
and the `entries` list takes precedence over every sibling field and sibling
map key (including malformed siblings and slash-bearing keys), which are
ignored. A wrapper may also carry caller identity fields `uid`, `gid`, and
`groups`. Absent caller `uid`/`gid` are unresolved rather than `0`, and
`groups` defaults to `[]`; resolved identities are used for effective
permission checks. Partial or unresolved identities fail closed: owner bits
require both owner and caller `uid` to be resolved and equal, and group bits
require a resolved owner `gid` plus a fully resolved caller identity proving
the caller is not the owner (`uid` and `gid` resolved with `uid` unequal). If
owner or caller identity is incomplete, only the world/other execute bit can
grant execution (with the documented root exception when caller `uid` is
resolved as `0`). When `entries` is not a list it is an ordinary map key, so a
file named
`entries` can be written as `{entries: {kind: "file", mode: "755"}}`. Because
Redblue record literals only accept identifier field names, paths containing `/`
are built with `collections.namedtuple`:

```redblue
set snapshot to collections.namedtuple(["/", "/bin", "/bin/dir", "/bin/tool"], [
    {kind: "directory", mode: "755"},
    {kind: "directory", mode: "755"},
    {kind: "directory", mode: "755"},
    {kind: "file", mode: "755"}
])

expect sys_which.which("tool", {PATH: "/bin"}, snapshot) to be "/bin/tool"
expect sys_which.is_executable("/bin/dir", snapshot) to be no
```

## API

### `find_in_path(command, path_value, filesystem)`

Searches `path_value` in order and returns the first executable regular file, or
`nothing`. `path_value` may be a PATH text using `:` separators or a list of
directory texts. An empty PATH entry means the current directory, as in POSIX.

```redblue
set files to [
    {path: "/", kind: "directory", mode: "755"},
    {path: "/first", kind: "directory", mode: "755"},
    {path: "/second", kind: "directory", mode: "755"},
    {path: "/first/tool", kind: "file", mode: "644"},
    {path: "/second/tool", kind: "file", mode: "755"},
    {path: "local-tool", kind: "file", mode: "755"}
]

expect sys_which.find_in_path("tool", ["/first", "/second"], files) to be "/second/tool"
expect sys_which.find_in_path("local-tool", "", files) to be "local-tool"
expect sys_which.find_in_path("missing", ["/first"], files) to be nothing
```

A non-executable or directory candidate is skipped so a later PATH directory can
provide the executable. When `command` contains `/`, it is treated as a direct
path and PATH is not searched:

```redblue
expect sys_which.find_in_path("/bin/tool", [], files) to be "/bin/tool"
expect sys_which.find_in_path("./local-tool", [], files) to be "local-tool"
```

PATH directories and paths without a trailing separator are normalized for
display: duplicate separators and `.` segments are removed, and a candidate keeps
its original spelling when that spelling still resolves to the same snapshot
entry. `..` segments are resolved after following any symbolic links, so with
`/bin -> /usr/bin`, `/bin/../tool` resolves through `/usr/bin/..` to `/usr/tool`
rather than lexically collapsing to `/tool`; when the collapsed spelling points
elsewhere, the resolved path is returned. A direct command whose path ends in `/`
is rejected and returns `nothing`, matching `shutil.which` and Go
`exec.LookPath`; a trailing separator is not silently stripped from a direct
path. A path whose final non-empty component is `.` or `..` is likewise rejected
before resolution, so `/bin/tool/.` does not resolve to `/bin/tool`. An empty
command returns `nothing`. Symbolic links in intermediate path components are
resolved before the final component is looked up, so `/bin/tool` resolves through
a `/bin` symlink to `/usr/bin`, while the original candidate path is still
returned.

### `which(command, environment, filesystem)`

Resolves a command through the PATH from `environment` and returns the first
executable path, or `nothing`. `environment` may be:

- a record containing `PATH`, `Path`, or `path` (a PATH text or a list),
- a PATH text or a list of directory texts,
- `nothing`, which uses the default search path
  `/usr/local/bin:/usr/bin:/bin:/usr/local/sbin:/usr/sbin:/sbin`.

```redblue
expect sys_which.which("tool", {PATH: "/first:/second"}, files) to be "/second/tool"
expect sys_which.which("tool", "/second", files) to be "/second/tool"
expect sys_which.which("tool", ["/second"], files) to be "/second/tool"
expect sys_which.which("tool", {}, files) to be "/second/tool"
```

A record without a PATH field also uses the default search path. An empty PATH
text (`{PATH: ""}`, `""`) is a single empty PATH entry and therefore searches
the current directory, matching POSIX, `shutil.which` and `find_in_path`; an
empty PATH list (`{PATH: []}`) contains no entries and resolves nothing. A
direct path in `command` ignores the environment, including an invalid
environment value:

```redblue
expect sys_which.which("/bin/tool", {PATH: "/nope"}, files) to be "/bin/tool"
expect sys_which.which("/bin/tool", 42, files) to be "/bin/tool"
expect sys_which.which("local-tool", {PATH: ""}, files) to be "local-tool"
expect sys_which.which("tool", {PATH: []}, files) to be nothing
```

### `is_executable(path, filesystem)`

Answers `yes` when `path` names an executable regular file in the snapshot,
otherwise `no`. Directories and special files are not executable. Symbolic links
are followed in every path component, including relative targets, chains,
dangling links, and loops; relative targets are resolved against the link's
directory after any intermediate directory symlinks are resolved. A path with a
trailing separator or a final `.`/`..` component is not executable:

```redblue
set links to [
    {path: "/", kind: "directory", mode: "755"},
    {path: "/real", kind: "directory", mode: "755"},
    {path: "/bin", kind: "directory", mode: "755"},
    {path: "/real/tool", kind: "file", mode: "755"},
    {path: "/bin/tool", kind: "symlink", target: "/real/tool"},
    {path: "/bin/chain", kind: "symlink", target: "tool"},
    {path: "/bin/dangling", kind: "symlink", target: "missing"},
    {path: "/bin/loop-a", kind: "symlink", target: "loop-b"},
    {path: "/bin/loop-b", kind: "symlink", target: "loop-a"}
]

expect sys_which.is_executable("/bin/tool", links) to be yes
expect sys_which.is_executable("/bin/chain", links) to be yes
expect sys_which.is_executable("/bin/dangling", links) to be no
expect sys_which.is_executable("/bin/loop-a", links) to be no
```

Symlink chains are limited to 40 hops. The same budget covers symlinks in
intermediate directory components and in the final link chain, so 20 directory
hops plus 20 final hops is accepted while 40 directory hops plus one final hop
is rejected. A link to a directory, a non-executable file, a missing target, or
a target ending in a trailing separator or a final `.`/`..` component is not
executable. This target-spelling rule applies at every link in a chain,
including links reached from another link. A path that traverses a component
that exists in the snapshot as a non-directory, including through a symlink, is
not executable, matching
`ENOTDIR`; intermediate ancestors absent from the snapshot are denied rather
than treated as an implicit searchable directory. An empty path returns `no`.

## Execute-bit semantics

For text modes, `"755"`, `"0755"`, and `"0o755"` are octal; for numeric modes,
the value is the permission mask itself (`493` is `0755`). Execute access uses
fail-closed POSIX class precedence rather than any execute bit: if the entry
owner uid and caller uid are both resolved and equal, only the owner execute bit
counts; otherwise if the entry owner gid is resolved and matches the caller gid
or one of the caller supplemental groups, only the group execute bit counts;
otherwise only the other execute bit counts. Owner `uid`/`gid` are unresolved
when omitted from an entry, and caller `uid`/`gid` are unresolved when omitted
from an `entries` wrapper (with no supplemental groups by default). Unresolved
ownership or caller identity cannot grant owner/group bits, while the world
(other) execute bit still grants execution. Provide entry `uid`/`gid` and
caller `uid`, `gid`, and `groups` on an `entries` wrapper to model resolved
identities. An explicit
`executable` field must agree with the execute bit derived from any present
`mode`/`permissions` field; conflicting metadata raises an error. All metadata
aliases are validated and must agree rather than using first-declared
precedence. Symlink target aliases compare parent-parent (`..`) spelling
literally after removing only empty and `.` segments (plus trailing-separator
and final-dot flags), so `/real`, `/./real`, and `//real` agree while
`/x/../real` does not agree with `/real` even though both lexically normalize
to the same path.
Directory search permission uses the same effective rule at every traversed
ancestor directory:

```redblue
set files to {uid: 1000, gid: 2000, groups: [3000], entries: [
    {path: "owner-no", uid: 1000, mode: "0011"},
    {path: "group-yes", uid: 5000, gid: 2000, mode: "0010"},
    {path: "supp-yes", uid: 5000, gid: 3000, mode: "0010"},
    {path: "other-yes", uid: 5000, gid: 8000, mode: "0001"},
    {path: "override-no", uid: 1000, mode: "0000", executable: no},
    {path: "override-yes", uid: 1000, mode: "0100", executable: yes}
]}

expect sys_which.is_executable("owner-no", files) to be no
expect sys_which.is_executable("group-yes", files) to be yes
expect sys_which.is_executable("supp-yes", files) to be yes
expect sys_which.is_executable("other-yes", files) to be yes
expect sys_which.is_executable("override-no", files) to be no
expect sys_which.is_executable("override-yes", files) to be yes
```

## Error behavior

Malformed arguments and metadata raise catchable runtime errors rather than
silently producing a wrong path. Error messages sanitize and escape untrusted
text (newlines, ANSI control bytes, NUL, and non-ASCII bytes become `\xNN`
escapes) and are bounded to a small fixed size so hostile metadata or map keys
cannot inject control sequences or flood output. Resource limits reject paths
longer than 65536 UTF-8 bytes or with more than 4096 components, PATH values
with more than 4096 entries, snapshots with more than 4096 entries, and
combined PATH plus snapshot text larger than 1048576 UTF-8 bytes; the aggregate
budget is shared across both inputs rather than applied independently and all
path, PATH, environment and raw-value accounting is byte-based. Snapshot
index and tree construction paths are charged against that same aggregate
budget as well, so adversarial normalized path/tree expansion fails closed with
the aggregate-budget error instead of consuming unbounded work. Derived
paths that would exceed 65536 bytes (such as a long PATH entry plus
command, a symlink target plus remaining suffix, or a relative-target join) are
skipped or left unresolved instead of raising. Numeric modes and `uid`/`gid`
identities must be finite whole numbers in range before any floor or bit
operation. Validation also rejects non-text commands or paths, NUL characters
(including snapshot map keys and symlink targets), non-list or non-record
snapshots, a single-entry record whose `path`/`name`/`filename` is not text,
invalid map values, non-text PATH entries, unknown kinds, invalid octal modes,
and symlinks without a target. Conflicting aliases for the same metadata (for
example mismatched `path`/`name`/`filename`, `kind`/`type`/`directory`,
`executable`/`mode`, or symlink target aliases) are rejected, and duplicate
normalized snapshot paths are rejected fail-closed regardless of entry order
or whether one of the duplicates is marked `exists: no`. Snapshot entry paths
whose `..` traversal occurs after a symbolic-link component are rejected,
while ordinary lexical `..` segments that do not cross a symlink remain
accepted.
Explicit null metadata is rejected rather than treated as an omitted field,
including `kind: nothing`; only an absent `kind`/`type` field defaults to
`file`. Metadata such as `kind`, `mode`,
`executable`, and a symlink `target` is validated even when `exists` is `no`. A
missing command or non-executable file is a normal `nothing`/`no` result, not an
error.

## Tests

Run the package tests from this directory:

```bash
rb test tests/sys_which_test.rb
rb test tests/sys_which_edge_test.rbl
rb test tests/sys_which_slice2_audit_test.rbl
rb test tests/sys_which_slice2_edge_matrix_test.rbl
rb test tests/sys_which_slice2_extra_test.rbl
rb test tests/sys_which_slice2_final_edge_test.rbl
rb test tests/sys_which_slice2_hardening_extra_test.rbl
rb test tests/sys_which_slice2_hardening_test.rbl
rb test tests/sys_which_slice2_remediation_test.rbl
rb test tests/sys_which_slice2_spec_test.rbl
rb test tests/sys_which_slice3_compliance_test.rbl
rb test tests/sys_which_slice3_edge_test.rbl
rb test tests/sys_which_slice3_generated_test.rbl
rb test tests/sys_which_slice3_hardening_extra_test.rbl
rb test tests/sys_which_slice3_hardening_extra2_test.rbl
rb test tests/sys_which_slice3_hardening_extra3_test.rbl
rb test tests/sys_which_slice3_hardening_extra4_test.rbl
rb test tests/sys_which_slice3_hardening_extra5_test.rbl
rb test tests/sys_which_slice3_hardening_final_test.rbl
rb test tests/sys_which_slice3_malformed_test.rbl
rb test tests/sys_which_slice3_nested_symlink_test.rbl
rb test tests/sys_which_slice3_remediation_test.rbl
rb test tests/sys_which_slice3_spec_test.rbl
rb test tests/sys_which_slice3_stress_test.rbl
rb test tests/sys_which_slice13_alias_duplicate_test.rbl
rb test tests/sys_which_slice4_edge_test.rbl
rb test tests/sys_which_hardening_review_test.rbl
rb test tests/sys_which_slice5_edge_test.rbl
rb test tests/sys_which_slice6_edge_test.rbl
```

The original suite covers mode and explicit-flag handling, shadowed PATH
entries, empty PATH entries, direct paths, trailing-separator rejection, lexical
normalization, environment records, record maps, text entries, metadata aliases,
intermediate directory symlinks, relative targets under symlinked parents, `..`
traversal after a symlinked parent, non-directory intermediate components,
symlink chains and loops, malformed metadata and map keys, metadata validation
with `exists: no`, argument validation, deep chains, and large PATH lists.

The Slice 2 hardening suite adds explicit-null rejection, numeric and textual
mode boundaries, textual boolean spellings, every documented kind alias,
alias agreement rules, case-sensitive record-map keys, wrapper precedence,
duplicate normalized path rejection, root clamping, unusual lexical paths,
symlink target dot segments, intermediate `ENOTDIR` cases, symlink loops,
argument and snapshot error matrices, empty-command short-circuiting,
`PATH`/`Path`/`path` precedence, direct-path environment isolation, and wide
snapshot, long-name, deep-path and root-clamp stress cases.

The Slice 2 remediation suite pins explicit-null rejection for every metadata
alias (`kind`/`type`, `mode`/`permissions`, the executable flags, `exists`, the
directory flags and symlink target aliases), path/kind/mode/executable alias
agreement and conflict rejection, symlink targets whose final component is `.`/`..` or whose target is
a root, whitespace and `0o`/`0O` mode text boundaries, special-file kinds,
wrapper versus single-entry versus record-map precedence, environment alias
precedence, case-sensitive normalized map keys, duplicate normalized path
rejection and long empty-entry PATH runs.

The Slice 2 edge-matrix suite adds direct paths that normalize to bare or root
spellings, root and nested PATH resolution with explicit ancestors, scalar record-map values, integral
float modes, near-miss malformed metadata, PATH separator runs, wrapper
precedence with ignored sibling fields, key-pinned symlink targets, trailing
separators in text snapshot entries, intermediate symlink targets ending in a
separator or dot segment, and mixed alias/empty-run/long-name/symlink-depth
stress cases.

The Slice 2 audit suite adds PATH/`Path`/`path` alias precedence where only
the winning alias is validated, record-map metadata pinned to its key while
validating sibling path aliases for agreement, text snapshot entries with dot segments and
trailing separators, PATH entries that are files or links to files, symlink
targets with duplicate separators and root-clamped `..` segments, direct-path
isolation from malformed and NUL-bearing PATH shapes, scalar map mode prefix and
range boundaries, and a combined alias/empty-entry/symlink-chain stress case.

The Slice 2 differential suite stores 240 deterministic vectors generated offline
with a Python model of POSIX lexical normalization and `ENOTDIR` handling. The
vectors pin `is_executable` and direct-path `find_in_path` at normalization
boundaries without any runtime randomness or external dependency.

The additional edge suite pins whitespace-significant command names, root and
separator-only commands, execute-flag/mode agreement validation and conflicting alias rejection,
whitespace and empty record-map keys, empty PATH alias values, normalized
duplicate entry rejection, and direct-path snapshot validation.

The supplemental edge suite pins high permission bits (sticky/setuid/setgid),
textual `exists` spellings, relative-path symbolic links and chains, PATH
trailing and duplicate separators, and the interaction between wrapper and
single-entry snapshots and symlink resolution.

The Slice 3 edge suite pins literal command text for shell and path
punctuation (including colons, wildcards, Unicode, tabs and newlines), canonical
snapshot spellings with trailing separators and dot segments, PATH display
spelling through final symlinks, empty PATH entry ordering, relative symlink
targets routed through symlinked parents, and empty record-map metadata.

The Slice 3 malformed suite extends rejection to every documented metadata alias
(`destination`, `points_to`, `type`, `permissions`, `is_directory`, `dir`, `x`,
and so on), malformed environment aliases, record-map and wrapper shapes,
near-miss mode/boolean/kind syntax, NUL characters in every path-bearing field,
and malformed snapshots that must fail before any lookup occurs.

The Slice 3 spec suite pins the effective user/group/other execute-bit matrix
and special bits, exact default PATH order, direct-path environment isolation,
missing-ancestor denial and non-directory (`ENOTDIR`) components, and the shared
40-hop symlink budget for directory and final components.

The Slice 3 stress suite covers wide record maps, long duplicate snapshot
rejection lists, long PATH scans and empty-entry runs, deep lexical paths and root
clamping, very long command names with repeated separators, and large symlink
cycles and chains.

The Slice 3 generated suite deterministically builds alias families from dot
segments, redundant `x/..` pairs, root clamps and repeated separators, then
checks every final and directory symlink chain length from 0 through 41 against
the exact 40-hop boundary.

The Slice 3 nested-symlink suite pins per-hop target validation across final
link chains, including trailing separators and final `.`/`..` components on
nested targets, loops, dangling links, symlinked PATH parents, internal dot
segments and duplicate slashes, absolute target spellings, and the relative
chain hop budget.

The review hardening suite pins fail-closed missing-ancestor denial, effective
uid/gid/groups execute-class precedence and unresolved-identity denial,
non-finite/fractional mode and identity rejection, bounded escaped error
messages for hostile kind and map-key text, derived-path overflow skipping and
unresolved symlink targets/joins, shared aggregate PATH-plus-snapshot budgets,
multibyte UTF-8 byte-budget enforcement across path/PATH/environment/raw-value
inputs, cross-sign duplicate snapshot rejection in both entry orders and all
public APIs, symlink-crossing snapshot `..` rejection with ordinary `..`
preservation, and symlink-aware canonical display with strict intermediate
directories.

The Slice 4 edge suite adds full PATH-list validation before an early match,
canonical-entry precedence that rejects contradictory alias-only snapshot
entries under symlinked PATH directories, nested
NUL-bearing environment isolation for direct paths, per-hop alias fallback for
final symlink chains, snapshot validation for non-empty rejected path
shapes (including trailing separators, final `.`/`..`, root and relative dot
paths) as well as empty PATH text, `entries` wrapper precedence over sibling
path-map keys, and rejection of adversarial component, path-length, PATH-list
and snapshot resource limits.

The Slice 3 compliance suite adds literal shell-metacharacter and
whitespace-bearing command names, redundant leading and trailing separators in
direct paths, symlink targets containing spaces and root-clamped dot segments
(including `ENOTDIR` traversal through a file), validation of every metadata
alias on ignored `exists: no` entries, and untrimmed PATH directory text with
literal spaces.

The Slice 3 extra suites pin the remaining search and snapshot boundaries.
They cover wrapper/single-record shapes, PATH duplicate and empty-entry-only
lists, executable defaults and conflicting override rejection, malformed PATH entries and slash-only
direct commands; whitespace and dot-slash literal command forms, PATH alias
short-circuiting, mode/kind alias normalization and malformed metadata on
`exists: no` entries; literal colons in list versus text PATH values, integral
float modes and numeric booleans, intermediate versus final symlink separators,
mixed snapshot shapes rejecting duplicate spellings, direct environment lists and
wide record maps; and text PATH colon runs with root/current-directory entries,
absolute symlink targets clamped at the root, the complete execute-bit matrix,
wrapper/map precedence with malformed siblings, conflicting alias rejection, malformed map values rejected
before an early match, and a wide PATH scan mixing shadowed files and directory
symlinks.

Display normalization now re-resolves the requested spelling independently of
the initial lookup depth. This keeps the caller's spelling for long intermediate
symlink chains that are still within the 40-hop budget, instead of incorrectly
returning the fully-resolved path when the display check alone exhausted the
budget.

The Slice 6 edge suite pins caller-identity isolation: `uid`/`gid` on a
single-entry record remain entry-owner metadata rather than caller identity,
ordinary record-map keys named `uid`/`gid`/`groups` remain file paths, and only
an `entries` wrapper supplies caller `uid`/`gid`/`groups` for effective
permission checks.

The Slice 9 edge suite pins the shared 40-hop symlink budget across directory
symlinks traversed inside a symlink target and the remaining final link chain
(so a target that resolves through 20 directory symlinks into a 20-link final
chain is rejected), including the exact under-budget control, across
`find_in_path`, `which`, and `is_executable`. It also pins that multibyte
hostile metadata produces sanitized error text bounded to a small fixed size.

Run it with:

```bash
rb test tests/sys_which_slice9_edge_test.rbl
```
