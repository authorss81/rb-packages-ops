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
    set open_page to P.build_page({body: body255, segments: [255], granule_position: -1, bos: yes, sequence: 0, serial: 9})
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

test "reachable CRC table helpers reject forged tables and bad ranges"
    import media_ogg_page to P
    set tables to P._mop_crc_tables()
    expect P._mop_crc_update(0, "123456789", tables) to be P.compute_crc32("123456789", no)

    // Missing fields and non-list records fail with package errors.
    set bad_records to [
        "not a record",
        {},
        {nibble: []}
    ]
    for each bad_tables in bad_records
        set caught to no
        set message to ""
        try
            P._mop_crc_update(0, [1, 2, 3], bad_tables)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
    end

    // Forged nibble and layer table entries are rejected before use.
    set bad_nibble to []
    set index to 0
    while index < 256
        if index is 0 then
            append("bad_nibble", 16)
        else
            append("bad_nibble", tables.nibble[index])
        end
        set index to index + 1
    end
    set nibble_record to tables
    set nibble_record.nibble to bad_nibble
    set caught to no
    try
        P._mop_crc_update(0, [1], nibble_record)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P._mop_crc_range(0, [1], 0, 1, nibble_record, -1, -1)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set bad_layer to []
    set index to 0
    while index < 256
        if index is 0 then
            append("bad_layer", 300)
        else
            append("bad_layer", 0)
        end
        set index to index + 1
    end
    set layer_record to P._mop_crc_tables()
    set layer_record.m00 to bad_layer
    set caught to no
    try
        P._mop_crc_update(0, [1], layer_record)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set short_record to P._mop_crc_tables()
    set short_record.m33 to [1, 2]
    set caught to no
    try
        P._mop_crc_update(0, [1], short_record)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    // Direct CRC range calls validate data bytes and every bound.
    set range_cases to [
        {crc: -1, data: [1], start: 0, stop: 1, zero_from: -1, zero_to: -1},
        {crc: 0, data: [256], start: 0, stop: 1, zero_from: -1, zero_to: -1},
        {crc: 0, data: 1, start: 0, stop: 1, zero_from: -1, zero_to: -1},
        {crc: 0, data: [1], start: -1, stop: 1, zero_from: -1, zero_to: -1},
        {crc: 0, data: [1], start: 0, stop: 2, zero_from: -1, zero_to: -1},
        {crc: 0, data: [1], start: 1, stop: 0, zero_from: -1, zero_to: -1},
        {crc: 0, data: [1], start: 0, stop: 1, zero_from: 0, zero_to: 2},
        {crc: 0, data: [1], start: 0, stop: 1, zero_from: 1, zero_to: 0}
    ]
    for each case in range_cases
        set caught to no
        try
            P._mop_crc_range(case.crc, case.data, case.start, case.stop, tables, case.zero_from, case.zero_to)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "reachable nibble XOR and checksum splice helpers validate table and page bytes"
    import media_ogg_page to P
    set nibble to P._mop_nibble_table()
    expect length(nibble) to be 256
    expect P._mop_xor8_with_table(nibble, 171, 205) to be P._mop_xor8(171, 205)

    set short_table to []
    set index to 0
    while index < 255
        append("short_table", nibble[index])
        set index to index + 1
    end
    set bad_table to []
    set index to 0
    while index < 256
        if index is 0 then
            append("bad_table", 16)
        else
            append("bad_table", nibble[index])
        end
        set index to index + 1
    end
    set table_cases to [short_table, bad_table, [1.5]]
    for each table in table_cases
        set caught to no
        try
            P._mop_xor8_with_table(table, 1, 2)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end

    set page to P.build_page({body: [1], segments: [1]})
    set spliced to P._mop_splice_checksum(page, 0)
    expect length(spliced) to be length(page)
    expect spliced[22] to be 0
    expect spliced[25] to be 0
    set bad_page to []
    set index to 0
    while index < length(page)
        if index is 5 then
            append("bad_page", 300)
        else
            append("bad_page", page[index])
        end
        set index to index + 1
    end
    set caught to no
    try
        P._mop_splice_checksum(bad_page, 0)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "parse_page validates verify_crc before input and offset options"
    import media_ogg_page to P
    set page to P.build_page({body: [1], segments: [1]})
    expect P.parse_page(123, -5, "bad").error_code to be "bad_verify"
    expect P.parse_page(page, -1, 7).error_code to be "bad_verify"
    expect P.parse_page(page, 999999, no).error_code to be "truncated_header"
    expect P.parse_page(page, -1, yes).error_code to be "bad_offset"
    expect P.parse_page_header(nothing, "bad").error_code to be "bad_verify"

    set caught to no
    try
        P._mop_parse_at("not a list", -1, "bad")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "text byte-budget precheck is capped and handles multibyte text"
    import media_ogg_page to P
    expect P._mop_text_utf8_len_capped("abc", 3) to be 3
    expect P._mop_text_utf8_len_capped("abc", 2) to be -1
    set unit to "😀"
    set big to unit
    set index to 0
    while index < 18
        set big to big + big
        set index to index + 1
    end
    // 262144 4-byte code points = 1048576 bytes, crossing the 32768-char slice path.
    expect length(big) to be 262144
    expect P._mop_text_utf8_len_capped(big, 1048576) to be 1048576
    expect P._mop_text_utf8_len_capped(big + unit, 1048576) to be -1
    expect P._mop_text_utf8_len_capped("", 0) to be 0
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
