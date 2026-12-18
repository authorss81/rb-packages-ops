// Tests for the data_crc32_checksum package.
// Vectors cover the IEEE 802.3 and Castagnoli check values, empty input,
// UTF-8 and byte-list input, every streaming split boundary, verification,
// malformed input, and modulo 2^32 boundaries.
test "crc32_ieee returns zero for empty input"
    import data_crc32_checksum to C
    expect C.crc32_ieee("") to be 0
    expect C.crc32_ieee([]) to be 0
end
test "crc32_ieee matches the standard check value"
    import data_crc32_checksum to C
    expect C.crc32_ieee("123456789") to be 3421780262
    expect C.crc32_ieee([49, 50, 51, 52, 53, 54, 55, 56, 57]) to be 3421780262
end
test "crc32_ieee matches reference vectors"
    import data_crc32_checksum to C
    expect C.crc32_ieee("abc") to be 891568578
    expect C.crc32_ieee("a") to be 3904355907
    expect C.crc32_ieee("hello world") to be 222957957
    expect C.crc32_ieee("The quick brown fox jumps over the lazy dog") to be 1095738169
    expect C.crc32_ieee([0, 255]) to be 1826356594
end
test "crc32_ieee hashes UTF-8 text as its exact bytes"
    import data_crc32_checksum to C
    expect C.crc32_ieee("café") to be 2561491637
    expect C.crc32_ieee([99, 97, 102, 195, 169]) to be 2561491637
end
test "crc32_castagnoli returns zero for empty input"
    import data_crc32_checksum to C
    expect C.crc32_castagnoli("") to be 0
    expect C.crc32_castagnoli([]) to be 0
end
test "crc32_castagnoli matches the standard check value"
    import data_crc32_checksum to C
    expect C.crc32_castagnoli("123456789") to be 3808858755
    expect C.crc32_castagnoli([49, 50, 51, 52, 53, 54, 55, 56, 57]) to be 3808858755
end
test "crc32_castagnoli matches reference vectors"
    import data_crc32_checksum to C
    expect C.crc32_castagnoli("abc") to be 910901175
    expect C.crc32_castagnoli("a") to be 3251651376
    expect C.crc32_castagnoli("hello world") to be 3381945770
    expect C.crc32_castagnoli("The quick brown fox jumps over the lazy dog") to be 576848900
    expect C.crc32_castagnoli([0, 255]) to be 1545348227
    expect C.crc32_castagnoli("café") to be 2636418872
end
test "the two CRC families are different for the standard check value"
    import data_crc32_checksum to C
    expect C.crc32_ieee("123456789") is C.crc32_castagnoli("123456789") to be no
    expect C.crc32_ieee("123456789") to be 3421780262
    expect C.crc32_castagnoli("123456789") to be 3808858755
end
test "crc32_hex returns eight lowercase hexadecimal digits"
    import data_crc32_checksum to C
    expect C.crc32_hex("") to be "00000000"
    expect C.crc32_hex("123456789") to be "cbf43926"
    expect C.crc32_hex("abc") to be "352441c2"
    expect C.crc32_hex("hello world") to be "0d4a1185"
    expect length(C.crc32_hex("anything")) to be 8
end
test "crc32_hex supports the Castagnoli algorithm"
    import data_crc32_checksum to C
    expect C.crc32_hex("", "castagnoli") to be "00000000"
    expect C.crc32_hex("123456789", "castagnoli") to be "e3069283"
    expect C.crc32_hex("123456789", "crc32c") to be "e3069283"
    expect C.crc32_hex("abc", "crc-32c") to be "364b3fb7"
end
test "crc32_update with an initial zero matches the one-shot IEEE checksum"
    import data_crc32_checksum to C
    expect C.crc32_update(0, "123456789") to be C.crc32_ieee("123456789")
    expect C.crc32_update("123456789") to be C.crc32_ieee("123456789")
    expect C.crc32_update("123456789", 0) to be C.crc32_ieee("123456789")
    expect C.crc32_update(nothing, "123456789") to be C.crc32_ieee("123456789")
end
test "crc32_update handles empty chunks without changing the checksum"
    import data_crc32_checksum to C
    set state to C.crc32_update(0, "")
    expect state to be 0
    set state to C.crc32_update(state, [])
    expect state to be 0
    set state to C.crc32_update(state, "abc")
    set state to C.crc32_update(state, "")
    set state to C.crc32_update(state, [])
    expect state to be C.crc32_ieee("abc")
