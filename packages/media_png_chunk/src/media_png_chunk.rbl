// media_png_chunk - pure Redblue reader for Portable Network Graphics chunks.
//
// The parser follows the PNG specification (ISO/IEC 15948 / W3C PNG) and the
// chunk validation behaviour of Go's image/png and Python's zlib-based PNG
// readers. It validates the 8-byte signature, the 12-byte chunk envelope,
// chunk type letter rules, the IHDR header fields, and the CRC-32 of every
// chunk. All input is treated as bytes: text is UTF-8 encoded and byte lists
// are checked element by element. There are no host FFI shims.
module media_png_chunk
    constant PNG_SIGNATURE to [137, 80, 78, 71, 13, 10, 26, 10]
    constant PNG_SIGNATURE_SIZE to 8
    constant PNG_CHUNK_HEADER_SIZE to 8
    constant PNG_CHUNK_CRC_SIZE to 4
    constant PNG_IHDR_SIZE to 13
    constant PNG_MAX_CHUNK_LENGTH to 2147483647
    set _mpc_crc_table_cache to []
    to _mpc_fail(reason)
        assert(no, "media_png_chunk: " + reason)
        give back nothing
    end
    to _mpc_is_whole(value)
        if not is_number(value) then
            give back no
        end
        give back value is math.floor(value)
    end
    to _mpc_is_byte(value)
        if not _mpc_is_whole(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end
    to _mpc_bytes(value, label)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _mpc_fail(label + " must be text or a list of byte values")
        end
        set mpc_b_out to []
        set mpc_b_index to 0
        while mpc_b_index < length(value)
            set mpc_b_item to value[mpc_b_index]
            if not _mpc_is_byte(mpc_b_item) then
                _mpc_fail("byte at index " + to_text(mpc_b_index) + " must be a whole number from 0 to 255")
            end
            append("mpc_b_out", mpc_b_item)
            set mpc_b_index to mpc_b_index + 1
        end
        give back mpc_b_out
    end
    to _mpc_prefix(value, count, label)
        set mpc_p_out to []
        if is_text(value) then
            set mpc_p_data to bytes.from_text(value)
            if count <= 0 then
                give back mpc_p_out
            end
            set mpc_p_limit to length(mpc_p_data)
            if count < mpc_p_limit then
                set mpc_p_limit to count
            end
            set mpc_p_index to 0
            while mpc_p_index < mpc_p_limit
                append("mpc_p_out", mpc_p_data[mpc_p_index])
                set mpc_p_index to mpc_p_index + 1
            end
            give back mpc_p_out
        end
        if not is_list(value) then
            _mpc_fail(label + " must be text or a list of byte values")
        end
        set mpc_p_limit to length(value)
        if count < mpc_p_limit then
            set mpc_p_limit to count
        end
        set mpc_p_index to 0
        while mpc_p_index < mpc_p_limit
            set mpc_p_item to value[mpc_p_index]
            if not _mpc_is_byte(mpc_p_item) then
                _mpc_fail("byte at index " + to_text(mpc_p_index) + " must be a whole number from 0 to 255")
            end
            append("mpc_p_out", mpc_p_item)
            set mpc_p_index to mpc_p_index + 1
        end
        give back mpc_p_out
    end
    to _mpc_offset(value, label, fallback)
        if value is nothing then
            give back fallback
        end
        if not _mpc_is_whole(value) then
            _mpc_fail(label + " must be a whole number")
        end
        if value < 0 then
            _mpc_fail(label + " must not be negative")
        end
        give back value
    end
    to _mpc_byte(data, index, label)
        if index < 0 or index >= length(data) then
            _mpc_fail(label + " is truncated at byte " + to_text(index))
        end
        give back data[index]
    end
    to _mpc_u32be(data, offset, label)
        give back _mpc_byte(data, offset, label) * 16777216 + _mpc_byte(data, offset + 1, label) * 65536 + _mpc_byte(data, offset + 2, label) * 256 + _mpc_byte(data, offset + 3, label)
    end
    to _mpc_signature_matches(data)
        if length(data) < PNG_SIGNATURE_SIZE then
            give back no
        end
        set mpc_sm_index to 0
        while mpc_sm_index < PNG_SIGNATURE_SIZE
            if data[mpc_sm_index] is not PNG_SIGNATURE[mpc_sm_index] then
                give back no
            end
            set mpc_sm_index to mpc_sm_index + 1
        end
        give back yes
    end
    to is_png_signature(value)
        if is_text(value) then
            give back _mpc_signature_matches(_mpc_prefix(value, PNG_SIGNATURE_SIZE, "signature"))
        end
        if is_list(value) then
            set mpc_sig_index to 0
            while mpc_sig_index < length(value)
                if not _mpc_is_byte(value[mpc_sig_index]) then
                    give back no
                end
                set mpc_sig_index to mpc_sig_index + 1
            end
            give back _mpc_signature_matches(value)
        end
        give back no
    end
    to _mpc_xor8(left, right)
        set mpc_x8_left to left
        set mpc_x8_right to right
        set mpc_x8_result to 0
        set mpc_x8_place to 1
        set mpc_x8_step to 0
        while mpc_x8_step < 8
            set mpc_x8_a to mpc_x8_left % 2
            set mpc_x8_b to mpc_x8_right % 2
            if mpc_x8_a is not mpc_x8_b then
                set mpc_x8_result to mpc_x8_result + mpc_x8_place
            end
            set mpc_x8_left to math.floor(mpc_x8_left / 2)
            set mpc_x8_right to math.floor(mpc_x8_right / 2)
            set mpc_x8_place to mpc_x8_place * 2
            set mpc_x8_step to mpc_x8_step + 1
        end
        give back mpc_x8_result
    end
    to _mpc_xor32(left, right)
        set mpc_x32_left to left
        set mpc_x32_right to right
        set mpc_x32_result to 0
        set mpc_x32_place to 1
        set mpc_x32_step to 0
        while mpc_x32_step < 4
            set mpc_x32_result to mpc_x32_result + _mpc_xor8(mpc_x32_left % 256, mpc_x32_right % 256) * mpc_x32_place
            set mpc_x32_left to math.floor(mpc_x32_left / 256)
            set mpc_x32_right to math.floor(mpc_x32_right / 256)
            set mpc_x32_place to mpc_x32_place * 256
            set mpc_x32_step to mpc_x32_step + 1
        end
        give back mpc_x32_result
    end
    to _mpc_crc_table()
        if length(_mpc_crc_table_cache) is 0 then
            set mpc_ct_table to []
            set mpc_ct_entry to 0
            while mpc_ct_entry < 256
                set mpc_ct_value to mpc_ct_entry
                set mpc_ct_bit to 0
                while mpc_ct_bit < 8
                    if mpc_ct_value % 2 is 1 then
                        set mpc_ct_value to _mpc_xor32(math.floor(mpc_ct_value / 2), 3988292384)
                    else
                        set mpc_ct_value to math.floor(mpc_ct_value / 2)
                    end
                    set mpc_ct_bit to mpc_ct_bit + 1
                end
                append("mpc_ct_table", mpc_ct_value)
                set mpc_ct_entry to mpc_ct_entry + 1
            end
            set _mpc_crc_table_cache to mpc_ct_table
        end
        give back _mpc_crc_table_cache
    end
    to _mpc_crc32_update(value, data)
        set mpc_cu_value to value
        set mpc_cu_table to _mpc_crc_table()
        for each mpc_cu_byte in data
            set mpc_cu_index to _mpc_xor8(mpc_cu_value % 256, mpc_cu_byte)
            set mpc_cu_value to _mpc_xor32(math.floor(mpc_cu_value / 256), mpc_cu_table[mpc_cu_index])
        end
        give back mpc_cu_value
    end
    to png_crc32(value)
        set mpc_crc_data to _mpc_bytes(value, "CRC data")
        give back _mpc_xor32(_mpc_crc32_update(4294967295, mpc_crc_data), 4294967295)
    end
    to _mpc_is_letter_byte(value)
        if value >= 65 and value <= 90 then
            give back yes
        end
        if value >= 97 and value <= 122 then
            give back yes
        end
        give back no
    end
    to _mpc_type_text(type_bytes, label)
        if length(type_bytes) is not 4 then
            _mpc_fail(label + " must contain exactly four bytes")
        end
        set mpc_tt_index to 0
        while mpc_tt_index < 4
            if not _mpc_is_letter_byte(type_bytes[mpc_tt_index]) then
                _mpc_fail(label + " contains a non-letter byte at position " + to_text(mpc_tt_index))
            end
            set mpc_tt_index to mpc_tt_index + 1
        end
        if type_bytes[2] >= 97 and type_bytes[2] <= 122 then
            _mpc_fail(label + " uses a lowercase reserved bit at position 2")
        end
        give back bytes.text(type_bytes)
    end
    to _mpc_chunk_flags(type_bytes)
        set mpc_cf_critical to yes
        if type_bytes[0] >= 97 then
            set mpc_cf_critical to no
        end
        set mpc_cf_ancillary to no
        if type_bytes[0] >= 97 then
            set mpc_cf_ancillary to yes
        end
        set mpc_cf_private to no
        if type_bytes[1] >= 97 then
            set mpc_cf_private to yes
        end
        set mpc_cf_reserved to no
        if type_bytes[2] >= 97 then
            set mpc_cf_reserved to yes
        end
        set mpc_cf_safe to no
        if type_bytes[3] >= 97 then
            set mpc_cf_safe to yes
        end
        give back {critical: mpc_cf_critical, ancillary: mpc_cf_ancillary, private: mpc_cf_private, reserved: mpc_cf_reserved, safe_to_copy: mpc_cf_safe}
    end
    to _mpc_is_known_critical(chunk_name)
        if chunk_name is "IHDR" then
            give back yes
        end
        if chunk_name is "PLTE" then
            give back yes
        end
        if chunk_name is "IDAT" then
            give back yes
        end
        if chunk_name is "IEND" then
            give back yes
        end
        give back no
    end
    to chunk_type(value, offset)
        if is_record(value) then
            set mpc_ct_record_type to nothing
            if "type" is in keys(value) then
                set mpc_ct_record_type to value.type
            else if "chunk_type" is in keys(value) then
                set mpc_ct_record_type to value.chunk_type
            else
                _mpc_fail("chunk record needs a type or chunk_type field")
            end
            set mpc_ct_record_bytes to _mpc_bytes(mpc_ct_record_type, "chunk record type")
            set mpc_ct_record_text to _mpc_type_text(mpc_ct_record_bytes, "chunk record type")
            if offset is not nothing then
                _mpc_offset(offset, "offset", 0)
            end
            give back mpc_ct_record_text
        end
        if not is_text(value) and not is_list(value) then
            _mpc_fail("chunk type must be text or a list of byte values")
        end
        set mpc_ct_start to _mpc_offset(offset, "offset", 0)
        if length(value) is 4 then
            give back _mpc_type_text(_mpc_bytes(value, "chunk type"), "chunk type")
        end
        set mpc_ct_probe to _mpc_prefix(value, PNG_SIGNATURE_SIZE + PNG_CHUNK_HEADER_SIZE, "chunk")
        if offset is nothing and _mpc_signature_matches(mpc_ct_probe) then
            set mpc_ct_start to PNG_SIGNATURE_SIZE
        end
        set mpc_ct_need to mpc_ct_start + PNG_CHUNK_HEADER_SIZE
        set mpc_ct_data to _mpc_prefix(value, mpc_ct_need, "chunk")
        if mpc_ct_need > length(mpc_ct_data) then
            _mpc_fail("chunk is truncated before the type field")
        end
        set mpc_ct_type_bytes to []
        set mpc_ct_index to mpc_ct_start + 4
        while mpc_ct_index < mpc_ct_start + 8
            append("mpc_ct_type_bytes", mpc_ct_data[mpc_ct_index])
            set mpc_ct_index to mpc_ct_index + 1
        end
        give back _mpc_type_text(mpc_ct_type_bytes, "chunk type")
    end
    to _mpc_decode_normalized(data, start, verify)
        if start + PNG_CHUNK_HEADER_SIZE + PNG_CHUNK_CRC_SIZE > length(data) then
            _mpc_fail("chunk is truncated at byte " + to_text(start))
        end
        set mpc_d_length to _mpc_u32be(data, start, "chunk length")
        if mpc_d_length > PNG_MAX_CHUNK_LENGTH then
            _mpc_fail("chunk length " + to_text(mpc_d_length) + " exceeds the PNG limit")
        end
        set mpc_d_type_bytes to []
        set mpc_d_type_index to start + 4
        while mpc_d_type_index < start + 8
            append("mpc_d_type_bytes", data[mpc_d_type_index])
            set mpc_d_type_index to mpc_d_type_index + 1
        end
        set mpc_d_type to _mpc_type_text(mpc_d_type_bytes, "chunk type")
        set mpc_d_data_start to start + PNG_CHUNK_HEADER_SIZE
        set mpc_d_crc_offset to mpc_d_data_start + mpc_d_length
        set mpc_d_end to mpc_d_crc_offset + PNG_CHUNK_CRC_SIZE
        if mpc_d_end > length(data) then
            _mpc_fail("chunk '" + mpc_d_type + "' declares " + to_text(mpc_d_length) + " data bytes but the input ends early")
        end
        set mpc_d_payload to []
        set mpc_d_payload_index to mpc_d_data_start
        while mpc_d_payload_index < mpc_d_crc_offset
            append("mpc_d_payload", data[mpc_d_payload_index])
            set mpc_d_payload_index to mpc_d_payload_index + 1
        end
        set mpc_d_stored_crc to _mpc_u32be(data, mpc_d_crc_offset, "chunk CRC")
        set mpc_d_computed_crc to nothing
        set mpc_d_crc_ok to no
        if verify is yes then
            set mpc_d_crc to _mpc_crc32_update(4294967295, mpc_d_type_bytes)
            set mpc_d_crc to _mpc_crc32_update(mpc_d_crc, mpc_d_payload)
            set mpc_d_computed_crc to _mpc_xor32(mpc_d_crc, 4294967295)
            set mpc_d_crc_ok to mpc_d_stored_crc is mpc_d_computed_crc
        end
        set mpc_d_flags to _mpc_chunk_flags(mpc_d_type_bytes)
        give back {offset: start, start: start, length: mpc_d_length, data_length: mpc_d_length, size: mpc_d_length, type: mpc_d_type, chunk_type: mpc_d_type, type_bytes: mpc_d_type_bytes, data: mpc_d_payload, payload: mpc_d_payload, data_offset: mpc_d_data_start, payload_offset: mpc_d_data_start, crc: mpc_d_stored_crc, stored_crc: mpc_d_stored_crc, crc_stored: mpc_d_stored_crc, computed_crc: mpc_d_computed_crc, crc_computed: mpc_d_computed_crc, crc_ok: mpc_d_crc_ok, crc_verified: verify, crc_offset: mpc_d_crc_offset, next: mpc_d_end, end_offset: mpc_d_end, total_size: mpc_d_end - start, critical: mpc_d_flags.critical, ancillary: mpc_d_flags.ancillary, private: mpc_d_flags.private, reserved: mpc_d_flags.reserved, safe_to_copy: mpc_d_flags.safe_to_copy}
    end
    to _mpc_wants_crc(value)
        if value is nothing then
            give back yes
        end
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _mpc_fail("verify_crc must be yes or no")
    end
    to decode_png_chunk(value, offset, verify_crc)
        set mpc_d_data to _mpc_bytes(value, "PNG data")
        set mpc_d_start to _mpc_offset(offset, "offset", 0)
        if offset is nothing and _mpc_signature_matches(mpc_d_data) then
            set mpc_d_start to PNG_SIGNATURE_SIZE
        end
        set mpc_d_verify to _mpc_wants_crc(verify_crc)
        give back _mpc_decode_normalized(mpc_d_data, mpc_d_start, mpc_d_verify)
    end
    to _mpc_color_type_name(value)
        if value is 0 then
            give back "grayscale"
        end
        if value is 2 then
            give back "truecolor"
        end
        if value is 3 then
            give back "indexed"
        end
        if value is 4 then
            give back "grayscale_alpha"
        end
        if value is 6 then
            give back "truecolor_alpha"
        end
        give back "unknown"
    end
    to _mpc_channels(value)
        if value is 0 then
            give back 1
        end
        if value is 2 then
            give back 3
        end
        if value is 3 then
            give back 1
        end
        if value is 4 then
            give back 2
        end
        if value is 6 then
            give back 4
        end
        give back 0
    end
    to _mpc_valid_depth(color_type, bit_depth)
        if color_type is 0 then
            if bit_depth is 1 or bit_depth is 2 or bit_depth is 4 or bit_depth is 8 or bit_depth is 16 then
                give back yes
            end
            give back no
        end
        if color_type is 2 then
            if bit_depth is 8 or bit_depth is 16 then
                give back yes
            end
            give back no
        end
        if color_type is 3 then
            if bit_depth is 1 or bit_depth is 2 or bit_depth is 4 or bit_depth is 8 then
                give back yes
            end
            give back no
        end
        if color_type is 4 then
            if bit_depth is 8 or bit_depth is 16 then
                give back yes
            end
            give back no
        end
        if color_type is 6 then
            if bit_depth is 8 or bit_depth is 16 then
                give back yes
            end
            give back no
        end
        give back no
    end
    to _mpc_interlace_name(value)
        if value is 0 then
            give back "none"
        end
        if value is 1 then
            give back "adam7"
        end
        give back "unknown"
    end
    to _mpc_sample_max(bit_depth)
        set mpc_sm_max to 1
        set mpc_sm_step to 0
        while mpc_sm_step < bit_depth
            set mpc_sm_max to mpc_sm_max * 2
            set mpc_sm_step to mpc_sm_step + 1
        end
        give back mpc_sm_max - 1
    end
    to _mpc_ihdr_fields(chunk)
        if chunk.type is not "IHDR" then
            _mpc_fail("first PNG chunk must be IHDR, found '" + chunk.type + "'")
        end
        if chunk.length is not PNG_IHDR_SIZE then
            _mpc_fail("IHDR chunk must be 13 bytes, found " + to_text(chunk.length))
        end
        set mpc_if_payload to chunk.data
        set mpc_if_width to _mpc_u32be(mpc_if_payload, 0, "IHDR width")
        set mpc_if_height to _mpc_u32be(mpc_if_payload, 4, "IHDR height")
        set mpc_if_bit_depth to mpc_if_payload[8]
        set mpc_if_color_type to mpc_if_payload[9]
        set mpc_if_compression to mpc_if_payload[10]
        set mpc_if_filter to mpc_if_payload[11]
        set mpc_if_interlace to mpc_if_payload[12]
        if mpc_if_width <= 0 then
            _mpc_fail("PNG width must be positive")
        end
        if mpc_if_height <= 0 then
            _mpc_fail("PNG height must be positive")
        end
        if mpc_if_width > PNG_MAX_CHUNK_LENGTH then
            _mpc_fail("PNG width exceeds the specification limit")
        end
        if mpc_if_height > PNG_MAX_CHUNK_LENGTH then
            _mpc_fail("PNG height exceeds the specification limit")
        end
        if not _mpc_valid_depth(mpc_if_color_type, mpc_if_bit_depth) then
            _mpc_fail("bit depth " + to_text(mpc_if_bit_depth) + " is not valid for color type " + to_text(mpc_if_color_type))
        end
        if mpc_if_compression is not 0 then
            _mpc_fail("unsupported PNG compression method " + to_text(mpc_if_compression))
        end
        if mpc_if_filter is not 0 then
            _mpc_fail("unsupported PNG filter method " + to_text(mpc_if_filter))
        end
        if mpc_if_interlace is not 0 and mpc_if_interlace is not 1 then
            _mpc_fail("unsupported PNG interlace method " + to_text(mpc_if_interlace))
        end
        give back {width: mpc_if_width, height: mpc_if_height, bit_depth: mpc_if_bit_depth, color_type: mpc_if_color_type, compression: mpc_if_compression, filter: mpc_if_filter, interlace: mpc_if_interlace, channels: _mpc_channels(mpc_if_color_type)}
    end
    to parse_png_header(value, verify_crc)
        set mpc_h_verify to _mpc_wants_crc(verify_crc)
        set mpc_h_probe to _mpc_prefix(value, PNG_SIGNATURE_SIZE + PNG_CHUNK_HEADER_SIZE, "PNG data")
        if length(mpc_h_probe) < PNG_SIGNATURE_SIZE then
            _mpc_fail("PNG signature requires eight bytes")
        end
        if not _mpc_signature_matches(mpc_h_probe) then
            _mpc_fail("invalid PNG signature")
        end
        if length(mpc_h_probe) < PNG_SIGNATURE_SIZE + PNG_CHUNK_HEADER_SIZE then
            _mpc_fail("PNG IHDR chunk is truncated")
        end
        set mpc_h_length to _mpc_u32be(mpc_h_probe, PNG_SIGNATURE_SIZE, "chunk length")
        if mpc_h_length > PNG_MAX_CHUNK_LENGTH then
            _mpc_fail("chunk length " + to_text(mpc_h_length) + " exceeds the PNG limit")
        end
        if mpc_h_length is not PNG_IHDR_SIZE then
            _mpc_fail("IHDR chunk must be 13 bytes, found " + to_text(mpc_h_length))
        end
        set mpc_h_need to PNG_SIGNATURE_SIZE + PNG_CHUNK_HEADER_SIZE + PNG_IHDR_SIZE + PNG_CHUNK_CRC_SIZE
        set mpc_h_data to _mpc_prefix(value, mpc_h_need, "PNG data")
        if length(mpc_h_data) < mpc_h_need then
            _mpc_fail("PNG IHDR chunk is truncated")
        end
        set mpc_h_chunk to _mpc_decode_normalized(mpc_h_data, PNG_SIGNATURE_SIZE, mpc_h_verify)
        if mpc_h_chunk.type is not "IHDR" then
            _mpc_fail("first PNG chunk must be IHDR, found '" + mpc_h_chunk.type + "'")
        end
        set mpc_h_fields to _mpc_ihdr_fields(mpc_h_chunk)
        if mpc_h_verify is yes and mpc_h_chunk.crc_ok is no then
            _mpc_fail("IHDR chunk CRC mismatch")
        end
        give back {signature: "PNG", magic: PNG_SIGNATURE, signature_bytes: PNG_SIGNATURE, width: mpc_h_fields.width, height: mpc_h_fields.height, bit_depth: mpc_h_fields.bit_depth, color_type: mpc_h_fields.color_type, color_type_name: _mpc_color_type_name(mpc_h_fields.color_type), channels: mpc_h_fields.channels, bits_per_pixel: mpc_h_fields.channels * mpc_h_fields.bit_depth, compression: mpc_h_fields.compression, compression_name: "deflate", filter: mpc_h_fields.filter, filter_name: "adaptive", interlace: mpc_h_fields.interlace, interlace_name: _mpc_interlace_name(mpc_h_fields.interlace), chunk_length: mpc_h_chunk.length, chunk_type: mpc_h_chunk.type, crc: mpc_h_chunk.crc, crc_ok: mpc_h_chunk.crc_ok, data_offset: mpc_h_chunk.data_offset, header_size: mpc_h_chunk.next, offset: mpc_h_chunk.next, next: mpc_h_chunk.next, chunk: mpc_h_chunk}
    end
    to read_png_chunks(value, verify_crc)
        set mpc_r_data to _mpc_bytes(value, "PNG data")
        if length(mpc_r_data) < PNG_SIGNATURE_SIZE then
            _mpc_fail("PNG signature requires eight bytes")
        end
        if not _mpc_signature_matches(mpc_r_data) then
            _mpc_fail("invalid PNG signature")
        end
        set mpc_r_verify to _mpc_wants_crc(verify_crc)
        set mpc_r_chunks to []
        set mpc_r_offset to PNG_SIGNATURE_SIZE
        set mpc_r_saw_ihdr to no
        set mpc_r_saw_iend to no
        set mpc_r_saw_plte to no
        set mpc_r_saw_trns to no
        set mpc_r_plte_entries to 0
        set mpc_r_saw_idat to no
        set mpc_r_saw_idat_data to no
        set mpc_r_idat_closed to no
        set mpc_r_color_type to -1
        set mpc_r_bit_depth to -1
        while mpc_r_offset < length(mpc_r_data)
            set mpc_r_chunk to _mpc_decode_normalized(mpc_r_data, mpc_r_offset, mpc_r_verify)
            if mpc_r_verify is yes and mpc_r_chunk.crc_ok is no then
                _mpc_fail("chunk '" + mpc_r_chunk.type + "' at byte " + to_text(mpc_r_offset) + " has a CRC mismatch")
            end
            if length(mpc_r_chunks) is 0 then
                if mpc_r_chunk.type is not "IHDR" then
                    _mpc_fail("first PNG chunk must be IHDR, found '" + mpc_r_chunk.type + "'")
                end
                set mpc_r_fields to _mpc_ihdr_fields(mpc_r_chunk)
                set mpc_r_color_type to mpc_r_fields.color_type
                set mpc_r_bit_depth to mpc_r_fields.bit_depth
                set mpc_r_saw_ihdr to yes
            else if mpc_r_chunk.type is "IHDR" then
                _mpc_fail("PNG contains more than one IHDR chunk")
            end
            if mpc_r_chunk.critical is yes and not _mpc_is_known_critical(mpc_r_chunk.type) then
                _mpc_fail("unknown critical chunk '" + mpc_r_chunk.type + "' at byte " + to_text(mpc_r_offset))
            end
            if mpc_r_chunk.type is "PLTE" then
                if mpc_r_saw_plte is yes then
                    _mpc_fail("PNG contains more than one PLTE chunk")
                end
                if mpc_r_saw_idat is yes then
                    _mpc_fail("PLTE chunk must appear before IDAT")
                end
                if mpc_r_saw_trns is yes then
                    _mpc_fail("PLTE chunk must appear before tRNS")
                end
                if mpc_r_chunk.length % 3 is not 0 then
                    _mpc_fail("PLTE chunk length must be a multiple of 3")
                end
                if mpc_r_chunk.length < 3 or mpc_r_chunk.length > 768 then
                    _mpc_fail("PLTE chunk must contain between 1 and 256 palette entries")
                end
                if mpc_r_color_type is 0 or mpc_r_color_type is 4 then
                    _mpc_fail("PLTE chunk is not allowed for grayscale PNG images")
                end
                if mpc_r_color_type is 3 then
                    set mpc_r_plte_limit to 1
                    set mpc_r_plte_step to 0
                    while mpc_r_plte_step < mpc_r_bit_depth
                        set mpc_r_plte_limit to mpc_r_plte_limit * 2
                        set mpc_r_plte_step to mpc_r_plte_step + 1
                    end
                    if math.floor(mpc_r_chunk.length / 3) > mpc_r_plte_limit then
                        _mpc_fail("PLTE chunk has more entries than the indexed bit depth allows")
                    end
                end
                set mpc_r_plte_entries to math.floor(mpc_r_chunk.length / 3)
                set mpc_r_saw_plte to yes
            end
            if mpc_r_chunk.type is "tRNS" then
                if mpc_r_saw_trns is yes then
                    _mpc_fail("PNG contains more than one tRNS chunk")
                end
                if mpc_r_saw_idat is yes then
                    _mpc_fail("tRNS chunk must appear before IDAT")
                end
                if mpc_r_color_type is 4 or mpc_r_color_type is 6 then
                    _mpc_fail("tRNS chunk is not allowed for images with an alpha channel")
                end
                if mpc_r_color_type is 3 then
                    if mpc_r_saw_plte is no then
                        _mpc_fail("indexed PNG requires a PLTE chunk before tRNS")
                    end
                    if mpc_r_chunk.length < 1 or mpc_r_chunk.length > mpc_r_plte_entries then
                        _mpc_fail("tRNS chunk for an indexed PNG must contain between 1 and " + to_text(mpc_r_plte_entries) + " entries")
                    end
                else if mpc_r_color_type is 0 then
                    if mpc_r_chunk.length is not 2 then
                        _mpc_fail("tRNS chunk for grayscale PNG must be 2 bytes, found " + to_text(mpc_r_chunk.length))
                    end
                    set mpc_r_trns_gray to mpc_r_chunk.data[0] * 256 + mpc_r_chunk.data[1]
                    if mpc_r_trns_gray > _mpc_sample_max(mpc_r_bit_depth) then
                        _mpc_fail("tRNS grayscale sample " + to_text(mpc_r_trns_gray) + " exceeds bit depth " + to_text(mpc_r_bit_depth))
                    end
                else if mpc_r_color_type is 2 then
                    if mpc_r_chunk.length is not 6 then
                        _mpc_fail("tRNS chunk for truecolor PNG must be 6 bytes, found " + to_text(mpc_r_chunk.length))
                    end
                    set mpc_r_trns_red to mpc_r_chunk.data[0] * 256 + mpc_r_chunk.data[1]
                    set mpc_r_trns_green to mpc_r_chunk.data[2] * 256 + mpc_r_chunk.data[3]
                    set mpc_r_trns_blue to mpc_r_chunk.data[4] * 256 + mpc_r_chunk.data[5]
                    set mpc_r_trns_limit to _mpc_sample_max(mpc_r_bit_depth)
                    if mpc_r_trns_red > mpc_r_trns_limit or mpc_r_trns_green > mpc_r_trns_limit or mpc_r_trns_blue > mpc_r_trns_limit then
                        _mpc_fail("tRNS truecolor sample exceeds bit depth " + to_text(mpc_r_bit_depth))
                    end
                end
                set mpc_r_saw_trns to yes
            end
            if mpc_r_chunk.type is "IDAT" then
                if mpc_r_color_type is 3 and mpc_r_saw_plte is no then
                    _mpc_fail("indexed PNG requires a PLTE chunk before IDAT")
                end
                if mpc_r_idat_closed is yes then
                    _mpc_fail("IDAT chunks must be consecutive")
                end
                if mpc_r_chunk.length > 0 then
                    set mpc_r_saw_idat_data to yes
                end
                set mpc_r_saw_idat to yes
            else if mpc_r_saw_idat is yes and mpc_r_chunk.type is not "IEND" then
                set mpc_r_idat_closed to yes
            end
            if mpc_r_chunk.type is "IEND" then
                if mpc_r_chunk.length is not 0 then
                    _mpc_fail("IEND chunk must be empty")
                end
                if mpc_r_color_type is 3 and mpc_r_saw_plte is no then
                    _mpc_fail("indexed PNG requires a PLTE chunk")
                end
                set mpc_r_saw_iend to yes
                append("mpc_r_chunks", mpc_r_chunk)
                break
            end
            append("mpc_r_chunks", mpc_r_chunk)
            set mpc_r_offset to mpc_r_chunk.next
        end
        if mpc_r_saw_ihdr is no then
            _mpc_fail("PNG has no IHDR chunk")
        end
        if mpc_r_saw_iend is no then
            _mpc_fail("PNG is missing the IEND chunk")
        end
        if mpc_r_saw_idat is no then
            _mpc_fail("PNG has no IDAT chunk")
        end
        if mpc_r_saw_idat_data is no then
            _mpc_fail("PNG IDAT chunks contain no image data")
        end
        give back mpc_r_chunks
    end
    export parse_png_header, decode_png_chunk, read_png_chunks, chunk_type, is_png_signature, png_crc32
end
