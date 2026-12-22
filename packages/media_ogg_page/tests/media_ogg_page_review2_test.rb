// Regression coverage for the review findings: empty-lacing semantics,
// cross-field segments/end_packet conflicts, tamper-proof CRC/XOR table
// caches, and the documented oversized-input vs bad-type contract.

test "empty lacing tables report packet_count 0, ends_packet no, last nothing"
    import media_ogg_page to P
    set raw to P.lacing_segments([], no)
    expect raw.ok to be yes
    expect raw.count to be 0
    expect raw.segment_count to be 0
    expect raw.packet_count to be 0
    expect raw.packets to be 0
    expect raw.ends_packet to be no
    expect raw.last to be nothing

    set auto to P.lacing_segments([])
    expect auto.packet_count to be 0
    expect auto.ends_packet to be no
    expect auto.last to be nothing

    set page to P.build_page({body: [], segments: []})
    expect length(page) to be 27
    expect P.validate_crc(page) to be yes
    set header to P.parse_page_header(page)
    expect header.ok to be yes
    expect header.segment_count to be 0
    expect header.packet_count to be 0
    expect header.ends_packet to be no

    set parsed to P.parse_page(page)
    expect parsed.ok to be yes
    expect parsed.packet_count to be 0
    expect parsed.ends_packet to be no
end

test "build_page rejects explicit end_packet values that conflict with segments"
    import media_ogg_page to P
    set body255 to []
    set index to 0
    while index < 255
        append("body255", index % 256)
        set index to index + 1
    end
    set conflicts to [
        {body: [1], segments: [1], end_packet: no},
        {body: [1], segments: [1], ends_packet: no},
        {body: [1], segments: [1], complete_packet: no},
        {body: body255, segments: [255], end_packet: yes},
        {body: [], segments: [], end_packet: yes},
        {body: [1], segments: [0, 1], end_packet: no}
    ]
    for each options in conflicts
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
        expect text.contains(message, "end_packet") to be yes
    end

    // Matching explicit flags remain accepted.
    set closed to P.build_page({body: [1], segments: [1], end_packet: yes})
    set closed_header to P.parse_page_header(closed)
    expect closed_header.ok to be yes
    expect closed_header.ends_packet to be yes
    expect closed_header.packet_count to be 1

    set open to P.build_page({body: body255, segments: [255], end_packet: no})
    set open_header to P.parse_page_header(open)
    expect open_header.ok to be yes
    expect open_header.ends_packet to be no
    expect open_header.packet_count to be 0
end

test "CRC table accessors return copies and use the shared byte-split tables"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3, 4, 5], segments: [5], serial: 42, sequence: 3})
    set expected to P.compute_crc32(page)
    expect expected to be P.compute_crc32(page, yes)

    set crc_table to P._mop_crc_table()
    expect length(crc_table) to be 256
    expect crc_table[0] to be 0
    expect crc_table[1] to be 79764919
    expect crc_table[255] to be 2985771188
    expect P.compute_crc32(page) to be expected

    set xor_caught to no
    try
        set removed_xor to P._mop_xor_table()
    catch error of Runtime
        set xor_caught to yes
    end
    expect xor_caught to be yes
    expect P.compute_crc32(page) to be expected

    // Repeated accessors keep returning independent, self-consistent tables
    // and cannot change CRC output.
    set fresh_crc to P._mop_crc_table()
    expect fresh_crc[0] to be 0
    expect fresh_crc[1] to be 79764919
    set xor_removed to no
    try
        set removed_xor8 to P._mop_xor8(170, 85)
    catch error of Runtime
        set xor_removed to yes
    end
    expect xor_removed to be yes

    set built_again to P.build_page({body: [1, 2, 3, 4, 5], segments: [5], serial: 42, sequence: 3})
    expect built_again to be page
    expect P.validate_crc(page) to be yes
end

test "validate_crc returns no for oversized input but raises for bad types"
    import media_ogg_page to P
    set oversized to []
    set index to 0
    while index < 65308
        append("oversized", 0)
        set index to index + 1
    end
    expect P.validate_crc(oversized) to be no
    expect P.validate_crc_chunks([oversized]) to be no

    for each bad_value in [123, nothing, yes, {a: 1}]
        set caught to no
        set message to ""
        try
            P.validate_crc(bad_value)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "text or a list") to be yes
    end

    set caught_bad_byte to no
    set bad_byte_message to ""
    try
        P.validate_crc([79, 103, 103, 83, 999])
    catch error of Runtime
        set caught_bad_byte to yes
        set bad_byte_message to to_text(error)
    end
    expect caught_bad_byte to be yes
    expect text.contains(bad_byte_message, "media_ogg_page") to be yes
end
