// Regression coverage for the round-2 review findings: empty and over-sized
// chunk lists, impossible end_packet derivations, absolute body offsets,
// nothing-valued options, and UTF-8 expansion in is_ogg_page.

test "validate_crc_chunks rejects empty, over-count, and over-budget lists"
    import media_ogg_page to P
    expect P.validate_crc_chunks([]) to be no
    set page to P.build_page({body: [1, 2, 3], segments: [3], sequence: 2})
    expect P.validate_crc_chunks([page]) to be yes

    set too_many_chunks to []
    set index to 0
    while index < 65537
        append("too_many_chunks", [])
        set index to index + 1
    end
    expect P.validate_crc_chunks(too_many_chunks) to be no

    set body to []
    set index to 0
    while index < 65025
        append("body", index % 256)
        set index to index + 1
    end
    set max_page to P.build_page({body: body, end_packet: no})
    expect length(max_page) to be 65307
    expect P.validate_crc_chunks([max_page]) to be yes
    set over_budget to []
    set index to 0
    while index < 258
        append("over_budget", max_page)
        set index to index + 1
    end
    expect P.validate_crc_chunks(over_budget) to be no

    set over_page to []
    set index to 0
    while index < 65308
        append("over_page", 0)
        set index to index + 1
    end
    expect P.validate_crc_chunks([page, over_page]) to be no
end

test "build_page rejects end_packet no when it cannot be represented"
    import media_ogg_page to P
    set caught to no
    set message to ""
    try
        P.build_page({body: [], end_packet: no})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_ogg_page") to be yes
    expect text.contains(message, "end_packet") to be yes

    set caught to no
    try
        P.build_page({body: [1, 2, 3], end_packet: no})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set body255 to []
    set index to 0
    while index < 255
        append("body255", index % 256)
        set index to index + 1
    end
    set open to P.build_page({body: body255, end_packet: no, sequence: 4})
    set open_header to P.parse_page_header(open)
    expect open_header.ok to be yes
    expect open_header.segments to be [255]
    expect open_header.ends_packet to be no
    expect open_header.packet_count to be 0
    expect open_header.body_length to be 255

    set body510 to []
    set index to 0
    while index < 510
        append("body510", index % 256)
        set index to index + 1
    end
    set open510 to P.build_page({body: body510, end_packet: no, sequence: 5})
    set open510_header to P.parse_page_header(open510)
    expect open510_header.ok to be yes
    expect open510_header.segments to be [255, 255]
    expect open510_header.ends_packet to be no
    expect P.validate_crc(open510) to be yes
end

test "parse_page reports body offsets relative to the whole buffer"
    import media_ogg_page to P
    set first to P.build_page({body: [1, 2, 3], segments: [3], sequence: 0})
    set second to P.build_page({body: [4], segments: [1], sequence: 1})
    set stream to []
    for each byte in first
        append("stream", byte)
    end
    for each byte in second
        append("stream", byte)
    end
    set header to P.parse_page(stream, length(first))
    expect header.ok to be yes
    expect header.offset to be length(first)
    expect header.header_size to be 28
    expect header.body_offset to be length(first) + 28
    expect header.body to be [4]
    expect header.next to be length(stream)
end

test "nothing-valued options fall back to defaults and later aliases"
    import media_ogg_page to P
    set page to P.build_page({body: [1], segments: [1], version: nothing, header_type: nothing, continued: nothing, bos: nothing, eos: nothing, granule_position: nothing, serial: nothing, sequence: nothing})
    set header to P.parse_page_header(page)
    expect header.ok to be yes
    expect header.version to be 0
    expect header.header_type to be 0
    expect header.granule_position to be 0
    expect header.serial to be 0
    expect header.sequence to be 0

    set alias_page to P.build_page({body: [1], segments: [1], serial: nothing, serial_number: 7})
    set alias_header to P.parse_page_header(alias_page)
    expect alias_header.ok to be yes
    expect alias_header.serial to be 7

    set empty_page to P.build_page({body: nothing})
    expect length(empty_page) to be 28
    expect empty_page[26] to be 1
    expect empty_page[27] to be 0
    expect P.validate_crc(empty_page) to be yes
end

test "is_ogg_page rejects text whose UTF-8 encoding exceeds the byte cap"
    import media_ogg_page to P
    set pieces to ["OggS"]
    set index to 0
    while index < 65536
        append("pieces", "😀")
        set index to index + 1
    end
    set oversized_text to text.join(pieces, "")
    expect length(oversized_text) < 262144 to be yes
    expect P.is_ogg_page(oversized_text) to be no
    expect P.is_ogg_page("OggS") to be no
    expect P.is_ogg_page(P.build_page({body: [1], segments: [1]})) to be yes
end
