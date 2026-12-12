// Regression coverage for the round-1 review findings: lacing-table versus
// page disambiguation, unsafe bare-number granule positions, structural
// validation in validate_crc, and bounded CRC hashing.

test "lacing_segments reads an OggS-prefixed table as a table, not a page"
    import media_ogg_page to P
    set table to [79, 103, 103, 83]
    while length(table) < 34
        append("table", 7)
    end
    set info to P.lacing_segments(table)
    expect info.count to be 34
    expect info.segment_count to be 34
    expect info.body_length to be 578
    set forced to P.lacing_segments(table, no)
    expect forced.count to be 34
    expect forced.body_length to be 578
    set page to P.build_page({body: [1, 2, 3], segments: [3], sequence: 2})
    set automatic to P.lacing_segments(page)
    expect automatic.from_page to be yes
    expect automatic.segments to be [3]
    expect automatic.body_length to be 3
    set explicit to P.page_lacing(page)
    expect explicit.from_page to be yes
    expect explicit.segments to be [3]
    set as_table to P.lacing_segments(page, no)
    expect as_table.count to be length(page)
    set caught to no
    try
        P.lacing_segments([1, 2, 3], yes)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.lacing_segments([1], "yes")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "build_page rejects bare-number granule positions above the exact range"
    import media_ogg_page to P
    set unsafe_numbers to [9007199254740992, 9007199254740993, 9223372036854775807]
    for each value in unsafe_numbers
        set caught to no
        set message to ""
        try
            P.build_page({body: [1], segments: [1], granule_position: value})
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "decimal or text") to be yes
    end
    set safe_max to 9007199254740991
    set max_page to P.build_page({body: [1], segments: [1], granule_position: safe_max})
    set max_header to P.parse_page_header(max_page)
    expect max_header.ok to be yes
    expect max_header.granule_position to be safe_max
    set safe_min to -9007199254740991
    set min_page to P.build_page({body: [1], segments: [1], granule_position: safe_min})
    set min_header to P.parse_page_header(min_page)
    expect min_header.ok to be yes
    expect min_header.granule_position to be safe_min
    set exact_page to P.build_page({body: [1], segments: [1], granule_position: decimal.from_text("9223372036854775807")})
    set exact_header to P.parse_page_header(exact_page)
    expect exact_header.ok to be yes
    expect exact_header.granule_position to be decimal.from_text("9223372036854775807")
end

test "validate_crc rejects structurally invalid version and header type"
    import media_ogg_page to P
    set bad_version_page to P.build_page({body: [1], segments: [1], version: 5})
    expect P.validate_crc(bad_version_page) to be no
    set bad_version to P.parse_page_header(bad_version_page)
    expect bad_version.ok to be no
    expect bad_version.error_code to be "bad_version"
    set page to P.build_page({body: [1], segments: [1]})
    set bad_flags to []
    set index to 0
    while index < length(page)
        if index is 5 then
            append("bad_flags", 8)
        else
            append("bad_flags", page[index])
        end
        set index to index + 1
    end
    set bad_flags_crc to P.compute_crc32(bad_flags, yes)
    set bad_flags_fixed to []
    set index to 0
    while index < length(bad_flags)
        if index is 22 then
            append("bad_flags_fixed", bad_flags_crc % 256)
        else if index is 23 then
            append("bad_flags_fixed", math.floor(bad_flags_crc / 256) % 256)
        else if index is 24 then
            append("bad_flags_fixed", math.floor(bad_flags_crc / 65536) % 256)
        else if index is 25 then
            append("bad_flags_fixed", math.floor(bad_flags_crc / 16777216) % 256)
        else
            append("bad_flags_fixed", bad_flags[index])
        end
        set index to index + 1
    end
    expect P.validate_crc(bad_flags_fixed) to be no
    set bad_flags_header to P.parse_page_header(bad_flags_fixed)
    expect bad_flags_header.ok to be no
    expect bad_flags_header.error_code to be "bad_header_type"
end

test "CRC hashing is capped to one maximum page and chunks cover streams"
    import media_ogg_page to P
    set over_crc_cap to []
    while length(over_crc_cap) < 65308
        append("over_crc_cap", 0)
    end
    expect P.validate_crc(over_crc_cap) to be no
    set caught to no
    set message to ""
    try
        P.compute_crc32(over_crc_cap)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_ogg_page") to be yes
    expect text.contains(message, "65307") to be yes
    set first to P.build_page({body: [1, 2, 3], segments: [3], sequence: 0})
    set second to P.build_page({body: [4, 5], segments: [2], sequence: 1})
    expect P.validate_crc_chunks([first, second]) to be yes
    set corrupted to []
    set index to 0
    while index < length(second)
        if index is length(second) - 1 then
            append("corrupted", 6)
        else
            append("corrupted", second[index])
        end
        set index to index + 1
    end
    expect P.validate_crc_chunks([first, corrupted]) to be no
    set caught to no
    try
        P.validate_crc_chunks("not a list")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
