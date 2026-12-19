// Round-5 hardening for media_ogg_page: stricter compute_crc32 auto-zero,
// continuation naming semantics, strict byte/offset typing, alias conflicts,
// and UTF-8 byte accounting in validate_crc_chunks.

test "compute_crc32 does not auto-zero OggS-prefixed non-page payloads"
    import media_ogg_page to P
    set truncated_table to [79, 103, 103, 83, 0, 0]
    set index to 0
    while index < 8
        append("truncated_table", 0)
        set index to index + 1
    end
    set index to 0
    while index < 8
        append("truncated_table", 0)
        set index to index + 1
    end
    for each checksum_byte in [1, 2, 3, 4]
        append("truncated_table", checksum_byte)
    end
    append("truncated_table", 1)
    expect length(truncated_table) to be 27
    expect P.compute_crc32(truncated_table) to be P.compute_crc32(truncated_table, no)
    expect P.compute_crc32(truncated_table) is P.compute_crc32(truncated_table, yes) to be no
    expect P.validate_crc(truncated_table) to be no

    set bad_version to [79, 103, 103, 83, 1, 0]
    set index to 0
    while index < 16
        append("bad_version", 0)
        set index to index + 1
    end
    for each checksum_byte in [5, 6, 7, 8]
        append("bad_version", checksum_byte)
    end
    append("bad_version", 0)
    expect length(bad_version) to be 27
    expect P.compute_crc32(bad_version) to be P.compute_crc32(bad_version, no)
    expect P.compute_crc32(bad_version) is P.compute_crc32(bad_version, yes) to be no

    set page to P.build_page({body: [1, 2, 3], segments: [3], serial: 12, sequence: 4})
    append("page", 0)
    expect P.compute_crc32(page) to be P.compute_crc32(page, no)
    expect P.compute_crc32(page) is P.compute_crc32(page, yes) to be no
    expect P.validate_crc(page) to be no

    set valid_page to P.build_page({body: [9], segments: [1], serial: 3, sequence: 2})
    set stored to valid_page[22] + valid_page[23] * 256 + valid_page[24] * 65536 + valid_page[25] * 16777216
    expect P.compute_crc32(valid_page) to be stored
    expect P.compute_crc32(valid_page) to be P.compute_crc32(valid_page, yes)
end

test "has_continuation reports 255 lacing values distinctly from the header continued flag"
    import media_ogg_page to P
    set inner_lace to P.lacing_segments([255, 10])
    expect inner_lace.has_continuation to be yes
    expect inner_lace.lacing_has_255 to be yes
    expect inner_lace.continued to be no
    expect inner_lace.header_continued to be no
    expect inner_lace.cont_count to be 1
    expect inner_lace.continued_segments to be [0]
    expect inner_lace.ends_packet to be yes
    expect inner_lace.packet_count to be 1

    set closed_only to P.lacing_segments([10, 4])
    expect closed_only.has_continuation to be no
    expect closed_only.ends_packet to be yes
    expect P.lacing_segments([]).has_continuation to be no

    set header_flag_page to P.build_page({body: [1, 2, 3], segments: [3], continued: yes, serial: 5, sequence: 1})
    set header_flag_header to P.parse_page_header(header_flag_page)
    expect header_flag_header.continued to be yes
    expect header_flag_header.has_continuation to be no
    expect header_flag_header.ends_packet to be yes
    expect header_flag_header.continuation_count to be 0

    set body255 to []
    set index to 0
    while index < 255
        append("body255", index % 256)
        set index to index + 1
    end
    set lacing_cont_page to P.build_page({body: body255, end_packet: no, serial: 5, sequence: 2})
    set lacing_cont_header to P.parse_page_header(lacing_cont_page)
    expect lacing_cont_header.continued to be no
    expect lacing_cont_header.has_continuation to be yes
    expect lacing_cont_header.ends_packet to be no
    expect lacing_cont_header.continuation_count to be 1
    expect lacing_cont_header.continued_segments to be [0]
end

