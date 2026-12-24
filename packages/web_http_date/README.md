# web_http_date

Pure Redblue RFC 7231 HTTP-date parsing and formatting. The package has no
native dependencies, FFI shims, external processes, or timezone database. The
canonical entry point is `src/web_http_date.rbl`; `src/web_http_date.rb` is
kept as a mirror for existing callers.

`format_http_date` always emits the preferred IMF-fixdate form in GMT, with a
zero-padded day, hour, minute, and second and a four-digit year:

```text
Sun, 06 Nov 1994 08:49:37 GMT
```

`parse_http_date` accepts all three HTTP-date forms defined by RFC 7231:

| Form | Example |
| --- | --- |
| IMF-fixdate | `Sun, 06 Nov 1994 08:49:37 GMT` |
| RFC 850 (obsolete) | `Sunday, 06-Nov-94 08:49:37 GMT` |
| asctime (obsolete) | `Sun Nov  6 08:49:37 1994` |

## API

### `format_http_date(epoch)`

Formats epoch seconds as an IMF-fixdate string in GMT. The result always has a
two-digit day, two-digit time fields, a four-digit year, and the literal `GMT`
designator.

```redblue
say web_http_date.format_http_date(784111777)
// Sun, 06 Nov 1994 08:49:37 GMT

say web_http_date.format_http_date(0)
// Thu, 01 Jan 1970 00:00:00 GMT

say web_http_date.format_http_date(-1)
// Wed, 31 Dec 1969 23:59:59 GMT
```

### `parse_http_date(text)`

Parses any of the three HTTP-date forms and returns epoch seconds. Weekday,
month, and zone tokens are matched case-insensitively. A weekday must agree
with the calendar date. Two-digit RFC 850 years use the conventional 69/68
pivot: `69`-`99` map to `1969`-`1999`, and `00`-`68` map to `2000`-`2068`.

```redblue
say web_http_date.parse_http_date("Sun, 06 Nov 1994 08:49:37 GMT")
// 784111777

say web_http_date.parse_http_date("Sunday, 06-Nov-94 08:49:37 GMT")
// 784111777

say web_http_date.parse_http_date("Sun Nov  6 08:49:37 1994")
// 784111777
```

### `parse_imf_fixdate(text)`

Parses only the IMF-fixdate form. RFC 850 and asctime input is rejected.

### `parse_rfc850(text)`

Parses only the RFC 850 form, including its two-digit year and `DD-Mon-YY`
date field.

### `parse_asctime(text)`

Parses only the asctime form. The day may be a single digit or zero-padded to
two digits, and an optional timezone token is accepted.

## Timezone offsets

The standard forms use `GMT`, and that remains the preferred designator.
Legacy inputs may also carry a numeric offset such as `+0100`, `-05:00`, or
`+01`, or one of the common RFC 822 zone names such as `EST`, `EDT`, `CST`,
`CDT`, `MST`, `MDT`, `PST`, and `PDT`. Numeric and named offsets are converted
to UTC before the epoch value is returned. Formatting always renders `GMT`.

```redblue
say web_http_date.parse_http_date("Sun, 06 Nov 1994 08:49:37 +0100")
// 784108177

say web_http_date.parse_http_date("Sunday, 06-Nov-94 08:49:37 EST")
// 784129777
```

## Error behavior

Malformed input raises a catchable Redblue runtime failure with a
`web_http_date:` message. This includes:

- invalid weekday names and weekdays that disagree with the date
- impossible calendar dates such as `31 Feb`, `30 Feb`, or `29 Feb 1900`
- out-of-range time fields such as `24:00:00`, minute `60`, or second `60`
- unknown or malformed timezone offsets
- trailing garbage, missing fields, and extra fields
- unsupported control or non-ASCII characters and inputs longer than 256
  characters
- inputs with more than 16 whitespace-separated fields or any field longer than
  32 characters
- overlong numeric fields and mixed-format packets such as a comma-less IMF
  date or an RFC 850 date carrying a four-digit year
- non-text input to the parsers and non-number input to the formatter
- epochs outside the supported year range `0000` through `9999`
- offsets that would move a valid local date outside the supported UTC epoch
  range

## Boundaries

- Leap days are accepted for years divisible by 4, except centuries that are
  not divisible by 400. Year `0000` is a leap year.
- Years `0000` and `9999` are supported in both parsing and formatting.
- Negative epoch seconds and the Unix epoch boundary round trip exactly.
- `format_http_date(parse_http_date(text))` is stable for every valid date in
  the supported range.
- Numeric offsets accept `+HH`, `+HHMM`, and `+HH:MM`; hours are limited to
  `00`-`23` and minutes to `00`-`59`. Offsets at the exact `-2359` and `+2359`
  boundaries may cross the UTC day as long as the resulting instant remains in
  the supported `0000`-`9999` range.
