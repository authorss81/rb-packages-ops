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
end
test "decode functions accept text as raw bytes"
    import data_varint to V
    expect V.decode_uvarint("A") to be 65
    expect V.decode_svarint("A") to be -33
end
test "decode functions expose the next offset and size"
    import data_varint to V
    set first to V.decode_uvarint_at([172, 2, 7], 0)
    expect first.value to be 300
    expect first.next to be 2
    expect first.size to be 2
    set second to V.decode_uvarint_at([172, 2, 7], first.next)
    expect second.value to be 7
    expect second.next to be 3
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
    try
        V.encode_uvarint(-1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        V.encode_uvarint(1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "encode rejects values beyond the 64-bit range"
    import data_varint to V
    set caught to no
    try
        V.encode_uvarint(decimal.from_text("18446744073709551616"))
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        V.encode_svarint(decimal.from_text("9223372036854775808"))
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        V.encode_svarint(decimal.from_text("-9223372036854775809"))
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "decode rejects truncated, oversized, and malformed inputs"
    import data_varint to V
    set caught to no
    try
        V.decode_uvarint([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        V.decode_uvarint([128])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        V.decode_uvarint([255, 255, 255, 255, 255, 255, 255, 255, 255, 2])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        V.decode_uvarint([1, 2, 3], -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "decode rejects byte lists with invalid entries"
    import data_varint to V
    set caught to no
    try
        V.decode_uvarint([256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        V.decode_uvarint([-1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        V.decode_uvarint([1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "varint_size also measures an already encoded byte list"
    import data_varint to V
    expect V.varint_size(V.encode_uvarint(300)) to be 2
    expect V.varint_size([]) to be 0
end
