// Real-world stream coverage for the media_ogg_page package. The OpusHead
// fixture below is the standard Ogg Opus identification page: a BOS page with
// serial 0x12345678, sequence 0, one lacing value (19), and the RFC 7845
// identification packet. Its Ogg CRC-32 is 0x3EB0EC23.

test "parses a real OpusHead BOS page with the golden Ogg CRC"
    import media_ogg_page to P
    set opus_page to [79, 103, 103, 83, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 120, 86, 52, 18, 0, 0, 0, 0, 35, 236, 176, 62, 1, 19, 79, 112, 117, 115, 72, 101, 97, 100, 1, 2, 56, 1, 128, 187, 0, 0, 0, 0, 0]
    expect P.validate_crc(opus_page) to be yes
    expect P.compute_crc32(opus_page) to be 1051782179
    expect P.compute_crc32(opus_page, yes) to be 1051782179
    expect P.compute_crc32(opus_page, no) to be 2612551216
    set header to P.parse_page_header(opus_page)
    expect header.ok to be yes
    expect header.capture to be "OggS"
    expect header.version to be 0
    expect header.header_type to be 2
    expect header.bos to be yes
    expect header.eos to be no
    expect header.continued to be no
    expect header.granule_position to be 0
    expect header.serial to be 305419896
    expect header.sequence to be 0
    expect header.segment_count to be 1
    expect header.segments to be [19]
    expect header.body_length to be 19
    expect header.checksum to be 1051782179
    expect header.computed_crc to be 1051782179
    expect header.crc_ok to be yes
    expect header.header_size to be 28
    expect header.body_offset to be 28
    expect header.page_size to be 47
    expect header.next to be 47
    expect header.packet_count to be 1
    expect header.ends_packet to be yes
    expect header.has_continuation to be no
    expect length(header.body) to be 19
    expect header.body[0] to be 79
    expect header.body[1] to be 112
    expect header.body[8] to be 1
    expect header.body[9] to be 2
    expect header.body[18] to be 0
    set corrupted to []
    set index to 0
    while index < length(opus_page)
        if index is length(opus_page) - 1 then
            append("corrupted", 1)
        else
            append("corrupted", opus_page[index])
        end
        set index to index + 1
    end
    expect P.validate_crc(corrupted) to be no
    set corrupted_header to P.parse_page_header(corrupted)
    expect corrupted_header.ok to be no
    expect corrupted_header.error_code to be "bad_checksum"
    expect corrupted_header.body_length to be 19
    set bad_crc to []
    set index to 0
    while index < length(opus_page)
        if index is 22 then
            append("bad_crc", 0)
        else
            append("bad_crc", opus_page[index])
        end
        set index to index + 1
    end
    expect P.validate_crc(bad_crc) to be no
end

