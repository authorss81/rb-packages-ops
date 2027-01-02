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
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_bytes([-1], [0])
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_bytes([1.5], [1])
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_bytes(["1"], [1])
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_bytes(1, [1])
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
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
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.equal_text("a", 1)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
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
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], -1)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], 2.5)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], "4")
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], nothing)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([256], 3)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
end

test "zero_pad rejects an unknown padding side"
    import crypto_const_eq as C
    set caught to no
    try
        C.zero_pad([1], 3, "middle")
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.zero_pad([1], 3, 1)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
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
    expect C.mask_secret("token", {prefix: 1, suffix: 2}) to be "t**en"
    expect C.mask_secret("token", {mask: "[x]"}) to be "[x][x][x][x][x]"
    // Ambiguous keep+prefix/suffix records are rejected rather than silently
    // widening the visible region.
    for each ambiguous_options in [{keep: 2, prefix: 1}, {keep: 2, suffix: 2}, {keep: 2, prefix: 1, suffix: 2}]
        set ambiguous_caught to no
        set ambiguous_message to ""
        try
            C.mask_secret("token", ambiguous_options)
        catch error of Runtime failure
            set ambiguous_caught to yes
            set ambiguous_message to failure.message
        end
        expect ambiguous_caught to be yes
        expect contains(ambiguous_message, "crypto_const_eq:") to be yes
        expect contains(ambiguous_message, "keep cannot be combined with prefix or suffix") to be yes
    end
end

test "mask_secret rejects invalid secrets and options"
    import crypto_const_eq as C
    set caught to no
    try
        C.mask_secret([1, 2])
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret(nothing)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", -1)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", 1.5)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", {mask: ""})
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", {mask: 1})
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.mask_secret("abc", 1, -1)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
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
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.hex_encode(42)
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
    set caught to no
    try
        C.hex_encode(["a"])
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set caught to yes
        end
    end
    expect caught to be yes
end

test "non-finite and oversized numeric boundaries fail closed"
    import crypto_const_eq as C
    // Pure Redblue rejects non-finite literal/arithmetic evaluation at the
    // runtime boundary before values can reach package calls.
    set host_rejected to 0
    try
        set ignored to 1e309
    catch error of Runtime failure
        if contains(failure.message, "is not a finite number") then
            set host_rejected to host_rejected + 1
        end
    end
    try
        set ignored to -1e309
    catch error of Runtime failure
        if contains(failure.message, "is not a finite number") then
            set host_rejected to host_rejected + 1
        end
    end
    try
        set ignored to 1e309 - 1e309
    catch error of Runtime failure
        if contains(failure.message, "is not a finite number") then
            set host_rejected to host_rejected + 1
        end
    end
    expect host_rejected to be 3
    set rejected to yes
    try
        C.equal_bytes([9007199254740992], [0])
        set rejected to no
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set rejected to yes
        else
            set rejected to no
        end
    end
    expect rejected to be yes
    set rejected to yes
    try
        C.zero_pad([1], 9007199254740992)
        set rejected to no
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set rejected to yes
        else
            set rejected to no
        end
    end
    expect rejected to be yes
    set rejected to yes
    try
        C.zero_pad([1], 9007199254740993)
        set rejected to no
    catch error of Runtime failure
        if contains(failure.message, "crypto_const_eq:") then
            set rejected to yes
        else
            set rejected to no
        end
    end
    expect rejected to be yes
    // Finite oversized targets still reach package integer validation.
    set rejected to yes
    try
        C.zero_pad([1], 9007199254740992)
        set rejected to no
    catch error of Runtime failure
        if not contains(failure.message, "must be a safe whole number") then
            set rejected to no
        end
    end
    expect rejected to be yes
    // A finite non-text side is rejected as a type error, independent of target length.
    set rejected to yes
    try
        C.zero_pad([1], 3, 1)
        set rejected to no
    catch error of Runtime failure
        if not contains(failure.message, "padding side must be text") then
            set rejected to no
        end
    end
    expect rejected to be yes
end

