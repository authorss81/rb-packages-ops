// Tests for the media_ogg_page package. The primary fixture is a real Ogg
// page with two lacing values (255, 10), a 265 byte body, sequence 7, serial
// 12345, and the Ogg CRC-32 0x266AA267 stored little endian.

test "parse_page_header reads a known Ogg fixture and validates its CRC"
    import media_ogg_page to P
    set page to [79, 103, 103, 83, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 57, 48, 0, 0, 7, 0, 0, 0, 103, 162, 106, 38, 2, 255, 10, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205, 206, 207, 208, 209, 210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226, 227, 228, 229, 230, 231, 232, 233, 234, 235, 236, 237, 238, 239, 240, 241, 242, 243, 244, 245, 246, 247, 248, 249, 250, 251, 252, 253, 254, 255, 0, 1, 2, 3, 4, 5, 6, 7, 8]
    set header to P.parse_page_header(page)
    expect header.ok to be yes
    expect header.valid to be yes
    expect header.capture to be "OggS"
    expect header.version to be 0
    expect header.header_type to be 0
    expect header.continued to be no
    expect header.bos to be no
    expect header.eos to be no
    expect header.granule_position to be 0
    expect header.serial to be 12345
    expect header.sequence to be 7
    expect header.segment_count to be 2
    expect header.segments to be [255, 10]
    expect header.body_length to be 265
    expect length(header.body) to be 265
    expect header.body[0] to be 0
    expect header.body[255] to be 255
    expect header.body[264] to be 8
    expect header.checksum to be 644522599
    expect header.crc to be 644522599
    expect header.computed_crc to be 644522599
    expect header.crc_ok to be yes
    expect header.has_continuation to be yes
    expect header.continuation_count to be 1
    expect header.continued_segments to be [0]
    expect header.ends_packet to be yes
    expect header.header_size to be 29
    expect header.body_offset to be 29
    expect header.next to be 294
    expect header.page_size to be 294
    expect header.total_size to be 294
end
test "compute_crc32 matches the Ogg catalogue check value and a built page"
    import media_ogg_page to P
    set page to [79, 103, 103, 83, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 57, 48, 0, 0, 7, 0, 0, 0, 189, 228, 213, 228, 1, 3, 1, 2, 3]
    expect P.compute_crc32("123456789") to be 2309065087
    expect P.compute_crc32([49, 50, 51, 52, 53, 54, 55, 56, 57]) to be 2309065087
    expect P.compute_crc32(page) to be 3839222973
    expect P.compute_crc32(page, yes) to be 3839222973
    set built to P.build_page({body: [1, 2, 3], segments: [3], serial: 12345, sequence: 7})
    expect P.compute_crc32(built) to be 3839222973
    expect P.compute_crc32(built, no) is P.compute_crc32(built, yes) to be no
end
test "validate_crc accepts the fixture and rejects a flipped body byte"
    import media_ogg_page to P
    set page to [79, 103, 103, 83, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 57, 48, 0, 0, 7, 0, 0, 0, 103, 162, 106, 38, 2, 255, 10, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 81, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 95, 96, 97, 98, 99, 100, 101, 102, 103, 104, 105, 106, 107, 108, 109, 110, 111, 112, 113, 114, 115, 116, 117, 118, 119, 120, 121, 122, 123, 124, 125, 126, 127, 128, 129, 130, 131, 132, 133, 134, 135, 136, 137, 138, 139, 140, 141, 142, 143, 144, 145, 146, 147, 148, 149, 150, 151, 152, 153, 154, 155, 156, 157, 158, 159, 160, 161, 162, 163, 164, 165, 166, 167, 168, 169, 170, 171, 172, 173, 174, 175, 176, 177, 178, 179, 180, 181, 182, 183, 184, 185, 186, 187, 188, 189, 190, 191, 192, 193, 194, 195, 196, 197, 198, 199, 200, 201, 202, 203, 204, 205, 206, 207, 208, 209, 210, 211, 212, 213, 214, 215, 216, 217, 218, 219, 220, 221, 222, 223, 224, 225, 226, 227, 228, 229, 230, 231, 232, 233, 234, 235, 236, 237, 238, 239, 240, 241, 242, 243, 244, 245, 246, 247, 248, 249, 250, 251, 252, 253, 254, 255, 0, 1, 2, 3, 4, 5, 6, 7, 8]
    set flipped to []
    set index to 0
    while index < length(page)
        if index is length(page) - 1 then
            set flipped to push(flipped, 9)
        else
            set flipped to push(flipped, page[index])
        end
        set index to index + 1
    end
    expect P.validate_crc(page) to be yes
    expect P.validate_crc(flipped) to be no
    set header to P.parse_page_header(flipped)
    expect header.ok to be no
    expect header.error_code to be "bad_checksum"
    expect header.crc_ok to be no
    expect header.body_length to be 265
    expect P.validate_crc([79, 103, 103, 83]) to be no
    set caught_nothing to no
    try
        P.validate_crc(nothing)
    catch error of Runtime
        set caught_nothing to yes
    end
    expect caught_nothing to be yes