test "continued pages preserve flags, granule, serial, and sequence in a stream"
    import media_ogg_page to P
    set first_body to []
    set index to 0
    while index < 255
        append("first_body", 7)
        set index to index + 1
    end
    set first to P.build_page({body: first_body, segments: [255], continued: no, granule_position: -1, serial: 42, sequence: 10})
    set second to P.build_page({body: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9], segments: [10], continued: yes, serial: 42, sequence: 11})
    set stream to []
    for each byte in first
        append("stream", byte)
    end
    for each byte in second
        append("stream", byte)
    end
    expect P.validate_crc(stream) to be yes
    set first_header to P.parse_page_header(first)
    expect first_header.ok to be yes
    expect first_header.continued to be no
    expect first_header.granule_position to be -1
    expect first_header.sequence to be 10
    expect first_header.serial to be 42
    expect first_header.body_length to be 255
    expect first_header.has_continuation to be yes
    expect first_header.continuation_count to be 1
    expect first_header.packet_count to be 0
    expect first_header.ends_packet to be no
    set second_header to P.parse_page(stream, length(first))
    expect second_header.ok to be yes
    expect second_header.offset to be length(first)
    expect second_header.continued to be yes
    expect second_header.continued_packet to be yes
    expect second_header.header_type to be 1
    expect second_header.sequence to be 11
    expect second_header.serial to be 42
    expect second_header.body_length to be 10
    expect second_header.body to be [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
    expect second_header.next to be length(stream)
    expect second_header.remaining_size to be 0
end

test "lacing derivation terminates exact 255 and 510 byte bodies"
    import media_ogg_page to P
    set body255 to []
    set index to 0
    while index < 255
        append("body255", index % 256)
        set index to index + 1
    end
    set page255 to P.build_page({body: body255, serial: 1, sequence: 1})
    expect page255[26] to be 2
    expect page255[27] to be 255
    expect page255[28] to be 0
    expect length(page255) to be 284
    set header255 to P.parse_page_header(page255)
    expect header255.ok to be yes
    expect header255.segments to be [255, 0]
    expect header255.body_length to be 255
    expect header255.has_continuation to be yes
    expect header255.continuation_count to be 1
    expect header255.packet_count to be 1
    expect header255.ends_packet to be yes
    set body510 to []
    set index to 0
    while index < 510
        append("body510", index % 256)
        set index to index + 1
    end
    set page510 to P.build_page({body: body510, serial: 1, sequence: 2})
    expect page510[26] to be 3
    expect page510[27] to be 255
    expect page510[28] to be 255
    expect page510[29] to be 0
    expect length(page510) to be 540
    set header510 to P.parse_page_header(page510)
    expect header510.ok to be yes
    expect header510.segments to be [255, 255, 0]
    expect header510.body_length to be 510
    expect header510.continuation_count to be 2
    expect header510.packet_count to be 1
    expect header510.ends_packet to be yes
end

test "every proper truncation of a valid page is rejected with a structured error"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3, 4, 5], segments: [5], serial: 9, sequence: 3})
    expect length(page) to be 33
    set cut to 0
    while cut < length(page)
        set prefix to []
        set index to 0
        while index < cut
            append("prefix", page[index])
            set index to index + 1
        end
        set result to P.parse_page_header(prefix)
        expect result.ok to be no
        if cut < 27 then
            expect result.error_code to be "truncated_header"
        else if cut is 27 then
            expect result.error_code to be "truncated_segment_table"
        else
            expect result.error_code to be "truncated_body"
            expect result.body_length to be 5
            expect result.actual_size to be cut
        end
        expect P.validate_crc(prefix) to be no
        set cut to cut + 1
    end
end

test "parse_page rejects a wrong capture at an offset and out-of-range offsets"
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
    set misaligned to P.parse_page(stream, 1)
    expect misaligned.ok to be no
    expect misaligned.error_code to be "bad_capture"
    set beyond to P.parse_page(stream, length(stream) + 1)
    expect beyond.ok to be no
    expect beyond.error_code to be "truncated_header"
    set at_end to P.parse_page(stream, length(stream))
    expect at_end.ok to be no
    expect at_end.error_code to be "truncated_header"
    expect P.validate_crc(stream) to be yes
end

test "build_page rejects non-byte and over-count lacing values"
    import media_ogg_page to P
    set bad_segment_tables to [[256], [-1], [1.5], ["a"], [255, 256]]
    for each segments in bad_segment_tables
        set caught to no
        try
            P.build_page({body: [1, 2, 3], segments: segments})
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    set too_many to []
    set index to 0
    while index < 256
        append("too_many", 0)
        set index to index + 1
    end
    set caught to no
    try
        P.build_page({body: [], segments: too_many})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "serial, sequence, and unsigned granule boundaries round-trip"
    import media_ogg_page to P
    set page to P.build_page({body: [1], segments: [1], serial: 4294967295, sequence: 4294967295, granule_position: decimal.from_text("18446744073709551615"), unsigned_granule: yes})
    set header to P.parse_page_header(page)
    expect header.ok to be yes
    expect header.serial to be 4294967295
    expect header.sequence to be 4294967295
    expect header.granule_position to be -1
    expect header.granule_position_unsigned to be decimal.from_text("18446744073709551615")
    set zero_page to P.build_page({body: [], serial: 0, sequence: 0})
    set zero_header to P.parse_page_header(zero_page)
    expect zero_header.ok to be yes
    expect zero_header.serial to be 0
    expect zero_header.sequence to be 0
    expect zero_header.body_length to be 0
