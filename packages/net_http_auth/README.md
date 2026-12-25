# net_http_auth

Pure Redblue HTTP `Authorization` header parsing for `Basic` and `Bearer` credentials.

## Features

- `parse_authorization(header)` - parse `Basic` or `Bearer` Authorization header.
- `decode_basic(encoded)` - strict padded base64 decode of Basic credentials, split on first `:`.
- `encode_basic(user, password)` - encode Basic credentials with validation.
- `parse_bearer(header)` - parse and validate Bearer token (RFC 6750 b64token charset).
- `is_valid_token(token)` - validate Bearer token charset/shape.
- `redact_header(header)` - redact secrets for safe logging.

## Rules / Hardening

- Scheme matching is case-insensitive (`Basic` / `basic` / `BASIC`).
- Exactly one ASCII space separates scheme and credentials (`Basic  ...` rejected).
- Basic decoding requires strict padded base64 (length multiple of 4, no whitespace, valid padding bits).
- Decoded Basic value must contain `:`; split happens on the first `:` only (password may contain `:`).
- Embedded control characters are rejected in headers/credentials/decoded values.
- Bearer tokens reject whitespace and non-b64token characters.
- Error results do not echo credential values.

## Usage

```rbl
import net_http_auth as A

set basic to A.parse_authorization("Basic dXNlcjpwYXNz")
# {ok: yes, scheme: "Basic", user: "user", password: "pass"}

set bearer to A.parse_authorization("Bearer abc.DEF-123")
# {ok: yes, scheme: "Bearer", token: "abc.DEF-123"}

set bad to A.parse_authorization("Basic  dXNlcjpwYXNz")
# {ok: no, error: "invalid_authorization"}

set safe to A.redact_header("Bearer secret-token-1234")
# "Bearer <redacted:1234>"
```

## Notes

Ported design cues from widely used HTTP auth parsing patterns (RFC 7617/6750 behavior; similar validation strictness found in Go/Python/Rust HTTP auth helpers) implemented in pure Redblue.
