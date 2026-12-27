# sys_perm_mode

Pure Redblue implementation of Unix file permission masks. The package converts
between octal modes and symbolic `rwx` strings, inspects individual permission
bits, and applies umasks without relying on host FFI or bitwise operators.

Concept id: `sys.posix.perm_mode`

## Installation and imports

The package exposes the module `sys_perm_mode`:

```redblue
import sys_perm_mode

say sys_perm_mode.from_octal("755")
```

Redblue resolves the module through `redblue.manifest` and the local
`modules/sys_perm_mode/0.1.0/sys_perm_mode.rb` entry point, which points at the
canonical implementation in `src/sys_perm_mode.rb`.

## API

### `from_octal(source)`

Parses an octal permission mask and returns the numeric mode.

- `source` must be text.
- Leading and trailing whitespace is ignored.
- The prefixes `0o` and `0O` are optional.
- One to four octal digits are accepted, so `"755"`, `"0755"`, and `"0o755"`
  all return `493`.
- Special bits are supported: `"4755"` returns `2541`, `"2755"` returns
  `1517`, `"1777"` returns `1023`, and `"7777"` returns `4095`.

```redblue
expect sys_perm_mode.from_octal("0755") to be 493
expect sys_perm_mode.from_octal("4755") to be 2541
```

Invalid text, digits outside `0` to `7`, empty input, more than four digits, or
a non-text value raises a runtime error.

### `to_octal(mode)`

Formats a numeric mode as a four-digit octal string, including special bits.

```redblue
expect sys_perm_mode.to_octal(493) to be "0755"
expect sys_perm_mode.to_octal(2541) to be "4755"
expect sys_perm_mode.to_octal(0) to be "0000"
```

`mode` may also be an octal string. Modes must be whole numbers from `0` to
`4095`.

### `to_symbolic(mode)`

Returns the nine-character symbolic permission string. Setuid, setgid, and
sticky bits are rendered in the execute positions using the conventional
`s`, `S`, `t`, and `T` markers.

```redblue
expect sys_perm_mode.to_symbolic(493) to be "rwxr-xr-x"
expect sys_perm_mode.to_symbolic(2541) to be "rwsr-xr-x"
expect sys_perm_mode.to_symbolic(1023) to be "rwxrwxrwt"
```

Modes must be whole numbers from `0` to `4095`.

### `has_bit(mode, bit)`

Answers `yes` or `no` for one permission bit.

`bit` may be a numeric single-bit mask or one of these text names. Names are
case-insensitive and surrounding whitespace is ignored.

| Permission | Numeric mask | Accepted text names |
| :--- | ---: | :--- |
| user read | 256 | `u+r`, `ur`, `u_read`, `user_read`, `owner_read` |
| user write | 128 | `u+w`, `uw`, `u_write`, `user_write`, `owner_write` |
| user execute | 64 | `u+x`, `ux`, `u_execute`, `user_execute`, `owner_execute` |
| group read | 32 | `g+r`, `gr`, `g_read`, `group_read` |
| group write | 16 | `g+w`, `gw`, `g_write`, `group_write` |
| group execute | 8 | `g+x`, `gx`, `g_execute`, `group_execute` |
| other read | 4 | `o+r`, `or`, `o_read`, `other_read` |
| other write | 2 | `o+w`, `ow`, `o_write`, `other_write` |
| other execute | 1 | `o+x`, `ox`, `o_execute`, `other_execute` |
| setuid | 2048 | `setuid`, `suid`, `u+s`, `set_user_id` |
| setgid | 1024 | `setgid`, `sgid`, `g+s`, `set_group_id` |
| sticky | 512 | `sticky`, `sticky_bit`, `o+t`, `t` |

```redblue
expect sys_perm_mode.has_bit(493, "u+r") to be yes
expect sys_perm_mode.has_bit(493, "g+w") to be no
expect sys_perm_mode.has_bit(493, 256) to be yes
expect sys_perm_mode.has_bit(2541, "setuid") to be yes
```

A numeric bit must be a single power of two between `1` and `2048`. Unknown
names, zero, non-power-of-two numbers, and invalid modes raise a runtime error.

### `apply_umask(mode, umask)`

Clears every bit set in `umask` from `mode` and returns the resulting numeric
mode. Both arguments may be numbers or octal strings.

```redblue
expect sys_perm_mode.apply_umask(511, 18) to be 493
expect sys_perm_mode.apply_umask("755", "022") to be 493
expect sys_perm_mode.apply_umask(438, 18) to be 420
```

Both values must represent whole modes from `0` to `4095`.

## Error behavior

Invalid types, non-whole numbers, out-of-range modes, malformed octal text,
unknown bit names, and non-single-bit masks raise a Redblue runtime error.
Tests exercise these cases with `try` / `catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/sys_perm_mode_test.rb
```

The suite covers nominal conversions, special permission bits, octal text
input, umask combinations, and failure paths for every public function.
