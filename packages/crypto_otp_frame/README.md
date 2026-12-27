# crypto_otp_frame

Pure Redblue HOTP (RFC 4226) and TOTP (RFC 6238) helpers for time-step
calculation, code formatting, counter-window verification, and `otpauth://`
URI construction and parsing.

The package includes original pure Redblue implementations of SHA-1,
HMAC-SHA1, HMAC-SHA256, HMAC-SHA512, and RFC 4648 base32. It has no FFI shims
and uses only Redblue standard-library hash functions for SHA-256 and SHA-512.

## Install and import

```redblue
import crypto_otp_frame to OTP
```

## API

### `counter_steps(timestamp, period, t0)`

Return the integral TOTP counter for a Unix timestamp:

```redblue
expect OTP.counter_steps(0, 30, 0) to be 0
expect OTP.counter_steps(59, 30, 0) to be 1
expect OTP.counter_steps(60, 30, 0) to be 2
expect OTP.counter_steps(90, 30, 10) to be 2
```

`period` defaults to `30` and `t0` defaults to `0` when omitted. The first
argument may also be a record containing `timestamp` (or `time`/`unix`) plus
optional `period`, `t0`, or `start`:

```redblue
expect OTP.counter_steps({timestamp: 119, period: 30}) to be 3
```

The period must be a whole number from 1 to 604800. Fractional timestamps are
floored, matching the RFC 6238 time-step definition. Counters (including the
computed TOTP counter) and numeric code values must fit the Redblue safe-integer
range (`0` through `9007199254740991` inclusive); larger values are rejected
instead of being silently truncated.

### `format_code(code, digits)`

Format a numeric OTP value as a zero-padded decimal string. `digits` defaults
to 6 and must be between 1 and 10.

```redblue
expect OTP.format_code(5, 6) to be "000005"
expect OTP.format_code(287082, 6) to be "287082"
expect OTP.format_code("42", 6) to be "000042"
expect OTP.format_code("123 456", 6) to be "123456"
```

A list of bytes is treated as a raw HMAC digest and passed through RFC 4226
dynamic truncation before formatting:

```redblue
set digest to OTP.hmac_sha1("secret", "counter")
expect OTP.format_code(digest, 6) to be OTP.format_code(OTP.dynamic_truncate(digest, 6), 6)
```

Non-numeric text, fractional or negative numbers, empty codes, and unsupported
digit counts are rejected with a catchable runtime failure. Values longer than
`digits` are preserved without truncation; verification requires an exact-length
code instead of formatting supplied input. Text codes are capped at 256
characters (including ignored separators) and rejected before normalization so
untrusted oversized input cannot cause unbounded work.

### `hotp(secret, counter, digits, algorithm)`

Generate an HOTP value directly. `digits` defaults to `6` and `algorithm`
defaults to `"SHA1"`; `"SHA256"` and `"SHA512"` are also supported.

```redblue
set secret to bytes.from_text("12345678901234567890")
expect OTP.hotp(secret, 0) to be "755224"
expect OTP.hotp(secret, 1) to be "287082"
```

Text secrets support explicit `raw:`, `base32:`, and `hex:` prefixes.
`raw:` treats the remainder as raw UTF-8 bytes, `base32:` decodes RFC 4648
base32 (the format used by otpauth URIs), and `hex:` decodes hexadecimal
digits. Hex payloads must contain an even number of hexadecimal digits; empty,
odd-length, separated, or non-hex payloads are rejected. Without a prefix,
plain text that clearly looks like corrupted base32 (base32 letters plus
digits, padding, or ASCII punctuation) is rejected and must use `raw:`; other
non-base32 text is treated as raw UTF-8. Text made only of base32 alphabet
characters and separators is decoded as base32 only when it contains a base32
signal (`2`-`7` or `=`). Ambiguous all-alphabetic text such as `"password"`,
`"hello"`, or `"IY"` is rejected and must use `base32:` or `raw:`. Because
`hex:` is still auto-decoded, raw text beginning with `hex:` must be prefixed
with `raw:`. Secrets are capped at 4096 UTF-8 bytes.

