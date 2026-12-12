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
line and column coordinates for malformed input. Documents may nest up to 1024
levels of dotted keys, tables, arrays, or inline tables; deeper input is
rejected through the same catchable error path. TOML has no null value, so
`toml_stringify` rejects records or arrays that contain `nothing`.
Floating-point literals that overflow binary64 (for example `1e999`) are
exposed as `"inf"` / `"-inf"`, the same representation used for explicit
`inf` tokens; their original spelling is preserved by `toml_stringify`.
Integer literals whose magnitude exceeds the finite binary64 range are
rejected through the same catchable error path with an `integer is out of
range` diagnostic. Large but finite integers keep their original spelling
through `toml_stringify`.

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
