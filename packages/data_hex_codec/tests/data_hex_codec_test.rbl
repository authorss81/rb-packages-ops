// Tests for the data_hex_codec package.
// Vectors cover RFC 4648 Base16, every byte value, both letter cases, malformed
// input, empty input, length arithmetic, and bounded round trips.
test "hex_encode writes two lowercase characters per byte"
    import data_hex_codec to H
    expect H.hex_encode("") to be ""
    expect H.hex_encode([]) to be ""
    expect H.hex_encode("abc") to be "616263"
    expect H.hex_encode([97, 98, 99]) to be "616263"
    expect H.hex_encode([0, 15, 16, 255]) to be "000f10ff"
    expect H.hex_encode([0, 1, 2, 253, 254, 255]) to be "000102fdfeff"
end
test "hex_encode handles UTF-8 text as its exact bytes"
    import data_hex_codec to H
    expect H.hex_encode("café") to be "636166c3a9"
    expect H.hex_encode([99, 97, 102, 195, 169]) to be "636166c3a9"
    expect H.hex_encode("😀") to be "f09f9880"
end
test "hex_encode_upper writes uppercase hexadecimal"
    import data_hex_codec to H
    expect H.hex_encode_upper("") to be ""
    expect H.hex_encode_upper([0, 15, 16, 255]) to be "000F10FF"
    expect H.hex_encode_upper("abc") to be "616263"
    expect H.hex_encode_upper("café") to be "636166C3A9"
