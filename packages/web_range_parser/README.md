# web_range_parser

Pure Redblue parsing of HTTP `Range` and `If-Range` headers, modelled on RFC
7233 and the npm `jshttp/range-parser` package (MIT). The package supports
single, multiple, open-ended, and suffix byte ranges, normalizes and clamps
ranges to a resource length, merges overlapping or adjacent ranges, and
separates malformed syntax from unsatisfiable requests with 416 metadata.

No FFI, C shim, native dependency, or external process is used.

Concept id: `web_web_range_parser`

## Import

```redblue
import web_range_parser to R
```

## Range records

A range is a record with `start` and `last` fields. It also exposes `first` as
an alias for `start` and an RFC-style `end` field. Because `end` is a reserved
Redblue word, read or write that field with `collections.field`:

```redblue
set parsed to R.parse_range_header("bytes=0-499", 1000)
set range to parsed.ranges[0]
expect range.start to be 0
expect range.last to be 499
expect collections.field(range, "end") to be 499
```

All returned range lists are sorted by start position. With a resource length,
open-ended and suffix ranges are resolved and every end position is clamped to
`length - 1`.

## `parse_range_header(header, resource_length)`

Parses a `Range` header. `resource_length` is optional; when it is supplied,
ranges are normalized, clamped, and filtered against that length. Parsing
returns a result record that never mixes malformed syntax with an
unsatisfiable but syntactically valid request.

```redblue
set result to R.parse_range_header("bytes=0-499, 500-999", 1000)
expect result.kind to be "ranges"
expect length(result.ranges) to be 2
expect result.merged_count to be 1
expect result.content_length to be 1000
```

Important result fields:

| Field | Meaning |
| --- | --- |
| `ok` | `yes` only when satisfiable ranges were produced |
| `valid` | `yes` for both ranges and unsatisfiable requests, `no` for syntax errors |
| `kind` / `type` | `"ranges"`, `"unsatisfiable"`, `"unsupported"`, or `"malformed"` |
| `ignored` / `ignore` | `yes` for an unsupported range unit, which RFC 7233 says to ignore with status `200` |
| `untrusted_unit` | raw unsupported unit text for diagnostics only; never placed in `reason` or `message` |
| `malformed` | `yes` for syntax failures, including injection and overflow |
| `unsatisfiable` | `yes` when syntax is valid but no requested byte is available |
| `satisfiable` | `yes` for ranges, `no` otherwise |
| `ranges` | normalized, sorted, unmerged ranges |
| `merged` / `merged_ranges` | ranges merged when overlapping or adjacent |
| `content_ranges` | formatted `bytes start-last/total` strings for merged ranges |
| `content_range` | single merged range or `bytes */total` for 416 responses |
| `content_length` | number of bytes selected by the merged ranges |
| `resource_length` / `total` | supplied resource length, or `nothing` |
| `status` / `status_code` | `206` for ranges, `416` for unsatisfiable, `400` for syntax |
| `error` | `"syntax"`, `"unsatisfiable"`, `"unsupported"`, or `nothing` |
| `reason` / `message` | human-readable detail |

Examples:

```redblue
set suffix to R.parse_range_header("bytes=-500", 1000)
expect suffix.ranges[0].start to be 500
expect suffix.ranges[0].last to be 999

set missing to R.parse_range_header("bytes=1000-", 500)
expect missing.kind to be "unsatisfiable"
expect missing.status to be 416
expect missing.content_range to be "bytes */500"

set bad to R.parse_range_header("bytes=abc", 500)
expect bad.kind to be "malformed"
expect bad.error to be "syntax"
expect bad.status to be 400
```

Reversed positions such as `bytes=10-5` and zero-length suffixes are treated
as unsatisfiable, not as syntax errors. Syntax rejections include negative or
signed positions, non-decimal values,
integers above the Redblue safe integer range (`9007199254740991`), empty
specifications, more than 100 ranges, control bytes, NUL,
and CR/LF header injection. The largest safe integer is accepted. A non-empty
unsupported range unit such as `items=0-1` is ignored per RFC 7233: it returns
kind `"unsupported"` with `ignored: yes`, fixed `reason`/`message` text, status
`200`, and the raw unit only in the untrusted diagnostic field `untrusted_unit`.