end
test "parse_page_header can skip the CRC check on request"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3], segments: [3], serial: 12345, sequence: 7})
    set flipped to []
    set index to 0
    while index < length(page)
        if index is length(page) - 1 then
            set flipped to push(flipped, 9)
        else
            set flipped to push(flipped, page[index])
        end
        set index to index + 1
    end
    set header to P.parse_page_header(flipped, no)
    expect header.ok to be yes
    expect header.crc_ok to be no
    expect header.crc_verified to be no
    expect header.body_length to be 3
    expect header.body to be [1, 2, 9]
end
test "parse_page_header returns structured errors for malformed pages"
    import media_ogg_page to P
    set bad_capture to P.parse_page_header([88, 103, 103, 83])
    expect bad_capture.ok to be no
    expect bad_capture.error_code to be "bad_capture"
    set bad_version_page to P.build_page({body: [], version: 1, allow_invalid_version: yes})
    set bad_version to P.parse_page_header(bad_version_page)
    expect bad_version.ok to be no
    expect bad_version.error_code to be "bad_version"
    set valid to P.build_page({body: [1, 2, 3], segments: [3]})
    set prefix to []
    set index to 0
    while index < 27
        set prefix to push(prefix, valid[index])
        set index to index + 1
    end
    set trunc_table to P.parse_page_header(prefix)
    expect trunc_table.ok to be no
    expect trunc_table.error_code to be "truncated_segment_table"
    expect trunc_table.segment_count to be 1
    set trunc_body_prefix to []
    set index to 0
    while index < length(valid) - 1
        set trunc_body_prefix to push(trunc_body_prefix, valid[index])
        set index to index + 1
    end
    set trunc_body to P.parse_page_header(trunc_body_prefix)
    expect trunc_body.ok to be no
    expect trunc_body.error_code to be "truncated_body"
    expect trunc_body.body_length to be 3
    set short to P.parse_page_header([79, 103])
    expect short.ok to be no
    expect short.error_code to be "truncated_header"
    set wrong_type to P.parse_page_header(nothing)
    expect wrong_type.ok to be no
    expect wrong_type.error_code to be "bad_type"
    set bad_verify to P.parse_page_header(valid, "yes")
    expect bad_verify.ok to be no
    expect bad_verify.error_code to be "bad_verify"
    set bad_offset to P.parse_page(valid, -1)
    expect bad_offset.ok to be no
    expect bad_offset.error_code to be "bad_offset"
end
test "lacing_segments tracks 255 continuation values"
    import media_ogg_page to P
    set info to P.lacing_segments([255, 255, 10])
    expect info.count to be 3
    expect info.segment_count to be 3
    expect info.body_length to be 520
    expect info.has_continuation to be yes
    expect info.lacing_has_255 to be yes
    expect info.continued to be no
    expect info.header_continued to be no
    expect info.cont_count to be 2
    expect info.continued_segments to be [0, 1]
    expect info.packet_count to be 1
    expect info.ends_packet to be yes
    expect info.last to be 10
    set open to P.lacing_segments([255])
    expect open.body_length to be 255
    expect open.has_continuation to be yes
    expect open.cont_count to be 1
    expect open.packet_count to be 0
    expect open.ends_packet to be no
    set empty to P.lacing_segments([])
    expect empty.count to be 0
    expect empty.body_length to be 0
    expect empty.has_continuation to be no
    expect empty.ends_packet to be no
    set single to P.lacing_segments([0])
    expect single.count to be 1
    expect single.body_length to be 0
    expect single.packet_count to be 1
    expect single.ends_packet to be yes
    set page to P.build_page({body: [1, 2, 3], segments: [3], sequence: 2})
    set from_page to P.lacing_segments(page)
    expect from_page.from_page to be yes
    expect from_page.segments to be [3]
    expect from_page.body_length to be 3
    expect from_page.ends_packet to be yes
