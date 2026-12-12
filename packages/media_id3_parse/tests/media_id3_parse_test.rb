// Tests for the media_id3_parse package. Fixtures are built with explicit
// byte lists so every header, frame size, boundary, and encoding byte is
// visible and reproducible.

test "read_syncsafe reads 28-bit values and respects offsets"
    import media_id3_parse to I
    expect I.read_syncsafe([0, 0, 0, 0]) to be 0
    expect I.read_syncsafe([0, 0, 0, 127]) to be 127
    expect I.read_syncsafe([0, 0, 1, 0]) to be 128
    expect I.read_syncsafe([0, 0, 1, 127]) to be 255
    expect I.read_syncsafe([0, 0, 2, 0]) to be 256
    expect I.read_syncsafe([0, 1, 0, 0]) to be 16384
    expect I.read_syncsafe([1, 0, 0, 0]) to be 2097152
    expect I.read_syncsafe([127, 127, 127, 127]) to be 268435455
    expect I.read_syncsafe([9, 9, 0, 0, 1, 0], 2) to be 128
    expect I.read_syncsafe("ABCD") to be 137404868
end
test "read_syncsafe rejects malformed, truncated and invalid input"
    import media_id3_parse to I
    set caught to no
    try
        I.read_syncsafe([0, 0, 128, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.read_syncsafe([0, 0, 1])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.read_syncsafe([0, 0, 1, 0], -1)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.read_syncsafe([0, 0, 1, 0], 1.5)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.read_syncsafe([0, 0, 1, 256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.read_syncsafe(nothing)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "parse_id3v2_header reads v2.3 and v2.4 headers"
    import media_id3_parse to I
    set v24 to [73, 68, 51, 4, 0, 0, 0, 0, 1, 0]
    set header4 to I.parse_id3v2_header(v24)
    expect header4.magic to be "ID3"
    expect header4.major_version to be 4
    expect header4.version to be 4
    expect header4.revision to be 0
    expect header4.flags to be 0
    expect header4.unsynchronisation to be no
    expect header4.unsync to be no
    expect header4.extended_header to be no
    expect header4.experimental to be no
    expect header4.footer to be no
    expect header4.tag_size to be 128
    expect header4.tag_size_bytes to be 128
    expect header4.header_size to be 10
    expect header4.tag_end to be 138
    expect header4.boundary to be 138
    expect header4.frame_end to be 138
    expect header4.truncated to be yes
    set v23 to [73, 68, 51, 3, 0, 224, 0, 0, 0, 32]
    set header3 to I.parse_id3v2_header(v23)
    expect header3.major_version to be 3
    expect header3.flags to be 224
    expect header3.unsynchronisation to be yes
    expect header3.extended_header to be yes
    expect header3.experimental to be yes
    expect header3.footer to be no
    expect header3.tag_size to be 32
    expect header3.tag_end to be 42
    set footer to [73, 68, 51, 4, 0, 16, 0, 0, 0, 20]
    set footer_header to I.parse_id3v2_header(footer)
    expect footer_header.footer to be yes
    expect footer_header.tag_end to be 30
    expect footer_header.frame_end to be 30
    expect footer_header.footer_offset to be 30
end
test "parse_id3v2_header rejects bad magic, versions and sizes"
    import media_id3_parse to I
    set caught to no
    try
        I.parse_id3v2_header([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_id3v2_header([73, 68, 50, 4, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_id3v2_header([73, 68, 51, 2, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_id3v2_header([73, 68, 51, 5, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_id3v2_header([73, 68, 51, 4, 0, 0, 0, 0, 128, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_id3v2_header([73, 68, 51, 4, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set empty_footer to I.parse_id3v2_header([73, 68, 51, 4, 0, 16, 0, 0, 0, 0])
    expect empty_footer.footer to be yes
    expect empty_footer.footer_offset to be 10
end
test "parse_frame_header reads v2.4 syncsafe sizes larger than 127"
    import media_id3_parse to I
    set payload to []
    set index to 0
    while index < 128
        set payload to push(payload, index % 256)
        set index to index + 1
    end
    set data to [84, 73, 84, 50, 0, 0, 1, 0, 0, 0]
    for each item in payload
        set data to push(data, item)
    end
    set frame to I.parse_frame_header(data, 0, 4, length(data))
    expect frame.id to be "TIT2"
    expect frame.frame_id to be "TIT2"
    expect frame.size to be 128
    expect frame.frame_size to be 128
    expect frame.syncsafe to be yes
    expect frame.size_bytes to be [0, 0, 1, 0]
    expect frame.header_size to be 10
    expect frame.data_offset to be 10
    expect frame.frame_end to be 138
    expect frame.next to be 138
    expect frame.padding to be no
    expect frame.compression to be no
    expect frame.encryption to be no
    expect frame.payload to be nothing
end
test "parse_frame_header reads v2.3 32-bit sizes and flags"
    import media_id3_parse to I
    set payload to []
    set index to 0
    while index < 200
        set payload to push(payload, 65)
        set index to index + 1
    end
    set data to [84, 73, 84, 50, 0, 0, 0, 200, 64, 128]
    for each item in payload
        set data to push(data, item)
    end
    set frame to I.parse_frame_header(data, 0, 3, length(data))
    expect frame.size to be 200
    expect frame.syncsafe to be no
    expect frame.size_bytes to be [0, 0, 0, 200]
    expect frame.status_flags to be 64
    expect frame.format_flags to be 128
    expect frame.tag_alter_preservation to be no
    expect frame.file_alter_preservation to be yes
    expect frame.compression to be yes
    expect frame.frame_end to be 210
end
test "parse_frame_header detects padding and rejects malformed frames"
    import media_id3_parse to I
    set padding to I.parse_frame_header([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
    expect padding.padding to be yes
    expect padding.id to be ""
    expect padding.size to be 0
    set caught to no
    try
        I.parse_frame_header([84, 33, 84, 50, 0, 0, 0, 1, 0, 0, 65])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_frame_header([84, 73, 84, 50, 0, 0, 128, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_frame_header([84, 73, 84, 50, 0, 0, 0, 100, 0, 0], 0, 4, 20)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_frame_header([84, 73, 84, 50, 0, 0, 0, 100, 0, 0], 0, 4, 1000)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_frame_header([84, 73, 84, 50, 0, 0, 0, 1, 0, 0], 0, 2)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "decode_text_frame reads Latin-1, UTF-8 and UTF-16 BOM text"
    import media_id3_parse to I
    expect I.decode_text_frame([0, 72, 105, 233]) to be "Hié"
    expect I.decode_text_frame([0, 255]) to be "ÿ"
    expect I.decode_text_frame([3, 226, 130, 172]) to be "€"
    expect I.decode_text_frame([1, 255, 254, 72, 0, 105, 0]) to be "Hi"
    expect I.decode_text_frame([1, 254, 255, 0, 72, 0, 105]) to be "Hi"
    expect I.decode_text_frame([2, 0, 72, 0, 105]) to be "Hi"
    expect I.decode_text_frame([2, 254, 255, 0, 72, 0, 105]) to be "Hi"
    expect I.decode_text_frame([1, 255, 254, 61, 216, 0, 222]) to be "😀"
    expect I.decode_text_frame([72, 105], 0) to be "Hi"
    expect I.decode_text_frame(0, [72, 105]) to be "Hi"
end
test "decode_text_frame rejects invalid encodings and bad byte sequences"
    import media_id3_parse to I
    set caught to no
    try
        I.decode_text_frame([4, 65])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.decode_text_frame([255, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.decode_text_frame([1, 0, 72])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.decode_text_frame([3, 192, 128])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.decode_text_frame([3, 237, 160, 128])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.decode_text_frame([3, 128])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.decode_text_frame([1, 255, 254, 61, 216])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.decode_text_frame([1, 255, 254, 0, 216])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.decode_text_frame([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "remove_unsync restores inserted zero bytes"
    import media_id3_parse to I
    expect I.remove_unsync([255, 0, 0]) to be [255, 0]
    expect I.remove_unsync([255, 0, 224]) to be [255, 224]
    expect I.remove_unsync([255, 0, 1]) to be [255, 1]
    expect I.remove_unsync([255, 255, 0, 0]) to be [255, 255, 0]
    expect I.remove_unsync([1, 2, 3]) to be [1, 2, 3]
    expect I.remove_unsync([255]) to be [255]
    expect I.remove_unsync("AB") to be [65, 66]
    expect I.decode_text_frame([0, 65, 255, 0, 224]) to be "Aÿà"
    expect I.decode_text_frame([0, 65, 255, 0, 224], nothing, no) to be "Aÿ"
end
test "parse_id3v2_tag reads a v2.4 tag with a syncsafe frame size over 127"
    import media_id3_parse to I
    to id3_syncsafe(value)
        give back [math.floor(value / 2097152) % 128, math.floor(value / 16384) % 128, math.floor(value / 128) % 128, value % 128]
    end
    to id3_frame(major, frame_id, flags, payload)
        set frame_out to bytes.from_text(frame_id)
        if major is 4 then
            for each size_byte in id3_syncsafe(length(payload))
                set frame_out to push(frame_out, size_byte)
            end
        else
            set frame_out to push(frame_out, math.floor(length(payload) / 16777216) % 256)
            set frame_out to push(frame_out, math.floor(length(payload) / 65536) % 256)
            set frame_out to push(frame_out, math.floor(length(payload) / 256) % 256)
            set frame_out to push(frame_out, length(payload) % 256)
        end
        set frame_out to push(frame_out, math.floor(flags / 256) % 256)
        set frame_out to push(frame_out, flags % 256)
        for each payload_byte in payload
            set frame_out to push(frame_out, payload_byte)
        end
        give back frame_out
    end
    to id3_tag(major, flags, body)
        set tag_out to [73, 68, 51, major, 0, flags]
        for each size_byte in id3_syncsafe(length(body))
            set tag_out to push(tag_out, size_byte)
        end
        for each body_byte in body
            set tag_out to push(tag_out, body_byte)
        end
        give back tag_out
    end
    set payload to [0]
    set index to 0
    while index < 128
        set payload to push(payload, 65)
        set index to index + 1
    end
    set frame_bytes to id3_frame(4, "TIT2", 0, payload)
    set body to []
    for each item in frame_bytes
        set body to push(body, item)
    end
    set index to 0
    while index < 20
        set body to push(body, 0)
        set index to index + 1
    end
    set tag_bytes to id3_tag(4, 0, body)
    set parsed to I.parse_id3v2_tag(tag_bytes)
    expect parsed.major_version to be 4
    expect parsed.frame_count to be 1
    expect parsed.frames[0].id to be "TIT2"
    expect parsed.frames[0].size to be 129
    expect parsed.frames[0].syncsafe to be nothing
    expect length(parsed.frames[0].text) to be 128
    expect text.slice(parsed.frames[0].text, 0, 1) to be "A"
    expect parsed.padding_offset to be 10 + length(frame_bytes)
    expect parsed.padding_size to be 20
end
test "parse_id3v2_tag decodes UTF-16LE and UTF-16BE frames to the same text"
    import media_id3_parse to I
    to id3_syncsafe(value)
        give back [math.floor(value / 2097152) % 128, math.floor(value / 16384) % 128, math.floor(value / 128) % 128, value % 128]
    end
    to id3_frame(major, frame_id, flags, payload)
        set frame_out to bytes.from_text(frame_id)
        for each size_byte in id3_syncsafe(length(payload))
            set frame_out to push(frame_out, size_byte)
        end
        set frame_out to push(frame_out, 0)
        set frame_out to push(frame_out, flags)
        for each payload_byte in payload
            set frame_out to push(frame_out, payload_byte)
        end
        give back frame_out
    end
    set little_payload to [1, 255, 254, 83, 0, 111, 0, 110, 0, 103, 0]
    set big_payload to [1, 254, 255, 0, 83, 0, 111, 0, 110, 0, 103]
    set body to []
    for each item in id3_frame(4, "TIT2", 0, little_payload)
        set body to push(body, item)
    end
    for each item in id3_frame(4, "TPE1", 0, big_payload)
        set body to push(body, item)
    end
    set tag_out to [73, 68, 51, 4, 0, 0]
    for each size_byte in id3_syncsafe(length(body))
        set tag_out to push(tag_out, size_byte)
    end
    for each body_byte in body
        set tag_out to push(tag_out, body_byte)
    end
    set parsed to I.parse_id3v2_tag(tag_out)
    expect parsed.frame_count to be 2
    expect parsed.frames[0].id to be "TIT2"
    expect parsed.frames[0].text to be "Song"
    expect parsed.frames[1].id to be "TPE1"
    expect parsed.frames[1].text to be "Song"
end
test "parse_id3v2_tag restores unsynchronised frame bytes before decoding"
    import media_id3_parse to I
    to id3_syncsafe(value)
        give back [math.floor(value / 2097152) % 128, math.floor(value / 16384) % 128, math.floor(value / 128) % 128, value % 128]
    end
    to id3_frame(major, frame_id, flags, payload)
        set frame_out to bytes.from_text(frame_id)
        for each size_byte in id3_syncsafe(length(payload))
            set frame_out to push(frame_out, size_byte)
        end
        set frame_out to push(frame_out, math.floor(flags / 256) % 256)
        set frame_out to push(frame_out, flags % 256)
        for each payload_byte in payload
            set frame_out to push(frame_out, payload_byte)
        end
        give back frame_out
    end
    to id3_tag(major, flags, body)
        set tag_out to [73, 68, 51, major, 0, flags]
        for each size_byte in id3_syncsafe(length(body))
            set tag_out to push(tag_out, size_byte)
        end
        for each body_byte in body
            set tag_out to push(tag_out, body_byte)
        end
        give back tag_out
    end
    set v24_payload to [0, 65, 255, 0, 224]
    set v24_body to id3_frame(4, "TIT2", 2, v24_payload)
    set v24_tag to id3_tag(4, 0, v24_body)
    set parsed4 to I.parse_id3v2_tag(v24_tag)
    expect parsed4.frame_count to be 1
    expect parsed4.frames[0].unsynchronisation to be yes
    expect parsed4.frames[0].text to be "Aÿà"
    set v23_frame to [84, 73, 84, 50, 0, 0, 0, 4, 0, 0, 0, 65, 255, 0, 224]
    set parsed3 to I.parse_id3v2_tag(id3_tag(3, 128, v23_frame))
    expect parsed3.frame_count to be 1
    expect parsed3.frames[0].size to be 4
    expect parsed3.frames[0].text to be "Aÿà"
end
test "parse_id3v2_tag stops at padding and never reads past the tag boundary"
    import media_id3_parse to I
    to id3_syncsafe(value)
        give back [math.floor(value / 2097152) % 128, math.floor(value / 16384) % 128, math.floor(value / 128) % 128, value % 128]
    end
    to id3_frame(major, frame_id, flags, payload)
        set frame_out to bytes.from_text(frame_id)
        for each size_byte in id3_syncsafe(length(payload))
            set frame_out to push(frame_out, size_byte)
        end
        set frame_out to push(frame_out, 0)
        set frame_out to push(frame_out, flags)
        for each payload_byte in payload
            set frame_out to push(frame_out, payload_byte)
        end
        give back frame_out
    end
    set body to []
    for each item in id3_frame(4, "TIT2", 0, [0, 79, 110, 101])
        set body to push(body, item)
    end
    set frame_length to length(body)
    set index to 0
    while index < 8
        set body to push(body, 0)
        set index to index + 1
    end
    set tag_out to [73, 68, 51, 4, 0, 0]
    for each size_byte in id3_syncsafe(length(body))
        set tag_out to push(tag_out, size_byte)
    end
    for each body_byte in body
        set tag_out to push(tag_out, body_byte)
    end
    for each item in id3_frame(4, "TPE1", 0, [0, 84, 119, 111])
        set tag_out to push(tag_out, item)
    end
    set parsed to I.parse_id3v2_tag(tag_out)
    expect parsed.frame_count to be 1
    expect parsed.frames[0].id to be "TIT2"
    expect parsed.frames[0].text to be "One"
    expect parsed.padding_offset to be 10 + frame_length
    expect parsed.padding_size to be 8
end
test "parse_id3v2_tag surfaces frame overruns as errors"
    import media_id3_parse to I
    to id3_syncsafe(value)
        give back [math.floor(value / 2097152) % 128, math.floor(value / 16384) % 128, math.floor(value / 128) % 128, value % 128]
    end
    set overrun to [73, 68, 51, 4, 0, 0, 0, 0, 0, 10, 84, 73, 84, 50, 0, 0, 0, 100, 0, 0]
    set index to 0
    while index < 100
        set overrun to push(overrun, 0)
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        I.parse_id3v2_tag(overrun)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "frame_overrun") to be yes
    expect text.contains(message, "exceeds tag boundary") to be yes
    set truncated to [73, 68, 51, 4, 0, 0, 0, 1, 0, 0]
    set caught to no
    try
        I.parse_id3v2_tag(truncated)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_id3v2_tag([73, 68, 51, 4, 0, 0, 0, 0, 128, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_id3v2_tag([73, 68, 51, 5, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        I.parse_id3v2_tag([73, 68, 50, 4, 0, 0, 0, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "parse_id3v2_tag skips v2.3 and v2.4 extended headers"
    import media_id3_parse to I
    to id3_syncsafe(value)
        give back [math.floor(value / 2097152) % 128, math.floor(value / 16384) % 128, math.floor(value / 128) % 128, value % 128]
    end
    to id3_frame(major, frame_id, payload)
        set frame_out to bytes.from_text(frame_id)
        if major is 4 then
            for each size_byte in id3_syncsafe(length(payload))
                set frame_out to push(frame_out, size_byte)
            end
        else
            set frame_out to push(frame_out, 0)
            set frame_out to push(frame_out, 0)
            set frame_out to push(frame_out, 0)
            set frame_out to push(frame_out, length(payload))
        end
        set frame_out to push(frame_out, 0)
        set frame_out to push(frame_out, 0)
        for each payload_byte in payload
            set frame_out to push(frame_out, payload_byte)
        end
        give back frame_out
    end
    set v23_body to [0, 0, 0, 6, 1, 2, 3, 4, 5, 6]
    for each item in id3_frame(3, "TIT2", [0, 79, 110, 101])
        set v23_body to push(v23_body, item)
    end
    set v23_tag to [73, 68, 51, 3, 0, 64]
    for each size_byte in id3_syncsafe(length(v23_body))
        set v23_tag to push(v23_tag, size_byte)
    end
    for each body_byte in v23_body
        set v23_tag to push(v23_tag, body_byte)
    end
    set parsed23 to I.parse_id3v2_tag(v23_tag)
    expect parsed23.frame_count to be 1
    expect parsed23.frames[0].text to be "One"
    set v24_body to [0, 0, 0, 10, 1, 0, 0, 0, 0, 0]
    for each item in id3_frame(4, "TIT2", [3, 226, 130, 172])
        set v24_body to push(v24_body, item)
    end
    set v24_tag to [73, 68, 51, 4, 0, 64]
    for each size_byte in id3_syncsafe(length(v24_body))
        set v24_tag to push(v24_tag, size_byte)
    end
    for each body_byte in v24_body
        set v24_tag to push(v24_tag, body_byte)
    end
    set parsed24 to I.parse_id3v2_tag(v24_tag)
    expect parsed24.frame_count to be 1
    expect parsed24.frames[0].text to be "€"
end
test "is_id3v2 and decode_frame_text provide convenience helpers"
    import media_id3_parse to I
    expect I.is_id3v2("ID3") to be yes
    expect I.is_id3v2([73, 68, 51, 4]) to be yes
    expect I.is_id3v2([73, 68, 50]) to be no
    expect I.is_id3v2([]) to be no
    expect I.is_id3v2(nothing) to be no
    set frame to [84, 73, 84, 50, 0, 0, 0, 4, 0, 0, 0, 79, 110, 101]
    expect I.decode_frame_text(frame, 4) to be "One"
end
