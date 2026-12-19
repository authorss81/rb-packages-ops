// Tests for the crypto_base58 package.
// Vectors cover the Bitcoin Base58 alphabet, leading zero handling, Base58Check
// checksums, Bitcoin addresses, WIF keys, binary payloads, and malformed input.
test "base58_encode matches Bitcoin alphabet vectors"
    import crypto_base58 to C
    expect C.base58_encode("") to be ""
    expect C.base58_encode([]) to be ""
    expect C.base58_encode([0]) to be "1"
    expect C.base58_encode([0, 0]) to be "11"
    expect C.base58_encode([0, 0, 0, 1]) to be "1112"
    expect C.base58_encode("Hello World!") to be "2NEpo7TZRRrLZSi2U"
    expect C.base58_encode([1, 2, 3, 4, 5, 6, 7, 8, 9, 10]) to be "4HUtbHhN2TkpR"
    expect C.base58_encode([0, 0, 40, 127, 180, 205]) to be "11233QC4"
    expect C.base58_encode("café") to be "CDK2VUL"
end
test "base58_encode matches the reference sentence vector"
    import crypto_base58 to C
    set message to "The quick brown fox jumps over the lazy dog"
    expect C.base58_encode(message) to be "7DdiPPYtxLjCD3wA1po2rvZHTDYjkZYiEtazrfiwJcwnKCizhGFhBGHeRdx"
