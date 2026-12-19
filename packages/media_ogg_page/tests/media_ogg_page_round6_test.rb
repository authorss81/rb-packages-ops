// Round-6 hardening for media_ogg_page: byte-accurate multibyte caps and an
// is_ogg_page prefix fast path, strict build_page option validation,
// header-type/flag conflict detection, opt-in body synthesis, numeric-form
// parse_page offsets, and normalized alias equality.

test "multibyte text caps are byte-accurate and is_ogg_page only inspects the prefix"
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
    expect P.is_ogg_page(exact_text) to be yes
    set over_text to "OggS" + block
    expect length(over_text) to be 65540
    expect P.is_ogg_page(over_text) to be no
    expect P.is_ogg_page("xxxx" + block) to be no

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
