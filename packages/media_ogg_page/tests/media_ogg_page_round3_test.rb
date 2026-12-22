// Round-3 review hardening for media_ogg_page: strict CRC flag validation,
// the build_page version escape hatch and round-trip properties, the exact
// 255*255 byte lacing boundary, second-page truncation boundaries, split
// chunk rejection, numeric offset guards, and NUL/multi-byte text parsing.

test "compute_crc32 rejects every non-boolean zero_checksum flag"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3], segments: [3], sequence: 4})
    set header to P.parse_page_header(page)
    expect P.compute_crc32(page, yes) to be header.checksum
    expect P.compute_crc32(page, nothing) to be P.compute_crc32(page)
    set bad_flags to ["yes", "no", "true", "false", 1, 0, [], [yes], {}]
    for each flag in bad_flags
        set caught to no
        set message to ""
        try
            P.compute_crc32(page, flag)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "zero_checksum") to be yes
    end
end

test "build_page rejects nonzero versions by default and allows explicit fixture pages"
    import media_ogg_page to P
    for each version in [1, 255]
        set caught to no
        try
            P.build_page({body: [1], segments: [1], version: version})
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
        set malformed to P.build_page({body: [1], segments: [1], version: version, allow_invalid_version: yes})
        set header to P.parse_page_header(malformed)
        expect header.ok to be no
        expect header.error_code to be "bad_version"
        expect P.validate_crc(malformed) to be no
    end
    set implicit_zero to P.build_page({body: [1, 2], segments: [2], sequence: 3})
    set explicit_zero to P.build_page({body: [1, 2], segments: [2], sequence: 3, version: 0})
    expect implicit_zero to be explicit_zero
    expect P.parse_page_header(implicit_zero).ok to be yes

    set lengths to [0, 1, 2, 254, 255, 256, 509, 510, 511]
    set length_index to 0
    while length_index < length(lengths)
        set body_length to lengths[length_index]
        set body to []
        set body_index to 0
        while body_index < body_length
            append("body", body_index % 256)
            set body_index to body_index + 1
        end
        set page to P.build_page({body: body, sequence: length_index, serial: length_index + 1, header_type: length_index % 8, granule_position: length_index})
        set header to P.parse_page_header(page)
        expect header.ok to be yes
        expect header.version to be 0
        expect header.header_type to be length_index % 8
        expect header.serial to be length_index + 1
        expect header.sequence to be length_index
        expect header.body_length to be body_length
        expect header.body to be body
        expect header.crc_ok to be yes
        expect P.validate_crc(page) to be yes
        expect P.compute_crc32(page) to be header.checksum
        expect P.page_lacing(page).body_length to be body_length
        set length_index to length_index + 1
    end
end

test "65025-byte bodies reject end_packet yes and derive 255 continuation laces for no"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 65025
        append("body", index % 256)
        set index to index + 1
    end
    set caught to no
    try
        P.build_page({body: body, end_packet: yes})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set end_no to P.build_page({body: body, end_packet: no, sequence: 9, serial: 3})
    expect length(end_no) to be 65307
    expect end_no[26] to be 255
    expect end_no[27 + 254] to be 255
    expect P.validate_crc(end_no) to be yes
    expect P.validate_crc_chunks([end_no]) to be yes
    set header to P.parse_page_header(end_no)
    expect header.ok to be yes
    expect header.segment_count to be 255
    expect length(header.segments) to be 255
    expect header.segments[0] to be 255
    expect header.segments[254] to be 255
    expect header.body_length to be 65025
    expect header.ends_packet to be no
    expect header.has_continuation to be yes
    expect header.continuation_count to be 255
    expect header.packet_count to be 0
    expect header.page_size to be 65307
    set parsed to P.parse_page(end_no, 0)
    expect parsed.ok to be yes
    expect parsed.body[0] to be 0
    expect parsed.body[65024] to be 0

    set body_below to []
    set index to 0
    while index < 65024
        append("body_below", index % 256)
        set index to index + 1
    end
    set below to P.build_page({body: body_below, end_packet: yes})
    set below_header to P.parse_page_header(below)
    expect below_header.ok to be yes
    expect below_header.segment_count to be 255
    expect below_header.segments[254] to be 254
    expect below_header.body_length to be 65024
    expect below_header.ends_packet to be yes
    expect below_header.continuation_count to be 254
    expect below_header.packet_count to be 1
    expect P.validate_crc(below) to be yes
