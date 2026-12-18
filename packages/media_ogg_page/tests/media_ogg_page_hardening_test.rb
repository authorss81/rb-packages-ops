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
    set derived to P.build_page({body: body, sequence: 1})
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

test "compute_crc32 auto-zeroes the checksum for a 26-byte OggS prefix"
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
    expect P.compute_crc32(short) to be P.compute_crc32(short, yes)
    expect P.compute_crc32(short) is P.compute_crc32(short, no) to be no
end
