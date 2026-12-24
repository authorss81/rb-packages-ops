# data_ini_config

Pure Redblue sectioned INI configuration parsing, ordered lookup, key mutation,
and canonical serialization.

## API

- `parse_ini(source, options)` parses text or a list of lines into a config.
- `get_key(config, section, key, fallback)` reads a key with a fallback.
- `get_root_key(config, key, fallback)` and `get_section_key(config, section, key, fallback)` are explicit helpers that avoid three-argument overload ambiguity.
- `set_key(config, section, key, value)` writes a non-`nothing` value into a
  section (or root with section `""`/`nothing`).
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
- `marker` is always `"data_ini_config/canonical/v1"`.
- `version` is always `"1"`.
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
- A single leading UTF-8 BOM is stripped; LF, CRLF, and lone CR line endings.
- Empty values, quoted values, and unicode in keys, values, and sections. A
  leading UTF-8 BOM is stripped; BOM bytes and other Unicode Cf format/bidi
  controls are rejected in keys, section names, values, and options.
- Section names may contain spaces and dots.
- Trailing comments after a section header.
- Duplicate sections and keys are rejected by default.

Indented continuation lines (configparser style) are not supported. A line
without a delimiter is rejected unless `allow_no_value` is enabled. When
inline comment prefixes are configured, they are also stripped from
no-value keys.

Delimiters must be single characters and comment prefixes must be non-empty
text; NUL bytes and line breaks are rejected in both. Comment prefixes must not
be whitespace-only or have leading or trailing whitespace, because such
prefixes would match ambiguous padding or silently drop text. A full-line
comment prefix must not start with `[`, because such a prefix would shadow every
section header and silently turn sections into comments; those options are
rejected instead of dropping data.

Input is bounded to avoid denial-of-service work: at most 262144 source
characters, 16384 lines, 65536 characters per line, 1024 sections, 2048 root
keys, 2048 keys per section, 8192 total key entries, 2048 characters per key,
1024 characters per section name, and 65536 characters per value. Exceeding a
limit fails closed instead of continuing partial work.

BOM bytes in keys or section names, `nothing` writes through `set_key`,
malformed or partial canonical metadata, invalid option coercions, limit
violations, and syntax errors all fail through Redblue's normal catchable
runtime failure (`try` / `catch`); they never silently fall back or mutate the
input config. Mutation values are validated through the same encoder used by
`stringify`, and structured list/record values are bounded for nesting depth,
item count, and rendered size. Error messages replace unsafe control and format
characters with `?` and are bounded in length.

## Options

`parse_ini(source, options)` accepts an optional record:

| Option | Default | Meaning |
| --- | --- | --- |
| `strict` | `yes` | Reject duplicate keys and duplicate section headers. When `no`, the last value wins and sections merge. |
| `case_sensitive` | `yes` | When `no`, section names and keys are folded to lowercase for lookup and storage. Values keep their case. |
| `delimiters` | `"=:"` | Text of single-character delimiters or a list of one-character delimiters. |
| `comment_prefixes` | `[";", "#"]` | Full-line comment prefixes. `""` disables full-line comments; list entries must be non-empty, non-whitespace, and have no surrounding whitespace. |
| `inline_comment_prefixes` | `[]` | Inline comment prefixes. Disabled by default so `#` and `;` stay in values. When enabled, comments are recognized only outside quotes and after whitespace; prefixes follow the same whitespace restrictions as `comment_prefixes`. |
| `allow_no_value` | `no` | When `yes`, a key without a delimiter is stored with the value `nothing`. |
| `strip_quotes` | `no` | When `yes`, one matching pair of surrounding single or double quotes is removed from values. |

Boolean options (`strict`, `case_sensitive`, `allow_no_value`, `strip_quotes`)
accept `yes`/`no`, finite numbers `1`/`0`, and case-insensitive text `true`,
`false`, `yes`, `no`, `on`, `off`, `1`, `0`, or empty text `""`. Other values
(including explicit `nothing`, other numbers, lists, records, or unknown text)
are rejected rather than coerced by generic truthiness.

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
  `nothing` fallback. The legacy root fallback form `get_key(config, key,
  fallback)` only applies when the fallback is a non-text value.
- Four arguments: explicit `section`, `key`, and `fallback`. Use `""` or
  `nothing` as the section for root keys. Prefer the explicit `get_root_key`
  and `get_section_key` helpers for text fallbacks.

A missing key, a missing section, or a non-record config returns the fallback.
A key that exists with the stored value `nothing` is distinguished from a
missing key by `has_key`. The two-argument `has_key(config, key)` form accepts
the same dotted expression as `get_key`: it checks an exact root key first,
then left-to-right section/key splits.

