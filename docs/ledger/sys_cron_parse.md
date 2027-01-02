# sys_cron_parse — Slice 3 Hardening Ledger

Package: `packages/sys_cron_parse` (pkg-sys-205; Slice 2 history retained below)

Scope: Slice 2 hardening. The existing public API (`parse_cron`,
`validate_cron`, `matches_time`, `next_after`, `next_after_components`, and the
`parse` / `validate` / `matches_cron` aliases) is preserved. All pre-existing
`.rb` and `.rbl` tests remain in place. One stale stress assertion was corrected
to mutate a record's documented restriction alias together with its canonical
flag, so the forged record is coherent and validation succeeds as intended.

## Source changes

`src/sys_cron_parse.rb` (mirrored byte-for-byte to
`modules/sys_cron_parse.rb`):

- Parsed cron records now validate the shape of the optional `fields` list.
  When `fields` is present it must contain exactly five field records for a
  five-field expression and six for a six-field expression, matching
  `has_seconds`. A forged record can no longer claim a second field while
  presenting a five-entry field list, or vice versa.
- Star convenience aliases are now cross-checked. `day_of_month_star` must agree
  with `dom_star` (or with `not dom_restricted` when the canonical star flag is
  absent), and `day_of_week_star` must agree with `dow_star` (or with
  `not dow_restricted` when absent). Forged records can no longer carry a stale
  star alias while presenting coherent canonical flags.
- The existing range, ordering, wildcard, star, restriction, offset, and alias
  checks for canonical and secondary arrays are retained. Alias arrays remain
  independently range checked, so callers that intentionally keep a reduced
  convenience view (for example `minutes`) still validate as before.

No public signatures, return shapes, or documented valid inputs were removed or
renamed.

The prior hardening already in the tree is preserved:

- ASCII-only surrounding whitespace trimming, with control and Unicode
  separator/format code points rejected at token edges.
- Sanitised error fragments that escape control, separator, quote, apostrophe,
  and backslash code points.
- Explicit expression, field, list-item, time-text, numeric, offset, epoch, and
  calendar bounds.
- Vixie star-prefixed day-field intersection and unstarred union semantics,
  Sunday `0`/`7` normalisation, and full Gregorian leap-cycle search.

## Tests

`tests/sys_cron_parse_test.rbl` (new canonical suite, 13 tests):

- nominal five-field and six-field parsing, validation, matching, and
  `next_after` behavior through every public alias;
- macro expansion for every documented alias, including mixed-case and
  surrounding-whitespace forms;
- full/abbreviated month and weekday names, ranges, steps, lists, deduplication,
  and the Sunday `0`/`7` alias;
- question-mark wildcard behavior and Vixie day-field intersection/union rules;
- malformed expressions and every public entry point that must reject them;
- forged parsed records with mistyped aliases or inconsistent `fields` /
  `has_seconds` metadata;
- expression, field, list-item, numeric overflow, and oversized-input limits;
- ISO 8601 valid/invalid forms, leap-year and century rules, and offset bounds;
- malformed time records, conflicting aliases, impossible calendar dates,
  fractional epochs, and out-of-range values;
- epoch and calendar boundary behavior, including the largest supported epoch;
- impossible month/day schedules that validate as syntax but fail the
  occurrence search;
- escaping of control, separator, quote, apostrophe, and backslash fragments in
  parser errors;
- generated expressions, repeated `next_after` progression, and leap-day stress
  sweeps.

`tests/sys_cron_parse_slice2_hardening_test.rbl` (6 tests):

- `validate_cron` never throws for hostile shapes (nulls, booleans, numbers,
  lists, partial records) or whitespace-only input;
- delimiter-only, miscounted, trailing-token, and empty expressions are
  rejected through both `validate_cron` and `parse_cron`;
- parser errors identify the offending field or macro with the
  `sys_cron_parse: ` prefix;
- `next_after` excludes exact matches across day, year, six-field second, and
  leap-day boundaries;
- coherent forged day-restriction records validate while stale canonical
  flags/aliases are rejected;
- maximum positive and negative UTC offsets anchor `next_after` at local
  midnight and agree with `matches_time`.

`tests/sys_cron_parse_slice2_alias_test.rbl` (3 tests):

- canonical `dom_star` / `dow_star` flags and their convenience star aliases
  must agree, so a stale alias is rejected by both `validate_cron` and
  `parse_cron`;
- alias-only forged records derive the effective star state from the day
  restriction flags, and wildcard records with full day arrays still validate;
- the `parse` / `validate` / `matches_cron` aliases agree with the primary
  API, macro parsing remains case-insensitive around ASCII whitespace, and
  five-field expressions keep an implicit second while `@secondly` advances by
  exactly one second.

`tests/sys_cron_parse_slice2_boundary_test.rbl` (7 tests):

- ranges, stepped names, lists, overlaps, wildcard steps, and the Sunday
  `0`/`7` alias normalise and sort exactly;