end
test "hex_encode accepts style aliases and rejects unknown styles"
    import data_hex_codec to H
    expect H.hex_encode([0, 15, 255], "upper") to be "000FFF"
    expect H.hex_encode([0, 15, 255], "uppercase") to be "000FFF"
    expect H.hex_encode([0, 15, 255], yes) to be "000FFF"
    expect H.hex_encode([0, 15, 255], "lower") to be "000fff"
    expect H.hex_encode([0, 15, 255], no) to be "000fff"
    set caught to no
    try
        H.hex_encode([0], "title")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_encode([0], 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "hex_decode returns exact bytes for lowercase hexadecimal"
    import data_hex_codec to H
    expect H.hex_decode("") to be []
    expect H.hex_decode("00") to be [0]
    expect H.hex_decode("000f10ff") to be [0, 15, 16, 255]
    expect H.hex_decode("616263") to be [97, 98, 99]
    expect H.hex_decode("000102fdfeff") to be [0, 1, 2, 253, 254, 255]
end
test "hex_decode accepts uppercase and mixed-case hexadecimal"
    import data_hex_codec to H
    expect H.hex_decode("DEADBEEF") to be [222, 173, 190, 239]
    expect H.hex_decode("DeAdBeEf") to be [222, 173, 190, 239]
    expect H.hex_decode("636166C3A9") to be [99, 97, 102, 195, 169]
end
test "hex_decode_upper requires uppercase letters"
    import data_hex_codec to H
    expect H.hex_decode_upper("") to be []
    expect H.hex_decode_upper("DEADBEEF") to be [222, 173, 190, 239]
    expect H.hex_decode_upper("000F10FF") to be [0, 15, 16, 255]
    set caught to no
    try
        H.hex_decode_upper("deadbeef")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_decode_upper("DeadBeef")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "hex decode can return text when explicitly requested"
    import data_hex_codec to H
    expect H.hex_decode("616263", "text") to be "abc"
    expect H.hex_decode("636166c3a9", "string") to be "café"
    expect H.hex_decode("616263", "bytes") to be [97, 98, 99]
    expect H.hex_decode_upper("DEADBEEF", "bytes") to be [222, 173, 190, 239]
    set caught to no
    try
        H.hex_decode("ff", "text")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_decode("616263", "records")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "every byte value round trips individually and as a full table"
    import data_hex_codec to H
    set data to []
    set value to 0
    while value <= 255
        set data to push(data, value)
        set encoded to H.hex_encode([value])
        expect length(encoded) to be 2
        expect H.hex_decode(encoded) to be [value]
        expect H.hex_decode_upper(H.hex_encode_upper([value])) to be [value]
        set value to value + 1
    end
    expect H.hex_decode(H.hex_encode(data)) to be data
    expect H.hex_decode_upper(H.hex_encode_upper(data)) to be data
end
test "empty input distinguishes valid empty from invalid text"
    import data_hex_codec to H
    expect H.hex_decode(H.hex_encode([])) to be []
    expect H.hex_decode(H.hex_encode("")) to be []
    expect H.hex_is_valid("") to be yes
    expect H.hex_encoded_len(0) to be 0
end
test "hex_is_valid accepts even hexadecimal text in either case"
    import data_hex_codec to H
    expect H.hex_is_valid("") to be yes
    expect H.hex_is_valid("00") to be yes
    expect H.hex_is_valid("DEADBEEF") to be yes
    expect H.hex_is_valid("deadbeef") to be yes
    expect H.hex_is_valid("0123456789abcdefABCDEF") to be yes
end
test "hex_is_valid rejects odd length, non-hex, and whitespace"
    import data_hex_codec to H
    expect H.hex_is_valid("0g") to be no
    expect H.hex_is_valid("abc") to be no
    expect H.hex_is_valid(" 00") to be no
    expect H.hex_is_valid("00 ") to be no
    expect H.hex_is_valid("0 0") to be no
    expect H.hex_is_valid("00\t11") to be no
    expect H.hex_is_valid("00\n11") to be no
    expect H.hex_is_valid("0x12") to be no
    expect H.hex_is_valid("zz") to be no
    expect H.hex_is_valid(42) to be no
    expect H.hex_is_valid(nothing) to be no
end
test "hex_decode rejects odd-length input without partial output"
    import data_hex_codec to H
    set caught to no
    try
        H.hex_decode("f")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_decode("abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_decode_upper("F")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "hex_decode rejects non-hex characters at every position"
    import data_hex_codec to H
    set bad to ["0g", "g0", "zz", "0x", "x0", "0.", ".0", "0_", "_0", "0@", "@0", "0é", "é0"]
    for each value in bad
        set caught to no
        try
            H.hex_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "hex_decode rejects embedded, leading, and trailing whitespace"
    import data_hex_codec to H
    set bad to [" 00", "00 ", "0 0", "00\t11", "00\n11", "00\r11", "00\u000B11", "00\u000C11"]
    for each value in bad
        set caught to no
        try
            H.hex_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        expect H.hex_is_valid(value) to be no
    end
end
test "hex decoders reject non-text input"
    import data_hex_codec to H
    set caught to no
    try
        H.hex_decode(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_decode(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_decode_upper([68, 69])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "hex encoders reject malformed byte lists and non-byte input"
    import data_hex_codec to H
    set bad to [[-1], [256], [1.5], ["a"], [nothing], [yes], 42, nothing]
    for each value in bad
        set caught to no
        try
            H.hex_encode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "hex_encoded_len returns exactly twice the byte count"
    import data_hex_codec to H
    expect H.hex_encoded_len(0) to be 0
    expect H.hex_encoded_len(1) to be 2
    expect H.hex_encoded_len(2) to be 4
    expect H.hex_encoded_len(255) to be 510
    expect H.hex_encoded_len(4096) to be 8192
    expect H.hex_encoded_len(1048576) to be 2097152
    expect H.hex_encoded_len(16777217) to be 33554434
    expect H.hex_encoded_len(20000000) to be 40000000
    expect H.hex_encoded_len(4503599627370495) to be 9007199254740990
end
test "hex_encoded_len rejects negative, fractional, and overflowing sizes"
    import data_hex_codec to H
    set bad to [-1, -255, 1.5, 2.25, 4503599627370496, 9007199254740992, 1.0e300]
    for each value in bad
        set caught to no
        try
            H.hex_encoded_len(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        H.hex_encoded_len(decimal.from_text("-1"))
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_encoded_len(decimal.from_text("4503599627370496"))
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        H.hex_encoded_len("8")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "hex_encoded_len accepts exact whole-number decimals"
    import data_hex_codec to H
    expect H.hex_encoded_len(decimal.from_text("0")) to be 0
    expect H.hex_encoded_len(decimal.from_text("8")) to be 16
    expect H.hex_encoded_len(decimal.from_text("16777216")) to be 33554432
    expect H.hex_encoded_len(decimal.from_text("20000000")) to be 40000000
end
test "hex round trips a longer non-repeating payload"
    import data_hex_codec to H
    set data to []
    set state to 24681357
    set index to 0
    while index < 2048
        set state to (state * 65537 + 12345) % 2147483647
        set data to push(data, state % 256)
        set index to index + 1
    end
    set encoded to H.hex_encode(data)
    expect length(encoded) to be 4096
    expect H.hex_decode(encoded) to be data
    set upper to H.hex_encode_upper(data)
    expect length(upper) to be 4096
    expect H.hex_decode_upper(upper) to be data
end
test "hex round trip preserves leading, trailing, and repeated zero bytes"
    import data_hex_codec to H
    set samples to [[0], [0, 0, 0], [0, 1, 0, 2, 0], [255, 255, 255], [0, 255, 0, 255]]
    for each sample in samples
        set encoded to H.hex_encode(sample)
        expect length(encoded) to be length(sample) * 2
        expect H.hex_decode(encoded) to be sample
    end
end
