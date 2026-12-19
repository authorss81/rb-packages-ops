// Round-6 hardening for media_ogg_page: byte-accurate multibyte caps and an
// is_ogg_page prefix fast path, strict build_page option validation,
// header-type/flag conflict detection, opt-in body synthesis, numeric-form
// parse_page offsets, and normalized alias equality.

test "multibyte text caps are byte-accurate and is_ogg_page requires a complete valid page"
    import media_ogg_page to P
    set emoji to "😀"
    set block to emoji
    set index to 0
    while index < 16
        set block to block + block
        set index to index + 1
    end
    expect length(block) to be 65536
    expect length(bytes.from_text(block)) to be 262144

    set exact_text to "OggS" + text.slice(block, 0, 65535)
    expect length(exact_text) to be 65539
    expect length(bytes.from_text(exact_text)) to be 262144
    expect P.is_ogg_page(exact_text) to be no
    set over_text to "OggS" + block
    expect length(over_text) to be 65540
    expect P.is_ogg_page(over_text) to be no
    expect P.is_ogg_page("xxxx" + block) to be no
    expect P.is_ogg_page(P.build_page({body: [1], segments: [1]})) to be yes

    set over_payload to block + emoji
    expect length(over_payload) to be 65537
    expect length(bytes.from_text(over_payload)) to be 262148
    set parsed to P.parse_page_header(over_payload)
    expect parsed.ok to be no
    expect parsed.error_code to be "too_large"
    set offset_parsed to P.parse_page(over_payload, 0)
    expect offset_parsed.ok to be no
    expect offset_parsed.error_code to be "too_large"
    set caught to no
    set message to ""
    try
        P.build_page({body: over_payload})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "at most 262144") to be yes
    set caught to no
    set message to ""
    try
        P.lacing_segments(over_payload)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "at most 262144") to be yes

    set over_crc_text to text.slice(block, 0, 16327)
    expect length(over_crc_text) to be 16327
    expect length(bytes.from_text(over_crc_text)) to be 65308
    expect P.validate_crc(over_crc_text) to be no
    set caught to no
    set message to ""
    try
        P.compute_crc32(over_crc_text)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "65307") to be yes
end

test "build_page rejects unknown option names"
    import media_ogg_page to P
    set bad_options to [
        {body: [1], serialnumber: 7},
        {body: [1], granulePosition: 2},
        {body: [1], endpacket: no},
        {body: [1], synthesis_body: yes},
        {body: [1], serialize: yes},
        {body: [1], segments: [1], unknown_flag: yes}
    ]
    for each options in bad_options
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
        expect text.contains(message, "unknown build_page option") to be yes
    end
end

