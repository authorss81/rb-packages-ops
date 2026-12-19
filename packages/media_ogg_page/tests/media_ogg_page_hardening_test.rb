// Hardening coverage for the media_ogg_page package: maximum-size pages,
// input caps, signed granule positions, reserved header bits, sanitized
// conversion errors, and the documented single-page validate_crc semantics.

test "a maximum-size page builds, validates, and parses"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 65025
        append("body", index % 256)
        set index to index + 1
    end
    set segments to []
    set index to 0
    while index < 255
        append("segments", 255)
        set index to index + 1
    end
    set page to P.build_page({body: body, segments: segments, sequence: 1})
    set derived to P.build_page({body: body, end_packet: no, sequence: 1})
    expect derived to be page
    expect length(page) to be 65307
    expect P.validate_crc(page) to be yes
    set header to P.parse_page_header(page)
    expect header.ok to be yes
    expect header.segment_count to be 255
    expect header.body_length to be 65025
    expect header.page_size to be 65307
    expect header.next to be 65307
    expect header.ends_packet to be no
    expect length(header.body) to be 65025
    expect header.body[0] to be 0
    expect header.body[65023] to be 255
    expect header.body[65024] to be 0
end

test "over-cap text and list inputs are rejected without scanning"
    import media_ogg_page to P
    to make_over_cap()
        set piece to "x"
        while length(piece) < 262145
            set piece to piece + piece
        end
        give back text.slice(piece, 0, 262145)
    end
    set over_text to make_over_cap()
    set text_result to P.parse_page_header(over_text)
    expect text_result.ok to be no
    expect text_result.error_code to be "too_large"
    expect text.contains(text_result.error, "media_ogg_page") to be yes
    set offset_result to P.parse_page(over_text, 0)
    expect offset_result.ok to be no
    expect offset_result.error_code to be "too_large"
    expect P.validate_crc(over_text) to be no
    set over_list to bytes.from_text(over_text)
    set list_result to P.parse_page_header(over_list)
    expect list_result.ok to be no
    expect list_result.error_code to be "too_large"
    expect P.validate_crc(over_list) to be no
    set caught to no
    set message to ""
    try
        P.build_page({body: over_text})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_ogg_page") to be yes
    set caught to no
    try
        P.compute_crc32(over_list)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.lacing_segments(over_list)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    expect P.is_ogg_page(over_text) to be no

    // Over-cap lists with an invalid first byte prove the length cap is
    // checked before any per-byte validation scan runs.
    set over_bad_list to ["not-a-byte"]
    set index to 1
    while index < 262146
        append("over_bad_list", 0)
        set index to index + 1
    end
    set bad_list_result to P.parse_page_header(over_bad_list)
    expect bad_list_result.ok to be no
    expect bad_list_result.error_code to be "too_large"
    expect text.contains(bad_list_result.error, "at most 262144") to be yes
    expect P.validate_crc(over_bad_list) to be no
    set caught_bad to no
    set bad_message to ""
    try
        P.build_page({body: over_bad_list})
    catch error of Runtime
        set caught_bad to yes
        set bad_message to to_text(error)
    end
    expect caught_bad to be yes
    expect text.contains(bad_message, "at most 262144") to be yes
    set caught_bad to no
    set bad_message to ""
    try
        P.lacing_segments(over_bad_list)
    catch error of Runtime
        set caught_bad to yes
        set bad_message to to_text(error)
    end
    expect caught_bad to be yes
    expect text.contains(bad_message, "at most 262144") to be yes
    set caught_bad to no
    set bad_message to ""
    try
        P.compute_crc32(over_bad_list)
    catch error of Runtime
        set caught_bad to yes
        set bad_message to to_text(error)
    end
    expect caught_bad to be yes
    expect text.contains(bad_message, "at most 65307") to be yes
    expect P.is_ogg_page(over_bad_list) to be no
end

