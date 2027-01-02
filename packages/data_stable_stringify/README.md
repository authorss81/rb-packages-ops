# data_stable_stringify

Deterministic JSON canonical serialization in pure Redblue. It serializes
JSON-compatible values with object keys sorted by UTF-16 code units at every
level (the RFC 8785 and ECMAScript ordering), preserves array order exactly,
escapes strings the way JavaScript does, and renders finite numbers
consistently. The same value therefore always produces the same text, which
makes the output suitable for reproducible hashing and digital signatures.

The design follows RFC 8785 (JSON Canonicalization Scheme) and the MIT licensed
`json-stable-stringify` package. The implementation is original pure Redblue
and uses no C, Rust, or other host-language shims.

## Installation

Copy the `data_stable_stringify` package into a Redblue project and import it:

```redblue
import data_stable_stringify as stable
```

The canonical package entry point is `src/data_stable_stringify.rbl`. A
byte-identical `src/data_stable_stringify.rb` compatibility mirror is kept for
older Redblue toolchains.

## API

### `stable_stringify(value)`

Serialize `value` as canonical JSON text. Records are emitted with their keys
sorted by UTF-16 code units and recursively; lists keep their input order. Empty
records become `{}` and empty lists become `[]`.

```redblue
set first to {b: 2, a: 1, meta: {z: yes, y: no}}
set second to {meta: {y: no, z: yes}, a: 1, b: 2}

expect stable.stable_stringify(first) to be stable.stable_stringify(second)
expect stable.stable_stringify(first) to be "{\"a\":1,\"b\":2,\"meta\":{\"y\":false,\"z\":true}}"
```

Arrays keep the order they were given in, including objects inside them:

```redblue
expect stable.stable_stringify({items: [3, {b: 1, a: 2}]}) to be "{\"items\":[3,{\"a\":2,\"b\":1}]}"
```

`nothing` becomes `null`, `yes`/`no` become `true`/`false`, and `-0` and `0`
both serialize as `0`. Finite numbers use ECMAScript-style rendering, including
scientific notation for magnitudes at or above `1e21` and below `1e-6`.

Non-finite numbers and values that are not JSON-compatible are refused with a
catchable runtime error. A circular reference, or nesting deeper than the
supported limit, raises a catchable `CycleError` guard instead of recursing or
building unbounded output. The same depth guard applies to `sort_keys`.

### `canonicalize(value)`

Alias for `stable_stringify(value)`. Use this name when the canonical text is
being computed for a signature or a content hash.

```redblue
expect stable.canonicalize({b: 1, a: 2}) to be "{\"a\":2,\"b\":1}"
```

### `sort_keys(value)`

Return a new value with object keys sorted recursively and preserved array
order. JSON scalars are returned unchanged and the input value is never
modified. Values that are not JSON-compatible are refused with a catchable
runtime error, matching `stable_stringify`, and the same depth guard applies.

```redblue
set sorted to stable.sort_keys({b: 2, a: {d: 4, c: 3}})
expect keys(sorted) to be ["a", "b"]
expect keys(sorted.a) to be ["c", "d"]
```

### `escape_json_string(value, quoted)`

Escape `value` as a JavaScript-compatible JSON string literal. The optional
`quoted` argument defaults to `yes`; pass `no` to receive only the escaped
contents without the surrounding double quotes.

```redblue
expect stable.escape_json_string("quote\" and backslash\\") to be "\"quote\\\" and backslash\\\\\""
expect stable.escape_json_string("line\nbreak", no) to be "line\\nbreak"
expect stable.escape_json_string("control\u0001") to be "\"control\\u0001\""
```

Double quotes and backslashes are escaped, newlines and tabs use their short
JSON forms, and every other control character from U+0000 to U+001F uses a
four-digit lowercase `\uXXXX` escape. Unicode text, including astral
characters such as `😀`, is emitted as valid UTF-8.

## Error handling

Failures use Redblue's normal `try`/`catch` mechanism:

```redblue
set caught to no
try
    stable.stable_stringify(time.duration(5))
catch problem
    set caught to yes
end
expect caught to be yes
```

## Tests

Run the package test suite:

```sh
rb test tests/data_stable_stringify_test.rbl
rb test tests/data_stable_stringify_test.rb
rb test tests/data_stable_stringify_slice3_test.rbl
rb test tests/data_stable_stringify_slice3_hardening_test.rbl
rb test tests/data_stable_stringify_slice3_edgecases_test.rbl
```

or through the delta gate:

```sh
ops-core/verify.sh data_stable_stringify
```

## License

MIT. See the upstream attribution in `rb.toml`.
