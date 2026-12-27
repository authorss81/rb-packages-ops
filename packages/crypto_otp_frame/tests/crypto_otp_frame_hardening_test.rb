test "sha1 matches independent block-boundary vectors"
    import crypto_otp_frame to O
    set lengths to [0, 1, 3, 54, 55, 56, 57, 63, 64, 65, 119, 120, 127, 128, 129, 255, 256, 257]
    set expected to [
        "da39a3ee5e6b4b0d3255bfef95601890afd80709",
        "9842926af7ca0a8cca12604f945414f07b01e13d",
        "4201de9f98cb0a9b8cf52398be7802b55d45266a",
        "0617d0e2db51b03d5d09c217b3fe0643ed6d152f",
        "ddf57317ef34bfee3b6df83d359098930eb278bc",
        "a0d492bb0fc889d0eca3bc137066ab6f4f74f369",
        "11a02dcf95859677a62e75024067c22b165d890f",
        "c55856749bef509bdfe6bfebfc7bf4e793e82132",
        "bede92be29c3874e1b54ddc77988d606fc857a8e",
        "b05a80522b053d6dc7e0a517d0e70212c7dad11f",
        "504e27376a6e0f0dba8295b85cb25dc4dfa17d23",
        "82134b02fb3f702491be9bed581eeab59334acb2",
        "34d5e582029e9b9b85b2febe31da3db7cdabaaea",
        "a09133e6730ffe899efb70204cb5646cd5dc24ee",
        "808aea332ce367541d37adae7f94e59c5c1a934e",
        "da81fcfbf37e226a0113af12bb6e9271b828c012",
        "6aa0e62cd373dc2eb2bd8d9d9ed6e6ef196cc931",
        "6c040839211ff1eecd6f7f59ec4885bfbcced8a6"
    ]
    set outer to 0
    while outer < length(lengths)
        set data to []
        set inner to 0
        while inner < lengths[outer]
            set data to push(data, (inner * 7 + 3) % 256)
            set inner to inner + 1
        end
        expect hex.encode(O.sha1(data)) to be expected[outer]
        set outer to outer + 1
    end
end

test "hmac_sha1 matches RFC 2202 and independent key-boundary vectors"
    import crypto_otp_frame to O
    set key to []
    set index to 0
    while index < 20
        set key to push(key, 11)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha1(key, "Hi There")) to be "b617318655057264e28bc0b6fb378c8ef146be00"
    expect hex.encode(O.hmac_sha1("Jefe", "what do ya want for nothing?")) to be "effcdf6ae5eb2fa2d27416d5f184df9c259a7c79"
    set aa_key to []
    set index to 0
    while index < 20
        set aa_key to push(aa_key, 170)
        set index to index + 1
    end
    set dd_message to []
    set index to 0
    while index < 50
        set dd_message to push(dd_message, 221)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha1(aa_key, dd_message)) to be "125d7342b9ac11cd91a39af48aa17b4f63f175d3"
    set sequence_key to []
    set index to 1
    while index <= 25
        set sequence_key to push(sequence_key, index)
        set index to index + 1
    end
    set cd_message to []
    set index to 0
    while index < 50
        set cd_message to push(cd_message, 205)
        set index to index + 1
    end
    expect hex.encode(O.hmac_sha1(sequence_key, cd_message)) to be "4c9007f4026250c6bc8414f9bf50c86c2d7235da"
    set boundary_cases to [
        [0, "64f31adeccacfc15a49fe7eafa2b70b1266ad28a"],
        [1, "ba2e68b3dd7eb19c133c51a4f7f5eed761ba6e70"],
        [20, "8c0b75e15f7deda728c9dec0306e43db73266a32"],
        [63, "10d6373662dea31c2be31d8fda45b4565902e40b"],
        [64, "aa38c8d9b076b7a4578a04f3052f8120774d586e"],
        [65, "f38c32016f190a853687f5a7555da098af538bbe"],
        [80, "0300581bcc2c86627b5795c6ffdfe4bbad826efc"],
        [127, "64731baabc08a6e2c0b8a81c8463a4c9ce5b0660"],
        [128, "3986c720dd5541e8d473890c445a86503954fe5f"],
        [129, "86161705d5da604c87251fcc22708aaf004b823a"]
    ]
    set outer to 0
    while outer < length(boundary_cases)
        set boundary_key to []
        set index to 0
        while index < boundary_cases[outer][0]
            set boundary_key to push(boundary_key, (index * 11 + 5) % 256)
            set index to index + 1
        end
        expect hex.encode(O.hmac_sha1(boundary_key, "boundary-message")) to be boundary_cases[outer][1]
        set outer to outer + 1
    end