test "granule position uses signed two's-complement and exposes the unsigned value"
    import media_ogg_page to P
    set minus_one to P.build_page({body: [1], segments: [1], granule_position: -1})
    set minus_one_header to P.parse_page_header(minus_one)
    expect minus_one_header.ok to be yes
    expect minus_one_header.granule_position to be -1
    expect minus_one_header.granule to be -1
    expect minus_one_header.granule_position_unsigned to be decimal.from_text("18446744073709551615")
    expect minus_one_header.granule_unsigned to be decimal.from_text("18446744073709551615")

    set max_signed to decimal.from_text("9223372036854775807")
    set max_page to P.build_page({body: [1], segments: [1], granule_position: max_signed})
    set max_header to P.parse_page_header(max_page)
    expect max_header.ok to be yes
    expect max_header.granule_position to be max_signed
    expect max_header.granule_position_unsigned to be max_signed

    set min_signed to decimal.from_text("-9223372036854775808")
    set min_page to P.build_page({body: [1], segments: [1], granule_position: min_signed})
    set min_header to P.parse_page_header(min_page)
    expect min_header.ok to be yes
    expect min_header.granule_position to be min_signed
    expect min_header.granule_position_unsigned to be decimal.from_text("9223372036854775808")

    set caught to no
    try
        P.build_page({body: [1], segments: [1], granule_position: decimal.from_text("-9223372036854775809")})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.build_page({body: [1], segments: [1], granule_position: decimal.from_text("18446744073709551616")})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "build_page rejects reserved header type bits"
    import media_ogg_page to P
    set allowed to P.build_page({body: [1], segments: [1], header_type: 7})
    set allowed_header to P.parse_page_header(allowed)
    expect allowed_header.ok to be yes
    expect allowed_header.header_type to be 7
    set caught to no
    try
        P.build_page({body: [1], segments: [1], header_type: 8})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.build_page({body: [1], segments: [1], header_type: 255})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end

test "decimal conversion errors carry the package prefix without echoing input"
    import media_ogg_page to P
    set caught to no
    set message to ""
    try
        P.build_page({body: [1], segments: [1], serial: "abc"})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_ogg_page") to be yes
    expect text.contains(message, "abc") to be no
    set caught to no
    set message to ""
    try
        P.build_page({body: [1], segments: [1], sequence: "123x"})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_ogg_page") to be yes
    expect text.contains(message, "123x") to be no
end

test "validate_crc checks every page and rejects trailing bytes"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3], segments: [3], sequence: 0})
    set second to P.build_page({body: [4], segments: [1], sequence: 1})
    set stream to []
    for each byte in page
        append("stream", byte)
    end
    for each byte in second
        append("stream", byte)
    end
    expect P.validate_crc(page) to be yes
    expect P.validate_crc(stream) to be yes
    append("stream", 0)
    append("stream", 1)
    append("stream", 2)
    expect P.validate_crc(stream) to be no
end

test "compute_crc32 auto-zeroes the checksum only for a 27-byte OggS header prefix"
    import media_ogg_page to P
    set short to [79, 103, 103, 83]
    while length(short) < 22
        append("short", 0)
    end
    append("short", 9)
    append("short", 8)
    append("short", 7)
    append("short", 6)
    expect length(short) to be 26
    expect P.compute_crc32(short) to be P.compute_crc32(short, no)
    expect P.compute_crc32(short) is P.compute_crc32(short, yes) to be no
    append("short", 0)
    expect length(short) to be 27
    expect P.compute_crc32(short) to be P.compute_crc32(short, yes)
    expect P.compute_crc32(short) is P.compute_crc32(short, no) to be no
    append("short", 5)
    expect length(short) to be 28
    expect P.compute_crc32(short) to be P.compute_crc32(short, no)
    expect P.compute_crc32(short) is P.compute_crc32(short, yes) to be no
end

test "validate_crc and validate_crc_chunks raise on bad types like the other codec helpers"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3], segments: [3]})
    for each bad in [nothing, 123, yes, {}]
        set caught to no
        set message to ""
        try
            P.validate_crc(bad)
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
    end
    set caught to no
    try
        P.validate_crc([79, 103, 103, 83, "x"])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.validate_crc_chunks([page, nothing])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.validate_crc_chunks([page, 42])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    expect P.validate_crc_chunks([page, []]) to be yes
    expect P.validate_crc_chunks([[], ""]) to be no
    expect P.validate_crc_chunks([page, "not an ogg page"]) to be no
end

test "build_page rejects nonzero versions unless the fixture escape hatch is explicit"
    import media_ogg_page to P
    for each bad_version in [1, 5, 255]
        set caught to no
        set message to ""
        try
            P.build_page({body: [1], segments: [1], version: bad_version})
        catch error of Runtime
            set caught to yes
            set message to to_text(error)
        end
        expect caught to be yes
        expect text.contains(message, "media_ogg_page") to be yes
        expect text.contains(message, "allow_invalid_version") to be yes
        set malformed to P.build_page({body: [1], segments: [1], version: bad_version, allow_invalid_version: yes})
        set header to P.parse_page_header(malformed)
        expect header.ok to be no
        expect header.error_code to be "bad_version"
    end
    set caught to no
    try
        P.build_page({body: [1], segments: [1], version: 1, allow_invalid_version: "yes"})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set zero to P.build_page({body: [1], segments: [1], version: 0, allow_invalid_version: yes})
    expect P.parse_page_header(zero).ok to be yes
end

