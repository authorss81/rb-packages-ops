// Round-5 review hardening: adversarial one-byte fragmentation of maximum
// pages (linear stream validation) and immutable capture/build-option
// whitelists that cannot be poisoned through module-scope mutable lists.

test "maximum page fragmented into one-byte chunks validates without rescanning"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 65024
        append("body", index % 251)
        set index to index + 1
    end
    set laces to []
    set index to 0
    while index < 254
        append("laces", 255)
        set index to index + 1
    end
    append("laces", 254)
    set page to P.build_page({body: body, segments: laces, bos: yes, eos: yes, sequence: 0, serial: 99})
    expect length(page) to be 65306
    set chunks to []
    for each byte in page
        set one to [byte]
        append("chunks", one)
    end
    expect P.validate_stream_chunks(chunks) to be yes
end

test "multiple maximum pages survive fragmented chunks under the stream budget"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 65024
        append("body", index % 241)
        set index to index + 1
    end
    set laces to []
    set index to 0
    while index < 254
        append("laces", 255)
        set index to index + 1
    end
    append("laces", 254)
    set first to P.build_page({body: body, segments: laces, bos: yes, sequence: 0, serial: 7})
    set second to P.build_page({body: body, segments: laces, eos: yes, sequence: 1, serial: 7})
    set chunks to []
    // Two-byte chunks keep the total chunk count under OGG_MAX_CRC_CHUNKS
    // while still forcing fragmented body assembly on both maximum pages.
    set index to 0
    while index < length(first)
        set piece to [first[index]]
        if index + 1 < length(first) then
            append("piece", first[index + 1])
        end
        append("chunks", piece)
        set index to index + 2
    end
    set index to 0
    while index < length(second)
        set piece to [second[index]]
        if index + 1 < length(second) then
            append("piece", second[index + 1])
        end
        append("chunks", piece)
        set index to index + 2
    end
    expect P.validate_stream_chunks(chunks) to be yes
end

test "capture and build option whitelists reject near-miss and adversarial keys"
    import media_ogg_page to P
    set unknown_options to [
        {bogus_option: 1},
        {body_bytes: [1]},
        {Body: [1]},
        {serial_number_extra: 1},
        {header_flag: 2},
        {granule_pos: 0},
        {page_sequence_no: 0},
        {lacing_table: [1]},
        {synthesize_bod: yes},
        {body: [1], unknown_extra: 2}
    ]
    for each options in unknown_options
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

    // Unknown stream option records fail closed instead of silently falling
    // back to defaults.
    set page to P.build_page({body: [1], segments: [1], bos: yes, eos: yes, serial: 1, sequence: 0})
    set unknown_stream_options to [
        {bogus_option: yes},
        {require_eos: yes, unknown_extra: yes},
        {strict_granule: no, extra_flag: no},
        {require_end_of_stream: yes, strict_granule_positions: no, unexpected: yes}
    ]
    for each options in unknown_stream_options
        set caught to no
        set message to ""
        try
            P.validate_stream(page, options)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "unknown stream option") to be yes
    end

    // Conflicting aliases are still rejected rather than resolved by order.
    set conflict_caught to no
    set conflict_message to ""
    try
        P.build_page({body: [1], data: [2], segments: [1]})
    catch error of Runtime
        set conflict_caught to yes
        set conflict_message to to_text(error)
    end
    expect conflict_caught to be yes
    expect text.contains(conflict_message, "media_ogg_page") to be yes

    // Capture validation accepts real OggS pages and rejects near-miss magic.
    expect P.is_ogg_page(page) to be yes
    set bad_capture to []
    set index to 0
    for each byte in page
        if index is 0 then
            append("bad_capture", 78)
        else
            append("bad_capture", byte)
        end
        set index to index + 1
    end
    expect P.is_ogg_page(bad_capture) to be no
    set short_capture to [79, 103, 103, 84]
    expect P.is_ogg_page(short_capture) to be no
    set capture_const_blocked to no
    try
        set leaked to P.OGG_CAPTURE_TEXT
    catch error of Runtime
        set capture_const_blocked to yes
    end
    expect capture_const_blocked to be yes

    // Every documented alias group still produces the same page bytes.
    set base_page to P.build_page({body: [9], segments: [1], granule_position: 0, serial: 1, sequence: 0})
    set alias_page to P.build_page({
        stream_structure_version: 0,
        data: [9],
        lacing: [1],
        granule: 0,
        serial_number: 1,
        page_sequence: 0
    })
    expect alias_page to be base_page
    expect P.is_ogg_page(alias_page) to be yes

    set flagged_page to P.build_page({body: [9], segments: [1], header_flags: 2, serial: 1, sequence: 0})
    set flag_alias_page to P.build_page({payload: [9], segment_table: [1], beginning_of_stream: yes, stream_serial: 1, sequence_number: 0})
    expect flag_alias_page to be flagged_page
    set payload_alias_page to P.build_page({payload: [9], lacing: [1], bos: yes, stream_serial_number: 1, seq: 0})
    expect payload_alias_page to be flagged_page

    // Mutating caller-owned option lists after build_page cannot change the
    // emitted page bytes.
    set input_body to [9]
    set mutating_options to {body: input_body, segments: [1], serial: 1, sequence: 0}
    set built to P.build_page(mutating_options)
    append("input_body", 7)
    set mutating_options.body to input_body
    expect built to be base_page
    expect length(built) to be 29
end