end

test "validate_crc rejects a second page truncated at the exact segment-count byte"
    import media_ogg_page to P
    set first to P.build_page({body: [1, 2, 3], segments: [3], serial: 7, sequence: 0})
    set second to P.build_page({body: [4, 5], segments: [2], serial: 7, sequence: 1})
    set stream to []
    for each byte in first
        append("stream", byte)
    end
    for each byte in second
        append("stream", byte)
    end
    expect P.validate_crc(stream) to be yes
    set cut to 1
    while cut < length(second)
        set truncated to []
        for each byte in first
            append("truncated", byte)
        end
        set index to 0
        while index < cut
            append("truncated", second[index])
            set index to index + 1
        end
        expect P.validate_crc(truncated) to be no
        set cut to cut + 1
    end

    set boundary to []
    for each byte in first
        append("boundary", byte)
    end
    set index to 0
    while index < 27
        append("boundary", second[index])
        set index to index + 1
    end
    expect length(boundary) to be length(first) + 27
    expect P.validate_crc(boundary) to be no
    set boundary_page to P.parse_page(boundary, length(first))
    expect boundary_page.ok to be no
    expect boundary_page.error_code to be "truncated_segment_table"

    set no_count to []
    for each byte in first
        append("no_count", byte)
    end
    set index to 0
    while index < 26
        append("no_count", second[index])
        set index to index + 1
    end
    expect P.validate_crc(no_count) to be no
    set no_count_page to P.parse_page(no_count, length(first))
    expect no_count_page.ok to be no
    expect no_count_page.error_code to be "truncated_header"
end

test "parse_page rejects fractional, non-numeric, and oversized offsets"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3], segments: [3], sequence: 2})
    set fractional_offsets to [0.5, 1.25, 26.5, 27.5, -0.5, 0.0001]
    for each offset in fractional_offsets
        set result to P.parse_page(page, offset)
        expect result.ok to be no
        expect result.error_code to be "bad_offset"
    end
    set non_numeric_offsets to ["abc", "", "1e5", "1.5", yes, no, [0], {value: 0}]
    for each offset in non_numeric_offsets
        set result to P.parse_page(page, offset)
        expect result.ok to be no
        expect result.error_code to be "bad_offset"
    end
    set huge to P.parse_page(page, 1e308)
    expect huge.ok to be no
    expect huge.error_code to be "truncated_header"
    set decimal_offset to P.parse_page(page, decimal.from_text("0"))
    expect decimal_offset.ok to be yes
    expect decimal_offset.offset to be 0
    set text_offset to P.parse_page(page, "0")
    expect text_offset.ok to be yes
    expect text_offset.offset to be 0
    expect P._mop_is_whole(1e308) to be yes
    expect P._mop_is_whole(0.5) to be no
    expect P._mop_decimal_is_finite(decimal.from_text("1.25")) to be yes
    expect P._mop_decimal_is_finite(1e308) to be no
    expect P._mop_decimal_is_finite(nothing) to be no
end

