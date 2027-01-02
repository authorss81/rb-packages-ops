# data_json_pointer

A dependency-free RFC 6901 JSON Pointer implementation written in pure
Redblue. It parses pointer strings, escapes individual reference tokens, and
resolves pointers against already-decoded Redblue values.

## Installation

Copy the `data_json_pointer` package into a Redblue project and import it:

```redblue
import data_json_pointer as pointer
```

The package source lives in `src/data_json_pointer.rb`; `modules/data_json_pointer.rb`
is the import path used by `rb test` and `rb run`.

## API

### `parse_json_pointer(pointer)`

Parse a JSON Pointer string into a list of decoded reference tokens.

- The empty pointer `""` refers to the whole document and returns `[]`.
- A non-empty pointer must start with `/`.
- `~1` decodes to `/` and `~0` decodes to `~`.
- A dangling `~` or an escape such as `~2` is refused with a runtime error.

```redblue
expect pointer.parse_json_pointer("") to be []
expect pointer.parse_json_pointer("/foo/bar") to be ["foo", "bar"]
expect pointer.parse_json_pointer("/a~1b/c~0d") to be ["a/b", "c~d"]
expect pointer.parse_json_pointer("/") to be [""]
```

### `resolve_json_pointer(document, pointer)`

Resolve a pointer against a decoded document. Records represent JSON objects,
lists represent JSON arrays, and other values are JSON scalars. The empty
pointer returns the document unchanged.

```redblue
set document to {name: "Ada", address: {tags: ["math", "code"]}}

expect pointer.resolve_json_pointer(document, "").name to be "Ada"
expect pointer.resolve_json_pointer(document, "/name") to be "Ada"
expect pointer.resolve_json_pointer(document, "/address/tags/1") to be "code"
```

Array tokens must be canonical non-negative decimal indexes. Leading zeros
such as `01`, non-numeric tokens, the special `-` token, and out-of-range
indexes are refused. Numeric-looking tokens are treated as ordinary keys when
the current value is a record, so `{"01": "value"}` is reached with `/01`.

`pointer` may also be an already-parsed token list:

```redblue
expect pointer.resolve_json_pointer(document, ["address", "tags", "0"]) to be "math"
```

### `escape_pointer_token(token)`

Escape a single reference token for use inside a pointer. `~` becomes `~0` and
`/` becomes `~1`; the order follows RFC 6901 so the result can be parsed back.

```redblue
expect pointer.escape_pointer_token("a/b") to be "a~1b"
expect pointer.escape_pointer_token("m~n") to be "m~0n"

set escaped to pointer.escape_pointer_token("a/b~c")
expect pointer.parse_json_pointer("/" + escaped) to be ["a/b~c"]
```

A non-text token or pointer is refused with a runtime error, which callers can
handle with `try` / `catch`.

## Tests

Run the package test suite from the package directory:

```sh
rb test tests/data_json_pointer_test.rb
```

## License

MIT
