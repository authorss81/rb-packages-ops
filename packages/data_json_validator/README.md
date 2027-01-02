# data_json_validator

A small, dependency-free record schema and type constraint validator written
in pure Redblue. It is intended for straightforward validation of record-like
data such as decoded JSON payloads.

## Installation

Copy the `data_json_validator` package into a Redblue project and import it:

```redblue
import data_json_validator as validator
```

The runtime module is available from `modules/data_json_validator.rbl`; the
package source lives in `src/data_json_validator.rbl`.

## API

### `define_rule(name, kind, options)`

Create a validation rule. `name` is the record field to check and `kind`
describes the expected type. `options` is optional and can contain:

| Option | Meaning |
| --- | --- |
| `required` | `yes` (default) or `no` |
| `nullable` / `allow_nothing` | Accept `nothing` when `yes` |
| `min` / `minimum` / `gte` / `low` | Minimum numeric value |
| `max` / `maximum` / `lte` / `high` | Maximum numeric value |
| `min_length` / `min_len` | Minimum measurable length for text/list/record (rejected for non-measurable kinds) |
| `max_length` / `max_len` | Maximum measurable length for text/list/record (rejected for non-measurable kinds) |
| `choices` / `allowed` / `one_of` / `enum` | Allowed value list |
| `pattern` | Regular expression for text values |

Supported kinds include `text` (`string`, `str`), `number` (`float`,
`double`), `integer` (`int`), `boolean` (`bool`), `list` (`array`), `record`
(`object`, `dict`, `map`), `nothing` (`null`, `none`), and `any` (`value`,
`anything`). Unknown or host-internal kind names are rejected fail-closed
during schema validation. A rule with type `nothing` accepts a present `null`
value without requiring `nullable: yes`; other types require `nullable: yes`.

A rule can also be supplied as a record:

```redblue
set rule to validator.define_rule({name: "age", type: "int", min: 0, max: 120})
```

### `validate(data, rules)`

Validate a record against a list of rules (or a single rule). The result is a
record with these fields:

- `valid`: `yes` or `no`
- `errors`: list of `{field, code, message}` records
- `missing`: list of required fields that are not present
- `count` / `error_count`: number of errors

```redblue
set rules to [
    validator.define_rule("name", "text", {min_length: 1}),
    validator.define_rule("age", "int", {min: 0, max: 120}),
    validator.define_rule("email", "text", no)
]

set result to validator.validate({name: "Ada", age: 36}, rules)
expect result.valid to be yes
```

### `missing_fields(data, rules)`

Return the names of required fields that are absent from a record, in rule
order.

```redblue
set missing to validator.missing_fields({name: "Ada"}, rules)
// ["age"]
```

Field names in `missing` are capped and control-escaped. Both `validate` and
`missing_fields` fail closed on malformed schemas, malformed constraints, or
excessive validation work; `missing_fields` returns `["__invalid_schema__"]`
for an invalid schema and `validate` returns a `valid: no` result with a
`schema` or constraint error. The field name `"__invalid_schema__"` is a
reserved diagnostic sentinel and is rejected as a schema field name so a real
missing field can never be mistaken for an invalid-schema result.

Length constraints are accepted only for measurable value kinds (`text`,
`list`, `record`, or `any`/unions containing one of them). Valid length
constraints on explicitly non-measurable kinds (`number`, `integer`,
`boolean`, `nothing`, or unions of only those) are rejected during schema
precheck with a `length` error. For `any` and mixed unions, length is checked
on text, list, and record values; any other type satisfies the type check but
receives an explicit `length` error (`has no measurable length`) instead of
silently skipping the constraint. Text length counts grapheme clusters and
surface (non-`nothing`) values only; a nullable `nothing` value is allowed by
`nullable: yes` without measuring it. If the grapheme-count primitive fails or
returns a non-number, validation fails closed with a `length` error rather
than falling back to code-point length.

### Safety limits and semantics

- Rule lists and schema maps are capped at 256 entries; exported normalizers
  return fail-closed sentinels (`__invalid_rules__` / `__invalid_choices__` /
  invalid-kind rules) instead of truncating oversized inputs.
- Value work accounting is recursive over nested text, lists, and records,
  with depth/node/size caps; non-text choice comparison uses a bounded
  iterative structural comparison rather than unbounded deep equality.
- Records are deep-copied with exact arbitrary-key preservation and
  verification, including empty, hyphenated, numeric-looking, Python-keyword,
  and dunder-style keys.
- UTF-8 decoding is strict: overlong forms, UTF-16 surrogates, out-of-range
  scalars, truncated sequences, and invalid continuations fail closed.
  Unicode canonicalization uses the validated NFD/CCC tables; see
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` for the lack of a core normalization
  primitive.
- Regex execution is guarded by pattern syntax/shape analysis, compile probes,
  and input/pattern size caps. Because the Redblue core regex engine exposes no
  timeout or linear-time matcher, bounded worst-case regex execution remains an
  explicit `[BLOCKED_BY_CORE]` limitation recorded in
  `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.

### `check_range(value, minimum, maximum)`

Return `yes` when `value` is a number inside the inclusive range, otherwise
`no`. The limits can also be supplied as a `[minimum, maximum]` list or a rule
record with `min`/`max` fields.

```redblue
expect validator.check_range(36, 0, 120) to be yes
expect validator.check_range(200, 0, 120) to be no
```

### `format_errors(errors)`

Render a validation result, an error record, or a list of errors as a
newline-separated text block suitable for logs or user output.

```redblue
set result to validator.validate({age: 200}, rules)
say validator.format_errors(result)
```

## Tests

Run the package test suite from the package directory:

```sh
rb test tests/data_json_validator_test.rbl
```

## License

MIT