test "validate_crc_chunks assembles pages split across chunk boundaries"
    import media_ogg_page to P
    set first to P.build_page({body: [1, 2, 3], segments: [3], serial: 5, sequence: 0})
    set second to P.build_page({body: [4, 5], segments: [2], serial: 5, sequence: 1})
    expect P.validate_crc_chunks([first, second]) to be yes
    set cut to 1
    while cut < length(first)
        set prefix to []
        set index to 0
        while index < cut
            append("prefix", first[index])
            set index to index + 1
        end
        set suffix_and_second to []
        set index to cut
        while index < length(first)
            append("suffix_and_second", first[index])
            set index to index + 1
        end
        for each byte in second
            append("suffix_and_second", byte)
        end
        expect P.validate_crc_chunks([prefix, suffix_and_second]) to be yes
        expect P.validate_crc_chunks([prefix, suffix_and_second], yes) to be no
        set cut to cut + 1
    end

    set trimmed_first to []
    set index to 0
    while index < 27
        append("trimmed_first", second[index])
        set index to index + 1
    end
    set first_prefix to []
    set index to 0
    while index < length(first) - 1
        append("first_prefix", first[index])
        set index to index + 1
    end
    set first_tail to [first[length(first) - 1]]
    expect P.validate_crc_chunks([first_prefix, first_tail]) to be yes
    expect P.validate_crc_chunks([first_prefix, first_tail], yes) to be yes
    expect P.validate_crc_chunks([first, first_prefix]) to be no
    expect P.validate_crc_chunks([first, second, first_tail]) to be no
    expect P.validate_crc_chunks([first, trimmed_first]) to be no
    expect P.validate_crc_chunks([first, second], yes) to be no
end

test "text input with NUL and multi-byte UTF-8 parses byte-exact"
    import media_ogg_page to P
    set body_bytes to [0]
    for each byte in bytes.from_text("é😀")
        append("body_bytes", byte)
    end
    expect length(body_bytes) to be 7
    set page to nothing
    set sequence to 0
    while sequence < 128 and page is nothing
        set candidate to P.build_page({body: body_bytes, segments: [7], sequence: sequence, serial: 1})
        set crc_ascii to yes
        set crc_index to 22
        while crc_index < 26
            if candidate[crc_index] >= 128 then
                set crc_ascii to no
            end
            set crc_index to crc_index + 1
        end
        if crc_ascii is yes then
            set page to candidate
        end
        set sequence to sequence + 1
    end
    expect page is not nothing to be yes
    set page_text to bytes.text(page)
    expect bytes.from_text(page_text) to be page
    set text_header to P.parse_page_header(page_text)
    expect text_header.ok to be yes
    expect text_header.body_length to be 7
    expect text_header.body to be body_bytes
    expect text_header.body[0] to be 0
    expect text_header.body[1] to be 195
    expect text_header.body[2] to be 169
    expect text_header.body[3] to be 240
    expect text_header.crc_ok to be yes
    expect P.validate_crc(page_text) to be yes
    expect P.compute_crc32(page_text) to be P.compute_crc32(page)
    expect P.page_lacing(page_text).body_length to be 7

    set nul_prefix_text to "OggS" + bytes.text([0])
    set nul_header to P.parse_page_header(nul_prefix_text)
    expect nul_header.ok to be no
    expect nul_header.error_code to be "truncated_header"
    set nul_page to P.parse_page(nul_prefix_text, 0)
    expect nul_page.ok to be no
    expect nul_page.error_code to be "truncated_header"
    expect P.is_ogg_page(nul_prefix_text) to be no

    set multi_prefix_text to "OggS" + bytes.text(bytes.from_text("é"))
    set multi_header to P.parse_page_header(multi_prefix_text)
    expect multi_header.ok to be no
    expect multi_header.error_code to be "truncated_header"
    set multi_page to P.parse_page(multi_prefix_text, 0)
    expect multi_page.ok to be no
    expect multi_page.error_code to be "truncated_header"
    expect P.is_ogg_page(multi_prefix_text) to be no

    set nul_lacing to P.lacing_segments(bytes.text([0, 1]))
    expect nul_lacing.count to be 2
    expect nul_lacing.segments to be [0, 1]
    expect nul_lacing.body_length to be 1
end
