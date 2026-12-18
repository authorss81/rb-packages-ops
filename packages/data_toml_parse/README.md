# data_toml_parse

Pure Redblue TOML 1.0 parsing, dotted-path lookup, table key listing, and
serialization.

## API

- `parse_toml(source)` parses a TOML document into a record.
- `toml_get(table, path, fallback)` reads a dotted path or a path list.
- `toml_table_keys(table, path)` lists keys, optionally for a nested table.
- `toml_stringify(table)` renders a record as a TOML document.

## Supported syntax

Tables, array tables, dotted keys, basic and literal strings, multiline
strings, integer bases and underscores, floats, booleans, arrays, inline
tables, comments, and local/offset dates and times (preserved as text).

## Errors and limits

`parse_toml` accepts UTF-8 text and raises a catchable `Runtime failure` with
line and column coordinates for malformed input. Parser state is local to a
call and reset on both success and failure, so a caught parse error never
leaks source text or position state into later calls. Documents may nest up to
1024 levels of dotted keys, tables, arrays, or inline tables; deeper input is
rejected through the same catchable error path. Sources are capped at
1,048,576 characters, keys at 1024 characters, and bare value tokens at 65,536
characters. TOML has no null value, so `toml_stringify` rejects records or
arrays that contain `nothing`.
Floating-point literals that overflow binary64 (for example `1e999`) are
exposed as `"inf"` / `"-inf"`, the same representation used for explicit
`inf` tokens; their original spelling is preserved by `toml_stringify`.
Integers must fit the signed 64-bit TOML range (`-9223372036854775808` to
`9223372036854775807`) in decimal, hexadecimal, octal, and binary forms;
out-of-range literals are rejected through the same catchable error path with
an `integer is out of range` diagnostic. Integer literals above 2^53, where
binary64 cannot represent every digit exactly, keep their exact original
spelling through `toml_stringify`. RFC 3339 leap seconds (`23:59:60`) are
accepted in local times and datetimes.

## Example

```redblue
import data_toml_parse as T

set config to T.parse_toml("title = \"demo\"\n[db]\nport = 5432\n")
say T.toml_get(config, "db.port")
say T.toml_table_keys(config, "db")
say T.toml_stringify(config)
```

## Attribution

The TOML 1.0 grammar and value semantics are modelled on tomli (MIT),
Python tomllib (PSF-2.0), toml-rs (MIT/Apache-2.0), and BurntSushi/toml
(MIT). The implementation is original pure Redblue and uses no FFI.
