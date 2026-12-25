test "hotp matches all ten RFC 4226 appendix D vectors"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set expected to ["755224", "287082", "359152", "969429", "338314", "254676", "287922", "162583", "399871", "520489"]
    set counter to 0
    while counter < length(expected)
        expect O.hotp(secret, counter) to be expected[counter]
        expect O.hotp_code(secret, counter) to be expected[counter]
        set counter to counter + 1
    end
end

test "hotp accepts base32, raw text, and hex prefixed secrets"
    import crypto_otp_frame to O
    set base32_secret to "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"
    set raw_secret to "12345678901234567890"
    set hex_secret to "hex:" + hex.encode(bytes.from_text(raw_secret))
    expect O.hotp(base32_secret, 0) to be "755224"
    expect O.hotp(base32_secret, 9) to be "520489"
    expect O.hotp(raw_secret, 0) to be "755224"
    expect O.hotp(hex_secret, 0) to be "755224"
end

test "hotp supports six, seven, and eight digit codes"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    expect O.hotp(secret, 0, 6) to be "755224"
    expect O.hotp(secret, 0, 7) to be "4755224"
    expect O.hotp(secret, 0, 8) to be "84755224"
    expect O.hotp(secret, 0, {digits: 8}) to be "84755224"
end

test "totp matches RFC 6238 SHA-1 vectors"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    expect O.totp(secret, 59, 30, 8) to be "94287082"
    expect O.totp(secret, 1111111109, 30, 8) to be "07081804"
    expect O.totp(secret, 1111111111, 30, 8) to be "14050471"
    expect O.totp(secret, 1234567890, 30, 8) to be "89005924"
    expect O.totp(secret, 2000000000, 30, 8) to be "69279037"
    expect O.totp(secret, 20000000000, 30, 8) to be "65353130"
end

test "totp matches RFC 6238 SHA-256 vectors"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890123456789012")
    expect O.totp(secret, 59, 30, 8, 0, "SHA256") to be "46119246"
    expect O.totp(secret, 1111111109, 30, 8, 0, "SHA256") to be "68084774"
    expect O.totp(secret, 1111111111, 30, 8, 0, "SHA256") to be "67062674"
    expect O.totp(secret, 1234567890, 30, 8, 0, "SHA256") to be "91819424"
    expect O.totp(secret, 2000000000, 30, 8, 0, "SHA256") to be "90698825"
    expect O.totp(secret, 20000000000, 30, 8, 0, "SHA256") to be "77737706"
end

test "totp matches RFC 6238 SHA-512 vectors"
    import crypto_otp_frame to O
    set secret to bytes.from_text("1234567890123456789012345678901234567890123456789012345678901234")
    expect O.totp(secret, 59, 30, 8, 0, "SHA512") to be "90693936"
    expect O.totp(secret, 1111111109, 30, 8, 0, "SHA512") to be "25091201"
    expect O.totp(secret, 1111111111, 30, 8, 0, "SHA512") to be "99943326"
    expect O.totp(secret, 1234567890, 30, 8, 0, "SHA512") to be "93441116"
    expect O.totp(secret, 2000000000, 30, 8, 0, "SHA512") to be "38618901"
    expect O.totp(secret, 20000000000, 30, 8, 0, "SHA512") to be "47863826"
end

test "totp accepts an options record with timestamp, period, digits, and algorithm"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890123456789012")
    expect O.totp(secret, {timestamp: 59, period: 30, digits: 8, algorithm: "SHA256"}) to be "46119246"
    expect O.totp_code(secret, {timestamp: 59, period: 30, digits: 8, algorithm: "SHA256"}) to be "46119246"
end

test "counter_steps follows RFC 6238 time step boundaries"
    import crypto_otp_frame to O
    expect O.counter_steps(0, 30, 0) to be 0
    expect O.counter_steps(29, 30, 0) to be 0
    expect O.counter_steps(30, 30, 0) to be 1
    expect O.counter_steps(59, 30, 0) to be 1
    expect O.counter_steps(60, 30, 0) to be 2
    expect O.counter_steps(90, 30, 10) to be 2
    expect O.counter_steps(119, 60, 0) to be 1
    expect O.counter_steps(120.9, 30, 0) to be 4
    expect O.totp_counter(60, 30, 0) to be 2
end

