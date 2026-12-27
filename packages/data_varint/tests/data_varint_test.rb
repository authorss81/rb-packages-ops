test "encode_uvarint writes the canonical one-byte values"
    import data_varint to V
    expect V.encode_uvarint(0) to be [0]
    expect V.encode_uvarint(1) to be [1]
    expect V.encode_uvarint(127) to be [127]
end
test "encode_uvarint writes LEB128 multi-byte values"
    import data_varint to V
    expect V.encode_uvarint(128) to be [128, 1]
    expect V.encode_uvarint(255) to be [255, 1]
    expect V.encode_uvarint(300) to be [172, 2]
    expect V.encode_uvarint(16383) to be [255, 127]
    expect V.encode_uvarint(16384) to be [128, 128, 1]
    expect V.encode_uvarint(4294967295) to be [255, 255, 255, 255, 15]
    expect V.encode_uvarint(4294967296) to be [128, 128, 128, 128, 16]
end
test "decode_uvarint reads canonical one-byte values"
    import data_varint to V
    expect V.decode_uvarint([0]) to be 0
    expect V.decode_uvarint([1]) to be 1
    expect V.decode_uvarint([127]) to be 127
end
test "decode_uvarint reads LEB128 multi-byte values"
    import data_varint to V
    expect V.decode_uvarint([128, 1]) to be 128
    expect V.decode_uvarint([255, 1]) to be 255
    expect V.decode_uvarint([172, 2]) to be 300
    expect V.decode_uvarint([255, 127]) to be 16383
    expect V.decode_uvarint([128, 128, 1]) to be 16384
    expect V.decode_uvarint([255, 255, 255, 255, 15]) to be 4294967295
    expect V.decode_uvarint([128, 128, 128, 128, 16]) to be 4294967296
end
test "uvarint round trips across byte boundaries"
    import data_varint to V
    set values to [0, 1, 2, 126, 127, 128, 129, 255, 256, 16383, 16384, 2097151, 2097152, 268435455, 268435456]
    for each value in values
        set encoded to V.encode_uvarint(value)
        expect V.decode_uvarint(encoded) to be value
        expect length(encoded) to be V.varint_size(value)
    end
end
test "encode_svarint applies ZigZag mapping"
    import data_varint to V
    expect V.encode_svarint(0) to be [0]
    expect V.encode_svarint(-1) to be [1]
    expect V.encode_svarint(1) to be [2]
    expect V.encode_svarint(-2) to be [3]
    expect V.encode_svarint(2) to be [4]
    expect V.encode_svarint(-3) to be [5]
    expect V.encode_svarint(2147483647) to be [254, 255, 255, 255, 15]
    expect V.encode_svarint(-2147483648) to be [255, 255, 255, 255, 15]
end
test "decode_svarint reverses ZigZag mapping"
    import data_varint to V
    expect V.decode_svarint([0]) to be 0
    expect V.decode_svarint([1]) to be -1
    expect V.decode_svarint([2]) to be 1
    expect V.decode_svarint([3]) to be -2
    expect V.decode_svarint([4]) to be 2
    expect V.decode_svarint([5]) to be -3
    expect V.decode_svarint([254, 255, 255, 255, 15]) to be 2147483647
    expect V.decode_svarint([255, 255, 255, 255, 15]) to be -2147483648
end
test "signed varints round trip across the full range"
    import data_varint to V
    set values to [0, -1, 1, -2, 2, -63, 63, -64, 64, -65, 65, -8192, 8192, -2147483648, 2147483647]
    for each value in values
        set encoded to V.encode_svarint(value)
        expect V.decode_svarint(encoded) to be value
        expect length(encoded) to be V.varint_size(value, yes)
    end
end
test "varint_size reports the encoded byte count"
    import data_varint to V
    expect V.varint_size(0) to be 1
    expect V.varint_size(127) to be 1
    expect V.varint_size(128) to be 2
    expect V.varint_size(16383) to be 2
    expect V.varint_size(16384) to be 3
    expect V.varint_size(2097151) to be 3
    expect V.varint_size(2097152) to be 4
    expect V.varint_size(4294967295) to be 5
    expect V.varint_size(-1) to be 1
    expect V.varint_size(-64) to be 1
    expect V.varint_size(-65) to be 2
    expect V.varint_size(64, yes) to be 2
    expect V.varint_size(64, no) to be 1