Algorithm options are strict: `algorithm` and its `algo` alias must agree if
both are present, explicit `nothing` values are rejected, and a record option
that conflicts with a positional algorithm argument raises a catchable error
instead of silently downgrading to SHA-1. Algorithm names are capped at 64
UTF-8 bytes. When the options record supplies `digits` but omits
`algorithm`/`algo`, a separately supplied algorithm argument is still honored.

### `totp(secret, timestamp, period, digits, t0, algorithm)`

Convert a timestamp to a counter and generate a TOTP value. `period` defaults
to `30`, `digits` to `6`, `t0` to `0`, and the algorithm to `"SHA1"`.

```redblue
set secret to bytes.from_text("12345678901234567890")
expect OTP.totp(secret, 59, 30, 8) to be "94287082"
expect OTP.totp(secret, 1111111109, 30, 8) to be "07081804"
```

The third argument may be an options record. Both `algorithm` and its `algo`
alias are honored in record options, so the algorithm cannot silently fall back
to SHA-1:

```redblue
expect OTP.totp(secret, {timestamp: 59, period: 30, digits: 8}) to be "94287082"
expect OTP.totp(secret, {timestamp: 59, period: 30, digits: 8, algo: "SHA256"}) to be "46119246"
```

### `verify_window(secret, code, counter, window, digits, algorithm)`

Verify a single code against the HOTP counters from `counter - window`
through `counter + window`, inclusive. Comparison uses a fixed-width scan over
the normalized digit strings without early exit, so timing does not reveal code
contents or a matching offset within the window. `window` defaults to `1`, must
be between `0` and `100`, `digits` defaults to `6`, and the algorithm to
`"SHA1"`. Supplied codes must contain exactly `digits` decimal digits; shorter
values such as a missing leading zero and longer values are rejected rather than
zero-padded, while spaces, hyphens, tabs, and line breaks are ignored. Supplied
code text is capped at 256 characters and UTF-8 bytes and rejected before
normalization, and numerically compared counters must be in the safe-integer
range. The secret and its HMAC key schedule are resolved once per window scan
instead of being reparsed for every offset. The `code` argument must be a single
text or numeric code: list codes and record containers such as
`{secret: ...}`, `{codes: ...}`, or `{expected: ...}` are rejected. Use
`verify_window_codes` for batch verification; this removes any ambiguity over
which positional value is the secret or expected code.

```redblue
set secret to bytes.from_text("12345678901234567890")
expect OTP.verify_window(secret, "287082", 1) to be yes
expect OTP.verify_window(secret, "287082", 0, 0) to be no
expect OTP.verify_window(secret, "287082", 2, 1) to be yes
expect OTP.verify_window(secret, "000000", 1, 1) to be no
```

The fourth argument may be an options record `{window, digits, algorithm,
period, t0}`. Options records cannot be combined with positional `digits` or
`algorithm` arguments, and null or conflicting algorithm fields are rejected.
If `counter` is a record with `timestamp`/`time`, the TOTP counter is computed
automatically using the options' `period` and `t0`:

```redblue
expect OTP.verify_window(secret, "287082", {timestamp: 30}, {window: 0, period: 30}) to be yes
```

For those deployments, `verify_window` and `verify_window_detail` accept
`last_used_counter` in the options record and reject any candidate counter less
than or equal to it. `verify_window_once(secret, code, counter,
last_used_counter, window, digits, algorithm)` is the replay-safe form: pass
`nothing` as `last_used_counter` for the first verification, persist the
returned `next_counter` on success, and pass it back on the next request. It
returns `{valid, offset, counter, next_counter}`; replayed offsets return
`valid: no` while preserving `next_counter`.

