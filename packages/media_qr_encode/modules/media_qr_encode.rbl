// media_qr_encode - pure Redblue QR Code Model 2 encoder.
//
// Byte mode only, versions 1-10, error correction levels L/M/Q/H, all eight
// data masks, automatic version/mask selection, and deterministic text/SVG
// renderers. The implementation follows ISO/IEC 18004:2015 and is an original
// pure-Redblue port of the public algorithms described by Project Nayuki's
// qrcodegen (MIT) and kazuhiko arase's qrcode-generator (MIT).
module media_qr_encode
    constant ECC_LEVELS to ["L", "M", "Q", "H"]

    // Upper bound on the rendered quiet zone. The QR specification recommends
    // four modules, so this is already far beyond normal use. Rejecting
    // pathological widths keeps text/SVG rendering from attempting to allocate
    // unbounded output for values such as 1e300.
    constant MAX_QUIET to 1024

    // Largest byte-mode payload supported by any symbol in this package
    // (version 10, ECC L, which holds 271 data bytes). Longer lists can never
    // fit, so reject them before walking every element. This keeps
    // pathological payloads from turning malformed input into a long scan.
    constant MAX_DATA_BYTES to 271

    // Format information words indexed by [ecc index][mask]. ECC order is
    // L, M, Q, H (the format-bit values are L=1, M=0, Q=3, H=2).
    constant FORMAT_BITS to [
        [30660, 29427, 32170, 30877, 26159, 25368, 27713, 26998],
        [21522, 20773, 24188, 23371, 17913, 16590, 20375, 19104],
        [13663, 12392, 16177, 14854, 9396, 8579, 11994, 11245],
        [5769, 5054, 7399, 6608, 1890, 597, 3340, 2107]
    ]

    // Version information words for versions 7 through 10.
    constant VERSION_INFO to [31892, 34236, 39577, 42195]

    // Alignment-pattern centre coordinates indexed by version - 1.
    constant ALIGNMENT_CENTERS to [
        [],
        [6, 18],
        [6, 22],
        [6, 26],
        [6, 30],
        [6, 34],
        [6, 22, 38],
        [6, 24, 42],
        [6, 26, 46],
        [6, 28, 50]
    ]

    // Error-correction block layout indexed by [version - 1][ecc index].
    // Each group is [number of blocks, data codewords per block,
    // error-correction codewords per block].
    constant BLOCK_SPECS to [
        [[[1, 19, 7]], [[1, 16, 10]], [[1, 13, 13]], [[1, 9, 17]]],
        [[[1, 34, 10]], [[1, 28, 16]], [[1, 22, 22]], [[1, 16, 28]]],
        [[[1, 55, 15]], [[1, 44, 26]], [[2, 17, 18]], [[2, 13, 22]]],
        [[[1, 80, 20]], [[2, 32, 18]], [[2, 24, 26]], [[4, 9, 16]]],
        [[[1, 108, 26]], [[2, 43, 24]], [[2, 15, 18], [2, 16, 18]], [[2, 11, 22], [2, 12, 22]]],
        [[[2, 68, 18]], [[4, 27, 16]], [[4, 19, 24]], [[4, 15, 28]]],
        [[[2, 78, 20]], [[4, 31, 18]], [[2, 14, 18], [4, 15, 18]], [[4, 13, 26], [1, 14, 26]]],
        [[[2, 97, 24]], [[2, 38, 22], [2, 39, 22]], [[4, 18, 22], [2, 19, 22]], [[4, 14, 26], [2, 15, 26]]],
        [[[2, 116, 30]], [[3, 36, 22], [2, 37, 22]], [[4, 16, 20], [4, 17, 20]], [[4, 12, 24], [4, 13, 24]]],
        [[[2, 68, 18], [2, 69, 18]], [[4, 43, 26], [1, 44, 26]], [[6, 19, 24], [2, 20, 24]], [[6, 15, 28], [2, 16, 28]]]
    ]

    set _qr_generator_cache to collections.defaultdict(nothing)

    to _qr_fail(reason)
        assert(no, "media_qr_encode: " + reason)
        give back nothing
    end

    to _qr_is_integer(value)
        if value is yes then
            give back no
        end
        if value is no then
            give back no
        end
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        set qr_ii_floor to nothing
        try
            set qr_ii_floor to math.floor(value)
        catch problem
            give back no
        end
        if qr_ii_floor is nothing then
            give back no
        end
        if value is not qr_ii_floor then
            give back no
        end
        give back yes
    end

    to _qr_require_integer(value, label)
        if not _qr_is_integer(value) then
            _qr_fail(label + " must be a whole number")
        end
        give back value
    end

    to _qr_has_dark(seq)
        for each qr_hd_item in seq
            if qr_hd_item is 1 then
                give back yes
            end
        end
        give back no
    end

    to _qr_repeat(value, count)
        set qr_rp_out to ""
        set qr_rp_index to 0
        while qr_rp_index < count
            set qr_rp_out to qr_rp_out + value
            set qr_rp_index to qr_rp_index + 1
        end
        give back qr_rp_out
    end

    to _qr_ecc_text(value)
        if not is_text(value) then
            _qr_fail("ecc must be one of L, M, Q, H")
        end
        set qr_et_name to uppercase(trim(value))
        if not (qr_et_name is in ECC_LEVELS) then
            _qr_fail("ecc must be one of L, M, Q, H")
        end
        give back qr_et_name
    end

    to _qr_ecc_index(ecc)
        set qr_ei_index to 0
        while qr_ei_index < 4
            if ECC_LEVELS[qr_ei_index] is ecc then
                give back qr_ei_index
            end
            set qr_ei_index to qr_ei_index + 1
        end
        _qr_fail("unknown ECC level")
        give back 0
    end

    to _qr_options(options)
        set qr_op_ecc to "M"
        set qr_op_version to nothing
        set qr_op_mask to nothing
        set qr_op_quiet to 4
        if options is nothing then
            give back {ecc: qr_op_ecc, version: qr_op_version, mask: qr_op_mask, quiet: qr_op_quiet}
        end
        if is_text(options) then
            set qr_op_ecc to _qr_ecc_text(options)
            give back {ecc: qr_op_ecc, version: qr_op_version, mask: qr_op_mask, quiet: qr_op_quiet}
        end
        if not is_record(options) then
            _qr_fail("options must be an ECC string or a record")
        end
        for each qr_op_key in keys(options)
            if qr_op_key is not "ecc" and qr_op_key is not "version" and qr_op_key is not "mask" and qr_op_key is not "quiet" then
                _qr_fail("unknown option: " + to_text(qr_op_key))
            end
        end
        if "ecc" is in keys(options) then
            set qr_op_raw_ecc to collections.field(options, "ecc")
            if qr_op_raw_ecc is not nothing then
                set qr_op_ecc to _qr_ecc_text(qr_op_raw_ecc)
            end
        end
        if "version" is in keys(options) then
            set qr_op_raw_version to collections.field(options, "version")
            if qr_op_raw_version is not nothing then
                _qr_require_integer(qr_op_raw_version, "version")
                if qr_op_raw_version < 1 or qr_op_raw_version > 10 then
                    _qr_fail("version must be between 1 and 10")
                end
                set qr_op_version to qr_op_raw_version
            end
        end
        if "mask" is in keys(options) then
            set qr_op_raw_mask to collections.field(options, "mask")
            if qr_op_raw_mask is not nothing then
                _qr_require_integer(qr_op_raw_mask, "mask")
                if qr_op_raw_mask < 0 or qr_op_raw_mask > 7 then
                    _qr_fail("mask must be between 0 and 7")
                end
                set qr_op_mask to qr_op_raw_mask
            end
        end
        if "quiet" is in keys(options) then
            set qr_op_raw_quiet to collections.field(options, "quiet")
            if qr_op_raw_quiet is not nothing then
                _qr_require_integer(qr_op_raw_quiet, "quiet")
                if qr_op_raw_quiet < 0 then
                    _qr_fail("quiet must not be negative")
                end
                if qr_op_raw_quiet > MAX_QUIET then
                    _qr_fail("quiet must be at most " + to_text(MAX_QUIET))
                end
                set qr_op_quiet to qr_op_raw_quiet
            end
        end
        give back {ecc: qr_op_ecc, version: qr_op_version, mask: qr_op_mask, quiet: qr_op_quiet}
    end

    to _qr_data_bytes(data)
        if is_text(data) then
            give back bytes.from_text(data)
        end
        if not is_list(data) then
            _qr_fail("data must be text or a list of byte values")
        end
        if length(data) > MAX_DATA_BYTES then
            _qr_fail("data too long for versions 1 through 10")
        end
        set qr_db_out to []
        set qr_db_index to 0
        while qr_db_index < length(data)
            set qr_db_item to data[qr_db_index]
            if not _qr_is_integer(qr_db_item) then
                _qr_fail("byte at index " + to_text(qr_db_index) + " must be a whole number between 0 and 255")
            end
            if qr_db_item < 0 or qr_db_item > 255 then
                _qr_fail("byte at index " + to_text(qr_db_index) + " must be between 0 and 255")
            end
            set qr_db_out to push(qr_db_out, qr_db_item)
            set qr_db_index to qr_db_index + 1
        end
        give back qr_db_out
    end

    to _qr_data_codewords(version, ecc_index)
        set qr_dc_total to 0
        for each qr_dc_group in BLOCK_SPECS[version - 1][ecc_index]
            set qr_dc_total to qr_dc_total + qr_dc_group[0] * qr_dc_group[1]
        end
        give back qr_dc_total
    end

    to _qr_count_bits(version)
        if version <= 9 then
            give back 8
        end
        give back 16
    end

    to _qr_capacity_bytes(version, ecc_index)
        set qr_cb_bits to _qr_data_codewords(version, ecc_index) * 8
        give back math.floor((qr_cb_bits - 4 - _qr_count_bits(version)) / 8)
    end

    to _qr_choose_version(byte_length, ecc_index, forced)
        if forced is not nothing then
            if byte_length > _qr_capacity_bytes(forced, ecc_index) then
                _qr_fail("data too long for version " + to_text(forced) + " at " + ECC_LEVELS[ecc_index] + " ecc")
            end
            give back forced
        end
        set qr_cv_version to 1
        while qr_cv_version <= 10
            if byte_length <= _qr_capacity_bytes(qr_cv_version, ecc_index) then
                give back qr_cv_version
            end
            set qr_cv_version to qr_cv_version + 1
        end
        _qr_fail("data too long for versions 1 through 10")
        give back 10
    end

    to _qr_config(data, options)
        set qr_cfg_bytes to _qr_data_bytes(data)
        set qr_cfg_options to _qr_options(options)
        set qr_cfg_ecc_index to _qr_ecc_index(qr_cfg_options.ecc)
        set qr_cfg_version to _qr_choose_version(length(qr_cfg_bytes), qr_cfg_ecc_index, qr_cfg_options.version)
        give back {bytes: qr_cfg_bytes, ecc: qr_cfg_options.ecc, ecc_index: qr_cfg_ecc_index, version: qr_cfg_version, mask: qr_cfg_options.mask, quiet: qr_cfg_options.quiet}
    end

    to _qr_xor(left, right)
        set qr_xo_left to left
        set qr_xo_right to right
        set qr_xo_result to 0
        set qr_xo_place to 1
        while qr_xo_left > 0 or qr_xo_right > 0
            if qr_xo_left % 2 is not qr_xo_right % 2 then
                set qr_xo_result to qr_xo_result + qr_xo_place
            end
            set qr_xo_left to math.floor(qr_xo_left / 2)
            set qr_xo_right to math.floor(qr_xo_right / 2)
            set qr_xo_place to qr_xo_place * 2
        end
        give back qr_xo_result
    end

    to _qr_gf_mul(left, right)
        set qr_gm_a to left
        set qr_gm_b to right
        set qr_gm_result to 0
        set qr_gm_step to 0
        while qr_gm_step < 8
            if qr_gm_b % 2 is 1 then
                set qr_gm_result to _qr_xor(qr_gm_result, qr_gm_a)
            end
            set qr_gm_b to math.floor(qr_gm_b / 2)
            set qr_gm_a to qr_gm_a * 2
            if qr_gm_a >= 256 then
                set qr_gm_a to _qr_xor(qr_gm_a, 285)
            end
            set qr_gm_step to qr_gm_step + 1
        end
        give back qr_gm_result
    end

    to _qr_rs_generator(degree)
        set qr_rg_key to to_text(degree)
        set qr_rg_cached to collections.get(_qr_generator_cache, qr_rg_key)
        if qr_rg_cached.value is not nothing then
            give back qr_rg_cached.value
        end
        set qr_rg_poly to [1]
        set qr_rg_root to 1
        set qr_rg_degree to 0
        while qr_rg_degree < degree
            set qr_rg_next to []
            set qr_rg_next to push(qr_rg_next, qr_rg_poly[0])
            set qr_rg_index to 1
            while qr_rg_index <= length(qr_rg_poly)
                set qr_rg_high to 0
                if qr_rg_index < length(qr_rg_poly) then
                    set qr_rg_high to qr_rg_poly[qr_rg_index]
                end
                set qr_rg_next to push(qr_rg_next, _qr_xor(qr_rg_high, _qr_gf_mul(qr_rg_poly[qr_rg_index - 1], qr_rg_root)))
                set qr_rg_index to qr_rg_index + 1
            end
            set qr_rg_poly to qr_rg_next
            set qr_rg_root to _qr_gf_mul(qr_rg_root, 2)
            set qr_rg_degree to qr_rg_degree + 1
        end
        set _qr_generator_cache to collections.put(_qr_generator_cache, qr_rg_key, qr_rg_poly)
        give back qr_rg_poly
    end

    to _qr_rs_remainder(data, degree)
        set qr_rr_poly to _qr_rs_generator(degree)
        set qr_rr_work to []
        for each qr_rr_byte in data
            set qr_rr_work to push(qr_rr_work, qr_rr_byte)
        end
        set qr_rr_pad to 0
        while qr_rr_pad < degree
            set qr_rr_work to push(qr_rr_work, 0)
            set qr_rr_pad to qr_rr_pad + 1
        end
        set qr_rr_index to 0
        while qr_rr_index < length(data)
            set qr_rr_coef to qr_rr_work[qr_rr_index]
            if qr_rr_coef is not 0 then
                set qr_rr_j to 0
                while qr_rr_j <= degree
                    set qr_rr_work to _qr_row_set(qr_rr_work, qr_rr_index + qr_rr_j, _qr_xor(qr_rr_work[qr_rr_index + qr_rr_j], _qr_gf_mul(qr_rr_poly[qr_rr_j], qr_rr_coef)))
                    set qr_rr_j to qr_rr_j + 1
                end
            end
            set qr_rr_index to qr_rr_index + 1
        end
        set qr_rr_out to []
        set qr_rr_take to length(data)
        while qr_rr_take < length(qr_rr_work)
            set qr_rr_out to push(qr_rr_out, qr_rr_work[qr_rr_take])
            set qr_rr_take to qr_rr_take + 1
        end
        give back qr_rr_out
    end

    to _qr_data_codeword_list(bytes, version, ecc_index)
        set qr_dl_bits to []
        set qr_dl_bits to push(qr_dl_bits, 0)
        set qr_dl_bits to push(qr_dl_bits, 1)
        set qr_dl_bits to push(qr_dl_bits, 0)
        set qr_dl_bits to push(qr_dl_bits, 0)
        set qr_dl_count to length(bytes)
        set qr_dl_count_bits to _qr_count_bits(version)
        set qr_dl_shift to qr_dl_count_bits - 1
        while qr_dl_shift >= 0
            set qr_dl_bits to push(qr_dl_bits, math.floor(qr_dl_count / math.pow(2, qr_dl_shift)) % 2)
            set qr_dl_shift to qr_dl_shift - 1
        end
        for each qr_dl_byte in bytes
            set qr_dl_shift to 7
            while qr_dl_shift >= 0
                set qr_dl_bits to push(qr_dl_bits, math.floor(qr_dl_byte / math.pow(2, qr_dl_shift)) % 2)
                set qr_dl_shift to qr_dl_shift - 1
            end
        end
        set qr_dl_capacity to _qr_data_codewords(version, ecc_index) * 8
        set qr_dl_terminator to 0
        while qr_dl_terminator < 4 and length(qr_dl_bits) < qr_dl_capacity
            set qr_dl_bits to push(qr_dl_bits, 0)
            set qr_dl_terminator to qr_dl_terminator + 1
        end
        while length(qr_dl_bits) % 8 is not 0
            set qr_dl_bits to push(qr_dl_bits, 0)
        end
        set qr_dl_out to []
        set qr_dl_index to 0
        while qr_dl_index < length(qr_dl_bits)
            set qr_dl_value to 0
            set qr_dl_bit to 0
            while qr_dl_bit < 8
                set qr_dl_value to qr_dl_value * 2 + qr_dl_bits[qr_dl_index + qr_dl_bit]
                set qr_dl_bit to qr_dl_bit + 1
            end
            set qr_dl_out to push(qr_dl_out, qr_dl_value)
            set qr_dl_index to qr_dl_index + 8
        end
        set qr_dl_pad_count to 0
        while length(qr_dl_out) < _qr_data_codewords(version, ecc_index)
            if qr_dl_pad_count % 2 is 0 then
                set qr_dl_out to push(qr_dl_out, 236)
            else
                set qr_dl_out to push(qr_dl_out, 17)
            end
            set qr_dl_pad_count to qr_dl_pad_count + 1
        end
        give back qr_dl_out
    end

    to _qr_final_codewords(cfg)
        set qr_fc_data to _qr_data_codeword_list(cfg.bytes, cfg.version, cfg.ecc_index)
        set qr_fc_specs to BLOCK_SPECS[cfg.version - 1][cfg.ecc_index]
        set qr_fc_data_blocks to []
        set qr_fc_ecc_blocks to []
        set qr_fc_offset to 0
        for each qr_fc_group in qr_fc_specs
            set qr_fc_block to 0
            while qr_fc_block < qr_fc_group[0]
                set qr_fc_block_data to []
                set qr_fc_take to 0
                while qr_fc_take < qr_fc_group[1]
                    set qr_fc_block_data to push(qr_fc_block_data, qr_fc_data[qr_fc_offset])
                    set qr_fc_offset to qr_fc_offset + 1
                    set qr_fc_take to qr_fc_take + 1
                end
                set qr_fc_data_blocks to push(qr_fc_data_blocks, qr_fc_block_data)
                set qr_fc_ecc_blocks to push(qr_fc_ecc_blocks, _qr_rs_remainder(qr_fc_block_data, qr_fc_group[2]))
                set qr_fc_block to qr_fc_block + 1
            end
        end
        set qr_fc_max_data to 0
        for each qr_fc_block_data in qr_fc_data_blocks
            if length(qr_fc_block_data) > qr_fc_max_data then
                set qr_fc_max_data to length(qr_fc_block_data)
            end
        end
        set qr_fc_out to []
        set qr_fc_index to 0
        while qr_fc_index < qr_fc_max_data
            for each qr_fc_block_data in qr_fc_data_blocks
                if qr_fc_index < length(qr_fc_block_data) then
                    set qr_fc_out to push(qr_fc_out, qr_fc_block_data[qr_fc_index])
                end
            end
            set qr_fc_index to qr_fc_index + 1
        end
        set qr_fc_max_ecc to 0
        for each qr_fc_block_ecc in qr_fc_ecc_blocks
            if length(qr_fc_block_ecc) > qr_fc_max_ecc then
                set qr_fc_max_ecc to length(qr_fc_block_ecc)
            end
        end
        set qr_fc_index to 0
        while qr_fc_index < qr_fc_max_ecc
            for each qr_fc_block_ecc in qr_fc_ecc_blocks
                if qr_fc_index < length(qr_fc_block_ecc) then
                    set qr_fc_out to push(qr_fc_out, qr_fc_block_ecc[qr_fc_index])
                end
            end
            set qr_fc_index to qr_fc_index + 1
        end
        give back qr_fc_out
    end

    to _qr_empty_matrix(size, value)
        set qr_em_rows to []
        set qr_em_y to 0
        while qr_em_y < size
            set qr_em_row to []
            set qr_em_x to 0
            while qr_em_x < size
                set qr_em_row to push(qr_em_row, value)
                set qr_em_x to qr_em_x + 1
            end
            set qr_em_rows to push(qr_em_rows, qr_em_row)
            set qr_em_y to qr_em_y + 1
        end
        give back qr_em_rows
    end

    to _qr_empty_matrix_record(size, value)
        set qr_emr_out to collections.defaultdict("")
        set qr_emr_row to _qr_repeat(to_text(value), size)
        set qr_emr_y to 0
        while qr_emr_y < size
            set qr_emr_out to collections.put(qr_emr_out, to_text(qr_emr_y), qr_emr_row)
            set qr_emr_y to qr_emr_y + 1
        end
        give back qr_emr_out
    end

    to _qr_matrix_to_list(matrix, size)
        set qr_ml_out to []
        set qr_ml_y to 0
        while qr_ml_y < size
            set qr_ml_row_text to collections.get(matrix, to_text(qr_ml_y)).value
            set qr_ml_row to []
            set qr_ml_x to 0
            while qr_ml_x < size
                set qr_ml_bit to 0
                if text.slice(qr_ml_row_text, qr_ml_x, 1) is "1" then
                    set qr_ml_bit to 1
                end
                set qr_ml_row to push(qr_ml_row, qr_ml_bit)
                set qr_ml_x to qr_ml_x + 1
            end
            set qr_ml_out to push(qr_ml_out, qr_ml_row)
            set qr_ml_y to qr_ml_y + 1
        end
        give back qr_ml_out
    end

    to _qr_row_set(row, x, value)
        set qr_rs_out to []
        set qr_rs_index to 0
        while qr_rs_index < length(row)
            if qr_rs_index is x then
                set qr_rs_out to push(qr_rs_out, value)
            else
                set qr_rs_out to push(qr_rs_out, row[qr_rs_index])
            end
            set qr_rs_index to qr_rs_index + 1
        end
        give back qr_rs_out
    end

    to _qr_set(matrix, x, y, value)
        set qr_st_token to to_text(value)
        if value is yes then
            set qr_st_token to "1"
        end
        if value is no then
            set qr_st_token to "0"
        end
        if is_record(matrix) then
            set qr_st_key to to_text(y)
            set qr_st_row to collections.get(matrix, qr_st_key).value
            set qr_st_left to text.slice(qr_st_row, 0, x)
            set qr_st_right to text.slice(qr_st_row, x + 1, length(qr_st_row) - x - 1)
            give back collections.put(matrix, qr_st_key, qr_st_left + qr_st_token + qr_st_right)
        end
        set qr_st_out to []
        set qr_st_index to 0
        while qr_st_index < length(matrix)
            if qr_st_index is y then
                set qr_st_out to push(qr_st_out, _qr_row_set(matrix[qr_st_index], x, value))
            else
                set qr_st_out to push(qr_st_out, matrix[qr_st_index])
            end
            set qr_st_index to qr_st_index + 1
        end
        give back qr_st_out
    end

    to _qr_draw_finder(matrix, size, cx, cy)
        set qr_df_dy to -4
        while qr_df_dy <= 4
            set qr_df_dx to -4
            while qr_df_dx <= 4
                set qr_df_x to cx + qr_df_dx
                set qr_df_y to cy + qr_df_dy
                if qr_df_x >= 0 and qr_df_x < size and qr_df_y >= 0 and qr_df_y < size then
                    set qr_df_dist to abs(qr_df_dx)
                    if abs(qr_df_dy) > qr_df_dist then
                        set qr_df_dist to abs(qr_df_dy)
                    end
                    set qr_df_dark to 0
                    if qr_df_dist is not 2 and qr_df_dist is not 4 then
                        set qr_df_dark to 1
                    end
                    set matrix to _qr_set(matrix, qr_df_x, qr_df_y, qr_df_dark)
                end
                set qr_df_dx to qr_df_dx + 1
            end
            set qr_df_dy to qr_df_dy + 1
        end
        give back matrix
    end

    to _qr_draw_alignment(matrix, size, cx, cy)
        set qr_da_dy to -2
        while qr_da_dy <= 2
            set qr_da_dx to -2
            while qr_da_dx <= 2
                set qr_da_x to cx + qr_da_dx
                set qr_da_y to cy + qr_da_dy
                if qr_da_x >= 0 and qr_da_x < size and qr_da_y >= 0 and qr_da_y < size then
                    set qr_da_dist to abs(qr_da_dx)
                    if abs(qr_da_dy) > qr_da_dist then
                        set qr_da_dist to abs(qr_da_dy)
                    end
                    set qr_da_dark to 1
                    if qr_da_dist is 1 then
                        set qr_da_dark to 0
                    end
                    set matrix to _qr_set(matrix, qr_da_x, qr_da_y, qr_da_dark)
                end
                set qr_da_dx to qr_da_dx + 1
            end
            set qr_da_dy to qr_da_dy + 1
        end
        give back matrix
    end

    to _qr_is_alignment_corner(cx, cy, size)
        if cx is 6 and cy is 6 then
            give back yes
        end
        if cx is 6 and cy is size - 7 then
            give back yes
        end
        if cx is size - 7 and cy is 6 then
            give back yes
        end
        give back no
    end

    to _qr_draw_function_patterns(matrix, func, size, version)
        set qr_fp_index to 0
        while qr_fp_index < size
            set qr_fp_bit to 0
            if qr_fp_index % 2 is 0 then
                set qr_fp_bit to 1
            end
            set matrix to _qr_set(matrix, qr_fp_index, 6, qr_fp_bit)
            set matrix to _qr_set(matrix, 6, qr_fp_index, qr_fp_bit)
            set func to _qr_set(func, qr_fp_index, 6, yes)
            set func to _qr_set(func, 6, qr_fp_index, yes)
            set qr_fp_index to qr_fp_index + 1
        end
        set matrix to _qr_draw_finder(matrix, size, 3, 3)
        set matrix to _qr_draw_finder(matrix, size, size - 4, 3)
        set matrix to _qr_draw_finder(matrix, size, 3, size - 4)
        set qr_fp_dy to -4
        while qr_fp_dy <= 4
            set qr_fp_dx to -4
            while qr_fp_dx <= 4
                set qr_fp_fx1 to 3 + qr_fp_dx
                set qr_fp_fy1 to 3 + qr_fp_dy
                set qr_fp_fx2 to size - 4 + qr_fp_dx
                set qr_fp_fy2 to 3 + qr_fp_dy
                set qr_fp_fx3 to 3 + qr_fp_dx
                set qr_fp_fy3 to size - 4 + qr_fp_dy
                if qr_fp_fx1 >= 0 and qr_fp_fx1 < size and qr_fp_fy1 >= 0 and qr_fp_fy1 < size then
                    set func to _qr_set(func, qr_fp_fx1, qr_fp_fy1, yes)
                end
                if qr_fp_fx2 >= 0 and qr_fp_fx2 < size and qr_fp_fy2 >= 0 and qr_fp_fy2 < size then
                    set func to _qr_set(func, qr_fp_fx2, qr_fp_fy2, yes)
                end
                if qr_fp_fx3 >= 0 and qr_fp_fx3 < size and qr_fp_fy3 >= 0 and qr_fp_fy3 < size then
                    set func to _qr_set(func, qr_fp_fx3, qr_fp_fy3, yes)
                end
                set qr_fp_dx to qr_fp_dx + 1
            end
            set qr_fp_dy to qr_fp_dy + 1
        end
        for each qr_fp_cx in ALIGNMENT_CENTERS[version - 1]
            for each qr_fp_cy in ALIGNMENT_CENTERS[version - 1]
                if not _qr_is_alignment_corner(qr_fp_cx, qr_fp_cy, size) then
                    set matrix to _qr_draw_alignment(matrix, size, qr_fp_cx, qr_fp_cy)
                    set qr_fp_ay to -2
                    while qr_fp_ay <= 2
                        set qr_fp_ax to -2
                        while qr_fp_ax <= 2
                            set func to _qr_set(func, qr_fp_cx + qr_fp_ax, qr_fp_cy + qr_fp_ay, yes)
                            set qr_fp_ax to qr_fp_ax + 1
                        end
                        set qr_fp_ay to qr_fp_ay + 1
                    end
                end
            end
        end
        set qr_fp_index to 0
        while qr_fp_index < 9
            set func to _qr_set(func, 8, qr_fp_index, yes)
            set func to _qr_set(func, qr_fp_index, 8, yes)
            set qr_fp_index to qr_fp_index + 1
        end
        set qr_fp_index to 0
        while qr_fp_index < 8
            set func to _qr_set(func, size - 1 - qr_fp_index, 8, yes)
            set func to _qr_set(func, 8, size - 1 - qr_fp_index, yes)
            set qr_fp_index to qr_fp_index + 1
        end
        set func to _qr_set(func, 8, size - 8, yes)
        if version >= 7 then
            set qr_fp_index to 0
            while qr_fp_index < 6
                set func to _qr_set(func, size - 11, qr_fp_index, yes)
                set func to _qr_set(func, size - 10, qr_fp_index, yes)
                set func to _qr_set(func, size - 9, qr_fp_index, yes)
                set func to _qr_set(func, qr_fp_index, size - 11, yes)
                set func to _qr_set(func, qr_fp_index, size - 10, yes)
                set func to _qr_set(func, qr_fp_index, size - 9, yes)
                set qr_fp_index to qr_fp_index + 1
            end
        end
        give back {matrix: matrix, func: func}
    end

    to _qr_place_data(matrix, func, size, codewords)
        set qr_pd_bits to []
        for each qr_pd_byte in codewords
            set qr_pd_shift to 7
            while qr_pd_shift >= 0
                set qr_pd_bits to push(qr_pd_bits, math.floor(qr_pd_byte / math.pow(2, qr_pd_shift)) % 2)
                set qr_pd_shift to qr_pd_shift - 1
            end
        end
        set qr_pd_index to 0
        set qr_pd_right to size - 1
        while qr_pd_right >= 1
            if qr_pd_right is 6 then
                set qr_pd_right to 5
            end
            set qr_pd_vert to 0
            while qr_pd_vert < size
                set qr_pd_j to 0
                while qr_pd_j < 2
                    set qr_pd_x to qr_pd_right - qr_pd_j
                    set qr_pd_upward to no
                    if (qr_pd_right + 1) % 4 < 2 then
                        set qr_pd_upward to yes
                    end
                    set qr_pd_y to qr_pd_vert
                    if qr_pd_upward then
                        set qr_pd_y to size - 1 - qr_pd_vert
                    end
                    if func[qr_pd_y][qr_pd_x] is 0 and qr_pd_index < length(qr_pd_bits) then
                        set matrix to _qr_set(matrix, qr_pd_x, qr_pd_y, qr_pd_bits[qr_pd_index])
                        set qr_pd_index to qr_pd_index + 1
                    end
                    set qr_pd_j to qr_pd_j + 1
                end
                set qr_pd_vert to qr_pd_vert + 1
            end
            set qr_pd_right to qr_pd_right - 2
        end
        give back matrix
    end

    to _qr_mask_bit(mask, x, y)
        if mask is 0 then
            give back (x + y) % 2 is 0
        end
        if mask is 1 then
            give back y % 2 is 0
        end
        if mask is 2 then
            give back x % 3 is 0
        end
        if mask is 3 then
            give back (x + y) % 3 is 0
        end
        if mask is 4 then
            give back (math.floor(y / 2) + math.floor(x / 3)) % 2 is 0
        end
        if mask is 5 then
            give back (x * y) % 2 + (x * y) % 3 is 0
        end
        if mask is 6 then
            give back ((x * y) % 2 + (x * y) % 3) % 2 is 0
        end
        give back ((x + y) % 2 + (x * y) % 3) % 2 is 0
    end

    to _qr_apply_mask(matrix, func, size, mask)
        set qr_am_out to []
        set qr_am_y to 0
        while qr_am_y < size
            set qr_am_row to []
            set qr_am_x to 0
            while qr_am_x < size
                set qr_am_value to matrix[qr_am_y][qr_am_x]
                if func[qr_am_y][qr_am_x] is 0 then
                    if _qr_mask_bit(mask, qr_am_x, qr_am_y) then
                        set qr_am_value to 1 - qr_am_value
                    end
                end
                set qr_am_row to push(qr_am_row, qr_am_value)
                set qr_am_x to qr_am_x + 1
            end
            set qr_am_out to push(qr_am_out, qr_am_row)
            set qr_am_y to qr_am_y + 1
        end
        give back qr_am_out
    end

    to _qr_find_sequence(seq, pattern, start)
        set qr_fs_index to start
        while qr_fs_index + length(pattern) <= length(seq)
            set qr_fs_match to yes
            set qr_fs_j to 0
            while qr_fs_j < length(pattern)
                if seq[qr_fs_index + qr_fs_j] is not pattern[qr_fs_j] then
                    set qr_fs_match to no
                end
                set qr_fs_j to qr_fs_j + 1
            end
            if qr_fs_match then
                give back qr_fs_index
            end
            set qr_fs_index to qr_fs_index + 1
        end
        give back -1
    end

    to _qr_run_add(history, run_length, size)
        set qr_ra_length to run_length
        if history[0] is 0 then
            set qr_ra_length to qr_ra_length + size
        end
        set qr_ra_out to [qr_ra_length]
        set qr_ra_index to 0
        while qr_ra_index < 6
            set qr_ra_out to push(qr_ra_out, history[qr_ra_index])
            set qr_ra_index to qr_ra_index + 1
        end
        give back qr_ra_out
    end

    to _qr_run_patterns(history)
        set qr_rp_n to history[1]
        set qr_rp_core to no
        if qr_rp_n > 0 and history[2] is qr_rp_n and history[3] is qr_rp_n * 3 and history[4] is qr_rp_n and history[5] is qr_rp_n then
            set qr_rp_core to yes
        end
        set qr_rp_count to 0
        if qr_rp_core and history[0] >= qr_rp_n * 4 and history[6] >= qr_rp_n then
            set qr_rp_count to qr_rp_count + 1
        end
        if qr_rp_core and history[6] >= qr_rp_n * 4 and history[0] >= qr_rp_n then
            set qr_rp_count to qr_rp_count + 1
        end
        give back qr_rp_count
    end

    to _qr_line_penalty(line, size)
        set qr_lp_n1 to 0
        set qr_lp_n3 to 0
        set qr_lp_history to [0, 0, 0, 0, 0, 0, 0]
        set qr_lp_color to 0
        set qr_lp_run to 0
        set qr_lp_index to 0
        while qr_lp_index < size
            set qr_lp_bit to line[qr_lp_index]
            if qr_lp_bit is qr_lp_color then
                set qr_lp_run to qr_lp_run + 1
                if qr_lp_run is 5 then
                    set qr_lp_n1 to qr_lp_n1 + 3
                else if qr_lp_run > 5 then
                    set qr_lp_n1 to qr_lp_n1 + 1
                end
            else
                set qr_lp_history to _qr_run_add(qr_lp_history, qr_lp_run, size)
                if qr_lp_color is 0 then
                    set qr_lp_n3 to qr_lp_n3 + _qr_run_patterns(qr_lp_history) * 40
                end
                set qr_lp_color to qr_lp_bit
                set qr_lp_run to 1
            end
            set qr_lp_index to qr_lp_index + 1
        end
        if qr_lp_color is 1 then
            set qr_lp_history to _qr_run_add(qr_lp_history, qr_lp_run, size)
            set qr_lp_run to 0
        end
        set qr_lp_run to qr_lp_run + size
        set qr_lp_history to _qr_run_add(qr_lp_history, qr_lp_run, size)
        set qr_lp_n3 to qr_lp_n3 + _qr_run_patterns(qr_lp_history) * 40
        give back {n1: qr_lp_n1, n3: qr_lp_n3}
    end

    to _qr_penalty(matrix)
        set qr_pe_size to length(matrix)
        set qr_pe_n1 to 0
        set qr_pe_n2 to 0
        set qr_pe_n3 to 0
        set qr_pe_dark to 0
        set qr_pe_y to 0
        while qr_pe_y < qr_pe_size
            set qr_pe_row to matrix[qr_pe_y]
            set qr_pe_col to []
            set qr_pe_x to 0
            while qr_pe_x < qr_pe_size
                set qr_pe_col to push(qr_pe_col, matrix[qr_pe_x][qr_pe_y])
                set qr_pe_x to qr_pe_x + 1
            end
            set qr_pe_row_penalty to _qr_line_penalty(qr_pe_row, qr_pe_size)
            set qr_pe_col_penalty to _qr_line_penalty(qr_pe_col, qr_pe_size)
            set qr_pe_n1 to qr_pe_n1 + qr_pe_row_penalty.n1 + qr_pe_col_penalty.n1
            set qr_pe_n3 to qr_pe_n3 + qr_pe_row_penalty.n3 + qr_pe_col_penalty.n3
            set qr_pe_x to 0
            while qr_pe_x < qr_pe_size
                set qr_pe_dark to qr_pe_dark + matrix[qr_pe_y][qr_pe_x]
                if qr_pe_y > 0 and qr_pe_x > 0 then
                    if matrix[qr_pe_y][qr_pe_x] is matrix[qr_pe_y][qr_pe_x - 1] and matrix[qr_pe_y][qr_pe_x] is matrix[qr_pe_y - 1][qr_pe_x] and matrix[qr_pe_y][qr_pe_x] is matrix[qr_pe_y - 1][qr_pe_x - 1] then
                        set qr_pe_n2 to qr_pe_n2 + 3
                    end
                end
                set qr_pe_x to qr_pe_x + 1
            end
            set qr_pe_y to qr_pe_y + 1
        end
        set qr_pe_total to qr_pe_size * qr_pe_size
        set qr_pe_k to math.floor((abs(qr_pe_dark * 20 - qr_pe_total * 10) + qr_pe_total - 1) / qr_pe_total) - 1
        set qr_pe_n4 to qr_pe_k * 10
        give back qr_pe_n1 + qr_pe_n2 + qr_pe_n3 + qr_pe_n4
    end

    to _qr_best_mask(matrix, func, size, version, ecc_index)
        set qr_bm_best to 0
        set qr_bm_score to -1
        set qr_bm_mask to 0
        while qr_bm_mask < 8
            set qr_bm_candidate to _qr_apply_mask(matrix, func, size, qr_bm_mask)
            set qr_bm_candidate to _qr_add_format(qr_bm_candidate, size, ecc_index, qr_bm_mask)
            set qr_bm_candidate to _qr_add_version(qr_bm_candidate, size, version)
            set qr_bm_candidate_score to _qr_penalty(qr_bm_candidate)
            if qr_bm_score < 0 or qr_bm_candidate_score < qr_bm_score then
                set qr_bm_score to qr_bm_candidate_score
                set qr_bm_best to qr_bm_mask
            end
            set qr_bm_mask to qr_bm_mask + 1
        end
        give back qr_bm_best
    end

    to _qr_add_format(matrix, size, ecc_index, mask)
        set qr_af_info to FORMAT_BITS[ecc_index][mask]
        set qr_af_voffset to 0
        set qr_af_hoffset to 0
        set qr_af_i to 0
        while qr_af_i < 8
            set qr_af_vbit to math.floor(qr_af_info / math.pow(2, qr_af_i)) % 2
            set qr_af_hbit to math.floor(qr_af_info / math.pow(2, 14 - qr_af_i)) % 2
            if qr_af_i is 6 then
                set qr_af_voffset to qr_af_voffset + 1
                set qr_af_hoffset to 1
            end
            set matrix to _qr_set(matrix, 8, qr_af_i + qr_af_voffset, qr_af_vbit)
            set matrix to _qr_set(matrix, qr_af_i + qr_af_hoffset, 8, qr_af_hbit)
            set matrix to _qr_set(matrix, size - 1 - qr_af_i, 8, qr_af_vbit)
            set matrix to _qr_set(matrix, 8, size - 1 - qr_af_i, qr_af_hbit)
            set qr_af_i to qr_af_i + 1
        end
        set matrix to _qr_set(matrix, 8, size - 8, 1)
        give back matrix
    end

    to _qr_add_version(matrix, size, version)
        if version < 7 then
            give back matrix
        end
        set qr_av_info to VERSION_INFO[version - 7]
        set qr_av_i to 0
        while qr_av_i < 18
            set qr_av_bit to math.floor(qr_av_info / math.pow(2, qr_av_i)) % 2
            set qr_av_a to size - 11 + qr_av_i % 3
            set qr_av_b to math.floor(qr_av_i / 3)
            set matrix to _qr_set(matrix, qr_av_a, qr_av_b, qr_av_bit)
            set matrix to _qr_set(matrix, qr_av_b, qr_av_a, qr_av_bit)
            set qr_av_i to qr_av_i + 1
        end
        give back matrix
    end

    to _qr_render_text(matrix, quiet)
        set qr_rt_size to length(matrix)
        set qr_rt_total to qr_rt_size + quiet * 2
        set qr_rt_blank to _qr_repeat("  ", qr_rt_total)
        set qr_rt_lines to []
        set qr_rt_y to 0
        while qr_rt_y < qr_rt_total
            if qr_rt_y < quiet or qr_rt_y >= quiet + qr_rt_size then
                set qr_rt_lines to push(qr_rt_lines, qr_rt_blank)
            else
                set qr_rt_line to ""
                set qr_rt_x to 0
                while qr_rt_x < qr_rt_total
                    if qr_rt_x < quiet or qr_rt_x >= quiet + qr_rt_size then
                        set qr_rt_line to qr_rt_line + "  "
                    else if matrix[qr_rt_y - quiet][qr_rt_x - quiet] is 1 then
                        set qr_rt_line to qr_rt_line + "##"
                    else
                        set qr_rt_line to qr_rt_line + "  "
                    end
                    set qr_rt_x to qr_rt_x + 1
                end
                set qr_rt_lines to push(qr_rt_lines, qr_rt_line)
            end
            set qr_rt_y to qr_rt_y + 1
        end
        give back join(qr_rt_lines, "\n")
    end

    to _qr_render_svg(matrix, quiet)
        set qr_sv_size to length(matrix)
        set qr_sv_total to qr_sv_size + quiet * 2
        set qr_sv_dim to to_text(qr_sv_total)
        set qr_sv_lines to []
        set qr_sv_root to "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 " + qr_sv_dim + " " + qr_sv_dim + "\" width=\"" + qr_sv_dim + "\" height=\"" + qr_sv_dim + "\" shape-rendering=\"crispEdges\">"
        set qr_sv_lines to push(qr_sv_lines, qr_sv_root)
        set qr_sv_lines to push(qr_sv_lines, "  <rect width=\"" + qr_sv_dim + "\" height=\"" + qr_sv_dim + "\" fill=\"#ffffff\" />")
        set qr_sv_path to ""
        set qr_sv_y to 0
        while qr_sv_y < qr_sv_size
            set qr_sv_x to 0
            while qr_sv_x < qr_sv_size
                if matrix[qr_sv_y][qr_sv_x] is 1 then
                    set qr_sv_path to qr_sv_path + "M" + to_text(qr_sv_x + quiet) + " " + to_text(qr_sv_y + quiet) + "h1v1h-1z"
                end
                set qr_sv_x to qr_sv_x + 1
            end
            set qr_sv_y to qr_sv_y + 1
        end
        set qr_sv_lines to push(qr_sv_lines, "  <path fill=\"#000000\" d=\"" + qr_sv_path + "\" />")
        set qr_sv_lines to push(qr_sv_lines, "</svg>")
        give back join(qr_sv_lines, "\n")
    end

    to qr_version(data, options)
        set qr_vr_cfg to _qr_config(data, options)
        give back qr_vr_cfg.version
    end

    to qr_mask(data, options)
        set qr_ma_cfg to _qr_config(data, options)
        if qr_ma_cfg.mask is not nothing then
            give back qr_ma_cfg.mask
        end
        set qr_ma_size to qr_ma_cfg.version * 4 + 17
        set qr_ma_base to _qr_draw_function_patterns(_qr_empty_matrix_record(qr_ma_size, 0), _qr_empty_matrix_record(qr_ma_size, no), qr_ma_size, qr_ma_cfg.version)
        set qr_ma_func to _qr_matrix_to_list(qr_ma_base.func, qr_ma_size)
        set qr_ma_matrix to _qr_place_data(qr_ma_base.matrix, qr_ma_func, qr_ma_size, _qr_final_codewords(qr_ma_cfg))
        set qr_ma_matrix to _qr_matrix_to_list(qr_ma_matrix, qr_ma_size)
        give back _qr_best_mask(qr_ma_matrix, qr_ma_func, qr_ma_size, qr_ma_cfg.version, qr_ma_cfg.ecc_index)
    end

    to qr_matrix(data, options)
        set qr_mx_cfg to _qr_config(data, options)
        set qr_mx_size to qr_mx_cfg.version * 4 + 17
        set qr_mx_base to _qr_draw_function_patterns(_qr_empty_matrix_record(qr_mx_size, 0), _qr_empty_matrix_record(qr_mx_size, no), qr_mx_size, qr_mx_cfg.version)
        set qr_mx_func to _qr_matrix_to_list(qr_mx_base.func, qr_mx_size)
        set qr_mx_matrix to _qr_place_data(qr_mx_base.matrix, qr_mx_func, qr_mx_size, _qr_final_codewords(qr_mx_cfg))
        set qr_mx_matrix to _qr_matrix_to_list(qr_mx_matrix, qr_mx_size)
        set qr_mx_mask to qr_mx_cfg.mask
        if qr_mx_mask is nothing then
            set qr_mx_mask to _qr_best_mask(qr_mx_matrix, qr_mx_func, qr_mx_size, qr_mx_cfg.version, qr_mx_cfg.ecc_index)
        end
        set qr_mx_matrix to _qr_apply_mask(qr_mx_matrix, qr_mx_func, qr_mx_size, qr_mx_mask)
        set qr_mx_matrix to _qr_add_format(qr_mx_matrix, qr_mx_size, qr_mx_cfg.ecc_index, qr_mx_mask)
        set qr_mx_matrix to _qr_add_version(qr_mx_matrix, qr_mx_size, qr_mx_cfg.version)
        give back qr_mx_matrix
    end

    to qr_encode(data, options)
        set qr_en_cfg to _qr_config(data, options)
        set qr_en_size to qr_en_cfg.version * 4 + 17
        set qr_en_base to _qr_draw_function_patterns(_qr_empty_matrix_record(qr_en_size, 0), _qr_empty_matrix_record(qr_en_size, no), qr_en_size, qr_en_cfg.version)
        set qr_en_func to _qr_matrix_to_list(qr_en_base.func, qr_en_size)
        set qr_en_matrix to _qr_place_data(qr_en_base.matrix, qr_en_func, qr_en_size, _qr_final_codewords(qr_en_cfg))
        set qr_en_matrix to _qr_matrix_to_list(qr_en_matrix, qr_en_size)
        set qr_en_mask to qr_en_cfg.mask
        if qr_en_mask is nothing then
            set qr_en_mask to _qr_best_mask(qr_en_matrix, qr_en_func, qr_en_size, qr_en_cfg.version, qr_en_cfg.ecc_index)
        end
        set qr_en_matrix to _qr_apply_mask(qr_en_matrix, qr_en_func, qr_en_size, qr_en_mask)
        set qr_en_matrix to _qr_add_format(qr_en_matrix, qr_en_size, qr_en_cfg.ecc_index, qr_en_mask)
        set qr_en_matrix to _qr_add_version(qr_en_matrix, qr_en_size, qr_en_cfg.version)
        give back {version: qr_en_cfg.version, mask: qr_en_mask, ecc: qr_en_cfg.ecc, size: qr_en_size, matrix: qr_en_matrix, modules: qr_en_matrix, text: _qr_render_text(qr_en_matrix, qr_en_cfg.quiet), svg: _qr_render_svg(qr_en_matrix, qr_en_cfg.quiet), quiet: qr_en_cfg.quiet}
    end

    export qr_encode, qr_matrix, qr_version, qr_mask
end