end
test "decode functions accept text as UTF-8 bytes with byte offsets"
    import data_varint to V
    expect V.decode_uvarint("A") to be 65
    expect V.decode_svarint("A") to be -33
    // "éA" is UTF-8 [195, 169, 65], so the varint spans all three bytes.
    expect V.decode_uvarint("éA") to be 1070275
    expect V.decode_svarint("éA") to be -535138
    set at_middle to V.decode_uvarint_at("éA", 1)
    expect at_middle.value to be 8361
    expect at_middle.next to be 3
    expect at_middle.size to be 2
    expect V.decode_uvarint("éA", 2) to be 65
    expect V.decode_uvarint_at("Aé", 0).next to be 1
    set caught to no
    set message to ""
    try
        V.decode_uvarint("Aé", 1)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: data ends before the varint is complete") to be yes
end
test "decode functions expose the next offset and size with trailing bytes"
    import data_varint to V
    set first to V.decode_uvarint_at([172, 2, 7], 0)
    expect first.value to be 300
    expect first.next to be 2
    expect first.size to be 2
    set second to V.decode_uvarint_at([172, 2, 7], first.next)
    expect second.value to be 7
    expect second.next to be 3
    expect second.size to be 1
    expect V.decode_uvarint([9, 172, 2], 1) to be 300
end
test "64-bit boundary values use exact decimals"
    import data_varint to V
    set max_u64 to decimal.from_text("18446744073709551615")
    set max_encoded to V.encode_uvarint(max_u64)
    expect length(max_encoded) to be 10
    expect max_encoded to be [255, 255, 255, 255, 255, 255, 255, 255, 255, 1]
    expect decimal.to_text(V.decode_uvarint(max_encoded)) to be "18446744073709551615"
    expect V.varint_size(max_u64) to be 10
    set min_i64 to decimal.from_text("-9223372036854775808")
    set min_encoded to V.encode_svarint(min_i64)
    expect min_encoded to be max_encoded
    expect decimal.to_text(V.decode_svarint(min_encoded)) to be "-9223372036854775808"
    set max_i64 to decimal.from_text("9223372036854775807")
    expect decimal.to_text(V.decode_svarint(V.encode_svarint(max_i64))) to be "9223372036854775807"
end
test "encode rejects negative unsigned values and fractional values"
    import data_varint to V
    set caught to no
    set message to ""
    try
        V.encode_uvarint(-1)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: value must not be negative") to be yes
    set caught to no
    set message to ""
    try
        V.encode_uvarint(1.5)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: value must be a whole number") to be yes
end
test "encode rejects unsafe numbers and accepts exact decimal and text values"
    import data_varint to V
    set caught to no
    set message to ""
    try
        V.encode_uvarint(9007199254740993)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: value must be a safe whole number") to be yes
    set caught to no
    set message to ""
    try
        V.encode_svarint(1e300)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "safe whole number") to be yes
    expect V.encode_uvarint(decimal.from_text("9007199254740993")) to be [129, 128, 128, 128, 128, 128, 128, 16]
    expect V.encode_uvarint("9007199254740993") to be [129, 128, 128, 128, 128, 128, 128, 16]
    expect decimal.to_text(V.decode_uvarint(V.encode_uvarint("18446744073709551615"))) to be "18446744073709551615"
    expect V.varint_size("9007199254740993") to be 8
    set caught to no
    set message to ""
    try
        V.encode_uvarint("12345678901234567890123456789012345678901234567890123456789012345")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "at most 64 characters") to be yes
    set caught to no
    set message to ""
    try
        V.encode_uvarint("not-a-number")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: value must be a decimal whole number") to be yes
end
test "non-finite constructions fail closed and huge finite inputs get typed errors"
    import data_varint to V
    set attempts to ["nan_text", "inf_text", "neg_inf_text", "mul_overflow", "div_zero", "zero_div_zero", "literal_overflow"]
    set handled to 0
    for each kind in attempts
        set probe to nothing
        set made to no
        try
            if kind is "nan_text" then
                set probe to to_number("NaN")
            else if kind is "inf_text" then
                set probe to to_number("Infinity")
            else if kind is "neg_inf_text" then
                set probe to to_number("-Infinity")
            else if kind is "mul_overflow" then
                set probe to 1.7976931348623157e308 * 2
            else if kind is "div_zero" then
                set probe to 1.0 / 0.0
            else if kind is "zero_div_zero" then
                set probe to 0.0 / 0.0
            else
                set probe to 1e999
            end
            set made to yes
        catch error of Runtime failure
            set handled to handled + 1
        end
        if made then
            set caught to no
            try
                set ignored to V.encode_uvarint(probe)
            catch error of Runtime failure
                if contains(failure.message, "data_varint: value must be a finite whole number") then
                    set caught to yes
                end
            end
            expect caught to be yes
            set handled to handled + 1
        end
    end
    expect handled to be length(attempts)
    set caught to no
    set message to ""
    try
        set ignored to V.encode_uvarint(1e308)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: value must be a safe whole number") to be yes
    set caught to no
    set message to ""
    try
        set ignored to V.encode_svarint(0 - 1e308)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: value must be a safe whole number") to be yes
