// Round-4 review hardening: split continuation semantics, short OggS-prefixed
// raw tables, empty-packet encodings, strict single-page validation, stream
// invariants, reachable-internal validation, and documented-budget stress.

test "continued semantics are split into lacing_has_255 and header_continued"
    import media_ogg_page to P
    set raw to P.lacing_segments([255, 10], no)
    expect raw.has_continuation to be yes
    expect raw.lacing_has_255 to be yes
    expect raw.continued to be no
    expect raw.header_continued to be no

    set header_flag_page to P.build_page({body: [1], segments: [1], header_type: 1, sequence: 1})
    set from_header to P.page_lacing(header_flag_page)
    expect from_header.continued to be yes
    expect from_header.header_continued to be yes
    expect from_header.lacing_has_255 to be no
    expect from_header.has_continuation to be no
    set parsed_header to P.parse_page_header(header_flag_page)
    expect parsed_header.header_continued to be yes
    expect parsed_header.lacing_has_255 to be no

    set long_body to []
    while length(long_body) < 256
        append("long_body", 1)
    end
    set lacing_page to P.build_page({body: long_body, segments: [255, 1], header_type: 0, sequence: 1})
    set from_lacing to P.page_lacing(lacing_page)
    expect from_lacing.continued to be no
    expect from_lacing.header_continued to be no
    expect from_lacing.lacing_has_255 to be yes
    expect from_lacing.has_continuation to be yes
end

