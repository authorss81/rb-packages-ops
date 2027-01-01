// Regression coverage for the round-1 review findings: lacing-table versus
// page disambiguation, unsafe bare-number granule positions, structural
// validation in validate_crc, and bounded CRC hashing.

test "lacing_segments rejects OggS-prefixed tables in auto mode but honours from_page no"
    import media_ogg_page to P
    set table to [79, 103, 103, 83]
    while length(table) < 34
        append("table", 7)
    end
    set caught to no
    try
        P.lacing_segments(table)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set forced to P.lacing_segments(table, no)
    expect forced.count to be 34
    expect forced.segment_count to be 34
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
    set bad_version_page to P.build_page({body: [1], segments: [1], version: 5, allow_invalid_version: yes})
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

test "page_lacing reports header flags independently from lacing continuation"
    import media_ogg_page to P
    set continued_page to P.build_page({body: [1], segments: [1], header_type: 1, sequence: 1})
    set explicit_continued to P.page_lacing(continued_page)
    expect explicit_continued.from_page to be yes
    expect explicit_continued.continued to be yes
    expect explicit_continued.continued_packet to be yes
    expect explicit_continued.header_type to be 1
    expect explicit_continued.header_flags to be 1
    expect explicit_continued.flags to be 1
    expect explicit_continued.has_continuation to be no
    expect explicit_continued.bos to be no
    expect explicit_continued.beginning_of_stream to be no
    expect explicit_continued.eos to be no
    expect explicit_continued.end_of_stream to be no
    set parsed_continued to P.parse_page(continued_page)
    expect parsed_continued.ok to be yes
    expect parsed_continued.continued to be explicit_continued.continued
    expect parsed_continued.continued_packet to be explicit_continued.continued_packet
    expect P.lacing_segments(continued_page).continued to be yes
    set long_body to []
    while length(long_body) < 256
        append("long_body", 1)
    end
    set lacing_cont_page to P.build_page({body: long_body, segments: [255, 1], header_type: 0, sequence: 1})
    set lacing_cont to P.page_lacing(lacing_cont_page)
    expect lacing_cont.continued to be no
    expect lacing_cont.continued_packet to be no
    expect lacing_cont.has_continuation to be yes
    set full_flags_page to P.build_page({body: [1], segments: [1], header_type: 7, sequence: 1, granule_position: -2})
    set full_flags to P.page_lacing(full_flags_page)
    expect full_flags.continued to be yes
    expect full_flags.continued_packet to be yes
    expect full_flags.bos to be yes
    expect full_flags.beginning_of_stream to be yes
    expect full_flags.eos to be yes
    expect full_flags.end_of_stream to be yes
    expect full_flags.granule_position to be -2
    expect full_flags.granule to be -2
    expect full_flags.granulepos to be -2
    set full_parsed to P.parse_page(full_flags_page)
    expect full_parsed.continued to be full_flags.continued
    expect full_parsed.bos to be full_flags.bos
    expect full_parsed.eos to be full_flags.eos
end

test "page_lacing rejects malformed header flag bytes with valid CRC"
    import media_ogg_page to P
    for each bad_flag in [8, 16, 128, 255]
        set base to P.build_page({body: [1], segments: [1], sequence: 0})
        set raw to []
        set index to 0
        while index < length(base)
            if index is 5 then
                append("raw", bad_flag)
            else
                append("raw", base[index])
            end
            set index to index + 1
        end
        set crc to P.compute_crc32(raw, yes)
        set fixed to []
        set index to 0
        while index < length(raw)
            if index is 22 then
                append("fixed", crc % 256)
            else if index is 23 then
                append("fixed", math.floor(crc / 256) % 256)
            else if index is 24 then
                append("fixed", math.floor(crc / 65536) % 256)
            else if index is 25 then
                append("fixed", math.floor(crc / 16777216) % 256)
            else
                append("fixed", raw[index])
            end
            set index to index + 1
        end
        expect P.validate_crc(fixed) to be no
        set header to P.parse_page_header(fixed)
        expect header.ok to be no
        expect header.error_code to be "bad_header_type"
        set caught to no
        try
            P.page_lacing(fixed)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
        set caught to no
        try
            P.lacing_segments(fixed)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end