end
test "encode rejects values beyond the 64-bit range"
    import data_varint to V
    set caught to no
    set message to ""
    try
        V.encode_uvarint(decimal.from_text("18446744073709551616"))
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: value does not fit in 64 unsigned bits") to be yes
    set caught to no
    set message to ""
    try
        V.encode_svarint(decimal.from_text("9223372036854775808"))
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "larger than the signed 64-bit maximum") to be yes
    set caught to no
    set message to ""
    try
        V.encode_svarint(decimal.from_text("-9223372036854775809"))
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "smaller than the signed 64-bit minimum") to be yes
end
test "decode rejects truncated, oversized, malformed, and non-canonical inputs"
    import data_varint to V
    set caught to no
    set message to ""
    try
        V.decode_uvarint([])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: data ends before the varint begins") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([128])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: data ends before the varint is complete") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([255, 255, 255, 255, 255, 255, 255, 255, 255, 2])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: varint does not fit in 64 unsigned bits") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([1, 2, 3], -1)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: offset must not be negative") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([1, 2, 3], 3)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: data ends before the varint begins") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([128, 0])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: varint is not minimally encoded (canonical LEB128 required)") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([255, 255, 255, 255, 255, 255, 255, 255, 255, 0])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "canonical LEB128") to be yes
    set caught to no
    set message to ""
    try
        V.decode_svarint([128, 0])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "canonical LEB128") to be yes
end
test "decode rejects invalid byte lists and offsets with specific errors"
    import data_varint to V
    set caught to no
    set message to ""
    try
        V.decode_uvarint([256])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: byte at index 0 must be a whole number from 0 to 255") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([-1])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "byte at index 0") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([1.5])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "byte at index 0") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint(["A"])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "byte at index 0") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([1], 0.5)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: offset must be a whole number") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint([1], decimal.from_text("0"))
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: offset must be a number") to be yes
    set caught to no
    set message to ""
    try
        V.decode_uvarint(17)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: data must be text or a list of byte values") to be yes
end
test "decode validates only accessed bytes and enforces bounded inputs"
    import data_varint to V
    set input to [1, 999, "x"]
    set snapshot to [1, 999, "x"]
    set decoded to V.decode_uvarint_at(input, 0)
    expect decoded.value to be 1
    expect decoded.next to be 1
    expect input to be snapshot
    set caught to no
    set message to ""
    try
        V.decode_uvarint([1, 999], 1)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "byte at index 1") to be yes
    set big to []
    set index to 0
    while index < 65536
        append("big", 0)
        set index to index + 1
    end
    append("big", 5)
    set caught to no
    set message to ""
    try
        V.decode_uvarint(big)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "at most 65536 bytes") to be yes
    set big_text to "A"
    while length(big_text) <= 65536
        set big_text to big_text + big_text
    end
    set caught to no
    set message to ""
    try
        V.decode_uvarint(big_text)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "at most 65536 characters") to be yes
end
test "varint_size also measures an already encoded byte list"
    import data_varint to V
    expect V.varint_size(V.encode_uvarint(300)) to be 2
    expect V.varint_size([]) to be 0
    expect V.varint_size([172, 2]) to be 2
    set caught to no
    set message to ""
    try
        V.varint_size([999, "x"])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: byte at index 0 must be a whole number from 0 to 255") to be yes
    set caught to no
    set message to ""
    try
        V.varint_size([128])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: data ends before the varint is complete") to be yes
    set caught to no
    set message to ""
    try
        V.varint_size([128, 0])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "canonical LEB128") to be yes
    set caught to no
    set message to ""
    try
        V.varint_size([172, 2, 7])
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: byte list must contain exactly one canonical varint") to be yes
    set caught to no
    set message to ""
    try
        V.varint_size(1, "yes")
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "data_varint: signed must be yes or no") to be yes
    set caught to no
    set message to ""
    try
        V.varint_size(9007199254740993)
    catch error of Runtime failure
        set caught to yes
        set message to failure.message
    end
    expect caught to be yes
    expect contains(message, "safe whole number") to be yes
end