test "build_page rejects conflicting header_type and boolean flag aliases"
    import media_ogg_page to P
    set conflicts to [
        {body: [1], segments: [1], header_type: 0, continued: yes},
        {body: [1], segments: [1], header_type: 1, continued: no},
        {body: [1], segments: [1], header_type: 0, bos: yes},
        {body: [1], segments: [1], header_type: 2, beginning_of_stream: no},
        {body: [1], segments: [1], header_type: 4, eos: no},
        {body: [1], segments: [1], header_type: 7, end_of_stream: no},
        {body: [1], segments: [1], header_flags: 2, bos: no}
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
    end
    set consistent to P.parse_page_header(P.build_page({
        body: [1],
        segments: [1],
        header_type: 3,
        continued: yes,
        continued_packet: yes,
        bos: yes,
        beginning_of_stream: yes,
        eos: no,
        end_of_stream: no
    }))
    expect consistent.ok to be yes
    expect consistent.header_type to be 3
    expect consistent.continued to be yes
    expect consistent.bos to be yes
    expect consistent.eos to be no
end

test "build_page zero-body synthesis requires explicit synthesize_body opt-in"
    import media_ogg_page to P
    for each options in [
        {segments: [3]},
        {segments: [0]},
        {segments: [3], synthesize_body: no}
    ]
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
        expect text.contains(message, "synthesize_body") to be yes
    end
    set caught to no
    try
        P.build_page({body: [1], synthesize_body: "yes"})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set synthesized to P.build_page({segments: [3], synthesize_body: yes, serial: 4, sequence: 5})
    set header to P.parse_page_header(synthesized)
    expect header.ok to be yes
    expect header.serial to be 4
    expect header.sequence to be 5
    expect header.segments to be [3]
    expect header.body to be [0, 0, 0]
    expect P.validate_crc(synthesized) to be yes
    set explicit to P.build_page({body: [0, 0, 0], segments: [3], serial: 4, sequence: 5})
    expect synthesized to be explicit
    set plain to P.build_page({body: [1, 2, 3], synthesize_body: no})
    expect P.parse_page_header(plain).body to be [1, 2, 3]
end

test "parse_page offsets accept decimal, numeric text, and whitespace-padded forms"
    import media_ogg_page to P
    set first to P.build_page({body: [1, 2, 3], segments: [3], serial: 5, sequence: 0})
    set second to P.build_page({body: [4], segments: [1], serial: 5, sequence: 1})
    set stream to []
    for each byte in first
        append("stream", byte)
    end
    for each byte in second
        append("stream", byte)
    end
    set offset_length to length(first)
    set accepted_offsets to [
        offset_length,
        offset_length * 1.0,
        to_text(offset_length),
        decimal.from_text(to_text(offset_length)),
        "  " + to_text(offset_length) + "  "
    ]
    for each offset in accepted_offsets
        set parsed to P.parse_page(stream, offset)
        expect parsed.ok to be yes
        expect parsed.offset to be offset_length
        expect parsed.sequence to be 1
        expect parsed.body to be [4]
        expect parsed.next to be length(stream)
    end
    set zero_text to P.parse_page(first, " 0 ")
    expect zero_text.ok to be yes
    expect zero_text.offset to be 0
    expect zero_text.sequence to be 0

    for each bad in ["-1", "0.5", decimal.from_text("-1"), decimal.from_text("0.5"), decimal.from_text("1.5")]
        set rejected to P.parse_page(stream, bad)
        expect rejected.ok to be no
        expect rejected.error_code to be "bad_offset"
    end
    for each beyond in [to_text(offset_length + 100), decimal.from_text("999999999999999999"), 1e308]
        set rejected_beyond to P.parse_page(stream, beyond)
        expect rejected_beyond.ok to be no
        expect rejected_beyond.error_code to be "truncated_header"
    end
end

test "alias normalization accepts type-distinct but equal option values"
    import media_ogg_page to P
    set page to P.build_page({
        body: "abc",
        data: [97, 98, 99],
        payload: "abc",
        segments: [3],
        lacing: [3],
        segment_table: bytes.text([3]),
        serial: 1,
        serial_number: decimal.from_text("1"),
        stream_serial: "1",
        stream_serial_number: " 1 ",
        sequence: 2,
        sequence_number: decimal.from_text("2"),
        page_sequence: "2",
        page_sequence_number: 2.0,
        seq: 2,
        granule_position: "5",
        granule: decimal.from_text("5"),
        granulepos: 5.0,
        version: "0",
        stream_structure_version: decimal.from_text("0"),
        header_type: "2",
        header_flags: 2,
        flags: 2.0
    })
    set header to P.parse_page_header(page)
    expect header.ok to be yes
    expect header.body to be [97, 98, 99]
    expect header.segments to be [3]
    expect header.serial to be 1
    expect header.sequence to be 2
    expect header.granule_position to be 5
    expect header.version to be 0
    expect header.header_type to be 2
    expect P.validate_crc(page) to be yes

    for each options in [
        {body: "abc", data: [97, 98, 100]},
        {body: [1], segments: [1], serial: 1, serial_number: "2"},
        {body: [1], segments: [1], sequence: 2, seq: decimal.from_text("3")},
        {body: [1], segments: [1], granule_position: "5", granulepos: 6}
    ]
        set caught to no
        set message to ""
        try
            P.build_page(options)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "conflicting") to be yes
    end
end

