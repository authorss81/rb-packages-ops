// Round-4 review hardening for media_ogg_page: bounded decimal-text option
// parsing, explicit finite/integer/sign validation of numeric options,
// defensive copying of list results, and deterministic non-finite guards.

test "build_page bounds numeric option text before decimal parsing"
    import media_ogg_page to P
    set huge_digits to ""
    set index to 0
    while index < 200
        set huge_digits to huge_digits + "9"
        set index to index + 1
    end
    set huge_options to [
        {serial: huge_digits},
        {sequence: huge_digits},
        {granule_position: huge_digits},
        {version: huge_digits},
        {header_type: huge_digits},
        {serial: "-" + huge_digits}
    ]
    for each options in huge_options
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
        expect text.contains(message, "at most 64") to be yes
    end
    set high_precision_decimals to [
        decimal.from_text("99999999999999999999999999999999999999"),
        decimal.from_text("-99999999999999999999999999999999999999"),
        decimal.from_text("12345678901234567890.123456789012345678")
    ]
    for each huge_decimal in high_precision_decimals
        for each options in [
            {serial: huge_decimal},
            {sequence: huge_decimal},
            {granule_position: huge_decimal},
            {version: huge_decimal},
            {header_type: huge_decimal}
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
        end
    end
end

test "build_page rejects exponent and non-finite numeric text forms"
    import media_ogg_page to P
    set bad_texts to ["1e5", "1E5", " 2e3 ", "NaN", "nan", "Infinity", "-Infinity", "inf", "0x10", "1_000", "", "   ", "1.5"]
    for each bad in bad_texts
        for each field in ["serial", "sequence", "granule_position", "version", "header_type"]
            set options to {}
            if field is "serial" then
                set options to {serial: bad}
            else if field is "sequence" then
                set options to {sequence: bad}
            else if field is "granule_position" then
                set options to {granule_position: bad}
            else if field is "version" then
                set options to {version: bad}
            else
                set options to {header_type: bad}
            end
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
end

test "build_page still accepts exact boundary decimal and text options"
    import media_ogg_page to P
    set text_page to P.build_page({
        body: [1, 2, 3],
        segments: [3],
        serial: "4294967295",
        sequence: "0",
        granule_position: "-9223372036854775808",
        version: "0",
        header_type: "7"
    })
    set header to P.parse_page_header(text_page)
    expect header.ok to be yes
    expect header.serial to be 4294967295
    expect header.sequence to be 0
    expect header.granule_position to be decimal.from_text("-9223372036854775808")
    expect header.version to be 0
    expect header.header_type to be 7
    expect P.validate_crc(text_page) to be yes

    set decimal_page to P.build_page({
        body: [9],
        segments: [1],
        serial: decimal.from_text("4294967295"),
        sequence: decimal.from_text("1"),
        granule_position: decimal.from_text("18446744073709551615"),
        unsigned_granule: yes,
        version: decimal.from_text("0"),
        header_type: decimal.from_text("0")
    })
    set decimal_header to P.parse_page_header(decimal_page)
    expect decimal_header.ok to be yes
    expect decimal_header.serial to be 4294967295
    expect decimal_header.sequence to be 1
    expect decimal_header.granule_position to be 0 - 1
    expect decimal_header.granule_unsigned to be decimal.from_text("18446744073709551615")
    expect P.validate_crc(decimal_page) to be yes

    set max_granule to P.build_page({body: [1], segments: [1], granule_position: decimal.from_text("-9223372036854775808")})
    expect P.parse_page_header(max_granule).granule_position to be decimal.from_text("-9223372036854775808")
end

test "build_page rejects non-whole and out-of-range decimal options"
    import media_ogg_page to P
    set bad_decimals to [decimal.from_text("1.5"), decimal.from_text("-1"), decimal.from_text("4294967296"), decimal.from_text("18446744073709551616")]
    for each bad in bad_decimals
        set caught to no
        try
            P.build_page({body: [1], segments: [1], serial: bad})
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    set bad_granules to [decimal.from_text("18446744073709551616"), decimal.from_text("-9223372036854775809"), decimal.from_text("1.25")]
    for each bad in bad_granules
        set caught to no
        try
            P.build_page({body: [1], segments: [1], granule_position: bad})
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    set huge_number to 9007199254740992
    set caught_number to no
    try
        P.build_page({body: [1], segments: [1], serial: huge_number})
    catch error of Runtime
        set caught_number to yes
    end
    expect caught_number to be yes
    set high_precision to decimal.from_text("12345678901234567890.123456789012345678")
    for each high_field in ["serial", "sequence", "granule_position", "version", "header_type"]
        set caught_high to no
        set high_message to ""
        try
            if high_field is "serial" then
                P.build_page({body: [1], segments: [1], serial: high_precision})
            else if high_field is "sequence" then
                P.build_page({body: [1], segments: [1], sequence: high_precision})
            else if high_field is "granule_position" then
                P.build_page({body: [1], segments: [1], granule_position: high_precision})
            else if high_field is "version" then
                P.build_page({body: [1], segments: [1], version: high_precision})
            else
                P.build_page({body: [1], segments: [1], header_type: high_precision})
            end
        catch error of Runtime
            set caught_high to yes
            set high_message to to_text(error)
        end
        expect caught_high to be yes
        expect text.contains(high_message, "media_ogg_page") to be yes
    end
end

test "non-finite numeric guards reject non-decimals directly and codec rejects special text"
    import media_ogg_page to P
    expect P._mop_decimal_is_finite(decimal.from_text("1.25")) to be yes
    expect P._mop_decimal_is_finite(decimal.from_text("-0.5")) to be yes
    expect P._mop_decimal_is_finite(1) to be no
    expect P._mop_decimal_is_finite(1.25) to be no
    expect P._mop_decimal_is_finite("1.25") to be no
    expect P._mop_decimal_is_finite(nothing) to be no
    expect P._mop_decimal_is_finite(yes) to be no
    expect P._mop_decimal_is_finite([]) to be no
    for each special in ["NaN", "nan", "Infinity", "-Infinity", "inf"]
        set result to P.parse_page(special)
        expect result.ok to be no
        set caught to no
        try
            P._mop_decimal(special, "value")
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "lacing_segments result lists are defensive copies"
    import media_ogg_page to P
    set input to [4, 2, 5]
    set result to P.lacing_segments(input, no)
    expect result.ok to be yes
    expect result.segments to be [4, 2, 5]
    expect result.lacing to be [4, 2, 5]
    expect result.body_length to be 11
    expect result.count to be 3

    set result.segments to push(result.segments, 9)
    set result.lacing to push(result.lacing, 7)
    expect result.segments to be [4, 2, 5, 9]
    expect result.lacing to be [4, 2, 5, 7]
    expect result.count to be 3
    expect result.body_length to be 11

    set input to push(input, 1)
    expect input to be [4, 2, 5, 1]
    expect result.segments to be [4, 2, 5, 9]
    expect result.lacing to be [4, 2, 5, 7]
    expect result.body_length to be 11
end

test "lacing_segments derives copies for text input and page_lacing"
    import media_ogg_page to P
    set text_input to "abc"
    set result to P.lacing_segments(text_input, no)
    expect result.segments to be [97, 98, 99]
    expect result.lacing to be [97, 98, 99]
    expect result.count to be 3
    expect result.body_length to be 294
    expect result.has_continuation to be no
    expect result.cont_count to be 0
    expect result.continued_segments to be []
    set result.segments to push(result.segments, 0)
    expect result.lacing to be [97, 98, 99]

    set page to P.build_page({body: [1, 2, 3], segments: [3], serial: 7, sequence: 2})
    set from_page to P.page_lacing(page)
    expect from_page.ok to be yes
    expect from_page.segments to be [3]
    expect from_page.lacing to be [3]
    set from_page.segments to push(from_page.segments, 8)
    expect from_page.lacing to be [3]
    expect from_page.body_length to be 3
end

test "build_page does not alias caller body or segment lists"
    import media_ogg_page to P
    set body to [1, 2, 3]
    set segments to [3]
    set page to P.build_page({body: body, segments: segments, serial: 3, sequence: 1})
    set body to push(body, 99)
    set segments to push(segments, 1)
    expect length(body) to be 4
    expect length(segments) to be 2
    set parsed to P.parse_page(page)
    expect parsed.ok to be yes
    expect parsed.body to be [1, 2, 3]
    expect parsed.segments to be [3]
    expect parsed.body_length to be 3
end

test "parse_page input list mutation does not affect a parsed page"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3], segments: [3], serial: 8, sequence: 4})
    set input to []
    for each item in page
        append("input", item)
    end
    set parsed to P.parse_page(input, 0, yes)
    expect parsed.ok to be yes
    set input to push(input, 42)
    expect parsed.ok to be yes
    expect parsed.body to be [1, 2, 3]
    expect P.validate_crc(page) to be yes
