# media_srt_parse

Pure Redblue SubRip (SRT) subtitle parsing, serialization, timing shifts, and
cue merging. The package runs entirely on the Redblue VM with no FFI, native
shim, or external process.

Concept id: `media_media_srt_parse`

## Install and import

The package exposes the module `media_srt_parse` from
`src/media_srt_parse.rbl`. The original `src/media_srt_parse.rb` is preserved
for compatibility.

```redblue
import media_srt_parse to S
```

## Cue records

`parse_srt` returns a list of cue records. Every cue exposes the same time in
several convenient forms:

| Field | Type | Meaning |
| --- | --- | --- |
| `index` | number | Original sequence number, or the one-based position when omitted |
| `start` | number | Start time in milliseconds |
| `start_ms` | number | Start time in milliseconds |
| `end_ms` | number | End time in milliseconds |
| `start_time` | text | Normalized `HH:MM:SS,mmm` start timestamp |
| `end_time` | text | Normalized `HH:MM:SS,mmm` end timestamp |
| `duration_ms` | number | `end_ms - start_ms` |
| `text` | text | Cue text with lines joined by `\n` |
| `lines` | list | Cue text split into individual lines |
| `settings` | text | Trailing SRT cue settings, or an empty string |

Input functions accept records that use `start_ms`/`end_ms`, `start`/`end`, or
`start_time`/`end_time`. The literal key `end` is a Redblue reserved word, so
prefer `end_ms` when constructing cues directly.

## API

### `parse_srt(source)`

Parses a complete SubRip document into a list of cue records.

```redblue
set source to "1\n00:00:01,000 --> 00:00:04,000\nHello\n\n2\n00:00:05,500 --> 00:00:07,250\nSecond line\n"
set cues to S.parse_srt(source)
expect length(cues) to be 2
expect cues[0].start_ms to be 1000
expect cues[0].end_ms to be 4000
expect cues[0].text to be "Hello"
expect cues[1].lines to be ["Second line"]
```

The parser accepts:

- an optional UTF-8 BOM;
- LF, CRLF, CR, NEL, line separator, paragraph separator, vertical tab, or
  form feed line endings;
- an optional sequence number for each cue;
- comma or dot fractional separators;
- one, two, or three fractional digits, scaled to milliseconds;
- hours with more than two digits;
- trailing cue settings such as `X1:100 X2:200 Y1:1 Y2:2`;
- empty cue text and repeated blank separator lines.

Malformed timing lines, missing timing lines, invalid timestamps, and cues that
end before they start raise a Redblue runtime error.

### `format_srt(cues, options)`

Serializes cue records back to SubRip text. Cue indices are renumbered from one
in output order. `options` is optional and must be a record when supplied. It
supports `line_ending`, which defaults to `"\n"` and may be set to exactly
`"\n"` or `"\r\n"`; any other value is rejected. Cue text must not contain
blank (or whitespace-only) lines, because a blank line would serialize as a cue
separator and enable SRT injection. It must also not contain a numeric line
immediately followed by a valid timing line, because the parser accepts cues
without a blank separator and that sequence would be read back as an extra cue.
`shift_timing` and `merge_cues` enforce the same text-safety rule, including
when merging two individually safe cues would create an unsafe combined text.

```redblue
set cues to [{start_ms: 0, end_ms: 1500, text: "Hi"}]
expect S.format_srt(cues) to be "1\n00:00:00,000 --> 00:00:01,500\nHi\n"
expect S.format_srt(cues, {line_ending: "\r\n"}) to be "1\r\n00:00:00,000 --> 00:00:01,500\r\nHi\r\n"
```

Parsing and formatting a canonical document is a stable round trip:

```redblue
set source to "1\n00:00:01,000 --> 00:00:04,000\nHello\n\n2\n00:00:05,500 --> 00:00:07,250\nSecond\n"
expect S.format_srt(S.parse_srt(source)) to be source
```

### `shift_timing(cues, offset)`

Returns a new cue list with every start and end time moved by `offset`.

`offset` may be:

- a number of milliseconds, positive or negative;
- a timestamp text such as `"00:00:02,000"`;
- a record such as `{milliseconds: 250}` or `{seconds: 2}`.

Negative resulting times are clamped at zero, and an end time is never left
before its start time.

