# data_toml_parse

Pure Redblue TOML 1.0 parsing, dotted-path lookup, table key listing, and
serialization.

## API

- `parse_toml(source)` parses a TOML document into a record.
- `toml_get(table, path, fallback)` reads a dotted path or a path list.
  Integers that binary64 cannot represent exactly (magnitudes above
  9007199254740991) are returned as exact `decimal` values; smaller integers
  are returned as ordinary numbers. This means the default getter is lossless
  for the full signed 64-bit TOML integer range.
- `toml_get_exact(table, path, fallback)` behaves like `toml_get` but returns
  every integer value as an exact `decimal` number, including small values.
- `toml_table_keys(table, path)` lists keys, optionally for a nested table.
- `toml_stringify(table)` renders a record as a TOML document.

## Supported syntax

Tables, array tables, dotted keys, basic and literal strings, multiline
strings, integer bases and underscores, floats, booleans, arrays, inline
tables, comments, and local/offset dates and times (preserved as text).

## Errors and limits

`parse_toml` accepts UTF-8 text and raises a catchable `Runtime failure` with
line and column coordinates for malformed input. Public calls acquire a guarded
busy lock through a module-private capability and restore the module state
snapshot they entered with on success and failure,
so a caught parse error never leaks source text or position state into later
calls; overlapping/reentrant public calls are rejected with a catchable
`concurrent or reentrant TOML API call is not supported` failure before they
can touch the active call's parser state. Documents may nest up to
1024 levels of dotted keys, tables, arrays, or inline tables; deeper input is
rejected through the same catchable error path. Sources are capped at
1,048,576 UTF-8 bytes, keys at 1024 UTF-8 bytes, and bare value tokens at
65,536 UTF-8 bytes (trailing layout whitespace after a bare scalar does not
count toward the token limit). Serde output and string values use the same
UTF-8 byte budgets. Lookup validation and untagging cap total traversed value
nodes at 65,536 so shared-reference DAGs cannot force exponential work. TOML
has no null value, so `toml_stringify` rejects records or arrays that contain
`nothing`.
Floating-point literals that overflow binary64 (for example `1e999`) are
rejected through the same catchable error path with a `float is out of range`
diagnostic; explicit `inf`, `+inf`, `-inf`, and `nan` tokens remain supported.
For compatibility with the original API, `toml_get` represents TOML special
floats as the ordinary text values `"inf"`, `"-inf"`, and `"nan"` (sign/NaN
spelling variants canonicalize to these three forms). This means `inf` and the
quoted string `"inf"` are indistinguishable once extracted via `toml_get`;
callers that must preserve TOML types should keep the parsed document or use
`toml_stringify` round-tripping, which preserves the wrapper and original
spelling. `nan` sign bits are canonicalized to `"nan"`.
Exponent digits may carry insignificant leading zeros as allowed by TOML
(`1e000000000000000000000000000000001` is `10`), while significant exponent
digits remain bounded and range-checked.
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
so int64 edge values above 2^53 round-trip consistently and `toml_get`
promotes them to exact `decimal` results. Path lookups return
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
