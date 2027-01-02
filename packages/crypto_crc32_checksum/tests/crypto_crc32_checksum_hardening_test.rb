// Hardening coverage for crypto_crc32_checksum: canonical expected-text
// parsing, leading-zero widths, decimal byte values, state algorithm
// overrides, argument-order normalization, and sanitized errors.
test "crc32_verify parses all-digit text as decimal and letter-bearing or 0x text as hex"
    import crypto_crc32_checksum to C
    set data to [120, 120, 29, 240, 161]
    expect C.crc32_ieee(data) to be 10000000
    expect C.crc32_verify(data, "10000000") to be yes
    expect C.crc32_verify(data, 10000000) to be yes
    expect C.crc32_verify(data, "010000000") to be yes
    expect C.crc32_verify(data, to_text(C.crc32_ieee(data))) to be yes
    expect C.crc32_verify(data, "0x10000000") to be no
    set other to [120, 188, 204, 209, 167]
    expect C.crc32_ieee(other) to be 268435456
    expect C.crc32_verify(other, "10000000") to be no
    expect C.crc32_verify(other, 10000000) to be no
    expect C.crc32_verify(other, "0x10000000") to be yes
    expect C.crc32_verify(other, "268435456") to be yes
    expect C.crc32_verify(other, 268435456) to be yes
    expect C.crc32_verify("😀", "88978756") to be yes
    expect C.crc32_verify("😀", "088978756") to be yes
    expect C.crc32_verify("😀", "0x88978756") to be no
    expect C.crc32_verify("😀", to_text(C.crc32_ieee("😀"))) to be yes
end
test "crc32_verify requires 0x for digit-only hex output"
    import crypto_crc32_checksum to C
    expect C.crc32_hex("an") to be "97350446"
    expect C.crc32_verify("an", "97350446") to be no
    expect C.crc32_verify("an", "0x97350446") to be yes
    expect C.crc32_verify("an", "097350446") to be no
    expect C.crc32_verify("an", "2536834118") to be yes
    expect C.crc32_verify("an", 2536834118) to be yes
    expect C.crc32_verify("an", "0x97350447") to be no
    expect C.crc32_verify("123456789", "cbf43926") to be yes
end
test "crc32_verify validates data before parsing an unparseable checksum"
    import crypto_crc32_checksum to C
    set too_long to []
    set index to 0
    while index < 32769
        append("too_long", index % 256)
        set index to index + 1
    end
    set caught to no
    try
        C.crc32_verify(too_long, "not-a-checksum")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_verify({a: 1}, "not-a-checksum")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_verify([256], "not-a-checksum")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.crc32_verify("abc", "not-a-checksum") to be no
end
test "crc32_update rejects malformed state lengths"
    import crypto_crc32_checksum to C
    set bad_lengths to [[], -1, 1.5, "3", nothing, yes]
    for each bad in bad_lengths
        set state to {algorithm: "ieee", value: 0, length: bad}
        set caught to no
        try
            C.crc32_update(state, "abc")
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set good to C.crc32_init("ieee")
    set updated to C.crc32_update(good, "abc")
    expect updated.length to be 3
    expect C.crc32_final(updated) to be C.crc32_ieee("abc")
    set literal_caught to no
    try
        C.crc32_update({algorithm: "ieee", value: 0, length: decimal.from_number(3)}, "abc")
    catch problem
        set literal_caught to yes
    end
    expect literal_caught to be yes
