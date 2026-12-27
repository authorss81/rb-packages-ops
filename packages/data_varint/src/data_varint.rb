// data_varint - pure Redblue LEB128 unsigned and ZigZag signed varints.
//
// The wire format is the little-endian base-128 varint used by Protocol
// Buffers, Go's encoding/binary package, and the unsigned-varint Rust crate.
// Unsigned values cover the full 64-bit range and signed values use ZigZag
// mapping before the same base-128 encoding.
module data_varint
    set _dv_zero to decimal.from_text("0")
    set _dv_one to decimal.from_text("1")
    set _dv_two to decimal.from_text("2")
    set _dv_128 to decimal.from_text("128")
    set _dv_safe_int to decimal.from_text("9007199254740992")
    set _dv_max_u64 to decimal.from_text("18446744073709551615")
    set _dv_min_i64 to decimal.from_text("-9223372036854775808")
    set _dv_max_i64 to decimal.from_text("9223372036854775807")

    to _dv_fail(reason)
        assert(no, "data_varint: " + reason)
        give back nothing
    end

    to _dv_decimal(value, label)
        if type_of(value) is "decimal" then
            if value % _dv_one is not _dv_zero then
                _dv_fail(label + " must be a whole number")
            end
            give back value
        end
        if is_number(value) then
            if value is not math.floor(value) then
                _dv_fail(label + " must be a whole number")
            end
            give back decimal.from_number(value)
        end
        if is_text(value) then
            set dv_d_text to text.trim(value)
            if length(dv_d_text) is 0 then
                _dv_fail(label + " must not be empty")
            end
            set dv_d_value to decimal.from_text(dv_d_text)
            if dv_d_value % _dv_one is not _dv_zero then
                _dv_fail(label + " must be a whole number")
            end
            give back dv_d_value
        end
        _dv_fail(label + " must be a number or decimal")
    end

    to _dv_u64_decimal(value, label)
        set dv_u_value to _dv_decimal(value, label)
        if dv_u_value < _dv_zero then
            _dv_fail(label + " must not be negative")
        end
        if dv_u_value > _dv_max_u64 then
            _dv_fail(label + " does not fit in 64 unsigned bits")
        end
        give back dv_u_value
    end

    to _dv_i64_decimal(value, label)
        set dv_i_value to _dv_decimal(value, label)
        if dv_i_value < _dv_min_i64 then
            _dv_fail(label + " is smaller than the signed 64-bit minimum")
        end
        if dv_i_value > _dv_max_i64 then
            _dv_fail(label + " is larger than the signed 64-bit maximum")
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
        if value is not math.floor(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    to _dv_bytes(data, label)
        if is_text(data) then
            give back bytes.from_text(data)
        end
        if not is_list(data) then
            _dv_fail(label + " must be text or a list of byte values")
        end
        set dv_b_bytes to []
        set dv_b_index to 0
        while dv_b_index < length(data)
            set dv_b_item to data[dv_b_index]
            if not _dv_is_byte(dv_b_item) then
                _dv_fail("byte at index " + to_text(dv_b_index) + " must be a whole number from 0 to 255")
            end
            set dv_b_bytes to push(dv_b_bytes, dv_b_item)
            set dv_b_index to dv_b_index + 1
        end
        give back dv_b_bytes
    end

    to _dv_decode_at(data, offset)
        set dv_d_bytes to _dv_bytes(data, "data")
        if offset is nothing then
            set offset to 0
        end
        if not is_number(offset) then
            _dv_fail("offset must be a number")
        end
        if offset is not math.floor(offset) then
            _dv_fail("offset must be a whole number")
        end
        if offset < 0 then
            _dv_fail("offset must not be negative")
        end
        if offset >= length(dv_d_bytes) then
            _dv_fail("data ends before the varint begins")
        end
        set dv_d_value to _dv_zero
        set dv_d_multiplier to _dv_one
        set dv_d_index to offset
        set dv_d_count to 0
        set dv_d_finished to no
        while dv_d_index < length(dv_d_bytes)
            set dv_d_byte to dv_d_bytes[dv_d_index]
            if dv_d_count >= 10 then
                _dv_fail("varint is longer than ten bytes")
            end
            if dv_d_count is 9 and dv_d_byte > 1 then
                _dv_fail("varint does not fit in 64 unsigned bits")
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

    to varint_size(value, signed)
        if is_list(value) then
            give back length(value)
        end
        set dv_vs_value to _dv_decimal(value, "value")
        set dv_vs_signed to no
        if signed is yes then
            set dv_vs_signed to yes
        end
        if dv_vs_value < _dv_zero then
            set dv_vs_signed to yes
        end
        if dv_vs_signed then
            give back _dv_size_decimal(_dv_zigzag_decimal(dv_vs_value, "value"))
        end
        give back _dv_size_decimal(_dv_u64_decimal(dv_vs_value, "value"))
    end

    export all
end