end
test "build_page round-trips the fixture and derives lacing values"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 256
        set body to push(body, index)
        set index to index + 1
    end
    set index to 0
    while index < 9
        set body to push(body, index)
        set index to index + 1
    end
    set page to P.build_page({body: body, segments: [255, 10], granule_position: 0, serial: 12345, sequence: 7})
    set derived to P.build_page({body: body, serial: 12345, sequence: 7})
    expect page to be derived
    expect P.validate_crc(page) to be yes
    set parsed to P.parse_page_header(page)
    expect parsed.body_length to be 265
    expect parsed.segments to be [255, 10]
    expect parsed.has_continuation to be yes
    expect parsed.sequence to be 7
    set small to P.build_page({body: [1, 2, 3], segments: [3], serial: 12345, sequence: 7})
    set small_fixture to [79, 103, 103, 83, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 57, 48, 0, 0, 7, 0, 0, 0, 189, 228, 213, 228, 1, 3, 1, 2, 3]
    expect small to be small_fixture
    set empty to P.build_page({body: []})
    expect empty[26] to be 1
    expect empty[27] to be 0
    expect length(empty) to be 28
    expect P.validate_crc(empty) to be yes
    set padded to P.build_page({body: [0, 0, 0], segments: [3]})
    expect length(padded) to be 31
    expect length(padded) > length(empty) to be yes
    expect padded[0] to be 79
    expect padded[1] to be 103
    expect padded[2] to be 103
    expect padded[3] to be 83
    expect padded[4] to be 0
    expect padded[26] to be 1
    expect padded[27] to be 3
    expect padded[28] to be 0
    expect padded[29] to be 0
    expect padded[30] to be 0
    expect P.validate_crc(padded) to be yes
end
test "build_page preserves continued packet flags and sequence numbers"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3], segments: [3], continued: yes, bos: yes, eos: yes, serial: 12345, sequence: 4294967295, granule_position: 0})
    set header to P.parse_page_header(page)
    expect header.ok to be yes
    expect header.header_type to be 7
    expect header.continued to be yes
    expect header.continued_packet to be yes
    expect header.bos to be yes
    expect header.beginning_of_stream to be yes
    expect header.eos to be yes
    expect header.end_of_stream to be yes
    expect header.sequence to be 4294967295
    expect header.serial to be 12345
    set cont to P.build_page({body: [9], header_type: 1, sequence: 8})
    set cont_header to P.parse_page_header(cont)
    expect cont_header.continued to be yes
    expect cont_header.bos to be no
    expect cont_header.eos to be no
    expect cont_header.sequence to be 8
end
test "build_page rejects inconsistent lacing and invalid fields"
    import media_ogg_page to P
    set caught to no
    try
        P.build_page({body: [1, 2], segments: [1]})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.build_page({body: [1], version: 256})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.build_page({body: [1], header_type: 256})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.build_page(nothing)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.build_page({body: [1], continued: "yes"})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.lacing_segments([256])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.compute_crc32([300])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "byte lists reject decimal values and canonicalize integral numbers into copies"
    import media_ogg_page to P
    set decimal_byte to decimal.from_text("1")
    for each bad in [[decimal_byte], [1, decimal.from_text("2")], [1.5], ["1"], [yes], [-1], [256]]
        set caught to no
        try
            P.compute_crc32(bad)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
        set caught to no
        try
            P.build_page({body: bad, segments: []})
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
    set body to [1.0, 2.0, 3.0]
    set converted to P._mop_try_bytes(body)
    expect converted.ok to be yes
    expect converted.data to be [1, 2, 3]
    append("body", 99)
    expect converted.data to be [1, 2, 3]
    set canonical to P.build_page({body: [1, 2, 3], segments: [3]})
    expect P.build_page({body: [1.0, 2.0, 3.0], segments: [3.0]}) to be canonical
end
test "segment tables and built pages cannot exceed 255 lacing values"
    import media_ogg_page to P
    set too_many to []
    set index to 0
    while index < 256
        set too_many to push(too_many, 0)
        set index to index + 1
    end
    set caught to no
    try
        P.lacing_segments(too_many)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.build_page({body: too_many, segments: too_many})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set large_body to []
    set index to 0
    while index < 65026
        append("large_body", 0)
        set index to index + 1
    end
    set caught to no
    try
        P.build_page({body: large_body})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "parse_page reads a page at a byte offset"
    import media_ogg_page to P
    set first to P.build_page({body: [1, 2, 3], segments: [3], sequence: 0})
    set second to P.build_page({body: [4], segments: [1], sequence: 1})
    set stream to []
    set index to 0
    while index < length(first)
        set stream to push(stream, first[index])
        set index to index + 1
    end
    set index to 0
    while index < length(second)
        set stream to push(stream, second[index])
        set index to index + 1
    end
    set header to P.parse_page(stream, length(first))
    expect header.ok to be yes
    expect header.offset to be length(first)
    expect header.start to be length(first)
    expect header.sequence to be 1
    expect header.body to be [4]
    expect header.next to be length(first) + length(second)
    expect header.remaining_size to be 0
    set first_header to P.parse_page(stream, 0)
    expect first_header.ok to be yes
    expect first_header.offset to be 0
    expect first_header.sequence to be 0
    expect first_header.body to be [1, 2, 3]
    expect first_header.next to be length(first)
    expect first_header.remaining_size to be length(second)
    expect P.validate_crc(stream) to be yes
end