end
test "crc32_update rejects malformed state records"
    import crypto_crc32_checksum to C
    set bad_states to [{value: 0}, {algorithm: "ieee"}, {algorithm: "ieee", value: 4294967296}, {algorithm: "sha999", value: 0}]
    for each bad in bad_states
        set caught to no
        try
            C.crc32_update(bad, "abc")
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        C.crc32_final({algorithm: "ieee"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "crc32_verify keeps bare hexadecimal text when it contains a-f"
    import crypto_crc32_checksum to C
    expect C.crc32_verify("123456789", "cbf43926") to be yes
    expect C.crc32_verify("123456789", "CBF43926") to be yes
    expect C.crc32_verify("123456789", "0xcbf43926") to be yes
    expect C.crc32_verify("123456789", "0x0000CBF43926") to be yes
    expect C.crc32_verify("123456789", "cbf43927") to be no
end
test "crc32_verify strips leading zeros before applying numeric caps"
    import crypto_crc32_checksum to C
    expect C.crc32_verify("", "0") to be yes
    expect C.crc32_verify("", "00") to be yes
    expect C.crc32_verify("", "00000000000") to be yes
    expect C.crc32_verify("", "0x000000000") to be yes
    expect C.crc32_verify("123456789", "0003421780262") to be yes
    expect C.crc32_verify("", "99999999999") to be no
    expect C.crc32_verify("", "0x100000000") to be no
    expect C.crc32_verify("", "0x0000000001") to be no
end
test "crc32_verify ignores malformed expected values without raising"
    import crypto_crc32_checksum to C
    set bad to ["", "   ", "0x", "0xZZ", "not-a-checksum", "-1", "1.5", nothing, yes, {value: 1}]
    for each value in bad
        expect C.crc32_verify("abc", value) to be no
    end
    expect C.crc32_verify("abc", "352441c2") to be yes
end
test "crc32 byte lists accept whole decimal values"
    import crypto_crc32_checksum to C
    set decimal_byte to decimal.from_number(65)
    expect C.crc32_ieee([decimal_byte]) to be C.crc32_ieee([65])
    expect C.crc32_castagnoli([decimal_byte, decimal.from_number(255)]) to be C.crc32_castagnoli([65, 255])
    expect C.crc32_hex([decimal_byte]) to be C.crc32_hex([65])
    set bad to [decimal.from_number(256), decimal.from_number(-1), decimal.from_number(1.5)]
    for each value in bad
        set caught to no
        try
            C.crc32_ieee([value])
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "crc32_update state records honor a third-argument algorithm override"
    import crypto_crc32_checksum to C
    set state to C.crc32_init("ieee")
    set castagnoli to C.crc32_update(state, "123456789", "castagnoli")
    expect castagnoli.algorithm to be "castagnoli"
    expect castagnoli.length to be 9
    expect C.crc32_final(castagnoli) to be C.crc32_castagnoli("123456789")
    set aliased to C.crc32_update(state, "123456789", "crc32c")
    expect aliased.algorithm to be "castagnoli"
    expect C.crc32_final(aliased) to be C.crc32_castagnoli("123456789")
    set ieee to C.crc32_update(state, "123456789", nothing)
    expect ieee.algorithm to be "ieee"
    expect C.crc32_final(ieee) to be C.crc32_ieee("123456789")
    set caught to no
    try
        C.crc32_update(state, "abc", "not-an-algorithm")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(state, "abc", 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "crc32_update rejects an algorithm override on a non-empty state"
    import crypto_crc32_checksum to C
    set state to C.crc32_update(C.crc32_init("ieee"), "abc")
    expect C.crc32_final(state) to be C.crc32_ieee("abc")
    set caught to no
    try
        C.crc32_update(state, "def", "castagnoli")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(state, "", "crc32c")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set same to C.crc32_update(state, "def", "ieee")
    expect same.algorithm to be "ieee"
    expect same.length to be 6
    expect C.crc32_final(same) to be C.crc32_ieee("abcdef")
    set empty_override to C.crc32_update(C.crc32_init("ieee"), "", "castagnoli")
    expect empty_override.algorithm to be "castagnoli"
    expect empty_override.length to be 0
    expect C.crc32_final(empty_override) to be 0
    set nonempty_override to C.crc32_update(C.crc32_init("ieee"), "abc", "castagnoli")
    expect nonempty_override.algorithm to be "castagnoli"
    expect C.crc32_final(nonempty_override) to be C.crc32_castagnoli("abc")
end
test "crc32_update rejects forged length metadata beyond issued state bounds"
    import crypto_crc32_checksum to C
    set max_length to 9007199254740991
    set at_limit to {algorithm: "ieee", value: 0, length: max_length}
    set caught to no
    try
        C.crc32_update(at_limit, "", nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(at_limit, "a", nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        set over to {algorithm: "ieee", value: 0, length: max_length + 1}
        C.crc32_update(over, "", nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set good to C.crc32_init("ieee")
    set updated to C.crc32_update(good, "abc")
    expect updated.length to be 3
    expect C.crc32_final(updated) to be C.crc32_ieee("abc")
end
test "crc32_hex accepts the style and algorithm in either text position"
    import crypto_crc32_checksum to C
    expect C.crc32_hex("123456789", "castagnoli", "upper") to be "E3069283"
    expect C.crc32_hex("123456789", "upper", "castagnoli") to be "E3069283"
    expect C.crc32_hex("123456789", "upper", "uppercase") to be "CBF43926"
    expect C.crc32_hex("123456789", "uppercase", "ieee") to be "CBF43926"
    expect C.crc32_hex("123456789", "upperhex", "crc32c") to be "E3069283"
end
test "unknown algorithm errors do not echo untrusted text"
    import crypto_crc32_checksum to C
    set caught to no
    set message to ""
    try
        C.crc32_hex("abc", "sha999\n\u001b[31m")
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "unknown CRC algorithm") to be yes
    expect text.contains(message, "sha999") to be no
    expect text.contains(message, "\u001b") to be no
end
test "over-long algorithm text is rejected without scanning it as a name"
    import crypto_crc32_checksum to C
    set parts to []
    set index to 0
    while index < 200
        append("parts", "a")
        set index to index + 1
    end
    set long_name to text.join(parts, "")
    set caught to no
    try
        C.crc32_hex("abc", long_name)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.verify_checksum("abc", 0, long_name)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "verify_checksum handles malformed FNV expectations without raising"
    import crypto_crc32_checksum to C
    set bad to ["", "   ", "0x", "0xZZ", "not-a-hex", nothing, yes, {value: 1}, -1, 1.5]
    for each value in bad
        expect C.verify_checksum("abc", value, "fnv1a_64") to be no
    end
    expect C.verify_checksum("abc", "e71fa2190541574b", "fnv1a_64") to be yes
    expect C.verify_checksum("abc", "0xe71fa2190541574b", "fnv1a_64") to be yes
end
test "verify_checksum validates data before an unparseable expectation for every algorithm"
    import crypto_crc32_checksum to C
    set too_long to []
    set index to 0
    while index < 32769
        append("too_long", index % 256)
        set index to index + 1
    end
    set algorithms to ["crc32", "crc32c", "adler32", "fnv1a_64"]
    set bad_data to [too_long, {a: 1}, [256], nothing]
    for each algorithm in algorithms
        for each value in bad_data
            set caught to no
            try
                C.verify_checksum(value, "not-a-checksum", algorithm)
            catch problem
                set caught to yes
            end
            expect caught to be yes
        end
    end
    expect C.verify_checksum("abc", "not-a-checksum", "fnv1a_64") to be no
end
test "verify_checksum rejects oversized FNV expectations without raising"
    import crypto_crc32_checksum to C
    set long_parts to []
    set index to 0
    while index < 1024
        append("long_parts", "9")
        set index to index + 1
    end
    set long_text to text.join(long_parts, "")
    expect length(long_text) to be 1024
    set text_values to [
        "999999999999999999999999999999999999999",
        "99999999999999999999",
        "18446744073709551616",
        "0000000000000000000000000000000000000000000000000000000000000000000000000000001",
        long_text
    ]
    for each value in text_values
        set caught to no
        set result to yes
        try
            set result to C.verify_checksum("abc", value, "fnv1a_64")
        catch problem
            set caught to yes
        end
        expect caught to be no
        expect result to be no
    end
    set numeric_values to [1e39, -1e39, 18446744073709551616, 1e20]
    for each value in numeric_values
        set caught to no
        set result to yes
        try
            set result to C.verify_checksum("abc", value, "fnv1a_64")
        catch problem
            set caught to yes
        end
        expect caught to be no
        expect result to be no
    end
    expect C.verify_checksum("abc", "18446744073709551615", "fnv1a_64") to be no
    expect C.verify_checksum("abc", "18446744073709551616", "fnv1a_64") to be no
    expect C.verify_checksum("abc", "0x10000000000000000", "fnv1a_64") to be no
    expect C.verify_checksum("abc", "e71fa2190541574b", "fnv1a_64") to be yes
end
test "crc32_hex rejects duplicate initial and algorithm arguments"
    import crypto_crc32_checksum to C
    set caught to no
    try
        C.crc32_hex("abc", 1, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_hex("abc", "castagnoli", "crc32c")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.crc32_hex("abc", "upper", "uppercase") to be "352441C2"
    expect C.crc32_hex("abc", "castagnoli", "upper") to be "364B3FB7"
    expect C.crc32_hex("abc", "upper", "castagnoli") to be "364B3FB7"
end
test "over-long algorithm text is capped before trimming and lowercasing"
    import crypto_crc32_checksum to C
    set parts to []
    set index to 0
    while index < 65
        append("parts", " ")
        set index to index + 1
    end
    set padded to text.join(parts, "") + "ieee"
    set caught to no
    try
        C.crc32_hex("abc", padded)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.verify_checksum("abc", 0, padded)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_hex("abc", "ieee", padded)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "crc32_final rejects forged or malformed state records"
    import crypto_crc32_checksum to C
    set bad_states to [{algorithm: "sha999", value: 0, length: -1}, {algorithm: "ieee", value: 891568578, length: -1}, {value: 0}, {algorithm: "ieee", length: 0}, {algorithm: "ieee", value: 0}]
    set caught to 0
    for each state in bad_states
        try
            C.crc32_final(state)
        catch problem
            set caught to caught + 1
        end
    end
    expect caught to be 5
    expect C.crc32_final(C.crc32_update(C.crc32_init("ieee"), "abc")) to be C.crc32_ieee("abc")
    set literal_caught to no
    try
        C.crc32_final({algorithm: "ieee", value: 891568578, length: 3})
    catch problem
        set literal_caught to yes
    end
    expect literal_caught to be yes
end
test "hardening follow-up: wide records, hostile decimals, and prefixed fail-closed errors"
    import crypto_crc32_checksum to C
    set issued to C.crc32_update(C.crc32_init("castagnoli"), "abc")
    set names to ["algorithm", "value", "length", "token"]
    set values to [issued.algorithm, issued.value, issued.length, issued.token]
    set index to 0
    while index < 512
        set names to push(names, "extra_" + to_text(index))
        set values to push(values, index)
        set index to index + 1
    end
    set wide to collections.namedtuple(names, values)
    expect C.crc32_final(wide) to be C.crc32_castagnoli("abc")

    // Old public-formula token and missing token both fail with the package prefix.
    set bad_wide to collections.namedtuple(["algorithm", "value", "length"], ["castagnoli", issued.value, issued.length])
    set caught to 0
    set messages to []
    try
        C.crc32_final(bad_wide)
    catch error of Runtime problem
        set caught to caught + 1
        append("messages", to_text(problem))
    end
    try
        C.crc32_update(bad_wide, "def")
    catch error of Runtime problem
        set caught to caught + 1
        append("messages", to_text(problem))
    end
    expect caught to be 2
    for each item in messages
        expect text.contains(item, "crypto_crc32_checksum:") to be yes
    end

    // Hostile decimal magnitude/fraction values return no without raising.
    expect C.crc32_verify("abc", decimal.from_text("12345678901234567890123456789012345678")) to be no
    expect C.crc32_verify("abc", decimal.from_text("0.000000000000000001")) to be no
    expect C.verify_checksum("abc", decimal.from_text("-12345678901234567890123456789012345678"), "fnv1a_64") to be no
    set caught to no
    set message to ""
    try
        C.crc32_final_raw(decimal.from_text("1000000000000000000") * decimal.from_text("1000000000000000000"))
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem)
    end
    expect caught to be yes
    expect text.contains(message, "crypto_crc32_checksum:") to be yes
end
