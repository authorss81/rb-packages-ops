# data_text_diff

Pure Redblue character- and line-level text diffs, patch sets, and
conflict-checked patch application. The package computes a shortest
insert/delete edit script with deterministic tie-breaking, groups adjacent
edits into replace hunks, and verifies every hunk offset and context before
returning output. There is no FFI, C shim, or host dependency.

Concept id: `data_data_text_diff`

The edit-script algorithm is an original implementation of Myers' O((N+M)D)
shortest edit script. Semantic hunk merging follows the conventions of
[google/diff-match-patch](https://github.com/google/diff-match-patch)
(Apache-2.0).

## Import

```redblue
import data_text_diff to D
```

## Patch shape

`diff_text` and `diff_lines` return a list of hunk records. Equal spans are not
emitted, so an empty diff is `[]`. Each hunk has:

- `kind` / `op`: `"insert"`, `"delete"`, or `"replace"`
- `mode`: `"text"` or `"lines"`
- `start`, `end`: source code-point offsets
- `source_start`, `source_end`: aliases for `start`, `end`
- `target_start`, `target_end`: target code-point offsets
- `old`, `source`: source text covered by the hunk
- `new`, `target`: replacement text
- `context_before`, `context_after`: checked surrounding text
- line-mode hunks also include `line_start`, `line_end`, `old_line_count`,
  `new_line_start`, and `new_line_count`

A patch is either that hunk list or a record containing one of `hunks`, `ops`,
`patches`, `edits`, or `changes`.

## API

### `diff_text(first, second)`

Returns a character-level patch set. `diff_text("abc", "axc")` returns exactly
one replace hunk with `old == "b"` and `new == "x"`.

```redblue
set patch to D.diff_text("abc", "axc")
expect length(patch) to be 1
expect patch[0].kind to be "replace"
expect patch[0].old to be "b"
expect patch[0].new to be "x"
expect D.apply_patch("abc", patch) to be "axc"
```

### `diff_lines(first, second)`

Returns a line-level patch set. Line units retain their trailing newline, so
mixed final-newline inputs round-trip exactly.

```redblue
set patch to D.diff_lines("one\ntwo\n", "one\nTWO\nthree\n")
expect D.apply_patch("one\ntwo\n", patch) to be "one\nTWO\nthree\n"
```

### `make_patch(source, target)`

Builds a line-level patch set suitable for storage. It is equivalent to
`diff_lines(source, target)`.

### `apply_patch(source, patch)` / `patch_apply(source, patch)`

Applies a patch set and returns the reconstructed text, or raises a catchable
`data_text_diff: patch conflict: ...` error. A hunk is rejected when its range
is outside the source, its old text does not match, its context does not match,
or hunks overlap or are out of order. No partial output is returned. An empty
patch is the identity.

```redblue
set patch to D.make_patch("alpha\nbeta\n", "alpha\nBETA\ndelta\n")
expect D.patch_apply("alpha\nbeta\n", patch) to be "alpha\nBETA\ndelta\n"
expect D.apply_patch("unchanged", []) to be "unchanged"
```

### `diff_cleanup_semantic(patch)`

Merges adjacent edit hunks separated by a short equal run: up to four code
points in text mode and one line in line mode. Merged hunks remain valid and
round-trip through `apply_patch`.

```redblue
set raw to D.diff_text("a1b1c", "a2b2c")
set clean to D.diff_cleanup_semantic(raw)
expect length(clean) to be 1
expect D.apply_patch("a1b1c", clean) to be "a2b2c"
```

## Bounds

Inputs are limited to 1,000,000 code points each. The Myers trace is bounded at
400,000 stored cells; if an adversarial middle section exceeds that bound the
diff falls back to one valid whole-middle replace hunk instead of growing
without limit. The fallback still guarantees that applying the diff to the
source yields the target.
