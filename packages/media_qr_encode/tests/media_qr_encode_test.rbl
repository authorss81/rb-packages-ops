test "qr_version picks smallest version for short byte input"
    import media_qr_encode to Q
    expect Q.qr_version("HELLO WORLD", "M") to be 1
    expect Q.qr_version("A", "H") to be 1
    expect Q.qr_version("", "L") to be 1
end

test "qr_version respects ecc and forced version"
    import media_qr_encode to Q
    expect Q.qr_version("HELLO WORLD", "L") to be 1
    expect Q.qr_version("HELLO WORLD", "Q") to be 1
    expect Q.qr_version("HELLO WORLD", "H") to be 2
    expect Q.qr_version("HELLO WORLD", {ecc: "M", version: 2}) to be 2
end

test "qr_matrix returns square matrix of correct size"
    import media_qr_encode to Q
    set m to Q.qr_matrix("Hi", {ecc: "M", mask: 0})
    expect length(m) to be 21
    expect length(m[0]) to be 21
    expect length(m[20]) to be 21
end

test "qr_matrix cells are only 0 or 1"
    import media_qr_encode to Q
    set m to Q.qr_matrix("ABC", {ecc: "M", mask: 0})
    set ok to yes
    for each row in m
        for each cell in row
            if cell is not 0 and cell is not 1 then
                set ok to no
            end
        end
    end
    expect ok to be yes
end

test "qr_matrix has finder pattern anchors"
    import media_qr_encode to Q
    set m to Q.qr_matrix("test", {ecc: "M", mask: 0})
    expect m[0][0] to be 1
    expect m[0][6] to be 1
    expect m[6][0] to be 1
    expect m[6][6] to be 1
    expect m[0][1] to be 1
    expect m[1][1] to be 0
    expect m[3][3] to be 1
end

test "qr_encode returns full result record"
    import media_qr_encode to Q
    set res to Q.qr_encode("HELLO", {ecc: "M", mask: 2, quiet: 4})
    expect res.version to be 1
    expect res.mask to be 2
    expect res.ecc to be "M"
    expect res.size to be 21
    expect res.quiet to be 4
    expect length(res.matrix) to be 21
    expect length(res.modules) to be 21
    expect is_text(res.text) to be yes
    expect is_text(res.svg) to be yes
end

test "qr_encode forced mask is deterministic"
    import media_qr_encode to Q
    set a to Q.qr_encode("HELLO WORLD", {ecc: "M", mask: 3})
    set b to Q.qr_encode("HELLO WORLD", {ecc: "M", mask: 3})
    expect a.mask to be 3
    expect b.mask to be 3
    expect a.text to be b.text
    expect a.svg to be b.svg
    expect length(a.matrix) to be length(b.matrix)
end

test "qr_mask returns chosen mask in range"
    import media_qr_encode to Q
    set m to Q.qr_mask("Hello", "M")
    set in_range to no
    if m >= 0 and m <= 7 then
        set in_range to yes
    end
    expect in_range to be yes
end

test "qr_encode auto mask picks valid mask"
    import media_qr_encode to Q
    set res to Q.qr_encode("12345", {ecc: "L"})
    set in_range to no
    if res.mask >= 0 and res.mask <= 7 then
        set in_range to yes
    end
    expect in_range to be yes
    expect res.version to be 1
end

test "qr_encode text rendering uses quiet zone and dark modules"
    import media_qr_encode to Q
    set res to Q.qr_encode("A", {ecc: "L", mask: 0, quiet: 2})
    expect contains(res.text, "##") to be yes
    set lines to text.split(res.text, "\n")
    expect length(lines) to be 25
    expect length(lines[0]) to be 50
end

test "qr_encode svg contains svg root and path"
    import media_qr_encode to Q
    set res to Q.qr_encode("SVG", {ecc: "M", mask: 1, quiet: 4})
    expect contains(res.svg, "<svg") to be yes
    expect contains(res.svg, "viewBox=\"0 0 29 29\"") to be yes
    expect contains(res.svg, "<path") to be yes
    expect contains(res.svg, "</svg>") to be yes
end

test "qr_encode accepts byte list input"
    import media_qr_encode to Q
    set from_text to Q.qr_encode("ABC", {ecc: "M", mask: 0})
    set from_bytes to Q.qr_encode([65, 66, 67], {ecc: "M", mask: 0})
    expect from_text.text to be from_bytes.text
    expect from_text.version to be 1
end