end

test "base32 round-trips every byte value and accepts common separators"
    import crypto_otp_frame to O
    set value to 0
    while value < 256
        set encoded to O.base32_encode([value])
        set decoded to O.base32_decode(encoded)
        expect decoded to be [value]
        set value to value + 1
    end
    set sequence to []
    set index to 0
    while index < 256
        set sequence to push(sequence, (index * 29 + 7) % 256)
        set index to index + 1
    end
    set encoded_sequence to O.base32_encode(sequence)
    expect O.base32_decode(encoded_sequence) to be sequence
    expect O.base32_decode(lowercase(encoded_sequence)) to be sequence
    set expected to bytes.from_text("foobar")
    expect O.base32_decode("MZXW6YTBOI======") to be expected
    expect O.base32_decode("MZXW6YTB\tOI") to be expected
    expect O.base32_decode("MZXW6YTB\nOI\r") to be expected
    expect O.base32_decode("mzxw 6ytb\toi") to be expected
    expect O.base32_decode("mzxw-6ytb-oi======") to be expected
end

test "base32 rejects malformed alphabets, lengths, padding, and trailing bits"
    import crypto_otp_frame to O
    set invalid to ["A", "AAA", "AAAAAA", "MZ=XW6YTBOI", "MZXW6YTB=A", "AA=", "MY=", "MZXW6YTBOI=", "MZXW6YTBOI====", "MZXW6YTB========", "MZXW6YTBO1", "MZXW6YTBOI!", " ", "==", "MZXW6YTBOI=====", "MZ", "MZXW7"]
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
end

test "otpauth_uri rejects non-canonical base32 trailing bits"
    import crypto_otp_frame to O
    set caught to no
    try
        O.otpauth_uri("AB", "alice@example.com", "ACME")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.base32_decode("AB")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set canonical_uri to O.otpauth_uri("MY", "alice@example.com", "ACME")
    expect (text.index_of(canonical_uri, "secret=MY") is not nothing) to be yes
end

test "codes and secrets tolerate spaces, hyphens, tabs, and line breaks"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    expect O.format_code("123\t456", 6) to be "123456"
    expect O.format_code("12\n34-56", 6) to be "123456"
    expect O.format_code(" 12\r34 56 ", 6) to be "123456"
    expect O.verify_window(secret, "287\t082", 1, 0) to be yes
    expect O.verify_window(secret, "28-70\n82", 1, 0) to be yes
    expect O.verify_window(secret, " 287082 ", 1, 0) to be yes
    expect O.verify_window(secret, "287 082", 1, 0) to be yes
    set base32_secret to "GEZDG\tNBVGY3TQOJQGEZDGNBVGY3TQOJQ"
    expect O.hotp(base32_secret, 0) to be "755224"
    set encoded_uri to "otpauth://totp/ACME:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME&algorithm=SHA1&digits=6&period=30"
    expect O.otpauth_uri("JBSWY3DP\tEHPK 3PXP", "alice@example.com", "ACME") to be encoded_uri
end

test "hex secrets are validated before decoding"
    import crypto_otp_frame to O
    set invalid to ["hex:", "hex:0", "hex:zz", "hex:31 32", "hex:0g", "HEX:ABC", "hex:31-32"]
    set index to 0
    while index < length(invalid)
        set caught to no
        try
            O.hotp(invalid[index], 0)
        catch error
            set caught to yes
        end
        expect caught to be yes
        set index to index + 1
    end
    expect O.hotp("HEX:3132333435363738393031323334353637383930", 0) to be "755224"
    expect O.hotp("hex:3132333435363738393031323334353637383930", 9) to be "520489"
end

test "hotp sequence verifies at each exact counter and rejects neighbors"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set counter to 0
    while counter <= 20
        set code to O.hotp(secret, counter)
        expect length(code) to be 6
        expect O.verify_window(secret, code, counter, 0) to be yes
        set detail to O.verify_window_detail(secret, code, counter, 0)
        expect detail.valid to be yes
        expect detail.offset to be 0
        expect detail.counter to be counter
        if counter > 0 then
            expect O.verify_window(secret, code, counter - 1, 0) to be no
        end
        expect O.verify_window(secret, code, counter + 1, 0) to be no
        set counter to counter + 1
    end