test "counter_steps accepts records and text timestamps"
    import crypto_otp_frame to O
    expect O.counter_steps({timestamp: 119, period: 30}) to be 3
    expect O.counter_steps({time: 60, period: 30, t0: 0}) to be 2
    expect O.counter_steps({unix: 90, period: 30, start: 10}) to be 2
    expect O.counter_steps("60", 30, 0) to be 2
    expect O.counter_steps(60, {period: 30}) to be 2
    expect O.counter_steps(90, {period: 30, t0: 10}) to be 2
end

test "counter_steps rejects invalid periods, timestamps, and records"
    import crypto_otp_frame to O
    set caught to no
    try
        O.counter_steps(0, 0, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.counter_steps(0, 30.5, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.counter_steps(0, 604801, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.counter_steps(0, 30, -1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.counter_steps("not-a-number", 30, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.counter_steps({period: 30}, 30, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "format_code zero pads numbers and digit strings"
    import crypto_otp_frame to O
    expect O.format_code(5, 6) to be "000005"
    expect O.format_code(287082, 6) to be "287082"
    expect O.format_code(0, 8) to be "00000000"
    expect O.format_code(1234567, 6) to be "1234567"
    expect O.format_code("42", 6) to be "000042"
    expect O.format_code("123 456", 6) to be "123456"
    expect O.format_code("12-34-56", 6) to be "123456"
    expect O.format_code(" 000123 ", 6) to be "000123"
    expect O.format_code(42, {digits: 6}) to be "000042"
    expect O.format_code(42, {length: 8}) to be "00000042"
end

test "format_code dynamically truncates raw digest byte lists"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set counter_bytes to [0, 0, 0, 0, 0, 0, 0, 0]
    set digest to O.hmac_sha1(secret, counter_bytes)
    expect O.format_code(digest, 6) to be "755224"
    expect O.dynamic_truncate(digest, 6) to be 755224
    expect O.format_code(O.dynamic_truncate(digest, 8), 8) to be "84755224"
end

test "format_code rejects invalid values and digit counts"
    import crypto_otp_frame to O
    set caught to no
    try
        O.format_code(-1, 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code(1.5, 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code("12a", 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code("", 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code(1, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code(1, 11)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code(nothing, 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code([1, 2, 3], 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "base32 follows RFC 4648 test vectors"
    import crypto_otp_frame to O
    expect O.base32_encode("") to be ""
    expect O.base32_encode("f") to be "MY"
    expect O.base32_encode("fo") to be "MZXQ"
    expect O.base32_encode("foo") to be "MZXW6"
    expect O.base32_encode("foob") to be "MZXW6YQ"
    expect O.base32_encode("fooba") to be "MZXW6YTB"
    expect O.base32_encode("foobar") to be "MZXW6YTBOI"
    expect O.base32_decode("MZXW6YTBOI") to be bytes.from_text("foobar")
    expect O.base32_decode("mzxw6ytboi") to be bytes.from_text("foobar")
    expect O.base32_decode("MZXW 6YTB OI") to be bytes.from_text("foobar")
    expect O.base32_decode("MZXW6YTBOI======") to be bytes.from_text("foobar")
end

test "base32 rejects invalid alphabet and non-zero trailing bits"
    import crypto_otp_frame to O
    set caught to no
    try
        O.base32_decode("MZXW6YTBO1")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.base32_decode("")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.base32_decode("M")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.base32_decode([1, 2, 3])
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "hmac helpers produce fixed length digests and reject bad algorithms"
    import crypto_otp_frame to O
    expect length(O.hmac_sha1("key", "message")) to be 20
    expect length(O.hmac_sha256("key", "message")) to be 32
    expect length(O.hmac_sha512("key", "message")) to be 64
    expect length(O.sha1("abc")) to be 20
    expect hex.encode(O.sha1("abc")) to be "a9993e364706816aba3e25717850c26c9cd0d89d"
    set caught to no
    try
        O.hotp("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", 0, 6, "MD5")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "verify_window accepts the current code and returns a boolean"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    expect O.verify_window(secret, "287082", 1) to be yes
    expect O.verify_window(secret, "287082", 1, 0) to be yes
    expect O.verify_window(secret, "287082", 1, 0, 6, "SHA1") to be yes
    expect O.verify_window(secret, "000000", 1, 1) to be no
end

test "verify_window searches the configured counter window"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    expect O.verify_window(secret, "287082", 0, 1) to be yes
    expect O.verify_window(secret, "287082", 2, 1) to be yes
    expect O.verify_window(secret, "287082", 0, 0) to be no
    expect O.verify_window(secret, "359152", 4, 1) to be no
    expect O.verify_window(secret, "359152", 4, 2) to be yes
    expect O.verify_window(secret, "287082", 1, {window: 0, digits: 6}) to be yes
end

test "verify_window computes TOTP counters from timestamp records"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    expect O.verify_window(secret, "287082", {timestamp: 30}, {window: 0, period: 30}) to be yes
    expect O.verify_window(secret, "287082", {timestamp: 29}, {window: 1, period: 30}) to be yes
    expect O.verify_window(secret, "287082", {time: 30}, {window: 0, period: 30, t0: 0}) to be yes
    expect O.verify_window(secret, "287082", {counter: 1}, {window: 0}) to be yes
    expect O.verify_window(secret, "287082", {timestamp: 90, period: 60}, {window: 0}) to be yes
    expect O.verify_window(secret, "287082", {timestamp: 89, period: 60}, {window: 1}) to be yes
end

test "verify_window supports digit codes and code lists while rejecting numeric overload"
    import crypto_otp_frame to O
    expect O.counter_within_window(5, 7, 2) to be yes
    expect O.counter_within_window(5, 7, 1) to be no
    expect O.counter_within_window(10, 10, 0) to be yes
    set caught to no
    try
        O.verify_window(5, 7, 2)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(5, 7, 1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    expect O.verify_window_codes("287082", ["287082", "359152"], 0) to be yes
    expect O.verify_window_codes("359152", ["287082", "359152"], 0) to be yes
    expect O.verify_window_codes(287082, [287082, 359152], 0) to be yes
    expect O.verify_window_codes("000000", ["287082", "359152"], 0) to be no
    expect O.verify_window_codes("287082", [], 0) to be no
    set secret to bytes.from_text("12345678901234567890")
    expect O.verify_window(secret, "287082", 1, 0) to be yes
    expect O.verify_window(secret, 287082, 1, 0) to be yes
end

test "verify_window_detail reports offsets and misses"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set exact to O.verify_window_detail(secret, "287082", 1, 1)
    expect exact.valid to be yes
    expect exact.offset to be 0
    expect exact.counter to be 1
    set previous to O.verify_window_detail(secret, "287082", 2, 1)
    expect previous.valid to be yes
    expect previous.offset to be -1
    expect previous.counter to be 1
    set following to O.verify_window_detail(secret, "359152", 1, 1)
    expect following.valid to be yes
    expect following.offset to be 1
    expect following.counter to be 2
    set miss to O.verify_window_detail(secret, "000000", 1, 1)
    expect miss.valid to be no
    expect miss.offset to be nothing
    expect miss.counter to be nothing
end

test "verify_window rejects invalid windows, counters, codes, and algorithms"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set caught to no
    try
        O.verify_window(secret, "287082", 1, -1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(secret, "287082", 1, 1.5)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(secret, "287082", 1, 1001)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(secret, "287082", -1, 1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(secret, "abcdef", 1, 1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(secret, "287082", 1, {window: 1, algorithm: "MD5"})
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "otpauth_uri builds the canonical TOTP URI"
    import crypto_otp_frame to O
    set expected to "otpauth://totp/ACME:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME&algorithm=SHA1&digits=6&period=30"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME") to be expected
    expect O.generate_otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME") to be expected
    set issuer_at_uri to "otpauth://totp/alice%40example.com:ACME?secret=JBSWY3DPEHPK3PXP&issuer=alice%40example.com&algorithm=SHA1&digits=6&period=30"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "ACME", "alice@example.com") to be issuer_at_uri
end

test "otpauth_uri supports omitted issuers and lowercase or spaced secrets"
    import crypto_otp_frame to O
    set expected to "otpauth://totp/alice%40example.com?secret=JBSWY3DPEHPK3PXP&algorithm=SHA1&digits=6&period=30"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com") to be expected
    expect O.otpauth_uri("jbsw y3dp ehpk 3pxp", "alice@example.com") to be expected
end

test "otpauth_uri supports options and record input"
    import crypto_otp_frame to O
    set totp_uri to "otpauth://totp/ACME:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME&algorithm=SHA256&digits=8&period=60"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {digits: 8, period: 60, algorithm: "SHA256"}) to be totp_uri
    expect O.otpauth_uri({secret: "JBSWY3DPEHPK3PXP", issuer: "ACME", account: "alice@example.com", digits: 8, period: 60, algorithm: "SHA256"}) to be totp_uri
    expect O.otpauth_uri({secret: "JBSWY3DPEHPK3PXP", issuer: "ACME", name: "alice@example.com", digits: 8, period: 60, algorithm: "SHA-256"}) to be totp_uri
    set hotp_uri to "otpauth://hotp/ACME:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME&algorithm=SHA1&digits=8&counter=5"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {type: "hotp", counter: 5, digits: 8}) to be hotp_uri
end

test "otpauth_uri handles labels that already contain an issuer prefix"
    import crypto_otp_frame to O
    set expected to "otpauth://totp/ACME:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME&algorithm=SHA1&digits=6&period=30"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "ACME:alice@example.com", "ACME") to be expected
    set no_issuer to "otpauth://totp/ACME%3Aalice%40example.com?secret=JBSWY3DPEHPK3PXP&algorithm=SHA1&digits=6&period=30"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "ACME:alice@example.com") to be no_issuer
end

test "otpauth_uri rejects invalid input"
    import crypto_otp_frame to O
    set caught to no
    try
        O.otpauth_uri("", "alice@example.com", "ACME")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("1890AB", "alice@example.com", "ACME")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {type: "xotp"})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {digits: 0})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {period: 0})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {type: "hotp", counter: -1})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri({secret: "JBSWY3DPEHPK3PXP"})
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "parse_period reads otpauth query parameters and applies defaults"
    import crypto_otp_frame to O
    expect O.parse_period("otpauth://totp/ACME:alice?secret=JBSWY3DPEHPK3PXP") to be 30
    expect O.parse_period("otpauth://totp/ACME:alice?secret=JBSWY3DPEHPK3PXP&period=60") to be 60
    expect O.parse_period("otpauth://totp/ACME:alice?period=45&secret=A") to be 45
    expect O.parse_period("otpauth://totp/ACME:alice?PERIOD=45&secret=A") to be 45
    expect O.parse_period("otpauth://totp/ACME:alice?period=30&x=1#frag") to be 30
    expect O.parse_period("otpauth://totp/ACME:alice?period=30#frag") to be 30
    expect O.parse_period("otpauth://totp/ACME:alice?period=%36%30") to be 60
    expect O.parse_period("period=45&x=1") to be 45
    expect O.parse_period("period=45") to be 45
end

test "parse_period accepts numbers, digit strings, and records"
    import crypto_otp_frame to O
    expect O.parse_period(60) to be 60
    expect O.parse_period("60") to be 60
    expect O.parse_period(" 60 ") to be 60
    expect O.parse_period({period: 60}) to be 60
    expect O.parse_period({query: "secret=A&period=45"}) to be 45
    expect O.parse_period({uri: "otpauth://totp/a?period=60"}) to be 60
    expect O.parse_period({otpauth_uri: "otpauth://totp/a?period=60"}) to be 60
    expect O.parse_period({query: "secret=A"}, 15) to be 15
    expect O.parse_period("otpauth://totp/a?secret=A", 45) to be 45
end

test "parse_period rejects invalid periods and malformed escapes"
    import crypto_otp_frame to O
    set caught to no
    try
        O.parse_period(0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period(-1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period(1.5)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period(604801)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period("otpauth://totp/a?period=abc")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period("otpauth://totp/a?period=0")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period("otpauth://totp/a?period=%ZZ")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period("otpauth://totp/a?period=%3")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period("not-a-period")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period("")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period(nothing)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period({})
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "hotp and totp reject invalid secrets, counters, and digit counts"
    import crypto_otp_frame to O
    set caught to no
    try
        O.hotp("", 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp([256], 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp(bytes.from_text("secret"), -1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp(bytes.from_text("secret"), 0, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp(42, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.totp(bytes.from_text("secret"), nothing)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "sha1 matches the RFC 3174 multi-block message vector"
    import crypto_otp_frame to O
    set message to "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"
    expect hex.encode(O.sha1(message)) to be "84983e441c3bd26ebaae4aa1f95129e5e54670f1"
end

test "hmac_sha256 matches RFC 4231 known-answer vectors and key sizes"
    import crypto_otp_frame to O
    set key to []
    set index to 0
    while index < 20
        set key to push(key, 11)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha256(key, "Hi There")) to be "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
    expect hex.encode(O.hmac_sha256("Jefe", "what do ya want for nothing?")) to be "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
    set block_key to []
    set index to 0
    while index < 64
        set block_key to push(block_key, index)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha256(block_key, "block size key")) to be "442b4aac639c7438a5b587ed0d94878aa7f5a7e4732709f95ae02e37ffcaf8e4"
    set larger_key to []
    set index to 0
    while index < 65
        set larger_key to push(larger_key, index)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha256(larger_key, "larger than block size key")) to be "87b87969dfa2b51e9bcc5eaa7b725f0c311f121eaa3efd084072e7b60a7a2cf3"
end

test "hmac_sha512 matches RFC 4231 known-answer vectors and key sizes"
    import crypto_otp_frame to O
    set key to []
    set index to 0
    while index < 20
        set key to push(key, 11)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha512(key, "Hi There")) to be "87aa7cdea5ef619d4ff0b4241a1d6cb02379f4e2ce4ec2787ad0b30545e17cdedaa833b7d6b8a702038b274eaea3f4e4be9d914eeb61f1702e696c203a126854"
    expect hex.encode(O.hmac_sha512("Jefe", "what do ya want for nothing?")) to be "164b7a7bfcf819e2e395fbe73b56e0a387bd64222e831fd610270cd7ea2505549758bf75c05a994a6d034f65f8f0e6fdcaeab1a34d4a6b4b636e070a38bce737"
    set block_key to []
    set index to 0
    while index < 128
        set block_key to push(block_key, index)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha512(block_key, "block size key")) to be "1f4b290ab157419adf9ac61cac154158d21db5d0aea2534d79492e2b50c876e949e71b0695d03e0fee52133fd77c2e2183cc9a57c0a4d2aa4bb41504f658139f"
    set larger_key to []
    set index to 0
    while index < 129
        set larger_key to push(larger_key, index)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha512(larger_key, "larger than block size key")) to be "1e03c8a3ac64f304df2d251831c104808f7e0b58fd4d88c5bade5f580984c5b5e693a9b265d7216edb75a3423bb7a62919c1d2b40ae8ba9701408a7085693028"
end

test "base32 accepts correct padding for every output remainder"
    import crypto_otp_frame to O
    expect O.base32_decode("MY======") to be bytes.from_text("f")
    expect O.base32_decode("MZXQ====") to be bytes.from_text("fo")
    expect O.base32_decode("MZXW6===") to be bytes.from_text("foo")
    expect O.base32_decode("MZXW6YQ=") to be bytes.from_text("foob")
    expect O.base32_decode("MZXW6YTB") to be bytes.from_text("fooba")
    expect O.base32_decode("MZXW6YTBOI") to be bytes.from_text("foobar")
end

test "base32 rejects invalid lengths, internal padding, and wrong padding"
    import crypto_otp_frame to O
    set invalid to ["A", "AAA", "AAAAAA", "MZ=XW6YTBOI", "MZXW6YTB=A", "AA=", "MY=", "MZXW6YTBOI=", "MZXW6YTBOI====", "MZXW6YTB========"]
    set index to 0
    while index < length(invalid)
        set caught to no
        try
            O.base32_decode(invalid[index])
        catch error
            set caught to yes
        end
        expect caught to be yes
        set index to index + 1
    end
    set caught to no
    try
        O.hotp("AAA", 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("MZ=XW6YTBOI", "alice@example.com", "ACME")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "verify_window requires exact-length codes"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set options to {window: 0, digits: 8, period: 30}
    expect O.verify_window(secret, "07081804", {timestamp: 1111111109}, options) to be yes
    expect O.verify_window(secret, "0708-1804", {timestamp: 1111111109}, options) to be yes
    expect O.verify_window(secret, "07081804", {timestamp: 1111111109}, {window: 0, digits: 8, period: 30}) to be yes
    expect O.verify_window(secret, "7081804", {timestamp: 1111111109}, options) to be no
    expect O.verify_window(secret, 7081804, {timestamp: 1111111109}, options) to be no
    expect O.verify_window(secret, "070818040", {timestamp: 1111111109}, options) to be no
    expect O.verify_window(secret, "", {timestamp: 1111111109}, options) to be no
    expect O.verify_window_detail(secret, "07081804", {timestamp: 1111111109}, options).valid to be yes
    expect O.verify_window_detail(secret, "0708-1804", {timestamp: 1111111109}, options).valid to be yes
    expect O.verify_window_detail(secret, "7081804", {timestamp: 1111111109}, options).valid to be no
    expect O.verify_window_detail(secret, 7081804, {timestamp: 1111111109}, options).valid to be no
    expect O.verify_window_detail(secret, "070818040", {timestamp: 1111111109}, options).valid to be no
    expect O.verify_window_detail(secret, "", {timestamp: 1111111109}, options).valid to be no
    expect O.verify_window_codes("07081804", ["07081804"], 0, {digits: 8}) to be yes
    expect O.verify_window_codes("7081804", ["07081804"], 0, {digits: 8}) to be no
    expect O.verify_window_codes("070818040", ["07081804"], 0, {digits: 8}) to be no
    expect O.verify_window_codes("", ["07081804"], 0, {digits: 8}) to be no
end

test "verify_window_detail supports text and record counters"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set text_counter to O.verify_window_detail(secret, "287082", "1", 1)
    expect text_counter.valid to be yes
    expect text_counter.offset to be 0
    expect text_counter.counter to be 1
    set timestamp_counter to O.verify_window_detail(secret, "287082", {timestamp: 30}, {window: 0, period: 30})
    expect timestamp_counter.valid to be yes
    expect timestamp_counter.counter to be 1
    set time_counter to O.verify_window_detail(secret, "287082", {time: 30}, {window: 0, period: 30})
    expect time_counter.valid to be yes
    expect time_counter.counter to be 1
    set unix_counter to O.verify_window_detail(secret, "287082", {unix: 30}, {window: 0, period: 30})
    expect unix_counter.valid to be yes
    expect unix_counter.counter to be 1
    set record_counter to O.verify_window_detail(secret, "287082", {counter: 1}, {window: 0})
    expect record_counter.valid to be yes
    expect record_counter.counter to be 1
    set step_counter to O.verify_window_detail(secret, "287082", {step: 1}, {window: 0})
    expect step_counter.valid to be yes
    expect step_counter.counter to be 1
    set alias_result to O.verify_window_detail(secret, "287082", "1", {window: 0, algo: "SHA1"})
    expect alias_result.valid to be yes
    set text_miss to O.verify_window_detail(secret, "000000", "1", 1)
    expect text_miss.valid to be no
    expect text_miss.offset to be nothing
    expect text_miss.counter to be nothing
end

test "verification handles safe-integer and maximum-window boundaries"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set maximum to 9007199254740991
    expect O.verify_window(secret, "000000", maximum, 0) to be no
    expect O.verify_window(secret, "000000", maximum, 1) to be no
    expect O.verify_window_detail(secret, "000000", maximum, 1).valid to be no
    set edge_code to O.hotp(secret, 900)
    expect O.verify_window(secret, edge_code, 1000, 100) to be yes
    set caught to no
    try
        O.verify_window(secret, edge_code, 1000, 101)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "otpauth_uri percent-encodes RFC 3986 reserved and UTF-8 characters"
    import crypto_otp_frame to O
    set reserved_uri to "otpauth://totp/ACME%20%26%20Co:a%26b%2Bc%20d%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME%20%26%20Co&algorithm=SHA1&digits=6&period=30"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "a&b+c d@example.com", "ACME & Co") to be reserved_uri
    set utf8_uri to "otpauth://totp/Soci%C3%A9t%C3%A9:jos%C3%A9%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=Soci%C3%A9t%C3%A9&algorithm=SHA1&digits=6&period=30"
    expect O.otpauth_uri("JBSWY3DPEHPK3PXP", "josé@example.com", "Société") to be utf8_uri
end

test "dynamic truncation enforces digest offset boundaries"
    import crypto_otp_frame to O
    expect O.dynamic_truncate([127, 255, 255, 0], 6) to be 483392
    set caught to no
    try
        O.dynamic_truncate([0, 0, 0, 15], 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.dynamic_truncate([0, 0, 0, 4], 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.dynamic_truncate([1, 2, 3], 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "format_code preserves overlength values without truncation"
    import crypto_otp_frame to O
    expect O.format_code(1234567, 6) to be "1234567"
    expect O.format_code("1234567", 6) to be "1234567"
    expect length(O.format_code(123456789012, 6)) to be 12
end

test "base32_encode and hotp validate byte inputs and empty or one-byte secrets"
    import crypto_otp_frame to O
    expect O.base32_encode("") to be ""
    expect O.base32_encode([0]) to be "AA"
    expect O.hotp([0], 0) to be "328482"
    set caught to no
    try
        O.base32_encode(42)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.base32_encode([256])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp([], 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp("", 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
end
