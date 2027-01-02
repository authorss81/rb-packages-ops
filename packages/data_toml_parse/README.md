# data_toml_parse

Pure Redblue TOML 1.0 parsing, dotted-path lookup, table key listing, and
serialization.

## API

- `parse_toml(source)` parses a TOML document into a record.
- `toml_get(table, path, fallback)` reads a dotted path or a path list.
- `toml_get_exact(table, path, fallback)` behaves like `toml_get` but returns
  integer values as exact `decimal` numbers, so signed 64-bit values beyond
  2^53 round-trip and compare without binary64 precision loss.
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
1,048,576 UTF-8 bytes, keys at 1024 UTF-8 bytes, and bare value tokens at
65,536 UTF-8 bytes. Serde output and string values use the same UTF-8 byte
budgets. TOML has no null value, so `toml_stringify` rejects records or
arrays that contain `nothing`.
Floating-point literals that overflow binary64 (for example `1e999`) are
rejected through the same catchable error path with a `float is out of range`
diagnostic; explicit `inf`, `+inf`, `-inf`, and `nan` tokens remain supported.
Float tokens are capped at 4,096 characters (after sign and underscores) so
adversarial mantissas or exponent digit runs fail fast instead of reaching the
numeric converter; this cap applies to parsed literals and to internal float
wrappers. Integer tokens in every base already fail fast through the signed
64-bit range check before any big-number conversion.
Integers must fit the signed 64-bit TOML range (`-9223372036854775808` to
`9223372036854775807`) in decimal, hexadecimal, octal, and binary forms;
out-of-range literals are rejected through the same catchable error path with
an `integer is out of range` diagnostic. Integer literals above 2^53, where
binary64 cannot represent every digit exactly, keep their exact original
spelling through `toml_stringify`. RFC 3339 leap seconds (`23:59:60`) are
accepted in local times and datetimes.

Escaped control characters in basic strings (`\u0000`, `\u001f`, `\u007f`, or
short escapes such as `\t`) are valid TOML and are accepted; raw unescaped
control characters are rejected. `toml_stringify` re-emits controls as
escapes. Text inputs that are not valid UTF-8 are rejected: `parse_toml`
requires valid UTF-8 text, and the serializer fails safely if a string cannot
be encoded as UTF-8. Based integer literals are converted through exact
`decimal` arithmetic before becoming binary64 values, and wrapper validation
compares against the correctly rounded binary64 value of the exact integer,
so int64 edge values above 2^53 round-trip consistently. Path lookups return
`fallback`/`nothing` for misses, over-long paths are rejected, and traversal
step caps (for example cyclic records or very deep lists) return the fallback
rather than looping; subsequent calls are unaffected.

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
