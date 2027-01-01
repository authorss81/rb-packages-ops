# sys_syslog_parse

Pure Redblue parser for RFC 5424 and legacy BSD RFC 3164 syslog messages.

## API

- `parse_syslog(input)` detects RFC 5424 or RFC 3164 and returns a structured record.
- `parse_priority(value)` parses `<PRI>`, bare digits, or a priority number.
  Text input accepts optional leading ASCII spaces (trimmed before parsing),
  but rejects trailing whitespace. Message-prefix fallbacks in
  `severity_of`/`facility_of` only parse canonical whitespace-free prefixes.
- `parse_rfc5424(input)` parses a versioned RFC 5424 message.
- `parse_rfc3164(input)` parses a legacy BSD timestamped message.
- `severity_of(value)` and `facility_of(value)` accept a priority number, text, or parsed record.

`input` may be text or a list of byte values. The parser never raises for malformed
messages. Instead the result carries `ok`/`valid`, `errors`, `warnings`, a numeric
`confidence` (0-100), and a `confidence_label` (`high`, `medium`, or `low`).

## Fields

The result includes `priority`/`pri`, `facility`, `severity`, `facility_name`,
`severity_name`, `timestamp`, `timestamp_format`, `hostname`, `tag`, `app_name`,
`procid`/`pid`, `msgid`, `structured_data` (verbatim), `message`, and `raw_message`.
RFC 5424 NILVALUE (`-`) is exposed as `nothing`.

## Safety

Control and invisible characters (NUL, C0/C1 controls, DEL, bidi marks, NBSP, and
similar formatting code points) are detected in parsed fields. Affected field
names are listed in `control_fields`, `has_control` is set, and `safe_message` and
`structured_data_safe` provide escaped display forms. Invalid UTF-8 byte lists are
marked with `invalid_utf8` and `dirty_fields` and fail closed with low confidence
while preserving safe surrounding text. Structured data is bounded
at 65536 UTF-8 bytes; oversized blobs are truncated and marked with
`oversized_structured_data` and `sd_truncated`, and affected inputs receive low
confidence instead of an exception.

## Attribution

Message layout, PRI/facility/severity arithmetic, structured-data grammar,
NILVALUE handling, and BSD timestamp conventions follow RFC 5424, RFC 3164, and
RFC 3339. Behaviour was informed by Go `log/syslog` (BSD-3-Clause) and rsyslog
(Apache-2.0). This is an original pure Redblue implementation with no upstream
source code, FFI, or native shims.