test "stream option records reject unknown keys and conflicting aliases"
    import media_ogg_page to P
    set p0 to P.build_page({body: [1], segments: [1], bos: yes, sequence: 0, serial: 3})
    set p1 to P.build_page({body: [2], segments: [1], eos: yes, sequence: 1, serial: 3})
    set no_eos to P.build_page({body: [2], segments: [1], eos: no, sequence: 1, serial: 3})
    set closed to []
    for each byte in p0
        append("closed", byte)
    end
    for each byte in p1
        append("closed", byte)
    end
    set open_stream to []
    for each byte in p0
        append("open_stream", byte)
    end
    for each byte in no_eos
        append("open_stream", byte)
    end

    set bad_options to [
        {require_eoss: no},
        {require_eoss: yes},
        {require_eos: no, extra: yes},
        {require_end_of_stream: yes, unknown_flag: no},
        {require_eos: nothing, require_end_of_stream: no, typo: nothing}
    ]
    for each options in bad_options
        set caught to no
        set message to ""
        try
            P.validate_stream(closed, options)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "unknown stream option") to be yes

        set caught to no
        set message to ""
        try
            P.validate_stream_chunks([p0, p1], options)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "unknown stream option") to be yes
    end

    set conflicts to [
        {require_eos: no, require_end_of_stream: yes},
        {require_eos: yes, require_end_of_stream: no},
        {require_end_of_stream: no, require_eos: yes}
    ]
    for each options in conflicts
        set caught to no
        set message to ""
        try
            P.validate_stream(closed, options)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "conflicting") to be yes

        set caught to no
        set message to ""
        try
            P.validate_stream_chunks([p0, p1], options)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "conflicting") to be yes
    end

    expect P.validate_stream(closed, {require_eos: yes, require_end_of_stream: yes}) to be yes
    expect P.validate_stream(open_stream, {require_eos: no, require_end_of_stream: no}) to be yes
    expect P.validate_stream_chunks([p0, no_eos], {require_eos: no, require_end_of_stream: no}) to be yes
    expect P.validate_stream(open_stream, {require_eos: yes, require_end_of_stream: yes}) to be no
    expect P.validate_stream(open_stream, yes) to be no
    expect P.validate_stream(open_stream, no) to be yes
    expect P.validate_stream_chunks([p0, no_eos], no) to be yes
end

test "raw lacing tables never report header continued from 255 values"
    import media_ogg_page to P
    set raw to P.lacing_segments([255, 10], no)
    expect raw.has_continuation to be yes
    expect raw.lacing_has_255 to be yes
    expect raw.continued to be no
    expect raw.header_continued to be no
    expect raw.cont_count to be 1
    expect raw.continued_segments to be [0]
    set auto_raw to P.lacing_segments([255, 10])
    expect auto_raw.has_continuation to be yes
    expect auto_raw.lacing_has_255 to be yes
    expect auto_raw.continued to be no
    expect auto_raw.header_continued to be no

    set header_cont_page to P.build_page({body: [1], segments: [1], header_type: 1, sequence: 1})
    set from_page to P.lacing_segments(header_cont_page)
    expect from_page.from_page to be yes
    expect from_page.continued to be yes
    expect from_page.header_continued to be yes
    expect from_page.lacing_has_255 to be no
    expect from_page.has_continuation to be no

    set body255 to []
    set index to 0
    while index < 255
        append("body255", index % 256)
        set index to index + 1
    end
    set lacing_page to P.build_page({body: body255, end_packet: no, header_type: 0, sequence: 1})
    set lacing_cont to P.lacing_segments(lacing_page)
    expect lacing_cont.continued to be no
    expect lacing_cont.header_continued to be no
    expect lacing_cont.lacing_has_255 to be yes
    expect lacing_cont.has_continuation to be yes
end

test "byte cap handles ZWJ grapheme clusters and rejects malformed surrogate text"
    import media_ogg_page to P
    set family to "👨‍👩‍👧‍👦"
    set rainbow to "🏳️‍🌈"
    set combining to "é"
    expect length(bytes.from_text(family)) to be 25
    expect length(bytes.from_text(rainbow)) to be 14
    expect length(bytes.from_text(combining)) to be 3
    expect P._mop_text_within_byte_cap(family, 25) to be yes
    expect P._mop_text_within_byte_cap(family, 24) to be no
    expect P._mop_text_within_byte_cap(rainbow, 14) to be yes
    expect P._mop_text_within_byte_cap(rainbow, 13) to be no
    expect P._mop_text_within_byte_cap(combining, 3) to be yes
    expect P._mop_text_within_byte_cap(combining, 2) to be no
    expect P._mop_text_within_byte_cap("😀", 4) to be yes
    expect P._mop_text_within_byte_cap("😀", 3) to be no

    set malformed_sequences to [
        [237, 160, 128],
        [237, 176, 128],
        [237, 168, 128, 237, 176, 128],
        [240, 159, 152],
        [248, 136, 128, 128, 128]
    ]
    for each bad_bytes in malformed_sequences
        set caught to no
        try
            set rejected_text to bytes.text(bad_bytes)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    set caught to no
    try
        set rejected_json to json.parse("\"\\uD800\"")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