end

test "validate_stream_chunks assembles pages across arbitrary chunk boundaries"
    import media_ogg_page to P
    set p0 to P.build_page({body: [1, 2, 3], segments: [3], bos: yes, sequence: 0, serial: 7})
    set p1 to P.build_page({body: [4], segments: [1], eos: yes, sequence: 1, serial: 7})
    set stream to []
    for each byte in p0
        append("stream", byte)
    end
    for each byte in p1
        append("stream", byte)
    end
    expect P.validate_stream_chunks([p0, p1]) to be yes
    expect P.validate_stream_chunks(["", p0, [], p1, ""]) to be yes

    set chunks to []
    set index to 0
    while index < length(stream)
        set piece to []
        set stop to index + 3
        if stop > length(stream) then
            set stop to length(stream)
        end
        set cursor to index
        while cursor < stop
            append("piece", stream[cursor])
            set cursor to cursor + 1
        end
        append("chunks", piece)
        set index to stop
    end
    expect P.validate_stream_chunks(chunks) to be yes

    set single_bytes to []
    for each byte in p0
        set one to [byte]
        append("single_bytes", one)
    end
    append("single_bytes", p1)
    expect P.validate_stream_chunks(single_bytes) to be yes

    set prefix to []
    set index to 0
    while index < 10
        append("prefix", p1[index])
        set index to index + 1
    end
    expect P.validate_stream_chunks([p0, p1, prefix]) to be no
    expect P.validate_stream_chunks([p0, p1, [p1[0]]]) to be no
    expect P.validate_stream_chunks(["", []]) to be no

    set corrupt to []
    set index to 0
    while index < length(p1)
        if index is length(p1) - 1 then
            append("corrupt", (p1[index] + 1) % 256)
        else
            append("corrupt", p1[index])
        end
        set index to index + 1
    end
    set corrupt_chunks to []
    set index to 0
    while index < length(corrupt)
        set piece to []
        set stop to index + 4
        if stop > length(corrupt) then
            set stop to length(corrupt)
        end
        set cursor to index
        while cursor < stop
            append("piece", corrupt[cursor])
            set cursor to cursor + 1
        end
        append("corrupt_chunks", piece)
        set index to stop
    end
    set corrupt_stream_chunks to [p0]
    for each piece in corrupt_chunks
        append("corrupt_stream_chunks", piece)
    end
    expect P.validate_stream_chunks(corrupt_stream_chunks) to be no
    expect P.validate_stream_chunks([p0]) to be no
end

test "compute_crc32 uses the zeroed checksum field over the whole page"
    import media_ogg_page to P
    set page to P.build_page({body: [9, 8, 7, 6], segments: [4], serial: 12, sequence: 6})
    set stored to page[22] + page[23] * 256 + page[24] * 65536 + page[25] * 16777216
    set zeroed to []
    set index to 0
    while index < length(page)
        if index >= 22 and index < 26 then
            append("zeroed", 0)
        else
            append("zeroed", page[index])
        end
        set index to index + 1
    end
    expect stored to be P.compute_crc32(page)
    expect P.compute_crc32(page, yes) to be stored
    expect P.compute_crc32(zeroed, no) to be stored
    expect P.compute_crc32(page, no) is stored to be no
    set flipped to []
    set index to 0
    while index < length(page)
        if index is 14 then
            append("flipped", page[index] + 1)
        else
            append("flipped", page[index])
        end
        set index to index + 1
    end
    expect P.validate_crc(flipped) to be no
    set flipped_header to P.parse_page_header(flipped)
    expect flipped_header.ok to be no
    expect flipped_header.error_code to be "bad_checksum"
    expect flipped_header.body_length to be 4
end
