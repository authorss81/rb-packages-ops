// Nominal and edge-case tests for crypto_crc32_checksum.
// Vectors cover the IEEE 802.3 and Castagnoli check values, empty input,
// UTF-8 and byte-list input, streaming splits, verification, Adler-32,
// FNV-1a 64, malformed input, and modulo 2^32 boundaries.
test "crc32_ieee returns zero for empty input"
    import crypto_crc32_checksum to C
    expect C.crc32_ieee("") to be 0
    expect C.crc32_ieee([]) to be 0
    expect C.crc32_bytes("") to be 0
    expect C.crc32_bytes([]) to be 0
end
test "crc32_ieee matches the standard check value"
    import crypto_crc32_checksum to C
    expect C.crc32_ieee("123456789") to be 3421780262
    expect C.crc32_ieee([49, 50, 51, 52, 53, 54, 55, 56, 57]) to be 3421780262
    expect C.crc32_bytes("123456789") to be 3421780262
end
test "crc32_ieee matches reference vectors"
    import crypto_crc32_checksum to C
    expect C.crc32_ieee("abc") to be 891568578
    expect C.crc32_ieee("a") to be 3904355907
    expect C.crc32_ieee("hello world") to be 222957957
    expect C.crc32_ieee("The quick brown fox jumps over the lazy dog") to be 1095738169
    expect C.crc32_ieee([0, 255]) to be 1826356594
end
test "crc32_ieee hashes UTF-8 text as its exact bytes"
    import crypto_crc32_checksum to C
    expect C.crc32_ieee("café") to be 2561491637
    expect C.crc32_ieee([99, 97, 102, 195, 169]) to be 2561491637
end
test "crc32_castagnoli returns zero for empty input"
    import crypto_crc32_checksum to C
    expect C.crc32_castagnoli("") to be 0
    expect C.crc32_castagnoli([]) to be 0
end
test "crc32_castagnoli matches the standard check value"
    import crypto_crc32_checksum to C
    expect C.crc32_castagnoli("123456789") to be 3808858755
    expect C.crc32_castagnoli([49, 50, 51, 52, 53, 54, 55, 56, 57]) to be 3808858755
end
test "crc32_castagnoli matches reference vectors"
    import crypto_crc32_checksum to C
    expect C.crc32_castagnoli("abc") to be 910901175
    expect C.crc32_castagnoli("a") to be 3251651376
    expect C.crc32_castagnoli("hello world") to be 3381945770
    expect C.crc32_castagnoli("The quick brown fox jumps over the lazy dog") to be 576848900
    expect C.crc32_castagnoli([0, 255]) to be 1545348227
    expect C.crc32_castagnoli("café") to be 2636418872
end
test "the two CRC families differ for the standard check value"
    import crypto_crc32_checksum to C
    expect C.crc32_ieee("123456789") is C.crc32_castagnoli("123456789") to be no
    expect C.crc32_ieee("123456789") to be 3421780262
    expect C.crc32_castagnoli("123456789") to be 3808858755
end
test "crc32_hex returns eight lowercase hexadecimal digits"
    import crypto_crc32_checksum to C
    expect C.crc32_hex("") to be "00000000"
    expect C.crc32_hex("123456789") to be "cbf43926"
    expect C.crc32_hex("abc") to be "352441c2"
    expect C.crc32_hex("hello world") to be "0d4a1185"
    expect length(C.crc32_hex("anything")) to be 8
end
test "crc32_hex supports the Castagnoli algorithm"
    import crypto_crc32_checksum to C
    expect C.crc32_hex("", "castagnoli") to be "00000000"
    expect C.crc32_hex("123456789", "castagnoli") to be "e3069283"
    expect C.crc32_hex("123456789", "crc32c") to be "e3069283"
    expect C.crc32_hex("abc", "crc-32c") to be "364b3fb7"
end
test "crc32_update with an initial zero matches the one-shot IEEE checksum"
    import crypto_crc32_checksum to C
    expect C.crc32_update(0, "123456789") to be C.crc32_ieee("123456789")
    expect C.crc32_update("123456789") to be C.crc32_ieee("123456789")
    expect C.crc32_update("123456789", 0) to be C.crc32_ieee("123456789")
    expect C.crc32_update(nothing, "123456789") to be C.crc32_ieee("123456789")
end
test "crc32_update handles empty chunks without changing the checksum"
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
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
    expect C.crc32_final_raw(nothing) to be 0
    expect C.crc32_final_raw(0) to be 0
end
test "crc32_verify accepts numeric, hexadecimal, decimal, and 0x expectations"
    import crypto_crc32_checksum to C
    expect C.crc32_verify("123456789", 3421780262) to be yes
    expect C.crc32_verify("123456789", "cbf43926") to be yes
    expect C.crc32_verify("123456789", "CBF43926") to be yes
    expect C.crc32_verify("123456789", "0xCBF43926") to be yes
    expect C.crc32_verify("123456789", "3421780262") to be yes
    expect C.crc32_verify("", 0) to be yes
    expect C.crc32_verify("", "00000000") to be yes
end
test "crc32_verify returns false for corrupted checksums without raising"
    import crypto_crc32_checksum to C
    expect C.crc32_verify("123456789", 3421780263) to be no
    expect C.crc32_verify("123456789", "cbf43927") to be no
    expect C.crc32_verify("123456789", "0xDEADBEEF") to be no
    expect C.crc32_verify("", 1) to be no
    expect C.crc32_verify("abc", "not-a-checksum") to be no
    expect C.crc32_verify("abc", nothing) to be no
    expect C.crc32_verify("abc", 4294967296) to be no