test "lacing_segments rejects OggS-prefixed invalid and multi-page input in auto mode"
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
    set caught to no
    try
        P.lacing_segments(stream)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set corrupted to []
    set index to 0
    while index < length(first)
        if index is length(first) - 1 then
            append("corrupted", first[index] + 1)
        else
            append("corrupted", first[index])
        end
        set index to index + 1
    end
    set caught to no
    try
        P.lacing_segments(corrupted)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set forced to P.lacing_segments(corrupted, no)
    expect forced.count to be length(corrupted)
    set expected_body_length to 0
    for each byte in corrupted
        set expected_body_length to expected_body_length + byte
    end
    expect forced.body_length to be expected_body_length
end

test "build_page fails end_packet yes at the 255-lace boundary while end_packet no succeeds"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 65025
        append("body", index % 256)
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        P.build_page({body: body, end_packet: yes})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_ogg_page") to be yes
    expect text.contains(message, "end_packet") to be yes
    set open to P.build_page({body: body, end_packet: no, sequence: 3})
    set header to P.parse_page_header(open)
    expect header.ok to be yes
    expect header.ends_packet to be no
    expect header.segment_count to be 255
    expect P.validate_crc(open) to be yes
end

test "validate_crc_chunks enforces the 1 MiB streaming budget"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 65025
        append("body", index % 256)
        set index to index + 1
    end
    set max_page to P.build_page({body: body, end_packet: no})
    expect length(max_page) to be 65307
    set page to P.build_page({body: [1, 2, 3], segments: [3]})
    expect P.validate_crc_chunks([page, page]) to be yes
    set over_budget to []
    set index to 0
    while index < 17
        append("over_budget", max_page)
        set index to index + 1
    end
    expect P.validate_crc_chunks(over_budget) to be no
end

test "validate_crc_chunks rejects a single oversized text chunk before conversion"
    import media_ogg_page to P
    set piece to "xxxxxxxxxxxxxxxx"
    set pieces to []
    set index to 0
    while index < 65537
        append("pieces", piece)
        set index to index + 1
    end
    set giant_text to text.join(pieces, "")
    expect length(giant_text) to be 1048592
    set result to yes
    try
        set result to P.validate_crc_chunks([giant_text])
    catch error of Runtime
        set result to yes
    end
    expect result to be no
    // A huge trailing chunk must also be rejected without reaching the
    // per-chunk conversion pass, even after a valid leading page.
    set page to P.build_page({body: [1, 2, 3], segments: [3]})
    set mixed to [page, giant_text]
    set mixed_result to yes
    try
        set mixed_result to P.validate_crc_chunks(mixed)
    catch error of Runtime
        set mixed_result to yes
    end
    expect mixed_result to be no
end

test "validate_crc_chunks accounts for multibyte text bytes before later type errors"
    import media_ogg_page to P
    set unit to "😀"
    set big to unit
    set index to 0
    while index < 18
        set big to big + big
        set index to index + 1
    end
    expect length(big) to be 262144
    expect length(bytes.from_text(big)) to be 1048576
    set over_big to big + unit
    expect length(over_big) to be 262145
    expect length(bytes.from_text(over_big)) to be 1048580
    set caught to no
    set result to yes
    try
        set result to P.validate_crc_chunks([over_big, 123])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be no
    expect result to be no
end

test "validate_stream uses the stream byte budget for both text and raw-list inputs"
    import media_ogg_page to P
    set text_block to "x"
    set index to 0
    while index < 20
        set text_block to text_block + text_block
        set index to index + 1
    end
    expect length(text_block) to be 1048576
    set medium_text to text.slice(text_block, 0, 300000)
    set medium_conv to P._mop_try_stream_bytes(medium_text)
    expect medium_conv.ok to be yes
    expect length(medium_conv.data) to be 300000
    set over_conv to P._mop_try_stream_bytes(text_block + "x")
    expect over_conv.ok to be no
    expect over_conv.error_code to be "too_large"

    set body to []
    set index to 0
    while index < 55000
        append("body", index % 256)
        set index to index + 1
    end
    set stream to []
    set index to 0
    while index < 5
        set page to P.build_page({body: body, serial: 55, sequence: index, bos: no, eos: no})
        if index is 0 then
            set page to P.build_page({body: body, serial: 55, sequence: index, bos: yes, eos: no})
        else if index is 4 then
            set page to P.build_page({body: body, serial: 55, sequence: index, bos: no, eos: yes})
        end
        for each byte in page
            append("stream", byte)
        end
        set index to index + 1
    end
    expect length(stream) > 262144 to be yes
    expect P.validate_stream(stream) to be yes
    expect P.validate_stream(text_block + "x") to be no
end

test "lacing_segments rejects oversized raw tables before copying"
    import media_ogg_page to P
    set raw to ["not-a-byte"]
    set index to 1
    while index < 256
        append("raw", 0)
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        P.lacing_segments(raw, no)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "more than 255") to be yes
    set caught to no
    try
        P.lacing_segments(raw)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