`verify_window_detail` returns `{valid, offset, counter, next_counter}` instead
of a boolean. It accepts the same numeric counters, text counters,
timestamp/time/unix records, and `counter`/`step` records as `verify_window`:

```redblue
expect O.verify_window_detail(secret, "287082", 2, 1).offset to be -1
expect O.verify_window_detail(secret, "287082", {timestamp: 30}, {window: 0, period: 30}).counter to be 1
```

For pure counter arithmetic, either use
`counter_within_window(provided, expected, window)` or pass three numbers to
`verify_window`; both return `yes` or `no`, and both reject negative or unsafe
counters. The numeric form rejects any extra `window`/`digits`/`algorithm`
arguments instead of silently ignoring them.

### `verify_window_codes(code, expected_codes, counter, options, digits, algorithm)`

Verify a single code against a list of at most 10 expected codes using the same
exact-length fixed-width comparison rules as `verify_window`, scanning the whole
list before deciding so a match position is not leaked. The default digit count
is 6; pass `{digits: n}` as the options record or `n` positionally to select
another width from 1 to 10. The `counter` argument is stateless batch
compatibility only: it must be `0` or `nothing`; negative, textual, record,
oversized, and non-zero counters are rejected rather than silently ignored.
`options` may only supply `digits` when used as a record; combining it with
positional `digits`/`algorithm` is rejected. Batch verification rejects
`window`, `period`, `t0`, `last_used_counter`, `algorithm`, and `algo` options
rather than silently ignoring them. `verify_codes` is an alias.

```redblue
expect OTP.verify_window_codes("287082", ["287082", "359152"], 0) to be yes
expect OTP.verify_window_codes("07081804", ["07081804"], 0, {digits: 8}) to be yes
```

### `otpauth_uri(secret, account, issuer, options)`

Build a canonical `otpauth://` provisioning URI. The default type is `totp`;
pass an options record with `type: "hotp"` for a counter-based URI.

```redblue
expect OTP.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME") to be "otpauth://totp/ACME:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME&algorithm=SHA1&digits=6&period=30"
```

Supported options are `type` (`"totp"` or `"hotp"`), `algorithm`, `digits`,
`period`, and `counter`. The first argument may instead be a record:

```redblue
set uri to OTP.otpauth_uri({secret: "JBSWY3DPEHPK3PXP", issuer: "ACME", account: "alice@example.com", digits: 8, period: 60, algorithm: "SHA256"})
expect uri to be "otpauth://totp/ACME:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME&algorithm=SHA256&digits=8&period=60"
```

If the account already begins with `issuer:`, that prefix is not duplicated.
If only two text arguments are supplied, the second is treated as the account.
When the account and issuer arguments are reversed but one looks like an email
address, the email is detected as the account. Labels and query values are
percent-encoded per RFC 3986. Secrets must be canonical base32: non-zero
trailing bits are rejected so the URI builder never emits a secret that its own
decoder refuses. Secrets are capped at 4096 UTF-8 bytes, account and issuer
labels at 1024 UTF-8 bytes, and URI components at 4096 UTF-8 bytes, all before
encoding work begins.

### `parse_period(uri, default_period)`

Read the `period` parameter from an otpauth URI. The default is `30` when the
parameter is absent. A bare number or digit string is accepted directly, as is
a record with `period`, `uri`, `otpauth_uri`, or `query` fields.

```redblue
expect OTP.parse_period("otpauth://totp/ACME:alice?secret=JBSWY3DPEHPK3PXP") to be 30
expect OTP.parse_period("otpauth://totp/ACME:alice?secret=JBSWY3DPEHPK3PXP&period=60") to be 60
expect OTP.parse_period("period=45") to be 45
expect OTP.parse_period(60) to be 60
expect OTP.parse_period({query: "secret=A"}, 30) to be 30
```

