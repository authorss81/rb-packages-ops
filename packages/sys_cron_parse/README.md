# sys_cron_parse

Pure Redblue cron expression parsing, validation, matching, and next-occurrence
calculation. No native clock, timezone database, external process, or FFI is
used.

## API

- `parse_cron(expression)` parses text (or returns an already parsed record).
- `validate_cron(expression)` returns `yes` or `no` and never throws.
- `matches_time(expression, time)` reports whether an instant matches.
- `next_after(expression, time)` returns the first matching epoch second
  strictly after `time`.
- `next_after_components(expression, time)` returns the same instant as a
  calendar record.
- `parse` / `validate` / `matches_cron` are aliases for the primary names.

`time` may be epoch seconds, an ISO 8601 date or date-time, or a record with
`epoch` / `timestamp` or `year`/`month`/`day` (plus optional `hour`, `minute`,
`second`, and `utc_offset` in minutes east of UTC, with `offset_minutes` as an
alias). Records that supply both offset aliases or both epoch aliases must
agree. RFC 3339 lowercase `t` and `z` designators are accepted alongside the
uppercase forms.

## Expression syntax

Five fields use the classic layout:

```text
minute hour day-of-month month day-of-week
```

Six fields add a leading seconds field:

```text
second minute hour day-of-month month day-of-week
```

Each field supports `*`, `?`, lists (`1,15`), ranges (`9-17`), steps
(`*/15`, `5/10`, `8-10/2`), and month/day names (`JAN`, `MON`, `SEPTEMBER`).
Day-of-week accepts both `0` and `7` for Sunday. Macros `@yearly`, `@annually`,
`@monthly`, `@weekly`, `@daily`, `@midnight`, `@hourly`, `@minutely`,
`@secondly`, `@weekdays`, and `@weekends` are expanded.

## Semantics

- A five-field expression implicitly schedules at second `0`.
- Evaluation uses UTC unless a time record supplies `utc_offset` or
  `offset_minutes`, in which case the cron fields are read as local wall time.
  ISO text with an explicit offset is normalised to UTC.
- Following Vixie cron, a day field that starts with `*` (or the `?` wildcard)
  is a starred field. If either day field is starred, both day-of-month and
  day-of-week must match; only when neither is starred does a date match either
  field. Consequently `0 0 */2 * MON` runs on odd-numbered Mondays, not every
  Monday.
- `next_after` is strictly greater than the supplied instant and searches the
  full Gregorian leap cycle, so sparse schedules such as 29 February work.

## Errors and limits

`parse_cron`, `matches_time`, `next_after`, and `next_after_components` raise a
`sys_cron_parse:` runtime error on malformed input. `validate_cron` returns
`no` instead of throwing. Attacker-controlled fragments are escaped in error
messages so control, format, and separator code points are never emitted raw.

Only ASCII space, tab, newline, and carriage return are treated as surrounding
whitespace. Other control bytes and Unicode separator or format code points
(for example vertical tab, form feed, NUL, non-breaking space, em space, and
U+0085) are rejected instead of silently trimmed.

Expressions are limited to 4096 characters, individual fields to 1024
characters, list items to 256 entries, and time text to 256 characters. Numeric
values and steps reject overflow instead of silently truncating. Time records
reject conflicting `epoch` / `timestamp` or `utc_offset` / `offset_minutes`
aliases, impossible calendar dates, fractional seconds, and offsets outside
`-1439..1439` minutes. Parsed records are type checked, so hand-built records
cannot bypass field range, ordering, day-restriction, or metadata validation.
The secondary alias arrays (`seconds`, `minutes`, `hours`, `days_of_month`,
`dom`, `months`, `days_of_week`, and `dow`) are also range checked when present.
Optional `epoch` and `timestamp` metadata on a parsed record is range checked and
must agree when both are present.
When a parsed record carries a `fields` list it must contain five field records,
or six when `has_seconds` is `yes`; each entry must be a record with the expected
field name and a non-empty, strictly increasing `values` list inside that
field's range. Optional flag, text, raw, and field-type metadata on those
entries are type checked as well.

## Example

```redblue
import sys_cron_parse to C

set schedule to C.parse_cron("*/15 9-17 * * MON-FRI")
say schedule.minute
say C.validate_cron("0 0 1 * *")

say C.matches_time("0 0 * * *", "2024-01-01T00:00:00Z")
say C.next_after("0 9 * * 1-5", 1704067200)
```

## Attribution

The field grammar, macro aliases, Sunday `0`/`7` handling, and the Vixie
day-of-month/day-of-week union rule are modelled on the isochron crate
(MIT OR Apache-2.0), cron-parser (MIT OR Apache-2.0), tpt-cron-parse
(MIT OR Apache-2.0), and the crontab(5) manual. The implementation is original
pure Redblue with no upstream source code or FFI.
