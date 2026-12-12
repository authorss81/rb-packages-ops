// Tests for the media_flac_frame package.
test "crc8 and crc16 match the FLAC check vectors"
    import media_flac_frame to F
    expect F.crc8([]) to be 0
    expect F.crc16([]) to be 0
    expect F.crc8("123456789") to be 244
    expect F.crc16("123456789") to be 65256
    expect F.crc8([255, 248, 201, 24, 0]) to be 194
    expect F.crc8([255, 248, 201, 24, 0, 194], 0, 5) to be 194
    expect F.crc16([255, 248, 201, 24, 0, 194, 1, 2, 3, 4], 0, 10) to be 10781
end
test "decode_utf8_number decodes every FLAC width through 36 bits"
    import media_flac_frame to F
    expect F.decode_utf8_number([0]) to be 0
    expect F.decode_utf8_number([127]) to be 127
    expect F.decode_utf8_number([194, 128]) to be 128
    expect F.decode_utf8_number([223, 191]) to be 2047
    expect F.decode_utf8_number([224, 160, 128]) to be 2048
    expect F.decode_utf8_number([239, 191, 191]) to be 65535
    expect F.decode_utf8_number([240, 144, 128, 128]) to be 65536
    expect F.decode_utf8_number([247, 191, 191, 191]) to be 2097151
    expect F.decode_utf8_number([248, 136, 128, 128, 128]) to be 2097152
    expect F.decode_utf8_number([251, 191, 191, 191, 191]) to be 67108863
    expect F.decode_utf8_number([252, 132, 128, 128, 128, 128]) to be 67108864
    expect F.decode_utf8_number([253, 191, 191, 191, 191, 191]) to be 2147483647
    expect F.decode_utf8_number([254, 130, 128, 128, 128, 128, 128]) to be 2147483648
    expect F.decode_utf8_number([254, 191, 191, 191, 191, 191, 191]) to be 68719476735
end
test "decode_utf8_number_at reports value, next offset, and encoded size"
    import media_flac_frame to F
    set raw to [254, 191, 191, 191, 191, 191, 191]
    set decoded to F.decode_utf8_number_at(raw)
    expect decoded.ok to be yes
    expect decoded.value to be 68719476735
    expect decoded.next to be 7
    expect decoded.size to be 7
    expect decoded.start to be 0
    expect decoded.end_offset to be 7
    set shifted to F.decode_utf8_number_at([9, 9, 194, 128, 7], 2)
    expect shifted.value to be 128
    expect shifted.next to be 4
    expect shifted.size to be 2
    expect F.decode_utf8_number([9, 9, 194, 128, 7], 2) to be 128
