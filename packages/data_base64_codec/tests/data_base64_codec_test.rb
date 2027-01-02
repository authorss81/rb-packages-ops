// Tests for the data_base64_codec package.
// Vectors cover the RFC 4648 examples, text and binary round trips, padding
// modes, URL-safe alphabets, canonical trailing bits, malformed input, and
// encoded-length calculations.
test "base64_encode matches the RFC 4648 standard vectors"
    import data_base64_codec to B
    expect B.base64_encode("") to be ""
    expect B.base64_encode("f") to be "Zg=="
    expect B.base64_encode("fo") to be "Zm8="
    expect B.base64_encode("foo") to be "Zm9v"
    expect B.base64_encode("foob") to be "Zm9vYg=="
    expect B.base64_encode("fooba") to be "Zm9vYmE="
    expect B.base64_encode("foobar") to be "Zm9vYmFy"
end
test "base64_encode accepts byte lists and optional unpadded output"
    import data_base64_codec to B
    expect B.base64_encode([102, 111, 111]) to be "Zm9v"
    expect B.base64_encode([251, 255]) to be "+/8="
    expect B.base64_encode([255, 254]) to be "//4="
    expect B.base64_encode([0, 15, 255]) to be "AA//"
    expect B.base64_encode("f", no) to be "Zg"
    expect B.base64_encode("fo", "unpadded") to be "Zm8"
    expect B.base64_encode("foo", no) to be "Zm9v"
    expect B.base64_encode([251, 255], no) to be "+/8"
end
test "base64_encode_url_safe uses the URL-safe alphabet without padding"
    import data_base64_codec to B
    expect B.base64_encode_url_safe("") to be ""
    expect B.base64_encode_url_safe("f") to be "Zg"
    expect B.base64_encode_url_safe("fo") to be "Zm8"
    expect B.base64_encode_url_safe("foo") to be "Zm9v"
    expect B.base64_encode_url_safe("foob") to be "Zm9vYg"
    expect B.base64_encode_url_safe("fooba") to be "Zm9vYmE"
    expect B.base64_encode_url_safe("foobar") to be "Zm9vYmFy"
    expect B.base64_encode_url_safe([251, 255]) to be "-_8"
    expect B.base64_encode_url_safe([255, 254]) to be "__4"
    expect B.base64_encode_url_safe("f", yes) to be "Zg=="
    expect B.base64_encode_url_safe("fo", "padded") to be "Zm8="
    expect B.base64_encode_url_safe([251, 255], yes) to be "-_8="
end
test "URL-safe output differs from standard output on symbols that differ"
    import data_base64_codec to B
    expect B.base64_encode([251, 255]) to be "+/8="
    expect B.base64_encode_url_safe([251, 255], yes) to be "-_8="
    expect B.base64_encode([255, 254]) to be "//4="
    expect B.base64_encode_url_safe([255, 254], yes) to be "__4="
    set standard to B.base64_encode([0, 1, 2, 250, 251, 252, 253, 254, 255])
    set url_safe to B.base64_encode_url_safe([0, 1, 2, 250, 251, 252, 253, 254, 255])
    expect standard is not url_safe to be yes
end
test "base64_decode returns bytes by default and text on request"
    import data_base64_codec to B
    expect B.base64_decode("") to be []
    expect B.base64_decode("Zg==") to be [102]
    expect B.base64_decode("Zm8=") to be [102, 111]
    expect B.base64_decode("Zm9v") to be [102, 111, 111]
    expect B.base64_decode("Zm9vYmFy") to be [102, 111, 111, 98, 97, 114]
    expect B.base64_decode("Zm9vYmFy", "text") to be "foobar"
    expect B.base64_decode("Y2Fmw6k=", "text") to be "café"
    expect B.base64_decode("+/8=") to be [251, 255]
    expect B.base64_decode("//4=") to be [255, 254]
end
test "base64_decode accepts padded and unpadded canonical input"
    import data_base64_codec to B
    expect B.base64_decode("Zg") to be [102]
    expect B.base64_decode("Zg==") to be [102]
    expect B.base64_decode("Zm8") to be [102, 111]
    expect B.base64_decode("Zm8=") to be [102, 111]
    expect B.base64_decode("Zm9v") to be [102, 111, 111]
    expect B.base64_decode("Zm9vYg") to be [102, 111, 111, 98]
    expect B.base64_decode("Zm9vYg==") to be [102, 111, 111, 98]
