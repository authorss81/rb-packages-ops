# sys_version_compare

Pure Redblue Debian-friendly version ordering for package managers, release
channels, and upgrade checks. The package has no FFI, native shims, external
processes, or placeholders.

Concept id: `sys_sys_version_compare`

## Installation and imports

```redblue
import sys_version_compare to V
```

The module resolves from `src/sys_version_compare.rbl` and exports:

| Function | Result |
| :--- | :--- |
| `compare_versions(first, second)` | `-1`, `0`, or `1` |
| `cmp_equal(first, second)` | `yes` or `no` |
| `cmp_less(first, second)` | `yes` or `no` |
| `cmp_greater(first, second)` | `yes` or `no` |
| `normalize_version(version)` | canonical text |
| `sort_versions(versions)` | new list in ascending order |

## Version grammar and ordering

A version is `[epoch:]upstream[-revision]`.

- **Epoch** is the text before the first `:` when it consists only of digits.
  Missing epoch and epoch `0` are equal. Epochs compare numerically without
  integer conversion, so arbitrarily many digits are exact.
- **Revision** is the text after the last `-`. A missing revision is equal to
  revision `0` (Debian Policy 5.6.12). This intentionally means hyphen
  revisions are Debian revisions, not SemVer pre-release labels.
- **Upstream and revision fragments** are compared left to right. Digit runs
  compare numerically after leading zeros are ignored; the longer run wins.
  This supports numeric segments of any length without overflow or truncation.
- **Tilde** (`~`) sorts before the end of a fragment and before every other
  byte, so `1.0~rc1 < 1.0~rc2 < 1.0`.
- **Letters** compare by ASCII byte value and are case-sensitive, so uppercase
  sorts before lowercase (`1.0-RC < 1.0-rc`).
- **Punctuation and non-ASCII bytes** sort after ASCII letters in raw byte
  order, except tilde. Non-ASCII input is compared as UTF-8 bytes, making the
  result deterministic on every host.
- **Empty input** is treated as version `0`. Surrounding ASCII whitespace is
  ignored. `""`, `"0"`, `"0-0"`, and `"00-00"` therefore compare equal.

`normalize_version` trims surrounding whitespace, removes redundant epoch and
revision zero components, strips leading zeros from every numeric run, and
canonicalizes an ignored trailing zero run at the end of a fragment. Equal
versions always normalize to the same text, and `normalize_version` is
idempotent.

## Examples

```redblue
import sys_version_compare to V

V.compare_versions("1.10", "1.9")
// 1

V.cmp_equal("1.01", "1.1")
// yes

V.cmp_less("2.0~rc1", "2.0")
// yes

V.sort_versions(["1.10", "1.2", "1.0"])
// ["1.0", "1.2", "1.10"]
```

`sort_versions` is stable: versions that compare equal keep their original
relative order. Invalid argument types raise a normal Redblue runtime error.