end
test "crc32_update matches the one-shot result at every IEEE split boundary"
    import data_crc32_checksum to C
    set message to "The quick brown fox jumps over the lazy dog"
    set expected to C.crc32_ieee(message)
    set split to 0
    while split <= length(message)
        set left to text.slice(message, 0, split)
        set right to text.slice(message, split, length(message) - split)
        set actual to C.crc32_update(0, left)
        set actual to C.crc32_update(actual, right)
        expect actual to be expected
        set split to split + 1
    end
end
test "crc32_update matches the one-shot result at every Castagnoli split boundary"
    import data_crc32_checksum to C
    set message to "The quick brown fox jumps over the lazy dog"
    set expected to C.crc32_castagnoli(message)
    set split to 0
    while split <= length(message)
        set left to text.slice(message, 0, split)
        set right to text.slice(message, split, length(message) - split)
        set actual to C.crc32_update(0, left, "castagnoli")
        set actual to C.crc32_update(actual, right, "crc32c")
        expect actual to be expected
        set split to split + 1
    end
end
test "crc32_update handles three-way and one-byte chunking"
    import data_crc32_checksum to C
    set message to "abcdefghij"
    set expected to C.crc32_ieee(message)
    set first to text.slice(message, 0, 3)
    set second to text.slice(message, 3, 3)
    set third to text.slice(message, 6, 4)
    set actual to C.crc32_update(0, first)
    set actual to C.crc32_update(actual, second)
    set actual to C.crc32_update(actual, third)
    expect actual to be expected
    set actual to 0
    set index to 0
    while index < length(message)
        set actual to C.crc32_update(actual, text.slice(message, index, 1))
        set index to index + 1
    end
    expect actual to be expected
end
test "crc32_update streams byte lists split after every byte"
    import data_crc32_checksum to C
    set data to [0, 1, 2, 3, 127, 128, 129, 254, 255]
    set expected to C.crc32_ieee(data)
    set actual to 0
    for each byte in data
        set actual to C.crc32_update(actual, [byte])
    end
    expect actual to be expected
    expect C.crc32_update(0, [0, 1, 2], "castagnoli") to be C.crc32_castagnoli([0, 1, 2])
end
test "crc32_update supports an explicit streaming state"
    import data_crc32_checksum to C
    set state to C.crc32_init("ieee")
    set state to C.crc32_update(state, "The quick brown ")
    set state to C.crc32_update(state, "fox jumps over ")
    set state to C.crc32_update(state, "the lazy dog")
    expect state.length to be 43
    expect C.crc32_final(state) to be C.crc32_ieee("The quick brown fox jumps over the lazy dog")
    set state to C.crc32_init("castagnoli")
    set state to C.crc32_update(state, "12345")
    set state to C.crc32_update(state, "6789")
    expect C.crc32_final(state) to be C.crc32_castagnoli("123456789")
    expect C.crc32_final(nothing) to be 0
    expect C.crc32_final(0) to be 0
end
test "crc32_verify accepts numeric, hexadecimal, decimal, and 0x expectations"
    import data_crc32_checksum to C
    expect C.crc32_verify("123456789", 3421780262) to be yes
    expect C.crc32_verify("123456789", "cbf43926") to be yes
    expect C.crc32_verify("123456789", "CBF43926") to be yes
    expect C.crc32_verify("123456789", "0xCBF43926") to be yes
    expect C.crc32_verify("123456789", "3421780262") to be yes
    expect C.crc32_verify("", 0) to be yes
    expect C.crc32_verify("", "00000000") to be yes
end
test "crc32_verify returns false for corrupted checksums without raising"
    import data_crc32_checksum to C
    expect C.crc32_verify("123456789", 3421780263) to be no
    expect C.crc32_verify("123456789", "cbf43927") to be no
    expect C.crc32_verify("123456789", "0xDEADBEEF") to be no
    expect C.crc32_verify("", 1) to be no
    expect C.crc32_verify("abc", "not-a-checksum") to be no
    expect C.crc32_verify("abc", nothing) to be no
    expect C.crc32_verify("abc", 4294967296) to be no
end
test "crc32_verify supports Castagnoli aliases and reversed arguments"
    import data_crc32_checksum to C
    expect C.crc32_verify("123456789", 3808858755, "castagnoli") to be yes
    expect C.crc32_verify("123456789", "e3069283", "crc32c") to be yes
    expect C.crc32_verify("123456789", "0xE3069283", "crc-32c") to be yes
    expect C.crc32_verify("123456789", "cbf43926", "crc32c") to be no
    expect C.crc32_verify(3808858755, "123456789", "castagnoli") to be yes