- wrapped ranges, Sunday-stepped aliases, and three-endpoint names are
  rejected through both `validate_cron` and `parse_cron`;
- six-field second schedules advance across minute boundaries while yearly
  and leap-day searches pick the next correct date;
- the Vixie union day rule selects the next valid month/day, leap centuries
  are skipped, and impossible calendar dates fail only on occurrence search;
- explicit `+HH`, `+HHMM`, and `+HH:MM` offsets convert to UTC before
  matching and searching;
- equal `epoch`/`timestamp` and `utc_offset`/`offset_minutes` aliases are
  accepted while conflicting aliases are rejected;
- secondary alias arrays are range checked while canonical parsed arrays
  remain untouched.

`tests/sys_cron_parse_slice2_extra_edges_test.rbl` (7 tests):

- mixed numeric/named range endpoints (`JAN-3`, `11-DEC`, `MON-5`,
  `1-FRI`, `SUN-3`) normalise, while case-insensitive full and abbreviated
  names deduplicate exactly;
- six-field named schedules keep an explicit zero second and advance strictly
  from an exact Friday match to the next Monday;
- record offsets and explicit ISO zones stay coherent across negative epochs,
  including `next_after_components` local calendar fields and zone override;
- repeated `parse` / `validate` / `matches_cron` / `next_after` calls leave
  the original parsed record untouched;
- malformed mixed ranges (`JAN-`, `-JAN`, `JAN-3-4`, `MON-8`, `7-MON`,
  duplicate commas) are rejected with sanitised field messages;
- date-only lowercase designators, explicit `+HH`/`-HH` offsets, and proleptic
  leap records at negative and extreme years stay consistent;
- a 120-case mixed named schedule walk with offsets verifies that every
  `next_after` result matches and that `next_after_components` agrees with the
  epoch.

`tests/sys_cron_parse_slice6_edge_test.rbl` (6 tests):

- residual stepped ranges, Sunday `0`/`7` aliases, leading-zero values, and
  `?/n` day wildcards normalise exactly;
- `?` outside the day fields, out-of-bounds range endpoints, wrapped weekday
  ranges, and malformed separators stay invalid with sanitised errors;
- 400-digit field values and steps are rejected while arbitrarily long
  leading zeros still normalise without overflow;
- ISO date-only, date-time, leap-second boundary, and extreme positive and
  negative UTC offsets stay coherent across matching, `next_after`, and
  `next_after_components`;
- macro names remain case-insensitive around newline, tab, and carriage-return
  padding while unknown macro aliases stay invalid;
- sparse `*/11` minute schedules, leap-day schedules, Vixie union weekday
  schedules, and month-end `31` chains preserve strict `next_after` progress
  and exact match invariants.

## Slice 3 remediation (edge cases and failure paths)

`tests/sys_cron_parse_slice3_remediation_test.rbl` (8 tests) adds focused
coverage without changing or removing any existing API, source behaviour, or
test:

- ASCII space/tab/newline/CR field separators and leading/trailing padding
  normalise while preserving the trimmed `source` form;
- `wildcard`, star-prefixed, and `?` flags stay distinct for `*`, `*/2`, and
  day-field question wildcards;
- overlapping lists, full month-day lists, `0`/`7` Sunday aliases, and
  mixed-case full/abbreviated name ranges and steps normalise deterministically;
- malformed ranges, steps, lists, unsupported extensions, miscounted fields, and
  every hostile non-text expression shape are rejected through both
  `validate_cron` and `parse_cron`;
- forged `fields` metadata is range checked per field (including rejecting
  day-of-week `7`) while coherent values remain accepted;
- ISO clock, fractional-second, and offset boundaries reject invalid
  hour/minute/second, empty fractions, malformed offsets, and duplicate
  fractions while accepting `HH:MM`, `Z`, and full fractional forms;
- `next_after` excludes exact matches, advances leap-day/yearly schedules, and
  fails impossible month/day combinations on occurrence search;
- consecutive second schedules, sparse `*/29` second steps, and `5/15` minute
  sweeps stay monotonic and match `matches_time`.

## Verification

- `rb test tests/sys_cron_parse_slice3_remediation_test.rbl`: 8/8 passing.
- `rb test tests/sys_cron_parse_test.rbl`: 13/13 passing.
- `rb test tests/sys_cron_parse_slice2_hardening_test.rbl`: 6/6 passing.
- `rb test tests/sys_cron_parse_slice2_alias_test.rbl`: 3/3 passing.
- `rb test tests/sys_cron_parse_slice2_boundary_test.rbl`: 7/7 passing.
- `rb test tests/sys_cron_parse_slice2_extra_edges_test.rbl`: 7/7 passing.
- `rb test tests/sys_cron_parse_slice6_edge_test.rbl`: 6/6 passing.
- `bash ops-core/verify.sh sys_cron_parse target-repo`: exit 0,
  `[PASS] Package 'sys_cron_parse' passed delta verification (22 test file(s)).`
