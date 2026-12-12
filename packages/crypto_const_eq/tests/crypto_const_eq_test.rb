test "equal_bytes compares byte lists of equal length"
    import crypto_const_eq as C
    expect C.equal_bytes([1, 2, 3], [1, 2, 3]) to be yes
    expect C.equal_bytes([1, 2, 3], [1, 2, 4]) to be no
    expect C.equal_bytes([0, 0, 0], [0, 0, 1]) to be no
    expect C.equal_bytes([255, 128, 0], [255, 128, 0]) to be yes
end

test "equal_bytes compares different lengths without matching prefixes"
    import crypto_const_eq as C
    expect C.equal_bytes([1, 2], [1, 2, 3]) to be no
    expect C.equal_bytes([1, 2, 3], [1, 2]) to be no
    expect C.equal_bytes([], [0]) to be no
    expect C.equal_bytes([0], []) to be no
end

test "equal_bytes handles empty and text inputs"
    import crypto_const_eq as C
    expect C.equal_bytes([], []) to be yes
    expect C.equal_bytes("", "") to be yes
    expect C.equal_bytes("", []) to be yes
    expect C.equal_bytes("abc", "abc") to be yes
    expect C.equal_bytes("abc", "abd") to be no
    expect C.equal_bytes("abc", [97, 98, 99]) to be yes
    expect C.equal_bytes("café", bytes.from_text("café")) to be yes
end

test "equal_bytes rejects values that are not bytes"
    import crypto_const_eq as C
    set caught to no
    try
        C.equal_bytes([256], [0])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_bytes([-1], [0])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_bytes([1.5], [1])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_bytes(["1"], [1])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_bytes(1, [1])
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "equal_text compares text by its UTF-8 bytes"
    import crypto_const_eq as C
    expect C.equal_text("abc", "abc") to be yes
    expect C.equal_text("abc", "abd") to be no
    expect C.equal_text("", "") to be yes
    expect C.equal_text("a", "") to be no
    expect C.equal_text("café", "café") to be yes
    expect C.equal_text("café", "cafe") to be no
end

test "equal_text rejects non-text values"
    import crypto_const_eq as C
    set caught to no
    try
        C.equal_text([97], "a")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_text("a", 1)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "zero_pad left-pads byte lists by default"
    import crypto_const_eq as C
    expect C.zero_pad([1, 2, 3], 5) to be [0, 0, 1, 2, 3]
    expect C.zero_pad([1, 2, 3], 3) to be [1, 2, 3]
    expect C.zero_pad([], 2) to be [0, 0]
    expect C.zero_pad([255], 4) to be [0, 0, 0, 255]
end

test "zero_pad accepts text and an explicit side"
    import crypto_const_eq as C
    expect C.zero_pad("abc", 5) to be [0, 0, 97, 98, 99]
    expect C.zero_pad([1, 2, 3], 5, "right") to be [1, 2, 3, 0, 0]
    expect C.zero_pad("ab", 4, "LEFT") to be [0, 0, 97, 98]
    expect C.zero_pad([1, 2], 4, " right ") to be [1, 2, 0, 0]
end

test "zero_pad rejects impossible lengths and invalid bytes"
    import crypto_const_eq as C
    set caught to no
    try
        C.zero_pad([1, 2, 3], 2)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], -1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], 2.5)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], "4")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], nothing)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([256], 3)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "zero_pad rejects an unknown padding side"
    import crypto_const_eq as C
    set caught to no
    try
        C.zero_pad([1], 3, "middle")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], 3, 1)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "mask_secret keeps a prefix and suffix by default"
    import crypto_const_eq as C
    expect C.mask_secret("supersecretvalue") to be "supe********alue"
    expect C.mask_secret("supersecretvalue", 2) to be "su************ue"
    expect C.mask_secret("supersecretvalue", 2, 3) to be "su***********lue"
end

test "mask_secret fully masks short and empty secrets"
    import crypto_const_eq as C
    expect C.mask_secret("") to be ""
    expect C.mask_secret("short") to be "*****"
    expect C.mask_secret("short", 1) to be "s***t"
    expect C.mask_secret("short", 0, 0) to be "*****"
    expect C.mask_secret("short", 10) to be "*****"
end

test "mask_secret accepts a record of masking options"
    import crypto_const_eq as C
    expect C.mask_secret("token", {prefix: 1, suffix: 1, mask: "#"}) to be "t###n"
    expect C.mask_secret("token", {keep: 2, mask: "#"}) to be "to#en"
    expect C.mask_secret("token", {keep: 2, prefix: 1, suffix: 2}) to be "t**en"
    expect C.mask_secret("token", {mask: "[x]"}) to be "[x][x][x][x][x]"
end

test "mask_secret rejects invalid secrets and options"
    import crypto_const_eq as C
    set caught to no
    try
        C.mask_secret([1, 2])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret(nothing)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", -1)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", 1.5)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", {mask: ""})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", {mask: 1})
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", 1, -1)
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "hex_encode renders text and byte lists as lowercase hex"
    import crypto_const_eq as C
    expect C.hex_encode("abc") to be "616263"
    expect C.hex_encode([0, 15, 16, 255]) to be "000f10ff"
    expect C.hex_encode("") to be ""
    expect C.hex_encode("é") to be "c3a9"
    expect C.hex_encode(bytes.from_text("Redblue")) to be "526564626c7565"
end

test "hex_encode can render uppercase hex"
    import crypto_const_eq as C
    expect C.hex_encode([0, 15, 255], yes) to be "000FFF"
    expect C.hex_encode([0, 15, 255], "upper") to be "000FFF"
    expect C.hex_encode([0, 15, 255], "UPPERCASE") to be "000FFF"
    expect C.hex_encode([0, 15, 255], "lower") to be "000fff"
end

test "hex_encode rejects values that are not text or bytes"
    import crypto_const_eq as C
    set caught to no
    try
        C.hex_encode([256])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.hex_encode(42)
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.hex_encode(["a"])
    catch error
        set caught to yes
    end
    expect caught to be yes
end
