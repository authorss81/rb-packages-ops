// media_gif_lzw - pure Redblue variable-width LZW codec for GIF data streams.
//
// The format is the GIF interpretation of LZW described by the GIF89a
// specification, Appendix F. Codes are packed least-significant-bit first,
// the initial code width is min_code_size + 1, the clear code is
// 1 << min_code_size and the end-of-information code is clear + 1. The
// dictionary grows to a hard ceiling of twelve bits (4096 entries); when it
// is full the encoder emits a clear code and both sides restart from the
// literal alphabet.
//
// Public API:
//   validate_min_code_size(value)       predicate for the 2..8 range
//   code_width(value, min_code_size)    initial or next-code bit width
//   reset_dictionary(min_code_size)     fresh codec state record
//   lzw_encode(indices, min_code_size)  pixel indices -> packed bytes
//   lzw_decode(data, min_code_size, options) packed bytes -> pixel indices
//   lzw_decode_codes(codes, min_code_size, options) unpacked integer codes -> indices
//
// Non-strict decoding intentionally ignores trailing data after the
// end-of-information code. Callers processing untrusted streams must enable
// strict mode (`{strict: yes}`) to reject trailing bits, bytes, or codes.
//
// The algorithm follows the public LZW description in the GIF specification
// and the BSD-3-Clause Go compress/lzw package. The implementation is an
// original pure Redblue port with no copied source, native shims, or FFI.
module media_gif_lzw
    constant MG_MIN_CODE_SIZE to 2
    constant MG_MAX_MIN_CODE_SIZE to 8
    constant MG_MAX_CODE_SIZE to 12
    constant MG_MAX_CODE to 4095
    // The VM enforces a fixed 32,000,000-step budget per program. A single
    // decode call walks its input once, emits at most one output symbol per
    // stored dictionary symbol, and copies at most one previous entry per new
    // dictionary code, so bounded calls stay well inside that budget when all
    // three defaults share the same conservative envelope. Expansion bombs now
    // hit these package limits instead of a raw step-budget RuntimeError.
    // Callers with larger legitimate payloads can raise the limits explicitly
    // (or pass nothing to disable one), but must then account for the VM budget.
    constant MG_DEFAULT_MAX_OUTPUT to 262144
    constant MG_DEFAULT_MAX_INPUT to 262144
    constant MG_DEFAULT_MAX_CODES to 262144
    to _mg_fail(reason)
        assert(no, "media_gif_lzw: " + reason)
        give back nothing
    end
    to _mg_to_whole(value, label)
        if type_of(value) is "decimal" then
            set mg_tw_ok to yes
            set mg_tw_number to 0
            try
                set mg_tw_number to decimal.to_number(value)
            catch mg_tw_problem
                set mg_tw_ok to no
            end
            if mg_tw_ok is no then
                _mg_fail(label + " must be a whole number")
            end
            set value to mg_tw_number
        end
        if not is_number(value) then
            _mg_fail(label + " must be a number")
        end
        if value is not value then
            _mg_fail(label + " must be a finite number")
        end
        if value - value is not 0 then
            _mg_fail(label + " must be a finite number")
        end
        if value is not math.floor(value) then
            _mg_fail(label + " must be a whole number")
        end
        give back value
    end
    to _mg_require_min(value, label)
        set mg_rm_min to _mg_to_whole(value, label)
        if mg_rm_min < MG_MIN_CODE_SIZE or mg_rm_min > MG_MAX_MIN_CODE_SIZE then
            _mg_fail(label + " must be from 2 to 8")
        end
        give back mg_rm_min
    end
    to _mg_require_width(value, label)
        set mg_rw_width to _mg_to_whole(value, label)
        if mg_rw_width < MG_MIN_CODE_SIZE + 1 or mg_rw_width > MG_MAX_CODE_SIZE then
            _mg_fail(label + " must be from 3 to 12")
        end
        give back mg_rw_width
    end
    to _mg_min_or_default(value)
        give back _mg_require_min(value, "minimum code size")
    end
    to _mg_pow2(exponent)
        give back math.pow(2, exponent)
    end
    to validate_min_code_size(value, strict)
        set mg_vm_strict to no
        if strict is yes then
            set mg_vm_strict to yes
        else if strict is no then
            set mg_vm_strict to no
        else if strict is not nothing then
            _mg_fail("strict must be yes or no")
        end
        set mg_vm_number to value
        if type_of(value) is "decimal" then
            set mg_vm_ok to yes
            try
                set mg_vm_number to decimal.to_number(value)
            catch mg_vm_problem
                set mg_vm_ok to no
            end
            if mg_vm_ok is no then
                if mg_vm_strict is yes then
                    _mg_fail("minimum code size must be a whole number from 2 to 8")
                end
                give back no
            end
        end
        if not is_number(mg_vm_number) then
            if mg_vm_strict is yes then
                _mg_fail("minimum code size must be a whole number from 2 to 8")
            end
            give back no
        end
        if mg_vm_number is not mg_vm_number then
            if mg_vm_strict is yes then
                _mg_fail("minimum code size must be a finite whole number from 2 to 8")
            end
            give back no
        end
        if mg_vm_number - mg_vm_number is not 0 then
            if mg_vm_strict is yes then
                _mg_fail("minimum code size must be a finite whole number from 2 to 8")
            end
            give back no
        end
        if mg_vm_number is not math.floor(mg_vm_number) then
            if mg_vm_strict is yes then
                _mg_fail("minimum code size must be a whole number from 2 to 8")
            end
            give back no
        end
        if mg_vm_number < MG_MIN_CODE_SIZE or mg_vm_number > MG_MAX_MIN_CODE_SIZE then
            if mg_vm_strict is yes then
                _mg_fail("minimum code size must be from 2 to 8")
            end
            give back no
        end
        give back yes
    end
    to _mg_width_for_next(next_code, min_code_size)
        set mg_wn_width to min_code_size + 1
        while mg_wn_width < MG_MAX_CODE_SIZE and next_code >= _mg_pow2(mg_wn_width)
            set mg_wn_width to mg_wn_width + 1
        end
        give back mg_wn_width
    end
    to code_width(value, min_code_size)
        if min_code_size is nothing then
            if is_record(value) then
                // Every recognized field in the record is validated, even when
                // another field already supplies the answer. Conflicting aliases
                // (code_width/code_size) or an impossible width for the stated
                // minimum code size are rejected instead of silently ignored.
                set mg_cw_found to no
                set mg_cw_width to nothing
                if "code_width" is in keys(value) then
                    set mg_cw_width to _mg_require_width(collections.field(value, "code_width"), "code width")
                    set mg_cw_found to yes
                end
                if "code_size" is in keys(value) then
                    set mg_cw_size to _mg_require_width(collections.field(value, "code_size"), "code size")
                    if mg_cw_found is yes and mg_cw_size is not mg_cw_width then
                        _mg_fail("code_width and code_size must match when both are given")
                    end
                    set mg_cw_width to mg_cw_size
                    set mg_cw_found to yes
                end
                if "min_code_size" is in keys(value) then
                    set mg_cw_min to _mg_require_min(collections.field(value, "min_code_size"), "minimum code size")
                    if mg_cw_found is yes then
                        if mg_cw_width < mg_cw_min + 1 then
                            _mg_fail("code width " + to_text(mg_cw_width) + " is narrower than minimum code size " + to_text(mg_cw_min) + " allows")
                        end
                    else
                        set mg_cw_width to mg_cw_min + 1
                        set mg_cw_found to yes
                    end
                end
                if mg_cw_found is yes then
                    give back mg_cw_width
                end
            end
            give back _mg_require_min(value, "minimum code size") + 1
        end
        set mg_cw_first to _mg_to_whole(value, "code width argument")
        set mg_cw_second to _mg_to_whole(min_code_size, "minimum code size")
        set mg_cw_next to mg_cw_first
        set mg_cw_min to mg_cw_second
        if mg_cw_first >= MG_MIN_CODE_SIZE and mg_cw_first <= MG_MAX_MIN_CODE_SIZE then
            if mg_cw_second > MG_MAX_MIN_CODE_SIZE then
                set mg_cw_min to mg_cw_first
                set mg_cw_next to mg_cw_second
            else if mg_cw_second >= MG_MIN_CODE_SIZE and mg_cw_second <= MG_MAX_MIN_CODE_SIZE then
                if mg_cw_first < mg_cw_second then
                    _mg_fail("code_width arguments are ambiguous: pass next code first and minimum code size second")
                end
                set mg_cw_next to mg_cw_first
                set mg_cw_min to mg_cw_second
            end
        end
        set mg_cw_min to _mg_require_min(mg_cw_min, "minimum code size")
        if mg_cw_next < 0 then
            _mg_fail("next code must not be negative")
        end
        give back _mg_width_for_next(mg_cw_next, mg_cw_min)
    end
    to _mg_decode_table(clear_code)
        set mg_dt_table to collections.defaultdict(nothing)
        set mg_dt_index to 0
        while mg_dt_index < clear_code
            set mg_dt_table to collections.put(mg_dt_table, mg_dt_index, [mg_dt_index])
            set mg_dt_index to mg_dt_index + 1
        end
        give back mg_dt_table
    end
    to _mg_table_entry(table, code, clear_code)
        if code < 0 or code > MG_MAX_CODE then
            give back nothing
        end
        if code < clear_code then
            give back [code]
        end
        set mg_te_index to code - (clear_code + 2)
        if mg_te_index < 0 or mg_te_index >= length(table) then
            give back nothing
        end
        give back table[mg_te_index]
    end
    to _mg_limit(options, key, fallback)
        set mg_lim_value to _mg_option(options, key, fallback)
        if mg_lim_value is nothing then
            give back nothing
        end
        set mg_lim_number to _mg_to_whole(mg_lim_value, key)
        if mg_lim_number < 0 then
            _mg_fail(key + " must not be negative")
        end
        give back mg_lim_number
    end
    to _mg_literal_reverse_table(clear_code)
        // Inverse of the initial decoder table: each single-symbol sequence is
        // keyed by its decimal literal text and maps to its code. Dictionary
        // transitions built while encoding use pair keys ("prefix_code,symbol")
        // and are deliberately kept in a separate table below.
        set mg_rt_table to collections.defaultdict(nothing)
        set mg_rt_index to 0
        while mg_rt_index < clear_code
            set mg_rt_table to collections.put(mg_rt_table, to_text(mg_rt_index), mg_rt_index)
            set mg_rt_index to mg_rt_index + 1
        end
        give back mg_rt_table
    end
    to _mg_empty_pair_table()
        give back collections.defaultdict(nothing)
    end
    to _mg_reset_mode(value)
        if value is nothing then
            give back "both"
        end
        if not is_text(value) then
            _mg_fail("mode must be encode, decode, or both")
        end
        set mg_rmode_text to lowercase(text.trim(value))
        if mg_rmode_text is not "encode" and mg_rmode_text is not "decode" and mg_rmode_text is not "both" then
            _mg_fail("mode must be encode, decode, or both")
        end
        give back mg_rmode_text
    end
    to reset_dictionary(min_code_size, mode)
        set mg_rd_arg to min_code_size
        set mg_rd_mode_arg to mode
        if is_record(mg_rd_arg) then
            set mg_rd_record to mg_rd_arg
            if "mode" is in keys(mg_rd_record) and mg_rd_mode_arg is nothing then
                set mg_rd_mode_arg to collections.field(mg_rd_record, "mode")
            end
            if "min_code_size" is in keys(mg_rd_record) then
                set mg_rd_arg to collections.field(mg_rd_record, "min_code_size")
            else if "min" is in keys(mg_rd_record) then
                set mg_rd_arg to collections.field(mg_rd_record, "min")
            else
                _mg_fail("minimum code size record must contain min_code_size or min")
            end
        else if is_record(mg_rd_mode_arg) then
            _mg_fail("mode must be encode, decode, or both")
        end
        set mg_rd_mode to _mg_reset_mode(mg_rd_mode_arg)
        set mg_rd_min to 8
        if mg_rd_arg is not nothing then
            set mg_rd_min to _mg_require_min(mg_rd_arg, "minimum code size")
        end
        set mg_rd_clear to _mg_pow2(mg_rd_min)
        set mg_rd_end to mg_rd_clear + 1
        set mg_rd_next to mg_rd_clear + 2
        set mg_rd_width to mg_rd_min + 1
        set mg_rd_table to _mg_decode_table(mg_rd_clear)
        set mg_rd_literal_reverse to _mg_literal_reverse_table(mg_rd_clear)
        set mg_rd_reverse to _mg_empty_pair_table()
        give back {mode: mg_rd_mode, min_code_size: mg_rd_min, clear_code: mg_rd_clear, clear: mg_rd_clear, end_code: mg_rd_end, eoi_code: mg_rd_end, end_of_information: mg_rd_end, next_code: mg_rd_next, next: mg_rd_next, code_size: mg_rd_width, code_width: mg_rd_width, width: mg_rd_width, overflow: _mg_pow2(mg_rd_width), table: mg_rd_table, dictionary: mg_rd_table, reverse: mg_rd_reverse, transitions: mg_rd_reverse, literal_reverse: mg_rd_literal_reverse, reverse_literals: mg_rd_literal_reverse, entries: mg_rd_next}
    end
    to _mg_option(options, key, fallback)
        if options is not nothing and not is_record(options) then
            _mg_fail("options must be a record or nothing")
        end
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end
    to _mg_option_bool(options, key, fallback)
        set mg_ob_value to _mg_option(options, key, fallback)
        if mg_ob_value is yes then
            give back yes
        end
        if mg_ob_value is no then
            give back no
        end
        _mg_fail(key + " must be yes or no")
    end
    to _mg_text_within_limit(data, max_input, label)
        if max_input is nothing then
            give back yes
        end
        set mg_tl_chars to length(data)
        if mg_tl_chars > max_input then
            _mg_fail("input exceeds max_input of " + to_text(max_input) + " " + label)
        end
        if mg_tl_chars is 0 then
            give back yes
        end
        // Convert in bounded slices whose worst-case UTF-8 expansion is no
        // larger than max_input, so oversized multi-byte input fails before a
        // full allocation or conversion.
        set mg_tl_chunk to math.floor(max_input / 4)
        if mg_tl_chunk < 1 then
            set mg_tl_chunk to 1
        end
        set mg_tl_total to 0
        set mg_tl_pos to 0
        while mg_tl_pos < mg_tl_chars
            set mg_tl_remain to mg_tl_chars - mg_tl_pos
            set mg_tl_take to mg_tl_chunk
            if mg_tl_take > mg_tl_remain then
                set mg_tl_take to mg_tl_remain
            end
            set mg_tl_piece to text.slice(data, mg_tl_pos, mg_tl_take)
            set mg_tl_total to mg_tl_total + length(bytes.from_text(mg_tl_piece))
            if mg_tl_total > max_input then
                _mg_fail("input exceeds max_input of " + to_text(max_input) + " " + label)
            end
            set mg_tl_pos to mg_tl_pos + mg_tl_take
        end
        give back yes
    end
    to _mg_bytes(data, label)
        if is_text(data) then
            give back bytes.from_text(data)
        end
        if not is_list(data) then
            _mg_fail(label + " must be text or a list of byte values")
        end
        set mg_b_out to []
        set mg_b_index to 0
        while mg_b_index < length(data)
            set mg_b_value to _mg_to_whole(data[mg_b_index], "byte at index " + to_text(mg_b_index))
            if mg_b_value < 0 or mg_b_value > 255 then
                _mg_fail("byte at index " + to_text(mg_b_index) + " must be from 0 to 255")
            end
            append("mg_b_out", mg_b_value)
            set mg_b_index to mg_b_index + 1
        end
        give back mg_b_out
    end
    to _mg_indices(data, clear_code, max_input)
        if is_text(data) then
            _mg_text_within_limit(data, max_input, "symbols")
        end
        set mg_i_bytes to _mg_bytes(data, "pixel indices")
        if max_input is not nothing then
            if length(mg_i_bytes) > max_input then
                _mg_fail("input exceeds max_input of " + to_text(max_input) + " symbols")
            end
        end
        set mg_i_out to []
        set mg_i_index to 0
        while mg_i_index < length(mg_i_bytes)
            set mg_i_value to mg_i_bytes[mg_i_index]
            if mg_i_value >= clear_code then
                _mg_fail("pixel index " + to_text(mg_i_value) + " does not fit the " + to_text(clear_code) + "-symbol literal alphabet")
            end
            append("mg_i_out", mg_i_value)
            set mg_i_index to mg_i_index + 1
        end
        give back mg_i_out
    end
    to _mg_codes(data, max_input)
        if not is_list(data) then
            _mg_fail("LZW codes must be a list of whole numbers")
        end
        set mg_c_data to data
        if max_input is not nothing then
            if length(mg_c_data) > max_input then
                _mg_fail("input exceeds max_input of " + to_text(max_input) + " codes")
            end
        end
        set mg_c_out to []
        set mg_c_index to 0
        while mg_c_index < length(mg_c_data)
            set mg_c_value to _mg_to_whole(mg_c_data[mg_c_index], "code at index " + to_text(mg_c_index))
            if mg_c_value < 0 or mg_c_value > MG_MAX_CODE then
                _mg_fail("code at index " + to_text(mg_c_index) + " must be from 0 to 4095")
            end
            append("mg_c_out", mg_c_value)
            set mg_c_index to mg_c_index + 1
        end
        give back mg_c_out
    end
    to _mg_write_code(out, buffer, nbits, code, width, max_output)
        set mg_wc_out to out
        set mg_wc_buffer to buffer + code * _mg_pow2(nbits)
        set mg_wc_nbits to nbits + width
        while mg_wc_nbits >= 8
            append("mg_wc_out", mg_wc_buffer % 256)
            if max_output is not nothing then
                if length(mg_wc_out) > max_output then
                    _mg_fail("encoded output exceeds max_output of " + to_text(max_output) + " bytes")
                end
            end
            set mg_wc_buffer to math.floor(mg_wc_buffer / 256)
            set mg_wc_nbits to mg_wc_nbits - 8
        end
        give back {out: mg_wc_out, buffer: mg_wc_buffer, nbits: mg_wc_nbits}
    end
    to _mg_read_code(data, pos, buffer, nbits, width)
        set mg_rc_pos to pos
        set mg_rc_buffer to buffer
        set mg_rc_nbits to nbits
        while mg_rc_nbits < width
            if mg_rc_pos >= length(data) then
                _mg_fail("compressed data ends before the end-of-information code")
            end
            set mg_rc_buffer to mg_rc_buffer + data[mg_rc_pos] * _mg_pow2(mg_rc_nbits)
            set mg_rc_pos to mg_rc_pos + 1
            set mg_rc_nbits to mg_rc_nbits + 8
        end
        set mg_rc_power to _mg_pow2(width)
        set mg_rc_code to mg_rc_buffer % mg_rc_power
        set mg_rc_buffer to math.floor(mg_rc_buffer / mg_rc_power)
        set mg_rc_nbits to mg_rc_nbits - width
        give back {code: mg_rc_code, pos: mg_rc_pos, buffer: mg_rc_buffer, nbits: mg_rc_nbits}
    end
    to _mg_encode(indices, min_code_size, options)
        set mg_e_clear to _mg_pow2(min_code_size)
        set mg_e_end to mg_e_clear + 1
        set mg_e_max_input to _mg_limit(options, "max_input", MG_DEFAULT_MAX_INPUT)
        set mg_e_max_output to _mg_limit(options, "max_output", MG_DEFAULT_MAX_OUTPUT)
        if mg_e_max_input is not nothing then
            if is_list(indices) or is_text(indices) then
                if length(indices) > mg_e_max_input then
                    _mg_fail("input exceeds max_input of " + to_text(mg_e_max_input) + " symbols")
                end
            end
        end
        set mg_e_data to _mg_indices(indices, mg_e_clear, mg_e_max_input)
        if mg_e_max_input is not nothing then
            if length(mg_e_data) > mg_e_max_input then
                _mg_fail("input exceeds max_input of " + to_text(mg_e_max_input) + " symbols")
            end
        end
        set mg_e_width to min_code_size + 1
        set mg_e_hi to mg_e_end
        set mg_e_overflow to _mg_pow2(mg_e_width)
        set mg_e_pairs to _mg_empty_pair_table()
        set mg_e_out to []
        set mg_e_buffer to 0
        set mg_e_nbits to 0
        set mg_e_written to _mg_write_code(mg_e_out, mg_e_buffer, mg_e_nbits, mg_e_clear, mg_e_width, mg_e_max_output)
        set mg_e_out to mg_e_written.out
        set mg_e_buffer to mg_e_written.buffer
        set mg_e_nbits to mg_e_written.nbits
        if length(mg_e_data) is 0 then
            set mg_e_written to _mg_write_code(mg_e_out, mg_e_buffer, mg_e_nbits, mg_e_end, mg_e_width, mg_e_max_output)
            set mg_e_out to mg_e_written.out
            set mg_e_buffer to mg_e_written.buffer
            set mg_e_nbits to mg_e_written.nbits
        else
            set mg_e_code to mg_e_data[0]
            set mg_e_pos to 1
            while mg_e_pos < length(mg_e_data)
                set mg_e_literal to mg_e_data[mg_e_pos]
                set mg_e_key to to_text(mg_e_code) + "," + to_text(mg_e_literal)
                set mg_e_found to collections.get(mg_e_pairs, mg_e_key)
                if mg_e_found.value is not nothing then
                    set mg_e_code to mg_e_found.value
                    set mg_e_pos to mg_e_pos + 1
                else
                    set mg_e_written to _mg_write_code(mg_e_out, mg_e_buffer, mg_e_nbits, mg_e_code, mg_e_width, mg_e_max_output)
                    set mg_e_out to mg_e_written.out
                    set mg_e_buffer to mg_e_written.buffer
                    set mg_e_nbits to mg_e_written.nbits
                    set mg_e_code to mg_e_literal
                    set mg_e_hi to mg_e_hi + 1
                    if mg_e_hi >= mg_e_overflow and mg_e_width < MG_MAX_CODE_SIZE then
                        set mg_e_width to mg_e_width + 1
                        set mg_e_overflow to _mg_pow2(mg_e_width)
                    end
                    if mg_e_hi > MG_MAX_CODE then
                        set mg_e_written to _mg_write_code(mg_e_out, mg_e_buffer, mg_e_nbits, mg_e_clear, mg_e_width, mg_e_max_output)
                        set mg_e_out to mg_e_written.out
                        set mg_e_buffer to mg_e_written.buffer
                        set mg_e_nbits to mg_e_written.nbits
                        set mg_e_width to min_code_size + 1
                        set mg_e_hi to mg_e_end
                        set mg_e_overflow to _mg_pow2(mg_e_width)
                        set mg_e_pairs to _mg_empty_pair_table()
                        set mg_e_pos to mg_e_pos + 1
                    else
                        set mg_e_pairs to collections.put(mg_e_pairs, mg_e_key, mg_e_hi)
                        set mg_e_pos to mg_e_pos + 1
                    end
                end
            end
            set mg_e_written to _mg_write_code(mg_e_out, mg_e_buffer, mg_e_nbits, mg_e_code, mg_e_width, mg_e_max_output)
            set mg_e_out to mg_e_written.out
            set mg_e_buffer to mg_e_written.buffer
            set mg_e_nbits to mg_e_written.nbits
            set mg_e_hi to mg_e_hi + 1
            if mg_e_hi >= mg_e_overflow and mg_e_width < MG_MAX_CODE_SIZE then
                set mg_e_width to mg_e_width + 1
                set mg_e_overflow to _mg_pow2(mg_e_width)
            end
            if mg_e_hi > MG_MAX_CODE then
                set mg_e_written to _mg_write_code(mg_e_out, mg_e_buffer, mg_e_nbits, mg_e_clear, mg_e_width, mg_e_max_output)
                set mg_e_out to mg_e_written.out
                set mg_e_buffer to mg_e_written.buffer
                set mg_e_nbits to mg_e_written.nbits
                set mg_e_width to min_code_size + 1
                set mg_e_hi to mg_e_end
                set mg_e_overflow to _mg_pow2(mg_e_width)
            end
            set mg_e_written to _mg_write_code(mg_e_out, mg_e_buffer, mg_e_nbits, mg_e_end, mg_e_width, mg_e_max_output)
            set mg_e_out to mg_e_written.out
            set mg_e_buffer to mg_e_written.buffer
            set mg_e_nbits to mg_e_written.nbits
        end
        if mg_e_nbits > 0 then
            append("mg_e_out", mg_e_buffer % 256)
            if mg_e_max_output is not nothing then
                if length(mg_e_out) > mg_e_max_output then
                    _mg_fail("encoded output exceeds max_output of " + to_text(mg_e_max_output) + " bytes")
                end
            end
        end
        give back mg_e_out
    end
    to lzw_encode(indices, min_code_size, options)
        set mg_le_min to _mg_min_or_default(min_code_size)
        set mg_le_out to _mg_encode(indices, mg_le_min, options)
        set mg_le_max_output to _mg_limit(options, "max_output", MG_DEFAULT_MAX_OUTPUT)
        if mg_le_max_output is not nothing then
            if length(mg_le_out) > mg_le_max_output then
                _mg_fail("encoded output exceeds max_output of " + to_text(mg_le_max_output) + " bytes")
            end
        end
        give back mg_le_out
    end
    to _mg_decode_stream(data, min_code_size, unpacked, options)
        set mg_ds_max_output to _mg_limit(options, "max_output", MG_DEFAULT_MAX_OUTPUT)
        set mg_ds_max_input to _mg_limit(options, "max_input", MG_DEFAULT_MAX_INPUT)
        set mg_ds_max_codes to _mg_limit(options, "max_codes", MG_DEFAULT_MAX_CODES)
        set mg_ds_strict to _mg_option_bool(options, "strict", no)
        set mg_ds_input_label to "bytes"
        if unpacked is yes then
            set mg_ds_input_label to "codes"
        end
        if mg_ds_max_input is not nothing then
            if length(data) > mg_ds_max_input then
                _mg_fail("input exceeds max_input of " + to_text(mg_ds_max_input) + " " + mg_ds_input_label)
            end
        end
        set mg_ds_clear to _mg_pow2(min_code_size)
        set mg_ds_end to mg_ds_clear + 1
        set mg_ds_width to min_code_size + 1
        set mg_ds_hi to mg_ds_end
        set mg_ds_overflow to _mg_pow2(mg_ds_width)
        set mg_ds_table to []
        set mg_ds_last to nothing
        set mg_ds_out to []
        set mg_ds_pos to 0
        set mg_ds_buffer to 0
        set mg_ds_nbits to 0
        set mg_ds_initial to no
        set mg_ds_codes_read to 0
        while yes
            if mg_ds_max_codes is not nothing then
                if mg_ds_codes_read >= mg_ds_max_codes then
                    _mg_fail("code count exceeds max_codes of " + to_text(mg_ds_max_codes))
                end
            end
            set mg_ds_codes_read to mg_ds_codes_read + 1
            if unpacked is yes then
                if mg_ds_pos >= length(data) then
                    _mg_fail("code stream ends before the end-of-information code")
                end
                set mg_ds_code to data[mg_ds_pos]
                set mg_ds_pos to mg_ds_pos + 1
                if mg_ds_code >= _mg_pow2(mg_ds_width) then
                    _mg_fail("code " + to_text(mg_ds_code) + " is wider than the current " + to_text(mg_ds_width) + "-bit width")
                end
            else
                set mg_ds_read to _mg_read_code(data, mg_ds_pos, mg_ds_buffer, mg_ds_nbits, mg_ds_width)
                set mg_ds_code to mg_ds_read.code
                set mg_ds_pos to mg_ds_read.pos
                set mg_ds_buffer to mg_ds_read.buffer
                set mg_ds_nbits to mg_ds_read.nbits
                if mg_ds_code >= _mg_pow2(mg_ds_width) then
                    _mg_fail("code " + to_text(mg_ds_code) + " is wider than the current " + to_text(mg_ds_width) + "-bit width")
                end
            end
            if mg_ds_initial is no then
                if mg_ds_code is not mg_ds_clear then
                    _mg_fail("data appears before the initial clear code")
                end
                set mg_ds_initial to yes
            end
            if mg_ds_code is mg_ds_clear then
                set mg_ds_width to min_code_size + 1
                set mg_ds_hi to mg_ds_end
                set mg_ds_overflow to _mg_pow2(mg_ds_width)
                set mg_ds_table to []
                set mg_ds_last to nothing
            else if mg_ds_code is mg_ds_end then
                if mg_ds_strict is yes then
                    if unpacked is yes then
                        if mg_ds_pos < length(data) then
                            _mg_fail("trailing codes after the end-of-information code")
                        end
                    else
                        if mg_ds_buffer is not 0 then
                            _mg_fail("non-zero trailing bits after the end-of-information code")
                        end
                        set mg_ds_tail to mg_ds_pos
                        while mg_ds_tail < length(data)
                            if data[mg_ds_tail] is not 0 then
                                _mg_fail("non-zero trailing bytes after the end-of-information code")
                            end
                            set mg_ds_tail to mg_ds_tail + 1
                        end
                    end
                end
                give back mg_ds_out
            else
                set mg_ds_entry to nothing
                set mg_ds_new_entry to nothing
                set mg_ds_suffix to 0
                if mg_ds_code < mg_ds_clear then
                    set mg_ds_suffix to mg_ds_code
                    set mg_ds_entry to [mg_ds_code]
                else
                    if mg_ds_code > mg_ds_hi then
                        _mg_fail("code " + to_text(mg_ds_code) + " exceeds the next available code " + to_text(mg_ds_hi))
                    end
                    if mg_ds_code is mg_ds_hi then
                        if mg_ds_last is nothing then
                            _mg_fail("code " + to_text(mg_ds_code) + " cannot extend an empty prefix")
                        end
                        set mg_ds_prev to _mg_table_entry(mg_ds_table, mg_ds_last, mg_ds_clear)
                        if mg_ds_prev is nothing then
                            _mg_fail("code " + to_text(mg_ds_last) + " is not in the dictionary")
                        end
                        set mg_ds_entry to push(mg_ds_prev, mg_ds_prev[0])
                        set mg_ds_new_entry to mg_ds_entry
                    else
                        set mg_ds_entry to _mg_table_entry(mg_ds_table, mg_ds_code, mg_ds_clear)
                        if mg_ds_entry is nothing then
                            _mg_fail("code " + to_text(mg_ds_code) + " is not in the dictionary")
                        end
                    end
                    set mg_ds_suffix to mg_ds_entry[0]
                end
                set mg_ds_entry_size to length(mg_ds_entry)
                if mg_ds_max_output is not nothing then
                    if length(mg_ds_out) + mg_ds_entry_size > mg_ds_max_output then
                        _mg_fail("decoded output exceeds max_output of " + to_text(mg_ds_max_output) + " symbols")
                    end
                end
                if mg_ds_last is not nothing and mg_ds_hi <= MG_MAX_CODE then
                    set mg_ds_prev to _mg_table_entry(mg_ds_table, mg_ds_last, mg_ds_clear)
                    if mg_ds_prev is nothing then
                        _mg_fail("code " + to_text(mg_ds_last) + " is not in the dictionary")
                    end
                    if mg_ds_new_entry is nothing then
                        set mg_ds_new_entry to push(mg_ds_prev, mg_ds_suffix)
                    end
                    if length(mg_ds_table) is not mg_ds_hi - (mg_ds_clear + 2) then
                        _mg_fail("dictionary state is inconsistent")
                    end
                    append("mg_ds_table", mg_ds_new_entry)
                end
                set mg_ds_entry_index to 0
                while mg_ds_entry_index < mg_ds_entry_size
                    append("mg_ds_out", mg_ds_entry[mg_ds_entry_index])
                    set mg_ds_entry_index to mg_ds_entry_index + 1
                end
                set mg_ds_last to mg_ds_code
                set mg_ds_hi to mg_ds_hi + 1
                if mg_ds_hi >= mg_ds_overflow and mg_ds_width < MG_MAX_CODE_SIZE then
                    set mg_ds_width to mg_ds_width + 1
                    set mg_ds_overflow to _mg_pow2(mg_ds_width)
                end
                if mg_ds_hi > MG_MAX_CODE + 1 then
                    set mg_ds_hi to MG_MAX_CODE + 1
                end
            end
        end
        give back mg_ds_out
    end
    to lzw_decode_codes(codes, min_code_size, options)
        set mg_ldc_min to _mg_min_or_default(min_code_size)
        set mg_ldc_max_input to _mg_limit(options, "max_input", MG_DEFAULT_MAX_INPUT)
        set mg_ldc_codes to _mg_codes(codes, mg_ldc_max_input)
        give back _mg_decode_stream(mg_ldc_codes, mg_ldc_min, yes, options)
    end
    to lzw_decode(data, min_code_size, options)
        if options is not nothing and not is_record(options) then
            _mg_fail("options must be a record or nothing")
        end
        set mg_ld_arg to data
        set mg_ld_min_arg to min_code_size
        set mg_ld_opts to options
        set mg_ld_force_unpacked to no
        if is_record(data) then
            set mg_ld_record to data
            if "min_code_size" is in keys(mg_ld_record) then
                set mg_ld_min_arg to collections.field(mg_ld_record, "min_code_size")
            else if "min" is in keys(mg_ld_record) then
                set mg_ld_min_arg to collections.field(mg_ld_record, "min")
            end
            if is_record(options) then
                set mg_ld_opts to options
            else
                set mg_ld_opts to mg_ld_record
            end
            if "codes" is in keys(mg_ld_record) then
                set mg_ld_arg to collections.field(mg_ld_record, "codes")
                set mg_ld_force_unpacked to yes
            else if "data" is in keys(mg_ld_record) then
                set mg_ld_arg to collections.field(mg_ld_record, "data")
            else if "bytes" is in keys(mg_ld_record) then
                set mg_ld_arg to collections.field(mg_ld_record, "bytes")
            end
        end
        set mg_ld_min to _mg_min_or_default(mg_ld_min_arg)
        set mg_ld_unpacked to _mg_option_bool(mg_ld_opts, "unpacked", no)
        if mg_ld_force_unpacked is yes then
            set mg_ld_unpacked to yes
            if is_record(options) then
                set mg_ld_codes_flag to _mg_option_bool(options, "codes", no)
                if mg_ld_codes_flag is yes then
                    set mg_ld_unpacked to yes
                end
            end
        else
            set mg_ld_codes_flag to _mg_option_bool(mg_ld_opts, "codes", no)
            if mg_ld_codes_flag is yes then
                set mg_ld_unpacked to yes
            end
        end
        if mg_ld_unpacked is yes then
            give back lzw_decode_codes(mg_ld_arg, mg_ld_min, mg_ld_opts)
        end
        set mg_ld_max_input to _mg_limit(mg_ld_opts, "max_input", MG_DEFAULT_MAX_INPUT)
        if mg_ld_max_input is not nothing then
            if is_list(mg_ld_arg) then
                if length(mg_ld_arg) > mg_ld_max_input then
                    _mg_fail("input exceeds max_input of " + to_text(mg_ld_max_input) + " bytes")
                end
            else if is_text(mg_ld_arg) then
                _mg_text_within_limit(mg_ld_arg, mg_ld_max_input, "bytes")
            end
        end
        set mg_ld_bytes to _mg_bytes(mg_ld_arg, "compressed data")
        if mg_ld_max_input is not nothing then
            if length(mg_ld_bytes) > mg_ld_max_input then
                _mg_fail("input exceeds max_input of " + to_text(mg_ld_max_input) + " bytes")
            end
        end
        give back _mg_decode_stream(mg_ld_bytes, mg_ld_min, no, mg_ld_opts)
    end
    export all
end