end
test "base64_decode_url_safe accepts padded and unpadded URL-safe input"
    import data_base64_codec to B
    expect B.base64_decode_url_safe("") to be []
    expect B.base64_decode_url_safe("Zg") to be [102]
    expect B.base64_decode_url_safe("Zg==") to be [102]
    expect B.base64_decode_url_safe("-_8") to be [251, 255]
    expect B.base64_decode_url_safe("-_8=") to be [251, 255]
    expect B.base64_decode_url_safe("__4") to be [255, 254]
    expect B.base64_decode_url_safe("__4=") to be [255, 254]
    expect B.base64_decode_url_safe("aGVsbG8", "text") to be "hello"
end
test "standard and URL-safe decoders reject the other alphabet"
    import data_base64_codec to B
    set caught to no
    try
        B.base64_decode("-_8")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.base64_decode_url_safe("+/8=")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.base64_decode_url_safe("Zm9v+")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base64_decode rejects length modulo four equal to one"
    import data_base64_codec to B
    set invalid to ["A", "AAAAA", "Zm9vY", "Zg===", "A==="]
    for each value in invalid
        set caught to no
        try
            B.base64_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "base64_decode rejects incorrect and misplaced padding"
    import data_base64_codec to B
    set invalid to ["====", "=", "==", "===", "Zg=", "Zg===", "Z===", "Zm8==", "Zm9v=", "Zm9v====", "Zg==Zg==", "Zg==="]
    for each value in invalid
        set caught to no
        try
            B.base64_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "base64_decode rejects invalid alphabet characters and whitespace"
    import data_base64_codec to B
    set invalid to ["Zm 9v", "Zm\t9v", "Zm\n9v", "Zm9v ", " Zm9v", "Zm9v.", "Zm9v-", "Zm9v_", "Zm9v!", "café"]
    for each value in invalid
        set caught to no
        try
            B.base64_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "base64_decode rejects non-canonical trailing bits"
    import data_base64_codec to B
    set invalid to ["Zh", "Zh==", "Zm9", "Zm9=", "/x=="]
    for each value in invalid
        set caught to no
        try
            B.base64_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    expect B.base64_decode("Zg==") to be [102]
    expect B.base64_decode("Zm8=") to be [102, 111]
    expect B.base64_decode("/w==") to be [255]
end
test "decoders reject non-text input and unknown output modes"
    import data_base64_codec to B
    set bad_inputs to [42, nothing, [90, 103, 61, 61], yes]
    for each value in bad_inputs
        set caught to no
        try
            B.base64_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        B.base64_decode("Zg==", "records")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.base64_decode("//8=", "text")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "encoders reject malformed byte lists and invalid padding options"
    import data_base64_codec to B
    set bad_data to [[-1], [256], [1.5], ["a"], 42, nothing]
    for each value in bad_data
        set caught to no
        try
            B.base64_encode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        B.base64_encode_url_safe("data", "sometimes")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base64_is_valid validates standard and URL-safe canonical input"
    import data_base64_codec to B
    expect B.base64_is_valid("") to be yes
    expect B.base64_is_valid("Zg==") to be yes
    expect B.base64_is_valid("Zg") to be yes
    expect B.base64_is_valid("Zm9vYmFy") to be yes
    expect B.base64_is_valid("+/8=") to be yes
    expect B.base64_is_valid("-_8") to be yes
    expect B.base64_is_valid("__4=") to be yes
    expect B.base64_is_valid("A") to be no
    expect B.base64_is_valid("====") to be no
    expect B.base64_is_valid("Zg=") to be no
    expect B.base64_is_valid("Zh") to be no
    expect B.base64_is_valid("Zm 9v") to be no
    expect B.base64_is_valid("Zm9v\n") to be no
    expect B.base64_is_valid(42) to be no
    expect B.base64_is_valid(nothing) to be no
end
test "base64_is_valid can require one exact alphabet"
    import data_base64_codec to B
    expect B.base64_is_valid("+/8=", "standard") to be yes
    expect B.base64_is_valid("-_8", "standard") to be no
    expect B.base64_is_valid("-_8", "url_safe") to be yes
    expect B.base64_is_valid("+/8=", "url_safe") to be no
    expect B.base64_is_valid("Zg==", "auto") to be yes
    expect B.base64_is_valid("+-8", "auto") to be no
    expect B.base64_is_valid("+/8=", yes) to be no
    expect B.base64_is_valid("-_8", yes) to be yes
    expect B.base64_is_valid("-_8", no) to be no
    expect B.base64_is_valid("Zg==", 42) to be no
    expect B.base64_is_valid("Zg==", "nonsense") to be no