test "byte values and offsets enforce integral typing while coercing whole numbers"
    import media_ogg_page to P
    set integral_float_page to P.build_page({body: [1.0, 2.0, 3.0], segments: [3.0]})
    set int_page to P.build_page({body: [1, 2, 3], segments: [3]})
    expect integral_float_page to be int_page
    set header to P.parse_page(integral_float_page, 0.0)
    expect header.ok to be yes
    expect header.body to be [1, 2, 3]
    expect P.compute_crc32([49.0, 50.0, 51.0, 52.0, 53.0, 54.0, 55.0, 56.0, 57.0]) to be 2309065087

    set decimal_byte to decimal.from_text("1")
    for each bad_bytes in [[decimal_byte], [1, decimal.from_text("2")], [1.5], [-1], [256]]
        set caught to no
        set message to ""
        try
            P.compute_crc32(bad_bytes)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        set caught to no
        try
            P.build_page({body: bad_bytes, segments: []})
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end

    set decimal_offset to P.parse_page(integral_float_page, decimal.from_text("0"))
    expect decimal_offset.ok to be yes
    expect decimal_offset.offset to be 0
    expect decimal_offset.body to be [1, 2, 3]
    set fractional_offset to P.parse_page(integral_float_page, 0.5)
    expect fractional_offset.ok to be no
    expect fractional_offset.error_code to be "bad_offset"
end

test "build_page rejects conflicting aliases and preserves header_type precedence"
    import media_ogg_page to P
    set conflicting_options to [
        {body: [1], data: [2]},
        {body: [1], payload: [2]},
        {body: [1], segments: [1], lacing: [2]},
        {body: [1], segments: [1], segment_table: [2]},
        {body: [1], segments: [1], serial: 1, serial_number: 2},
        {body: [1], segments: [1], stream_serial: 1, stream_serial_number: 2},
        {body: [1], segments: [1], sequence: 1, seq: 2},
        {body: [1], segments: [1], granule_position: 1, granulepos: 2},
        {body: [1], segments: [1], version: 0, stream_structure_version: 1},
        {body: [1], segments: [1], header_type: 0, flags: 1},
        {body: [1], segments: [1], continued: yes, continued_packet: no},
        {body: [1], segments: [1], bos: yes, beginning_of_stream: no},
        {body: [1], segments: [1], eos: yes, end_of_stream: no},
        {body: [1], end_packet: yes, ends_packet: no},
        {body: [1], end_packet: yes, complete_packet: no}
    ]
    for each options in conflicting_options
        set caught to no
        set message to ""
        try
            P.build_page(options)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "conflicting") to be yes
    end

    set repeated to P.build_page({
        body: [1, 2],
        data: [1, 2],
        payload: [1, 2],
        segments: [2],
        lacing: [2],
        segment_table: [2],
        serial: 7,
        serial_number: 7,
        sequence: 3,
        seq: 3,
        header_type: 2,
        header_flags: 2,
        flags: 2
    })
    set single to P.build_page({body: [1, 2], segments: [2], serial: 7, sequence: 3, header_type: 2})
    expect repeated to be single

    set consistent to P.parse_page_header(P.build_page({body: [1], segments: [1], header_type: 7, continued: yes, bos: yes, eos: yes}))
    expect consistent.header_type to be 7
    expect consistent.continued to be yes
    expect consistent.bos to be yes
    expect consistent.eos to be yes
    set consistent_zero to P.parse_page_header(P.build_page({body: [1], segments: [1], header_type: 0, continued: no, bos: no, eos: no}))
    expect consistent_zero.header_type to be 0
    expect consistent_zero.continued to be no
    expect consistent_zero.bos to be no
    expect consistent_zero.eos to be no
end

test "validate_crc_chunks accounts for UTF-8 byte length before type errors"
    import media_ogg_page to P
    set emoji_chunk to text.join(["😀", "😀", "😀", "😀", "😀", "😀", "😀", "😀"], "")
    set repeats to 2040
    set big_emoji_chunk to emoji_chunk
    set index to 1
    while index < repeats
        set big_emoji_chunk to big_emoji_chunk + emoji_chunk
        set index to index + 1
    end
    expect length(big_emoji_chunk) to be 16320
    expect length(bytes.from_text(big_emoji_chunk)) to be 65280
    set chunks to [["x"]]
    set index to 0
    while index < 17
        append("chunks", big_emoji_chunk)
        set index to index + 1
    end
    set caught to no
    set result to yes
    try
        set result to P.validate_crc_chunks(chunks)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be no
    expect result to be no
    expect P.validate_crc_chunks(["😀"]) to be no
end
