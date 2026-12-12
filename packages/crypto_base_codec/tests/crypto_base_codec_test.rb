// Tests for the crypto_base_codec package.
// The vectors are the RFC 4648 examples plus ASCII, UTF-8, and binary data.
test "encode_hex writes lowercase hexadecimal for text and bytes"
    import crypto_base_codec to C
    expect C.encode_hex("") to be ""
    expect C.encode_hex("abc") to be "616263"
    expect C.encode_hex([97, 98, 99]) to be "616263"
    expect C.encode_hex([0, 15, 255]) to be "000fff"
    expect C.encode_hex("café") to be "636166c3a9"
    expect C.encode_hex([99, 97, 102, 195, 169]) to be "636166c3a9"
end
test "encode_hex can produce uppercase hexadecimal"
    import crypto_base_codec to C
    expect C.encode_hex([0, 15, 255], "upper") to be "000FFF"
    expect C.encode_hex("abc", yes) to be "616263"
    expect C.encode_hex("abc", "lower") to be "616263"
end
test "decode_hex returns text for valid UTF-8 and bytes for binary"
    import crypto_base_codec to C
    expect C.decode_hex("") to be ""
    expect C.decode_hex("616263") to be "abc"
    expect C.decode_hex("616263", "text") to be "abc"
    expect C.decode_hex("616263", "bytes") to be [97, 98, 99]
    expect C.decode_hex("636166c3a9") to be "café"
    expect C.decode_hex("00fffbfe") to be [0, 255, 251, 254]
    expect C.decode_hex("DEADBEEF") to be [222, 173, 190, 239]
end
test "hex encode and decode round trip text and bytes"
    import crypto_base_codec to C
    expect C.decode_hex(C.encode_hex("The quick brown fox")) to be "The quick brown fox"
    expect C.decode_hex(C.encode_hex([0, 1, 2, 253, 254, 255]), "bytes") to be [0, 1, 2, 253, 254, 255]
    expect C.decode_hex(C.encode_hex("café")) to be "café"
end
test "is_valid_hex accepts even numbers of hexadecimal digits"
    import crypto_base_codec to C
    expect C.is_valid_hex("") to be yes
    expect C.is_valid_hex("00") to be yes
    expect C.is_valid_hex("DEADbeef") to be yes
    expect C.is_valid_hex("0123456789abcdefABCDEF") to be yes
end
test "is_valid_hex rejects odd length, prefixes, spaces, and non-text"
    import crypto_base_codec to C
    expect C.is_valid_hex("abc") to be no
    expect C.is_valid_hex("0x12") to be no
    expect C.is_valid_hex("12 34") to be no
    expect C.is_valid_hex("gg") to be no
    expect C.is_valid_hex("12\n") to be no
    expect C.is_valid_hex(42) to be no
    expect C.is_valid_hex(nothing) to be no