end
test "encoding and decoding every single byte value round trips exactly"
    import data_base64_codec to B
    set value to 0
    while value < 256
        set sample to [value]
        expect B.base64_decode(B.base64_encode(sample)) to be sample
        expect B.base64_decode(B.base64_encode(sample, no)) to be sample
        expect B.base64_decode_url_safe(B.base64_encode_url_safe(sample)) to be sample
        expect B.base64_decode_url_safe(B.base64_encode_url_safe(sample, yes)) to be sample
        set value to value + 1
    end
end
test "encoding and decoding deterministic random byte samples round trips"
    import data_base64_codec to B
    set state to 2463534242
    set sample_index to 0
    while sample_index < 200
        set state to (state * 1664525 + 1013904223) % 4294967296
        set sample_len to state % 97
        set sample to []
        set byte_index to 0
        while byte_index < sample_len
            set state to (state * 1664525 + 1013904223) % 4294967296
            append("sample", state % 256)
            set byte_index to byte_index + 1
        end
        expect B.base64_decode(B.base64_encode(sample)) to be sample
        expect B.base64_decode(B.base64_encode(sample, no)) to be sample
        expect B.base64_decode_url_safe(B.base64_encode_url_safe(sample)) to be sample
        expect B.base64_decode_url_safe(B.base64_encode_url_safe(sample, yes)) to be sample
        set sample_index to sample_index + 1
    end
end
test "text round trips preserve UTF-8 content"
    import data_base64_codec to B
    set samples to ["", "f", "foo", "Hello, World!", "café", "日本語", "😀 emoji", "line one\nline two"]
    for each sample in samples
        expect B.base64_decode(B.base64_encode(sample), "text") to be sample
        expect B.base64_decode(B.base64_encode(sample, no), "text") to be sample
        expect B.base64_decode_url_safe(B.base64_encode_url_safe(sample), "text") to be sample
        expect B.base64_decode_url_safe(B.base64_encode_url_safe(sample, yes), "text") to be sample
    end
end
test "base64_encoded_len matches padded and unpadded encoding lengths"
    import data_base64_codec to B
    set count to 0
    while count <= 128
        set sample to []
        set index to 0
        while index < count
            append("sample", 65)
            set index to index + 1
        end
        expect B.base64_encoded_len(count) to be length(B.base64_encode(sample))
        expect B.base64_encoded_len(count, yes) to be length(B.base64_encode(sample))
        expect B.base64_encoded_len(count, no) to be length(B.base64_encode(sample, no))
        expect B.base64_encoded_len(count) to be length(B.base64_encode_url_safe(sample, yes))
        expect B.base64_encoded_len(count, no) to be length(B.base64_encode_url_safe(sample))
        set count to count + 1
    end
    expect B.base64_encoded_len(0) to be 0
    expect B.base64_encoded_len(0, no) to be 0
    expect B.base64_encoded_len(1) to be 4
    expect B.base64_encoded_len(1, no) to be 2
    expect B.base64_encoded_len(2) to be 4
    expect B.base64_encoded_len(2, no) to be 3
    expect B.base64_encoded_len(3) to be 4
    expect B.base64_encoded_len(3, no) to be 4