end

test "totp verifies across periods and timestamps and rejects off-step codes"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set timestamps to [0, 29, 30, 59, 90, 1234567890]
    set periods to [15, 30, 60, 3600]
    set timestamp_index to 0
    while timestamp_index < length(timestamps)
        set period_index to 0
        while period_index < length(periods)
            set timestamp to timestamps[timestamp_index]
            set period to periods[period_index]
            set counter to O.counter_steps(timestamp, period, 0)
            set code to O.totp(secret, timestamp, period)
            expect O.verify_window(secret, code, counter, 0) to be yes
            set detail to O.verify_window_detail(secret, code, counter, 0)
            expect detail.valid to be yes
            expect detail.offset to be 0
            expect detail.counter to be counter
            set period_index to period_index + 1
        end
        set timestamp_index to timestamp_index + 1
    end
    set code_59 to O.totp(secret, 59, 30)
    expect O.verify_window(secret, code_59, 1, 0) to be yes
    expect O.verify_window(secret, code_59, 3, 0) to be no
end

test "verify_window_detail locates offsets across a wide window"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set base to 500
    set window to 5
    set offset to -window
    while offset <= window
        set code to O.hotp(secret, base + offset)
        set detail to O.verify_window_detail(secret, code, base, window)
        expect detail.valid to be yes
        expect detail.offset to be offset
        expect detail.counter to be base + offset
        set offset to offset + 1
    end
    set outside_code to O.hotp(secret, base + window + 1)
    expect O.verify_window(secret, outside_code, base, window) to be no
    expect O.verify_window_detail(secret, outside_code, base, window).valid to be no
end

test "otpauth_uri round-trips special labels and periods"
    import crypto_otp_frame to O
    set secret to "JBSWY3DPEHPK3PXP"
    set accounts to ["alice@example.com", "a&b+c d@example.com", "josé@example.com", "user:name", "user name", "x?y=z#w"]
    set issuers to ["ACME", "ACME & Co", "Société", ""]
    set periods to [1, 15, 30, 45, 60, 3600, 604800]
    set account_index to 0
    while account_index < length(accounts)
        set issuer_index to 0
        while issuer_index < length(issuers)
            set period_index to 0
            while period_index < length(periods)
                set uri to O.otpauth_uri(secret, accounts[account_index], issuers[issuer_index], {period: periods[period_index]})
                expect O.parse_period(uri) to be periods[period_index]
                expect text.index_of(uri, "otpauth://totp/") to be 0
                expect (text.index_of(uri, "&algorithm=SHA1&digits=6&period=" + to_text(periods[period_index])) is not nothing) to be yes
                set period_index to period_index + 1
            end
            set issuer_index to issuer_index + 1
        end
        set account_index to account_index + 1
    end
    set hotp_uri to "otpauth://hotp/ACME:alice%40example.com?secret=JBSWY3DPEHPK3PXP&issuer=ACME&algorithm=SHA1&digits=6&counter=42"
    expect O.otpauth_uri(secret, "alice@example.com", "ACME", {type: "HOTP", counter: 42}) to be hotp_uri
    expect O.parse_period(hotp_uri) to be 30
end

test "otpauth and period parsing reject malformed structures"
    import crypto_otp_frame to O
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {type: 5})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {kind: 5})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", 42, "ACME")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", 42)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("bad secret", "alice@example.com", "ACME")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri({issuer: "ACME", account: "alice@example.com"})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {digits: 11})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {period: 604801})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", "alice@example.com", "ACME", {counter: 1.5})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period({query: 5})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period({period: "60"})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period([])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set numeric_uri_cases to [{uri: 60}, {otpauth_uri: 60}, {uri: -1}, {otpauth_uri: {}}]
    set uri_case_index to 0
    while uri_case_index < length(numeric_uri_cases)
        set caught to no
        try
            O.parse_period(numeric_uri_cases[uri_case_index])
        catch error
            set caught to yes
        end
        expect caught to be yes
        set uri_case_index to uri_case_index + 1
    end
    set caught to no
    try
        O.parse_period("otpauth://totp/a?period=60&period=45")
    catch error
        set caught to yes
    end
    expect caught to be yes
    expect O.parse_period("otpauth://totp/a?foo=1&period=45#frag") to be 45
    expect O.parse_period("?period=45") to be 45
    set bare_period_cases to ["otpauth://totp/a?period", "otpauth://totp/a?period=45&period", "otpauth://totp/a?PERIOD", "?period&foo=1"]
    set bare_index to 0
    while bare_index < length(bare_period_cases)
        set caught to no
        try
            O.parse_period(bare_period_cases[bare_index])
        catch error
            set caught to yes
        end
        expect caught to be yes
        set bare_index to bare_index + 1
    end