end
test "decode_utf8_number rejects invalid, overlong, and truncated encodings"
    import media_flac_frame to F
    set bad_values to [
        [],
        [128],
        [191],
        [255],
        [194],
        [194, 65],
        [224, 128, 128],
        [224, 160],
        [248, 128, 128, 128, 128],
        [252, 128, 128, 128, 128, 128],
        [254, 128, 128, 128, 128, 128, 128],
        [254, 191, 191, 191, 191, 191]
    ]
    for each bad in bad_values
        set rejected to no
        try
            F.decode_utf8_number(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "frame_sample_count handles every block-size code and edge value"
    import media_flac_frame to F
    expect F.frame_sample_count(1) to be 192
    expect F.frame_sample_count(2) to be 576
    expect F.frame_sample_count(3) to be 1152
    expect F.frame_sample_count(4) to be 2304
    expect F.frame_sample_count(5) to be 4608
    expect F.frame_sample_count(8) to be 256
    expect F.frame_sample_count(9) to be 512
    expect F.frame_sample_count(10) to be 1024
    expect F.frame_sample_count(11) to be 2048
    expect F.frame_sample_count(12) to be 4096
    expect F.frame_sample_count(13) to be 8192
    expect F.frame_sample_count(14) to be 16384
    expect F.frame_sample_count(15) to be 32768
    expect F.frame_sample_count(6, 0) to be 1
    expect F.frame_sample_count(6, 255) to be 256
    expect F.frame_sample_count(7, 0) to be 1
    expect F.frame_sample_count(7, 65535) to be 65536
    expect F.frame_sample_count({code: 6, extra: 99}) to be 100
    expect F.frame_sample_count({block_size_code: 7, block_size_minus_one: 4095}) to be 4096
end
test "frame_sample_count rejects reserved codes and out-of-range extras"
    import media_flac_frame to F
    set calls to [
        [0],
        [16],
        [-1],
        [1.5],
        ["1"],
        [6],
        [6, 256],
        [6, -1],
        [7],
        [7, 65536],
        [7, 1.5]
    ]
    for each call in calls
        set rejected to no
        try
            if length(call) is 1 then
                F.frame_sample_count(call[0])
            else
                F.frame_sample_count(call[0], call[1])
            end
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "parse_frame_header reads a fixed-block 44.1 kHz stereo 16-bit header"
    import media_flac_frame to F
    set header to F.parse_frame_header([255, 248, 201, 24, 0, 194])
    expect header.ok to be yes
    expect header.valid to be yes
    expect header.sync_code to be 16382
    expect header.blocking_strategy to be 0
    expect header.blocking_strategy_name to be "fixed"
    expect header.variable_blocking to be no
    expect header.fixed_blocking to be yes
    expect header.block_size_code to be 12
    expect header.block_size to be 4096
    expect header.sample_count to be 4096
    expect header.frame_sample_count to be 4096
    expect header.sample_rate_code to be 9
    expect header.sample_rate to be 44100
    expect header.sample_rate_hz to be 44100
    expect header.channel_assignment to be 1
    expect header.channels to be 2
    expect header.channel_count to be 2
    expect header.channel_mode to be "stereo"
    expect header.sample_size_code to be 4
    expect header.bits_per_sample to be 16
    expect header.bit_depth to be 16
    expect header.frame_number to be 0
    expect header.number to be 0
    expect header.number_type to be "frame"
    expect header.number_size to be 1
    expect header.crc8 to be 194
    expect header.stored_crc8 to be 194
    expect header.computed_crc8 to be 194
    expect header.crc8_ok to be yes
    expect header.header_size to be 6
    expect header.header_end to be 6
    expect header.next to be 6
    expect length(header.header) to be 6
end
test "parse_frame_header reports mono, stereo decorrelation, channels, and bit depths"
    import media_flac_frame to F
    set mono to F.parse_frame_header([255, 248, 201, 8, 0, 149])
    expect mono.channels to be 1
    expect mono.channel_mode to be "mono"
    expect mono.bits_per_sample to be 16
    set left_side to F.parse_frame_header([255, 248, 202, 140, 0, 202])
    expect left_side.channels to be 2
    expect left_side.channel_mode to be "left_side"
    expect left_side.left_side to be yes
    expect left_side.bits_per_sample to be 24
    expect left_side.sample_rate to be 48000
    set right_side to F.parse_frame_header([255, 248, 131, 158, 0, 11])
    expect right_side.channel_mode to be "right_side"
    expect right_side.right_side to be yes
    expect right_side.bits_per_sample to be 32
    expect right_side.sample_rate to be 192000
    set mid_side to F.parse_frame_header([255, 248, 150, 164, 0, 18])
    expect mid_side.channel_mode to be "mid_side"
    expect mid_side.mid_side to be yes
    expect mid_side.bits_per_sample to be 12
    expect mid_side.sample_rate to be 22050
    set five to F.parse_frame_header([255, 248, 171, 74, 0, 247])
    expect five.channels to be 5
    expect five.channel_mode to be "independent"
    expect five.bits_per_sample to be 20
    expect five.sample_rate to be 96000
    set eight to F.parse_frame_header([255, 248, 201, 18, 0, 64])
    expect eight.channels to be 2
    expect eight.bits_per_sample to be 8
end
test "parse_frame_header reads optional block-size and sample-rate fields"
    import media_flac_frame to F
    set short_block to F.parse_frame_header([255, 248, 108, 8, 1, 0, 44, 17])
    expect short_block.block_size_code to be 6
    expect short_block.block_size to be 1
    expect short_block.sample_rate_code to be 12
    expect short_block.sample_rate to be 44000
    expect short_block.channels to be 1
    set long_block to F.parse_frame_header([255, 248, 125, 8, 0, 15, 255, 187, 128, 61])
    expect long_block.block_size_code to be 7
    expect long_block.block_size to be 4096
    expect long_block.sample_rate_code to be 13
    expect long_block.sample_rate to be 48000
    set tens_rate to F.parse_frame_header([255, 248, 30, 24, 0, 18, 192, 176])
    expect tens_rate.block_size_code to be 1
    expect tens_rate.block_size to be 192
    expect tens_rate.sample_rate_code to be 14
    expect tens_rate.sample_rate to be 48000
end
test "parse_frame_header defers zero sample-rate and sample-size codes to STREAMINFO"
    import media_flac_frame to F
    set header to F.parse_frame_header([255, 248, 16, 0, 0, 40])
    expect header.sample_rate_code to be 0
    expect header.sample_rate to be nothing
    expect header.sample_rate_from_streaminfo to be yes
    expect header.sample_size_code to be 0
    expect header.bits_per_sample to be nothing
    expect header.sample_size_from_streaminfo to be yes
    expect header.channels to be 1
    expect header.block_size to be 192
    expect header.crc8_ok to be yes
end
test "parse_frame_header reads a 36-bit variable-blocking sample number"
    import media_flac_frame to F
    set data to [255, 249, 25, 24, 254, 191, 191, 191, 191, 191, 191, 231]
    set header to F.parse_frame_header(data)
    expect header.blocking_strategy to be 1
    expect header.blocking_strategy_name to be "variable"
    expect header.variable_blocking to be yes
    expect header.fixed_blocking to be no
    expect header.sample_number to be 68719476735
    expect header.frame_number to be nothing
    expect header.number to be 68719476735
    expect header.number_type to be "sample"
    expect header.number_size to be 7
    expect header.number_start to be 4
    expect header.number_end to be 11
    expect header.header_size to be 12
    expect header.crc8_ok to be yes
    set mid to F.parse_frame_header([255, 249, 25, 24, 227, 128, 185, 96])
    expect mid.sample_number to be 12345
    expect mid.number_type to be "sample"
    expect mid.crc8_ok to be yes
end
test "parse_frame_header handles a non-zero start offset"
    import media_flac_frame to F
    set data to [170, 187, 255, 248, 201, 24, 0, 194, 99]
    set header to F.parse_frame_header(data, 2)
    expect header.offset to be 2
    expect header.start to be 2
    expect header.header_end to be 8
    expect header.header_size to be 6
    expect header.sample_rate to be 44100
    expect header.crc8_ok to be yes
end
test "parse_frame_header rejects bad sync and reserved code values"
    import media_flac_frame to F
    set bad_headers to [
        [255, 240, 201, 24, 0, 0],
        [255, 250, 201, 24, 0, 0],
        [255, 251, 201, 24, 0, 0],
        [254, 248, 201, 24, 0, 0],
        [255, 248, 9, 24, 0, 0],
        [255, 248, 201, 25, 0, 0],
        [255, 248, 201, 22, 0, 0],
        [255, 248, 201, 184, 0, 0],
        [255, 248, 207, 24, 0, 0]
    ]
    for each bad in bad_headers
        set rejected to no
        try
            F.parse_frame_header(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set reserved_block to F.try_parse_frame_header([255, 248, 9, 24, 0, 0])
    expect reserved_block.ok to be no
    expect reserved_block.error_code to be "reserved_block_size"
    set reserved_rate to F.try_parse_frame_header([255, 248, 207, 24, 0, 0])
    expect reserved_rate.error_code to be "reserved_sample_rate"
    set reserved_channel to F.try_parse_frame_header([255, 248, 201, 184, 0, 0])
    expect reserved_channel.error_code to be "reserved_channel"
    set reserved_size to F.try_parse_frame_header([255, 248, 201, 22, 0, 0])
    expect reserved_size.error_code to be "reserved_sample_size"
end
test "parse_frame_header rejects truncation and invalid UTF-8 numbers"
    import media_flac_frame to F
    set truncated to [
        [],
        [255],
        [255, 248],
        [255, 248, 201],
        [255, 248, 201, 24],
        [255, 248, 201, 24, 0],
        [255, 248, 108, 8, 0, 0],
        [255, 248, 125, 8, 0, 0, 0],
        [255, 248, 201, 24, 194],
        [255, 248, 201, 24, 192, 128, 137]
    ]
    for each bad in truncated
        set rejected to no
        try
            F.parse_frame_header(bad)
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    set bad_number to F.try_parse_frame_header([255, 248, 201, 24, 128, 1])
    expect bad_number.ok to be no
    expect bad_number.error_code to be "invalid_utf8"
    set overlong to F.try_parse_frame_header([255, 248, 201, 24, 192, 128, 1])
    expect overlong.error_code to be "overlong_utf8"
end
test "parse_frame_header fails CRC-8 on a corrupted header byte"
    import media_flac_frame to F
    set corrupted to [255, 248, 201, 24, 1, 194]
    set rejected to no
    try
        F.parse_frame_header(corrupted)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set unchecked to F.parse_frame_header(corrupted, no)
    expect unchecked.ok to be yes
    expect unchecked.crc8_ok to be no
    expect unchecked.crc8_verified to be no
    set structured to F.try_parse_frame_header(corrupted)
    expect structured.ok to be no
    expect structured.error_code to be "bad_crc8"
end
test "verify_frame_crc16 checks a complete frame and rejects body corruption"
    import media_flac_frame to F
    set frame to [255, 248, 201, 24, 0, 194, 1, 2, 3, 4, 42, 29]
    set verified to F.verify_frame_crc16(frame)
    expect verified.ok to be yes
    expect verified.crc16_ok to be yes
    expect verified.stored_crc16 to be 10781
    expect verified.computed_crc16 to be 10781
    expect verified.frame_size to be 12
    expect verified.frame_end to be 12
    expect F.compute_frame_crc16(frame) to be 10781
    expect F.validate_frame_crc16(frame) to be yes
    set explicit to F.parse_frame_header(frame, {verify_crc16: yes})
    expect explicit.crc16_ok to be yes
    expect explicit.frame_size to be 12
    set bad_body to [255, 248, 201, 24, 0, 194, 1, 2, 3, 5, 42, 29]
    set bad_result to F.verify_frame_crc16(bad_body)
    expect bad_result.ok to be no
    expect bad_result.crc16_ok to be no
    expect bad_result.error_code to be "bad_crc16"
    expect F.validate_frame_crc16(bad_body) to be no
    set bad_header to [255, 248, 201, 24, 1, 194, 1, 2, 3, 4, 42, 29]
    expect F.verify_frame_crc16(bad_header).ok to be no
    expect F.validate_frame_crc16(bad_header) to be no
end
test "parse_frame_header verifies CRC-16 when a frame size is supplied"
    import media_flac_frame to F
    set frame to [255, 248, 201, 24, 0, 194, 1, 2, 3, 4, 42, 29]
    set header to F.parse_frame_header(frame, {frame_size: 12})
    expect header.ok to be yes
    expect header.crc8_ok to be yes
    expect header.crc16_ok to be yes
    expect header.frame_size to be 12
    expect header.frame_end to be 12
    expect header.stored_crc16 to be 10781
    expect header.computed_crc16 to be 10781
    set rejected to no
    try
        F.parse_frame_header([255, 248, 201, 24, 0, 194, 1, 2, 3, 5, 42, 29], {frame_size: 12})
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set truncated to no
    try
        F.parse_frame_header(frame, {frame_size: 14})
    catch error
        set truncated to yes
    end
    expect truncated to be yes
end
test "parse_frame_header and verify_frame_crc16 reject malformed input types"
    import media_flac_frame to F
    set rejected to no
    try
        F.parse_frame_header(nothing)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        F.parse_frame_header(42)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        F.parse_frame_header([255, 248, 201, 24, 0, 194, 256])
    catch error
        set rejected to yes
    end
    expect rejected to be yes
    set bad_type to F.try_parse_frame_header(42)
    expect bad_type.ok to be no
    expect bad_type.error_code to be "bad_type"
    set bad_crc_type to F.verify_frame_crc16(42)
    expect bad_crc_type.ok to be no
    expect bad_crc_type.error_code to be "bad_type"
    set short_crc to F.verify_frame_crc16([1])
    expect short_crc.ok to be no
    expect short_crc.error_code to be "bad_frame_size"
    set long_crc to F.verify_frame_crc16([1, 2, 3], 9)
    expect long_crc.ok to be no
    expect long_crc.error_code to be "truncated_frame"
end
test "try_parse_frame_header returns structured errors for malformed options"
    import media_flac_frame to F
    set frame to [255, 248, 201, 24, 0, 194, 1, 2, 3, 4, 42, 29]
    set bad_calls to [
        [{offset: "x"}, "bad_offset"],
        [{offset: -1}, "bad_offset"],
        [{offset: 1.5}, "bad_offset"],
        [{offset: yes}, "bad_offset"],
        [{frame_size: -1}, "bad_frame_size"],
        [{frame_size: 0}, "bad_frame_size"],
        [{frame_size: 1}, "bad_frame_size"],
        [{frame_size: 1.5}, "bad_frame_size"],
        [{frame_size: "12"}, "bad_frame_size"],
        [{frame_size: nothing}, "bad_frame_size"],
        [{verify_crc8: "yes"}, "bad_options"],
        [{verify_crc: 1}, "bad_options"],
        [{verify: 0}, "bad_options"],
        [{verify_crc16: "yes"}, "bad_options"],
        [{verify_frame_crc16: 1}, "bad_options"],
        [{verify_frame: 0}, "bad_options"]
    ]
    for each call in bad_calls
        set result to F.try_parse_frame_header(frame, call[0])
        expect result.ok to be no
        expect result.valid to be no
        expect result.error_code to be call[1]
    end
    set bad_second_offset to F.try_parse_frame_header(frame, 2.5)
    expect bad_second_offset.ok to be no
    expect bad_second_offset.error_code to be "bad_offset"
    set negative_second_offset to F.try_parse_frame_header(frame, -2)
    expect negative_second_offset.ok to be no
    expect negative_second_offset.error_code to be "bad_offset"
    set bad_second_options to F.try_parse_frame_header(frame, {offset: 0}, "bad")
    expect bad_second_options.ok to be no
    expect bad_second_options.error_code to be "bad_options"
    set thrown to no
    try
        F.parse_frame_header(frame, {offset: "x"})
    catch error
        set thrown to yes
    end
    expect thrown to be yes
end
test "frame_size must leave room for the parsed header and its CRC-16"
    import media_flac_frame to F
    set frame to [255, 248, 201, 24, 0, 194, 1, 2, 3, 4, 42, 29]
    set two_byte to F.try_parse_frame_header(frame, {frame_size: 2})
    expect two_byte.ok to be no
    expect two_byte.error_code to be "bad_frame_size"
    set header_only to F.try_parse_frame_header(frame, {frame_size: 6})
    expect header_only.ok to be no
    expect header_only.error_code to be "bad_frame_size"
    set one_short to F.try_parse_frame_header(frame, {frame_size: 7})
    expect one_short.ok to be no
    expect one_short.error_code to be "bad_frame_size"
    set header to [255, 248, 201, 24, 0, 194]
    set header_crc to F.crc16(header)
    set minimal to []
    for each byte in header
        set minimal to push(minimal, byte)
    end
    set minimal to push(minimal, math.floor(header_crc / 256) % 256)
    set minimal to push(minimal, header_crc % 256)
    set accepted to F.try_parse_frame_header(minimal, {frame_size: 8})
    expect accepted.ok to be yes
    expect accepted.crc16_ok to be yes
    expect accepted.frame_size to be 8
    expect accepted.frame_end to be 8
    expect accepted.stored_crc16 to be header_crc
    expect accepted.computed_crc16 to be header_crc
    set thrown to no
    try
        F.parse_frame_header(frame, {frame_size: 2})
    catch error
        set thrown to yes
    end
    expect thrown to be yes
end
test "decode_utf8_number_at reports malformed offsets and input as structured errors"
    import media_flac_frame to F
    set bad_offset to F.decode_utf8_number_at([0], -1)
    expect bad_offset.ok to be no
    expect bad_offset.error_code to be "bad_offset"
    set float_offset to F.decode_utf8_number_at([0], 1.5)
    expect float_offset.error_code to be "bad_offset"
    set text_offset to F.decode_utf8_number_at([0], "x")
    expect text_offset.error_code to be "bad_offset"
    set bad_type to F.decode_utf8_number_at(42)
    expect bad_type.ok to be no
    expect bad_type.error_code to be "bad_type"
    set past_end to F.decode_utf8_number_at([194, 128], 2)
    expect past_end.ok to be no
    expect past_end.error_code to be "truncated_number"
    set negative_offset to F.decode_utf8_number_at([194, 128], -1)
    expect negative_offset.error_code to be "bad_offset"
    set thrown to no
    try
        F.decode_utf8_number([0], -1)
    catch error
        set thrown to yes
    end
    expect thrown to be yes
end
test "crc8 and crc16 reject bad slices and accept zero-length edges"
    import media_flac_frame to F
    set bad_calls to [
        [[1, 2, 3], -1, nothing],
        [[1, 2, 3], 1.5, nothing],
        [[1, 2, 3], "x", nothing],
        [[1, 2, 3], 4, nothing],
        [[1, 2, 3], 0, -1],
        [[1, 2, 3], 0, 1.5],
        [[1, 2, 3], 0, "1"],
        [[1, 2, 3], 3, 1],
        [[1, 2, 3], 2, 2]
    ]
    for each call in bad_calls
        set rejected to no
        try
            F.crc8(call[0], call[1], call[2])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
        set rejected to no
        try
            F.crc16(call[0], call[1], call[2])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect F.crc8([1, 2, 3], 3, 0) to be 0
    expect F.crc16([1, 2, 3], 3, 0) to be 0
    expect F.crc8([1, 2, 3], 1, 0) to be 0
    expect F.crc16([1, 2, 3], 1, 0) to be 0
    expect F.crc8([1, 2, 3], 3) to be 0
    expect F.crc16([1, 2, 3], 3) to be 0
    expect F.crc8("é") to be F.crc8([195, 169])
    expect F.crc16("é") to be F.crc16([195, 169])
    set unicode_tail to F.crc8("é", 1, 1)
    expect unicode_tail to be F.crc8([169])
    set rejected to no
    try
        F.crc8("é", 1, 2)
    catch error
        set rejected to yes
    end
    expect rejected to be yes
end
test "verify_frame_crc16 and compute_frame_crc16 validate offsets and frame sizes"
    import media_flac_frame to F
    set frame to [255, 248, 201, 24, 0, 194, 1, 2, 3, 4, 42, 29]
    set verify_calls to [
        [-1, nothing, "bad_offset"],
        [1.5, nothing, "bad_offset"],
        ["x", nothing, "bad_offset"],
        [13, nothing, "bad_offset"],
        [0, -1, "bad_frame_size"],
        [0, 1.5, "bad_frame_size"],
        [0, "12", "bad_frame_size"],
        [0, 1, "bad_frame_size"],
        [0, 20, "truncated_frame"]
    ]
    for each call in verify_calls
        set result to F.verify_frame_crc16(frame, call[1], call[0])
        expect result.ok to be no
        expect result.error_code to be call[2]
        expect F.validate_frame_crc16(frame, call[1], call[0]) to be no
    end
    set compute_calls to [
        [-1, nothing],
        [1.5, nothing],
        ["x", nothing],
        [13, nothing],
        [0, -1],
        [0, 1.5],
        [0, "12"],
        [0, 1],
        [0, 20]
    ]
    for each call in compute_calls
        set rejected to no
        try
            F.compute_frame_crc16(frame, call[1], call[0])
        catch error
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect F.compute_frame_crc16(frame, 12, 0) to be 10781
    expect F.compute_frame_crc16(frame, nothing, 0) to be 10781
end