end
test "base64_encoded_len rejects negative, fractional, and non-number sizes"
    import data_base64_codec to B
    set invalid to [-1, -100, 1.5, "3", nothing, yes]
    for each value in invalid
        set caught to no
        try
            B.base64_encoded_len(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        B.base64_encoded_len(3, "sometimes")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "decode accepts one million encoded characters and rejects beyond the cap"
    import data_base64_codec to B
    set encoded to "A"
    while length(encoded) < 1000000
        set encoded to encoded + encoded
    end
    set encoded to text.slice(encoded, 0, 1000000)
    expect length(encoded) to be 1000000
    set decoded to B.base64_decode(encoded)
    expect length(decoded) to be 750000
    expect decoded[0] to be 0
    expect decoded[749999] to be 0
    set caught to no
    try
        B.base64_decode(encoded + "A")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base64_is_valid accepts valid input at the encoded size cap"
    import data_base64_codec to B
    set encoded to "A"
    while length(encoded) < 1000000
        set encoded to encoded + encoded
    end
    set encoded to text.slice(encoded, 0, 1000000)
    expect B.base64_is_valid(encoded) to be yes
    expect B.base64_is_valid(encoded, "standard") to be yes
    expect B.base64_is_valid(encoded + "A") to be no
end
test "encode accepts one million list bytes and rejects larger lists"
    import data_base64_codec to B
    set encoded to "A"
    while length(encoded) < 1000001
        set encoded to encoded + encoded
    end
    set encoded to text.slice(encoded, 0, 1000000)
    set data to bytes.from_text(encoded)
    expect length(data) to be 1000000
    set output to B.base64_encode(data, no)
    expect length(output) to be 1333334
    set over to bytes.from_text(encoded + "A")
    expect length(over) to be 1000001
    set caught to no
    try
        B.base64_encode(over)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "encode accepts three million text bytes and rejects larger text"
    import data_base64_codec to B
    set text_data to "x"
    while length(text_data) < 3000000
        set text_data to text_data + text_data
    end
    set text_data to text.slice(text_data, 0, 3000000)
    expect length(text_data) to be 3000000
    set encoded to B.base64_encode(text_data)
    expect length(encoded) to be 4000000
    set caught to no
    try
        B.base64_encode(text_data + "x")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "base64_encoded_len aligns with the encoder and decoder input caps"
    import data_base64_codec to B
    expect B.base64_encoded_len(999999) to be 1333332
    expect B.base64_encoded_len(1000000) to be 1333336
    expect B.base64_encoded_len(1000000, no) to be 1333334
    set caught to no
    try
        B.base64_encoded_len(1000001)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.base64_encoded_len(2251799813685247)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "output mode, padding, and variant aliases are accepted"
    import data_base64_codec to B
    expect B.base64_encode("f", "true") to be "Zg=="
    expect B.base64_encode("f", " PAD ") to be "Zg=="
    expect B.base64_encode("f", "padded") to be "Zg=="
    expect B.base64_encode("f", "false") to be "Zg"
    expect B.base64_encode("f", "nopad") to be "Zg"
    expect B.base64_encode("f", "RAW") to be "Zg"
    expect B.base64_encode_url_safe("f", "padded") to be "Zg=="
    expect B.base64_decode("Zg==", "bytes") to be [102]
    expect B.base64_decode("Zg==", "byte") to be [102]
    expect B.base64_decode("Zg==", "list") to be [102]
    expect B.base64_decode("Zg==", "raw") to be [102]
    expect B.base64_decode("Zm9vYmFy", "auto") to be "foobar"
    expect B.base64_decode("//8=", "auto") to be [255, 255]
    expect B.base64_decode("Zm9vYmFy", "string") to be "foobar"
    expect B.base64_decode("Zm9vYmFy", "utf8") to be "foobar"
    expect B.base64_decode("Zm9vYmFy", "UTF-8") to be "foobar"
    expect B.base64_is_valid("Zg==", "std") to be yes
    expect B.base64_is_valid("Zg==", "base64") to be yes
    expect B.base64_is_valid("Zg==", "normal") to be yes
    expect B.base64_is_valid("-_8", "url") to be yes
    expect B.base64_is_valid("-_8", "urlsafe") to be yes
    expect B.base64_is_valid("-_8", "websafe") to be yes
    expect B.base64_is_valid("-_8", "web") to be yes
    expect B.base64_is_valid("Zg==", "any") to be yes
    expect B.base64_is_valid("Zg==", "either") to be yes
end
test "decoder handles NUL bytes and rejects malformed UTF-8"
    import data_base64_codec to B
    set nul to bytes.text([0])
    expect length(nul) to be 1
    expect B.base64_encode([0]) to be "AA=="
    expect B.base64_decode("AA==") to be [0]
    expect B.base64_decode("AA==", "text") to be nul
    expect B.base64_is_valid("AA==") to be yes
    set invalid_utf8 to [[128], [192, 128], [237, 160, 128], [240, 128, 128, 128], [244, 144, 128, 128], [254], [255]]
    for each sample in invalid_utf8
        set caught to no
        try
            B.base64_decode(B.base64_encode(sample), "text")
        catch problem
            set caught to yes
        end
        expect caught to be yes
        expect B.base64_decode(B.base64_encode(sample)) to be sample
    end
end
test "decoder rejects NUL and invalid characters after multibyte input"
    import data_base64_codec to B
    set nul to bytes.text([0])
    set invalid to ["Zm9v" + nul + "YmF", nul + "Zm9v", "Y2Fmw6k" + nul, "Y2Fmw6k!", "Y2Fm" + nul + "w6k"]
    for each value in invalid
        set caught to no
        try
            B.base64_decode(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        expect B.base64_is_valid(value) to be no
    end
end
