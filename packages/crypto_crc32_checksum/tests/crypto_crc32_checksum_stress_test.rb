// Bounded stress coverage for crypto_crc32_checksum: inputs at the documented
// byte limit run within the interpreter step budget, and over-limit inputs are
// rejected by a catchable package error before conversion or scanning.
test "crc32 checksums a list at the input limit within the step budget"
    import crypto_crc32_checksum to C
    set data to []
    set index to 0
    while index < 32768
        append("data", (index * 31 + 7) % 256)
        set index to index + 1
    end
    expect length(data) to be 32768
    set ieee to C.crc32_ieee(data)
    expect ieee to be 2076403928
    expect ieee >= 0 to be yes
    expect ieee <= 4294967295 to be yes
    expect ieee is math.floor(ieee) to be yes
    expect C.crc32_castagnoli("123456789") to be 3808858755
end
test "crc32 checksums text at the input limit within the step budget"
    import crypto_crc32_checksum to C

    to ccc_stress_text(count)
        set ccc_st_chunk to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        set ccc_st_parts to []
        set ccc_st_remaining to count
        while ccc_st_remaining > 0
            if ccc_st_remaining >= 100 then
                append("ccc_st_parts", ccc_st_chunk)
                set ccc_st_remaining to ccc_st_remaining - 100
            else
                append("ccc_st_parts", text.slice(ccc_st_chunk, 0, ccc_st_remaining))
                set ccc_st_remaining to 0
            end
        end
        give back text.join(ccc_st_parts, "")
    end
    set value to ccc_stress_text(32768)
    expect length(value) to be 32768
    set ieee to C.crc32_ieee(value)
    expect ieee to be 3973734371
    expect ieee >= 0 to be yes
    expect ieee <= 4294967295 to be yes
    expect ieee is math.floor(ieee) to be yes
end
test "over-limit lists are rejected before scanning"
    import crypto_crc32_checksum to C
    set data to []
    set index to 0
    while index < 32769
        append("data", index % 256)
        set index to index + 1
    end
    expect length(data) to be 32769
    set caught to no
    try
        C.crc32_ieee(data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(0, data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_verify(data, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.adler32(data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.fnv1a_64(data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.fnv1a_64_hex(data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.verify_checksum(data, "not-a-checksum", "fnv1a_64")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.crc32_ieee("123456789") to be 3421780262
end
test "over-limit text is rejected before conversion or scanning"
    import crypto_crc32_checksum to C

    to ccc_stress_build(count)
        set ccc_sb_chunk to "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
        set ccc_sb_parts to []
        set ccc_sb_remaining to count
        while ccc_sb_remaining > 0
            if ccc_sb_remaining >= 100 then
                append("ccc_sb_parts", ccc_sb_chunk)
                set ccc_sb_remaining to ccc_sb_remaining - 100
            else
                append("ccc_sb_parts", text.slice(ccc_sb_chunk, 0, ccc_sb_remaining))
                set ccc_sb_remaining to 0
            end
        end
        give back text.join(ccc_sb_parts, "")
    end
    set value to ccc_stress_build(32769)
    expect length(value) to be 32769
    set caught to no
    try
        C.crc32_ieee(value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(0, value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.verify_checksum(value, 0)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.fnv1a_64(value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.fnv1a_64_hex(value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.verify_checksum(value, "0", "fnv1a_64")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.crc32_castagnoli("123456789") to be 3808858755
end
test "multibyte text over the byte limit is rejected after conversion"
    import crypto_crc32_checksum to C
    set chunk to "😀😀😀😀😀😀😀😀😀😀"
    set parts to []
    set index to 0
    while index < 900
        append("parts", chunk)
        set index to index + 1
    end
    set value to text.join(parts, "")
    expect length(value) to be 9000
    set caught to no
    try
        C.crc32_ieee(value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.crc32_update(0, value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        C.adler32(value)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    expect C.crc32_ieee("123456789") to be 3421780262
end
test "fnv1a_64 hashes a list at the input limit within the step budget"
    import crypto_crc32_checksum to C
    set data to []
    set index to 0
    while index < 32768
        append("data", (index * 31 + 7) % 256)
        set index to index + 1
    end
    expect length(data) to be 32768
    expect decimal.to_text(C.fnv1a_64(data)) to be "11095681730615714597"
    expect C.fnv1a_64_hex(data) to be "99fbc7bf1e242325"
    expect C.verify_checksum(data, "99fbc7bf1e242325", "fnv1a_64") to be yes
end
test "fnv1a_64 hashes text at the input limit within the step budget"
    import crypto_crc32_checksum to C

    to ccc_stress_fnv_text(count)
        set ccc_sft_chunk to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        set ccc_sft_parts to []
        set ccc_sft_remaining to count
        while ccc_sft_remaining > 0
            if ccc_sft_remaining >= 100 then
                append("ccc_sft_parts", ccc_sft_chunk)
                set ccc_sft_remaining to ccc_sft_remaining - 100
            else
                append("ccc_sft_parts", text.slice(ccc_sft_chunk, 0, ccc_sft_remaining))
                set ccc_sft_remaining to 0
            end
        end
        give back text.join(ccc_sft_parts, "")
    end
    set value to ccc_stress_fnv_text(32768)
    expect length(value) to be 32768
    expect decimal.to_text(C.fnv1a_64(value)) to be "12774616493551559461"
    expect C.fnv1a_64_hex(value) to be "b1488e049ffca325"
    expect C.verify_checksum(value, "b1488e049ffca325", "fnv1a_64") to be yes
end
