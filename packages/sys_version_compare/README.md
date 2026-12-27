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
- **Input limit**: every public function accepts version strings of at most
  4096 UTF-8 bytes. The cap is enforced on the encoded byte length so a string
  of 2048 `é` characters is accepted while 2049 `é` characters are rejected.
- **Malformed epochs and NUL bytes**: this package deliberately diverges from
  `dpkg --compare-versions` on malformed input. Epoch text before the first
  colon that is empty or not all ASCII digits (`":1.0"`, `"a:1.0"`) is not
  rejected and not split; the whole string stays in the upstream fragment for
  deterministic comparison and normalization. NUL (`U+0000`) and other control
  bytes are compared as data rather than C string terminators, ordering after
  ASCII letters via the punctuation byte-to-order mapping. Callers requiring
  strict Debian grammar or NUL rejection should validate before comparing.

`normalize_version` trims surrounding whitespace, removes redundant epoch and
revision zero components, strips leading zeros from every numeric run, and
canonicalizes an ignored trailing zero run at the end of a fragment. The
`-` separator before the revision is preserved whenever the upstream part
already contains a hyphen, so multi-hyphen versions such as `1-2-0` round-trip
unchanged instead of being reparsed with a different boundary. Equal versions
always normalize to the same text, and `normalize_version` is idempotent.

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
relative order. It parses each version once into sort keys, so merging does not
reparse or reallocate the input strings. `normalize_version` scans fragments
by runs instead of building one list entry per byte, keeping normalization
linear in the input length.

All public functions enforce a shared 4096-byte input cap, and
`normalize_version` also rejects canonical output that would exceed 4096
bytes (for example a non-digit-ending or multibyte input at the input cap
whose trailing zero run or epoch separator would grow it). `sort_versions`
also rejects lists longer than 1000 items, aggregate input longer than 65536
bytes, or estimated comparison work above 500000 byte steps so adversarial
long common-prefix lists cannot exhaust CPU. Invalid argument types raise a
catchable `Runtime failure` whose message is prefixed with
`sys_version_compare: TypeError:`; oversized inputs or resource budgets raise
the same failure with `sys_version_compare: LimitError:`. There is no silent
coercion of non-text values.