end
test "crc32 functions reject malformed byte lists"
    import data_crc32_checksum to C
    set bad to [[-1], [256], [1.5], ["a"], [nothing], [yes]]
    for each value in bad
        set caught to no
        try
            C.crc32_ieee(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
        set caught to no
        try
            C.crc32_castagnoli(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
end
test "crc32 functions reject unsupported data and algorithms"
    import data_crc32_checksum to C
    set bad_data to [42, yes, nothing, {value: 1}]
    for each value in bad_data
        set caught to no
        try
            C.crc32_ieee(value)
        catch problem
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        C.crc32_hex("abc", "sha999")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_verify("abc", 0, "sha999")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "crc32_update validates running checksum bounds"
    import data_crc32_checksum to C
    set caught to no
    try
        C.crc32_update(4294967296, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(-1, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(1.5, "abc")
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "checksums stay within the unsigned 32-bit range for boundary bytes"
    import data_crc32_checksum to C
    set data to [0, 255, 0, 255, 255, 0]
    set ieee to C.crc32_ieee(data)
    set castagnoli to C.crc32_castagnoli(data)
    expect ieee >= 0 to be yes
    expect ieee <= 4294967295 to be yes
    expect castagnoli >= 0 to be yes
    expect castagnoli <= 4294967295 to be yes
    expect ieee is math.floor(ieee) to be yes
    expect castagnoli is math.floor(castagnoli) to be yes
    expect C.crc32_hex(data) to be "561aafb0"
    expect C.crc32_hex(data, "castagnoli") to be "c5a41d02"
end
test "crc32_hex accepts uppercase output without changing the value"
    import data_crc32_checksum to C
    expect C.crc32_hex("123456789", "upper") to be "CBF43926"
    expect C.crc32_hex("123456789", "uppercase") to be "CBF43926"
end
test "crc32_update one-shot with an algorithm name matches the named one-shot"
    import data_crc32_checksum to C
    expect C.crc32_update("123456789", "ieee") to be C.crc32_ieee("123456789")
    expect C.crc32_update("123456789", "castagnoli") to be C.crc32_castagnoli("123456789")
    expect C.crc32_update("123456789", "crc32c") to be C.crc32_castagnoli("123456789")
    expect C.crc32_update("123456789", 0, "crc32c") to be C.crc32_castagnoli("123456789")
end
test "crc32_ieee and crc32_castagnoli accept an initial running checksum"
    import data_crc32_checksum to C
    set first to C.crc32_ieee("1234")
    expect C.crc32_ieee("56789", first) to be C.crc32_ieee("123456789")
    set first to C.crc32_castagnoli("1234")
    expect C.crc32_castagnoli("56789", first) to be C.crc32_castagnoli("123456789")
end
test "CRC-32 IEEE and Castagnoli match RFC 3720 and standard block vectors"
    import data_crc32_checksum to C
    set zeros to []
    set ones to []
    set ascending to []
    set descending to []
    set index to 0
    while index < 32
        append("zeros", 0)
        append("ones", 255)
        append("ascending", index)
        append("descending", 31 - index)
        set index to index + 1
    end
    expect C.crc32_castagnoli(zeros) to be 2324772522
    expect C.crc32_castagnoli(ones) to be 1655221059
    expect C.crc32_castagnoli(ascending) to be 1188919630
    expect C.crc32_castagnoli(descending) to be 289397596
    expect C.crc32_ieee(zeros) to be 420107693
    expect C.crc32_ieee(ones) to be 4285311755
    expect C.crc32_ieee(ascending) to be 2435219082
    expect C.crc32_ieee(descending) to be 2595286898
    expect C.crc32_hex(zeros, "crc32c") to be "8a9136aa"
    expect C.crc32_hex(ones) to be "ff6cab0b"
    expect C.crc32_verify(zeros, "8a9136aa", "crc32c") to be yes
    expect C.crc32_verify(ascending, "91267e8a", "ieee") to be yes
end
test "crc32 accepts standard catalogue algorithm aliases"
    import data_crc32_checksum to C
    expect C.crc32_hex("123456789", "crc32_ieee") to be "cbf43926"
    expect C.crc32_hex("123456789", "crc32/ieee") to be "cbf43926"
    expect C.crc32_hex("123456789", "CRC-32/ISO-HDLC") to be "cbf43926"
    expect C.crc32_hex("123456789", "crc32/iscsi") to be "e3069283"
    expect C.crc32_hex("123456789", "CRC-32C/iSCSI") to be "e3069283"
    expect C.crc32_update("123456789", "crc-32/iso-hdlc") to be C.crc32_ieee("123456789")
    expect C.crc32_update("123456789", "crc-32c/iscsi") to be C.crc32_castagnoli("123456789")
end
