// Bounded stress coverage for data_crc32_checksum: inputs at the documented
// byte limit run within the interpreter step budget, and over-limit inputs are
// rejected by a catchable package error before conversion or scanning.

test "crc32 checksums a list at the input limit within the step budget"
    import data_crc32_checksum to C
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
    import data_crc32_checksum to C

    to dcx_stress_text(count)
        set dcx_st_chunk to "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"
        set dcx_st_parts to []
        set dcx_st_remaining to count
        while dcx_st_remaining > 0
            if dcx_st_remaining >= 100 then
                append("dcx_st_parts", dcx_st_chunk)
                set dcx_st_remaining to dcx_st_remaining - 100
            else
                append("dcx_st_parts", text.slice(dcx_st_chunk, 0, dcx_st_remaining))
                set dcx_st_remaining to 0
            end
        end
        give back text.join(dcx_st_parts, "")
    end
    set value to dcx_stress_text(32768)
    expect length(value) to be 32768
    set ieee to C.crc32_ieee(value)
    expect ieee to be 3973734371
    expect ieee >= 0 to be yes
    expect ieee <= 4294967295 to be yes
    expect ieee is math.floor(ieee) to be yes
end
test "over-limit lists are rejected before scanning"
    import data_crc32_checksum to C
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
    expect C.crc32_ieee("123456789") to be 3421780262
end
test "over-limit text is rejected before conversion or scanning"
    import data_crc32_checksum to C

    to dcx_stress_build(count)
        set dcx_sb_chunk to "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"
        set dcx_sb_parts to []
        set dcx_sb_remaining to count
        while dcx_sb_remaining > 0
            if dcx_sb_remaining >= 100 then
                append("dcx_sb_parts", dcx_sb_chunk)
                set dcx_sb_remaining to dcx_sb_remaining - 100
            else
                append("dcx_sb_parts", text.slice(dcx_sb_chunk, 0, dcx_sb_remaining))
                set dcx_sb_remaining to 0
            end
        end
        give back text.join(dcx_sb_parts, "")
    end
    set value to dcx_stress_build(32769)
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
    expect C.crc32_castagnoli("123456789") to be 3808858755
end
test "multibyte text over the byte limit is rejected after conversion"
    import data_crc32_checksum to C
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
    expect C.crc32_ieee("123456789") to be 3421780262
end