test "short raw lacing tables beginning with OggS bytes are accepted automatically"
    import media_ogg_page to P
    set table to [79, 103, 103, 83]
    set info to P.lacing_segments(table)
    expect info.count to be 4
    expect info.body_length to be 368
    expect info.ends_packet to be yes
    expect info.lacing_has_255 to be no
    set text_info to P.lacing_segments("OggS")
    expect text_info.count to be 4
    expect text_info.body_length to be 368

    // A long OggS-prefixed buffer that is not a valid page still fails closed.
    set broken to [79, 103, 103, 83]
    while length(broken) < 30
        append("broken", 0)
    end
    set caught to no
    try
        P.lacing_segments(broken)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "empty-packet encodings and conflicting build_page arguments"
    import media_ogg_page to P
    set default_empty to P.build_page({body: []})
    expect default_empty[26] to be 1
    expect default_empty[27] to be 0
    set default_header to P.parse_page_header(default_empty)
    expect default_header.ok to be yes
    expect default_header.segments to be [0]
    expect default_header.packet_count to be 1
    expect default_header.ends_packet to be yes

    set zero_segment to P.build_page({body: [], segments: []})
    expect length(zero_segment) to be 27
    set zero_header to P.parse_page_header(zero_segment)
    expect zero_header.ok to be yes
    expect zero_header.segments to be []
    expect zero_header.packet_count to be 0
    expect zero_header.ends_packet to be no
    expect P.validate_crc(zero_segment) to be yes

    set explicit_zero to P.build_page({body: [], segments: [0]})
    expect explicit_zero to be default_empty

    set conflicts to [
        {body: [1], segments: []},
        {body: [], segments: [0], end_packet: no},
        {body: [], end_packet: no},
        {body: [1], segments: [2]}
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
    end
end

test "strict single-page mode rejects concatenated or trailing page data"
    import media_ogg_page to P
    set first to P.build_page({body: [1, 2, 3], segments: [3], bos: yes, sequence: 0})
    set second to P.build_page({body: [4], segments: [1], eos: yes, sequence: 1})
    set stream to []
    for each byte in first
        append("stream", byte)
    end
    for each byte in second
        append("stream", byte)
    end
    expect P.validate_crc(stream) to be yes
    expect P.validate_crc(stream, yes) to be no
    expect P.validate_single_page(first) to be yes
    expect P.validate_single_page(stream) to be no
    expect P.validate_crc_chunks([stream]) to be yes
    expect P.validate_crc_chunks([stream], yes) to be no
    expect P.validate_crc_chunks([first, second], yes) to be yes
    expect P.is_ogg_page(first) to be yes
    expect P.is_ogg_page(stream) to be no
    expect P.parse_page_header(stream).ok to be no
    expect P.parse_page_header(stream).error_code to be "trailing_data"
    expect P.parse_page(stream).ok to be yes
    expect P.parse_page(stream).next to be length(first)
end

test "stream validation enforces serial, sequence, BOS, EOS, and continued invariants"
    import media_ogg_page to P
    set p0 to P.build_page({body: [1], segments: [1], bos: yes, sequence: 0, serial: 7})
    set p1 to P.build_page({body: [2], segments: [1], eos: yes, sequence: 1, serial: 7})
    set good to []
    for each byte in p0
        append("good", byte)
    end
    for each byte in p1
        append("good", byte)
    end
    expect P.validate_stream(good) to be yes
    expect P.validate_stream_invariants(good) to be yes
    expect P.validate_stream_chunks([p0, p1]) to be yes

    set body255 to []
    while length(body255) < 255
        append("body255", 1)
    end
    set open_page to P.build_page({body: body255, segments: [255], bos: yes, sequence: 0, serial: 9})
    set cont_page to P.build_page({body: [1], segments: [1], continued: yes, eos: yes, sequence: 1, serial: 9})
    expect P.validate_stream([open_page, cont_page]) to be yes
    set bad_cont to P.build_page({body: [1], segments: [1], continued: no, eos: yes, sequence: 1, serial: 9})
    expect P.validate_stream([open_page, bad_cont]) to be no

    set bad_seq to P.build_page({body: [2], segments: [1], eos: yes, sequence: 2, serial: 7})
    expect P.validate_stream([p0, bad_seq]) to be no
    set no_bos to P.build_page({body: [1], segments: [1], bos: no, sequence: 0, serial: 7})
    expect P.validate_stream([no_bos, p1]) to be no
    set no_eos to P.build_page({body: [2], segments: [1], bos: no, sequence: 1, serial: 7})
    expect P.validate_stream([p0, no_eos]) to be no
    expect P.validate_stream([p0, no_eos], {require_eos: no}) to be yes
    set duplicate_bos to P.build_page({body: [2], segments: [1], bos: yes, eos: yes, sequence: 1, serial: 7})
    expect P.validate_stream([p0, duplicate_bos]) to be no
    set after_eos to P.build_page({body: [3], segments: [1], bos: no, eos: yes, sequence: 2, serial: 7})
    expect P.validate_stream([p0, p1, after_eos]) to be no
    expect P.validate_stream("not pages") to be no
end

test "reachable internal helpers validate their inputs with catchable errors"
    import media_ogg_page to P
    set bad_calls to [
        {name: "lacing_analyze long", run: no},
        {name: "flag", run: no}
    ]
    set caught to no
    try
        P._mop_lacing_analyze([256])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_lacing_analyze("not a list")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_lacing_analyze([1.5])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_crc_update(-1, [1, 2, 3])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_crc_update(0, [256])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_flag(300, 1)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_u32le([1, 2], 0)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_slice("x", 0, 1)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_zero_checksum([300])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_derive_segments([], no)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    expect P._mop_derive_segments([], yes) to be [0]
    expect P._mop_is_byte(1.0) to be yes
    expect P._mop_is_byte(1.5) to be no
end

test "documented budgets complete for many minimal pages and at-cap text"
    import media_ogg_page to P
    set page to P.build_page({body: [], segments: []})
    set chunks to []
    set index to 0
    while index < 38836
        append("chunks", page)
        set index to index + 1
    end
    expect P.validate_crc_chunks(chunks) to be yes
    append("chunks", page)
    expect P.validate_crc_chunks(chunks) to be no

    set piece to "xxxxxxxxxxxxxxxx"
    set pieces to []
    set index to 0
    while index < 4081
        append("pieces", piece)
        set index to index + 1
    end
    set at_cap to text.join(pieces, "") + "xxxxxxxxxxx"
    expect length(at_cap) to be 65307
    expect P.validate_crc(at_cap) to be no
    expect P.compute_crc32(at_cap) to be P.compute_crc32(at_cap, no)
end