- Fractional epoch inputs are floored before formatting; non-finite values are
  rejected. The maximum representable instant is
  `Fri, 31 Dec 9999 23:59:59 GMT` and the minimum is
  `Sat, 01 Jan 0000 00:00:00 GMT`.
- The calendar is proleptic Gregorian across the whole supported range,
  including the century years `0400`, `1600`, `2000`, and `2400`, and the
  non-leap century years `1700`, `1900`, and `2100`.

## Tests

Run from the package directory:

```bash
rb test tests/web_http_date_test.rbl
rb test tests/web_http_date_test.rb
```

The original `.rb` suite is preserved unchanged. The canonical `.rbl` suite and
the Slice 2 edge, edge-matrix, malformed, spec-compliance, stress,
hardening-extra, boundary-hardening, differential, and hardening-final suites
add coverage for whitespace and tabs, all months and weekdays, complete
month-end matrices, leap centuries, year `0000`, offset limits, named zones,
non-ASCII/control/null bytes, overlong inputs, malformed offsets, NaN/inf and
non-number formatter inputs, catchable failure paths, frozen epoch vectors, the
complete RFC 850 two-digit year pivot, offset-shape equivalence, fractional
epoch range checks, independent Python-derived reference vectors, and
deterministic sweeps across the supported range.

Slice 3 extends the suite with:

- `tests/web_http_date_slice3_edge_cases_test.rbl` for proleptic-Gregorian
  year boundaries, complete first/last supported years, real-world HTTP header
  vectors, extreme legacy offsets, and exact UTC range limits.
- `tests/web_http_date_slice3_malformed_test.rbl` for the bounded tokenizer
  limits, every disallowed ASCII control byte, multi-byte Unicode look-alikes,
  overlong numeric fields, ambiguous mixed-format packets, extreme formatter
  values, and failure-recovery loops.
- `tests/web_http_date_slice3_stress_test.rbl` for one thousand sequential
  days in all three forms, an exhaustive negative-minute offset sweep, a full
  400-year Gregorian cycle, and deterministic all-form agreement checks.
- `tests/web_http_date_slice3_pkg226_hardening_test.rbl` for weekday-alias
  agreement, a complete 2024 leap-year sweep across all three forms, strict
  parsers with surrounding and inter-field whitespace, a cross-parser failure
  prefix matrix, and offset arithmetic at the exact year boundaries.

`tests/web_http_date_slice2_hardening_regression_test.rbl` adds 9 more
regression tests for non-text inputs across every exported parser, every
disallowed printable ASCII byte plus DEL, offset-alias equivalence across all
three forms, all seven weekdays, frozen cross-era offset vectors, fractional
flooring on both sides of the Unix epoch, malformed numeric offset shapes, all
mismatched weekdays for a leap day, and a 250-sample deterministic full-range
round trip.

`tests/web_http_date_slice2_calendar_edge_test.rbl` adds proleptic-Gregorian
coverage for the 1582 and 1752 reform gaps, the 1600 through 2400 century
transitions, signed hour-and-minute offset arithmetic, punctuation-heavy
malformed inputs, and post-failure recovery near calendar boundaries.

`tests/web_http_date_slice2_pkg216_hardening_test.rbl` adds 6 focused tests for
proleptic leap-century February 29 acceptance across IMF-fixdate and asctime,
rejection of non-leap centuries in both forms and RFC 850, an exhaustive
malformed numeric-offset matrix, field-specific error reasons, strict asctime
day and year widths, and stable package-prefixed validator/formatter errors.

`tests/web_http_date_slice2_pkg216_extended_edge_test.rbl` adds 7 more tests
covering all 100 RFC 850 two-digit year pivot values, misplaced and repeated
commas at every date field, equivalent UTC instants written with offsets that
cross the previous or next day in all three forms, exact `+/-23:59` offset
clamping at the `0000`/`9999` UTC boundaries, the 256-character cap enforced by
each strict parser, CRLF folding and header-injection rejection, and a
1000-sample deterministic format/parse stress sweep across the full supported
epoch range.

Run every Slice 3 file directly:

```bash
rb test tests/web_http_date_slice3_edge_cases_test.rbl
rb test tests/web_http_date_slice3_malformed_test.rbl
rb test tests/web_http_date_slice3_stress_test.rbl
```

## Attribution

The grammar and behaviour follow RFC 7231 section 7.1.1.1. Parsing and
formatting behaviour is informed by Go's `net/http` and `time` packages
(BSD-3-Clause), Python's `email.utils` module (PSF-2.0), and the Rust
`httpdate` crate (MIT OR Apache-2.0). The era-based civil-date conversion is
the algorithm published by Howard Hinnant. This package is an independent pure
Redblue reimplementation and contains no upstream source code, FFI, or native
shim.

## License

MIT
