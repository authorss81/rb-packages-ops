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
    constant MEO_MAX_SAFE_INTEGER to 9007199254740991
    constant MEO_MAX_DIMENSION to 65535
    constant MEO_MAX_INPUT_BYTES to 65536
    constant MEO_MAX_DECODED_VALUES to 65536
    to _meo_fail(reason)
        set meo_fail_message to "media_exif_orient: " + reason
        // `assert(no, ...)` raises Redblue's catchable Runtime failure carrying
        // the package-prefixed message. The trailing unconditional failures are
        // defense in depth if a host compiles assertions out, so validation can
        // never fall through with a sentinel value.
        assert(no, meo_fail_message)
        // Unconditional fail-closed fallbacks if a host compiles assertions out:
        // the missing-field lookup is expected to raise with the package-prefixed
        // message, and the empty-list index guarantees a runtime failure even if
        // a permissive host returns `nothing` from the lookup. Hosts that compile
        // out assertions must therefore raise a field lookup error containing the
        // requested key (or keep assertions enabled) to preserve the documented
        // `media_exif_orient:` error-prefix guarantee; see README.md.
        set meo_abort_guard to collections.field({}, meo_fail_message)
        set meo_abort_empty to []
        give back meo_abort_empty[length(meo_abort_empty) + 1]
    end
    to _meo_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        try
            if value is not value then
                give back no
            end
            if value - value is not 0 then
                give back no
            end
            give back yes
        catch problem
            give back no
        end
    end
    to _meo_is_whole(value)
        if not _meo_is_finite_number(value) then
            give back no
        end
        if value < 0 - MEO_MAX_SAFE_INTEGER or value > MEO_MAX_SAFE_INTEGER then
            give back no
        end
        try
            if value is not math.floor(value) then
                give back no
            end
            give back yes
        catch problem
            give back no
        end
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
    to _meo_orientation_number(value)
        if not _meo_is_whole(value) then
            _meo_fail("orientation must be a finite whole number")
        end
        if value < 1 or value > 8 then
            _meo_fail("invalid EXIF orientation value " + to_text(value) + "; expected 1 through 8")
        end
        give back value
    end
    to _meo_bytes(value, label)
        if is_text(value) then
            if length(value) > MEO_MAX_INPUT_BYTES then
                _meo_fail(label + " exceeds the maximum supported input size of " + to_text(MEO_MAX_INPUT_BYTES) + " bytes")
            end
            // Encode in bounded chunks so a text input that passes the
            // character-count precheck cannot allocate up to four times the
            // byte cap before the post-encode size check runs.
            set meo_b_text_bytes to []
            set meo_b_text_index to 0
            set meo_b_text_length to length(value)
            while meo_b_text_index < meo_b_text_length
                set meo_b_chunk_size to meo_b_text_length - meo_b_text_index
                if meo_b_chunk_size > 4096 then
                    set meo_b_chunk_size to 4096
                end
                set meo_b_chunk to text.slice(value, meo_b_text_index, meo_b_chunk_size)
                set meo_b_chunk_bytes to nothing
                try
                    set meo_b_chunk_bytes to bytes.from_text(meo_b_chunk)
                catch problem
                    _meo_fail(label + " text could not be encoded as bytes")
                end
                if not is_list(meo_b_chunk_bytes) then
                    _meo_fail(label + " text could not be encoded as bytes")
                end
                if length(meo_b_text_bytes) + length(meo_b_chunk_bytes) > MEO_MAX_INPUT_BYTES then
                    _meo_fail(label + " exceeds the maximum supported input size of " + to_text(MEO_MAX_INPUT_BYTES) + " bytes")
                end
                set meo_b_chunk_index to 0
                while meo_b_chunk_index < length(meo_b_chunk_bytes)
                    set meo_b_text_bytes to push(meo_b_text_bytes, meo_b_chunk_bytes[meo_b_chunk_index])
                    set meo_b_chunk_index to meo_b_chunk_index + 1
                end
                set meo_b_text_index to meo_b_text_index + meo_b_chunk_size
            end
            set value to meo_b_text_bytes
        end
        if not is_list(value) then
            _meo_fail(label + " must be text or a list of byte values")
        end
        if length(value) > MEO_MAX_INPUT_BYTES then
            _meo_fail(label + " exceeds the maximum supported input size of " + to_text(MEO_MAX_INPUT_BYTES) + " bytes")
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
        give back 0
    end
    to _meo_structural_type_size(field_type)
        if field_type is MEO_TYPE_FLOAT then
            give back 4
        end
        if field_type is MEO_TYPE_DOUBLE then
            give back 8
        end
        give back _meo_type_size(field_type)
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
        if not _meo_is_whole(count) then
            _meo_fail("IFD value count must be a finite whole number")
        end
        if count < 0 or count > MEO_MAX_DECODED_VALUES then
            _meo_fail("IFD value count " + to_text(count) + " exceeds the maximum supported decode budget of " + to_text(MEO_MAX_DECODED_VALUES))
        end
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
                if meo_dv_denominator is 0 then
                    if field_type is MEO_TYPE_RATIONAL then
                        _meo_fail("RATIONAL denominator must not be zero")
                    end
                    _meo_fail("SRATIONAL denominator must not be zero")
                end
                set meo_dv_out to push(meo_dv_out, {numerator: meo_dv_numerator, denominator: meo_dv_denominator})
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
    to _meo_header_record(value)
        if not is_record(value) then
            _meo_fail("header must be a record")
        end
        set meo_hr_keys to keys(value)
        if not ("tiff_start" is in meo_hr_keys) then
            _meo_fail("header record must contain tiff_start")
        end
        if not ("ifd_offset" is in meo_hr_keys) then
            _meo_fail("header record must contain ifd_offset")
        end
        if not ("little_endian" is in meo_hr_keys) and not ("byte_order" is in meo_hr_keys) and not ("endian" is in meo_hr_keys) and not ("endianness" is in meo_hr_keys) then
            _meo_fail("header record must contain an endianness field such as little_endian or byte_order")
        end
        set meo_hr_start to value.tiff_start
        if not _meo_is_whole(meo_hr_start) then
            _meo_fail("header record tiff_start must be a finite whole number")
        end
        if meo_hr_start < 0 then
            _meo_fail("header record tiff_start must not be negative")
        end
        if meo_hr_start is 0 then
            // Explicitly normalize signed zero offsets to canonical zero.
            set meo_hr_start to 0
        end
        if meo_hr_start is not 0 and meo_hr_start is not 6 then
            _meo_fail("header tiff_start is outside the data; header record tiff_start must be 0 or 6")
        end
        set meo_hr_ifd to value.ifd_offset
        if not _meo_is_whole(meo_hr_ifd) then
            _meo_fail("header record ifd_offset must be a finite whole number")
        end
        if meo_hr_ifd < 0 then
            _meo_fail("header record ifd_offset must not be negative")
        end
        if meo_hr_ifd is 0 then
            // Explicitly normalize signed zero offsets to canonical zero.
            set meo_hr_ifd to 0
        end
        if meo_hr_ifd > 4294967295 then
            _meo_fail("header record ifd_offset must not exceed 4294967295")
        end
        if meo_hr_ifd is not 0 and meo_hr_ifd < 8 then
            _meo_fail("header record ifd_offset " + to_text(meo_hr_ifd) + " points inside the TIFF header")
        end
        set meo_hr_order to nothing
        set meo_hr_order_source to ""
        if "little_endian" is in meo_hr_keys then
            if value.little_endian is not yes and value.little_endian is not no then
                _meo_fail("header record little_endian must be yes or no")
            end
            if value.little_endian then
                set meo_hr_order to "little"
            else
                set meo_hr_order to "big"
            end
            set meo_hr_order_source to "little_endian"
        end
        if "byte_order" is in meo_hr_keys then
            if value.byte_order is not "little" and value.byte_order is not "big" then
                _meo_fail("header record byte_order must be little or big")
            end
            if meo_hr_order is not nothing and value.byte_order is not meo_hr_order then
                _meo_fail("header record little_endian conflicts with byte_order")
            end
            set meo_hr_order to value.byte_order
            set meo_hr_order_source to "byte_order"
        end
        if "endian" is in meo_hr_keys then
            if value.endian is not "little" and value.endian is not "big" then
                _meo_fail("header record endian must be little or big")
            end
            if meo_hr_order is not nothing and value.endian is not meo_hr_order then
                _meo_fail("header record endian conflicts with " + meo_hr_order_source)
            end
            set meo_hr_order to value.endian
            set meo_hr_order_source to "endian"
        end
        if "endianness" is in meo_hr_keys then
            if value.endianness is not "little" and value.endianness is not "big" then
                _meo_fail("header record endianness must be little or big")
            end
            if meo_hr_order is not nothing and value.endianness is not meo_hr_order then
                _meo_fail("header record endianness conflicts with " + meo_hr_order_source)
            end
            set meo_hr_order to value.endianness
            set meo_hr_order_source to "endianness"
        end
        set meo_hr_little to meo_hr_order is "little"
        set meo_hr_mark to "II"
        if not meo_hr_little then
            set meo_hr_mark to "MM"
        end
        if "byte_order_mark" is in meo_hr_keys then
            if value.byte_order_mark is not meo_hr_mark then
                _meo_fail("header record byte_order_mark conflicts with byte order")
            end
        end
        if "magic" is in meo_hr_keys then
            if value.magic is not MEO_TIFF_MAGIC then
                _meo_fail("header record magic must be 42")
            end
        end
        if "header_size" is in meo_hr_keys then
            if value.header_size is not 8 then
                _meo_fail("header record header_size must be 8")
            end
        end
        set meo_hr_length to nothing
        if "length" is in meo_hr_keys then
            if value.length is not nothing then
                if not _meo_is_whole(value.length) then
                    _meo_fail("header record length must be a finite whole number")
                end
                if value.length < 0 then
                    _meo_fail("header record length must not be negative")
                end
                if value.length > MEO_MAX_INPUT_BYTES then
                    _meo_fail("header record length exceeds the maximum supported input size of " + to_text(MEO_MAX_INPUT_BYTES) + " bytes")
                end
                set meo_hr_length to value.length
            end
        end
        set meo_hr_available to nothing
        if "available" is in meo_hr_keys then
            if value.available is not nothing then
                if not _meo_is_whole(value.available) then
                    _meo_fail("header record available must be a finite whole number")
                end
                if value.available < 0 then
                    _meo_fail("header record available must not be negative")
                end
                if value.available > MEO_MAX_INPUT_BYTES then
                    _meo_fail("header record available exceeds the maximum supported input size of " + to_text(MEO_MAX_INPUT_BYTES) + " bytes")
                end
                set meo_hr_available to value.available
            end
        end
        if meo_hr_length is not nothing then
            if meo_hr_length < meo_hr_start + 8 then
                _meo_fail("header record length must include the full 8-byte TIFF header at tiff_start " + to_text(meo_hr_start))
            end
        end
        if meo_hr_available is not nothing then
            if meo_hr_available < 8 then
                _meo_fail("header record available must be at least 8 bytes for the TIFF header")
            end
        end
        if meo_hr_length is not nothing and meo_hr_available is not nothing then
            if meo_hr_available is not meo_hr_length - meo_hr_start then
                _meo_fail("header record available must equal length minus tiff_start")
            end
        end
        set meo_hr_effective_available to nothing
        if meo_hr_length is not nothing then
            set meo_hr_effective_available to meo_hr_length - meo_hr_start
        end
        if meo_hr_available is not nothing then
            set meo_hr_effective_available to meo_hr_available
        end
        if meo_hr_effective_available is not nothing and meo_hr_ifd is not 0 then
            if meo_hr_ifd < 8 then
                _meo_fail("header record ifd_offset " + to_text(meo_hr_ifd) + " points inside the TIFF header")
            end
            if meo_hr_ifd + 2 > meo_hr_effective_available then
                _meo_fail("first IFD offset " + to_text(meo_hr_ifd) + " is outside the TIFF data")
            end
        end
        set meo_hr_prefix to no
        if meo_hr_start is 6 then
            set meo_hr_prefix to yes
        end
        give back {byte_order: meo_hr_order, endian: meo_hr_order, endianness: meo_hr_order, byte_order_mark: meo_hr_mark, little_endian: meo_hr_little, magic: MEO_TIFF_MAGIC, ifd_offset: meo_hr_ifd, first_ifd_offset: meo_hr_ifd, ifd0_offset: meo_hr_ifd, tiff_start: meo_hr_start, tiff_offset: meo_hr_start, exif_start: meo_hr_start, header_size: 8, has_exif_prefix: meo_hr_prefix, exif_prefix: meo_hr_prefix, app1: meo_hr_prefix, length: meo_hr_length, available: meo_hr_available}
    end
    to _meo_header(value)
        if is_record(value) then
            give back _meo_header_record(value)
        end
        give back parse_tiff_header(value)
    end
    to _meo_parse_tiff_header_data(meo_h_data)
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
    to parse_tiff_header(value)
        if is_record(value) then
            give back _meo_header_record(value)
        end
        set meo_h_data to _meo_bytes(value, "data")
        give back _meo_parse_tiff_header_data(meo_h_data)
    end
    to _meo_ifd_bounds(data, header, ifd_offset)
        if not _meo_is_whole(ifd_offset) then
            _meo_fail("IFD offset must be a finite whole number")
        end
        if ifd_offset < 0 then
            _meo_fail("IFD offset must not be negative")
        end
        set meo_ib_start to header.tiff_start
        if not _meo_is_whole(meo_ib_start) then
            _meo_fail("header tiff_start must be a finite whole number")
        end
        if meo_ib_start < 0 or meo_ib_start > length(data) then
            _meo_fail("header tiff_start is outside the data")
        end
        if meo_ib_start is not 0 and meo_ib_start is not 6 then
            _meo_fail("header tiff_start must be 0 or 6")
        end
        if meo_ib_start + 8 > length(data) then
            _meo_fail("TIFF header is truncated; need at least " + to_text(meo_ib_start + 8) + " bytes")
        end
        if meo_ib_start is 6 and not _meo_has_exif_prefix(data) then
            _meo_fail("header tiff_start 6 requires the Exif prefix in the data")
        end
        if header.little_endian then
            if data[meo_ib_start] is not 73 or data[meo_ib_start + 1] is not 73 then
                _meo_fail("header byte order does not match the TIFF byte-order mark")
            end
        else
            if data[meo_ib_start] is not 77 or data[meo_ib_start + 1] is not 77 then
                _meo_fail("header byte order does not match the TIFF byte-order mark")
            end
        end
        set meo_ib_magic to _meo_read_u16(data, meo_ib_start + 2, header.little_endian, "TIFF magic")
        if meo_ib_magic is not MEO_TIFF_MAGIC then
            _meo_fail("header record magic does not match the TIFF header data")
        end
        if ifd_offset < 8 then
            _meo_fail("IFD offset " + to_text(ifd_offset) + " points inside the TIFF header")
        end
        set meo_ib_actual_length to length(data)
        if header.length is not nothing then
            if not _meo_is_whole(header.length) then
                _meo_fail("header record length must be a finite whole number")
            end
            if header.length is not meo_ib_actual_length then
                _meo_fail("header record length " + to_text(header.length) + " does not match supplied data length " + to_text(meo_ib_actual_length))
            end
        end
        set meo_ib_available to meo_ib_actual_length - meo_ib_start
        if header.available is not nothing then
            if not _meo_is_whole(header.available) then
                _meo_fail("header record available must be a finite whole number")
            end
            if header.available is not meo_ib_available then
                _meo_fail("header record available " + to_text(header.available) + " does not match supplied TIFF data size " + to_text(meo_ib_available))
            end
        end
        if ifd_offset + 2 > meo_ib_available then
            _meo_fail("IFD offset " + to_text(ifd_offset) + " is outside the TIFF data")
        end
        set meo_ib_count to _meo_read_u16(data, meo_ib_start + ifd_offset, header.little_endian, "IFD entry count")
        set meo_ib_end to ifd_offset + 2 + meo_ib_count * 12
        if meo_ib_end > meo_ib_available then
            _meo_fail("IFD entry count " + to_text(meo_ib_count) + " exceeds the TIFF data")
        end
        if meo_ib_end + 4 > meo_ib_available then
            _meo_fail("IFD next-offset field is truncated")
        end
        set meo_ib_next to _meo_read_u32(data, meo_ib_start + meo_ib_end, header.little_endian, "IFD next IFD offset")
        if meo_ib_next is not 0 then
            if meo_ib_next < 8 then
                _meo_fail("next IFD offset " + to_text(meo_ib_next) + " points inside the TIFF header")
            end
            if meo_ib_next is ifd_offset then
                _meo_fail("next IFD offset " + to_text(meo_ib_next) + " creates a cycle")
            end
            if meo_ib_next >= ifd_offset and meo_ib_next <= meo_ib_end + 3 then
                _meo_fail("next IFD offset " + to_text(meo_ib_next) + " overlaps the current IFD")
            end
            if meo_ib_available < 6 or meo_ib_next > meo_ib_available - 6 then
                _meo_fail("next IFD offset " + to_text(meo_ib_next) + " is outside the TIFF data")
            end
        end
        give back {start: meo_ib_start, available: meo_ib_available, count: meo_ib_count, table_end: meo_ib_end, next_ifd_offset: meo_ib_next}
    end
    to _meo_scan_ifd_entry_data(meo_s_data, meo_s_header, meo_s_offset, meo_s_index, meo_s_allow_undecoded)
        if not _meo_is_whole(meo_s_offset) then
            _meo_fail("IFD offset must be a finite whole number")
        end
        if not _meo_is_whole(meo_s_index) then
            _meo_fail("IFD entry index must be a finite whole number")
        end
        if meo_s_index < 0 then
            _meo_fail("IFD entry index must not be negative")
        end
        set meo_s_bounds to _meo_ifd_bounds(meo_s_data, meo_s_header, meo_s_offset)
        if meo_s_index >= meo_s_bounds.count then
            _meo_fail("IFD entry index " + to_text(meo_s_index) + " is outside the entry count " + to_text(meo_s_bounds.count))
        end
        set meo_s_entry_offset to meo_s_offset + 2 + meo_s_index * 12
        set meo_s_entry_abs to meo_s_header.tiff_start + meo_s_entry_offset
        set meo_s_tag to _meo_read_u16(meo_s_data, meo_s_entry_abs, meo_s_header.little_endian, "IFD entry tag")
        set meo_s_type to _meo_read_u16(meo_s_data, meo_s_entry_abs + 2, meo_s_header.little_endian, "IFD entry type")
        set meo_s_count to _meo_read_u32(meo_s_data, meo_s_entry_abs + 4, meo_s_header.little_endian, "IFD entry count")
        set meo_s_size to _meo_structural_type_size(meo_s_type)
        if meo_s_size is 0 then
            _meo_fail("unsupported TIFF field type " + to_text(meo_s_type) + " for tag " + to_text(meo_s_tag))
        end
        if not meo_s_allow_undecoded then
            if _meo_type_size(meo_s_type) is 0 then
                _meo_fail("unsupported TIFF field type " + to_text(meo_s_type) + " for tag " + to_text(meo_s_tag))
            end
        end
        set meo_s_total to meo_s_count * meo_s_size
        set meo_s_field_abs to meo_s_entry_abs + 8
        set meo_s_inline to yes
        set meo_s_value_offset to 0
        set meo_s_value_abs to meo_s_field_abs
        if meo_s_total > 4 then
            set meo_s_inline to no
            set meo_s_value_offset to _meo_read_u32(meo_s_data, meo_s_field_abs, meo_s_header.little_endian, "IFD value offset")
            if meo_s_value_offset < 8 then
                _meo_fail("tag " + to_text(meo_s_tag) + " value offset " + to_text(meo_s_value_offset) + " points inside the TIFF header")
            end
            if meo_s_value_offset + meo_s_total > meo_s_bounds.available then
                _meo_fail("tag " + to_text(meo_s_tag) + " value at offset " + to_text(meo_s_value_offset) + " with " + to_text(meo_s_total) + " bytes exceeds the TIFF data")
            end
            set meo_s_table_end to meo_s_bounds.table_end + 4
            if meo_s_value_offset < meo_s_table_end and meo_s_value_offset + meo_s_total > meo_s_offset then
                _meo_fail("tag " + to_text(meo_s_tag) + " value at offset " + to_text(meo_s_value_offset) + " overlaps the IFD table")
            end
            set meo_s_value_abs to meo_s_header.tiff_start + meo_s_value_offset
        end
        give back {tag: meo_s_tag, tag_id: meo_s_tag, type: meo_s_type, type_id: meo_s_type, type_name: _meo_type_name(meo_s_type), count: meo_s_count, value_count: meo_s_count, inline: meo_s_inline, total: meo_s_total, entry_offset: meo_s_entry_offset, entry_index: meo_s_index, field_offset: meo_s_field_abs - meo_s_header.tiff_start, value_offset: meo_s_value_offset, data_offset: meo_s_value_offset, value_abs: meo_s_value_abs, byte_order: meo_s_header.byte_order}
    end
    to _meo_read_ifd_entry_data(meo_e_data, meo_e_header, meo_e_offset, meo_e_index)
        set meo_e_entry to _meo_scan_ifd_entry_data(meo_e_data, meo_e_header, meo_e_offset, meo_e_index, no)
        set meo_e_values to _meo_decode_values(meo_e_data, meo_e_entry.value_abs, meo_e_entry.type, meo_e_entry.count, meo_e_header.little_endian)
        set meo_e_first to nothing
        if length(meo_e_values) > 0 then
            set meo_e_first to meo_e_values[0]
        end
        give back {tag: meo_e_entry.tag, tag_id: meo_e_entry.tag, type: meo_e_entry.type, type_id: meo_e_entry.type, type_name: meo_e_entry.type_name, count: meo_e_entry.count, value_count: meo_e_entry.value_count, value: meo_e_first, values: meo_e_values, inline: meo_e_entry.inline, entry_offset: meo_e_entry.entry_offset, entry_index: meo_e_entry.entry_index, field_offset: meo_e_entry.field_offset, value_offset: meo_e_entry.value_offset, data_offset: meo_e_entry.data_offset, byte_order: meo_e_entry.byte_order}
    end
    to read_ifd_entry(value, ifd_offset, index, maybe_header)
        set meo_e_data to _meo_bytes(value, "data")
        if is_record(ifd_offset) then
            set meo_e_header to _meo_header_record(ifd_offset)
            // Header-record calls always use the explicit
            // read_ifd_entry(data, header, ifd_offset, index) form. This keeps
            // overload dispatch structural instead of treating an explicit
            // nothing index as an omitted argument.
            give back _meo_read_ifd_entry_data(meo_e_data, meo_e_header, index, maybe_header)
        end
        if maybe_header is not nothing then
            _meo_fail("four-argument read_ifd_entry requires a header record as the second argument")
        end
        set meo_e_header to _meo_parse_tiff_header_data(meo_e_data)
        give back _meo_read_ifd_entry_data(meo_e_data, meo_e_header, ifd_offset, index)
    end
    to _meo_find_orientation_data(meo_f_data, fallback)
        set meo_f_fallback to 1
        if fallback is not nothing then
            set meo_f_fallback to _meo_orientation_number(fallback)
        end
        set meo_f_header to _meo_parse_tiff_header_data(meo_f_data)
        if meo_f_header.ifd_offset is 0 then
            give back meo_f_fallback
        end
        set meo_f_bounds to _meo_ifd_bounds(meo_f_data, meo_f_header, meo_f_header.ifd_offset)
        set meo_f_index to 0
        set meo_f_found to nothing
        set meo_f_work to 0
        while meo_f_index < meo_f_bounds.count
            // Structurally validate every IFD entry through the same bounds
            // checks as read_ifd_entry, but defer decoding unrelated entries so
            // thousands of aliased external ranges cannot amplify decode work.
            set meo_f_entry to _meo_scan_ifd_entry_data(meo_f_data, meo_f_header, meo_f_header.ifd_offset, meo_f_index, yes)
            if not meo_f_entry.inline then
                set meo_f_work to meo_f_work + meo_f_entry.total
                if meo_f_work > MEO_MAX_INPUT_BYTES then
                    _meo_fail("IFD external value work exceeds the maximum supported decode budget of " + to_text(MEO_MAX_INPUT_BYTES) + " bytes")
                end
            end
            if meo_f_entry.tag is MEO_TAG_ORIENTATION then
                if meo_f_found is not nothing then
                    _meo_fail("duplicate orientation tag 274 in IFD")
                end
                if _meo_type_size(meo_f_entry.type) is 0 then
                    _meo_fail("unsupported TIFF field type " + to_text(meo_f_entry.type) + " for tag " + to_text(meo_f_entry.tag))
                end
                if meo_f_entry.type is not MEO_TYPE_SHORT and meo_f_entry.type is not MEO_TYPE_LONG then
                    _meo_fail("orientation tag must use SHORT or LONG type")
                end
                if meo_f_entry.count < 1 then
                    _meo_fail("orientation tag has no value")
                end
                if meo_f_entry.count > 1 then
                    _meo_fail("orientation tag must contain exactly one value")
                end
                set meo_f_values to _meo_decode_values(meo_f_data, meo_f_entry.value_abs, meo_f_entry.type, meo_f_entry.count, meo_f_header.little_endian)
                set meo_f_found to meo_f_values[0]
            end
            if meo_f_entry.tag is not MEO_TAG_ORIENTATION then
                if meo_f_entry.type is MEO_TYPE_RATIONAL or meo_f_entry.type is MEO_TYPE_SRATIONAL then
                    // Bounded semantic validation for skipped entries so
                    // zero-denominator rationals match read_ifd_entry. The
                    // meo_f_work budget above caps total bytes decoded here.
                    if meo_f_entry.count > 0 then
                        set meo_f_checked_values to _meo_decode_values(meo_f_data, meo_f_entry.value_abs, meo_f_entry.type, meo_f_entry.count, meo_f_header.little_endian)
                    end
                end
            end
            set meo_f_index to meo_f_index + 1
        end
        if meo_f_found is nothing then
            give back meo_f_fallback
        end
        if not _meo_is_whole(meo_f_found) then
            _meo_fail("orientation value must be a finite whole number")
        end
        if meo_f_found < 1 or meo_f_found > 8 then
            _meo_fail("invalid EXIF orientation value " + to_text(meo_f_found) + "; expected 1 through 8")
        end
        give back meo_f_found
    end
    to find_orientation(value, fallback)
        set meo_f_data to _meo_bytes(value, "data")
        give back _meo_find_orientation_data(meo_f_data, fallback)
    end
    to _meo_dimension(value, label)
        if not _meo_is_whole(value) then
            _meo_fail(label + " must be a finite whole number")
        end
        if value < 0 then
            _meo_fail(label + " must not be negative")
        end
        if value <= 0 then
            _meo_fail(label + " must not be zero; dimensions must be positive")
        end
        if value > MEO_MAX_DIMENSION then
            _meo_fail(label + " exceeds the maximum supported dimension of " + to_text(MEO_MAX_DIMENSION))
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
        set meo_sd_width to nothing
        set meo_sd_height to nothing
        set meo_sd_orientation to 1
        if is_record(first) then
            if third is not nothing then
                _meo_fail("dimension record form accepts at most two arguments")
            end
            if not ("width" is in keys(first)) or not ("height" is in keys(first)) then
                _meo_fail("dimension record must contain width and height")
            end
            set meo_sd_width to first.width
            set meo_sd_height to first.height
            if second is not nothing then
                set meo_sd_orientation to second
            end
        else if is_record(second) then
            if third is not nothing then
                _meo_fail("orientation and dimension record form accepts exactly two arguments")
            end
            if not _meo_is_orientation_value(first) then
                _meo_fail("orientation-first dimension record requires an orientation from 1 through 8")
            end
            set meo_sd_orientation to first
            if not ("width" is in keys(second)) or not ("height" is in keys(second)) then
                _meo_fail("dimension record must contain width and height")
            end
            set meo_sd_width to second.width
            set meo_sd_height to second.height
        else if third is nothing then
            if _meo_is_orientation_value(first) then
                _meo_fail("ambiguous two-argument swap_dimensions: first value is an orientation; pass swap_dimensions(width, height, orientation) or a {width, height} record")
            end
            set meo_sd_width to first
            set meo_sd_height to second
        else
            // Positional scalar calls always use the documented
            // swap_dimensions(width, height, orientation) order. Reject any
            // other order instead of guessing from small width/orientation
            // values, which silently accepted invalid orientations as heights.
            set meo_sd_width to first
            set meo_sd_height to second
            set meo_sd_orientation to third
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
        if second is nothing then
            if third is not nothing then
                _meo_fail("width is required when height is provided")
            end
            give back {width: nothing, height: nothing}
        end
        if is_record(second) then
            if third is not nothing then
                _meo_fail("dimension record cannot be combined with a separate height")
            end
            if not ("width" is in keys(second)) or not ("height" is in keys(second)) then
                _meo_fail("dimension record must contain width and height")
            end
            if second.width is nothing then
                _meo_fail("dimension record width must not be nothing")
            end
            if second.height is nothing then
                _meo_fail("dimension record height must not be nothing")
            end
            give back {width: second.width, height: second.height}
        end
        if third is nothing then
            _meo_fail("height is required when width is provided")
        end
        give back {width: second, height: third}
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
        set meo_ao_orientation to _meo_orientation_number(meo_ao_orientation)
        set meo_ao_dims to _meo_record_dimensions(second, third)
        set meo_ao_width to meo_ao_dims.width
        set meo_ao_height to meo_ao_dims.height
        set meo_ao_info to _meo_transform_info(meo_ao_orientation)
        set meo_ao_swapped to meo_ao_info.swap_dimensions
        set meo_ao_dest_width to meo_ao_width
        set meo_ao_dest_height to meo_ao_height
        if meo_ao_width is not nothing or meo_ao_height is not nothing then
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
    export parse_tiff_header, read_ifd_entry, find_orientation, swap_dimensions, apply_orientation
end
