# cli_arg_parser

Pure Redblue parser for POSIX-style flags, long options, positional arguments
and subcommands. The package builds a declarative specification, parses an
argument list into a record, and renders deterministic help text without host
FFI or external dependencies.

Concept id: `cli.terminal.arg_parser`

## Installation and imports

The package exposes the module `cli_arg_parser`:

```redblue
import cli_arg_parser as parser
```

Redblue resolves the module through the package `rb.toml` and the local
`modules/cli_arg_parser.rb` entry point, which points at the canonical
implementation in `src/cli_arg_parser.rb`.

## Quick start

```redblue
import cli_arg_parser as parser

set spec to parser.new_spec("demo", "Demonstration command")
set spec to parser.add_flag(spec, "-v", "--verbose", "Enable verbose output")
set spec to parser.add_option(spec, "-o", "--output", "Write output here", {default: "out.txt"})
set spec to parser.add_option(spec, "-n", "--count", "Number of runs", {type: "int", default: 1})

set result to parser.parse_args(spec, ["-v", "-o", "report.txt", "input.txt"])
expect result.flags.verbose to be yes
expect result.options.output to be "report.txt"
expect result.options.count to be 1
expect result.positionals to be ["input.txt"]
```

`add_flag`, `add_option`, `add_positional` and `add_command` return an updated
specification. Reassign the result to keep the change.

## Specification builders

### `new_spec(program, description, options)`

Creates a specification record with empty `flags`, `options`, `positionals` and
`commands` lists. The first argument may also be a record containing `name` or
`program` and `description`.

The optional `options` record accepts:

| Key | Meaning |
| :--- | :--- |
| `usage` | Custom usage line used by `format_help`. |
| `epilog` | Text printed after the help sections. |
| `version` | Application version retained on the specification. |
| `allow_unknown` | When `yes`, unknown options are kept as positionals. |
| `flags` | List of flag definitions installed immediately. |
| `options` | List of option definitions installed immediately. |
| `positionals` | List of positional definitions installed immediately. |
| `commands` | List or map of command definitions installed immediately. |

### `add_flag(spec, short, long, description)`

Adds a boolean flag. These forms are accepted:

```redblue
set spec to parser.add_flag(spec, "-v", "--verbose", "Verbose")
set spec to parser.add_flag(spec, "--dry-run", "Do not write files")
set spec to parser.add_flag(spec, {short: "-q", long: "--quiet", description: "Quiet"})
```

The canonical result name is the long option without dashes, with hyphens
converted to underscores. `--dry-run` becomes `result.flags.dry_run`. A flag
without a long name uses its short name. A long flag can be negated with
`--no-name`, which sets the value to `no`. A flag definition may use
`{action: "count"}` to count repeated occurrences.

### `add_option(spec, short, long, description, options)`

Adds an option that consumes a value. The definition record accepts:

| Key | Meaning |
| :--- | :--- |
| `default` | Value used when the option is absent. |
| `required` | When `yes`, parsing fails if the option is absent. |
| `type` | `text`/`string`, `int`/`integer`, `number`/`float`, or `bool`/`boolean`. |
| `multiple` | When `yes`, repeated values are collected into a list. |
| `choices` | List of accepted values. |
| `metavar` | Placeholder shown by `format_help`. |
| `hidden` | When `yes`, the option is omitted from help output. |
| `action` | `append` behaves like `multiple`; other values are ignored. |
| `dest` | Alternate result field name. |

```redblue
set spec to parser.add_option(spec, "-o", "--output", "Output file", {default: "out.txt"})
set spec to parser.add_option(spec, "--mode", "Mode", {choices: ["fast", "slow"]})
set spec to parser.add_option(spec, "--tag", "Tag", {multiple: yes})
```

Options accept both `--name value` and `--name=value`. Short options accept
`-o value`, `-ovalue`, and clustered flags such as `-vqf`.

### `add_positional(spec, name, description, options)`

Adds a named positional argument. Definitions may use `required`, `multiple`
(or `variadic`) and `default`. The raw argument list is always available as
`result.positionals`; named values are also exposed through
`result.positional_values`.

```redblue
set spec to parser.add_positional(spec, "input", "Input file")
set spec to parser.add_positional(spec, {name: "rest", multiple: yes, required: no})
```

### `add_command(spec, name, description, options)`

Adds a subcommand. Command definitions may include `aliases`, `flags`,
`options`, `positionals`, `commands`, and `allow_unknown`. Nested command
definitions are supported for the usual one or two levels of subcommands.

```redblue
set spec to parser.add_command(spec, "build", "Build the project", {
    aliases: ["b"],
    flags: [{short: "-f", long: "--force", description: "Force rebuild"}],
    options: [{long: "--target", description: "Build target", default: "all"}],
    positionals: [{name: "source", required: no}]
})

set result to parser.parse_args(spec, ["build", "-f", "--target", "wasm", "src"])
expect result.command to be "build"
expect result.flags.force to be yes
expect result.options.target to be "wasm"
```

Commands can also be supplied through `new_spec`:

```redblue
set spec to parser.new_spec("tool", "Tool", {
    commands: [
        {name: "run", aliases: ["r"], description: "Run it"},
        {name: "check", description: "Check it"}
    ]
})
```

## Parsing

### `parse_args(spec, argv)`

Parses a list of text arguments and returns a record with:

| Field | Meaning |
| :--- | :--- |
| `program` | Program name from the specification. |
| `command` | Last selected subcommand name, or `nothing`. |
| `subcommand` | Alias of `command`. |
| `command_path` | List of selected command names from outermost to innermost. |
| `flags` | Named tuple of boolean or counted flag values. |
| `options` | Named tuple of option values. |
| `values` | Named tuple combining flags and options. |
| `positionals` | Raw list of positional arguments. |
| `args`, `rest`, `command_args` | Aliases of `positionals`. |
| `positional_values` | Named tuple of declared positional values. |
| `command_spec` | Selected command definition, or `nothing`. |

Parsing supports short-flag clusters, attached short-option values, long
`--name=value` options, `--` to end option parsing, repeated multiple options,
counted flags, type coercion, choices, required values and command-specific
options. Negative numbers such as `-5` are kept as positionals when no matching
option exists.

## Help formatting

### `format_help(spec)`

Returns deterministic help text containing a usage line, description, flags,
options, commands and epilog. Defaults, required markers, custom usage text,
aliases and hidden options are handled.

```redblue
say parser.format_help(spec)
```

## Error behavior

Unknown options, missing option values, values supplied to flags, invalid typed
values, choices outside the accepted list, missing required flags or options,
missing required positionals, malformed specifications and non-list argument
input raise a Redblue runtime error. Tests exercise these paths with
`try` / `catch`.

## Tests

Run the package tests from this directory:

```bash
rb test tests/cli_arg_parser_test.rb
```

The suite covers specification building, flags, long and short options,
clusters, defaults, type coercion, choices, repeated options, required values,
the `--` terminator, negative positionals, unknown-option handling, command and
alias parsing, nested commands, help formatting and failure paths.
