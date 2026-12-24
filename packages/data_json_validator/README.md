# data_json_validator

A small, dependency-free record schema and type constraint validator written
in pure Redblue. It is intended for straightforward validation of record-like
data such as decoded JSON payloads.

## Installation

Copy the `data_json_validator` package into a Redblue project and import it:

```redblue
import data_json_validator as validator
```

The runtime module is available from `modules/data_json_validator.rb`; the
package source lives in `src/data_json_validator.rb`.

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
| `min_length` / `min_len` | Minimum text/list/record length |
| `max_length` / `max_len` | Maximum text/list/record length |
| `choices` / `allowed` / `one_of` / `enum` | Allowed value list |
| `pattern` | Regular expression for text values |

Supported kinds include `text` (`string`, `str`), `number`, `integer` (`int`),
`boolean` (`bool`), `list` (`array`), `record` (`object`, `dict`, `map`),
`nothing` (`null`), and `any`. Unknown kinds compare against `type_of(value)`.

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
rb test tests/data_json_validator_test.rb
```

## License

MIT