```redblue
set cues to S.parse_srt("1\n00:00:01,000 --> 00:00:04,000\nA\n")
set shifted to S.shift_timing(cues, 1500)
expect shifted[0].start_ms to be 2500
expect shifted[0].end_ms to be 5500
expect shifted[0].start_time to be "00:00:02,500"
```

### `merge_cues(cues, gap)`

Sorts cues by start time and merges cues that overlap or are separated by at
most `gap` milliseconds. `gap` is optional and defaults to `0`, so overlapping
and touching cues are merged while a real gap is kept. Text lines from merged
cues are joined with `\n`; identical adjacent text is not duplicated. The
result is renumbered from one.

```redblue
set cues to [{start_ms: 0, end_ms: 2000, text: "A"}, {start_ms: 1000, end_ms: 3000, text: "B"}]
set merged to S.merge_cues(cues)
expect length(merged) to be 1
expect merged[0].start_ms to be 0
expect merged[0].end_ms to be 3000
expect merged[0].text to be "A\nB"
```

`merge_cues` also accepts a list of tracks, where each track is itself a cue
list. The tracks are flattened before sorting and merging.

```redblue
set merged to S.merge_cues([first_track, second_track], 500)
```

### `parse_timestamp(text)` and `format_timestamp(milliseconds)`

Small helpers for converting between SRT timestamps and integer milliseconds.
`parse_timestamp` accepts `HH:MM:SS,mmm` and the dot-fraction variant. Hours
may use any number of digits, while minutes and seconds may use one or two
digits and must stay below 60. The fractional field accepts one to three
digits, scaled to milliseconds. `format_timestamp` zero pads hours, minutes,
seconds, and milliseconds and supports hours above 99.

Both helpers operate within the IEEE-754 safe integer range supported by
Redblue: `0` to `9007199254740991` milliseconds. Parsed or formatted values
above that maximum, and non-finite values passed to `format_timestamp`, raise a
runtime error instead of silently losing precision. The largest canonical
timestamp is `"2501999792:59:00,991"`.

```redblue
expect S.parse_timestamp("01:02:03,004") to be 3723004
expect S.format_timestamp(3723004) to be "01:02:03,004"
expect S.format_timestamp(360000000) to be "100:00:00,000"
```

## Error behavior

Non-text subtitle sources, non-list cue collections, malformed cue records,
missing or non-numeric times, negative or out-of-range timestamps, blank lines
in cue text, invalid offsets, negative merge gaps, malformed nested tracks, and
invalid option types raise a Redblue runtime error. `format_srt` requires
`options` to be a record when supplied and only accepts `"\n"` or `"\r\n"` for
`line_ending`. Cue text must not contain blank lines or a numeric line followed
by a timing line, and cue settings must not contain line breaks or `-->`, so
neither can inject extra cues during serialization. A present `text` field must
be text or a list of text lines even when a separate `lines` field is also
supplied; malformed primary fields are not silently ignored. Negative
fractional cue times are rejected rather than rounded up to zero. Tests
exercise these paths with `try` / `catch`.

## Attribution

The parsing and serialization semantics follow the widely used SubRip handling
in the npm `srt` package (MIT) and go-astisub (MIT,
https://github.com/asticode/go-astisub). This package is an original pure
Redblue implementation and contains no copied upstream source code.

## Tests

Run the package tests from this directory:

```bash
rb test tests/media_srt_parse_test.rbl
rb test tests/media_srt_parse_test.rb
rb test tests/media_srt_parse_slice2_hardening_test.rbl
rb test tests/media_srt_parse_slice2_edge_test.rbl
rb test tests/media_srt_parse_slice2_edge_followup_test.rbl
rb test tests/media_srt_parse_slice3_malformed_test.rbl
rb test tests/media_srt_parse_slice3_spec_test.rbl
rb test tests/media_srt_parse_slice3_stress_test.rbl
```

The Slice 2 and Slice 3 suites add malformed-input matrices for every public
entry point, specification-width and round-trip checks for timestamps, alias
and option precedence coverage, separator-free cue sequences, Unicode and
line-ending normalization probes (including vertical tab and form feed),
control-separator injection rejection, and deterministic 2,500-cue, 2,000-cue,
nested-track, separator-free 400-cue, control-separator 250-cue, and generated
timestamp stress cases.
