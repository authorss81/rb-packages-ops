# data_ini_config

Pure Redblue sectioned INI configuration parsing, ordered lookup, key mutation,
and canonical serialization.

## API

- `parse_ini(source, options)` parses text or a list of lines into a config.
- `get_key(config, section, key, fallback)` reads a key with a fallback.
- `set_key(config, section, key, value)` returns an updated config.
- `set_root_key(config, key, value)` writes a root key without overload ambiguity.
- `set_no_value(config, section, key)` writes a key without a value.
- `sections(config, include_root)` lists section names in document order.
- `stringify(config)` renders a config as canonical INI text.

Extra helpers `has_key` and `section_keys` support validation and
introspection.

## Quick example

```redblue
import data_ini_config as I

set config to I.parse_ini("name = demo\n[server]\nhost = localhost\nport = 8080\n")
expect I.get_key(config, "", "name") to be "demo"
expect I.get_key(config, "server", "host") to be "localhost"
expect I.get_key(config, "server.host") to be "localhost"
expect I.sections(config) to be ["server"]
expect I.section_keys(config, "server") to be ["host", "port"]

set config to I.set_key(config, "server", "port", "9090")
expect I.stringify(config) to be "name = demo\n\n[server]\nhost = localhost\nport = 9090\n"
```

## Parsed representation

A config is a record with these fields:

- `kind` is always `"ini_config"`.
- `order` is the list of section names in first-seen order.
- `root` holds keys that appear before the first section.
- `sections` maps each section name to its ordered key record.
- `options` stores the normalized parser options.

Root and section records preserve insertion order, so serialization is stable
across repeated round-trips. `get_key` never depends on record hash order.

## Accepted syntax

- Root keys and `[section]` headers, with keys kept in insertion order.
- `=` and `:` delimiters; only the first delimiter on a line splits key/value.
- Full-line comments beginning with `;` or `#`.
- Blank lines and surrounding key/value whitespace.
- UTF-8 BOM, LF, CRLF, and lone CR line endings.
- Empty values, quoted values, and unicode in keys, values, and sections.
- Section names may contain spaces and dots.
- Trailing comments after a section header.
- Duplicate sections and keys are rejected by default.

Indented continuation lines (configparser style) are not supported. A line
without a delimiter is rejected unless `allow_no_value` is enabled. When
inline comment prefixes are configured, they are also stripped from
no-value keys.

Delimiters must be single characters and comment prefixes must be non-empty
text; NUL bytes and line breaks are rejected in both.

Errors are raised with Redblue's normal runtime failure and can be handled with
`try` / `catch`.

## Options

`parse_ini(source, options)` accepts an optional record:

| Option | Default | Meaning |
| --- | --- | --- |
| `strict` | `yes` | Reject duplicate keys and duplicate section headers. When `no`, the last value wins and sections merge. |
| `case_sensitive` | `yes` | When `no`, section names and keys are folded to lowercase for lookup and storage. Values keep their case. |
| `delimiters` | `"=:"` | Text of single-character delimiters or a list of one-character delimiters. |
| `comment_prefixes` | `[";", "#"]` | Full-line comment prefixes. |
| `inline_comment_prefixes` | `[]` | Inline comment prefixes. Disabled by default so `#` and `;` stay in values. When enabled, comments are recognized only outside quotes and after whitespace. |
| `allow_no_value` | `no` | When `yes`, a key without a delimiter is stored with the value `nothing`. |
| `strip_quotes` | `no` | When `yes`, one matching pair of surrounding single or double quotes is removed from values. |

```redblue
set config to I.parse_ini("color = #ff0000\n", {inline_comment_prefixes: [";"]})
expect I.get_key(config, "", "color") to be "#ff0000"

set folded to I.parse_ini("Name = Demo\n", {case_sensitive: no})
expect I.get_key(folded, "", "NAME") to be "Demo"
```

## Lookup forms

- Two arguments: `get_key(config, key)` looks in the root. A dotted expression
  such as `get_key(config, "server.host")` falls back to section/key splits when
  the exact root key is absent. Splits are tried left to right, so a section
  named `my.section` resolves through `get_key(config, "my.section.key")`.
