// Hardening coverage for data_crc32_checksum: ambiguous expected-text
// parsing, leading-zero widths, decimal byte values, state algorithm
// overrides, argument-order normalization, and sanitized errors.

test "crc32_verify parses all-digit expected text as decimal only"
    import data_crc32_checksum to C
    set data to [120, 120, 29, 240, 161]
    expect C.crc32_ieee(data) to be 10000000
    expect C.crc32_verify(data, "10000000") to be yes
    expect C.crc32_verify(data, to_text(C.crc32_ieee(data))) to be yes
    set other to [120, 188, 204, 209, 167]
    expect C.crc32_ieee(other) to be 268435456
    expect C.crc32_verify(other, "10000000") to be no
    expect C.crc32_verify(other, 10000000) to be no
    expect C.crc32_verify(other, "0x10000000") to be yes
    expect C.crc32_verify(other, 268435456) to be yes
    expect C.crc32_verify("😀", "88978756") to be yes
    expect C.crc32_verify("😀", to_text(C.crc32_ieee("😀"))) to be yes
end
test "crc32_verify requires explicit hex for all-digit hexadecimal output"
    import data_crc32_checksum to C
    expect C.crc32_hex("an") to be "97350446"
    expect C.crc32_verify("an", "97350446") to be no
    expect C.crc32_verify("an", "0x97350446") to be yes
    expect C.crc32_verify("an", 2536834118) to be yes
    expect C.crc32_verify("an", "97350447") to be no
    expect C.crc32_verify("123456789", "cbf43926") to be yes
end
test "crc32_verify validates data before parsing an unparseable checksum"
    import data_crc32_checksum to C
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
    import data_crc32_checksum to C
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
    set good to {algorithm: "ieee", value: 0, length: decimal.from_number(3)}
    set updated to C.crc32_update(good, "abc")
    expect updated.length to be 6
    expect C.crc32_final(updated) to be C.crc32_ieee("abc")
end
test "crc32_verify keeps bare hexadecimal text when it contains a-f"
    import data_crc32_checksum to C
    expect C.crc32_verify("123456789", "cbf43926") to be yes
    expect C.crc32_verify("123456789", "CBF43926") to be yes
    expect C.crc32_verify("123456789", "0xcbf43926") to be yes
    expect C.crc32_verify("123456789", "0x0000CBF43926") to be yes
    expect C.crc32_verify("123456789", "cbf43927") to be no
end
test "crc32_verify strips leading zeros before applying numeric caps"
    import data_crc32_checksum to C
    expect C.crc32_verify("", "0") to be yes
    expect C.crc32_verify("", "00") to be yes
    expect C.crc32_verify("", "00000000000") to be yes
    expect C.crc32_verify("", "0x000000000") to be yes
    expect C.crc32_verify("123456789", "0003421780262") to be yes
    expect C.crc32_verify("", "99999999999") to be no
    expect C.crc32_verify("", "0x100000000") to be no
    expect C.crc32_verify("", "0x0000000001") to be no
end
test "crc32 byte lists accept whole decimal values"
    import data_crc32_checksum to C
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
    import data_crc32_checksum to C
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
    import data_crc32_checksum to C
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
test "crc32_update caps state length to the safe integer range"
    import data_crc32_checksum to C
    set max_length to 9007199254740991
    set at_limit to {algorithm: "ieee", value: 0, length: max_length}
    set same to C.crc32_update(at_limit, "", nothing)
    expect same.length to be max_length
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
    set good to {algorithm: "ieee", value: 0, length: decimal.from_number(3)}
    expect C.crc32_update(good, "abc").length to be 6
end
test "crc32_hex accepts the style and algorithm in either text position"
    import data_crc32_checksum to C
    expect C.crc32_hex("123456789", "castagnoli", "upper") to be "E3069283"
    expect C.crc32_hex("123456789", "upper", "castagnoli") to be "E3069283"
    expect C.crc32_hex("123456789", "upper", "uppercase") to be "CBF43926"
    expect C.crc32_hex("123456789", "uppercase", "ieee") to be "CBF43926"
end
test "unknown algorithm errors do not echo untrusted text"
    import data_crc32_checksum to C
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
    import data_crc32_checksum to C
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
end