end
test "crc32_verify supports Castagnoli aliases and data-first arguments"
    import crypto_crc32_checksum to C
    expect C.crc32_verify("123456789", 3808858755, "castagnoli") to be yes
    expect C.crc32_verify("123456789", "e3069283", "crc32c") to be yes
    expect C.crc32_verify("123456789", "0xE3069283", "crc-32c") to be yes
    expect C.crc32_verify("123456789", "cbf43926", "crc32c") to be no
    expect C.crc32_verify("123456789", 3808858755, "castagnoli") to be yes
end
test "crc32 functions reject malformed byte lists"
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
    expect C.crc32_hex("123456789", "upper") to be "CBF43926"
    expect C.crc32_hex("123456789", "uppercase") to be "CBF43926"
end
test "crc32_update one-shot with an algorithm name matches the named one-shot"
    import crypto_crc32_checksum to C
    expect C.crc32_update("123456789", "ieee") to be C.crc32_ieee("123456789")
    expect C.crc32_update("123456789", "castagnoli") to be C.crc32_castagnoli("123456789")
    expect C.crc32_update("123456789", "crc32c") to be C.crc32_castagnoli("123456789")
    expect C.crc32_update("123456789", 0, "crc32c") to be C.crc32_castagnoli("123456789")
end
test "crc32_ieee and crc32_castagnoli accept an initial running checksum"
    import crypto_crc32_checksum to C
    set first to C.crc32_ieee("1234")
    expect C.crc32_ieee("56789", first) to be C.crc32_ieee("123456789")
    set first to C.crc32_castagnoli("1234")
    expect C.crc32_castagnoli("56789", first) to be C.crc32_castagnoli("123456789")
end
test "CRC-32 IEEE and Castagnoli match RFC 3720 and standard block vectors"
    import crypto_crc32_checksum to C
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
    import crypto_crc32_checksum to C
    expect C.crc32_hex("123456789", "crc32_ieee") to be "cbf43926"
    expect C.crc32_hex("123456789", "crc32/ieee") to be "cbf43926"
    expect C.crc32_hex("123456789", "CRC-32/ISO-HDLC") to be "cbf43926"
    expect C.crc32_hex("123456789", "crc32/iscsi") to be "e3069283"
    expect C.crc32_hex("123456789", "CRC-32C/iSCSI") to be "e3069283"
    expect C.crc32_update("123456789", "crc-32/iso-hdlc") to be C.crc32_ieee("123456789")
    expect C.crc32_update("123456789", "crc-32c/iscsi") to be C.crc32_castagnoli("123456789")
    expect C.verify_checksum("123456789", "cbf43926", "CRC-32/ISO-HDLC") to be yes
    expect C.verify_checksum("123456789", "e3069283", "CRC-32C/iSCSI") to be yes
end
test "adler32 matches the reference values"
    import crypto_crc32_checksum to C
    expect C.adler32("") to be 1
    expect C.adler32([]) to be 1
    expect C.adler32("abc") to be 38600999
    expect C.adler32([97, 98, 99]) to be 38600999
    expect C.adler32("123456789") to be 152961502
    expect C.adler32("hello world") to be 436929629
    expect C.adler32([0, 255]) to be 16843008
end
test "fnv1a_64 matches the reference values exactly"
    import crypto_crc32_checksum to C
    expect decimal.to_text(C.fnv1a_64("")) to be "14695981039346656037"
    expect C.fnv1a_64_hex("") to be "cbf29ce484222325"
    expect decimal.to_text(C.fnv1a_64("abc")) to be "16654208175385433931"
    expect decimal.to_text(C.fnv1a_64("123456789")) to be "492395637191921148"
    expect decimal.to_text(C.fnv1a_64("hello world")) to be "8618312879776256743"
    expect C.fnv1a_64_hex("abc") to be "e71fa2190541574b"
    expect C.fnv1a_64_hex("123456789") to be "06d5573923c6cdfc"
    expect C.fnv1a_64_hex("café") to be "48e8823acfa40d89"
    expect C.fnv1a_64_hex([99, 97, 102, 195, 169]) to be "48e8823acfa40d89"
    expect C.fnv1a_64_hex([0, 255]) to be "0831c907b4ea2b60"
    expect length(C.fnv1a_64_hex("a")) to be 16
    expect C.fnv1a_64_hex("a") to be "af63dc4c8601ec8c"
end
test "verify_checksum dispatches across all supported algorithms"
    import crypto_crc32_checksum to C
    expect C.verify_checksum("abc", 891568578) to be yes
    expect C.verify_checksum("abc", "352441c2") to be yes
    expect C.verify_checksum("abc", "0x352441C2") to be yes
    expect C.verify_checksum("abc", 0) to be no
    expect C.verify_checksum("abc", "00000000") to be no
    expect C.verify_checksum("abc", "891568578") to be yes
    expect C.verify_checksum("abc", 910901175, "crc32c") to be yes
    expect C.verify_checksum("abc", "364b3fb7", "castagnoli") to be yes
    expect C.verify_checksum("abc", 38600999, "adler32") to be yes
    expect C.verify_checksum("abc", "024d0127", "adler") to be yes
    expect C.verify_checksum("", 1, "adler32") to be yes
    expect C.verify_checksum("abc", "16654208175385433931", "fnv1a_64") to be yes
    expect C.verify_checksum("abc", "e71fa2190541574b", "fnv1a_64") to be yes
    expect C.verify_checksum("abc", "0xE71FA2190541574B", "fnv") to be yes
    expect C.verify_checksum("abc", "16654208175385433932", "fnv1a") to be no
    expect C.verify_checksum("abc", C.fnv1a_64("abc"), "fnv1a_64") to be yes
end
test "verify_checksum rejects an unknown algorithm"
    import crypto_crc32_checksum to C
    set caught to no
    try
        C.verify_checksum("abc", 0, "sha999")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.verify_checksum("abc", 0, 42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