end

test "format_code stress covers every supported digit count"
    import crypto_otp_frame to O
    set digits to 1
    while digits <= 10
        set zeros to ""
        set index to 0
        while index < digits
            set zeros to zeros + "0"
            set index to index + 1
        end
        expect O.format_code(0, digits) to be zeros
        set padded to O.format_code(7, digits)
        expect length(padded) to be digits
        expect text.slice(padded, digits - 1, 1) to be "7"
        set text_padded to O.format_code("7", digits)
        expect length(text_padded) to be digits
        expect text.slice(text_padded, digits - 1, 1) to be "7"
        set digits to digits + 1
    end
    expect O.format_code(9999999999, 10) to be "9999999999"
end

test "dynamic_truncate bounds every digit count from one to ten"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set digest to O.hmac_sha1(secret, [0, 0, 0, 0, 0, 0, 0, 1])
    set digits to 1
    while digits <= 10
        set limit to 1
        set index to 0
        while index < digits
            set limit to limit * 10
            set index to index + 1
        end
        set value to O.dynamic_truncate(digest, digits)
        expect (value < limit) to be yes
        expect (value >= 0) to be yes
        expect length(O.format_code(value, digits)) to be digits
        set digits to digits + 1
    end
    expect O.dynamic_truncate([0, 0, 0, 0], 6) to be 0
    expect O.dynamic_truncate([127, 255, 255, 0], 6) to be 483392
end