end
test "base58_decode returns text for valid UTF-8 and bytes for binary"
    import crypto_base58 to C
    expect C.base58_decode("") to be ""
    expect C.base58_decode("2NEpo7TZRRrLZSi2U") to be "Hello World!"
    expect C.base58_decode("CDK2VUL") to be "café"
    expect C.base58_decode("1", "bytes") to be [0]
    expect C.base58_decode("11", "bytes") to be [0, 0]
    expect C.base58_decode("1112", "bytes") to be [0, 0, 0, 1]
    expect C.base58_decode("4HUtbHhN2TkpR", "bytes") to be [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
    expect C.base58_decode("11233QC4", "bytes") to be [0, 0, 40, 127, 180, 205]
    expect C.base58_decode("LUu", "bytes") to be [255, 254]
    expect C.base58_decode_bytes("15Q") to be [0, 255]
end
test "base58 round trips text, leading zeros, and binary payloads"
    import crypto_base58 to C
    set text to "The quick brown fox jumps over the lazy dog"
    expect C.base58_decode(C.base58_encode(text)) to be text
    expect C.base58_decode(C.base58_encode("café")) to be "café"
    set samples to [[], [0], [0, 0], [0, 1], [0, 0, 255], [1, 2, 3], [0, 1, 2, 253, 254, 255]]
    for each sample in samples
        expect C.base58_decode(C.base58_encode(sample), "bytes") to be sample
    end
end
test "base58 handles a longer non-repeating payload"
    import crypto_base58 to C
    set data to []
    set state to 987654321
    set index to 0
    while index < 256
        set state to (state * 1103515245 + 12345) % 2147483648
        set data to push(data, state % 256)
        set index to index + 1
    end
    set encoded to C.base58_encode(data)
    expect length(encoded) > 256 to be yes
    expect C.base58_decode(encoded, "bytes") to be data
end
test "base58 rejects characters outside the Bitcoin alphabet"
    import crypto_base58 to C
    set invalid to ["0", "O", "I", "l", "+", "/", " ", "abc 123", "2NEpo0TZ", "2NEpoOTZ", "2NEpoITZ", "2NEpolTZ", "\n", "2NEpo\t7TZ"]
    for each value in invalid
        set caught to no
        try
            C.base58_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "base58 decoders reject non-text input"
    import crypto_base58 to C
    set caught to no
    try
        C.base58_decode(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58_decode(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58_decode_bytes([49])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base58 encoders reject malformed byte lists"
    import crypto_base58 to C
    set caught to no
    try
        C.base58_encode([-1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58_encode([256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58_encode([1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58_encode(["a"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58_encode(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58_encode(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base58check_encode matches Bitcoin address and WIF vectors"
    import crypto_base58 to C
    set address_payload to hex.decode("00010966776006953D5567439E5E39F86A0D273BEE")
    expect C.base58check_encode(address_payload) to be "16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvM"
    set wif_payload to hex.decode("800C28FCA386C7A227600B2FE50B7CAE11EC86D3BF1FBE471BE89827E19D72AA1D01")
    expect C.base58check_encode(wif_payload) to be "KwdMAjGmerYanjeui5SHS7JkmpZvVipYvB2LJGU1ZxJwYvP98617"
    expect C.base58check_encode("Hello World") to be "32UWxgjUJDXeRwy6c6Fxf"
    expect C.base58check_encode("") to be "3QJmnh"
    expect C.base58check_encode([0]) to be "1Wh4bh"
    expect C.base58check_encode([0, 0, 0, 0, 0]) to be "1111146Q4wc"
    expect C.base58check_encode([255, 254]) to be "3CUinMKoK"
end
test "base58check_decode verifies checksums and returns payloads"
    import crypto_base58 to C
    expect C.base58check_decode("16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvM", "bytes") to be hex.decode("00010966776006953D5567439E5E39F86A0D273BEE")
    expect C.base58check_decode("KwdMAjGmerYanjeui5SHS7JkmpZvVipYvB2LJGU1ZxJwYvP98617", "bytes") to be hex.decode("800C28FCA386C7A227600B2FE50B7CAE11EC86D3BF1FBE471BE89827E19D72AA1D01")
    expect C.base58check_decode("32UWxgjUJDXeRwy6c6Fxf") to be "Hello World"
    expect C.base58check_decode("3QJmnh") to be ""
    expect C.base58check_decode("1Wh4bh", "bytes") to be [0]
    expect C.base58check_decode("1VpBd9rE", "bytes") to be [0, 255]
    expect C.base58check_decode_bytes("2GNQTrXXLktue") to be bytes.from_text("café")
end
test "base58check round trips text, empty, and binary payloads"
    import crypto_base58 to C
    set samples to ["", "Hello World", "café", [0], [0, 0], [0, 1, 2], [255, 254], [0, 1, 2, 253, 254, 255]]
    for each sample in samples
        set encoded to C.base58check_encode(sample)
        if is_text(sample) then
            expect C.base58check_decode(encoded) to be sample
        else
            expect C.base58check_decode(encoded, "bytes") to be sample
        end
    end
end
test "base58check_decode rejects tampered checksums"
    import crypto_base58 to C
    set caught to no
    try
        C.base58check_decode("32UWxgjUJDXeRwy6c6Fx1")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_decode("16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvN")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_decode("1111")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base58check_decode rejects short, invalid, and non-text input"
    import crypto_base58 to C
    set short_values to ["", "1", "11", "111", "123"]
    for each value in short_values
        set caught to no
        try
            C.base58check_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        C.base58check_decode("0OIl")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_decode(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_decode_bytes(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base58 validators accept canonical values and reject malformed input"
    import crypto_base58 to C
    expect C.is_valid_base58("") to be yes
    expect C.is_valid_base58("1") to be yes
    expect C.is_valid_base58("2NEpo7TZRRrLZSi2U") to be yes
    expect C.is_valid_base58("11233QC4") to be yes
    expect C.is_valid_base58("0") to be no
    expect C.is_valid_base58("O") to be no
    expect C.is_valid_base58("I") to be no
    expect C.is_valid_base58("l") to be no
    expect C.is_valid_base58(" ") to be no
    expect C.is_valid_base58(42) to be no
    expect C.is_valid_base58(nothing) to be no
end
test "base58check validators check the embedded checksum"
    import crypto_base58 to C
    expect C.is_valid_base58check("3QJmnh") to be yes
    expect C.is_valid_base58check("16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvM") to be yes
    expect C.is_valid_base58check("KwdMAjGmerYanjeui5SHS7JkmpZvVipYvB2LJGU1ZxJwYvP98617") to be yes
    expect C.is_valid_base58check("32UWxgjUJDXeRwy6c6Fxf") to be yes
    expect C.is_valid_base58check("32UWxgjUJDXeRwy6c6Fx1") to be no
    expect C.is_valid_base58check("16UwLL9Risc3QfPqBUvKofHmBQ7wMtjvN") to be no
    expect C.is_valid_base58check("") to be no
    expect C.is_valid_base58check("1") to be no
    expect C.is_valid_base58check("0OIl") to be no
    expect C.is_valid_base58check(42) to be no
    expect C.is_valid_base58check(nothing) to be no
end
test "decoders support output mode aliases and reject unknown modes"
    import crypto_base58 to C
    expect C.base58_decode("2NEpo7TZRRrLZSi2U", "byte") to be bytes.from_text("Hello World!")
    expect C.base58_decode("2NEpo7TZRRrLZSi2U", "list") to be bytes.from_text("Hello World!")
    expect C.base58_decode("2NEpo7TZRRrLZSi2U", "string") to be "Hello World!"
    expect C.base58_decode("2NEpo7TZRRrLZSi2U", " TEXT ") to be "Hello World!"
    expect C.base58check_decode("32UWxgjUJDXeRwy6c6Fxf", "list") to be bytes.from_text("Hello World")
    set caught to no
    try
        C.base58_decode("2NEpo7TZRRrLZSi2U", "records")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58_decode("LUu", "text")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_decode("3CUinMKoK", "text")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base58 and base58check reject non-text output modes"
    import crypto_base58 to C
    set caught to no
    try
        C.base58_decode("1", 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_decode("3QJmnh", 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base58check payloads with leading zero bytes keep their width"
    import crypto_base58 to C
    set payload to [0, 0, 0, 0, 0, 1, 2, 3]
    set encoded to C.base58check_encode(payload)
    expect C.base58check_decode(encoded, "bytes") to be payload
    expect C.base58check_decode(C.base58check_encode([0]), "bytes") to be [0]
    expect C.base58check_decode(C.base58check_encode([0, 0]), "bytes") to be [0, 0]
end
test "base58 round trips a non-degenerate payload at the byte limit"
    import crypto_base58 to C
    set data to []
    set state to 424242
    set index to 0
    while index < 3000
        set state to (state * 1103515245 + 12345) % 2147483648
        append("data", state % 256)
        set index to index + 1
    end
    expect length(data) to be 3000
    expect data[0] is not 0 to be yes
    set encoded to C.base58_encode(data)
    expect length(encoded) > 3000 to be yes
    expect C.base58_decode_bytes(encoded) to be data
end
test "base58check round trips a non-degenerate payload at the byte limit"
    import crypto_base58 to C
    set data to []
    set state to 8675309
    set index to 0
    while index < 3000
        set state to (state * 1103515245 + 12345) % 2147483648
        append("data", state % 256)
        set index to index + 1
    end
    expect data[0] is not 0 to be yes
    set encoded to C.base58check_encode(data)
    expect length(encoded) <= 4160 to be yes
    expect C.base58check_decode_bytes(encoded) to be data
    expect C.is_valid_base58check(encoded) to be yes
end
test "base58 decodes long leading-one runs without exhausting the step budget"
    import crypto_base58 to C
    set value to ""
    set index to 0
    while index < 400
        set value to value + "1"
        set index to index + 1
    end
    set decoded to C.base58_decode_bytes(value)
    expect length(decoded) to be 400
    expect decoded[0] to be 0
    expect decoded[399] to be 0
end
test "base58 decoders cap decoded bytes independently of input characters"
    import crypto_base58 to C
    set at_limit to ""
    set index to 0
    while index < 3000
        set at_limit to at_limit + "1"
        set index to index + 1
    end
    expect length(C.base58_decode_bytes(at_limit)) to be 3000
    set oversized to at_limit + "1"
    expect length(oversized) to be 3001
    set caught to no
    try
        C.base58_decode_bytes(oversized)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set zvalue to ""
    set index to 0
    while index < 4160
        set zvalue to zvalue + "z"
        set index to index + 1
    end
    expect C.is_valid_base58(zvalue) to be yes
    set caught to no
    try
        C.base58_decode_bytes(zvalue)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_decode(zvalue)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set fitting to text.slice(zvalue, 0, 4096)
    set decoded to C.base58_decode_bytes(fitting)
    expect length(decoded) <= 3000 to be yes
    expect length(decoded) > 2900 to be yes
end
test "base58check rejects a validly checksummed payload above the decoded limit"
    import crypto_base58 to C
    set payload to []
    set index to 0
    while index < 3001
        append("payload", index % 256)
        set index to index + 1
    end
    set raw to chain(payload, C._b58_checksum(payload))
    expect length(raw) to be 3005
    set encoded to C._b58_encode_bytes(raw)
    expect length(encoded) <= 4160 to be yes
    expect C.is_valid_base58check(encoded) to be no
    set caught to no
    try
        C.base58check_decode_bytes(encoded)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_encode(payload)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base58 rejects a late invalid character in long input before conversion"
    import crypto_base58 to C
    set value to ""
    set index to 0
    while index < 4159
        set value to value + "z"
        set index to index + 1
    end
    set value to value + "0"
    expect length(value) to be 4160
    expect C.is_valid_base58(value) to be no
    set caught to no
    try
        C.base58_decode_bytes(value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "validators handle long valid input without decoding"
    import crypto_base58 to C
    set value to ""
    set index to 0
    while index < 4160
        set value to value + "z"
        set index to index + 1
    end
    expect C.is_valid_base58(value) to be yes
    set short_value to text.slice(value, 0, 400)
    expect C.is_valid_base58(short_value) to be yes
    expect C.is_valid_base58check(short_value) to be no
end
test "base58 rejects values beyond the documented limits"
    import crypto_base58 to C
    set value to ""
    set index to 0
    while index < 4161
        set value to value + "z"
        set index to index + 1
    end
    expect length(value) to be 4161
    expect C.is_valid_base58(value) to be no
    expect C.is_valid_base58check(value) to be no
    set caught to no
    try
        C.base58_decode(value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_decode(value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set data to []
    set index to 0
    while index < 3001
        append("data", index % 256)
        set index to index + 1
    end
    set caught to no
    try
        C.base58_encode(data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_encode(data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "text input is checked by byte length after UTF-8 encoding"
    import crypto_base58 to C
    set text to ""
    set index to 0
    while index < 1501
        set text to text + "é"
        set index to index + 1
    end
    expect length(text) to be 1501
    expect length(bytes.from_text(text)) to be 3002
    set caught to no
    try
        C.base58_encode(text)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.base58check_encode(text)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "binary decoder auto mode returns bytes when UTF-8 decoding fails"
    import crypto_base58 to C
    expect C.base58_decode("LUu") to be [255, 254]
    expect C.base58_decode(C.base58_encode([255, 254])) to be [255, 254]
    expect C.base58check_decode("3CUinMKoK") to be [255, 254]
end
test "base58 matches additional reference vectors"
    import crypto_base58 to C
    expect C.base58_encode("hello world") to be "StV1DL6CwTryKyV"
    expect C.base58_encode("abc") to be "ZiCa"
    expect C.base58_decode("StV1DL6CwTryKyV") to be "hello world"
    expect C.base58_decode("ZiCa") to be "abc"
    expect C.base58_decode("ZiCa", "bytes") to be bytes.from_text("abc")
end
test "base58check matches P2SH address and WIF reference vectors"
    import crypto_base58 to C
    set p2sh to "3J98t1WpEZ73CNmQviecrnyiWrnqRhWNLy"
    set p2sh_payload to hex.decode("05b472a266d0bd89c13706a4132ccfb16f7c3b9fcb")
    expect C.base58check_decode(p2sh, "bytes") to be p2sh_payload
    expect C.base58check_encode(p2sh_payload) to be p2sh
    expect C.is_valid_base58check(p2sh) to be yes
    set uncompressed_wif to "5HueCGU8rMjxEXxiPuD5BDku4MkFqeZyd4dZ1jvhTVqvbTLvyTJ"
    set wif_payload to hex.decode("800C28FCA386C7A227600B2FE50B7CAE11EC86D3BF1FBE471BE89827E19D72AA1D")
    expect C.base58check_decode(uncompressed_wif, "bytes") to be wif_payload
    expect C.base58check_encode(wif_payload) to be uncompressed_wif
    expect C.base58check_encode([5]) to be "dDc8z6"
    expect C.base58check_decode("dDc8z6", "bytes") to be [5]
    expect C.base58check_encode(hex.decode("000102030405060708090A0B0C0D0E0F101112131415161718")) to be "1bsYnoe1B4zrjVH2FWhFC78tHKr5VCgVC2PqVH"
end
test "base58 leading zeros and large magnitudes survive round trips together"
    import crypto_base58 to C
    set samples to [[0, 0, 0, 255], [0, 0, 1, 0, 0], [0, 1, 2, 3, 4, 5], [0, 0, 0, 0, 0, 0, 0, 0, 42]]
    for each sample in samples
        expect C.base58_decode(C.base58_encode(sample), "bytes") to be sample
        expect C.base58check_decode(C.base58check_encode(sample), "bytes") to be sample
    end
end
