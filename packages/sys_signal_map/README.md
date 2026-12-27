# sys_signal_map

Pure Redblue registry for POSIX/Linux signal numbers, symbolic names, and process exit codes.

## Install

```toml
[dependencies]
sys_signal_map = "0.1.0"
```

## API

### `all_signals()`

Returns the complete signal catalog, ordered by number. Each entry is a record with:

| Field | Meaning |
| --- | --- |
| `name` | Canonical symbolic name, such as `SIGTERM` |
| `number` | Signal number |
| `description` | Human-readable meaning |
| `default_action` | `terminate`, `ignore`, `stop`, or `continue` |
| `fatal` | `yes` when the default action terminates the process |
| `core_dump` | `yes` when the default action also dumps core |
| `aliases` | Alternative symbolic names, such as `SIGIOT` for `SIGABRT` |

### `by_number(number)`

Returns the signal record for a number, or `nothing` when the number is not a known signal or is not a number.

### `by_name(name)`

Returns the signal record for a name. Matching is case-insensitive, ignores surrounding whitespace, accepts names with or without the `SIG` prefix, and recognizes aliases. Unknown or non-text names return `nothing`.

### `exit_reason(code)`

Returns a readable description of a process exit status:

- `0`, `1`, `2`, and `64`-`78` map to conventional shell/sysexits reasons.
- `126` and `127` map to executable/command lookup failures.
- `128 + n` maps to termination by signal `n`.
- Negative `-n` maps to termination by signal `n`.
- Other numeric statuses report the raw status.

### `is_fatal(value)`

Answers `yes` or `no` for a signal record, signal name, signal number, or a shell status of the form `128 + n`. Signals whose default action stops, continues, or ignores the process are not fatal.

## Example

```redblue
import sys_signal_map

set term to sys_signal_map.by_name("sigterm")
say term.name
say term.number
say sys_signal_map.is_fatal(term)
say sys_signal_map.exit_reason(143)
say sys_signal_map.by_number(9).description
```

Output:

```text
SIGTERM
15
yes
terminated by signal SIGTERM (15): Terminated
Killed
```

Signal numbers follow the Linux/POSIX numbering used by the reference taxonomy. Portable POSIX signals `1`-`31` are covered, including common Linux aliases.
