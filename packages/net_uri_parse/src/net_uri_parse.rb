module net_uri_parse
    constant NUP_MAX_URI_LENGTH to 1048576
    constant NUP_MAX_QUERY_LENGTH to 1048576
    constant NUP_MAX_QUERY_PAIRS to 10000
    constant NUP_MAX_QUERY_SEPARATORS to 10000
    constant NUP_MAX_PATH_SEGMENTS to 65536
    constant NUP_MAX_HOST_LABELS to 128
    constant NUP_MAX_IPV6_LENGTH to 64
    constant NUP_MAX_HOST_LENGTH to 253
    constant NUP_MAX_HOST_LABEL_LENGTH to 63
    constant NUP_MAX_DIAGNOSTIC_LENGTH to 128
    constant NUP_MAX_DIAGNOSTIC_MESSAGE_LENGTH to 256
    constant NUP_MAX_PERCENT_DECODE_PASSES to 8
    constant NUP_DECODE_MODE_CONTROL_ONLY to 0
    constant NUP_DECODE_MODE_URI_COMPONENT to 1
    constant NUP_DECODE_MODE_URI_QUERY to 2
    constant NUP_DECODE_MODE_SAFE_BOUNDARY to 3
    // Query record fields are kept as flat text names for caller ergonomics.
    // Structural escaping protects every underscore/dunder/private and
    // upper-case/prototype-shaped name without enumerating dunder methods.
    // Bare language/prototype record words are matched case-insensitively below
    // (generated snapshot of current runtime keywords/builtins; keep in sync).
    // Structural escaping always covers underscore/uppercase/dunder names.
    // The remaining bare-word compatibility guard mirrors the complete live
    // Redblue v0.17 runtime builtin/keyword/module inventory (authoritative
    // :bi output) rather than a partial hand-picked snapshot; tests probe
    // builtins independently of this literal.
    constant NUP_RESERVED_BARE_QUERY_KEYS to " E PI abs append assert base64_decode base64_encode bytes_from_text bytes_text bytes_write ceil chain collections_count collections_counter collections_defaultdict collections_deque collections_field collections_get collections_most_common collections_namedtuple collections_pop_left collections_pop_right collections_push_left collections_push_right collections_put console_clear console_error console_log contains correlation cos csv_parse csv_stringify decimal_from_number decimal_from_text decimal_sum decimal_to_number decimal_to_text ends_with enumerate expect exp files_append files_copy files_delete files_exists files_lines files_read files_rename files_write filter floor groupby hash_sha256 hash_sha512 hex_decode hex_encode input is_list is_number is_record is_text join json_parse json_parse_lines json_stringify json_stringify_lines keys length list_map log lowercase map matrix_add matrix_at matrix_column matrix_divide matrix_from_lists matrix_identity matrix_matmul matrix_max matrix_mean matrix_min matrix_multiply matrix_ones matrix_row matrix_scale matrix_shape matrix_subtract matrix_sum matrix_to_lists matrix_transpose matrix_zeros mean median mode network_get network_post path_extension path_filename path_is_absolute path_join path_list path_normalize path_parent path_resolve path_stem percentile pop pow product push random random_choice random_number random_seed random_shuffle reduce regex_capture regex_is_match regex_match regex_replace regex_split replace reverse round shift sin skip sort split sqrt standard_deviation starts_with sys_argv take tan tar_read tar_write time_add_days time_add_hours time_add_minutes time_add_months time_add_seconds time_add_years time_date time_datetime time_duration time_format time_from_unix time_now time_parse time_sleep time_unix to_list to_number to_text toml_parse trim tui_frame tui_gauge tui_hsplit tui_list tui_poll_key tui_select tui_vsplit type_of uppercase uuid_generate uuid_parse values variance zip zip_read zip_write and as back break can catch constant each else end export extends fail finally for from give has if import in is might mod module no not nothing object or print repeat return say set test then this times to try unless until while yes base64 bytes collections console csv decimal files hash hex json list logging math matrix network path regex sys tar text time toml tui uuid href key constructor prototype tostring tolocalestring valueof hasownproperty isprototypeof propertyisenumerable getprototypeof setprototypeof defineproperty defineproperties getownpropertydescriptor getownpropertynames deleteproperty ownkeys create assign freeze seal isfrozen issealed fromentries entries items get error of be class function var let const new delete typeof instanceof void true false null undefined nan infinity fields field range type name caller callee arguments apply call bind watch unwatch thread signal cache record number string bool int float str len dict tuple array open close read write copy update clear remove count index find format encode decode parse stringify now sleep equal equals contains_key put size total first last min max sum add subtract multiply divide modulo "

    to split_bounded(value, delimiter, max_separators, reason)
        set nup_sb_data to bytes.from_text(value)
        set nup_sb_delimiter_data to bytes.from_text(delimiter)
        if length(nup_sb_delimiter_data) is not 1 then
            refuse("internal delimiter must be one byte")
        end
        set nup_sb_delimiter_byte to nup_sb_delimiter_data[0]
        set nup_sb_count to 0
        for each nup_sb_byte in nup_sb_data
            if nup_sb_byte is nup_sb_delimiter_byte then
                set nup_sb_count to nup_sb_count + 1
                if nup_sb_count is greater than max_separators then
                    refuse(reason)
                end
            end
        end
        give back text.split(value, delimiter)
    end

    to refuse(reason)
        // Unconditional fail-closed abort. Never depend on assert() because
        // hosts may compile assertions out. to_number on a non-numeric text
        // raises a catchable Runtime failure carrying the reason; indexing an
        // empty list is a structural non-returning fallback.
        set nup_refuse_text to to_text(reason)
        set nup_refuse_data to bytes.from_text(nup_refuse_text)
        set nup_refuse_total to length(nup_refuse_data)
        set nup_refuse_limit to NUP_MAX_DIAGNOSTIC_MESSAGE_LENGTH - 3
        set nup_refuse_truncated to no
        if nup_refuse_total is greater than nup_refuse_limit then
            set nup_refuse_truncated to yes
        end
        set nup_refuse_output to []
        set nup_refuse_index to 0
        while nup_refuse_index is less than nup_refuse_total and nup_refuse_index is less than nup_refuse_limit
            append("nup_refuse_output", nup_refuse_data[nup_refuse_index])
            set nup_refuse_index to nup_refuse_index + 1
        end
        set nup_refuse_bounded to bytes.text(nup_refuse_output)
        if nup_refuse_truncated then
            set nup_refuse_bounded to nup_refuse_bounded + "..."
        end
        set nup_refuse_ignored to to_number("net_uri_parse: " + nup_refuse_bounded)
        set nup_refuse_impossible to [][0]
        give back nup_refuse_impossible
    end

    to text_equal(left, right)
        // Ordinary structural equality for userinfo/authority consistency
        // checks. This is intentionally NOT constant-time and must not be
        // used to protect cryptographic secrets or passwords.
        if to_text(left) is to_text(right) then
            give back yes
        end
        give back no
    end

    to is_hex_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789abcdefABCDEF", character) is nothing then
            give back no
        end
        give back yes
    end

    to is_ascii_trim_space(character)
        if character is "" then
            give back no
        end
        if text.index_of(" \t\n\r", character) is nothing then
            give back no
        end
        give back yes
    end

    to trim_ascii(value)
        set nup_trim_start to 0
        set nup_trim_end to length(value)
        while nup_trim_start is less than nup_trim_end
            if not is_ascii_trim_space(text.slice(value, nup_trim_start, 1)) then
                break
            end
            set nup_trim_start to nup_trim_start + 1
        end
        while nup_trim_end is greater than nup_trim_start
            if not is_ascii_trim_space(text.slice(value, nup_trim_end - 1, 1)) then
                break
            end
            set nup_trim_end to nup_trim_end - 1
        end
        give back text.slice(value, nup_trim_start, nup_trim_end - nup_trim_start)
    end

    to is_hex_byte(byte)
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is greater than or equal to 65 and byte is less than or equal to 70 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 102 then
            give back yes
        end
        give back no
    end

    to hex_byte_value(byte)
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back byte - 48
        end
        if byte is greater than or equal to 65 and byte is less than or equal to 70 then
            give back byte - 55
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 102 then
            give back byte - 87
        end
        give back nothing
    end

    to hex_digit_byte(value)
        if value is less than 10 then
            give back 48 + value
        end
        give back 55 + value
    end

    to escape_diagnostic(value)
        set nup_esc_text to to_text(value)
        set nup_esc_data to bytes.from_text(nup_esc_text)
        set nup_esc_output to []
        set nup_esc_index to 0
        set nup_esc_total to length(nup_esc_data)
        set nup_esc_emitted to 0
        set nup_esc_truncated to no
        while nup_esc_index is less than nup_esc_total
            if nup_esc_emitted is greater than or equal to NUP_MAX_DIAGNOSTIC_LENGTH then
                set nup_esc_truncated to yes
                break
            end
            set nup_esc_byte to nup_esc_data[nup_esc_index]
            if nup_esc_byte is greater than or equal to 32 and nup_esc_byte is less than 127 and nup_esc_byte is not 39 and nup_esc_byte is not 92 then
                append("nup_esc_output", nup_esc_byte)
                set nup_esc_emitted to nup_esc_emitted + 1
            else
                if nup_esc_emitted + 5 is greater than NUP_MAX_DIAGNOSTIC_LENGTH then
                    set nup_esc_truncated to yes
                    break
                end
                set nup_esc_high to 0
                set nup_esc_rem to nup_esc_byte
                while nup_esc_rem is greater than or equal to 16
                    set nup_esc_high to nup_esc_high + 1
                    set nup_esc_rem to nup_esc_rem - 16
                end
                // Emit a doubled backslash to match the quoted Text repr used
                // by historical diagnostic messages and keep escape spelling
                // unambiguous in bounded single-line output.
                append("nup_esc_output", 92)
                append("nup_esc_output", 92)
                append("nup_esc_output", 120)
                append("nup_esc_output", hex_digit_byte(nup_esc_high))
                append("nup_esc_output", hex_digit_byte(nup_esc_rem))
                set nup_esc_emitted to nup_esc_emitted + 5
            end
            set nup_esc_index to nup_esc_index + 1
        end
        if nup_esc_truncated then
            append("nup_esc_output", 46)
            append("nup_esc_output", 46)
            append("nup_esc_output", 46)
        end
        give back bytes.text(nup_esc_output)
    end

    to lowercase_byte(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back byte + 32
        end
        give back byte
    end

    to is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        set nup_digits_data to bytes.from_text(value)
        if length(nup_digits_data) is 0 then
            give back no
        end
        for each nup_digits_byte in nup_digits_data
            if nup_digits_byte is less than 48 or nup_digits_byte is greater than 57 then
                give back no
            end
        end
        give back yes
    end

    to is_scheme(value)
        if not is_text(value) then
            give back no
        end
        set nup_scheme_data to bytes.from_text(value)
        set nup_scheme_total to length(nup_scheme_data)
        if nup_scheme_total is 0 then
            give back no
        end
        set nup_scheme_first to nup_scheme_data[0]
        if not ((nup_scheme_first is greater than or equal to 65 and nup_scheme_first is less than or equal to 90) or (nup_scheme_first is greater than or equal to 97 and nup_scheme_first is less than or equal to 122)) then
            give back no
        end
        set nup_scheme_index to 1
        while nup_scheme_index is less than nup_scheme_total
            set nup_scheme_byte to nup_scheme_data[nup_scheme_index]
            set nup_scheme_ok to nup_scheme_byte is 43 or nup_scheme_byte is 45 or nup_scheme_byte is 46 or (nup_scheme_byte is greater than or equal to 48 and nup_scheme_byte is less than or equal to 57) or (nup_scheme_byte is greater than or equal to 65 and nup_scheme_byte is less than or equal to 90) or (nup_scheme_byte is greater than or equal to 97 and nup_scheme_byte is less than or equal to 122)
            if nup_scheme_ok is no then
                give back no
            end
            set nup_scheme_index to nup_scheme_index + 1
        end
        give back yes
    end

    to is_unreserved_byte(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is 45 or byte is 46 or byte is 95 or byte is 126 then
            give back yes
        end
        give back no
    end

    to is_forbidden_ascii_byte(byte, component)
        if byte is less than 32 or byte is 32 or byte is 127 then
            give back yes
        end
        if byte is 34 or byte is 60 or byte is 62 or byte is 92 or byte is 94 or byte is 96 or byte is 123 or byte is 124 or byte is 125 then
            give back yes
        end
        if byte is 35 then
            give back yes
        end
        if byte is 91 or byte is 93 then
            if component is "path" or component is "query" or component is "fragment" then
                give back no
            end
            give back yes
        end
        if component is "userinfo" and byte is 64 then
            give back yes
        end
        give back no
    end

    to is_forbidden_code_point(code_point)
        if code_point is less than 32 or code_point is 32 or code_point is 127 then
            give back yes
        end
        if code_point is greater than or equal to 128 and code_point is less than or equal to 159 then
            give back yes
        end
        if code_point is 160 or code_point is 5760 or code_point is 8239 or code_point is 8287 or code_point is 12288 then
            give back yes
        end
        if code_point is greater than or equal to 8192 and code_point is less than or equal to 8202 then
            give back yes
        end
        if code_point is 173 or code_point is 1564 or code_point is 1757 or code_point is 1807 or code_point is 2274 or code_point is 6158 then
            give back yes
        end
        if code_point is greater than or equal to 1536 and code_point is less than or equal to 1541 then
            give back yes
        end
        if code_point is greater than or equal to 2192 and code_point is less than or equal to 2193 then
            give back yes
        end
        if code_point is greater than or equal to 8203 and code_point is less than or equal to 8207 then
            give back yes
        end
        if code_point is greater than or equal to 8232 and code_point is less than or equal to 8238 then
            give back yes
        end
        if code_point is greater than or equal to 8288 and code_point is less than or equal to 8303 then
            give back yes
        end
        if code_point is 65279 then
            give back yes
        end
        if code_point is greater than or equal to 65529 and code_point is less than or equal to 65531 then
            give back yes
        end
        if code_point is greater than or equal to 64976 and code_point is less than or equal to 65007 then
            give back yes
        end
        if code_point % 65536 is greater than or equal to 65534 then
            give back yes
        end
        if code_point is 69821 or code_point is 69837 then
            give back yes
        end
        if code_point is greater than or equal to 78896 and code_point is less than or equal to 78911 then
            give back yes
        end
        if code_point is greater than or equal to 113824 and code_point is less than or equal to 113827 then
            give back yes
        end
        if code_point is greater than or equal to 119155 and code_point is less than or equal to 119162 then
            give back yes
        end
        if code_point is 917505 then
            give back yes
        end
        if code_point is greater than or equal to 917536 and code_point is less than or equal to 917631 then
            give back yes
        end
        if is_lookalike_delimiter_code_point(code_point) then
            give back yes
        end
        give back no
    end

    to is_lookalike_delimiter_code_point(code_point)
        // Reject Unicode compatibility/skeleton lookalikes for URI delimiters
        // and punctuation so downstream normalization cannot turn them into
        // '/', ':', '@', '?', '#', '\', '.', or markup delimiters.
        if code_point is greater than or equal to 65072 and code_point is less than or equal to 65123 then
            give back yes
        end
        if code_point is greater than or equal to 65281 and code_point is less than or equal to 65295 then
            give back yes
        end
        if code_point is greater than or equal to 65306 and code_point is less than or equal to 65312 then
            give back yes
        end
        if code_point is greater than or equal to 65339 and code_point is less than or equal to 65344 then
            give back yes
        end
        if code_point is greater than or equal to 65371 and code_point is less than or equal to 65374 then
            give back yes
        end
        if code_point is 894 or code_point is 8228 or code_point is 8231 or code_point is 8260 or code_point is 8264 or code_point is 8725 or code_point is 10744 or code_point is 12290 or code_point is 42889 then
            give back yes
        end
        give back no
    end

    to utf8_code_point_at(data, index)
        set nup_utf8_b0 to data[index]
        if nup_utf8_b0 is less than 128 then
            give back [nup_utf8_b0, index + 1]
        end
        set nup_utf8_needed to 0
        set nup_utf8_code_point to 0
        if nup_utf8_b0 is greater than or equal to 194 and nup_utf8_b0 is less than or equal to 223 then
            set nup_utf8_needed to 2
            set nup_utf8_code_point to nup_utf8_b0 - 192
        else if nup_utf8_b0 is greater than or equal to 224 and nup_utf8_b0 is less than or equal to 239 then
            set nup_utf8_needed to 3
            set nup_utf8_code_point to nup_utf8_b0 - 224
        else if nup_utf8_b0 is greater than or equal to 240 and nup_utf8_b0 is less than or equal to 244 then
            set nup_utf8_needed to 4
            set nup_utf8_code_point to nup_utf8_b0 - 240
        else
            refuse("invalid UTF-8 lead byte")
        end
        set nup_utf8_index to index + 1
        set nup_utf8_seen to 1
        while nup_utf8_seen is less than nup_utf8_needed
            if nup_utf8_index is greater than or equal to length(data) then
                refuse("truncated UTF-8 sequence")
            end
            set nup_utf8_byte to data[nup_utf8_index]
            if nup_utf8_byte is less than 128 or nup_utf8_byte is greater than 191 then
                refuse("invalid UTF-8 continuation byte")
            end
            set nup_utf8_code_point to nup_utf8_code_point * 64 + nup_utf8_byte - 128
            set nup_utf8_index to nup_utf8_index + 1
            set nup_utf8_seen to nup_utf8_seen + 1
        end
        if nup_utf8_needed is 2 and nup_utf8_code_point is less than 128 then
            refuse("overlong UTF-8 sequence")
        end
        if nup_utf8_needed is 3 and nup_utf8_code_point is less than 2048 then
            refuse("overlong UTF-8 sequence")
        end
        if nup_utf8_needed is 4 and nup_utf8_code_point is less than 65536 then
            refuse("overlong UTF-8 sequence")
        end
        if nup_utf8_code_point is greater than or equal to 55296 and nup_utf8_code_point is less than or equal to 57343 then
            refuse("UTF-8 surrogate code point")
        end
        if nup_utf8_code_point is greater than 1114111 then
            refuse("UTF-8 code point above U+10FFFF")
        end
        give back [nup_utf8_code_point, nup_utf8_index]
    end

    to validate_percent_encoding(value, component)
        if not is_text(value) then
            give back value
        end
        set nup_vpe_data to bytes.from_text(value)
        set nup_vpe_index to 0
        set nup_vpe_total to length(nup_vpe_data)
        while nup_vpe_index is less than nup_vpe_total
            set nup_vpe_byte to nup_vpe_data[nup_vpe_index]
            if nup_vpe_byte is 37 then
                if nup_vpe_index + 2 is greater than or equal to nup_vpe_total then
                    refuse("invalid percent-encoding in " + component)
                end
                if not (is_hex_byte(nup_vpe_data[nup_vpe_index + 1]) and is_hex_byte(nup_vpe_data[nup_vpe_index + 2])) then
                    refuse("invalid percent-encoding in " + component)
                end
                set nup_vpe_index to nup_vpe_index + 3
            else if nup_vpe_byte is less than 128 then
                if is_forbidden_ascii_byte(nup_vpe_byte, component) then
                    refuse("invalid character in " + component)
                end
                set nup_vpe_index to nup_vpe_index + 1
            else
                set nup_vpe_decoded to utf8_code_point_at(nup_vpe_data, nup_vpe_index)
                if is_forbidden_code_point(nup_vpe_decoded[0]) then
                    refuse("invalid character in " + component)
                end
                set nup_vpe_index to nup_vpe_decoded[1]
            end
        end
        give back value
    end

    to percent_normalize(value, component)
        if not is_text(value) then
            give back value
        end
        validate_percent_encoding(value, component)
        set nup_pn_data to bytes.from_text(value)
        set nup_pn_output to []
        set nup_pn_index to 0
        set nup_pn_total to length(nup_pn_data)
        while nup_pn_index is less than nup_pn_total
            set nup_pn_byte to nup_pn_data[nup_pn_index]
            if nup_pn_byte is 37 and nup_pn_index + 2 is less than nup_pn_total then
                set nup_pn_high to hex_byte_value(nup_pn_data[nup_pn_index + 1])
                set nup_pn_low to hex_byte_value(nup_pn_data[nup_pn_index + 2])
                if nup_pn_high is not nothing and nup_pn_low is not nothing then
                    set nup_pn_decoded to nup_pn_high * 16 + nup_pn_low
                    if is_unreserved_byte(nup_pn_decoded) and not (component is "path" and nup_pn_decoded is 46) then
                        append("nup_pn_output", nup_pn_decoded)
                    else
                        append("nup_pn_output", 37)
                        append("nup_pn_output", hex_digit_byte(nup_pn_high))
                        append("nup_pn_output", hex_digit_byte(nup_pn_low))
                    end
                    set nup_pn_index to nup_pn_index + 3
                else
                    append("nup_pn_output", nup_pn_byte)
                    set nup_pn_index to nup_pn_index + 1
                end
            else
                append("nup_pn_output", nup_pn_byte)
                set nup_pn_index to nup_pn_index + 1
            end
        end
        give back bytes.text(nup_pn_output)
    end

    // Percent-encoded reg-name bytes must stay inside the host grammar once
    // decoded. Use the same allowlist as a raw reg-name byte so escaped
    // controls, delimiters, unwise punctuation, and '%' can never smuggle a
    // byte that a raw host would reject.
    to is_host_percent_byte(byte)
        give back is_reg_name_byte(byte)
    end

    to normalize_host(value)
        if not is_text(value) then
            give back value
        end
        if starts_with(value, "[") then
            give back lowercase(value)
        end
        set nup_nh_data to bytes.from_text(value)
        set nup_nh_output to []
        set nup_nh_index to 0
        set nup_nh_total to length(nup_nh_data)
        while nup_nh_index is less than nup_nh_total
            set nup_nh_byte to nup_nh_data[nup_nh_index]
            if nup_nh_byte is 37 and nup_nh_index + 2 is less than nup_nh_total then
                set nup_nh_high to hex_byte_value(nup_nh_data[nup_nh_index + 1])
                set nup_nh_low to hex_byte_value(nup_nh_data[nup_nh_index + 2])
                if nup_nh_high is not nothing and nup_nh_low is not nothing then
                    set nup_nh_decoded to nup_nh_high * 16 + nup_nh_low
                    if is_unreserved_byte(nup_nh_decoded) then
                        append("nup_nh_output", lowercase_byte(nup_nh_decoded))
                    else
                        append("nup_nh_output", 37)
                        append("nup_nh_output", hex_digit_byte(nup_nh_high))
                        append("nup_nh_output", hex_digit_byte(nup_nh_low))
                    end
                    set nup_nh_index to nup_nh_index + 3
                else
                    append("nup_nh_output", lowercase_byte(nup_nh_byte))
                    set nup_nh_index to nup_nh_index + 1
                end
            else
                append("nup_nh_output", lowercase_byte(nup_nh_byte))
                set nup_nh_index to nup_nh_index + 1
            end
        end
        give back bytes.text(nup_nh_output)
    end

    to is_reg_name_byte(byte)
        if byte is greater than or equal to 65 and byte is less than or equal to 90 then
            give back yes
        end
        if byte is greater than or equal to 97 and byte is less than or equal to 122 then
            give back yes
        end
        if byte is greater than or equal to 48 and byte is less than or equal to 57 then
            give back yes
        end
        if byte is 45 or byte is 46 or byte is 95 or byte is 126 then
            give back yes
        end
        if byte is 33 or byte is 36 or byte is 38 or byte is 39 or byte is 40 or byte is 41 or byte is 42 or byte is 43 or byte is 44 or byte is 59 or byte is 61 then
            give back yes
        end
        give back no
    end

    to is_hextet(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than 4 then
            give back no
        end
        set nup_hex_index to 0
        while nup_hex_index is less than length(value)
            if not is_hex_digit(text.slice(value, nup_hex_index, 1)) then
                give back no
            end
            set nup_hex_index to nup_hex_index + 1
        end
        give back yes
    end

    to is_ipv4_octet(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than 3 then
            give back no
        end
        if length(value) is greater than 1 and starts_with(value, "0") then
            give back no
        end
        if not is_all_digits(value) then
            give back no
        end
        if to_number(value) is greater than 255 then
            give back no
        end
        give back yes
    end

    to is_ipv4_tail(value)
        if length(value) is greater than 15 then
            give back no
        end
        set nup_ipv4_parts to text.split(value, ".")
        if length(nup_ipv4_parts) is not 4 then
            give back no
        end
        for each nup_ipv4_part in nup_ipv4_parts
            if not is_ipv4_octet(nup_ipv4_part) then
                give back no
            end
        end
        give back yes
    end

    to is_prefixed_hex_digits(value)
        if length(value) is less than 3 then
            give back no
        end
        set nup_phd_prefix to text.slice(value, 0, 2)
        if nup_phd_prefix is not "0x" and nup_phd_prefix is not "0X" then
            give back no
        end
        set nup_phd_index to 2
        while nup_phd_index is less than length(value)
            if not is_hex_digit(text.slice(value, nup_phd_index, 1)) then
                give back no
            end
            set nup_phd_index to nup_phd_index + 1
        end
        give back yes
    end

    to is_ipv4_number_label(value)
        if is_all_digits(value) then
            give back yes
        end
        if is_prefixed_hex_digits(value) then
            give back yes
        end
        give back no
    end

    // Explicit reg-name host policy. Browsers and system resolvers disagree
    // about shorthand/legacy IPv4 (127.1, 2130706433, 0177.0.0.1, 0x7f.0.0.1)
    // and trailing-dot names, so accepting them as opaque reg-names creates a
    // host-confusion boundary. Only canonical dotted-quad IPv4 is allowed for
    // numeric hosts; every other numeric-looking host is rejected. DNS names
    // must not contain empty labels or a trailing root dot.
    to validate_reg_name_host_policy(host)
        if host is "" then
            give back host
        end
        if length(host) is greater than NUP_MAX_HOST_LENGTH then
            refuse("a host exceeds maximum length of " + to_text(NUP_MAX_HOST_LENGTH))
        end
        if text.slice(host, length(host) - 1, 1) is "." then
            refuse("a host cannot end with a trailing dot")
        end
        set nup_rhp_parts to split_bounded(host, ".", NUP_MAX_HOST_LABELS - 1, "a host has too many labels (maximum " + to_text(NUP_MAX_HOST_LABELS) + ")")
        for each nup_rhp_part in nup_rhp_parts
            if nup_rhp_part is "" then
                refuse("a host cannot contain an empty label")
            end
            if length(nup_rhp_part) is greater than NUP_MAX_HOST_LABEL_LENGTH then
                refuse("a host label exceeds maximum length of " + to_text(NUP_MAX_HOST_LABEL_LENGTH))
            end
        end
        set nup_rhp_last to nup_rhp_parts[length(nup_rhp_parts) - 1]
        if is_ipv4_number_label(nup_rhp_last) then
            if length(nup_rhp_parts) is not 4 then
                refuse("noncanonical numeric host")
            end
            for each nup_rhp_part in nup_rhp_parts
                if not is_ipv4_octet(nup_rhp_part) then
                    refuse("noncanonical IPv4 host")
                end
            end
        end
        give back host
    end

    to is_ipv6_groups(value)
        if length(value) is greater than NUP_MAX_IPV6_LENGTH then
            give back no
        end
        set nup_groups_colons to 0
        for each nup_groups_scan_byte in bytes.from_text(value)
            if nup_groups_scan_byte is 58 then
                set nup_groups_colons to nup_groups_colons + 1
                if nup_groups_colons is greater than 8 then
                    give back no
                end
            end
        end
        set nup_groups_double_at to text.index_of(value, "::")
        if nup_groups_double_at is nothing then
            set nup_groups_parts to text.split(value, ":")
            if length(nup_groups_parts) is not 8 then
                give back no
            end
            for each nup_groups_part in nup_groups_parts
                if not is_hextet(nup_groups_part) then
                    give back no
                end
            end
            give back yes
        end

        set nup_groups_after to text.slice(value, nup_groups_double_at + 2, length(value) - nup_groups_double_at - 2)
        if text.index_of(nup_groups_after, "::") is not nothing then
            give back no
        end
        set nup_groups_left to text.slice(value, 0, nup_groups_double_at)
        set nup_groups_explicit to 0
        if nup_groups_left is not "" then
            for each nup_groups_left_part in text.split(nup_groups_left, ":")
                if not is_hextet(nup_groups_left_part) then
                    give back no
                end
                set nup_groups_explicit to nup_groups_explicit + 1
            end
        end
        if nup_groups_after is not "" then
            for each nup_groups_right_part in text.split(nup_groups_after, ":")
                if not is_hextet(nup_groups_right_part) then
                    give back no
                end
                set nup_groups_explicit to nup_groups_explicit + 1
            end
        end
        if nup_groups_explicit is greater than or equal to 8 then
            give back no
        end
        give back yes
    end

    to is_ipv6_literal(value)
        if value is "" then
            give back no
        end
        if length(value) is greater than NUP_MAX_HOST_LENGTH then
            give back no
        end
        if text.index_of(value, "/") is not nothing then
            give back no
        end
        // URL-standard hosts refuse IPv6 zone identifiers and any percent
        // escape inside a bracketed literal. Checking here as well as inside
        // validate_host keeps the helper safe if it is called directly.
        if text.index_of(value, "%") is not nothing then
            give back no
        end
        set nup_ipv6_body to value
        if nup_ipv6_body is "" then
            give back no
        end
        if text.index_of(nup_ipv6_body, ".") is not nothing then
            set nup_ipv6_last_colon to text.last_index_of(nup_ipv6_body, ":")
            if nup_ipv6_last_colon is nothing then
                give back no
            end
            set nup_ipv6_tail to text.slice(nup_ipv6_body, nup_ipv6_last_colon + 1, length(nup_ipv6_body) - nup_ipv6_last_colon - 1)
            if not is_ipv4_tail(nup_ipv6_tail) then
                give back no
            end
            set nup_ipv6_body to text.slice(nup_ipv6_body, 0, nup_ipv6_last_colon + 1) + "0:0"
        end
        give back is_ipv6_groups(nup_ipv6_body)
    end

    to is_ipvfuture_literal(value)
        if length(value) is greater than NUP_MAX_HOST_LENGTH then
            give back no
        end
        if length(value) is less than 4 then
            give back no
        end
        if lowercase(text.slice(value, 0, 1)) is not "v" then
            give back no
        end
        set nup_future_dot_at to text.index_of(value, ".")
        if nup_future_dot_at is nothing then
            give back no
        end
        if nup_future_dot_at is less than 2 then
            give back no
        end
        set nup_future_index to 1
        while nup_future_index is less than nup_future_dot_at
            if not is_hex_digit(text.slice(value, nup_future_index, 1)) then
                give back no
            end
            set nup_future_index to nup_future_index + 1
        end
        if nup_future_dot_at is length(value) - 1 then
            give back no
        end
        set nup_future_index to nup_future_dot_at + 1
        while nup_future_index is less than length(value)
            set nup_future_character to text.slice(value, nup_future_index, 1)
            if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~!$&'()*+,;=:", nup_future_character) is nothing then
                give back no
            end
            set nup_future_index to nup_future_index + 1
        end
        give back yes
    end

    to validate_host(host)
        if host is "" then
            give back ""
        end
        if starts_with(host, "[") then
            if length(host) is greater than NUP_MAX_HOST_LENGTH then
                refuse("a host exceeds maximum length of " + to_text(NUP_MAX_HOST_LENGTH))
            end
            set nup_vh_close to text.index_of(host, "]")
            if nup_vh_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            if nup_vh_close + 1 is not length(host) then
                refuse("unexpected text after an IPv6 host")
            end
            set nup_vh_interior to text.slice(host, 1, nup_vh_close - 1)
            if nup_vh_interior is "" then
                refuse("an IPv6 host literal cannot be empty")
            end
            set nup_vh_interior_data to bytes.from_text(nup_vh_interior)
            set nup_vh_index to 0
            while nup_vh_index is less than length(nup_vh_interior_data)
                set nup_vh_byte to nup_vh_interior_data[nup_vh_index]
                if nup_vh_byte is 37 or nup_vh_byte is 91 or nup_vh_byte is 93 or nup_vh_byte is less than 32 or nup_vh_byte is 32 or nup_vh_byte is 127 then
                    refuse("invalid character in an IPv6 host")
                end
                set nup_vh_index to nup_vh_index + 1
            end
            if not (is_ipv6_literal(nup_vh_interior) or is_ipvfuture_literal(nup_vh_interior)) then
                refuse("invalid IP literal in host")
            end
            give back lowercase(host)
        end
        if text.index_of(host, ":") is not nothing then
            refuse("an unbracketed host cannot contain ':'")
        end
        set nup_vh_data to bytes.from_text(host)
        set nup_vh_total to length(nup_vh_data)
        set nup_vh_index to 0
        while nup_vh_index is less than nup_vh_total
            set nup_vh_byte to nup_vh_data[nup_vh_index]
            if nup_vh_byte is 37 then
                if nup_vh_index + 2 is greater than or equal to nup_vh_total then
                    refuse("invalid percent-encoding in host")
                end
                if not (is_hex_byte(nup_vh_data[nup_vh_index + 1]) and is_hex_byte(nup_vh_data[nup_vh_index + 2])) then
                    refuse("invalid percent-encoding in host")
                end
                set nup_vh_decoded to hex_byte_value(nup_vh_data[nup_vh_index + 1]) * 16 + hex_byte_value(nup_vh_data[nup_vh_index + 2])
                if not is_host_percent_byte(nup_vh_decoded) then
                    refuse("invalid percent-encoded byte in host")
                end
                set nup_vh_index to nup_vh_index + 3
            else if is_reg_name_byte(nup_vh_byte) then
                set nup_vh_index to nup_vh_index + 1
            else
                refuse("invalid character in host")
            end
        end
        set nup_vh_normalized to normalize_host(host)
        validate_reg_name_host_policy(nup_vh_normalized)
        give back nup_vh_normalized
    end

    to reconstruct_segments(segments, parents, top)
        set nup_rs_chain to []
        set nup_rs_cursor to top
        while nup_rs_cursor is greater than or equal to 0
            append("nup_rs_chain", segments[nup_rs_cursor])
            set nup_rs_cursor to parents[nup_rs_cursor]
        end
        set nup_rs_output to []
        set nup_rs_index to length(nup_rs_chain) - 1
        while nup_rs_index is greater than or equal to 0
            append("nup_rs_output", nup_rs_chain[nup_rs_index])
            set nup_rs_index to nup_rs_index - 1
        end
        give back nup_rs_output
    end

    to remove_dot_segments(path)
        if path is "" then
            give back ""
        end
        set nup_dots_absolute to starts_with(path, "/")
        set nup_dots_parts to split_bounded(path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        set nup_dots_index to 0
        if nup_dots_absolute then
            set nup_dots_index to 1
        end
        set nup_dots_segments to []
        set nup_dots_parents to []
        set nup_dots_top to -1
        set nup_dots_rooted to nup_dots_absolute
        set nup_dots_total to length(nup_dots_parts)
        while nup_dots_index is less than nup_dots_total
            set nup_dots_segment to nup_dots_parts[nup_dots_index]
            set nup_dots_is_last to nup_dots_index is nup_dots_total - 1
            if nup_dots_segment is "." then
                if nup_dots_is_last then
                    append("nup_dots_segments", "")
                    append("nup_dots_parents", nup_dots_top)
                    set nup_dots_top to length(nup_dots_segments) - 1
                end
            else if nup_dots_segment is ".." then
                if nup_dots_top is greater than or equal to 0 then
                    set nup_dots_top to nup_dots_parents[nup_dots_top]
                    if nup_dots_top is less than 0 then
                        set nup_dots_rooted to yes
                    end
                end
                if nup_dots_is_last then
                    append("nup_dots_segments", "")
                    append("nup_dots_parents", nup_dots_top)
                    set nup_dots_top to length(nup_dots_segments) - 1
                end
            else
                append("nup_dots_segments", nup_dots_segment)
                append("nup_dots_parents", nup_dots_top)
                set nup_dots_top to length(nup_dots_segments) - 1
            end
            set nup_dots_index to nup_dots_index + 1
        end
        set nup_dots_output to reconstruct_segments(nup_dots_segments, nup_dots_parents, nup_dots_top)
        set nup_dots_joined to join(nup_dots_output, "/")
        if nup_dots_rooted then
            give back "/" + nup_dots_joined
        end
        give back nup_dots_joined
    end

    to normalize_path(path, relative, absolute, has_host)
        if path is "" then
            give back ""
        end
        set nup_np_parts to split_bounded(path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        set nup_np_index to 0
        if absolute is yes then
            set nup_np_index to 1
        end
        set nup_np_values to []
        set nup_np_parents to []
        set nup_np_top to -1
        set nup_np_count to 0
        set nup_np_total to length(nup_np_parts)
        while nup_np_index is less than nup_np_total
            set nup_np_segment to nup_np_parts[nup_np_index]
            set nup_np_is_last to nup_np_index is nup_np_total - 1
            set nup_np_push to nothing
            if nup_np_segment is "." then
                set nup_np_keep to no
                if nup_np_count is 0 and nup_np_is_last is no then
                    set nup_np_next to nup_np_parts[nup_np_index + 1]
                    if nup_np_next is "" and has_host is no then
                        set nup_np_keep to yes
                    else if relative is yes then
                        if text.index_of(nup_np_next, ":") is not nothing then
                            set nup_np_keep to yes
                        end
                    end
                end
                if nup_np_keep is yes then
                    set nup_np_push to "."
                else if nup_np_is_last then
                    set nup_np_push to ""
                end
            else if nup_np_segment is ".." then
                set nup_np_remove to yes
                if relative is yes then
                    if nup_np_count is 0 then
                        set nup_np_remove to no
                    else if nup_np_values[nup_np_top] is ".." then
                        set nup_np_remove to no
                    end
                end
                if nup_np_remove is yes then
                    if nup_np_count is greater than 0 then
                        set nup_np_top to nup_np_parents[nup_np_top]
                        set nup_np_count to nup_np_count - 1
                    end
                    if nup_np_is_last then
                        set nup_np_push to ""
                    end
                else
                    set nup_np_push to ".."
                end
            else
                set nup_np_push to nup_np_segment
            end
            if nup_np_push is not nothing then
                append("nup_np_values", nup_np_push)
                append("nup_np_parents", nup_np_top)
                set nup_np_top to length(nup_np_values) - 1
                set nup_np_count to nup_np_count + 1
            end
            set nup_np_index to nup_np_index + 1
        end
        set nup_np_output to reconstruct_segments(nup_np_values, nup_np_parents, nup_np_top)
        // A guard dot kept before an empty segment can become unnecessary after
        // later parent segments pop that empty segment. Drop such leading dot
        // segments so normalization is idempotent; format_uri still inserts a
        // guard whenever the final path would be scheme- or authority-like.
        if length(nup_np_output) is greater than 0 then
            if nup_np_output[0] is "." then
                if absolute is yes then
                    set nup_np_cleaned to []
                    set nup_np_clean_index to 1
                    while nup_np_clean_index is less than length(nup_np_output)
                        append("nup_np_cleaned", nup_np_output[nup_np_clean_index])
                        set nup_np_clean_index to nup_np_clean_index + 1
                    end
                    set nup_np_output to nup_np_cleaned
                end
            end
        end
        if absolute is yes then
            give back "/" + join(nup_np_output, "/")
        end
        if length(nup_np_output) is 1 then
            if nup_np_output[0] is "" and has_host is no then
                set nup_np_output to []
            end
        end
        if length(nup_np_output) is greater than 0 then
            if relative is yes and nup_np_output[0] is "" then
                // Preserve relativeness: joining ["", "evil"] with "/" would
                // otherwise become the rooted "/evil".
                set nup_np_guarded to ["."]
                for each nup_np_guard_segment in nup_np_output
                    append("nup_np_guarded", nup_np_guard_segment)
                end
                set nup_np_output to nup_np_guarded
            end
        end
        give back join(nup_np_output, "/")
    end

    to parse_port(value)
        if value is "" then
            give back nothing
        end
        set nup_port_data to bytes.from_text(value)
        set nup_port_total to length(nup_port_data)
        set nup_port_index to 0
        while nup_port_index is less than nup_port_total
            if nup_port_data[nup_port_index] is less than 48 or nup_port_data[nup_port_index] is greater than 57 then
                refuse("invalid port '" + escape_diagnostic(value) + "'")
            end
            set nup_port_index to nup_port_index + 1
        end
        set nup_port_first to 0
        while nup_port_first is less than nup_port_total
            if nup_port_data[nup_port_first] is not 48 then
                break
            end
            set nup_port_first to nup_port_first + 1
        end
        if nup_port_first is nup_port_total then
            give back 0
        end
        set nup_port_significant to nup_port_total - nup_port_first
        if nup_port_significant is greater than 5 then
            refuse("port is outside 0 to 65535")
        end
        set nup_port_digits to text.slice(value, nup_port_first, nup_port_significant)
        set nup_port_number to to_number(nup_port_digits)
        if nup_port_number is greater than 65535 then
            refuse("port is outside 0 to 65535")
        end
        give back nup_port_number
    end

    to parse_authority(authority)
        set nup_auth_userinfo to nothing
        set nup_auth_hostport to authority
        set nup_auth_at to text.last_index_of(authority, "@")
        if nup_auth_at is not nothing then
            set nup_auth_userinfo to text.slice(authority, 0, nup_auth_at)
            set nup_auth_hostport to text.slice(authority, nup_auth_at + 1, length(authority) - nup_auth_at - 1)
        end

        set nup_auth_username to nothing
        set nup_auth_password to nothing
        if nup_auth_userinfo is not nothing then
            set nup_auth_colon to text.index_of(nup_auth_userinfo, ":")
            if nup_auth_colon is nothing then
                set nup_auth_username to nup_auth_userinfo
            else
                set nup_auth_username to text.slice(nup_auth_userinfo, 0, nup_auth_colon)
                set nup_auth_password to text.slice(nup_auth_userinfo, nup_auth_colon + 1, length(nup_auth_userinfo) - nup_auth_colon - 1)
            end
        end

        set nup_auth_host to ""
        set nup_auth_port to nothing
        if starts_with(nup_auth_hostport, "[") then
            set nup_auth_close to text.index_of(nup_auth_hostport, "]")
            if nup_auth_close is nothing then
                refuse("an IPv6 host needs a closing ']'")
            end
            set nup_auth_host to text.slice(nup_auth_hostport, 0, nup_auth_close + 1)
            set nup_auth_rest to text.slice(nup_auth_hostport, nup_auth_close + 1, length(nup_auth_hostport) - nup_auth_close - 1)
            if nup_auth_rest is not "" then
                if not starts_with(nup_auth_rest, ":") then
                    refuse("unexpected text after an IPv6 host")
                end
                set nup_auth_port to parse_port(text.slice(nup_auth_rest, 1, length(nup_auth_rest) - 1))
            end
        else
            set nup_auth_colon to text.last_index_of(nup_auth_hostport, ":")
            if nup_auth_colon is nothing then
                set nup_auth_host to nup_auth_hostport
            else
                set nup_auth_maybe_host to text.slice(nup_auth_hostport, 0, nup_auth_colon)
                set nup_auth_maybe_port to text.slice(nup_auth_hostport, nup_auth_colon + 1, length(nup_auth_hostport) - nup_auth_colon - 1)
                if nup_auth_maybe_port is "" then
                    set nup_auth_host to nup_auth_maybe_host
                else if is_all_digits(nup_auth_maybe_port) then
                    set nup_auth_host to nup_auth_maybe_host
                    set nup_auth_port to parse_port(nup_auth_maybe_port)
                else
                    refuse("invalid port '" + escape_diagnostic(nup_auth_maybe_port) + "'")
                end
            end
        end

        set nup_auth_validated_host to validate_host(nup_auth_host)
        if nup_auth_validated_host is "" then
            if nup_auth_userinfo is not nothing or nup_auth_port is not nothing or text.index_of(nup_auth_hostport, ":") is not nothing then
                refuse("an empty host cannot have userinfo or port")
            end
        end
        give back {
            userinfo: nup_auth_userinfo,
            username: nup_auth_username,
            password: nup_auth_password,
            host: nup_auth_validated_host,
            port: nup_auth_port
        }
    end

    to path_starts_with_scheme(path)
        if path is "" then
            give back no
        end
        set nup_pss_first to path
        set nup_pss_slash to text.index_of(path, "/")
        if nup_pss_slash is not nothing then
            set nup_pss_first to text.slice(path, 0, nup_pss_slash)
        end
        set nup_pss_colon to text.index_of(nup_pss_first, ":")
        if nup_pss_colon is nothing or nup_pss_colon is 0 then
            give back no
        end
        give back is_scheme(text.slice(nup_pss_first, 0, nup_pss_colon))
    end

    to is_authority_requiring_scheme(scheme)
        // Hierarchical network schemes must carry an explicit authority with a
        // non-empty host. This closes parser differentials such as
        // http:evil.com, http:/evil.com, and http:////evil.com.
        if scheme is "http" or scheme is "https" or scheme is "ws" or scheme is "wss" or scheme is "ftp" then
            give back yes
        end
        give back no
    end

    to protect_path_from_authority(path, has_scheme)
        if starts_with(path, "//") then
            give back "/." + path
        end
        if has_scheme is no and path_starts_with_scheme(path) then
            give back "./" + path
        end
        give back path
    end

    to validate_serialized_userinfo(value, component, allow_colon)
        set nup_vsu_text to to_text(value)
        validate_percent_encoding(nup_vsu_text, "userinfo")
        validate_decoded_uri_component(nup_vsu_text, "userinfo")
        // Check delimiters on every decoded layer so percent-encoded (and
        // double-encoded) '/', '?', or disallowed ':' cannot smuggle an
        // authority/query boundary into serialized credentials.
        set nup_vsu_layer to nup_vsu_text
        set nup_vsu_pass to 0
        while nup_vsu_pass is less than NUP_MAX_PERCENT_DECODE_PASSES
            set nup_vsu_decoded to percent_decode_lax_component_bytes(nup_vsu_layer)
            if text.index_of(nup_vsu_decoded, "/") is not nothing or text.index_of(nup_vsu_decoded, "?") is not nothing then
                refuse("unsafe character in serialized " + component)
            end
            if allow_colon is no and text.index_of(nup_vsu_decoded, ":") is not nothing then
                refuse("unsafe character in serialized " + component)
            end
            if nup_vsu_decoded is nup_vsu_layer or text.index_of(nup_vsu_decoded, "%") is nothing then
                break
            end
            set nup_vsu_layer to nup_vsu_decoded
            set nup_vsu_pass to nup_vsu_pass + 1
        end
        give back nup_vsu_text
    end

    to require_text_field(value, component)
        if value is not nothing and not is_text(value) then
            refuse(component + " must be text")
        end
        give back value
    end

    to require_port_field(value)
        if value is nothing then
            give back nothing
        end
        if is_text(value) then
            give back value
        end
        if not is_number(value) then
            refuse("port must be text or an integer")
        end
        if value is not value then
            refuse("port must be text or an integer")
        end
        if value - value is not 0 then
            refuse("port must be text or an integer")
        end
        if math.floor(value) is not value then
            refuse("port must be text or an integer")
        end
        if value is less than 0 or value is greater than 65535 then
            refuse("numeric port is outside 0 to 65535")
        end
        give back to_text(math.floor(value))
    end

    to canonical_authority(authority)
        set nup_ca_parts to parse_authority(authority)
        set nup_ca_output to ""
        if nup_ca_parts.userinfo is not nothing then
            set nup_ca_output to nup_ca_output + validate_serialized_userinfo(nup_ca_parts.userinfo, "userinfo", yes) + "@"
        end
        set nup_ca_output to nup_ca_output + nup_ca_parts.host
        if nup_ca_parts.port is not nothing then
            set nup_ca_output to nup_ca_output + ":" + to_text(nup_ca_parts.port)
        end
        give back nup_ca_output
    end

    to canonical_component_authority(userinfo, username, password, host, port)
        if userinfo is not nothing and username is not nothing then
            set nup_cca_expected to username
            if password is not nothing then
                set nup_cca_expected to username + ":" + password
            end
            if text_equal(userinfo, nup_cca_expected) is no then
                refuse("userinfo conflicts with username or password")
            end
        end
        if (username is not nothing or userinfo is not nothing or password is not nothing or port is not nothing) and (host is nothing or host is "") then
            refuse("an empty host cannot have userinfo or port")
        end
        set nup_cca_output to ""
        if username is not nothing then
            set nup_cca_output to nup_cca_output + validate_serialized_userinfo(username, "username", no)
            if password is not nothing then
                set nup_cca_output to nup_cca_output + ":" + validate_serialized_userinfo(password, "password", yes)
            end
            set nup_cca_output to nup_cca_output + "@"
        else if userinfo is not nothing then
            set nup_cca_output to nup_cca_output + validate_serialized_userinfo(userinfo, "userinfo", yes) + "@"
        end
        if host is not nothing then
            set nup_cca_output to nup_cca_output + validate_host(host)
        end
        if port is not nothing then
            set nup_cca_port_text to require_port_field(port)
            set nup_cca_port_number to parse_port(nup_cca_port_text)
            if nup_cca_port_number is nothing then
                refuse("invalid port '" + escape_diagnostic(nup_cca_port_text) + "'")
            end
            set nup_cca_output to nup_cca_output + ":" + to_text(nup_cca_port_number)
        end
        give back nup_cca_output
    end

    // Shared query contract for parse_uri, query_pairs, and format_uri.
    // The separator scan runs before text.split so a query made only of '&'
    // cannot allocate a million split parts while the non-empty pair counter
    // stays at zero.
    to query_pair_count_bounded(query_text)
        set nup_qpc_total to length(query_text)
        if nup_qpc_total is 0 then
            give back 0
        end
        set nup_qpc_separators to 0
        set nup_qpc_pairs to 0
        set nup_qpc_part_has_chars to no
        for each nup_qpc_byte in bytes.from_text(query_text)
            if nup_qpc_byte is 38 then
                if nup_qpc_part_has_chars then
                    set nup_qpc_pairs to nup_qpc_pairs + 1
                end
                set nup_qpc_part_has_chars to no
                set nup_qpc_separators to nup_qpc_separators + 1
                if nup_qpc_separators is greater than NUP_MAX_QUERY_SEPARATORS then
                    refuse("query has too many separators (maximum " + to_text(NUP_MAX_QUERY_SEPARATORS) + ")")
                end
                if nup_qpc_pairs is greater than NUP_MAX_QUERY_PAIRS then
                    refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
                end
            else
                set nup_qpc_part_has_chars to yes
            end
        end
        if nup_qpc_part_has_chars then
            set nup_qpc_pairs to nup_qpc_pairs + 1
        end
        if nup_qpc_pairs is greater than NUP_MAX_QUERY_PAIRS then
            refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
        end
        give back nup_qpc_pairs
    end

    to validate_query_text(query_text)
        if not is_text(query_text) then
            refuse("query expects a text query string")
        end
        if length(query_text) is greater than NUP_MAX_QUERY_LENGTH then
            refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        query_pair_count_bounded(query_text)
        validate_percent_encoding(query_text, "query")
    end

    // Percent-decoded query data is a security boundary. Fail closed on any
    // byte sequence that is not valid UTF-8 instead of inventing a textual
    // "%NN" representation: a preserved invalid escape would be identical to
    // a literal percent escape (for example %FF versus %25FF), enabling query
    // parameter smuggling and cross-form key/value collisions.
    to bytes_text_strict(data)
        set nup_bts_index to 0
        set nup_bts_total to length(data)
        while nup_bts_index is less than nup_bts_total
            set nup_bts_decoded to utf8_code_point_at(data, nup_bts_index)
            set nup_bts_index to nup_bts_decoded[1]
        end
        give back bytes.text(data)
    end

    to percent_decode(value)
        if not is_text(value) then
            set nup_pd_text to to_text(value)
        else
            set nup_pd_text to value
        end
        set nup_pd_data to bytes.from_text(nup_pd_text)
        set nup_pd_output to []
        set nup_pd_index to 0
        set nup_pd_total to length(nup_pd_data)
        while nup_pd_index is less than nup_pd_total
            set nup_pd_byte to nup_pd_data[nup_pd_index]
            if nup_pd_byte is 43 then
                append("nup_pd_output", 32)
                set nup_pd_index to nup_pd_index + 1
            else if nup_pd_byte is 37 then
                if nup_pd_index + 2 is greater than or equal to nup_pd_total then
                    refuse("invalid percent-encoding at position " + to_text(nup_pd_index))
                end
                set nup_pd_high to hex_byte_value(nup_pd_data[nup_pd_index + 1])
                set nup_pd_low to hex_byte_value(nup_pd_data[nup_pd_index + 2])
                if nup_pd_high is nothing or nup_pd_low is nothing then
                    refuse("invalid percent-encoding at position " + to_text(nup_pd_index))
                end
                append("nup_pd_output", nup_pd_high * 16 + nup_pd_low)
                set nup_pd_index to nup_pd_index + 3
            else
                append("nup_pd_output", nup_pd_byte)
                set nup_pd_index to nup_pd_index + 1
            end
        end
        give back bytes_text_strict(nup_pd_output)
    end

    to hex_escape_query_key_bytes(nup_sqk_data)
        set nup_sqk_output to []
        for each nup_sqk_byte in nup_sqk_data
            set nup_sqk_high to 0
            set nup_sqk_rem to nup_sqk_byte
            while nup_sqk_rem is greater than or equal to 16
                set nup_sqk_high to nup_sqk_high + 1
                set nup_sqk_rem to nup_sqk_rem - 16
            end
            append("nup_sqk_output", 37)
            append("nup_sqk_output", hex_digit_byte(nup_sqk_high))
            append("nup_sqk_output", hex_digit_byte(nup_sqk_rem))
        end
        give back bytes.text(nup_sqk_output)
    end

    to is_reserved_query_key_token(lower_key)
        // Exact token match against the whitespace-delimited reserved list.
        // Substring matching allowed keys containing spaces (for example
        // "key constructor") to be mistaken for a reserved token.
        if lower_key is "" then
            give back no
        end
        if text.index_of(lower_key, " ") is not nothing then
            give back no
        end
        // The reserved token list is padded with leading/trailing spaces so a
        // bounded search for " key " matches only a complete token.
        if text.index_of(NUP_RESERVED_BARE_QUERY_KEYS, " " + lower_key + " ") is nothing then
            give back no
        end
        give back yes
    end

    to query_key_requires_full_escape(key)
        if key is "" then
            give back no
        end
        set nup_qkr_data to bytes.from_text(key)
        set nup_qkr_first to nup_qkr_data[0]
        if nup_qkr_first is 95 then
            give back yes
        end
        for each nup_qkr_byte in nup_qkr_data
            if nup_qkr_byte is 95 then
                give back yes
            end
            if nup_qkr_byte is greater than or equal to 65 and nup_qkr_byte is less than or equal to 90 then
                give back yes
            end
        end
        if is_reserved_query_key_token(lowercase(key)) then
            give back yes
        end
        give back no
    end

    to sanitize_query_record_key(key)
        if not is_text(key) then
            refuse("query key must be text")
        end
        if key is "" then
            give back "%"
        end
        set nup_sqk_data to bytes.from_text(key)
        if query_key_requires_full_escape(key) then
            give back hex_escape_query_key_bytes(nup_sqk_data)
        end
        // Escape '%' and ASCII controls only. Escaping '%' as %25 keeps
        // collisions impossible between raw key text and escaped forms.
        set nup_sqk_output to []
        for each nup_sqk_byte in nup_sqk_data
            if nup_sqk_byte is 37 or nup_sqk_byte is less than 32 or nup_sqk_byte is 127 then
                set nup_sqk_high to 0
                set nup_sqk_rem to nup_sqk_byte
                while nup_sqk_rem is greater than or equal to 16
                    set nup_sqk_high to nup_sqk_high + 1
                    set nup_sqk_rem to nup_sqk_rem - 16
                end
                append("nup_sqk_output", 37)
                append("nup_sqk_output", hex_digit_byte(nup_sqk_high))
                append("nup_sqk_output", hex_digit_byte(nup_sqk_rem))
            else
                append("nup_sqk_output", nup_sqk_byte)
            end
        end
        give back bytes.text(nup_sqk_output)
    end

    to entries_to_record(entries)
        set nup_record_names to []
        set nup_record_values to []
        for each nup_record_entry in entries
            append("nup_record_names", nup_record_entry.key)
            append("nup_record_values", nup_record_entry.value)
        end
        give back collections.namedtuple(nup_record_names, nup_record_values)
    end

    to query_pairs_from_text(query_text)
        if not is_text(query_text) then
            refuse("query_pairs expects a text query string")
        end
        if length(query_text) is greater than NUP_MAX_QUERY_LENGTH then
            refuse("query exceeds maximum length of " + to_text(NUP_MAX_QUERY_LENGTH))
        end
        if query_text is "" then
            give back []
        end
        validate_query_text(query_text)

        set nup_qp_result to []
        for each nup_qp_part in text.split(query_text, "&")
            if nup_qp_part is not "" then
                if length(nup_qp_result) is greater than or equal to NUP_MAX_QUERY_PAIRS then
                    refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
                end
                set nup_qp_equals to text.index_of(nup_qp_part, "=")
                if nup_qp_equals is nothing then
                    set nup_qp_key to percent_decode(nup_qp_part)
                    set nup_qp_value to ""
                else
                    set nup_qp_key to percent_decode(text.slice(nup_qp_part, 0, nup_qp_equals))
                    set nup_qp_value to percent_decode(text.slice(nup_qp_part, nup_qp_equals + 1, length(nup_qp_part) - nup_qp_equals - 1))
                end
                append("nup_qp_result", [nup_qp_key, nup_qp_value])
            end
        end
        give back nup_qp_result
    end

    to query_pairs(query)
        if query is nothing then
            give back []
        end
        if not is_text(query) then
            refuse("query_pairs expects a text query string")
        end

        set nup_qp_text to query
        if starts_with(nup_qp_text, "?") then
            set nup_qp_text to text.slice(nup_qp_text, 1, length(nup_qp_text) - 1)
        end
        give back query_pairs_from_text(nup_qp_text)
    end

    to query_record_from_pairs(pairs)
        set nup_qr_total to length(pairs)
        if nup_qr_total is 0 then
            give back entries_to_record([])
        end
        if nup_qr_total is greater than NUP_MAX_QUERY_PAIRS then
            refuse("query has too many pairs (maximum " + to_text(NUP_MAX_QUERY_PAIRS) + ")")
        end
        set nup_qr_last_values to collections.defaultdict(nothing)
        set nup_qr_names to []
        set nup_qr_index to 0
        while nup_qr_index is less than nup_qr_total
            set nup_qr_pair to pairs[nup_qr_index]
            set nup_qr_key to sanitize_query_record_key(nup_qr_pair[0])
            if collections.get(nup_qr_last_values, nup_qr_key).value is nothing then
                append("nup_qr_names", nup_qr_key)
            end
            set nup_qr_last_values to collections.put(nup_qr_last_values, nup_qr_key, nup_qr_pair[1])
            set nup_qr_index to nup_qr_index + 1
        end
        set nup_qr_values to []
        for each nup_qr_name in nup_qr_names
            append("nup_qr_values", collections.get(nup_qr_last_values, nup_qr_name).value)
        end
        give back collections.namedtuple(nup_qr_names, nup_qr_values)
    end

    to query_record(query)
        give back query_record_from_pairs(query_pairs(query))
    end

    // Control/Unicode validation filter for decoded query data. query_pairs
    // keeps its historical permissive decoding contract; query_pairs_strict
    // and parse/format decoded validation refuse decoded C0, DEL, C1, and
    // Unicode line/paragraph separators plus format/bidi/noncharacters.
    // Boundary-safe validation additionally rejects decoded ASCII delimiters
    // and traversal sequences; use validate_decoded_boundary_component or
    // query_pairs_safe when values cross filename/header/HTML/command
    // boundaries.
    to is_decoded_control_code_point(code_point)
        if code_point is less than 32 or code_point is 127 then
            give back yes
        end
        if code_point is greater than or equal to 128 and code_point is less than or equal to 159 then
            give back yes
        end
        if code_point is 8232 or code_point is 8233 then
            give back yes
        end
        give back no
    end

    // Strict decoded validation mirrors the dangerous format, bidi, tag,
    // whitespace, and noncharacter ranges rejected by raw URI validation while
    // still allowing ordinary printable Unicode plus space and NBSP (which are
    // intentional decoded query text).
    to is_decoded_forbidden_unicode(code_point)
        if code_point is 32 or code_point is 160 then
            give back no
        end
        if is_forbidden_code_point(code_point) then
            give back yes
        end
        give back no
    end

    to validate_decoded_query_component(value, component)
        if not is_text(component) then
            refuse("component label must be text")
        end
        set nup_dqc_label to escape_diagnostic(component)
        if not is_text(value) then
            refuse(nup_dqc_label + " must be text")
        end
        set nup_dqc_data to bytes.from_text(value)
        set nup_dqc_index to 0
        while nup_dqc_index is less than length(nup_dqc_data)
            set nup_dqc_decoded to utf8_code_point_at(nup_dqc_data, nup_dqc_index)
            if is_decoded_control_code_point(nup_dqc_decoded[0]) then
                refuse("control character in decoded " + nup_dqc_label)
            end
            if is_decoded_forbidden_unicode(nup_dqc_decoded[0]) then
                refuse("forbidden Unicode character in decoded " + nup_dqc_label)
            end
            set nup_dqc_index to nup_dqc_decoded[1]
        end
        give back value
    end

    to percent_decode_component_bytes(value)
        set nup_pdcb_data to bytes.from_text(value)
        set nup_pdcb_output to []
        set nup_pdcb_index to 0
        set nup_pdcb_total to length(nup_pdcb_data)
        while nup_pdcb_index is less than nup_pdcb_total
            set nup_pdcb_byte to nup_pdcb_data[nup_pdcb_index]
            if nup_pdcb_byte is 37 then
                if nup_pdcb_index + 2 is greater than or equal to nup_pdcb_total then
                    refuse("invalid percent-encoding at position " + to_text(nup_pdcb_index))
                end
                set nup_pdcb_high to hex_byte_value(nup_pdcb_data[nup_pdcb_index + 1])
                set nup_pdcb_low to hex_byte_value(nup_pdcb_data[nup_pdcb_index + 2])
                if nup_pdcb_high is nothing or nup_pdcb_low is nothing then
                    refuse("invalid percent-encoding at position " + to_text(nup_pdcb_index))
                end
                append("nup_pdcb_output", nup_pdcb_high * 16 + nup_pdcb_low)
                set nup_pdcb_index to nup_pdcb_index + 3
            else
                append("nup_pdcb_output", nup_pdcb_byte)
                set nup_pdcb_index to nup_pdcb_index + 1
            end
        end
        give back bytes_text_strict(nup_pdcb_output)
    end

    to percent_decode_lax_component_bytes(value)
        // Decode only well-formed %HH sequences and leave stray percent bytes
        // literal. Used on already-decoded inner layers so a literal '%' from
        // single-encoded %25 is not mistaken for a fresh malformed escape.
        set nup_pdl_data to bytes.from_text(value)
        set nup_pdl_output to []
        set nup_pdl_index to 0
        set nup_pdl_total to length(nup_pdl_data)
        while nup_pdl_index is less than nup_pdl_total
            set nup_pdl_byte to nup_pdl_data[nup_pdl_index]
            if nup_pdl_byte is 37 and nup_pdl_index + 2 is less than nup_pdl_total then
                set nup_pdl_high to hex_byte_value(nup_pdl_data[nup_pdl_index + 1])
                set nup_pdl_low to hex_byte_value(nup_pdl_data[nup_pdl_index + 2])
                if nup_pdl_high is not nothing and nup_pdl_low is not nothing then
                    append("nup_pdl_output", nup_pdl_high * 16 + nup_pdl_low)
                    set nup_pdl_index to nup_pdl_index + 3
                else
                    append("nup_pdl_output", nup_pdl_byte)
                    set nup_pdl_index to nup_pdl_index + 1
                end
            else
                append("nup_pdl_output", nup_pdl_byte)
                set nup_pdl_index to nup_pdl_index + 1
            end
        end
        give back bytes_text_strict(nup_pdl_output)
    end

    // Strict decoded boundary shared by parse_uri and format_uri for path,
    // fragment, and query data. Percent escapes are decoded as bytes (without
    // query '+' conversion) and any invalid UTF-8, C0/DEL/C1 control, format,
    // bidi, line-separator, or noncharacter payload is refused fail-closed.
    to validate_decoded_uri_component(value, component)
        if not is_text(value) then
            refuse(component + " must be text")
        end
        // Structural URI components (path/userinfo/query) are validated as
        // decoded boundaries: reject invalid UTF-8, controls, forbidden
        // Unicode, decoded ASCII delimiters, and encoded traversal sequences,
        // including multi-encoded forms.
        give back validate_recursive_decoded_bytes(value, component, NUP_DECODE_MODE_URI_COMPONENT, yes)
    end

    // Fragments are never sent to a host and retain RFC 3986 permissive
    // percent-encoded punctuation (for example %60), while still rejecting
    // controls and forbidden Unicode across bounded decode layers.
    to validate_decoded_fragment_component(value)
        if not is_text(value) then
            refuse("fragment must be text")
        end
        give back validate_recursive_decoded_bytes(value, "fragment", NUP_DECODE_MODE_CONTROL_ONLY, yes)
    end

    to percent_decode_lax_bytes(data)
        set nup_pdlb_output to []
        set nup_pdlb_index to 0
        set nup_pdlb_total to length(data)
        while nup_pdlb_index is less than nup_pdlb_total
            set nup_pdlb_byte to data[nup_pdlb_index]
            if nup_pdlb_byte is 37 and nup_pdlb_index + 2 is less than nup_pdlb_total then
                set nup_pdlb_high to hex_byte_value(data[nup_pdlb_index + 1])
                set nup_pdlb_low to hex_byte_value(data[nup_pdlb_index + 2])
                if nup_pdlb_high is not nothing and nup_pdlb_low is not nothing then
                    append("nup_pdlb_output", nup_pdlb_high * 16 + nup_pdlb_low)
                    set nup_pdlb_index to nup_pdlb_index + 3
                else
                    append("nup_pdlb_output", nup_pdlb_byte)
                    set nup_pdlb_index to nup_pdlb_index + 1
                end
            else
                append("nup_pdlb_output", nup_pdlb_byte)
                set nup_pdlb_index to nup_pdlb_index + 1
            end
        end
        give back nup_pdlb_output
    end

    to byte_lists_equal(left, right)
        if length(left) is not length(right) then
            give back no
        end
        set nup_ble_index to 0
        while nup_ble_index is less than length(left)
            if left[nup_ble_index] is not right[nup_ble_index] then
                give back no
            end
            set nup_ble_index to nup_ble_index + 1
        end
        give back yes
    end

    to is_decoded_uri_forbidden_byte(byte)
        // ASCII delimiters/metacharacters unsafe in decoded URI components.
        // Apostrophe is a legal RFC 3986 sub-delim in paths; the stricter
        // query/safe-boundary checks below still reject it where needed.
        if byte is 92 or byte is 60 or byte is 62 or byte is 34 then
            give back yes
        end
        if byte is 123 or byte is 125 or byte is 124 or byte is 94 or byte is 96 then
            give back yes
        end
        give back no
    end

    to is_decoded_boundary_forbidden_byte(byte)
        // ASCII delimiters/metacharacters unsafe across filename/header/HTML/command
        // boundaries after decoding.
        if is_decoded_uri_forbidden_byte(byte) then
            give back yes
        end
        if byte is 39 then
            give back yes
        end
        if byte is 47 or byte is 59 or byte is 36 or byte is 38 then
            give back yes
        end
        if byte is 40 or byte is 41 or byte is 63 then
            give back yes
        end
        give back no
    end

    to is_double_dot_segment_at(data, index)
        // Detect a '..' path segment bounded by separators or string ends.
        set nup_dds_total to length(data)
        if data[index] is not 46 then
            give back no
        end
        if index + 1 is greater than or equal to nup_dds_total then
            give back no
        end
        if data[index + 1] is not 46 then
            give back no
        end
        if index is greater than 0 and data[index - 1] is not 47 then
            give back no
        end
        if index + 2 is less than nup_dds_total and data[index + 2] is not 47 then
            give back no
        end
        give back yes
    end

    to validate_decoded_bytes_layer(data, component, mode, raw_has_percent, reject_invalid_utf8, pass_number)
        set nup_vdbl_index to 0
        set nup_vdbl_prev_dot to no
        set nup_vdbl_total to length(data)
        while nup_vdbl_index is less than nup_vdbl_total
            set nup_vdbl_byte to data[nup_vdbl_index]
            if nup_vdbl_byte is less than 128 then
                if nup_vdbl_byte is less than 32 or nup_vdbl_byte is 127 then
                    refuse("control character in decoded " + component)
                end
                if mode is NUP_DECODE_MODE_URI_COMPONENT or mode is NUP_DECODE_MODE_URI_QUERY then
                    // '/' is not forbidden in URI data: encoded slashes (%2F)
                    // are valid path/query bytes and existing behavior keeps
                    // them encoded during normalization.
                    if is_decoded_uri_forbidden_byte(nup_vdbl_byte) then
                        refuse("unsafe decoded delimiter in " + component)
                    end
                    if mode is NUP_DECODE_MODE_URI_QUERY and nup_vdbl_byte is 39 then
                        refuse("unsafe decoded delimiter in " + component)
                    end
                    // Encoded traversal smuggling: reject dot-dot when the
                    // original component contained percent-encoding, so
                    // literal relative references like "../a" remain
                    // parseable but encoded/double-encoded traversal is
                    // blocked.
                    if raw_has_percent is yes then
                        if nup_vdbl_byte is 46 then
                            if nup_vdbl_prev_dot then
                                refuse("path traversal sequence in decoded " + component)
                            end
                            set nup_vdbl_prev_dot to yes
                        else
                            set nup_vdbl_prev_dot to no
                        end
                    else
                        set nup_vdbl_prev_dot to no
                    end
                end
                if mode is NUP_DECODE_MODE_SAFE_BOUNDARY then
                    if is_decoded_boundary_forbidden_byte(nup_vdbl_byte) then
                        refuse("unsafe decoded delimiter in " + component)
                    end
                    if nup_vdbl_byte is 46 then
                        if nup_vdbl_total is 1 then
                            refuse("path traversal segment in decoded " + component)
                        end
                        if is_double_dot_segment_at(data, nup_vdbl_index) then
                            refuse("path traversal sequence in decoded " + component)
                        end
                    end
                end
                set nup_vdbl_index to nup_vdbl_index + 1
            else
                set nup_vdbl_prev_dot to no
                set nup_vdbl_cp to nothing
                set nup_vdbl_valid to no
                try
                    set nup_vdbl_cp to utf8_code_point_at(data, nup_vdbl_index)
                    set nup_vdbl_valid to yes
                catch error of Runtime
                    set nup_vdbl_valid to no
                end
                if nup_vdbl_valid then
                    if is_decoded_control_code_point(nup_vdbl_cp[0]) then
                        refuse("control character in decoded " + component)
                    end
                    if is_decoded_forbidden_unicode(nup_vdbl_cp[0]) then
                        refuse("forbidden Unicode character in decoded " + component)
                    end
                    set nup_vdbl_index to nup_vdbl_cp[1]
                else
                    // Raw/first-layer invalid UTF-8 escapes fail closed.
                    // Invalid bytes left as literal text from an inner '%25'
                    // layer cannot form a control; continue scanning bytes so
                    // later ASCII escapes are still validated.
                    if reject_invalid_utf8 is yes and pass_number is less than or equal to 1 then
                        refuse("invalid UTF-8 in decoded " + component)
                    end
                    set nup_vdbl_index to nup_vdbl_index + 1
                end
            end
        end
        give back data
    end

    to bytes_has_encoded_dot_or_slash(data)
        // Detect %2e/%2E (dot) or %2f/%2F (slash) anywhere in this layer so
        // traversal checks trigger on the decoded layer that produced them,
        // not on unrelated escapes elsewhere in the component.
        set nup_bhed_total to length(data)
        set nup_bhed_index to 0
        while nup_bhed_index + 2 is less than nup_bhed_total
            if data[nup_bhed_index] is 37 and data[nup_bhed_index + 1] is 50 then
                set nup_bhed_third to data[nup_bhed_index + 2]
                if nup_bhed_third is 101 or nup_bhed_third is 69 or nup_bhed_third is 102 or nup_bhed_third is 70 then
                    give back yes
                end
            end
            set nup_bhed_index to nup_bhed_index + 1
        end
        give back no
    end

    to validate_recursive_decoded_bytes(value, component, mode, reject_invalid_utf8)
        if not is_text(value) then
            refuse(component + " must be text")
        end
        set nup_vrdb_layer to bytes.from_text(value)
        set nup_vrdb_pass to 0
        set nup_vrdb_encoded_traversal to no
        while nup_vrdb_pass is less than NUP_MAX_PERCENT_DECODE_PASSES
            validate_decoded_bytes_layer(nup_vrdb_layer, component, mode, nup_vrdb_encoded_traversal, reject_invalid_utf8, nup_vrdb_pass)
            set nup_vrdb_next_encoded to bytes_has_encoded_dot_or_slash(nup_vrdb_layer)
            set nup_vrdb_decoded to percent_decode_lax_bytes(nup_vrdb_layer)
            if byte_lists_equal(nup_vrdb_decoded, nup_vrdb_layer) then
                give back value
            end
            set nup_vrdb_layer to nup_vrdb_decoded
            set nup_vrdb_encoded_traversal to nup_vrdb_next_encoded
            set nup_vrdb_pass to nup_vrdb_pass + 1
        end
        refuse("percent-encoding nesting too deep in " + component)
        give back value
    end

    to validate_decoded_boundary_component(value, component)
        if not is_text(component) then
            refuse("component label must be text")
        end
        give back validate_recursive_decoded_bytes(value, component, NUP_DECODE_MODE_SAFE_BOUNDARY, no)
    end

    to validate_decoded_query_pairs_boundary(pairs)
        for each nup_vdqpb_pair in pairs
            validate_decoded_boundary_component(nup_vdqpb_pair[0], "query name")
            validate_decoded_boundary_component(nup_vdqpb_pair[1], "query value")
        end
        give back pairs
    end

    to validate_decoded_query_pairs_uri(pairs)
        for each nup_vdqpu_pair in pairs
            if not is_text(nup_vdqpu_pair[0]) then
                refuse("query name must be text")
            end
            validate_recursive_decoded_bytes(nup_vdqpu_pair[0], "query name", NUP_DECODE_MODE_URI_QUERY, no)
            if not is_text(nup_vdqpu_pair[1]) then
                refuse("query value must be text")
            end
            validate_recursive_decoded_bytes(nup_vdqpu_pair[1], "query value", NUP_DECODE_MODE_URI_QUERY, no)
        end
        give back pairs
    end

    to query_pairs_boundary(query)
        set nup_qpb_pairs to query_pairs(query)
        give back validate_decoded_query_pairs_boundary(nup_qpb_pairs)
    end

    to validate_recursively_decoded_text(value, component)
        if not is_text(value) then
            refuse(component + " must be text")
        end
        if text.index_of(value, "%") is nothing then
            validate_decoded_query_component(value, component)
            give back value
        end
        set nup_vrdt_layer to value
        set nup_vrdt_pass to 0
        while nup_vrdt_pass is less than NUP_MAX_PERCENT_DECODE_PASSES
            validate_decoded_query_component(nup_vrdt_layer, component)
            set nup_vrdt_decoded to nothing
            set nup_vrdt_ok to no
            try
                set nup_vrdt_decoded to percent_decode_lax_component_bytes(nup_vrdt_layer)
                set nup_vrdt_ok to yes
            catch error of Runtime
                set nup_vrdt_ok to no
            end
            if nup_vrdt_ok is no then
                // Literal inner percent bytes may be invalid UTF-8; fall back
                // to byte-layer scanning so hidden ASCII controls and deeper
                // valid escapes are still rejected.
                give back validate_recursive_decoded_bytes(value, component, NUP_DECODE_MODE_CONTROL_ONLY, no)
            end
            if nup_vrdt_decoded is nup_vrdt_layer then
                give back value
            end
            if text.index_of(nup_vrdt_decoded, "%") is nothing then
                validate_decoded_query_component(nup_vrdt_decoded, component)
                give back value
            end
            set nup_vrdt_layer to nup_vrdt_decoded
            set nup_vrdt_pass to nup_vrdt_pass + 1
        end
        refuse("percent-encoding nesting too deep in " + component)
        give back value
    end

    to validate_decoded_query_pairs(pairs)
        for each nup_vdqp_pair in pairs
            validate_recursively_decoded_text(nup_vdqp_pair[0], "query name")
            validate_recursively_decoded_text(nup_vdqp_pair[1], "query value")
        end
        give back pairs
    end

    to query_pairs_strict(query)
        set nup_qps_pairs to query_pairs(query)
        // Strict query validation is the recursive control/Unicode filter.
        // Delimiter and traversal boundaries live in query_pairs_safe.
        give back validate_decoded_query_pairs(nup_qps_pairs)
    end

    to query_pairs_safe(query)
        set nup_qpsafe_pairs to query_pairs(query)
        give back validate_decoded_query_pairs_boundary(nup_qpsafe_pairs)
    end

    to format_uri(parts)
        if not is_record(parts) then
            refuse("format_uri expects a URI record")
        end

        set nup_fmt_scheme to require_text_field(parts.scheme, "scheme")
        set nup_fmt_authority to require_text_field(parts.authority, "authority")
        set nup_fmt_userinfo to require_text_field(parts.userinfo, "userinfo")
        set nup_fmt_username to require_text_field(parts.username, "username")
        set nup_fmt_password to require_text_field(parts.password, "password")
        set nup_fmt_host to require_text_field(parts.host, "host")
        set nup_fmt_port to parts.port
        set nup_fmt_path to require_text_field(parts.path, "path")
        set nup_fmt_query to require_text_field(parts.query, "query")
        set nup_fmt_fragment to require_text_field(parts.fragment, "fragment")

        set nup_fmt_output to ""

        if nup_fmt_userinfo is not nothing and nup_fmt_username is not nothing then
            set nup_fmt_expected_userinfo to nup_fmt_username
            if nup_fmt_password is not nothing then
                set nup_fmt_expected_userinfo to nup_fmt_username + ":" + nup_fmt_password
            end
            if text_equal(nup_fmt_userinfo, nup_fmt_expected_userinfo) is no then
                refuse("userinfo conflicts with username or password")
            end
        end
        if nup_fmt_scheme is not nothing then
            if length(nup_fmt_scheme) is greater than NUP_MAX_URI_LENGTH then
                refuse("scheme exceeds maximum length")
            end
        end
        if nup_fmt_authority is not nothing then
            if length(nup_fmt_authority) is greater than NUP_MAX_URI_LENGTH then
                refuse("authority exceeds maximum length")
            end
        end
        if nup_fmt_userinfo is not nothing then
            if length(nup_fmt_userinfo) is greater than NUP_MAX_URI_LENGTH then
                refuse("userinfo exceeds maximum length")
            end
        end
        if nup_fmt_username is not nothing then
            if length(nup_fmt_username) is greater than NUP_MAX_URI_LENGTH then
                refuse("username exceeds maximum length")
            end
        end
        if nup_fmt_password is not nothing then
            if length(nup_fmt_password) is greater than NUP_MAX_URI_LENGTH then
                refuse("password exceeds maximum length")
            end
        end
        if nup_fmt_host is not nothing then
            if length(nup_fmt_host) is greater than NUP_MAX_URI_LENGTH then
                refuse("host exceeds maximum length")
            end
        end
        if nup_fmt_port is not nothing then
            if is_text(nup_fmt_port) then
                if length(nup_fmt_port) is greater than NUP_MAX_URI_LENGTH then
                    refuse("port exceeds maximum length")
                end
            end
        end
        if nup_fmt_path is not nothing then
            if length(nup_fmt_path) is greater than NUP_MAX_URI_LENGTH then
                refuse("path exceeds maximum length")
            end
        end
        if nup_fmt_fragment is not nothing then
            if length(nup_fmt_fragment) is greater than NUP_MAX_URI_LENGTH then
                refuse("fragment exceeds maximum length")
            end
        end

        if nup_fmt_password is not nothing and nup_fmt_username is nothing then
            refuse("password requires a username")
        end

        set nup_fmt_has_scheme to no
        if nup_fmt_scheme is not nothing and nup_fmt_scheme is not "" then
            if not is_scheme(nup_fmt_scheme) then
                refuse("invalid scheme '" + escape_diagnostic(nup_fmt_scheme) + "'")
            end
            set nup_fmt_has_scheme to yes
            set nup_fmt_output to nup_fmt_output + lowercase(nup_fmt_scheme) + ":"
        end

        set nup_fmt_has_authority_parts to no
        if nup_fmt_username is not nothing or nup_fmt_userinfo is not nothing or nup_fmt_host is not nothing or nup_fmt_port is not nothing then
            set nup_fmt_has_authority_parts to yes
        end
        set nup_fmt_has_authority to nup_fmt_authority is not nothing or nup_fmt_has_authority_parts
        set nup_fmt_scheme_lower to nothing
        set nup_fmt_scheme_authority_parts to nothing
        if nup_fmt_has_scheme then
            set nup_fmt_scheme_lower to lowercase(nup_fmt_scheme)
        end
        if nup_fmt_scheme_lower is not nothing and is_authority_requiring_scheme(nup_fmt_scheme_lower) then
            if nup_fmt_has_authority is no then
                refuse("scheme '" + nup_fmt_scheme_lower + "' requires an authority")
            end
            if nup_fmt_has_authority_parts is yes then
                if nup_fmt_host is nothing or nup_fmt_host is "" then
                    refuse("scheme '" + nup_fmt_scheme_lower + "' requires a non-empty host")
                end
            else
                set nup_fmt_scheme_authority_parts to parse_authority(nup_fmt_authority)
                if nup_fmt_scheme_authority_parts.host is nothing or nup_fmt_scheme_authority_parts.host is "" then
                    refuse("scheme '" + nup_fmt_scheme_lower + "' requires a non-empty host")
                end
            end
        end

        if nup_fmt_has_authority then
            set nup_fmt_output to nup_fmt_output + "//"
            if nup_fmt_has_authority_parts is no then
                set nup_fmt_output to nup_fmt_output + canonical_authority(nup_fmt_authority)
            else
                set nup_fmt_component_authority to canonical_component_authority(nup_fmt_userinfo, nup_fmt_username, nup_fmt_password, nup_fmt_host, nup_fmt_port)
                if nup_fmt_authority is not nothing then
                    set nup_fmt_authority_canonical to canonical_authority(nup_fmt_authority)
                    set nup_fmt_has_credentials to no
                    if nup_fmt_userinfo is not nothing or nup_fmt_username is not nothing or nup_fmt_password is not nothing or text.index_of(nup_fmt_authority, "@") is not nothing then
                        set nup_fmt_has_credentials to yes
                    end
                    if nup_fmt_has_credentials is yes then
                        if text_equal(nup_fmt_authority_canonical, nup_fmt_component_authority) is no then
                            refuse("authority conflicts with component fields")
                        end
                    else if nup_fmt_authority_canonical is not nup_fmt_component_authority then
                        refuse("authority conflicts with component fields")
                    end
                end
                set nup_fmt_output to nup_fmt_output + nup_fmt_component_authority
            end
        end

        if nup_fmt_path is not nothing then
            set nup_fmt_path_text to nup_fmt_path
            validate_percent_encoding(nup_fmt_path_text, "path")
            validate_decoded_uri_component(nup_fmt_path_text, "path")
            if text.index_of(nup_fmt_path_text, "?") is not nothing then
                refuse("invalid character in path")
            end
            if nup_fmt_has_authority then
                if nup_fmt_path_text is not "" and not starts_with(nup_fmt_path_text, "/") then
                    refuse("a URI with an authority must have an empty or absolute path")
                end
                if starts_with(nup_fmt_path_text, "//") then
                    if nup_fmt_has_authority_parts is yes then
                        if nup_fmt_host is nothing or nup_fmt_host is "" then
                            refuse("an empty authority cannot have a path beginning with '//'")
                        end
                    else
                        if nup_fmt_authority is not nothing then
                            set nup_fmt_path_authority_parts to parse_authority(nup_fmt_authority)
                            if nup_fmt_path_authority_parts.host is "" then
                                refuse("an empty authority cannot have a path beginning with '//'")
                            end
                        end
                    end
                end
            end
            if not nup_fmt_has_authority then
                set nup_fmt_path_text to protect_path_from_authority(nup_fmt_path_text, nup_fmt_has_scheme)
            end
            set nup_fmt_output to nup_fmt_output + nup_fmt_path_text
        end

        if nup_fmt_query is not nothing then
            set nup_fmt_query_text to nup_fmt_query
            validate_query_text(nup_fmt_query_text)
            validate_decoded_uri_component(nup_fmt_query_text, "query")
            validate_decoded_query_pairs_uri(query_pairs_from_text(nup_fmt_query_text))
            set nup_fmt_output to nup_fmt_output + "?" + nup_fmt_query_text
        end

        if nup_fmt_fragment is not nothing then
            set nup_fmt_fragment_text to nup_fmt_fragment
            validate_percent_encoding(nup_fmt_fragment_text, "fragment")
            validate_decoded_fragment_component(nup_fmt_fragment_text)
            set nup_fmt_output to nup_fmt_output + "#" + nup_fmt_fragment_text
        end

        if length(nup_fmt_output) is greater than NUP_MAX_URI_LENGTH then
            refuse("formatted URI exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
        end
        give back nup_fmt_output
    end

    to parse_uri(raw)
        if not is_text(raw) then
            refuse("parse_uri expects a text URI")
        end
        if length(raw) is greater than NUP_MAX_URI_LENGTH then
            refuse("URI exceeds maximum length of " + to_text(NUP_MAX_URI_LENGTH))
        end

        // Intentional compatibility choice: surrounding ASCII whitespace
        // (space, tab, CR, LF) is trimmed; interior and non-ASCII boundary
        // whitespace remains rejected. Documented in README.
        set nup_parse_text to trim_ascii(raw)

        set nup_parse_fragment to nothing
        set nup_parse_hash_at to text.index_of(nup_parse_text, "#")
        if nup_parse_hash_at is not nothing then
            set nup_parse_fragment to text.slice(nup_parse_text, nup_parse_hash_at + 1, length(nup_parse_text) - nup_parse_hash_at - 1)
            set nup_parse_text to text.slice(nup_parse_text, 0, nup_parse_hash_at)
        end
        if nup_parse_fragment is not nothing then
            validate_percent_encoding(nup_parse_fragment, "fragment")
            validate_decoded_fragment_component(nup_parse_fragment)
        end

        set nup_parse_query to nothing
        set nup_parse_question_at to text.index_of(nup_parse_text, "?")
        if nup_parse_question_at is not nothing then
            set nup_parse_query to text.slice(nup_parse_text, nup_parse_question_at + 1, length(nup_parse_text) - nup_parse_question_at - 1)
            set nup_parse_text to text.slice(nup_parse_text, 0, nup_parse_question_at)
        end
        if nup_parse_query is not nothing then
            validate_percent_encoding(nup_parse_query, "query")
        end

        set nup_parse_scheme to nothing
        set nup_parse_colon_at to text.index_of(nup_parse_text, ":")
        if nup_parse_colon_at is not nothing then
            set nup_parse_possible_scheme to text.slice(nup_parse_text, 0, nup_parse_colon_at)
            if is_scheme(nup_parse_possible_scheme) then
                set nup_parse_scheme to lowercase(nup_parse_possible_scheme)
                set nup_parse_text to text.slice(nup_parse_text, nup_parse_colon_at + 1, length(nup_parse_text) - nup_parse_colon_at - 1)
            end
        end

        set nup_parse_authority to nothing
        set nup_parse_userinfo to nothing
        set nup_parse_username to nothing
        set nup_parse_password to nothing
        set nup_parse_host to nothing
        set nup_parse_port to nothing

        if starts_with(nup_parse_text, "//") then
            set nup_parse_after to text.slice(nup_parse_text, 2, length(nup_parse_text) - 2)
            set nup_parse_slash_at to text.index_of(nup_parse_after, "/")
            if nup_parse_slash_at is nothing then
                set nup_parse_authority to nup_parse_after
                set nup_parse_text to ""
            else
                set nup_parse_authority to text.slice(nup_parse_after, 0, nup_parse_slash_at)
                set nup_parse_text to text.slice(nup_parse_after, nup_parse_slash_at, length(nup_parse_after) - nup_parse_slash_at)
            end
            set nup_parse_authority_parts to parse_authority(nup_parse_authority)
            set nup_parse_userinfo to nup_parse_authority_parts.userinfo
            set nup_parse_username to nup_parse_authority_parts.username
            set nup_parse_password to nup_parse_authority_parts.password
            set nup_parse_host to nup_parse_authority_parts.host
            set nup_parse_port to nup_parse_authority_parts.port
        end
        if nup_parse_userinfo is not nothing then
            validate_serialized_userinfo(nup_parse_userinfo, "userinfo", yes)
        end
        if nup_parse_username is not nothing then
            validate_serialized_userinfo(nup_parse_username, "username", no)
        end
        if nup_parse_password is not nothing then
            validate_serialized_userinfo(nup_parse_password, "password", yes)
        end

        validate_percent_encoding(nup_parse_text, "path")
        validate_decoded_uri_component(nup_parse_text, "path")
        set nup_parse_path to nup_parse_text
        if nup_parse_authority is not nothing then
            if nup_parse_path is not "" and not starts_with(nup_parse_path, "/") then
                refuse("a URI with an authority must have an empty or absolute path")
            end
            if nup_parse_authority is "" and starts_with(nup_parse_path, "//") then
                refuse("an empty authority cannot have a path beginning with '//'")
            end
        end
        if nup_parse_authority is nothing and starts_with(nup_parse_path, "//") then
            refuse("a URI without an authority cannot start its path with '//'")
        end
        if nup_parse_scheme is not nothing and is_authority_requiring_scheme(nup_parse_scheme) then
            if nup_parse_authority is nothing then
                refuse("scheme '" + nup_parse_scheme + "' requires an authority")
            end
            if nup_parse_host is nothing or nup_parse_host is "" then
                refuse("scheme '" + nup_parse_scheme + "' requires a non-empty host")
            end
        end
        if nup_parse_query is nothing then
            set nup_parse_pairs to []
            set nup_parse_params to entries_to_record([])
        else
            validate_percent_encoding(nup_parse_query, "query")
            validate_decoded_uri_component(nup_parse_query, "query")
            set nup_parse_pairs to query_pairs_from_text(nup_parse_query)
            validate_decoded_query_pairs_uri(nup_parse_pairs)
            set nup_parse_params to query_record_from_pairs(nup_parse_pairs)
        end

        set nup_parse_result to {
            scheme: nup_parse_scheme,
            authority: nup_parse_authority,
            userinfo: nup_parse_userinfo,
            username: nup_parse_username,
            password: nup_parse_password,
            host: nup_parse_host,
            port: nup_parse_port,
            path: nup_parse_path,
            query: nup_parse_query,
            fragment: nup_parse_fragment,
            query_params: nup_parse_params,
            query_pairs: nup_parse_pairs,
            href: ""
        }
        set nup_parse_result.href to format_uri(nup_parse_result)
        give back nup_parse_result
    end

    to default_port(scheme)
        if scheme is "http" or scheme is "ws" then
            give back 80
        end
        if scheme is "https" or scheme is "wss" then
            give back 443
        end
        if scheme is "ftp" then
            give back 21
        end
        give back nothing
    end

    to normalize_uri(value)
        if is_record(value) then
            set nup_norm_input to format_uri(value)
        else if is_text(value) then
            set nup_norm_input to value
        else
            refuse("normalize_uri expects a text URI or a parsed URI record")
        end

        set nup_norm_parsed to parse_uri(nup_norm_input)

        set nup_norm_username to nup_norm_parsed.username
        set nup_norm_password to nup_norm_parsed.password
        set nup_norm_userinfo to nup_norm_parsed.userinfo
        if nup_norm_username is not nothing then
            set nup_norm_username to percent_normalize(nup_norm_username, "userinfo")
            if nup_norm_password is not nothing then
                set nup_norm_password to percent_normalize(nup_norm_password, "userinfo")
            end
            if nup_norm_userinfo is not nothing then
                if nup_norm_password is not nothing then
                    set nup_norm_userinfo to nup_norm_username + ":" + nup_norm_password
                else
                    set nup_norm_userinfo to nup_norm_username
                end
            end
        else
            if nup_norm_password is not nothing then
                set nup_norm_password to percent_normalize(nup_norm_password, "userinfo")
            end
            if nup_norm_userinfo is not nothing then
                set nup_norm_userinfo to percent_normalize(nup_norm_userinfo, "userinfo")
            end
        end

        set nup_norm_host to nup_norm_parsed.host
        if nup_norm_host is not nothing then
            set nup_norm_host to normalize_host(nup_norm_host)
        end

        set nup_norm_port to nup_norm_parsed.port
        set nup_norm_default to default_port(nup_norm_parsed.scheme)
        if nup_norm_port is not nothing and nup_norm_default is not nothing and nup_norm_port is nup_norm_default then
            set nup_norm_port to nothing
        end

        set nup_norm_path to nup_norm_parsed.path
        if nup_norm_path is not nothing then
            set nup_norm_path to percent_normalize(nup_norm_path, "path")
            set nup_norm_path_absolute to starts_with(nup_norm_path, "/")
            set nup_norm_path_relative to no
            if nup_norm_parsed.scheme is nothing and nup_norm_parsed.authority is nothing then
                if nup_norm_path_absolute is no then
                    set nup_norm_path_relative to yes
                end
            end
            set nup_norm_path_has_host to nup_norm_parsed.authority is not nothing
            set nup_norm_path to normalize_path(nup_norm_path, nup_norm_path_relative, nup_norm_path_absolute, nup_norm_path_has_host)
        end

        set nup_norm_query to nup_norm_parsed.query
        if nup_norm_query is not nothing then
            set nup_norm_query to percent_normalize(nup_norm_query, "query")
        end

        set nup_norm_fragment to nup_norm_parsed.fragment
        if nup_norm_fragment is not nothing then
            set nup_norm_fragment to percent_normalize(nup_norm_fragment, "fragment")
        end

        set nup_norm_result to {
            scheme: nup_norm_parsed.scheme,
            authority: nothing,
            userinfo: nup_norm_userinfo,
            username: nup_norm_username,
            password: nup_norm_password,
            host: nup_norm_host,
            port: nup_norm_port,
            path: nup_norm_path,
            query: nup_norm_query,
            fragment: nup_norm_fragment
        }
        give back format_uri(nup_norm_result)
    end

    to filter_empty_middle(items)
        set nup_fem_result to []
        set nup_fem_index to 0
        set nup_fem_total to length(items)
        while nup_fem_index is less than nup_fem_total
            set nup_fem_item to items[nup_fem_index]
            if nup_fem_index is 0 or nup_fem_index is nup_fem_total - 1 or nup_fem_item is not "" then
                append("nup_fem_result", nup_fem_item)
            end
            set nup_fem_index to nup_fem_index + 1
        end
        give back nup_fem_result
    end

    to resolve_relative_base_path(base_path, reference_path)
        set nup_rrp_base_parts to split_bounded(base_path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        set nup_rrp_base_total to length(nup_rrp_base_parts)
        set nup_rrp_base_limit to nup_rrp_base_total
        if nup_rrp_base_total is greater than 0 then
            if nup_rrp_base_parts[nup_rrp_base_total - 1] is not "" then
                set nup_rrp_base_limit to nup_rrp_base_total - 1
            end
        end

        if base_path is "" then
            set nup_rrp_base_limit to 0
        end

        set nup_rrp_rooted to no
        if starts_with(reference_path, "/") or starts_with(base_path, "/") then
            set nup_rrp_rooted to yes
        end

        set nup_rrp_segments to []
        if starts_with(reference_path, "/") then
            set nup_rrp_segments to split_bounded(reference_path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
        else
            set nup_rrp_base_index to 0
            while nup_rrp_base_index is less than nup_rrp_base_limit
                append("nup_rrp_segments", nup_rrp_base_parts[nup_rrp_base_index])
                set nup_rrp_base_index to nup_rrp_base_index + 1
            end
            set nup_rrp_reference_parts to split_bounded(reference_path, "/", NUP_MAX_PATH_SEGMENTS, "path has too many segments (maximum " + to_text(NUP_MAX_PATH_SEGMENTS) + ")")
            set nup_rrp_reference_total to length(nup_rrp_reference_parts)
            set nup_rrp_reference_index to 0
            while nup_rrp_reference_index is less than nup_rrp_reference_total
                append("nup_rrp_segments", nup_rrp_reference_parts[nup_rrp_reference_index])
                set nup_rrp_reference_index to nup_rrp_reference_index + 1
            end
            set nup_rrp_segments to filter_empty_middle(nup_rrp_segments)
        end

        set nup_rrp_segments_store to []
        set nup_rrp_parents to []
        set nup_rrp_top to -1
        for each nup_rrp_segment in nup_rrp_segments
            if nup_rrp_segment is ".." then
                if nup_rrp_top is greater than or equal to 0 then
                    if not (nup_rrp_rooted is yes and nup_rrp_top is 0) then
                        set nup_rrp_top to nup_rrp_parents[nup_rrp_top]
                    end
                end
            else if nup_rrp_segment is not "." then
                append("nup_rrp_segments_store", nup_rrp_segment)
                append("nup_rrp_parents", nup_rrp_top)
                set nup_rrp_top to length(nup_rrp_segments_store) - 1
            end
        end

        set nup_rrp_output to reconstruct_segments(nup_rrp_segments_store, nup_rrp_parents, nup_rrp_top)
        set nup_rrp_segment_total to length(nup_rrp_segments)
        if nup_rrp_segment_total is greater than 0 then
            set nup_rrp_last to nup_rrp_segments[nup_rrp_segment_total - 1]
            if nup_rrp_last is "." or nup_rrp_last is ".." then
                append("nup_rrp_output", "")
            end
        end

        set nup_rrp_joined to join(nup_rrp_output, "/")
        if nup_rrp_joined is "" then
            give back "/"
        end
        if nup_rrp_rooted is yes and not starts_with(nup_rrp_joined, "/") then
            give back "/" + nup_rrp_joined
        end
        give back nup_rrp_joined
    end

    to merge_path(base, reference_path)
        if base.authority is not nothing and base.path is "" then
            give back "/" + reference_path
        end
        set nup_merge_slash to text.last_index_of(base.path, "/")
        if nup_merge_slash is nothing then
            give back reference_path
        end
        give back text.slice(base.path, 0, nup_merge_slash + 1) + reference_path
    end

    to join_uri(base_text, reference_text)
        if not is_text(base_text) then
            refuse("join_uri expects a text base URI")
        end
        if not is_text(reference_text) then
            refuse("join_uri expects a text reference URI")
        end

        set nup_join_base to parse_uri(base_text)
        set nup_join_ref to parse_uri(reference_text)

        if nup_join_ref.scheme is not nothing then
            set nup_join_absolute to {
                scheme: nup_join_ref.scheme,
                authority: nup_join_ref.authority,
                userinfo: nup_join_ref.userinfo,
                username: nup_join_ref.username,
                password: nup_join_ref.password,
                host: nup_join_ref.host,
                port: nup_join_ref.port,
                path: remove_dot_segments(nup_join_ref.path),
                query: nup_join_ref.query,
                fragment: nup_join_ref.fragment
            }
            give back format_uri(nup_join_absolute)
        end

        set nup_join_target to {
            scheme: nup_join_base.scheme,
            authority: nup_join_base.authority,
            userinfo: nup_join_base.userinfo,
            username: nup_join_base.username,
            password: nup_join_base.password,
            host: nup_join_base.host,
            port: nup_join_base.port,
            path: nup_join_base.path,
            query: nup_join_base.query,
            fragment: nup_join_ref.fragment
        }

        if nup_join_ref.authority is not nothing then
            set nup_join_target.authority to nup_join_ref.authority
            set nup_join_target.userinfo to nup_join_ref.userinfo
            set nup_join_target.username to nup_join_ref.username
            set nup_join_target.password to nup_join_ref.password
            set nup_join_target.host to nup_join_ref.host
            set nup_join_target.port to nup_join_ref.port
            set nup_join_target.path to remove_dot_segments(nup_join_ref.path)
            set nup_join_target.query to nup_join_ref.query
        else
            if nup_join_ref.path is "" then
                if nup_join_ref.query is not nothing then
                    set nup_join_target.query to nup_join_ref.query
                end
            else
                if nup_join_base.scheme is nothing and nup_join_base.authority is nothing then
                    set nup_join_target.path to resolve_relative_base_path(nup_join_base.path, nup_join_ref.path)
                else if starts_with(nup_join_ref.path, "/") then
                    set nup_join_target.path to remove_dot_segments(nup_join_ref.path)
                else
                    set nup_join_target.path to remove_dot_segments(merge_path(nup_join_base, nup_join_ref.path))
                end
                set nup_join_target.query to nup_join_ref.query
            end
        end

        give back format_uri(nup_join_target)
    end

    export parse_uri, normalize_uri, join_uri, query_pairs, query_pairs_strict, query_pairs_safe, query_record, validate_decoded_query_component, validate_decoded_boundary_component, format_uri
end
