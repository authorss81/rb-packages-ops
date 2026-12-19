// media_id3_parse - pure Redblue ID3v2.3 / ID3v2.4 tag parser.
//
// The parser validates the 10-byte ID3 header, reads 28-bit syncsafe tag and
// v2.4 frame sizes, reads v2.3 32-bit frame sizes, bounds every frame against
// the declared tag boundary, stops at zero padding, and decodes Latin-1,
// UTF-16 with a BOM, UTF-16BE, and UTF-8 text frames. Unsynchronisation bytes
// are removed before text decoding. All input is treated as bytes and no host
// FFI, native shim, or external process is used.

module media_id3_parse
    constant ID3_MAGIC to [73, 68, 51]
    constant ID3_HEADER_SIZE to 10
    constant ID3_FRAME_HEADER_SIZE to 10
    constant ID3_ENCODING_LATIN1 to 0
    constant ID3_ENCODING_UTF16 to 1
    constant ID3_ENCODING_UTF16BE to 2
    constant ID3_ENCODING_UTF8 to 3

    to _id3_fail(code, message)
        assert(no, "media_id3_parse: [" + code + "] " + message)
        give back nothing
    end

    to _id3_is_whole(value)
        if not is_number(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        give back yes
    end

    to _id3_is_byte(value)
        if not _id3_is_whole(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    to _id3_bytes(value, label)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _id3_fail("invalid_input", label + " must be text or a list of byte values")
        end
        set id3_b_out to []
        set id3_b_index to 0
        while id3_b_index < length(value)
            set id3_b_item to value[id3_b_index]
            if not _id3_is_byte(id3_b_item) then
                _id3_fail("invalid_input", "byte at index " + to_text(id3_b_index) + " must be a whole number from 0 to 255")
            end
            set id3_b_out to push(id3_b_out, id3_b_item)
            set id3_b_index to id3_b_index + 1
        end
        give back id3_b_out
    end

    to _id3_byte(data, index, label)
        if index < 0 or index >= length(data) then
            _id3_fail("truncated_input", label + " is truncated at byte " + to_text(index))
        end
        give back data[index]
    end

    to _id3_slice(data, start, count)
        set id3_s_out to []
        if count <= 0 then
            give back id3_s_out
        end
        set id3_s_index to start
        set id3_s_stop to start + count
        while id3_s_index < id3_s_stop
            set id3_s_out to push(id3_s_out, _id3_byte(data, id3_s_index, "input"))
            set id3_s_index to id3_s_index + 1
        end
        give back id3_s_out
    end

    to _id3_u32be(data, offset, label)
        give back _id3_byte(data, offset, label) * 16777216 + _id3_byte(data, offset + 1, label) * 65536 + _id3_byte(data, offset + 2, label) * 256 + _id3_byte(data, offset + 3, label)
    end

    to _id3_bit(value, position)
        give back math.floor(value / math.pow(2, position)) % 2
    end

    to _id3_syncsafe_at(data, offset, label)
        if offset < 0 or offset + 4 > length(data) then
            _id3_fail("truncated_syncsafe", label + " is truncated at byte " + to_text(offset))
        end
        set id3_ss_b0 to data[offset]
        set id3_ss_b1 to data[offset + 1]
        set id3_ss_b2 to data[offset + 2]
        set id3_ss_b3 to data[offset + 3]
        if id3_ss_b0 >= 128 or id3_ss_b1 >= 128 or id3_ss_b2 >= 128 or id3_ss_b3 >= 128 then
            _id3_fail("malformed_syncsafe", label + " at byte " + to_text(offset) + " contains a byte with the high bit set")
        end
        give back id3_ss_b0 * 2097152 + id3_ss_b1 * 16384 + id3_ss_b2 * 128 + id3_ss_b3
    end

    to read_syncsafe(value, offset)
        set id3_rs_data to _id3_bytes(value, "syncsafe value")
        set id3_rs_offset to 0
        if offset is not nothing then
            if not _id3_is_whole(offset) then
                _id3_fail("invalid_offset", "syncsafe offset must be a whole number")
            end
            if offset < 0 then
                _id3_fail("invalid_offset", "syncsafe offset must not be negative")
            end
            set id3_rs_offset to offset
        end
        give back _id3_syncsafe_at(id3_rs_data, id3_rs_offset, "syncsafe value")
    end

    to _id3_valid_frame_id(data, offset)
        set id3_vf_index to 0
        while id3_vf_index < 4
            set id3_vf_byte to data[offset + id3_vf_index]
            if id3_vf_byte >= 65 and id3_vf_byte <= 90 then
                set id3_vf_index to id3_vf_index + 1
            else if id3_vf_byte >= 48 and id3_vf_byte <= 57 then
                set id3_vf_index to id3_vf_index + 1
            else
                give back no
            end
        end
        give back yes
    end

    to _id3_frame_flags(major, status, format)
        set id3_ff_record to {status: status, format: format, status_flags: status, format_flags: format}
        if major is 4 then
            set id3_ff_record to {status: status, format: format, status_flags: status, format_flags: format, tag_alter_preservation: _id3_bit(status, 6) is 1, file_alter_preservation: _id3_bit(status, 5) is 1, read_only: _id3_bit(status, 4) is 1, grouping_identity: _id3_bit(format, 6) is 1, compression: _id3_bit(format, 3) is 1, encryption: _id3_bit(format, 2) is 1, unsynchronisation: _id3_bit(format, 1) is 1, data_length_indicator: _id3_bit(format, 0) is 1}
            give back id3_ff_record
        end
        set id3_ff_record to {status: status, format: format, status_flags: status, format_flags: format, tag_alter_preservation: _id3_bit(status, 7) is 1, file_alter_preservation: _id3_bit(status, 6) is 1, read_only: _id3_bit(status, 5) is 1, compression: _id3_bit(format, 7) is 1, encryption: _id3_bit(format, 6) is 1, grouping_identity: _id3_bit(format, 5) is 1, unsynchronisation: no, data_length_indicator: no}
        give back id3_ff_record
    end

    to parse_id3v2_header(value)
        set id3_h_data to _id3_bytes(value, "ID3 data")
        if length(id3_h_data) < ID3_HEADER_SIZE then
            _id3_fail("truncated_header", "ID3v2 header requires ten bytes")
        end
        if id3_h_data[0] is not 73 or id3_h_data[1] is not 68 or id3_h_data[2] is not 51 then
            _id3_fail("bad_magic", "invalid ID3v2 magic; expected 'ID3'")
        end
        set id3_h_major to id3_h_data[3]
        set id3_h_revision to id3_h_data[4]
        set id3_h_flags to id3_h_data[5]
        if id3_h_major is not 3 and id3_h_major is not 4 then
            _id3_fail("unsupported_version", "unsupported ID3v2 major version " + to_text(id3_h_major))
        end
        set id3_h_tag_size to _id3_syncsafe_at(id3_h_data, 6, "tag size")
        set id3_h_tag_end to ID3_HEADER_SIZE + id3_h_tag_size
        set id3_h_unsync to _id3_bit(id3_h_flags, 7) is 1
        set id3_h_extended to _id3_bit(id3_h_flags, 6) is 1
        set id3_h_experimental to _id3_bit(id3_h_flags, 5) is 1
        set id3_h_footer to no
        if id3_h_major is 4 then
            set id3_h_footer to _id3_bit(id3_h_flags, 4) is 1
        end
        set id3_h_frame_end to id3_h_tag_end
        set id3_h_footer_offset to nothing
        if id3_h_footer then
            set id3_h_footer_offset to id3_h_tag_end
        end
        give back {ok: yes, magic: "ID3", magic_bytes: ID3_MAGIC, major_version: id3_h_major, version: id3_h_major, revision: id3_h_revision, major: id3_h_major, flags: id3_h_flags, header_flags: id3_h_flags, unsynchronisation: id3_h_unsync, unsync: id3_h_unsync, extended_header: id3_h_extended, experimental: id3_h_experimental, footer: id3_h_footer, footer_offset: id3_h_footer_offset, tag_size: id3_h_tag_size, tag_size_bytes: id3_h_tag_size, size: id3_h_tag_size, header_size: ID3_HEADER_SIZE, offset: 0, tag_start: 0, tag_end: id3_h_tag_end, boundary: id3_h_tag_end, frame_end: id3_h_frame_end, available: length(id3_h_data), truncated: id3_h_tag_end > length(id3_h_data)}
    end

    to parse_frame_header(value, offset, major, tag_end)
        set id3_f_data to _id3_bytes(value, "frame data")
        set id3_f_major to 4
        set id3_f_offset_argument to offset
        set id3_f_major_argument to major
        if major is nothing and tag_end is nothing and _id3_is_whole(offset) and (offset is 3 or offset is 4) then
            set id3_f_major_argument to offset
            set id3_f_offset_argument to 0
        end
        if id3_f_major_argument is not nothing then
            if not _id3_is_whole(id3_f_major_argument) then
                _id3_fail("invalid_version", "frame major version must be a whole number")
            end
            if id3_f_major_argument is not 3 and id3_f_major_argument is not 4 then
                _id3_fail("unsupported_version", "unsupported ID3v2 major version " + to_text(id3_f_major_argument))
            end
            set id3_f_major to id3_f_major_argument
        end
        set id3_f_offset to 0
        if id3_f_offset_argument is not nothing then
            if not _id3_is_whole(id3_f_offset_argument) then
                _id3_fail("invalid_offset", "frame offset must be a whole number")
            end
            if id3_f_offset_argument < 0 then
                _id3_fail("invalid_offset", "frame offset must not be negative")
            end
            set id3_f_offset to id3_f_offset_argument
        end
        set id3_f_boundary to length(id3_f_data)
        if tag_end is not nothing then
            if not _id3_is_whole(tag_end) then
                _id3_fail("invalid_boundary", "tag boundary must be a whole number")
            end
            if tag_end < 0 then
                _id3_fail("invalid_boundary", "tag boundary must not be negative")
            end
            set id3_f_boundary to tag_end
        end
        if id3_f_offset + ID3_FRAME_HEADER_SIZE > id3_f_boundary then
            _id3_fail("frame_overrun", "frame header at byte " + to_text(id3_f_offset) + " exceeds tag boundary " + to_text(id3_f_boundary))
        end
        if id3_f_offset + ID3_FRAME_HEADER_SIZE > length(id3_f_data) then
            _id3_fail("truncated_frame", "frame header at byte " + to_text(id3_f_offset) + " is truncated")
        end
        set id3_f_id_bytes to _id3_slice(id3_f_data, id3_f_offset, 4)
        if id3_f_id_bytes[0] is 0 then
            give back {ok: yes, padding: yes, id: "", frame_id: "", size: 0, frame_size: 0, size_bytes: [], offset: id3_f_offset, data_offset: id3_f_offset, frame_end: id3_f_offset, next: id3_f_offset, header_size: 0, major_version: id3_f_major, syncsafe: id3_f_major is 4, flags: 0, status_flags: 0, format_flags: 0, compression: no, encryption: no, grouping_identity: no, unsynchronisation: no, data_length_indicator: no}
        end
        if not _id3_valid_frame_id(id3_f_data, id3_f_offset) then
            _id3_fail("invalid_frame_id", "invalid frame identifier at byte " + to_text(id3_f_offset) + "; expected four uppercase letters or digits")
        end
        set id3_f_size to 0
        set id3_f_syncsafe to no
        if id3_f_major is 4 then
            set id3_f_size to _id3_syncsafe_at(id3_f_data, id3_f_offset + 4, "frame size")
            set id3_f_syncsafe to yes
        else
            set id3_f_size to _id3_u32be(id3_f_data, id3_f_offset + 4, "frame size")
        end
        set id3_f_end to id3_f_offset + ID3_FRAME_HEADER_SIZE + id3_f_size
        set id3_f_id to bytes.text(id3_f_id_bytes)
        if id3_f_end > id3_f_boundary then
            _id3_fail("frame_overrun", "frame '" + id3_f_id + "' length " + to_text(id3_f_size) + " at byte " + to_text(id3_f_offset) + " exceeds tag boundary " + to_text(id3_f_boundary))
        end
        if id3_f_end > length(id3_f_data) then
            _id3_fail("frame_overrun", "frame '" + id3_f_id + "' length " + to_text(id3_f_size) + " at byte " + to_text(id3_f_offset) + " exceeds available data " + to_text(length(id3_f_data)))
        end
        set id3_f_flags to _id3_frame_flags(id3_f_major, id3_f_data[id3_f_offset + 8], id3_f_data[id3_f_offset + 9])
        give back {ok: yes, padding: no, id: id3_f_id, frame_id: id3_f_id, size: id3_f_size, frame_size: id3_f_size, size_bytes: _id3_slice(id3_f_data, id3_f_offset + 4, 4), offset: id3_f_offset, data_offset: id3_f_offset + ID3_FRAME_HEADER_SIZE, frame_end: id3_f_end, next: id3_f_end, header_size: ID3_FRAME_HEADER_SIZE, major_version: id3_f_major, syncsafe: id3_f_syncsafe, flags: id3_f_data[id3_f_offset + 8] * 256 + id3_f_data[id3_f_offset + 9], status_flags: id3_f_data[id3_f_offset + 8], format_flags: id3_f_data[id3_f_offset + 9], tag_alter_preservation: id3_f_flags.tag_alter_preservation, file_alter_preservation: id3_f_flags.file_alter_preservation, read_only: id3_f_flags.read_only, compression: id3_f_flags.compression, encryption: id3_f_flags.encryption, grouping_identity: id3_f_flags.grouping_identity, unsynchronisation: id3_f_flags.unsynchronisation, data_length_indicator: id3_f_flags.data_length_indicator}
    end

    to remove_unsync(value)
        set id3_u_data to _id3_bytes(value, "unsynchronised data")
        set id3_u_out to []
        set id3_u_index to 0
        while id3_u_index < length(id3_u_data)
            set id3_u_byte to id3_u_data[id3_u_index]
            set id3_u_removed to no
            if id3_u_byte is 255 then
                if id3_u_index + 1 < length(id3_u_data) then
                    if id3_u_data[id3_u_index + 1] is 0 then
                        set id3_u_out to push(id3_u_out, 255)
                        set id3_u_index to id3_u_index + 2
                        set id3_u_removed to yes
                    end
                end
            end
            if not id3_u_removed then
                set id3_u_out to push(id3_u_out, id3_u_byte)
                set id3_u_index to id3_u_index + 1
            end
        end
        give back id3_u_out
    end

    to _id3_encode_codepoints(codepoints)
        set id3_ec_out to []
        for each id3_ec_code in codepoints
            if not _id3_is_whole(id3_ec_code) then
                _id3_fail("invalid_encoding", "code point must be a whole number")
            end
            if id3_ec_code < 0 or id3_ec_code > 1114111 then
                _id3_fail("invalid_encoding", "code point must be between 0 and 1114111")
            end
            if id3_ec_code >= 55296 and id3_ec_code <= 57343 then
                _id3_fail("invalid_encoding", "code point must not be a surrogate")
            end
            if id3_ec_code < 128 then
                set id3_ec_out to push(id3_ec_out, id3_ec_code)
            else if id3_ec_code < 2048 then
                set id3_ec_out to push(id3_ec_out, 192 + math.floor(id3_ec_code / 64))
                set id3_ec_out to push(id3_ec_out, 128 + id3_ec_code % 64)
            else if id3_ec_code < 65536 then
                set id3_ec_out to push(id3_ec_out, 224 + math.floor(id3_ec_code / 4096))
                set id3_ec_out to push(id3_ec_out, 128 + math.floor(id3_ec_code / 64) % 64)
                set id3_ec_out to push(id3_ec_out, 128 + id3_ec_code % 64)
            else
                set id3_ec_out to push(id3_ec_out, 240 + math.floor(id3_ec_code / 262144))
                set id3_ec_out to push(id3_ec_out, 128 + math.floor(id3_ec_code / 4096) % 64)
                set id3_ec_out to push(id3_ec_out, 128 + math.floor(id3_ec_code / 64) % 64)
                set id3_ec_out to push(id3_ec_out, 128 + id3_ec_code % 64)
            end
        end
        give back bytes.text(id3_ec_out)
    end

    to _id3_decode_latin1(data)
        set id3_l1_codes to []
        set id3_l1_index to 0
        while id3_l1_index < length(data)
            set id3_l1_byte to data[id3_l1_index]
            if id3_l1_byte is 0 then
                break
            end
            set id3_l1_codes to push(id3_l1_codes, id3_l1_byte)
            set id3_l1_index to id3_l1_index + 1
        end
        give back _id3_encode_codepoints(id3_l1_codes)
    end

    to _id3_decode_utf8(data)
        set id3_u8_codes to []
        set id3_u8_index to 0
        while id3_u8_index < length(data)
            set id3_u8_first to data[id3_u8_index]
            if id3_u8_first is 0 then
                break
            end
            if id3_u8_first < 128 then
                set id3_u8_codes to push(id3_u8_codes, id3_u8_first)
                set id3_u8_index to id3_u8_index + 1
            else if id3_u8_first >= 194 and id3_u8_first <= 223 then
                if id3_u8_index + 1 >= length(data) then
                    _id3_fail("invalid_encoding", "truncated UTF-8 sequence at byte " + to_text(id3_u8_index))
                end
                set id3_u8_second to data[id3_u8_index + 1]
                if id3_u8_second < 128 or id3_u8_second > 191 then
                    _id3_fail("invalid_encoding", "invalid UTF-8 continuation byte at byte " + to_text(id3_u8_index + 1))
                end
                set id3_u8_codes to push(id3_u8_codes, (id3_u8_first - 192) * 64 + (id3_u8_second - 128))
                set id3_u8_index to id3_u8_index + 2
            else if id3_u8_first >= 224 and id3_u8_first <= 239 then
                if id3_u8_index + 2 >= length(data) then
                    _id3_fail("invalid_encoding", "truncated UTF-8 sequence at byte " + to_text(id3_u8_index))
                end
                set id3_u8_second to data[id3_u8_index + 1]
                set id3_u8_third to data[id3_u8_index + 2]
                if id3_u8_second < 128 or id3_u8_second > 191 or id3_u8_third < 128 or id3_u8_third > 191 then
                    _id3_fail("invalid_encoding", "invalid UTF-8 continuation byte at byte " + to_text(id3_u8_index))
                end
                if id3_u8_first is 224 and id3_u8_second < 160 then
                    _id3_fail("invalid_encoding", "overlong UTF-8 sequence at byte " + to_text(id3_u8_index))
                end
                if id3_u8_first is 237 and id3_u8_second > 159 then
                    _id3_fail("invalid_encoding", "UTF-8 sequence encodes a surrogate at byte " + to_text(id3_u8_index))
                end
                set id3_u8_codes to push(id3_u8_codes, (id3_u8_first - 224) * 4096 + (id3_u8_second - 128) * 64 + (id3_u8_third - 128))
                set id3_u8_index to id3_u8_index + 3
            else if id3_u8_first >= 240 and id3_u8_first <= 244 then
                if id3_u8_index + 3 >= length(data) then
                    _id3_fail("invalid_encoding", "truncated UTF-8 sequence at byte " + to_text(id3_u8_index))
                end
                set id3_u8_second to data[id3_u8_index + 1]
                set id3_u8_third to data[id3_u8_index + 2]
                set id3_u8_fourth to data[id3_u8_index + 3]
                if id3_u8_second < 128 or id3_u8_second > 191 or id3_u8_third < 128 or id3_u8_third > 191 or id3_u8_fourth < 128 or id3_u8_fourth > 191 then
                    _id3_fail("invalid_encoding", "invalid UTF-8 continuation byte at byte " + to_text(id3_u8_index))
                end
                if id3_u8_first is 240 and id3_u8_second < 144 then
                    _id3_fail("invalid_encoding", "overlong UTF-8 sequence at byte " + to_text(id3_u8_index))
                end
                if id3_u8_first is 244 and id3_u8_second > 143 then
                    _id3_fail("invalid_encoding", "UTF-8 code point exceeds 1114111 at byte " + to_text(id3_u8_index))
                end
                set id3_u8_codes to push(id3_u8_codes, (id3_u8_first - 240) * 262144 + (id3_u8_second - 128) * 4096 + (id3_u8_third - 128) * 64 + (id3_u8_fourth - 128))
                set id3_u8_index to id3_u8_index + 4
            else
                _id3_fail("invalid_encoding", "invalid UTF-8 lead byte at byte " + to_text(id3_u8_index))
            end
        end
        give back _id3_encode_codepoints(id3_u8_codes)
    end

    to _id3_utf16_unit(data, index, little)
        if little then
            give back data[index] + data[index + 1] * 256
        end
        give back data[index] * 256 + data[index + 1]
    end

    to _id3_decode_utf16(data, mode)
        set id3_u16_little to no
        set id3_u16_index to 0
        if mode is "bom" then
            if length(data) < 2 then
                _id3_fail("invalid_encoding", "UTF-16 text frame is missing a byte-order mark")
            end
            if data[0] is 255 then
                if data[1] is 254 then
                    set id3_u16_little to yes
                    set id3_u16_index to 2
                else
                    _id3_fail("invalid_encoding", "UTF-16 text frame is missing a byte-order mark")
                end
            else if data[0] is 254 then
                if data[1] is 255 then
                    set id3_u16_little to no
                    set id3_u16_index to 2
                else
                    _id3_fail("invalid_encoding", "UTF-16 text frame is missing a byte-order mark")
                end
            else
                _id3_fail("invalid_encoding", "UTF-16 text frame is missing a byte-order mark")
            end
        else
            set id3_u16_little to no
            if length(data) >= 2 then
                if data[0] is 255 then
                    if data[1] is 254 then
                        set id3_u16_little to yes
                        set id3_u16_index to 2
                    end
                else if data[0] is 254 then
                    if data[1] is 255 then
                        set id3_u16_little to no
                        set id3_u16_index to 2
                    end
                end
            end
        end
        set id3_u16_codes to []
        while id3_u16_index < length(data)
            if id3_u16_index + 2 > length(data) then
                _id3_fail("invalid_encoding", "truncated UTF-16 code unit at byte " + to_text(id3_u16_index))
            end
            set id3_u16_unit to _id3_utf16_unit(data, id3_u16_index, id3_u16_little)
            if id3_u16_unit is 0 then
                break
            end
            if id3_u16_unit >= 55296 and id3_u16_unit <= 56319 then
                if id3_u16_index + 4 > length(data) then
                    _id3_fail("invalid_encoding", "truncated UTF-16 surrogate pair at byte " + to_text(id3_u16_index))
                end
                set id3_u16_low to _id3_utf16_unit(data, id3_u16_index + 2, id3_u16_little)
                if id3_u16_low < 56320 or id3_u16_low > 57343 then
                    _id3_fail("invalid_encoding", "invalid UTF-16 surrogate pair at byte " + to_text(id3_u16_index))
                end
                set id3_u16_codes to push(id3_u16_codes, 65536 + (id3_u16_unit - 55296) * 1024 + (id3_u16_low - 56320))
                set id3_u16_index to id3_u16_index + 4
            else if id3_u16_unit >= 56320 and id3_u16_unit <= 57343 then
                _id3_fail("invalid_encoding", "unpaired UTF-16 low surrogate at byte " + to_text(id3_u16_index))
            else
                set id3_u16_codes to push(id3_u16_codes, id3_u16_unit)
                set id3_u16_index to id3_u16_index + 2
            end
        end
        give back _id3_encode_codepoints(id3_u16_codes)
    end

    to decode_text_frame(value, encoding, unsynchronise)
        set id3_t_value to value
        set id3_t_encoding to encoding
        if is_number(value) and (is_text(encoding) or is_list(encoding)) then
            set id3_t_value to encoding
            set id3_t_encoding to value
        end
        set id3_t_data to _id3_bytes(id3_t_value, "text frame")
        set id3_t_payload to id3_t_data
        if id3_t_encoding is nothing then
            if length(id3_t_data) is 0 then
                _id3_fail("invalid_encoding", "text frame is missing an encoding byte")
            end
            set id3_t_encoding to id3_t_data[0]
            set id3_t_payload to _id3_slice(id3_t_data, 1, length(id3_t_data) - 1)
        end
        if not _id3_is_whole(id3_t_encoding) then
            _id3_fail("invalid_encoding", "text encoding must be a whole number")
        end
        if id3_t_encoding < ID3_ENCODING_LATIN1 or id3_t_encoding > ID3_ENCODING_UTF8 then
            _id3_fail("invalid_encoding", "invalid text encoding byte " + to_text(id3_t_encoding))
        end
        if unsynchronise is yes then
            set id3_t_payload to remove_unsync(id3_t_payload)
        else if unsynchronise is nothing then
            if id3_t_encoding is ID3_ENCODING_LATIN1 or id3_t_encoding is ID3_ENCODING_UTF8 then
                set id3_t_payload to remove_unsync(id3_t_payload)
            end
        end
        if id3_t_encoding is ID3_ENCODING_LATIN1 then
            give back _id3_decode_latin1(id3_t_payload)
        end
        if id3_t_encoding is ID3_ENCODING_UTF16 then
            give back _id3_decode_utf16(id3_t_payload, "bom")
        end
        if id3_t_encoding is ID3_ENCODING_UTF16BE then
            give back _id3_decode_utf16(id3_t_payload, "be")
        end
        if length(id3_t_payload) >= 3 then
            if id3_t_payload[0] is 239 and id3_t_payload[1] is 187 and id3_t_payload[2] is 191 then
                set id3_t_payload to _id3_slice(id3_t_payload, 3, length(id3_t_payload) - 3)
            end
        end
        give back _id3_decode_utf8(id3_t_payload)
    end

    to _id3_skip_extended_header(data, offset, boundary, major)
        set id3_x_offset to offset
        if id3_x_offset + 4 > boundary then
            _id3_fail("truncated_extended_header", "extended header is truncated")
        end
        if major is 3 then
            set id3_x_size to _id3_u32be(data, id3_x_offset, "extended header size")
            set id3_x_total to 4 + id3_x_size
            if id3_x_offset + id3_x_total > boundary then
                _id3_fail("truncated_extended_header", "extended header size " + to_text(id3_x_size) + " exceeds tag boundary")
            end
            give back id3_x_offset + id3_x_total
        end
        set id3_x_size to _id3_syncsafe_at(data, id3_x_offset, "extended header size")
        if id3_x_size < 6 then
            _id3_fail("invalid_extended_header", "extended header size " + to_text(id3_x_size) + " is smaller than six bytes")
        end
        if id3_x_offset + id3_x_size > boundary then
            _id3_fail("truncated_extended_header", "extended header size " + to_text(id3_x_size) + " exceeds tag boundary")
        end
        give back id3_x_offset + id3_x_size
    end

    to _id3_text_frame_id(frame_id)
        if length(frame_id) < 1 then
            give back no
        end
        if text.slice(frame_id, 0, 1) is "T" then
            give back yes
        end
        give back no
    end

    to parse_id3v2_tag(value)
        set id3_p_data to _id3_bytes(value, "ID3 data")
        set id3_p_header to parse_id3v2_header(id3_p_data)
        set id3_p_boundary to id3_p_header.frame_end
        if id3_p_boundary > length(id3_p_data) then
            _id3_fail("tag_overrun", "declared tag boundary " + to_text(id3_p_boundary) + " exceeds available data " + to_text(length(id3_p_data)))
        end
        set id3_p_body to id3_p_data
        set id3_p_offset to ID3_HEADER_SIZE
        set id3_p_global_unsync to no
        if id3_p_header.unsynchronisation and id3_p_header.major_version is 3 then
            set id3_p_body to remove_unsync(_id3_slice(id3_p_data, ID3_HEADER_SIZE, id3_p_boundary - ID3_HEADER_SIZE))
            set id3_p_offset to 0
            set id3_p_boundary to length(id3_p_body)
            set id3_p_global_unsync to yes
        end
        if id3_p_header.extended_header then
            set id3_p_offset to _id3_skip_extended_header(id3_p_body, id3_p_offset, id3_p_boundary, id3_p_header.major_version)
        end
        set id3_p_frames to []
        set id3_p_padding_offset to nothing
        set id3_p_padding_size to 0
        while id3_p_offset + ID3_FRAME_HEADER_SIZE <= id3_p_boundary
            if id3_p_body[id3_p_offset] is 0 then
                set id3_p_padding_offset to id3_p_offset
                set id3_p_padding_size to id3_p_boundary - id3_p_offset
                break
            end
            set id3_p_frame to parse_frame_header(id3_p_body, id3_p_offset, id3_p_header.major_version, id3_p_boundary)
            if id3_p_frame.padding then
                set id3_p_padding_offset to id3_p_offset
                set id3_p_padding_size to id3_p_boundary - id3_p_offset
                break
            end
            set id3_p_payload to _id3_slice(id3_p_body, id3_p_frame.data_offset, id3_p_frame.size)
            set id3_p_frame_unsync to no
            if id3_p_global_unsync is no then
                if id3_p_header.unsynchronisation and id3_p_header.major_version is 4 then
                    set id3_p_frame_unsync to yes
                end
                if id3_p_frame.unsynchronisation then
                    set id3_p_frame_unsync to yes
                end
            end
            set id3_p_frame_record to {id: id3_p_frame.id, frame_id: id3_p_frame.id, size: id3_p_frame.size, frame_size: id3_p_frame.size, offset: id3_p_frame.offset, data_offset: id3_p_frame.data_offset, frame_end: id3_p_frame.frame_end, next: id3_p_frame.next, flags: id3_p_frame.flags, status_flags: id3_p_frame.status_flags, format_flags: id3_p_frame.format_flags, compression: id3_p_frame.compression, encryption: id3_p_frame.encryption, grouping_identity: id3_p_frame.grouping_identity, unsynchronisation: id3_p_frame_unsync, data_length_indicator: id3_p_frame.data_length_indicator, payload: id3_p_payload, text: nothing}
            if _id3_text_frame_id(id3_p_frame.id) and not id3_p_frame.compression and not id3_p_frame.encryption then
                set id3_p_frame_record to {id: id3_p_frame.id, frame_id: id3_p_frame.id, size: id3_p_frame.size, frame_size: id3_p_frame.size, offset: id3_p_frame.offset, data_offset: id3_p_frame.data_offset, frame_end: id3_p_frame.frame_end, next: id3_p_frame.next, flags: id3_p_frame.flags, status_flags: id3_p_frame.status_flags, format_flags: id3_p_frame.format_flags, compression: id3_p_frame.compression, encryption: id3_p_frame.encryption, grouping_identity: id3_p_frame.grouping_identity, unsynchronisation: id3_p_frame_unsync, data_length_indicator: id3_p_frame.data_length_indicator, payload: id3_p_payload, text: decode_text_frame(id3_p_payload, nothing, id3_p_frame_unsync)}
            end
            set id3_p_frames to push(id3_p_frames, id3_p_frame_record)
            set id3_p_offset to id3_p_frame.frame_end
        end
        if id3_p_offset < id3_p_boundary and id3_p_padding_offset is nothing then
            set id3_p_rest to _id3_slice(id3_p_body, id3_p_offset, id3_p_boundary - id3_p_offset)
            set id3_p_rest_index to 0
            set id3_p_all_zero to yes
            while id3_p_rest_index < length(id3_p_rest)
                if id3_p_rest[id3_p_rest_index] is not 0 then
                    set id3_p_all_zero to no
                end
                set id3_p_rest_index to id3_p_rest_index + 1
            end
            if id3_p_all_zero then
                set id3_p_padding_offset to id3_p_offset
                set id3_p_padding_size to id3_p_boundary - id3_p_offset
            else
                _id3_fail("truncated_frame", "trailing bytes at byte " + to_text(id3_p_offset) + " are not a complete frame or padding")
            end
        end
        give back {ok: yes, header: id3_p_header, magic: "ID3", major_version: id3_p_header.major_version, version: id3_p_header.version, revision: id3_p_header.revision, flags: id3_p_header.flags, unsynchronisation: id3_p_header.unsynchronisation, unsync: id3_p_header.unsynchronisation, extended_header: id3_p_header.extended_header, experimental: id3_p_header.experimental, footer: id3_p_header.footer, tag_size: id3_p_header.tag_size, header_size: ID3_HEADER_SIZE, tag_end: id3_p_header.tag_end, boundary: id3_p_header.frame_end, frames: id3_p_frames, frame_count: length(id3_p_frames), padding_offset: id3_p_padding_offset, padding_size: id3_p_padding_size, padding: id3_p_padding_size}
    end

    to parse_id3v2(value)
        give back parse_id3v2_tag(value)
    end

    to is_id3v2(value)
        if is_text(value) then
            set id3_i_data to bytes.from_text(value)
        else if is_list(value) then
            set id3_i_data to value
        else
            give back no
        end
        if length(id3_i_data) < 3 then
            give back no
        end
        if not _id3_is_byte(id3_i_data[0]) or not _id3_is_byte(id3_i_data[1]) or not _id3_is_byte(id3_i_data[2]) then
            give back no
        end
        if id3_i_data[0] is 73 and id3_i_data[1] is 68 and id3_i_data[2] is 51 then
            give back yes
        end
        give back no
    end

    to decode_frame_text(value, major)
        set id3_dt_data to _id3_bytes(value, "frame data")
        if major is nothing then
            set id3_dt_major to 4
        else
            set id3_dt_major to major
        end
        set id3_dt_frame to parse_frame_header(id3_dt_data, 0, id3_dt_major, length(id3_dt_data))
        set id3_dt_payload to _id3_slice(id3_dt_data, id3_dt_frame.data_offset, id3_dt_frame.size)
        set id3_dt_unsync to no
        if id3_dt_frame.unsynchronisation then
            set id3_dt_unsync to yes
        end
        give back decode_text_frame(id3_dt_payload, nothing, id3_dt_unsync)
    end

    export parse_id3v2_header, read_syncsafe, parse_frame_header, decode_text_frame, remove_unsync, parse_id3v2_tag, parse_id3v2, is_id3v2, decode_frame_text
end