Invalid periods, non-digit values, truncated percent escapes, and unsupported
input types are rejected with a catchable runtime failure. Record `uri`,
`otpauth_uri`, and `query` fields must be text; numeric values in those URI
fields are rejected instead of being treated as period numbers. Query keys and
values are percent-decoded, so `per%69od=45` is treated the same as
`period=45`, and leading `?` markers and `#fragment` suffixes are stripped from
query records. A URI-like input without a query is treated as having no period
and returns the default, query keys with invalid UTF-8 are ignored rather than
aborting the parse, and period digit strings are capped at 20 digits before
conversion.

### Additional helpers

- `hotp_code` / `totp_code`: aliases for `hotp` and `totp`.
- `totp_counter(timestamp, period, t0)`: alias for `counter_steps`.
- `counter_within_window(provided, expected, window)`: numeric window check.
- `base32_encode(bytes)` / `base32_decode(text)`: RFC 4648 base32, with invalid
  length remainders, non-zero trailing bits, and non-trailing or incorrect
  padding rejected. Only ASCII `A-Z`/`a-z`/`2-7` letters are accepted, so
  Unicode case-folding lookalikes such as `ı` cannot collide with an ASCII
  secret. Base32 text is capped at 4096 UTF-8 bytes before validation.
- `sha1(data)`, `hmac_sha1(key, message)`, `hmac_sha256`, `hmac_sha512`, and
  `base32_encode(bytes)` cap text inputs at 4096 UTF-8 bytes before converting
  them to byte lists.
- `dynamic_truncate(digest, digits)`: RFC 4226 dynamic truncation, with digest
  bytes or text capped at 4096 UTF-8 bytes.
- `verify_codes`: alias for `verify_window_codes`.
- `generate_otpauth_uri`: alias for `otpauth_uri`.

## Error handling

Invalid input is refused with a catchable Redblue runtime failure. Tests catch
those failures with `try`/`catch` and assert that the error path was reached.

## Tests

```sh
rb test tests/crypto_otp_frame_test.rb
```

The suite covers the RFC 4226 HOTP vectors, RFC 6238 SHA-1/SHA-256/SHA-512 TOTP
vectors, RFC 4231 HMAC known answers, the RFC 3174 multi-block SHA-1 vector,
base32 decoding and padding validation, time-step boundaries, exact-length and
window-boundary verification, URI construction, percent encoding, period
parsing, and failure cases. `tests/crypto_otp_frame_hardening_test.rb` adds
independent block-boundary hashes, RFC 2202 HMAC vectors, every-byte base32
round-trips, separator tolerance, strict hex validation, HOTP/TOTP sequence
stress, wide-window offset detection, URI round-trips, digit-count bounds,
strict batch versus single-code dispatch, oversized base32/label caps,
safe-integer boundary failures, and non-canonical base32 URI rejection.
`tests/crypto_otp_frame_review_fixes_test.rbl` adds adversarial regression
coverage for strict option precedence, null/conflicting algorithms, UTF-8 byte
caps on text hashing/base32/truncation paths, explicit raw/base32 secret
markers, and rejection of ambiguous verifier containers.
`tests/crypto_otp_frame_edge_test.rbl` adds long-message hashes, empty-key HMACs,
every supported HOTP digit width, TOTP `algo`/`algorithm` record aliases,
`t0`-offset equivalence, period extremes, separator-only and non-decimal code
rejection, wide-window offset detection at low counters, safe-integer
verification, record/alias URI construction, percent-encoded period keys and
fragments, base32 remainder and trailing-bit rejection, malformed container
failures, and bounded HOTP/base32 stress loops.

## Attribution and license

RFC 4226 (HOTP) and RFC 6238 (TOTP); SHA-1 follows RFC 3174, HMAC follows RFC
2104, and base32 follows RFC 4648. URI and verification semantics are modeled on
pyotp (MIT), Google Authenticator otpauth URI conventions, and the Rust totp-rs
crate (MIT). This is an original pure Redblue implementation with no upstream
source code or FFI.

MIT