end
test "decode_hex rejects odd length and invalid digits"
    import crypto_base_codec to C
    set caught to no
    try
        C.decode_hex("abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_hex("zz")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_hex("0x12")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_hex(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "encode_b64url matches the RFC 4648 examples without padding"
    import crypto_base_codec to C
    expect C.encode_b64url("") to be ""
    expect C.encode_b64url("f") to be "Zg"
    expect C.encode_b64url("fo") to be "Zm8"
    expect C.encode_b64url("foo") to be "Zm9v"
    expect C.encode_b64url("foob") to be "Zm9vYg"
    expect C.encode_b64url("fooba") to be "Zm9vYmE"
    expect C.encode_b64url("foobar") to be "Zm9vYmFy"
end
test "encode_b64url uses the URL-safe alphabet and no padding by default"
    import crypto_base_codec to C
    expect C.encode_b64url([251, 255]) to be "-_8"
    expect C.encode_b64url([255, 254]) to be "__4"
    expect C.encode_b64url("hello") to be "aGVsbG8"
    expect C.encode_b64url("café") to be "Y2Fmw6k"
end
test "encode_b64url can add canonical padding"
    import crypto_base_codec to C
    expect C.encode_b64url("f", yes) to be "Zg=="
    expect C.encode_b64url("fo", "padded") to be "Zm8="
    expect C.encode_b64url("foo", yes) to be "Zm9v"
    expect C.encode_b64url_padded("foobar") to be "Zm9vYmFy"
    expect C.encode_b64url_padded("f") to be "Zg=="
end
test "decode_b64url accepts padded and unpadded base64url"
    import crypto_base_codec to C
    expect C.decode_b64url("") to be ""
    expect C.decode_b64url("Zg") to be "f"
    expect C.decode_b64url("Zg==") to be "f"
    expect C.decode_b64url("Zm8") to be "fo"
    expect C.decode_b64url("Zm8=") to be "fo"
    expect C.decode_b64url("Zm9vYg") to be "foob"
    expect C.decode_b64url("Zm9vYg==") to be "foob"
    expect C.decode_b64url("Y2Fmw6k") to be "café"
    expect C.decode_b64url("__4") to be [255, 254]
    expect C.decode_b64url("-_8", "bytes") to be [251, 255]
    expect C.decode_b64url_bytes("aGVsbG8") to be [104, 101, 108, 108, 111]
end
test "base64url encode and decode round trip text and binary"
    import crypto_base_codec to C
    set phrase to "The quick brown fox jumps over the lazy dog"
    expect C.decode_b64url(C.encode_b64url(phrase)) to be phrase
    set binary to [0, 1, 2, 253, 254, 255]
    expect C.decode_b64url(C.encode_b64url(binary), "bytes") to be binary
    expect C.decode_b64url(C.encode_b64url_padded(binary), "bytes") to be binary
end
test "decode_b64url rejects standard base64 characters and bad padding"
    import crypto_base_codec to C
    set caught to no
    try
        C.decode_b64url("+/8=")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64url("Zg=")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64url("Z===")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64url("A")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64url("Zh")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64url(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "is_valid_b64url validates the alphabet, length, and padding"
    import crypto_base_codec to C
    expect C.is_valid_b64url("") to be yes
    expect C.is_valid_b64url("Zg") to be yes
    expect C.is_valid_b64url("Zg==") to be yes
    expect C.is_valid_b64url("-_8") to be yes
    expect C.is_valid_b64url("+/8") to be no
    expect C.is_valid_b64url("A") to be no
    expect C.is_valid_b64url("Zg=") to be no
    expect C.is_valid_b64url("Zh") to be no
    expect C.is_valid_b64url(42) to be no
end
test "standard base64 uses the plus and slash alphabet with padding"
    import crypto_base_codec to C
    expect C.encode_b64([251, 255]) to be "+/8="
    expect C.encode_b64("f") to be "Zg=="
    expect C.encode_b64("foo", no) to be "Zm9v"
    expect C.decode_b64("+/8=") to be [251, 255]
    expect C.decode_b64("Zm9vYmFy") to be "foobar"
    expect C.decode_b64_bytes("Zg==") to be [102]
    expect C.is_valid_b64("+/8=") to be yes
    expect C.is_valid_b64("-_8") to be no
end
test "encode_b32 matches the RFC 4648 base32 examples"
    import crypto_base_codec to C
    expect C.encode_b32("") to be ""
    expect C.encode_b32("f") to be "MY======"
    expect C.encode_b32("fo") to be "MZXQ===="
    expect C.encode_b32("foo") to be "MZXW6==="
    expect C.encode_b32("foob") to be "MZXW6YQ="
    expect C.encode_b32("fooba") to be "MZXW6YTB"
    expect C.encode_b32("foobar") to be "MZXW6YTBOI======"
end
test "decode_b32 is case-insensitive and accepts missing padding"
    import crypto_base_codec to C
    expect C.decode_b32("") to be ""
    expect C.decode_b32("MY======") to be "f"
    expect C.decode_b32("my") to be "f"
    expect C.decode_b32("MZXQ====") to be "fo"
    expect C.decode_b32("MZXW6===") to be "foo"
    expect C.decode_b32("MZXW6YQ=") to be "foob"
    expect C.decode_b32("MZXW6YTB") to be "fooba"
    expect C.decode_b32("MZXW6YTBOI======") to be "foobar"
    expect C.decode_b32_bytes("MZXW6") to be [102, 111, 111]
end
test "base32 encode and decode round trip text and binary"
    import crypto_base_codec to C
    expect C.decode_b32(C.encode_b32("The quick brown fox")) to be "The quick brown fox"
    set binary to [0, 1, 2, 253, 254, 255]
    expect C.decode_b32(C.encode_b32(binary), "bytes") to be binary
    expect C.encode_b32(binary, no) to be "AAAQF7P674"
    expect C.decode_b32("aaaqf7p674", "bytes") to be binary
end
test "base32hex matches the RFC 4648 examples"
    import crypto_base_codec to C
    expect C.encode_b32hex("") to be ""
    expect C.encode_b32hex("f") to be "CO======"
    expect C.encode_b32hex("fo") to be "CPNG===="
    expect C.encode_b32hex("foo") to be "CPNMU==="
    expect C.encode_b32hex("foob") to be "CPNMUOG="
    expect C.encode_b32hex("fooba") to be "CPNMUOJ1"
    expect C.encode_b32hex("foobar") to be "CPNMUOJ1E8======"
    expect C.decode_b32hex("CPNMUOJ1E8======") to be "foobar"
    expect C.decode_b32hex("cpnmuoj1e8") to be "foobar"
    expect C.is_valid_b32hex("CPNMU===") to be yes
    expect C.is_valid_b32hex("CPNMU01") to be no
end
test "base32 decode rejects invalid lengths, characters, and padding"
    import crypto_base_codec to C
    set caught to no
    try
        C.decode_b32("M")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32("MZXW6Y")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32("MZXW6==")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32("MZ1W6===")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32("MZXW6YTB==")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "is_valid_b32 accepts canonical and unpadded base32"
    import crypto_base_codec to C
    expect C.is_valid_b32("") to be yes
    expect C.is_valid_b32("MY======") to be yes
    expect C.is_valid_b32("my") to be yes
    expect C.is_valid_b32("MZXW6YTB") to be yes
    expect C.is_valid_b32("M") to be no
    expect C.is_valid_b32("MZXW6Y") to be no
    expect C.is_valid_b32("MZXW6YT1") to be no
    expect C.is_valid_b32(42) to be no
end
test "encoders reject malformed byte lists and non-text data"
    import crypto_base_codec to C
    set caught to no
    try
        C.encode_hex([-1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.encode_b64url([1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.encode_b32([256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.encode_b64url(["a"])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.encode_hex(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.encode_b32(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "decoders reject an unknown output mode"
    import crypto_base_codec to C
    set caught to no
    try
        C.decode_hex("616263", "records")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64url("Zg", "records")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_hex("ff", "text")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "longer inputs keep their width across all codecs"
    import crypto_base_codec to C
    set data to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 250, 251, 252, 253, 254, 255]
    expect C.decode_hex(C.encode_hex(data), "bytes") to be data
    expect C.decode_b64url(C.encode_b64url(data), "bytes") to be data
    expect C.decode_b64url(C.encode_b64url_padded(data), "bytes") to be data
    expect C.decode_b64(C.encode_b64(data), "bytes") to be data
    expect C.decode_b32(C.encode_b32(data), "bytes") to be data
    expect C.decode_b32(C.encode_b32(data, no), "bytes") to be data
    expect C.decode_b32hex(C.encode_b32hex(data), "bytes") to be data
end
test "the base64url and base32 aliases call the same codecs"
    import crypto_base_codec to C
    expect C.encode_base64url("foobar") to be C.encode_b64url("foobar")
    expect C.decode_base64url("Zm9vYmFy") to be "foobar"
    expect C.encode_base64("foo") to be C.encode_b64("foo")
    expect C.decode_base64("Zm9v") to be "foo"
    expect C.encode_base32("foo") to be C.encode_b32("foo")
    expect C.decode_base32("MZXW6===") to be "foo"
    expect C.encode_base32hex("foo") to be C.encode_b32hex("foo")
    expect C.decode_base32hex("CPNMU===") to be "foo"
end
test "decode_b64 accepts unpadded partial final groups"
    import crypto_base_codec to C
    expect C.decode_b64("Zg") to be "f"
    expect C.decode_b64("Zm8") to be "fo"
    expect C.decode_b64("Zm9vYg") to be "foob"
    expect C.decode_b64_bytes("Zg") to be [102]
    expect C.decode_b64_bytes("Zm8") to be [102, 111]
    expect C.decode_b64_bytes("Zm9vYg") to be [102, 111, 111, 98]
    expect C.is_valid_b64("Zg") to be yes
    expect C.is_valid_b64("Zm8") to be yes
    expect C.is_valid_b64("Zm9vYg") to be yes
end
test "decode_b64 rejects non-canonical trailing bits and foreign alphabet"
    import crypto_base_codec to C
    set caught to no
    try
        C.decode_b64("Zh==")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64_bytes("Zh==")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64("-_8")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.is_valid_b64("Zh==") to be no
    expect C.is_valid_b64("-_8") to be no
end
test "decode_b64 rejects middle, over, and padding-only equals signs"
    import crypto_base_codec to C
    set caught to no
    try
        C.decode_b64("Z=g=")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64("Zg==Zg==")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64("Zg===")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64("=")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b64("====")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.is_valid_b64("Z=g=") to be no
    expect C.is_valid_b64("Zg==Zg==") to be no
    expect C.is_valid_b64("Zg===") to be no
    expect C.is_valid_b64("=") to be no
    expect C.is_valid_b64("====") to be no
end
test "decode_b32hex_bytes and canonical trailing bits"
    import crypto_base_codec to C
    expect C.decode_b32hex_bytes("CPNMU===") to be [102, 111, 111]
    expect C.decode_b32hex_bytes("cpnmuoj1e8") to be [102, 111, 111, 98, 97, 114]
    set caught to no
    try
        C.decode_b32hex("CP")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32hex_bytes("CP")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.is_valid_b32hex("CP") to be no
end
test "decode_b32hex rejects letters outside its alphabet"
    import crypto_base_codec to C
    set caught to no
    try
        C.decode_b32hex("CW======")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32hex("CZ======")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.is_valid_b32hex("CW======") to be no
    expect C.is_valid_b32hex("CZ======") to be no
end
test "decode_b32hex rejects middle, over, and padding-only equals signs"
    import crypto_base_codec to C
    set caught to no
    try
        C.decode_b32hex("CPNM=U===")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32hex("CPNMU====")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32hex("=")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.decode_b32hex("========")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.is_valid_b32hex("CPNM=U===") to be no
    expect C.is_valid_b32hex("CPNMU====") to be no
    expect C.is_valid_b32hex("=") to be no
    expect C.is_valid_b32hex("========") to be no
end
test "base64 and base32hex validators handle empty and whitespace"
    import crypto_base_codec to C
    expect C.is_valid_b64("") to be yes
    expect C.is_valid_b32hex("") to be yes
    expect C.is_valid_b64(" ") to be no
    expect C.is_valid_b64("\n") to be no
    expect C.is_valid_b32hex(" ") to be no
    expect C.is_valid_b32hex("\t") to be no
    expect C.is_valid_b64(nothing) to be no
    expect C.is_valid_b32hex(42) to be no
end
test "hex style aliases and invalid styles"
    import crypto_base_codec to C
    expect C.encode_hex([0, 15, 255], "uppercase") to be "000FFF"
    expect C.encode_hex([0, 15, 255], "YES") to be "000FFF"
    expect C.encode_hex([0, 15, 255], "yes") to be "000FFF"
    expect C.encode_hex([0, 15, 255], "lowercase") to be "000fff"
    expect C.encode_hex([0, 15, 255], "no") to be "000fff"
    set caught to no
    try
        C.encode_hex("abc", "title")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.encode_hex("abc", 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "padding option aliases cover documented spellings"
    import crypto_base_codec to C
    expect C.encode_b64url("f", no) to be "Zg"
    expect C.encode_b64url("f", "raw") to be "Zg"
    expect C.encode_b64url("f", "false") to be "Zg"
    expect C.encode_b64url("f", "unpadded") to be "Zg"
    expect C.encode_b64url("f", "nopad") to be "Zg"
    expect C.encode_b64url("f", yes) to be "Zg=="
    expect C.encode_b64url("f", "true") to be "Zg=="
    expect C.encode_b64url("f", "pad") to be "Zg=="
    expect C.encode_b64url("f", "padded") to be "Zg=="
    expect C.encode_b64url("f", "standard") to be "Zg=="
    expect C.encode_b64("f", "raw") to be "Zg"
    expect C.encode_b32("f", "false") to be "MY"
    expect C.encode_b32hex("f", "unpadded") to be "CO"
    set caught to no
    try
        C.encode_b64url("f", "base64")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.encode_b64url("f", 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "output mode aliases accept byte, list, and string"
    import crypto_base_codec to C
    expect C.decode_b64url("Zg", "byte") to be [102]
    expect C.decode_b64url("Zg", "list") to be [102]
    expect C.decode_b64url("Zg", "string") to be "f"
    expect C.decode_b64url("Zg", " TEXT ") to be "f"
    expect C.decode_b64("Zg==", "list") to be [102]
    expect C.decode_b32("MY======", "byte") to be [102]
    expect C.decode_b32hex("CO======", "list") to be [102]
    expect C.decode_hex("616263", "string") to be "abc"
end
test "encode_b32hex can omit padding"
    import crypto_base_codec to C
    set data to [0, 1, 2, 253, 254, 255]
    expect C.encode_b32hex(data, no) to be "000G5VFUVS"
    expect C.decode_b32hex(C.encode_b32hex(data, no), "bytes") to be data
    expect C.encode_b32hex("f", no) to be "CO"
    expect C.encode_b32hex("f", "raw") to be "CO"
end
test "all codecs round trip a non-repeating four kilobyte payload"
    import crypto_base_codec to C
    set data to []
    set state to 12345
    set index to 0
    while index < 4096
        set state to (state * 65537 + 12345) % 2147483647
        set data to push(data, state % 256)
        set index to index + 1
    end
    expect C.decode_hex(C.encode_hex(data), "bytes") to be data
    expect C.decode_b64url(C.encode_b64url(data), "bytes") to be data
    expect C.decode_b64url(C.encode_b64url_padded(data), "bytes") to be data
    expect C.decode_b64(C.encode_b64(data), "bytes") to be data
    expect C.decode_b64_bytes(C.encode_b64(data, no)) to be data
    expect C.decode_b32(C.encode_b32(data), "bytes") to be data
    expect C.decode_b32(C.encode_b32(data, no), "bytes") to be data
    expect C.decode_b32hex(C.encode_b32hex(data), "bytes") to be data
    expect C.decode_b32hex_bytes(C.encode_b32hex(data, no)) to be data
end
