// Golden-matrix regression vectors.
//
// The expected matrices were generated with the independent byte-mode QR
// implementation from Python `qrcode` (BSD-2-Clause) and cross-checked against
// ISO/IEC 18004:2015. They pin the format-information table, mask application,
// data placement, Reed-Solomon codewords, alignment patterns, and version
// information words so regressions in any of those layers are caught.
test "reference matrix HELLO v1 M mask0"
    import media_qr_encode to Q
    set res to Q.qr_encode("HELLO", {ecc: "M", version: 1, mask: 0})
    set expected to ""
    set expected to expected + "111111100111001111111\n"
    set expected to expected + "100000101011001000001\n"
    set expected to expected + "101110100010001011101\n"
    set expected to expected + "101110100011001011101\n"
    set expected to expected + "101110101010101011101\n"
    set expected to expected + "100000100110101000001\n"
    set expected to expected + "111111101010101111111\n"
    set expected to expected + "000000000101100000000\n"
    set expected to expected + "101010100101000010010\n"
    set expected to expected + "101010000110001000010\n"
    set expected to expected + "000001100110100011111\n"
    set expected to expected + "101011010110001000010\n"
    set expected to expected + "011001110110101010100\n"
    set expected to expected + "000000001011010100110\n"
    set expected to expected + "111111100001011100111\n"
    set expected to expected + "100000100011110110000\n"
    set expected to expected + "101110101011011100111\n"
    set expected to expected + "101110100100001100110\n"
    set expected to expected + "101110101010100010101\n"
    set expected to expected + "100000100110001010010\n"
    set expected to expected + "111111101010101100111"
    set actual to ""
    set y to 0
    while y < length(res.matrix)
        if y > 0 then
            set actual to actual + "\n"
        end
        set x to 0
        while x < length(res.matrix[y])
            set actual to actual + to_text(res.matrix[y][x])
            set x to x + 1
        end
        set y to y + 1
    end
    expect actual to be expected
end
test "reference matrix HELLO v1 H mask3"
    import media_qr_encode to Q
    set res to Q.qr_encode("HELLO", {ecc: "H", version: 1, mask: 3})
    set expected to ""
    set expected to expected + "111111100000101111111\n"
    set expected to expected + "100000100111101000001\n"
    set expected to expected + "101110100000101011101\n"
    set expected to expected + "101110100100101011101\n"
    set expected to expected + "101110101111001011101\n"
    set expected to expected + "100000100100101000001\n"
    set expected to expected + "111111101010101111111\n"
    set expected to expected + "000000001000100000000\n"
    set expected to expected + "001100111110011010000\n"
    set expected to expected + "110010000000000001100\n"
    set expected to expected + "111101111000101000011\n"
    set expected to expected + "001000011110111111010\n"
    set expected to expected + "100000100011011100101\n"
    set expected to expected + "000000001111110000101\n"
    set expected to expected + "111111101101101100000\n"
    set expected to expected + "100000100100111111110\n"
    set expected to expected + "101110100000110111011\n"
    set expected to expected + "101110101111100011110\n"
    set expected to expected + "101110101110110100100\n"
    set expected to expected + "100000100111010110001\n"
    set expected to expected + "111111100111001100000"
    set actual to ""
    set y to 0
    while y < length(res.matrix)
        if y > 0 then
            set actual to actual + "\n"
        end
        set x to 0
        while x < length(res.matrix[y])
            set actual to actual + to_text(res.matrix[y][x])
            set x to x + 1
        end
        set y to y + 1
    end
    expect actual to be expected
end
test "reference checksums for high versions"
    import media_qr_encode to Q
    set v7 to Q.qr_encode("HELLO", {ecc: "L", version: 7, mask: 0})
    set v10 to Q.qr_encode("HELLO", {ecc: "Q", version: 10, mask: 3})
    expect length(v7.matrix) to be 45
    expect length(v10.matrix) to be 57
    set checksum_v7 to 0
    for each row in v7.matrix
        for each cell in row
            set checksum_v7 to (checksum_v7 * 31 + cell) % 1000000007
        end
    end
    expect checksum_v7 to be 483753171
    set checksum_v10 to 0
    for each row in v10.matrix
        for each cell in row
            set checksum_v10 to (checksum_v10 * 31 + cell) % 1000000007
        end
    end
    expect checksum_v10 to be 895100526
end