test "qr_version grows for longer data"
    import media_qr_encode to Q
    set short_v to Q.qr_version("hello", "H")
    set long_v to Q.qr_version("This is a longer message that should need a bigger QR version.", "H")
    expect short_v to be 1
    set grew to no
    if long_v > short_v then
        set grew to yes
    end
    expect grew to be yes
end

test "qr_encode rejects invalid ecc"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode("hi", {ecc: "Z"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "qr_encode rejects invalid mask"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode("hi", {mask: 8})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught2 to no
    try
        Q.qr_encode("hi", {mask: -1})
    catch problem
        set caught2 to yes
    end
    expect caught2 to be yes
end

test "qr_encode rejects invalid version"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode("hi", {version: 0})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught2 to no
    try
        Q.qr_encode("hi", {version: 11})
    catch problem
        set caught2 to yes
    end
    expect caught2 to be yes
end

test "qr_encode rejects data too long for forced version"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode("This is definitely too long for version 1 at H ecc", {ecc: "H", version: 1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "qr_encode rejects invalid byte list"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode([256], {ecc: "M"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught2 to no
    try
        Q.qr_encode([1.5], {ecc: "M"})
    catch problem
        set caught2 to yes
    end
    expect caught2 to be yes
end

test "qr_encode rejects bad data type"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode(123, {ecc: "M"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "qr_encode rejects negative quiet zone"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode("ok", {quiet: -1})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "qr_version matches byte capacities at version 1 boundaries"
    import media_qr_encode to Q
    expect Q.qr_version("ABCDEFGHIJKLMNOPQ", "L") to be 1
    expect Q.qr_version("ABCDEFGHIJKLMNOPQR", "L") to be 2
    expect Q.qr_version("ABCDEFGHIJKLMN", "M") to be 1
    expect Q.qr_version("ABCDEFGHIJKLMNO", "M") to be 2
    expect Q.qr_version("ABCDEFGHIJK", "Q") to be 1
    expect Q.qr_version("ABCDEFGHIJKL", "Q") to be 2
    expect Q.qr_version("ABCDEFG", "H") to be 1
    expect Q.qr_version("ABCDEFGH", "H") to be 2
end

test "qr_version still allows an explicitly forced version with spare room"
    import media_qr_encode to Q
    expect Q.qr_version("ABC", {ecc: "H", version: 5}) to be 5
    expect Q.qr_version("ABC", {ecc: "L", version: 10}) to be 10
end

test "qr_encode handles an empty payload"
    import media_qr_encode to Q
    set res to Q.qr_encode("", {ecc: "M", mask: 0, quiet: 0})
    expect res.version to be 1
    expect res.size to be 21
    expect length(res.matrix) to be 21
    set lines to text.split(res.text, "\n")
    expect length(lines) to be 21
    expect length(lines[0]) to be 42
end

test "qr_encode honours a zero quiet zone"
    import media_qr_encode to Q
    set res to Q.qr_encode([0, 255], {ecc: "L", mask: 1, quiet: 0})
    set lines to text.split(res.text, "\n")
    expect length(lines) to be 21
    expect length(lines[20]) to be 42
    expect contains(res.svg, "viewBox=\"0 0 21 21\"") to be yes
end

test "qr_encode supports every ECC level"
    import media_qr_encode to Q
    for each level in ["L", "M", "Q", "H"]
        set res to Q.qr_encode("edge", {ecc: level, mask: 0})
        expect res.ecc to be level
        expect res.version to be 1
        expect length(res.matrix) to be 21
    end
end

test "qr_mask returns an explicitly forced mask"
    import media_qr_encode to Q
    expect Q.qr_mask("Hello", {ecc: "M", mask: 6}) to be 6
    expect Q.qr_mask("Hello", {ecc: "H", mask: 0}) to be 0
end

test "qr_encode rejects unknown options"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode("ok", {ecc: "M", speed: 9})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "qr_encode rejects an options value that is neither text nor record"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode("ok", 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "qr_encode rejects data larger than the version 10 capacity"
    import media_qr_encode to Q
    set data to []
    set i to 0
    while i < 300
        set data to push(data, 65)
        set i to i + 1
    end
    set caught to no
    try
        Q.qr_encode(data, {ecc: "L"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "qr_encode rejects byte lists with negative values"
    import media_qr_encode to Q
    set caught to no
    try
        Q.qr_encode([65, -1], {ecc: "M"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