`sections(config, include_root)` uses the same strict boolean coercion for
`include_root` (default `no`); lists, records, and numeric values other than
`1`/`0` are rejected. Every lookup and serialization helper validates canonical
config invariants at a single boundary before reading: `order` must list every
section exactly once, `sections` keys must match `order`, each section must be a
record, limits and key/section BOM/name rules must hold, options must coerce
cleanly, and case-insensitive configs must not contain keys or sections that
collide after folding.

## Mutation

`set_key(config, section, key, value)` creates the section when needed,
overwrites an existing key in place, and returns a new config without mutating
the original. Use `""` or `nothing` for the root section. `set_key` always
requires a non-`nothing` value; a no-value write through `set_key` is rejected
(catchably) instead of being guessed from arity, because Redblue cannot
distinguish an omitted argument from an explicit `nothing`.

`set_root_key(config, key, value)` is the unambiguous root write and
`set_no_value(config, section, key)` is the unambiguous no-value write, for
either the root (`""` or `nothing`) or a named section. The three-argument root
convenience form of `set_key` is intentionally not supported: use
`set_root_key` for root writes and `set_no_value` for no-value writes.

Values may be text, numbers, booleans, lists, or records. Text must not contain
NUL, newline, or carriage-return characters and must respect the value length
limit. Surrounding whitespace is rejected unless `strip_quotes` is enabled, in
which case the serializer quotes it so the canonical output can round-trip.
Lists and records are emitted as JSON text. A no-value key can be written only
when the config was created with `allow_no_value: yes`; otherwise `set_root_key`
and `set_no_value` reject it, and `set_key` always rejects `nothing`.

Plain records are treated like the equivalent canonical config everywhere:
record-valued fields are sections and scalar fields are root keys. `get_key`,
`has_key`, `sections`, `section_keys`, and `stringify` use that interpretation
directly, and `set_key` converts a plain record before applying the mutation. A
plain record whose `kind` field is `"ini_config"` is not treated as plain data:
it must carry the complete valid canonical shape (`marker`, `version`, `order`,
`root`, and `sections`, plus optional `options`) or it is rejected as
partial/malformed canonical metadata. Use a different `kind` value (or omit it) for ordinary
records whose data happens to include a `kind` field.

## Serialization rules

`stringify(config)` emits root keys first, then sections in `order`, with a
blank line before each section and a trailing newline when the document is not
empty. It uses the first configured delimiter (normally `=`). Keys that would
be parsed as a section header, comment, or delimiter are rejected. Section
names containing brackets or newlines are rejected.

`stringify` also accepts a plain nested record. Record-valued fields become
sections and scalar fields become root keys. Empty section names are rejected.
A manually built canonical config is validated before emission (and before
every lookup or mutation): `order` must list every section exactly once, each
ordered name must map to a record in `sections`, every `sections` entry must be
ordered, limits and key/section BOM and naming rules must hold, and an explicit
`options` field must be a record whose values coerce cleanly. Any record with
`kind = "ini_config"` that is missing canonical fields or has a malformed shape
(for example a scalar `root` or a partial metadata record) is rejected rather
than reinterpreted as plain data. Inconsistent input raises instead of silently
dropping sections.

When `case_sensitive` is `no`, `stringify` folds root keys, section names, and
section keys to lowercase before emitting them, matching how the parser and
the mutation helpers store them. If folding would merge two distinct names
(for example sections `Server` and `server`), serialization raises instead of
emitting a document that cannot be parsed back with the same options.

When `strip_quotes` is enabled, text values that would otherwise lose
surrounding whitespace, tabs, matching outer quote pairs, or inline comment
markers are quoted so that parse -> stringify -> parse restores the exact
stored text. `stringify` verifies each candidate line by re-decoding it and
tries every configured delimiter before failing; an empty value under a
whitespace-only delimiter falls back to a compact form such as `key=`, and if
no configured delimiter can represent the value without loss it raises
instead of emitting a lossy line (for example an empty value that would trim
away to a no-value key). Keys or section names containing byte order marks anywhere are rejected
because the parser strips only a single leading source BOM and enforces
BOM-free keys/section names; BOM bytes inside values are rejected along with
all other Unicode Cf controls. Keys
without values are only emitted when `allow_no_value` is enabled; otherwise
`stringify` rejects them. No-value keys that would be truncated by a configured inline
comment prefix are rejected, so they cannot silently lose text on the next
parse.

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
