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
- `strict_has_directive(cache_control, name)` is the strict/error-propagating
  variant: malformed headers, conflicting duplicates, or invalid query names
  raise a catchable `Runtime failure` instead of being reported as absent.
- `strict_get_directive_value(cache_control, name, fallback)` likewise
  propagates malformed input and only returns `fallback` when a valid header
  genuinely omits the directive (or explicitly disables a record boolean).
- `get_max_age(cache_control)` reads a validated `max-age` in seconds.
- `is_cacheable(cache_control, scope)` reports storability for a cache scope.
  `scope` defaults to `"shared"`; pass `"private"` for a browser/private cache.

Every function that accepts a header also accepts an already parsed record.
Directive names are lowercased, flags are stored as `yes`, and numeric
directives (`max-age`, `s-maxage`, `stale-while-revalidate`, `stale-if-error`,
`min-fresh`, `max-stale`) are stored as non-negative integers; bare `max-stale`
is stored as a flag.

## Quick example

```redblue
import web_cache_control as C

set parsed to C.parse_cache_control("max-age=60, no-cache, private=\"set-cookie\"")
expect keys(parsed) to be ["max-age", "no-cache", "private"]
expect C.get_max_age(parsed) to be 60
expect C.has_directive(parsed, "No-Cache") to be yes
expect C.get_directive_value(parsed, "private") to be "set-cookie"
expect C.is_cacheable(parsed) to be no
expect C.is_cacheable(parsed, "private") to be yes
expect C.serialize_cache_control(parsed) to be "max-age=60, no-cache, private=\"set-cookie\""
```

## Rules

- Repeated directives keep their first position; identical repeated values are
  deduplicated, while conflicting repeated values are rejected.
- `max-age` and the other numeric directives (including request directives
  `min-fresh` and `max-stale`) reject negatives, fractions, quoted numbers,
  arbitrary text, and values above `2147483648`. Only `max-stale` may be bare.
- Quoted values support backslash escapes such as `\"` and `\\`.
- Names and values must be valid HTTP tokens unless quoted.
- Empty directives, unterminated quotes, trailing quote text, and CR/LF/NUL or
  other control characters are rejected with a catchable runtime error.
- The total query helpers (`has_directive`, `get_directive_value`,
  `get_max_age`, and `is_cacheable`) are fail-closed for malformed headers: a
  malformed header yields `no`, the fallback, or `nothing` rather than leaking
  a parse error. They cannot distinguish malformed from absent, so policy
  enforcement should use `strict_has_directive` / `strict_get_directive_value`,
  which raise with the `web_cache_control:` prefix on invalid input.
- Boolean semantics: in parsed/record form, a `yes/no` value of `no` disables
  and omits that directive. In raw header text, a token such as `no-store=no`
  or `private=no` is an ordinary string value, not boolean false; security
  directives therefore remain present and fail closed.
- Malformed UTF-8 input (invalid continuation bytes, overlong encodings,
  UTF-16 surrogates, and values above `U+10FFFF`) is rejected explicitly by the
  control scanner in parse and serialization paths.
- `is_cacheable` fails closed: unknown scopes return `no`, and `private`
  responses are reported uncacheable for the default `"shared"` scope. Pass
  `"private"` to allow them in a private cache. `no-cache` and `max-age=0`
  still describe a storable response; `no-store` always returns `no`.
- Numeric delta-seconds values must be finite non-negative whole numbers within
  `2147483648`; serialization always emits canonical decimal integer text.
- All Unicode `Cf` format controls (including astral-plane ranges) are rejected.
