# sys_syslog_parse (pkg-sys-252)

Package: `packages/sys_syslog_parse`

## Scope

Pure Redblue parser for RFC 5424 and legacy BSD RFC 3164 syslog messages with
partial-result reporting and explicit confidence. The implemented public surface
is `parse_syslog`, `parse_priority`, `parse_rfc5424`, `parse_rfc3164`,
`severity_of`, and `facility_of`.

## Source

`src/sys_syslog_parse.rbl` is mirrored byte-for-byte to
`modules/sys_syslog_parse.rbl` and the repository-level
`modules/sys_syslog_parse.rbl` for import resolution.

The parser:

- Detects RFC 5424 by the version field after `<PRI>` and falls back to RFC 3164.
- Parses RFC 5424 header fields, NILVALUEs, multiple structured-data elements,
  quoted spaces, and escaped quotes/backslashes/brackets while preserving the
  structured-data blob verbatim.
- Parses RFC 3164 BSD timestamps, ISO-style timestamps, hostnames, tags,
  optional `[pid]`, and the message after the tag colon.
- Accepts text or byte lists, detects control/invisible characters per field,
  and provides escaped safe views without altering the parsed message fields.
- Bounds structured data at 65536 characters and input at 1048576 characters,
  returning low-confidence partial results instead of raising.
- Uses byte-indexed scans with explicit token caps so oversized header and
  structured-data fields remain bounded work.
- Marks invalid UTF-8 byte-list input with `invalid_utf8`, `dirty_fields`, and a
  structured error instead of silently substituting replacement characters.
- Validates RFC 3339 leap seconds only at valid UTC month-end boundaries and
  their offset equivalents; rejects other second-60 values.
- Fails closed when RFC 3164 timestamps lack a following space separator so
  shifted text is never parsed as hostname, tag, or message fields.
- Treats missing, non-numeric, unterminated, or out-of-range priorities as
  structured errors rather than panics.

## Attribution

RFC 5424, RFC 3164, and RFC 3339 define the message grammar and timestamp
conventions. Behaviour was informed by Go `log/syslog` (BSD-3-Clause) and
rsyslog (Apache-2.0). Implementation is original pure Redblue, with no upstream
source code, FFI, or native shims.

## Verification

- `rb format --check packages/sys_syslog_parse/src/sys_syslog_parse.rbl`: clean.
- `rb format --check packages/sys_syslog_parse/tests/sys_syslog_parse_test.rbl`: clean.
- `rb lint packages/sys_syslog_parse/src/sys_syslog_parse.rbl`: exit 0.
- `rb test packages/sys_syslog_parse/tests/sys_syslog_parse_test.rbl`: 10/10 passing.
- `rb test packages/sys_syslog_parse/tests/sys_syslog_parse_hardening_test.rbl`: 6/6 passing.
- `ops-core/verify.sh sys_syslog_parse`: not runnable in this checkout because no
  `ops-core/` directory is present. No compiler or standard-library blocker was
  encountered; this is an environment path issue only.

## Acceptance mapping

- `<34>Oct 11 22:14:15 mymachine su: test` yields facility 4, severity 2,
  hostname `mymachine`, tag `su`, and message `test`.
- RFC 5424 with structured data parses every header field and preserves the
  structured-data blob verbatim.
- Missing or non-numeric priority returns `ok: no` with an explicit error and low
  confidence; no panic.
- NUL and control bytes are parsed safely, listed in `control_fields`, and
  escaped in `safe_message`/`structured_data_safe`.
