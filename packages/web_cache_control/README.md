# web_cache_control

Pure Redblue Cache-Control directive parser and serializer. The behaviour is
modelled on the MIT-licensed npm package `cache-control-parser`, with stricter
validation for quoted strings, numeric bounds, duplicates, and header-injection
attempts.

## API

- `parse_cache_control(source)` parses a header into an ordered directive record.
- `serialize_cache_control(cache_control)` emits canonical `Cache-Control` text.
- `has_directive(cache_control, name)` checks a directive case-insensitively.
- `get_directive_value(cache_control, name, fallback)` reads a value.
- `get_max_age(cache_control)` reads a validated `max-age` in seconds.
- `is_cacheable(cache_control)` returns `no` when `no-store` is present.

Every function that accepts a header also accepts an already parsed record.
Directive names are lowercased, flags are stored as `yes`, and numeric
directives (`max-age`, `s-maxage`, `stale-while-revalidate`, `stale-if-error`)
are stored as non-negative integers.

## Quick example

```redblue
import web_cache_control as C

set parsed to C.parse_cache_control("max-age=60, no-cache, private=\"set-cookie\"")
expect keys(parsed) to be ["max-age", "no-cache", "private"]
expect C.get_max_age(parsed) to be 60
expect C.has_directive(parsed, "No-Cache") to be yes
expect C.get_directive_value(parsed, "private") to be "set-cookie"
expect C.is_cacheable(parsed) to be yes
expect C.serialize_cache_control(parsed) to be "max-age=60, no-cache, private=\"set-cookie\""
```

## Rules

- Repeated directives keep their first position and use the last value.
- `max-age` and the other numeric directives reject negatives, fractions,
  quoted numbers, and values above `2147483648`.
- Quoted values support backslash escapes such as `\"` and `\\`.
- Names and values must be valid HTTP tokens unless quoted.
- Empty directives, unterminated quotes, trailing quote text, and CR/LF/NUL or
  other control characters are rejected with a catchable runtime error.
- The query helpers (`has_directive`, `get_directive_value`, `get_max_age`, and
  `is_cacheable`) are total: a malformed header yields `no`, the fallback, or
  `nothing` rather than leaking a parse error.
- `is_cacheable` reports `no` only for `no-store`; `private`, `no-cache`, and
  `max-age=0` still describe a storable response.
