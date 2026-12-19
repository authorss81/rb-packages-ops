// media_exif_orient - pure Redblue EXIF orientation reader.
//
// The parser accepts either raw TIFF data or a JPEG APP1 payload that starts
// with the six-byte "Exif\0\0" identifier followed by a TIFF header. Both
// little-endian ("II") and big-endian ("MM") TIFF headers are supported.
//
// Every TIFF offset is interpreted relative to the start of the TIFF header,
// and every IFD offset, entry count, inline value, and external value range is
// bounds-checked against the supplied buffer before any byte is read. A
// missing orientation tag means the default value 1; a present orientation
// value outside 1 through 8 is rejected as invalid. The eight transforms follow
// the EXIF orientation definitions used by the TIFF 6.0 and Exif 2.32
// specifications.
module media_exif_orient
    constant MEO_TAG_ORIENTATION to 274
    constant MEO_TIFF_MAGIC to 42
    constant MEO_TYPE_BYTE to 1
    constant MEO_TYPE_ASCII to 2
    constant MEO_TYPE_SHORT to 3
    constant MEO_TYPE_LONG to 4
    constant MEO_TYPE_RATIONAL to 5
    constant MEO_TYPE_SBYTE to 6
    constant MEO_TYPE_UNDEFINED to 7
    constant MEO_TYPE_SSHORT to 8
    constant MEO_TYPE_SLONG to 9
    constant MEO_TYPE_SRATIONAL to 10
    constant MEO_TYPE_FLOAT to 11
    constant MEO_TYPE_DOUBLE to 12
    to _meo_fail(reason)
        assert(no, "media_exif_orient: " + reason)
        give back nothing
    end
    to _meo_is_whole(value)
        if not is_number(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        give back yes
    end
    to _meo_is_byte(value)
        if not _meo_is_whole(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end
    to _meo_is_orientation_value(value)
        if not _meo_is_whole(value) then
            give back no
        end
        if value < 1 or value > 8 then
            give back no
        end
        give back yes
    end
    to _meo_bytes(value, label)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _meo_fail(label + " must be text or a list of byte values")
        end
        set meo_b_out to []
        set meo_b_index to 0
        while meo_b_index < length(value)
            set meo_b_item to value[meo_b_index]
            if not _meo_is_byte(meo_b_item) then
                _meo_fail("byte at index " + to_text(meo_b_index) + " must be a whole number from 0 to 255")
            end
            set meo_b_out to push(meo_b_out, meo_b_item)
            set meo_b_index to meo_b_index + 1
        end
        give back meo_b_out
    end
    to _meo_read_u8(data, index, label)
        if index < 0 or index + 1 > length(data) then
            _meo_fail(label + " is truncated at byte " + to_text(index))
        end
        give back data[index]
    end
    to _meo_read_u16(data, index, little, label)
        if index < 0 or index + 2 > length(data) then
            _meo_fail(label + " is truncated at byte " + to_text(index))
        end
        if little then
            give back data[index] + data[index + 1] * 256
        end
        give back data[index] * 256 + data[index + 1]
    end
    to _meo_read_u32(data, index, little, label)
        if index < 0 or index + 4 > length(data) then
            _meo_fail(label + " is truncated at byte " + to_text(index))
        end
        if little then
            give back data[index] + data[index + 1] * 256 + data[index + 2] * 65536 + data[index + 3] * 16777216
        end
        give back data[index] * 16777216 + data[index + 1] * 65536 + data[index + 2] * 256 + data[index + 3]
    end
    to _meo_read_s8(data, index, label)
        set meo_s8_value to _meo_read_u8(data, index, label)
        if meo_s8_value >= 128 then
            give back meo_s8_value - 256
        end
        give back meo_s8_value
    end
    to _meo_read_s16(data, index, little, label)
        set meo_s16_value to _meo_read_u16(data, index, little, label)
        if meo_s16_value >= 32768 then
            give back meo_s16_value - 65536
        end
        give back meo_s16_value
    end
    to _meo_read_s32(data, index, little, label)
        set meo_s32_value to _meo_read_u32(data, index, little, label)
        if meo_s32_value >= 2147483648 then
            give back meo_s32_value - 4294967296
        end
        give back meo_s32_value
    end
    to _meo_type_size(field_type)
        if field_type is MEO_TYPE_BYTE then
            give back 1
        end
        if field_type is MEO_TYPE_ASCII then
            give back 1
        end
        if field_type is MEO_TYPE_SHORT then
            give back 2
        end
        if field_type is MEO_TYPE_LONG then
            give back 4
        end
        if field_type is MEO_TYPE_RATIONAL then
            give back 8
        end
        if field_type is MEO_TYPE_SBYTE then
            give back 1
        end
        if field_type is MEO_TYPE_UNDEFINED then
            give back 1
        end
        if field_type is MEO_TYPE_SSHORT then
            give back 2
        end
        if field_type is MEO_TYPE_SLONG then
            give back 4
        end
        if field_type is MEO_TYPE_SRATIONAL then
            give back 8
        end
        if field_type is MEO_TYPE_FLOAT then
            give back 4
        end
        if field_type is MEO_TYPE_DOUBLE then
            give back 8
        end
        give back 0
    end
    to _meo_type_name(field_type)
        if field_type is MEO_TYPE_BYTE then
            give back "BYTE"
        end
        if field_type is MEO_TYPE_ASCII then
            give back "ASCII"
        end
        if field_type is MEO_TYPE_SHORT then
            give back "SHORT"
        end
        if field_type is MEO_TYPE_LONG then
            give back "LONG"
        end
        if field_type is MEO_TYPE_RATIONAL then
            give back "RATIONAL"
        end
        if field_type is MEO_TYPE_SBYTE then
            give back "SBYTE"
        end
        if field_type is MEO_TYPE_UNDEFINED then
            give back "UNDEFINED"
        end
        if field_type is MEO_TYPE_SSHORT then
            give back "SSHORT"
        end
        if field_type is MEO_TYPE_SLONG then
            give back "SLONG"
        end
        if field_type is MEO_TYPE_SRATIONAL then
            give back "SRATIONAL"
        end
        if field_type is MEO_TYPE_FLOAT then
            give back "FLOAT"
        end
        if field_type is MEO_TYPE_DOUBLE then
            give back "DOUBLE"
        end
        give back "UNKNOWN"
    end
    to _meo_decode_values(data, start, field_type, count, little)
        set meo_dv_out to []
        set meo_dv_index to 0
        if field_type is MEO_TYPE_BYTE or field_type is MEO_TYPE_ASCII or field_type is MEO_TYPE_UNDEFINED then
            while meo_dv_index < count
                set meo_dv_out to push(meo_dv_out, _meo_read_u8(data, start + meo_dv_index, "IFD inline byte"))
                set meo_dv_index to meo_dv_index + 1
            end
            give back meo_dv_out
        end
        if field_type is MEO_TYPE_SBYTE then
            while meo_dv_index < count
                set meo_dv_out to push(meo_dv_out, _meo_read_s8(data, start + meo_dv_index, "IFD inline sbyte"))
                set meo_dv_index to meo_dv_index + 1
            end
            give back meo_dv_out
        end
        if field_type is MEO_TYPE_SHORT then
            while meo_dv_index < count
                set meo_dv_out to push(meo_dv_out, _meo_read_u16(data, start + meo_dv_index * 2, little, "IFD short value"))
                set meo_dv_index to meo_dv_index + 1
            end
            give back meo_dv_out
        end
        if field_type is MEO_TYPE_SSHORT then
            while meo_dv_index < count
                set meo_dv_out to push(meo_dv_out, _meo_read_s16(data, start + meo_dv_index * 2, little, "IFD sshort value"))
                set meo_dv_index to meo_dv_index + 1
            end
            give back meo_dv_out
        end
        if field_type is MEO_TYPE_LONG then
            while meo_dv_index < count
                set meo_dv_out to push(meo_dv_out, _meo_read_u32(data, start + meo_dv_index * 4, little, "IFD long value"))
                set meo_dv_index to meo_dv_index + 1
            end
            give back meo_dv_out
        end
        if field_type is MEO_TYPE_SLONG then
            while meo_dv_index < count
                set meo_dv_out to push(meo_dv_out, _meo_read_s32(data, start + meo_dv_index * 4, little, "IFD slong value"))
                set meo_dv_index to meo_dv_index + 1
            end
            give back meo_dv_out
        end
        if field_type is MEO_TYPE_RATIONAL or field_type is MEO_TYPE_SRATIONAL then
            while meo_dv_index < count
                set meo_dv_offset to start + meo_dv_index * 8
                if field_type is MEO_TYPE_RATIONAL then
                    set meo_dv_numerator to _meo_read_u32(data, meo_dv_offset, little, "IFD rational numerator")
                    set meo_dv_denominator to _meo_read_u32(data, meo_dv_offset + 4, little, "IFD rational denominator")
                else
                    set meo_dv_numerator to _meo_read_s32(data, meo_dv_offset, little, "IFD srational numerator")
                    set meo_dv_denominator to _meo_read_s32(data, meo_dv_offset + 4, little, "IFD srational denominator")
                end
                set meo_dv_out to push(meo_dv_out, {numerator: meo_dv_numerator, denominator: meo_dv_denominator})
                set meo_dv_index to meo_dv_index + 1
            end
            give back meo_dv_out
        end
        if field_type is MEO_TYPE_FLOAT or field_type is MEO_TYPE_DOUBLE then
            set meo_dv_width to 4
            if field_type is MEO_TYPE_DOUBLE then
                set meo_dv_width to 8
            end
            while meo_dv_index < count
                set meo_dv_chunk to []
                set meo_dv_byte to 0
                while meo_dv_byte < meo_dv_width
                    set meo_dv_chunk to push(meo_dv_chunk, _meo_read_u8(data, start + meo_dv_index * meo_dv_width + meo_dv_byte, "IFD floating value"))
                    set meo_dv_byte to meo_dv_byte + 1
                end
                set meo_dv_out to push(meo_dv_out, meo_dv_chunk)
                set meo_dv_index to meo_dv_index + 1
            end
            give back meo_dv_out
        end
        give back meo_dv_out
    end
    to _meo_has_exif_prefix(data)
        if length(data) < 6 then
            give back no
        end
        if data[0] is 69 and data[1] is 120 and data[2] is 105 and data[3] is 102 and data[4] is 0 and data[5] is 0 then
            give back yes
        end
        give back no
    end
    to _meo_tiff_start(data)
        if _meo_has_exif_prefix(data) then
            give back 6
        end
        give back 0
    end
    to _meo_header(value)
        if is_record(value) then
            if "tiff_start" is in keys(value) and ("little_endian" is in keys(value) or "byte_order" is in keys(value)) then
                give back value
            end
            _meo_fail("header record must contain tiff_start and byte-order fields")
        end
        give back parse_tiff_header(value)
    end
    to parse_tiff_header(value)
        if is_record(value) then
            if "tiff_start" is in keys(value) and ("little_endian" is in keys(value) or "byte_order" is in keys(value)) then
                give back value
            end
        end
        set meo_h_data to _meo_bytes(value, "data")
        set meo_h_start to _meo_tiff_start(meo_h_data)
        if length(meo_h_data) < meo_h_start + 8 then
            _meo_fail("TIFF header is truncated; need at least " + to_text(meo_h_start + 8) + " bytes")
        end
        set meo_h_b0 to meo_h_data[meo_h_start]
        set meo_h_b1 to meo_h_data[meo_h_start + 1]
        set meo_h_little to nothing
        set meo_h_order to ""
        set meo_h_mark to ""
        if meo_h_b0 is 73 and meo_h_b1 is 73 then
            set meo_h_little to yes
            set meo_h_order to "little"
            set meo_h_mark to "II"
        else if meo_h_b0 is 77 and meo_h_b1 is 77 then
            set meo_h_little to no
            set meo_h_order to "big"
            set meo_h_mark to "MM"
        else
            _meo_fail("invalid TIFF byte-order mark; expected II or MM")
        end
        set meo_h_magic to _meo_read_u16(meo_h_data, meo_h_start + 2, meo_h_little, "TIFF magic")
        if meo_h_magic is not MEO_TIFF_MAGIC then
            _meo_fail("invalid TIFF magic " + to_text(meo_h_magic) + "; expected 42")
        end
        set meo_h_ifd to _meo_read_u32(meo_h_data, meo_h_start + 4, meo_h_little, "first IFD offset")
        set meo_h_available to length(meo_h_data) - meo_h_start
        if meo_h_ifd is not 0 then
            if meo_h_ifd < 8 then
                _meo_fail("first IFD offset " + to_text(meo_h_ifd) + " points inside the TIFF header")
            end
            if meo_h_ifd + 2 > meo_h_available then
                _meo_fail("first IFD offset " + to_text(meo_h_ifd) + " is outside the TIFF data")
            end
        end
        set meo_h_prefix to _meo_has_exif_prefix(meo_h_data)
        give back {byte_order: meo_h_order, endian: meo_h_order, endianness: meo_h_order, byte_order_mark: meo_h_mark, little_endian: meo_h_little, magic: meo_h_magic, ifd_offset: meo_h_ifd, first_ifd_offset: meo_h_ifd, ifd0_offset: meo_h_ifd, tiff_start: meo_h_start, tiff_offset: meo_h_start, exif_start: meo_h_start, header_size: 8, has_exif_prefix: meo_h_prefix, exif_prefix: meo_h_prefix, app1: meo_h_prefix, length: length(meo_h_data), available: meo_h_available}
    end
    to _meo_ifd_bounds(data, header, ifd_offset)
        if not _meo_is_whole(ifd_offset) then
            _meo_fail("IFD offset must be a whole number")
        end
        if ifd_offset < 0 then
            _meo_fail("IFD offset must not be negative")
        end
        set meo_ib_start to header.tiff_start
        set meo_ib_available to length(data) - meo_ib_start
        if ifd_offset + 2 > meo_ib_available then
            _meo_fail("IFD offset " + to_text(ifd_offset) + " is outside the TIFF data")
        end
        set meo_ib_count to _meo_read_u16(data, meo_ib_start + ifd_offset, header.little_endian, "IFD entry count")
        set meo_ib_end to ifd_offset + 2 + meo_ib_count * 12
        if meo_ib_end > meo_ib_available then
            _meo_fail("IFD entry count " + to_text(meo_ib_count) + " exceeds the TIFF data")
        end
        give back {start: meo_ib_start, available: meo_ib_available, count: meo_ib_count, table_end: meo_ib_end}
    end
    to read_ifd_entry(value, ifd_offset, index, maybe_header)
        set meo_e_data to _meo_bytes(value, "data")
        set meo_e_header to nothing
        set meo_e_offset to ifd_offset
        set meo_e_index to index
        if is_record(ifd_offset) then
            set meo_e_header to ifd_offset
            if maybe_header is nothing then
                set meo_e_offset to meo_e_header.ifd_offset
                set meo_e_index to index
            else
                set meo_e_offset to index
                set meo_e_index to maybe_header
            end
        else if is_record(maybe_header) then
            set meo_e_header to maybe_header
        end
        if meo_e_header is nothing then
            set meo_e_header to parse_tiff_header(meo_e_data)
        end
        if meo_e_offset is nothing then
            set meo_e_offset to meo_e_header.ifd_offset
        end
        if not _meo_is_whole(meo_e_offset) then
            _meo_fail("IFD offset must be a whole number")
        end
        if not _meo_is_whole(meo_e_index) then
            _meo_fail("IFD entry index must be a whole number")
        end
        if meo_e_index < 0 then
            _meo_fail("IFD entry index must not be negative")
        end
        set meo_e_bounds to _meo_ifd_bounds(meo_e_data, meo_e_header, meo_e_offset)
        if meo_e_index >= meo_e_bounds.count then
            _meo_fail("IFD entry index " + to_text(meo_e_index) + " is outside the entry count " + to_text(meo_e_bounds.count))
        end
        set meo_e_entry_offset to meo_e_offset + 2 + meo_e_index * 12
        set meo_e_entry_abs to meo_e_header.tiff_start + meo_e_entry_offset
        set meo_e_tag to _meo_read_u16(meo_e_data, meo_e_entry_abs, meo_e_header.little_endian, "IFD entry tag")
        set meo_e_type to _meo_read_u16(meo_e_data, meo_e_entry_abs + 2, meo_e_header.little_endian, "IFD entry type")
        set meo_e_count to _meo_read_u32(meo_e_data, meo_e_entry_abs + 4, meo_e_header.little_endian, "IFD entry count")
        set meo_e_size to _meo_type_size(meo_e_type)
        if meo_e_size is 0 then
            _meo_fail("unsupported TIFF field type " + to_text(meo_e_type) + " for tag " + to_text(meo_e_tag))
        end
        set meo_e_total to meo_e_count * meo_e_size
        set meo_e_field_abs to meo_e_entry_abs + 8
        set meo_e_inline to yes
        set meo_e_value_offset to 0
        set meo_e_value_abs to meo_e_field_abs
        if meo_e_total > 4 then
            set meo_e_inline to no
            set meo_e_value_offset to _meo_read_u32(meo_e_data, meo_e_field_abs, meo_e_header.little_endian, "IFD value offset")
            if meo_e_value_offset + meo_e_total > meo_e_bounds.available then
                _meo_fail("tag " + to_text(meo_e_tag) + " value at offset " + to_text(meo_e_value_offset) + " with " + to_text(meo_e_total) + " bytes exceeds the TIFF data")
            end
            set meo_e_value_abs to meo_e_header.tiff_start + meo_e_value_offset
        end
        set meo_e_values to _meo_decode_values(meo_e_data, meo_e_value_abs, meo_e_type, meo_e_count, meo_e_header.little_endian)
        set meo_e_first to nothing
        if length(meo_e_values) > 0 then
            set meo_e_first to meo_e_values[0]
        end
        give back {tag: meo_e_tag, tag_id: meo_e_tag, type: meo_e_type, type_id: meo_e_type, type_name: _meo_type_name(meo_e_type), count: meo_e_count, value_count: meo_e_count, value: meo_e_first, values: meo_e_values, inline: meo_e_inline, entry_offset: meo_e_entry_offset, entry_index: meo_e_index, field_offset: meo_e_field_abs - meo_e_header.tiff_start, value_offset: meo_e_value_offset, data_offset: meo_e_value_offset, byte_order: meo_e_header.byte_order}
    end
    to find_orientation(value, fallback)
        set meo_f_data to _meo_bytes(value, "data")
        set meo_f_header to parse_tiff_header(meo_f_data)
        if meo_f_header.ifd_offset is 0 then
            if fallback is nothing then
                give back 1
            end
            give back fallback
        end
        set meo_f_bounds to _meo_ifd_bounds(meo_f_data, meo_f_header, meo_f_header.ifd_offset)
        if meo_f_bounds.table_end + 4 > meo_f_bounds.available then
            _meo_fail("IFD next-offset field is truncated")
        end
        set meo_f_index to 0
        set meo_f_found to nothing
        while meo_f_index < meo_f_bounds.count
            set meo_f_tag_abs to meo_f_header.tiff_start + meo_f_header.ifd_offset + 2 + meo_f_index * 12
            set meo_f_tag to _meo_read_u16(meo_f_data, meo_f_tag_abs, meo_f_header.little_endian, "IFD entry tag")
            if meo_f_tag is MEO_TAG_ORIENTATION then
                set meo_f_entry to read_ifd_entry(meo_f_data, meo_f_header, meo_f_header.ifd_offset, meo_f_index)
                if meo_f_entry.type is not MEO_TYPE_SHORT and meo_f_entry.type is not MEO_TYPE_LONG then
                    _meo_fail("orientation tag must use SHORT or LONG type")
                end
                if meo_f_entry.count < 1 then
                    _meo_fail("orientation tag has no value")
                end
                set meo_f_found to meo_f_entry.values[0]
                break
            end
            set meo_f_index to meo_f_index + 1
        end
        if meo_f_found is nothing then
            if fallback is nothing then
                give back 1
            end
            give back fallback
        end
        if not _meo_is_whole(meo_f_found) then
            _meo_fail("orientation value must be a whole number")
        end
        if meo_f_found < 1 or meo_f_found > 8 then
            if fallback is not nothing then
                give back fallback
            end
            _meo_fail("invalid EXIF orientation value " + to_text(meo_f_found) + "; expected 1 through 8")
        end
        give back meo_f_found
    end
    to _meo_dimension(value, label)
        if not _meo_is_whole(value) then
            _meo_fail(label + " must be a whole number")
        end
        if value < 0 then
            _meo_fail(label + " must not be negative")
        end
        give back value
    end
    to _meo_orientation_number(value)
        if not _meo_is_whole(value) then
            _meo_fail("orientation must be a whole number")
        end
        if value < 1 or value > 8 then
            _meo_fail("invalid EXIF orientation value " + to_text(value) + "; expected 1 through 8")
        end
        give back value
    end
    to _meo_transform_info(orientation)
        if orientation is 1 then
            give back {name: "normal", description: "no transform", rotate_degrees: 0, flip_horizontal: no, flip_vertical: no, transpose: no, transverse: no, swap_dimensions: no}
        end
        if orientation is 2 then
            give back {name: "flip_horizontal", description: "mirror horizontally", rotate_degrees: 0, flip_horizontal: yes, flip_vertical: no, transpose: no, transverse: no, swap_dimensions: no}
        end
        if orientation is 3 then
            give back {name: "rotate_180", description: "rotate 180 degrees", rotate_degrees: 180, flip_horizontal: no, flip_vertical: no, transpose: no, transverse: no, swap_dimensions: no}
        end
        if orientation is 4 then
            give back {name: "flip_vertical", description: "mirror vertically", rotate_degrees: 0, flip_horizontal: no, flip_vertical: yes, transpose: no, transverse: no, swap_dimensions: no}
        end
        if orientation is 5 then
            give back {name: "transpose", description: "mirror horizontally and rotate 270 degrees clockwise (transpose)", rotate_degrees: 270, flip_horizontal: yes, flip_vertical: no, transpose: yes, transverse: no, swap_dimensions: yes}
        end
        if orientation is 6 then
            give back {name: "rotate_90_cw", description: "rotate 90 degrees clockwise", rotate_degrees: 90, flip_horizontal: no, flip_vertical: no, transpose: no, transverse: no, swap_dimensions: yes}
        end
        if orientation is 7 then
            give back {name: "transverse", description: "mirror horizontally and rotate 90 degrees clockwise (transverse)", rotate_degrees: 90, flip_horizontal: yes, flip_vertical: no, transpose: no, transverse: yes, swap_dimensions: yes}
        end
        give back {name: "rotate_270_cw", description: "rotate 270 degrees clockwise", rotate_degrees: 270, flip_horizontal: no, flip_vertical: no, transpose: no, transverse: no, swap_dimensions: yes}
    end
    to swap_dimensions(first, second, third)
        set meo_sd_width to first
        set meo_sd_height to second
        set meo_sd_orientation to 1
        set meo_sd_orientation_first to no
        if is_record(first) then
            if not ("width" is in keys(first)) or not ("height" is in keys(first)) then
                _meo_fail("dimension record must contain width and height")
            end
            set meo_sd_width to first.width
            set meo_sd_height to first.height
            if second is not nothing then
                set meo_sd_orientation to second
            end
        else if is_record(second) then
            if _meo_is_orientation_value(first) then
                set meo_sd_orientation to first
                if not ("width" is in keys(second)) or not ("height" is in keys(second)) then
                    _meo_fail("dimension record must contain width and height")
                end
                set meo_sd_width to second.width
                set meo_sd_height to second.height
            else
                set meo_sd_width to first
                if not ("height" is in keys(second)) then
                    _meo_fail("dimension record must contain height")
                end
                set meo_sd_height to second.height
                if third is not nothing then
                    set meo_sd_orientation to third
                end
            end
        else
            if third is not nothing and _meo_is_orientation_value(first) and _meo_is_orientation_value(third) is no then
                set meo_sd_orientation_first to yes
            end
            if meo_sd_orientation_first then
                set meo_sd_orientation to first
                set meo_sd_width to second
                set meo_sd_height to third
            else
                set meo_sd_width to first
                set meo_sd_height to second
                if third is not nothing then
                    set meo_sd_orientation to third
                end
            end
        end
        set meo_sd_width to _meo_dimension(meo_sd_width, "width")
        set meo_sd_height to _meo_dimension(meo_sd_height, "height")
        set meo_sd_orientation to _meo_orientation_number(meo_sd_orientation)
        set meo_sd_swapped to no
        if meo_sd_orientation >= 5 then
            set meo_sd_swapped to yes
        end
        set meo_sd_dest_width to meo_sd_width
        set meo_sd_dest_height to meo_sd_height
        if meo_sd_swapped then
            set meo_sd_dest_width to meo_sd_height
            set meo_sd_dest_height to meo_sd_width
        end
        give back {width: meo_sd_dest_width, height: meo_sd_dest_height, destination_width: meo_sd_dest_width, destination_height: meo_sd_dest_height, source_width: meo_sd_width, source_height: meo_sd_height, orientation: meo_sd_orientation, swapped: meo_sd_swapped, swap_dimensions: meo_sd_swapped, swap_width_height: meo_sd_swapped, dimensions: [meo_sd_dest_width, meo_sd_dest_height]}
    end
    to _meo_record_dimensions(second, third)
        set meo_rd_width to nothing
        set meo_rd_height to nothing
        if is_record(second) then
            if "width" is in keys(second) then
                set meo_rd_width to second.width
            end
            if "height" is in keys(second) then
                set meo_rd_height to second.height
            end
        else
            set meo_rd_width to second
            set meo_rd_height to third
        end
        give back {width: meo_rd_width, height: meo_rd_height}
    end
    to apply_orientation(first, second, third)
        set meo_ao_data to nothing
        set meo_ao_orientation to 1
        if is_text(first) or is_list(first) then
            set meo_ao_data to first
            set meo_ao_orientation to find_orientation(meo_ao_data)
        else
            set meo_ao_orientation to first
        end
        set meo_ao_dims to _meo_record_dimensions(second, third)
        set meo_ao_width to meo_ao_dims.width
        set meo_ao_height to meo_ao_dims.height
        set meo_ao_orientation to _meo_orientation_number(meo_ao_orientation)
        set meo_ao_info to _meo_transform_info(meo_ao_orientation)
        set meo_ao_swapped to meo_ao_info.swap_dimensions
        set meo_ao_dest_width to meo_ao_width
        set meo_ao_dest_height to meo_ao_height
        if meo_ao_width is not nothing and meo_ao_height is not nothing then
            set meo_ao_width to _meo_dimension(meo_ao_width, "width")
            set meo_ao_height to _meo_dimension(meo_ao_height, "height")
            set meo_ao_dest_width to meo_ao_width
            set meo_ao_dest_height to meo_ao_height
            if meo_ao_swapped then
                set meo_ao_dest_width to meo_ao_height
                set meo_ao_dest_height to meo_ao_width
            end
        end
        give back {orientation: meo_ao_orientation, name: meo_ao_info.name, transform: meo_ao_info.name, operation: meo_ao_info.name, orientation_name: meo_ao_info.name, description: meo_ao_info.description, rotation: meo_ao_info.rotate_degrees, rotate: meo_ao_info.rotate_degrees, rotate_degrees: meo_ao_info.rotate_degrees, degrees: meo_ao_info.rotate_degrees, flip_x: meo_ao_info.flip_horizontal, flip_y: meo_ao_info.flip_vertical, flip_horizontal: meo_ao_info.flip_horizontal, flip_vertical: meo_ao_info.flip_vertical, mirror_horizontal: meo_ao_info.flip_horizontal, mirror_vertical: meo_ao_info.flip_vertical, transpose: meo_ao_info.transpose, transverse: meo_ao_info.transverse, swap_dimensions: meo_ao_swapped, swap_width_height: meo_ao_swapped, swapped: meo_ao_swapped, width: meo_ao_dest_width, height: meo_ao_dest_height, destination_width: meo_ao_dest_width, destination_height: meo_ao_dest_height, source_width: meo_ao_width, source_height: meo_ao_height, dimensions: [meo_ao_dest_width, meo_ao_dest_height]}
    end
    export all
end
