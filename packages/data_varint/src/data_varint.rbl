// data_varint - pure Redblue LEB128 unsigned and ZigZag signed varints.
//
// The wire format is the little-endian base-128 varint used by Protocol
// Buffers, Go's encoding/binary package, and the unsigned-varint Rust crate.
// Unsigned values cover the full 64-bit range and signed values use ZigZag
// mapping before the same base-128 encoding.
//
// Decoding is strict: encodings must be canonical (minimal LEB128), inputs
// are bounded to DV_MAX_INPUT_BYTES, and only the byte range actually read is
// validated for list inputs. Text inputs are interpreted as UTF-8 bytes, so
// offsets and lengths are byte offsets rather than character offsets.
module data_varint
    constant DV_MAX_INPUT_BYTES to 65536
    constant DV_MAX_NUMBER_TEXT_CHARS to 64
    constant DV_MAX_SAFE_NUMBER to 9007199254740991
    set _dv_zero to decimal.from_text("0")
    set _dv_one to decimal.from_text("1")
    set _dv_two to decimal.from_text("2")
    set _dv_128 to decimal.from_text("128")
    set _dv_safe_int to decimal.from_text("9007199254740991")
    set _dv_max_u64 to decimal.from_text("18446744073709551615")
    set _dv_min_i64 to decimal.from_text("-9223372036854775808")
    set _dv_max_i64 to decimal.from_text("9223372036854775807")

    to _dv_fail(reason)
        // Assert-independent fail-closed barrier. The prefixed text can never be
        // parsed as a decimal, so the conversion raises an unconditional
        // Runtime failure carrying the full package-prefixed reason. The
        // out-of-bounds access is a second unconditional guard in case a host
        // ever returns from the conversion.
        set dv_fail_message to "data_varint: " + reason
        set dv_fail_abort to decimal.from_text(dv_fail_message)
        if dv_fail_abort is nothing then
            set dv_fail_empty to []
            give back dv_fail_empty[length(dv_fail_empty) + 1]
        end
        set dv_fail_empty to []
        give back dv_fail_empty[length(dv_fail_empty) + 1]
    end

    to _dv_is_finite_number(value)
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
        catch problem
            give back no
        end
        give back yes
    end

    to _dv_is_finite_decimal(value)
        if type_of(value) is not "decimal" then
            give back no
        end
        try
            if value is not value then
                give back no
            end
            if value - value is not _dv_zero then
                give back no
            end
        catch problem
            give back no
        end
        give back yes
    end

    to _dv_is_integer_text(value)
        // Strict ASCII grammar: optional leading '+' or '-' followed by at
        // least one digit (0-9). Reject exponents, hex, underscores, decimal
        // points, non-ASCII/Unicode digits, and sign-only strings before any
        // arbitrary-precision decimal conversion can run.
        set dv_it_bytes to nothing
        try
            set dv_it_bytes to bytes.from_text(value)
        catch problem
            give back no
        end
        if not is_list(dv_it_bytes) or length(dv_it_bytes) is 0 then
            give back no
        end
        set dv_it_index to 0
        set dv_it_first to dv_it_bytes[0]
        if dv_it_first is 43 or dv_it_first is 45 then
            set dv_it_index to 1
        end
        if dv_it_index >= length(dv_it_bytes) then
            give back no
        end
        while dv_it_index < length(dv_it_bytes)
            set dv_it_byte to dv_it_bytes[dv_it_index]
            if dv_it_byte < 48 or dv_it_byte > 57 then
                give back no
            end
            set dv_it_index to dv_it_index + 1
        end
        give back yes
    end

    to _dv_whole_decimal(value, label, is_text_source)
        if not _dv_is_finite_decimal(value) then
            _dv_fail(label + " must be a finite whole number")
            give back nothing
        end
        set dv_wd_remainder to nothing
        try
            set dv_wd_remainder to value % _dv_one
        catch problem
            _dv_fail(label + " must be a finite whole number")
            give back nothing
        end
        if dv_wd_remainder is not _dv_zero then
            _dv_fail(label + " must be a whole number")
            give back nothing
        end
        give back value
    end

    to _dv_decimal(value, label)
        if type_of(value) is "decimal" then
            give back _dv_whole_decimal(value, label, no)
        end
        if is_number(value) then
            if not _dv_is_finite_number(value) then
                _dv_fail(label + " must be a finite whole number")
                give back nothing
            end
            if math.abs(value) > DV_MAX_SAFE_NUMBER then
                _dv_fail(label + " must be a safe whole number; use decimal or text for values beyond " + to_text(DV_MAX_SAFE_NUMBER))
                give back nothing
            end
            if value is not math.floor(value) then
                _dv_fail(label + " must be a whole number")
                give back nothing
            end
            give back decimal.from_number(value)
        end
        if is_text(value) then
            if length(value) > DV_MAX_NUMBER_TEXT_CHARS then
                _dv_fail(label + " must be at most " + to_text(DV_MAX_NUMBER_TEXT_CHARS) + " characters")
                give back nothing
            end
            set dv_d_text to text.trim(value)
            if length(dv_d_text) is 0 then
                _dv_fail(label + " must not be empty")
                give back nothing
            end
            if length(dv_d_text) > DV_MAX_NUMBER_TEXT_CHARS then
                _dv_fail(label + " must be at most " + to_text(DV_MAX_NUMBER_TEXT_CHARS) + " characters")
                give back nothing
            end
            if not _dv_is_integer_text(dv_d_text) then
                _dv_fail(label + " must be a decimal whole number")
                give back nothing
            end
            set dv_d_value to nothing
            try
                set dv_d_value to decimal.from_text(dv_d_text)
            catch problem
                _dv_fail(label + " must be a decimal whole number")
                give back nothing
            end
            if type_of(dv_d_value) is not "decimal" then
                _dv_fail(label + " must be a decimal whole number")
                give back nothing
            end
            give back _dv_whole_decimal(dv_d_value, label, yes)
        end
        _dv_fail(label + " must be a number, decimal, or integer text")
        give back nothing
    end

    to _dv_u64_decimal(value, label)
        set dv_u_value to _dv_decimal(value, label)
        if dv_u_value is nothing then
            _dv_fail(label + " must be a number, decimal, or integer text")
            give back nothing
        end
        if dv_u_value < _dv_zero then
            _dv_fail(label + " must not be negative")
            give back nothing
        end
        if dv_u_value > _dv_max_u64 then
            _dv_fail(label + " does not fit in 64 unsigned bits")
            give back nothing
        end
        give back dv_u_value
    end

    to _dv_i64_decimal(value, label)
        set dv_i_value to _dv_decimal(value, label)
        if dv_i_value is nothing then
            _dv_fail(label + " must be a number, decimal, or integer text")
            give back nothing
        end
        if dv_i_value < _dv_min_i64 then
            _dv_fail(label + " is smaller than the signed 64-bit minimum")
            give back nothing
        end
        if dv_i_value > _dv_max_i64 then
            _dv_fail(label + " is larger than the signed 64-bit maximum")
            give back nothing
        end
        give back dv_i_value
    end

    to _dv_zigzag_decimal(value, label)
        set dv_z_value to _dv_i64_decimal(value, label)
        if dv_z_value < _dv_zero then
            give back _dv_zero - dv_z_value * _dv_two - _dv_one
        end
        give back dv_z_value * _dv_two
    end

    to _dv_unzigzag_decimal(value, label)
        set dv_u_value to _dv_u64_decimal(value, label)
        if dv_u_value % _dv_two is _dv_zero then
            give back dv_u_value / _dv_two
        end
        give back _dv_zero - math.floor(dv_u_value / _dv_two) - _dv_one
    end

    to _dv_output(value)
        if value >= _dv_zero then
            if value <= _dv_safe_int then
                give back decimal.to_number(value)
            end
        else
            if value >= _dv_zero - _dv_safe_int then
                give back decimal.to_number(value)
            end
        end
        give back value
    end

    to _dv_encode_decimal(value)
        set dv_e_value to value
        set dv_e_bytes to []
        while dv_e_value >= _dv_128
            set dv_e_chunk to dv_e_value % _dv_128
            set dv_e_bytes to push(dv_e_bytes, decimal.to_number(dv_e_chunk) + 128)
            set dv_e_value to math.floor(dv_e_value / _dv_128)
        end
        give back push(dv_e_bytes, decimal.to_number(dv_e_value))
    end

    to _dv_is_byte(value)
        if not is_number(value) then
            give back no
        end
        if not _dv_is_finite_number(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    to _dv_text_bytes(data, label)
        if length(data) > DV_MAX_INPUT_BYTES then
            _dv_fail(label + " text must be at most " + to_text(DV_MAX_INPUT_BYTES) + " characters")
            give back nothing
        end
        set dv_tb_bytes to nothing
        try
            set dv_tb_bytes to bytes.from_text(data)
        catch problem
            _dv_fail(label + " must be valid UTF-8 text")
            give back nothing
        end
        if not is_list(dv_tb_bytes) then
            _dv_fail(label + " must be valid UTF-8 text")
            give back nothing
        end
        if length(dv_tb_bytes) > DV_MAX_INPUT_BYTES then
            _dv_fail(label + " must be at most " + to_text(DV_MAX_INPUT_BYTES) + " UTF-8 bytes")
            give back nothing
        end
        give back dv_tb_bytes
    end

    to _dv_prepare_source(data, label)
        if is_text(data) then
            give back _dv_text_bytes(data, label)
        end
        if not is_list(data) then
            _dv_fail(label + " must be text or a list of byte values")
            give back nothing
        end
        if length(data) > DV_MAX_INPUT_BYTES then
            _dv_fail(label + " must contain at most " + to_text(DV_MAX_INPUT_BYTES) + " bytes")
            give back nothing
        end
        give back data
    end

    to _dv_byte_at(data, index)
        set dv_ba_byte to data[index]
        if not _dv_is_byte(dv_ba_byte) then
            _dv_fail("byte at index " + to_text(index) + " must be a whole number from 0 to 255")
            give back nothing
        end
        give back dv_ba_byte
    end

    to _dv_bytes(data, label)
        if is_text(data) then
            give back _dv_text_bytes(data, label)
        end
        if not is_list(data) then
            _dv_fail(label + " must be text or a list of byte values")
            give back nothing
        end
        if length(data) > DV_MAX_INPUT_BYTES then
            _dv_fail(label + " must contain at most " + to_text(DV_MAX_INPUT_BYTES) + " bytes")
            give back nothing
        end
        set dv_b_index to 0
        while dv_b_index < length(data)
            set dv_b_item to data[dv_b_index]
            if not _dv_is_byte(dv_b_item) then
                _dv_fail("byte at index " + to_text(dv_b_index) + " must be a whole number from 0 to 255")
                give back nothing
            end
            set dv_b_index to dv_b_index + 1
        end
        give back data
    end

    to _dv_decode_at(data, offset)
        set dv_d_source to _dv_prepare_source(data, "data")
        if dv_d_source is nothing then
            _dv_fail("data must be text or a list of byte values")
            give back nothing
        end
        if offset is nothing then
            set offset to 0
        end
        if not is_number(offset) then
            _dv_fail("offset must be a number")
            give back nothing
        end
        if not _dv_is_finite_number(offset) then
            _dv_fail("offset must be a finite whole number")
            give back nothing
        end
        if offset is not math.floor(offset) then
            _dv_fail("offset must be a whole number")
            give back nothing
        end
        if offset < 0 then
            _dv_fail("offset must not be negative")
            give back nothing
        end
        set dv_d_length to length(dv_d_source)
        if offset >= dv_d_length then
            _dv_fail("data ends before the varint begins")
            give back nothing
        end
        set dv_d_value to _dv_zero
        set dv_d_multiplier to _dv_one
        set dv_d_index to offset
        set dv_d_count to 0
        set dv_d_finished to no
        while dv_d_index < dv_d_length
            set dv_d_byte to _dv_byte_at(dv_d_source, dv_d_index)
            if dv_d_byte is nothing then
                _dv_fail("byte at index " + to_text(dv_d_index) + " must be a whole number from 0 to 255")
                give back nothing
            end
            if dv_d_count is 9 and dv_d_byte > 1 then
                _dv_fail("varint does not fit in 64 unsigned bits")
                give back nothing
            end
            if dv_d_byte < 128 and dv_d_count > 0 and dv_d_byte is 0 then
                _dv_fail("varint is not minimally encoded (canonical LEB128 required)")
                give back nothing
            end
            set dv_d_chunk to decimal.from_number(dv_d_byte % 128)
            set dv_d_value to dv_d_value + dv_d_chunk * dv_d_multiplier
            set dv_d_multiplier to dv_d_multiplier * _dv_128
            set dv_d_count to dv_d_count + 1
            if dv_d_byte < 128 then
                set dv_d_finished to yes
                break
            end
            set dv_d_index to dv_d_index + 1
        end
        if dv_d_finished is no then
            _dv_fail("data ends before the varint is complete")
            give back nothing
        end
        give back {value: _dv_output(dv_d_value), next: dv_d_index + 1, size: dv_d_count}
    end

    to encode_uvarint(value)
        give back _dv_encode_decimal(_dv_u64_decimal(value, "value"))
    end

    to decode_uvarint(data, offset)
        set dv_du_result to _dv_decode_at(data, offset)
        give back dv_du_result.value
    end

    to decode_uvarint_at(data, offset)
        give back _dv_decode_at(data, offset)
    end

    to encode_svarint(value)
        give back _dv_encode_decimal(_dv_zigzag_decimal(value, "value"))
    end

    to decode_svarint(data, offset)
        set dv_ds_result to _dv_decode_at(data, offset)
        give back _dv_output(_dv_unzigzag_decimal(dv_ds_result.value, "varint payload"))
    end

    to decode_svarint_at(data, offset)
        set dv_dsa_result to _dv_decode_at(data, offset)
        give back {
            value: _dv_output(_dv_unzigzag_decimal(dv_dsa_result.value, "varint payload")),
            next: dv_dsa_result.next,
            size: dv_dsa_result.size
        }
    end

    to _dv_size_decimal(value)
        set dv_s_value to value
        set dv_s_count to 1
        while dv_s_value >= _dv_128
            set dv_s_value to math.floor(dv_s_value / _dv_128)
            set dv_s_count to dv_s_count + 1
        end
        give back dv_s_count
    end

    to _dv_require_signed(signed)
        if signed is nothing then
            give back no
        end
        if signed is yes then
            give back yes
        end
        if signed is no then
            give back no
        end
        _dv_fail("signed must be yes or no")
        give back no
    end

    to varint_size(value, signed)
        set dv_vs_signed to _dv_require_signed(signed)
        if is_list(value) then
            set dv_vs_bytes to _dv_bytes(value, "value")
            if dv_vs_bytes is nothing then
                _dv_fail("value must be text or a list of byte values")
                give back nothing
            end
            if length(dv_vs_bytes) is 0 then
                give back 0
            end
            set dv_vs_decoded to _dv_decode_at(dv_vs_bytes, 0)
            if dv_vs_decoded.next is not length(dv_vs_bytes) then
                _dv_fail("byte list must contain exactly one canonical varint")
                give back nothing
            end
            give back dv_vs_decoded.size
        end
        set dv_vs_value to _dv_decimal(value, "value")
        if dv_vs_value is nothing then
            _dv_fail("value must be a number, decimal, or integer text")
            give back nothing
        end
        if dv_vs_value < _dv_zero then
            if signed is no then
                _dv_fail("negative values require signed measurement; pass yes or omit signed")
                give back nothing
            end
            set dv_vs_signed to yes
        end
        if dv_vs_signed then
            give back _dv_size_decimal(_dv_zigzag_decimal(dv_vs_value, "value"))
        end
        give back _dv_size_decimal(_dv_u64_decimal(dv_vs_value, "value"))
    end

    export encode_uvarint, decode_uvarint, decode_uvarint_at, encode_svarint, decode_svarint, decode_svarint_at, varint_size
end