test "mask options reject non-finite, oversized and invalid zero-ish boundaries"
    import crypto_const_eq as C
    set bad_lengths to [9007199254740992, 9007199254740993]
    for each bad_length in bad_lengths
        set rejected to yes
        try
            C.mask_secret("abcdefgh", bad_length)
            set rejected to no
        catch error of Runtime failure
            if not contains(failure.message, "must be a safe whole number") then
                set rejected to no
            end
        end
        expect rejected to be yes
        set rejected to yes
        try
            C.mask_secret("abcdefgh", {prefix: bad_length})
            set rejected to no
        catch error of Runtime failure
            if not contains(failure.message, "must be a safe whole number") then
                set rejected to no
            end
        end
        expect rejected to be yes
        set rejected to yes
        try
            C.mask_secret("abcdefgh", {suffix: bad_length})
            set rejected to no
        catch error of Runtime failure
            if not contains(failure.message, "must be a safe whole number") then
                set rejected to no
            end
        end
        expect rejected to be yes
    end
    // Non-finite literal/arithmetic evaluation fails closed at the Redblue
    // runtime boundary before a value reaches package scalar validation.
    // Non-finite values fail at the Redblue runtime boundary before reaching
    // package option validation (covered in the numeric-boundaries test).
    set host_rejected to no
    try
        set ignored to 1e309
    catch error of Runtime failure
        if contains(failure.message, "is not a finite number") then
            set host_rejected to yes
        end
    end
    expect host_rejected to be yes
    // Negative zero normalises to zero and must remain safe at the boundary.
    expect C.mask_secret("abcdefgh", {keep: -0}) to be "********"
    expect C.equal_bytes([-0], [0]) to be yes
    expect C.zero_pad([], 0) to be []
    expect C.mask_secret("abcdefgh", {keep: 1.0}) to be "a******h"
    expect C.mask_secret("abcdefgh", {keep: -0.0}) to be "********"
    expect C.mask_secret("abcdefgh", {prefix: 2.0, suffix: 3.0}) to be "ab***fgh"
    expect C.mask_secret("abcdefgh", {prefix: -0.0, suffix: 1.0}) to be "*******h"
    expect C.zero_pad([1], 3.0) to be [0, 0, 1]
    expect C.zero_pad([1], 3.0, "right") to be [1, 0, 0]
end

test "zero_pad accepts a bounded padding target without mutating input"
    import crypto_const_eq as C
    set source to [7, 8, 9]
    set padded to C.zero_pad(source, 4096)
    expect source to be [7, 8, 9]
    expect length(padded) to be 4096
    expect padded[0] to be 0
    expect padded[4092] to be 0
    expect padded[4093] to be 7
    expect padded[4094] to be 8
    expect padded[4095] to be 9
    set right_padded to C.zero_pad(source, 5, "right")
    expect source to be [7, 8, 9]
    expect right_padded to be [7, 8, 9, 0, 0]
    expect C.equal_bytes([1, 2, 3], [1, 2, 3]) to be yes
    expect source to be [7, 8, 9]
end

test "unicode boundaries, embedded NUL and mixed byte/text values"
    import crypto_const_eq as C
    expect C.equal_text("😀", "😀") to be yes
    expect C.equal_text("😀", "😁") to be no
    expect C.equal_bytes("a\u0000b", [97, 0, 98]) to be yes
    expect C.equal_bytes("a\u0000b", "a\u0000c") to be no
    expect C.hex_encode("😀") to be "f09f9880"
    expect C.hex_encode("a\u0000b") to be "610062"
    expect C.hex_encode([237, 160, 128]) to be "eda080"
    expect C.equal_bytes([237, 160, 128], [237, 160, 128]) to be yes
    expect C.mask_secret("😀😀😀😀😀😀", {keep: 1}) to be "😀****😀"
    expect C.mask_secret("e\u0301e\u0301e\u0301", {keep: 1}) to be "e****\u0301"
    expect C.mask_secret("👨‍👩‍👧‍👦", {keep: 1}) to be "👨*****👦"
    expect C.mask_secret("a\u0000b", {keep: 1}) to be "a*b"
    expect C.equal_bytes(bytes.from_text("café😀"), bytes.from_text("café😀")) to be yes
end

test "hex_encode rejects unsupported styles explicitly"
    import crypto_const_eq as C
    set bad_styles to ["uppper", "", " ", 1, 0, {}, [], "hex", "upper-case"]
    for each bad_style in bad_styles
        set caught to no
        try
            C.hex_encode([0, 15, 255], bad_style)
        catch error of Runtime failure
            if contains(failure.message, "crypto_const_eq:") then
                set caught to yes
            end
        end
        expect caught to be yes
    end
    expect C.hex_encode([0, 15, 255], nothing) to be "000fff"
    expect C.hex_encode([0, 15, 255], no) to be "000fff"
    expect C.hex_encode([0, 15, 255], "lowercase") to be "000fff"
    expect C.hex_encode([0, 15, 255], " uppercase ") to be "000FFF"
end