test "numeric safe-integer boundaries are enforced without overflow"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set maximum to 9007199254740991
    set edge_code to O.hotp(secret, maximum)
    expect length(edge_code) to be 6
    expect O.verify_window(secret, edge_code, maximum, 0) to be yes
    expect O.verify_window_detail(secret, edge_code, maximum, 0).valid to be yes
    set caught to no
    try
        O.hotp(secret, maximum + 1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(secret, edge_code, maximum + 1, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    expect O.format_code(maximum, 6) to be "9007199254740991"
    expect length(O.format_code(maximum, 6)) to be 16
    expect O.verify_window_codes("123456", [maximum], 0) to be no
    set caught to no
    try
        O.format_code(maximum + 1, 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    expect length(O.format_code(maximum - 1, 6)) to be 16
end

test "malformed argument types and empty values raise catchable failures"
    import crypto_otp_frame to O
    set secret to bytes.from_text("12345678901234567890")
    set caught to no
    try
        O.hotp(secret, yes)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp(secret, 0, yes)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp(secret, 0, 6, yes)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp(nothing, 0)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.totp(secret, {})
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.totp(secret, 0, 0)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code([], 6)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.base32_encode(nothing)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.base32_decode(nothing)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.dynamic_truncate([0, 0, 0, 0], 0)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
    set caught to no
    try
        O.counter_steps({timestamp: 30}, -1, 0)
    catch error of Runtime failure
        set caught to yes
        expect contains(failure.message, "crypto_otp_frame:") to be yes
    end
    expect caught to be yes
end

test "all-digit secrets verify plain and separated codes without ambiguity"
    import crypto_otp_frame to O
    set raw_secret to "123456"
    set raw_code to O.hotp(raw_secret, 1)
    set raw_separated to text.slice(raw_code, 0, 3) + "-" + text.slice(raw_code, 3, 3)
    expect O.verify_window(raw_secret, raw_code, 1, 0) to be yes
    expect O.verify_window(raw_secret, raw_separated, 1, 0) to be yes
    expect O.verify_window_detail(raw_secret, raw_separated, 1, 0).valid to be yes
    set base32_secret to "23456723"
    set base32_code to O.hotp(base32_secret, 5)
    set base32_separated to text.slice(base32_code, 0, 3) + " " + text.slice(base32_code, 3, 3)
    expect O.verify_window(base32_secret, base32_code, 5, 0) to be yes
    expect O.verify_window(base32_secret, base32_separated, 5, 0) to be yes
    expect O.verify_window_detail(base32_secret, base32_separated, 5, 0).valid to be yes
    expect O.verify_window("123456", "234-567", 1, 0) to be no
end

test "numeric window helpers reject unsafe and negative counters"
    import crypto_otp_frame to O
    set maximum to 9007199254740991
    expect O.counter_within_window(maximum, maximum, 0) to be yes
    expect O.counter_within_window(maximum - 1, maximum, 1) to be yes
    set overflow to maximum + 1
    set caught to no
    try
        O.verify_window(maximum, maximum, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.counter_within_window(overflow, maximum, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.counter_within_window(-5, -7, 2)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(overflow, maximum, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(-1, 0, 1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(5, 7, 2, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(5, 7, 2, {window: 0})
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "oversized codes and period strings are rejected before normalization"
    import crypto_otp_frame to O
    set oversized to ""
    set index to 0
    while index < 4096
        set oversized to oversized + "1"
        set index to index + 1
    end
    set caught to no
    try
        O.verify_window("123456", oversized, 1, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.format_code(oversized, 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window(oversized, ["123456"], 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period("otpauth://totp/a?period=" + oversized)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.parse_period(oversized)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set whitespace to ""
    set index to 0
    while index < 300
        set whitespace to whitespace + " "
        set index to index + 1
    end
    set caught to no
    try
        O.format_code(whitespace + "1" + whitespace, 6)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "oversized base32 secrets and URI labels are rejected before encoding"
    import crypto_otp_frame to O
    set oversized_secret to ""
    set index to 0
    while index < 8192
        set oversized_secret to oversized_secret + "A"
        set index to index + 1
    end
    set caught to no
    try
        O.base32_decode(oversized_secret)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp(oversized_secret, 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.otpauth_uri(oversized_secret, "alice@example.com", "ACME")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set oversized_label to ""
    set index to 0
    while index < 2048
        set oversized_label to oversized_label + "a"
        set index to index + 1
    end
    set caught to no
    try
        O.otpauth_uri("JBSWY3DPEHPK3PXP", oversized_label, "ACME")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "base32 decoding rejects non-ASCII case-folding lookalikes"
    import crypto_otp_frame to O
    expect O.base32_decode("IY") to be [70]
    set caught to no
    try
        O.base32_decode("ıY")
    catch error
        set caught to yes
    end
    expect caught to be yes
    expect O.hotp("ıY", 0) to be "182272"
    expect O.hotp(bytes.from_text("ıY"), 0) to be "182272"
    expect O.hotp("base32:IY", 0) to be "918950"
    expect O.hotp("raw:password", 0) to be "514934"
    expect O.hotp("raw:hex:3132", 0) to be "333075"
    set caught to no
    try
        O.hotp("IY", 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp("password", 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp("hello", 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.hotp("raw:", 0)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "batch code verification honors digits and rejects policy options"
    import crypto_otp_frame to O
    expect O.verify_window_codes("12345678", ["12345678"], 0, {digits: 8}) to be yes
    expect O.verify_window_codes("123456", ["123456"], 0, {digits: 8}) to be no
    expect O.verify_window_codes("12345678", ["12345678"], 0, nothing, 8) to be yes
    expect O.verify_codes("12345678", ["12345678"], 0, {digits: 8}) to be yes
    set caught to no
    try
        O.verify_window_codes("12345678", ["12345678"], 0, {digits: 8, algorithm: "SHA256"})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window_codes("12345678", ["12345678"], 0, {window: 1})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        O.verify_window_codes("12345678", ["12345678"], 0, {digits: 8}, 8)
    catch error
        set caught to yes
    end
    expect caught to be yes
    expect O.verify_window_codes("12345678", ["12345678"], nothing, {digits: 8}) to be yes
    set invalid_counters to [-1, "garbage", {}, 1, 9007199254740992]
    set index to 0
    while index < length(invalid_counters)
        set caught to no
        try
            O.verify_window_codes("12345678", ["12345678"], invalid_counters[index], {digits: 8})
        catch error
            set caught to yes
        end
        expect caught to be yes
        set index to index + 1
    end
end

test "numeric batch code lists are not mistaken for reversed byte secrets"
    import crypto_otp_frame to O
    expect O.verify_window_codes("1", [13], 0, {digits: 1}) to be no
    expect O.verify_window_codes("13", [13], 0, {digits: 2}) to be yes
    expect O.verify_window_codes("13", [13, 14], 0, {digits: 2}) to be yes
    expect O.verify_window_codes("15", [13, 14], 0, {digits: 2}) to be no
    expect O.verify_window_codes("287082", ["287082"], 0) to be yes
    expect O.verify_window_codes("12345678", ["12345678"], 0) to be no
    set long_code to ""
    set index to 0
    while index < 64
        set long_code to long_code + "1"
        set index to index + 1
    end
    expect O.verify_window_codes(long_code, [long_code], 0) to be no
    set caught to no
    try
        O.verify_window_codes(long_code, [long_code], 0, {digits: 64})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set long_list to []
    set index to 0
    while index < 11
        set long_list to push(long_list, 13)
        set index to index + 1
    end
    set caught to no
    try
        O.verify_window_codes("13", long_list, 0, {digits: 2})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set secret to bytes.from_text("12345678901234567890")
    expect O.verify_window(secret, "287082", 1, 0) to be yes
    set record_cases to [
        ["287082", {secret: secret}],
        ["287082", {codes: ["287082"]}],
        ["287082", {expected: ["287082"]}],
        ["287082", secret],
        ["287082", long_list]
    ]
    set index to 0
    while index < length(record_cases)
        set caught to no
        try
            O.verify_window(record_cases[index][0], record_cases[index][1], 1, 0)
        catch error
            set caught to yes
        end
        expect caught to be yes
        set index to index + 1
    end
    set short_secret to [1, 2, 3, 4, 5, 6]
    expect O.verify_window(short_secret, O.hotp(short_secret, 0), 0, 0) to be yes
end

test "parse_period treats queryless URIs as absent and skips invalid UTF-8 keys"
    import crypto_otp_frame to O
    expect O.parse_period("otpauth://totp/ACME:alice") to be 30
    expect O.parse_period("otpauth://totp/ACME:alice?secret=JBSWY3DPEHPK3PXP") to be 30
    expect O.parse_period("?%FF=1&period=45") to be 45
    expect O.parse_period("otpauth://totp/a?%FF=1&period=45") to be 45
    expect O.parse_period("otpauth://totp/a#frag") to be 30
end

test "hardening: alias conflicts and exact counter floor division are rejected or exact"
    import crypto_otp_frame to O
    set secret to "JBSWY3DPEHPK3PXP"
    set maximum to 9007199254740991
    expect O.counter_steps(maximum, 2, 0) to be 4503599627370495
    expect O.counter_steps(maximum, 3, 0) to be 3002399751580330
    expect O.counter_steps(maximum, 604800, 0) to be 14892855910
    set conflicts to [
        {type: "totp", kind: "hotp"},
        {secret: secret, issuer: "ACME", account: "alice", name: "bob"},
        {account: "alice", name: "bob", issuer: "ACME"}
    ]
    set index to 0
    while index < length(conflicts)
        set caught to no
        try
            if index is 0 then
                O.otpauth_uri(secret, "alice", "ACME", conflicts[index])
            else if index is 1 then
                O.otpauth_uri(conflicts[index])
            else
                O.otpauth_uri(secret, conflicts[index], "ACME")
            end
        catch error
            set caught to yes
        end
        expect caught to be yes
        set index to index + 1
    end
    set invalid_period to [{period: 60, uri: "otpauth://totp/a?period=30"}, {period: 60, query: "period=45"}]
    set index to 0
    while index < length(invalid_period)
        set caught to no
        try
            O.parse_period(invalid_period[index])
        catch error
            set caught to yes
        end
        expect caught to be yes
        set index to index + 1
    end
    set bad_counter to [{counter: 1, timestamp: 30}, {step: 1, t0: 500}]
    set index to 0
    while index < length(bad_counter)
        set caught to no
        try
            O.verify_window(bytes.from_text("12345678901234567890"), "287082", bad_counter[index], 0)
        catch error
            set caught to yes
        end
        expect caught to be yes
        set index to index + 1
    end
end