`parse_range_header_strict` has the same return shape but raises a catchable
error for malformed syntax; unsatisfiable requests still return 416 metadata.

## `normalize_ranges(ranges, resource_length)`

Accepts a parse result, a range record, or a list of range records. Returns a
sorted list of resolved ranges, drops unsatisfiable members, resolves suffix
records, and clamps ends to the resource length. Without a length, open-ended
and suffix specifications are preserved.

```redblue
set normalized to R.normalize_ranges([{start: 990, last: 1200}], 1000)
expect normalized[0].start to be 990
expect normalized[0].last to be 999
```

## `merge_ranges(ranges, resource_length)`

Normalizes its input and merges ranges that overlap or are adjacent. Adjacent
ranges such as `0-499` and `500-999` become a single `0-999` range.

```redblue
set merged to R.merge_ranges([{start: 0, last: 9}, {start: 10, last: 19}])
expect length(merged) to be 1
expect merged[0].last to be 19
```

## `is_satisfiable(value, resource_length)`

Returns `yes` or `no`. `value` may be header text, a result record, a range
record, or a list of ranges.

```redblue
expect R.is_satisfiable("bytes=0-1", 100) to be yes
expect R.is_satisfiable("bytes=1000-", 500) to be no
expect R.is_satisfiable("bytes=abc", 500) to be no
```

## `parse_if_range(value, current_validator, reference_year)`

Parses an `If-Range` validator and optionally compares it with a current
validator. A valid `If-Range` value is either a quoted entity-tag or an
HTTP-date. Strong ETags can match; weak ETags are recognized but never match
for `If-Range`, as required by RFC 7233.

HTTP-date times use `00:00:00`–`23:59:59` (second `60` is rejected).
RFC 850 two-digit years follow RFC 7231's sliding 50-year rule relative to the
optional `reference_year`. When `reference_year` is omitted it is derived from
the current UTC year via `time.now()`, so the window does not drift with a
hardcoded year. With reference year 2026, `69` is `2069`, `76` is `2076`, and
`77` is `1977`. Pass an explicit whole-number `reference_year` between 1 and
9999 to pin deterministic behaviour for other dates; any other explicit value
(for example a float, string, or out-of-range year) raises a catchable package
error.

```redblue
set strong to R.parse_if_range("\"abc\"")
expect strong.kind to be "etag"
expect strong.strong to be yes

set match to R.parse_if_range("\"abc\"", "\"abc\"")
expect match.matches to be yes
expect match.use_range to be yes
expect match.status to be 206

set date to R.parse_if_range("Wed, 21 Oct 2015 07:28:00 GMT")
expect date.kind to be "date"
```

Result fields include `kind` (`"etag"`, `"date"`, `"empty"`, or
`"malformed"`), `valid`, `etag`, `date`, `weak`, `strong`, `matches`,
`use_range`, `error`, and the suggested `status`. `error` is `"syntax"` for
`"malformed"` and `"empty"` values and `nothing` for valid validators, matching
the string-or-`nothing` error schema of `parse_range_header`. When `matches`
is `no`, the caller should ignore `Range` and serve the full representation
with status `200`.

## `format_content_range(...)`

Formats a `Content-Range` value. It accepts numeric `(start, last, total)`,
`(range_record, total)`, or a parse result with exactly one merged range. An
unsatisfiable result formats as `bytes */total`; a missing total formats as
`bytes start-last/*`.

```redblue
expect R.format_content_range(0, 499, 1000) to be "bytes 0-499/1000"
expect R.format_content_range({start: 10, last: 19}, 100) to be "bytes 10-19/100"
expect R.format_content_range(missing) to be "bytes */500"
```

Invalid starts, ends, or totals, a non-list `merged`/`merged_ranges`/`ranges`
field, non-record range entries, and multiple merged ranges raise a catchable
package error. The numeric and record forms take at most three positional
arguments in total (a trailing non-`nothing` fourth argument is rejected).

## Attribution

The byte-range grammar, single/multiple/suffix semantics, and range-merging
behaviour follow RFC 7233 and the npm `jshttp/range-parser` package (MIT).
This package is an original pure Redblue implementation with no copied
upstream source and no FFI.