- Three arguments: `get_key(config, section, key)` reads a section key with a
  `nothing` fallback. `get_key(config, key, fallback)` reads a root key when the
  fallback is a non-text value.
- Four arguments: explicit `section`, `key`, and `fallback`. Use `""` or
  `nothing` as the section for root keys.

A missing key, a missing section, or a non-record config returns the fallback.
A key that exists with the stored value `nothing` is distinguished from a
missing key by `has_key`. The two-argument `has_key(config, key)` form accepts
the same dotted expression as `get_key`: it checks an exact root key first,
then left-to-right section/key splits.

## Mutation

`set_key(config, section, key, value)` creates the section when needed,
overwrites an existing key in place, and returns a new config without mutating
the original. Use `""` or `nothing` for the root section.

`set_root_key(config, key, value)` is the unambiguous root write and
`set_no_value(config, section, key)` is the unambiguous no-value write, for
either the root (`""` or `nothing`) or a named section. A four-argument
`set_key` call with a non-`nothing` value writes the named section and key.

The three-argument form `set_key(config, key, value)` sets a root key. Because
an omitted value and an explicit `nothing` are the same value in Redblue, the
three-argument form and a four-argument no-value write share a shape. A
four-argument `set_key` call whose value is `nothing` is therefore resolved
deterministically: a `""` or `nothing` section is a root no-value write;
otherwise an existing section name or enabled `allow_no_value` selects the
three-argument root form; otherwise the call is rejected rather than falling
back to the root. Use `set_root_key` for a guaranteed root write with
`allow_no_value` off, and `set_no_value` when a no-value write must target a
new section.

Values may be text, numbers, booleans, lists, or records. Text must not contain
NUL, newline, or carriage-return characters. Surrounding whitespace is rejected
unless `strip_quotes` is enabled, in which case the serializer quotes it so the
canonical output can round-trip. Lists and records are emitted as JSON text. A
no-value key can be written only when the config was created with
`allow_no_value: yes`; otherwise `set_key`, `set_root_key`, and `set_no_value`
all reject it.

Plain records are treated like the equivalent canonical config everywhere:
record-valued fields are sections and scalar fields are root keys. `get_key`,
`has_key`, `sections`, `section_keys`, and `stringify` use that interpretation
directly, and `set_key` converts a plain record before applying the mutation.

## Serialization rules

`stringify(config)` emits root keys first, then sections in `order`, with a
blank line before each section and a trailing newline when the document is not
empty. It uses the first configured delimiter (normally `=`). Keys that would
be parsed as a section header, comment, or delimiter are rejected. Section
names containing brackets or newlines are rejected.

`stringify` also accepts a plain nested record. Record-valued fields become
sections and scalar fields become root keys. Empty section names are rejected.
A manually built canonical config is validated before emission: `order` must
list every section exactly once, each ordered name must map to a record in
`sections`, every `sections` entry must be ordered, and an explicit `options`
field must be a record. Inconsistent input raises instead of silently dropping
sections.

When `strip_quotes` is enabled, text values that would otherwise lose
surrounding whitespace, tabs, matching outer quote pairs, or inline comment
markers are quoted so that parse -> stringify -> parse restores the exact
stored text. If a value cannot be encoded without loss, `stringify` raises
instead of emitting a lossy line. Keys without values are only emitted when
`allow_no_value` is enabled; otherwise `stringify` rejects them. No-value keys
that would be truncated by a configured inline comment prefix are rejected, so
they cannot silently lose text on the next parse.

Inline comment stripping only treats a quote as opening a quoted region when
the quote starts the value or follows whitespace and has a matching close.
Apostrophes inside ordinary words are therefore kept as literal text instead
of swallowing the following inline comment.

## Tests

Run from the package directory:

```sh
rb test tests/data_ini_config_test.rb
```

## Attribution

The delimiter, comment, duplicate-addressing, and section semantics are
modelled on Python configparser (PSF-2.0), the Rust ini crate
(MIT/Apache-2.0), and Go gopkg.in/ini.v1 (Apache-2.0). The implementation is
original pure Redblue and uses no FFI or native shim.

## License

MIT