end

test "parse_page result aliases are independent defensive copies"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3, 4], segments: [4], serial: 5, sequence: 6})
    set parsed to P.parse_page_header(page)
    expect parsed.ok to be yes
    expect parsed.segments to be [4]
    expect parsed.lacing to be [4]
    expect parsed.segment_table to be [4]
    expect parsed.body to be [1, 2, 3, 4]
    expect parsed.data to be [1, 2, 3, 4]
    expect parsed.payload to be [1, 2, 3, 4]
    expect parsed.magic to be [79, 103, 103, 83]

    set segments_view to parsed.segments
    append("segments_view", 9)
    expect segments_view to be [4, 9]
    expect parsed.segments to be [4]
    expect parsed.lacing to be [4]
    expect parsed.segment_table to be [4]
    set parsed.segments to push(parsed.segments, 9)
    expect parsed.segments to be [4, 9]
    expect parsed.lacing to be [4]
    expect parsed.segment_table to be [4]
    set parsed.lacing to push(parsed.lacing, 8)
    expect parsed.lacing to be [4, 8]
    expect parsed.segment_table to be [4]

    set body_view to parsed.body
    append("body_view", 7)
    expect body_view to be [1, 2, 3, 4, 7]
    expect parsed.body to be [1, 2, 3, 4]
    expect parsed.data to be [1, 2, 3, 4]
    expect parsed.payload to be [1, 2, 3, 4]
    set parsed.body to push(parsed.body, 7)
    expect parsed.body to be [1, 2, 3, 4, 7]
    expect parsed.data to be [1, 2, 3, 4]
    expect parsed.payload to be [1, 2, 3, 4]
    set parsed.data to push(parsed.data, 6)
    expect parsed.data to be [1, 2, 3, 4, 6]
    expect parsed.payload to be [1, 2, 3, 4]

    set parsed.magic to push(parsed.magic, 0)
    expect parsed.magic to be [79, 103, 103, 83, 0]
    set second to P.parse_page_header(page)
    expect second.ok to be yes
    expect second.magic to be [79, 103, 103, 83]
    expect P.is_ogg_page(page) to be yes
end
