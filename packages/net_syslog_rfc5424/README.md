# net_syslog_rfc5424

Pure-Redblue RFC 5424 & RFC 3164 Syslog parser and formatter:
- PRI facility (0..23) and severity (0..7) encoder/decoder
- RFC 5424 ISO 8601 timestamp parser & formatter
- Structured Data (`SD-ELEMENT`) parser & formatter with `\"`, `\\`, `\]` escaping
- Full RFC 5424 and legacy RFC 3164 BSD Syslog parsers, formatters, auto-detection, and 3164-to-5424 upgrader
