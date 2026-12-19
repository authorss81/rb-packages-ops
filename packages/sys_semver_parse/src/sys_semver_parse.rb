// sys_semver_parse - pure Redblue Semantic Versioning 2.0.0 parsing.
//
// Versions are parsed into records with major, minor, patch, prerelease and
// build fields. semver_compare implements the precedence rules from the
// Semantic Versioning 2.0.0 specification, semver_satisfies evaluates npm
// style ranges (exact, comparison, caret, tilde, wildcard, hyphen and OR
// groups), and semver_bump increments a requested release component.
//
// The behaviour is modelled on the battle-tested node-semver package (ISC),
// the Rust semver crate (MIT OR Apache-2.0) and Python's packaging library
// (Apache-2.0 OR BSD-2-Clause). This is an original pure Redblue
// implementation with no FFI, native shims or external processes.
module sys_semver_parse
    constant SSP_SAFE_MAX to 9007199254740991
    constant SSP_SAFE_MAX_TEXT to "9007199254740991"
    constant SSP_WHITESPACE to " \t\n\r"
    constant SSP_MAX_VERSION_LENGTH to 4096
    constant SSP_MAX_RANGE_LENGTH to 16384
    constant SSP_MAX_COMPARATORS to 1024
    constant SSP_MAX_IDENTIFIERS to 1024
    constant SSP_MAX_OR_BRANCHES to 1024
    to _ssp_fail_closed()
        // Structurally non-returning: division by zero always raises a
        // runtime failure in Redblue, independent of assertion support or
        // input data. There is no normal-return path out of this function.
        // The divisor is held in a runtime variable so no front-end
        // constant-folding step can change the fault semantics.
        set ssp_fail_closed_divisor to 0
        set ssp_fail_closed_result to 1 / ssp_fail_closed_divisor
        give back ssp_fail_closed_result
    end
    to _ssp_error_token(value)
        if not is_text(value) then
            give back "<non-text>"
        end
        // Sanitize character by character instead of slicing raw bytes so a
        // multibyte character near the truncation boundary can never produce
        // an incomplete UTF-8 sequence. Only the conservative version-token
        // whitelist [A-Za-z0-9._+-] is copied; every other character
        // (controls, format percent/braces/backtick, quotes, shell and range
        // metacharacters, whitespace, and all non-ASCII text) becomes a single
        // '?'. The result is built as text directly and never passed back
        // through bytes.text.
        set ssp_et_total to length(value)
        set ssp_et_limit to ssp_et_total
        if ssp_et_limit > 80 then
            set ssp_et_limit to 80
        end
        set ssp_et_out to []
        set ssp_et_index to 0
        while ssp_et_index < ssp_et_limit
            set ssp_et_safe to no
            try
                set ssp_et_character to text.slice(value, ssp_et_index, 1)
                set ssp_et_bytes to bytes.from_text(ssp_et_character)
                if length(ssp_et_bytes) is 1 then
                    set ssp_et_byte to ssp_et_bytes[0]
                    if ssp_et_byte >= 48 and ssp_et_byte <= 57 then
                        set ssp_et_safe to yes
                    end
                    if ssp_et_byte >= 65 and ssp_et_byte <= 90 then
                        set ssp_et_safe to yes
                    end
                    if ssp_et_byte >= 97 and ssp_et_byte <= 122 then
                        set ssp_et_safe to yes
                    end
                    if ssp_et_byte is 46 or ssp_et_byte is 95 or ssp_et_byte is 43 or ssp_et_byte is 45 then
                        set ssp_et_safe to yes
                    end
                end
            catch error of Runtime failure
                set ssp_et_safe to no
            end
            if ssp_et_safe then
                set ssp_et_out to push(ssp_et_out, ssp_et_character)
            else
                set ssp_et_out to push(ssp_et_out, "?")
            end
            set ssp_et_index to ssp_et_index + 1
        end
        if ssp_et_total > ssp_et_limit then
            set ssp_et_out to push(ssp_et_out, "...")
        end
        give back text.join(ssp_et_out, "")
    end
    to _ssp_precheck_bytes(value, label, allow_ascii_whitespace)
        // One up-front byte pass over the whole value. Versions and ranges are
        // ASCII-only by contract; this rejects malformed UTF-8, signed/out of
        // range bytes, non-ASCII whitespace, and control bytes before
        // normalization or token parsing can treat them as separators or
        // smuggle them into an error token. Only the four ASCII whitespace
        // bytes are permitted when allow_ascii_whitespace is yes.
        set ssp_precheck_bytes to nothing
        try
            set ssp_precheck_bytes to bytes.from_text(value)
        catch error of Runtime failure
            assert(no, "sys_semver_parse: " + label + " contains malformed UTF-8 text")
            _ssp_fail_closed()
        end
        set ssp_precheck_total to length(ssp_precheck_bytes)
        set ssp_precheck_index to 0
        while ssp_precheck_index < ssp_precheck_total
            set ssp_precheck_byte to ssp_precheck_bytes[ssp_precheck_index]
            if ssp_precheck_byte < 0 or ssp_precheck_byte > 126 then
                assert(no, "sys_semver_parse: " + label + " contains invalid byte at position " + to_text(ssp_precheck_index))
                _ssp_fail_closed()
            end
            if ssp_precheck_byte < 32 then
                set ssp_precheck_whitespace to no
                if allow_ascii_whitespace then
                    if ssp_precheck_byte is 9 or ssp_precheck_byte is 10 or ssp_precheck_byte is 13 then
                        set ssp_precheck_whitespace to yes
                    end
                end
                if not ssp_precheck_whitespace then
                    assert(no, "sys_semver_parse: " + label + " contains invalid control byte at position " + to_text(ssp_precheck_index))
                    _ssp_fail_closed()
                end
            end
            set ssp_precheck_index to ssp_precheck_index + 1
        end
    end
    to _ssp_precheck_range_bytes(value)
        _ssp_precheck_bytes(value, "range", yes)
    end
    to _ssp_precheck_range_non_ascii(value)
        // Early high-byte scan used before formatting operator diagnostics.
        // ASCII control bytes are intentionally left for the full precheck so
        // the strict '==' diagnostic can still sanitize them in its token.
        set ssp_pna_data to nothing
        try
            set ssp_pna_data to bytes.from_text(value)
        catch error of Runtime failure
            assert(no, "sys_semver_parse: range contains malformed UTF-8 text")
            _ssp_fail_closed()
        end
        set ssp_pna_total to length(ssp_pna_data)
        set ssp_pna_index to 0
        while ssp_pna_index < ssp_pna_total
            set ssp_pna_byte to ssp_pna_data[ssp_pna_index]
            if ssp_pna_byte < 0 or ssp_pna_byte > 126 then
                assert(no, "sys_semver_parse: " + "range contains invalid byte at position " + to_text(ssp_pna_index))
                _ssp_fail_closed()
            end
            set ssp_pna_index to ssp_pna_index + 1
        end
    end
    to _ssp_precheck_version_bytes(value)
        _ssp_precheck_bytes(value, "version", yes)
    end
    to _ssp_precheck_bump_part_bytes(value)
        // Bump parts retain legacy sanitisation of control/non-ASCII bytes in
        // the unknown-part diagnostic, but malformed UTF-8 must fail closed
        // with a namespaced error before trim/lowercase slicing.
        try
            set ssp_pbp_data to bytes.from_text(value)
        catch error of Runtime failure
            assert(no, "sys_semver_parse: " + "bump part contains malformed UTF-8 text")
            _ssp_fail_closed()
        end
    end
    to _ssp_is_whitespace(character)
        if character is "" then
            give back no
        end
        if text.index_of(SSP_WHITESPACE, character) is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_normalize_whitespace(value)
        set ssp_nw_result to []
        set ssp_nw_pending_space to no
        set ssp_nw_total to length(value)
        set ssp_nw_index to 0
        while ssp_nw_index < ssp_nw_total
            set ssp_nw_character to text.slice(value, ssp_nw_index, 1)
            if _ssp_is_whitespace(ssp_nw_character) then
                if length(ssp_nw_result) > 0 then
                    set ssp_nw_pending_space to yes
                end
            else
                set ssp_nw_cp to _ssp_character_rank(ssp_nw_character)
                if ssp_nw_cp < 0 then
                    if text.index_of("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-.*+<>=^|~ ", ssp_nw_character) is nothing then
                        // Only reject byte-level invalid UTF-8 and non-ASCII
                        // whitespace here; other odd characters are preserved
                        // so the comparator parser can reject them with a
                        // sanitized, contextual error message.
                        set ssp_nw_bytes to nothing
                        try
                            set ssp_nw_bytes to bytes.from_text(ssp_nw_character)
                        catch error of Runtime failure
                            assert(no, "sys_semver_parse: range contains malformed UTF-8 text")
                            _ssp_fail_closed()
                        end
                        if length(ssp_nw_bytes) is not 1 then
                            assert(no, "sys_semver_parse: " + "range contains invalid character '" + _ssp_error_token(ssp_nw_character) + "'")
                            _ssp_fail_closed()
                        end
                        set ssp_nw_byte to ssp_nw_bytes[0]
                        if ssp_nw_byte < 32 or ssp_nw_byte >= 127 then
                            assert(no, "sys_semver_parse: " + "range contains invalid byte '" + _ssp_error_token(ssp_nw_character) + "'")
                            _ssp_fail_closed()
                        end
                    end
                end
                if ssp_nw_pending_space then
                    set ssp_nw_result to push(ssp_nw_result, " ")
                    set ssp_nw_pending_space to no
                end
                set ssp_nw_result to push(ssp_nw_result, ssp_nw_character)
            end
            set ssp_nw_index to ssp_nw_index + 1
        end
        give back text.join(ssp_nw_result, "")
    end
    to _ssp_trim_ascii(value)
        set ssp_ta_start to 0
        set ssp_ta_end to length(value)
        while ssp_ta_start < ssp_ta_end
            if not _ssp_is_whitespace(text.slice(value, ssp_ta_start, 1)) then
                break
            end
            set ssp_ta_start to ssp_ta_start + 1
        end
        while ssp_ta_end > ssp_ta_start
            if not _ssp_is_whitespace(text.slice(value, ssp_ta_end - 1, 1)) then
                break
            end
            set ssp_ta_end to ssp_ta_end - 1
        end
        give back text.slice(value, ssp_ta_start, ssp_ta_end - ssp_ta_start)
    end
    to _ssp_skip_whitespace(value, start)
        set ssp_sw_total to length(value)
        set ssp_sw_index to start
        while ssp_sw_index < ssp_sw_total
            if not _ssp_is_whitespace(text.slice(value, ssp_sw_index, 1)) then
                break
            end
            set ssp_sw_index to ssp_sw_index + 1
        end
        give back ssp_sw_index
    end
    to _ssp_strip_version_prefix(value, allow_combined, allow_spacing, allow_uppercase)
        // Shared prefix grammar for semver_parse and range parsing: at most one
        // optional 'v'/'V' and at most one optional '=' in either order.
        // Doubled '=' or repeated 'v' prefixes are malformed rather than
        // silently collapsed. Range operands never allow whitespace inside the
        // prefix, and comparison operators reject combined v/= prefixes so
        // malformed spellings such as ">=v=1.2.3" fail closed.
        set ssp_sp_index to 0
        if allow_spacing then
            set ssp_sp_index to _ssp_skip_whitespace(value, 0)
        end
        set ssp_sp_saw_v to no
        set ssp_sp_saw_equals to no
        set ssp_sp_total to length(value)
        while ssp_sp_index < ssp_sp_total
            set ssp_sp_character to text.slice(value, ssp_sp_index, 1)
            if ssp_sp_character is "v" or (allow_uppercase and ssp_sp_character is "V") then
                if ssp_sp_saw_v then
                    assert(no, "sys_semver_parse: " + "version must not repeat the 'v' prefix")
                    _ssp_fail_closed()
                end
                if ssp_sp_saw_equals and not allow_combined then
                    assert(no, "sys_semver_parse: " + "version must not combine the 'v' and '=' prefixes")
                    _ssp_fail_closed()
                end
                set ssp_sp_saw_v to yes
                set ssp_sp_index to ssp_sp_index + 1
                if allow_spacing then
                    set ssp_sp_index to _ssp_skip_whitespace(value, ssp_sp_index)
                end
            else if ssp_sp_character is "=" then
                if ssp_sp_saw_equals then
                    assert(no, "sys_semver_parse: " + "version must not repeat the '=' prefix")
                    _ssp_fail_closed()
                end
                if ssp_sp_saw_v and not allow_combined then
                    assert(no, "sys_semver_parse: " + "version must not combine the 'v' and '=' prefixes")
                    _ssp_fail_closed()
                end
                set ssp_sp_saw_equals to yes
                set ssp_sp_index to ssp_sp_index + 1
                if allow_spacing then
                    set ssp_sp_index to _ssp_skip_whitespace(value, ssp_sp_index)
                end
            else
                break
            end
        end
        if ssp_sp_saw_v and ssp_sp_saw_equals and not allow_combined then
            assert(no, "sys_semver_parse: " + "version must not combine the 'v' and '=' prefixes")
            _ssp_fail_closed()
        end
        give back text.slice(value, ssp_sp_index, length(value) - ssp_sp_index)
    end
    to _ssp_is_operator_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("<>~^=", character) is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_is_digit(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789", character) is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_is_identifier_character(character)
        if character is "" then
            give back no
        end
        if text.index_of("0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ-", character) is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_is_all_digits(value)
        if not is_text(value) then
            give back no
        end
        if length(value) is 0 then
            give back no
        end
        set ssp_digits_total to length(value)
        set ssp_digits_index to 0
        while ssp_digits_index < ssp_digits_total
            if not _ssp_is_digit(text.slice(value, ssp_digits_index, 1)) then
                give back no
            end
            set ssp_digits_index to ssp_digits_index + 1
        end
        give back yes
    end
    to _ssp_require_safe_digits(value, label)
        if length(value) > length(SSP_SAFE_MAX_TEXT) then
            assert(no, "sys_semver_parse: " + label + " must be within the safe integer range")
            _ssp_fail_closed()
        end
        if length(value) is length(SSP_SAFE_MAX_TEXT) then
            set ssp_rsd_total to length(value)
            set ssp_rsd_index to 0
            while ssp_rsd_index < ssp_rsd_total
                set ssp_rsd_digit to text.index_of("0123456789", text.slice(value, ssp_rsd_index, 1))
                set ssp_rsd_limit to text.index_of("0123456789", text.slice(SSP_SAFE_MAX_TEXT, ssp_rsd_index, 1))
                if ssp_rsd_digit < ssp_rsd_limit then
                    give back value
                end
                if ssp_rsd_digit > ssp_rsd_limit then
                    assert(no, "sys_semver_parse: " + label + " must be within the safe integer range")
                    _ssp_fail_closed()
                end
                set ssp_rsd_index to ssp_rsd_index + 1
            end
        end
        give back value
    end
    to _ssp_is_safe_digits(value)
        if not _ssp_is_all_digits(value) then
            give back no
        end
        if length(value) > length(SSP_SAFE_MAX_TEXT) then
            give back no
        end
        if length(value) < length(SSP_SAFE_MAX_TEXT) then
            give back yes
        end
        set ssp_isd_index to 0
        while ssp_isd_index < length(SSP_SAFE_MAX_TEXT)
            set ssp_isd_digit to text.index_of("0123456789", text.slice(value, ssp_isd_index, 1))
            set ssp_isd_limit to text.index_of("0123456789", text.slice(SSP_SAFE_MAX_TEXT, ssp_isd_index, 1))
            if ssp_isd_digit < ssp_isd_limit then
                give back yes
            end
            if ssp_isd_digit > ssp_isd_limit then
                give back no
            end
            set ssp_isd_index to ssp_isd_index + 1
        end
        give back yes
    end
    to _ssp_require_text(value, label)
        if not is_text(value) then
            assert(no, "sys_semver_parse: " + label + " must be text")
            _ssp_fail_closed()
        end
        give back value
    end
    to _ssp_require_whole(value, label)
        if not is_number(value) then
            assert(no, "sys_semver_parse: " + label + " must be a number")
            _ssp_fail_closed()
        end
        if value is not value then
            assert(no, "sys_semver_parse: " + label + " must be a finite number")
            _ssp_fail_closed()
        end
        if value - value is not 0 then
            assert(no, "sys_semver_parse: " + label + " must be a finite number")
            _ssp_fail_closed()
        end
        if value is not math.floor(value) then
            assert(no, "sys_semver_parse: " + label + " must be an integer")
            _ssp_fail_closed()
        end
        if value < 0 then
            assert(no, "sys_semver_parse: " + label + " must not be negative")
            _ssp_fail_closed()
        end
        if value > SSP_SAFE_MAX then
            assert(no, "sys_semver_parse: " + label + " must be within the safe integer range")
            _ssp_fail_closed()
        end
        // Reject float-typed whole numbers (e.g. 1.0, -0.0) whose text form
        // can round-trip into an invalid canonical version string.
        set ssp_rw_text to to_text(value)
        if text.index_of(ssp_rw_text, ".") is not nothing then
            assert(no, "sys_semver_parse: " + label + " must be an integer, not a float")
            _ssp_fail_closed()
        end
        if text.index_of(ssp_rw_text, "e") is not nothing then
            assert(no, "sys_semver_parse: " + label + " must be an integer, not a float")
            _ssp_fail_closed()
        end
        if text.index_of(ssp_rw_text, "E") is not nothing then
            assert(no, "sys_semver_parse: " + label + " must be an integer, not a float")
            _ssp_fail_closed()
        end
        if text.index_of(ssp_rw_text, "-") is not nothing then
            assert(no, "sys_semver_parse: " + label + " must be an integer, not a float")
            _ssp_fail_closed()
        end
        give back math.floor(value)
    end
    to _ssp_parse_numeric_component(value, label)
        if not _ssp_is_all_digits(value) then
            assert(no, "sys_semver_parse: " + label + " must be a non-negative integer")
            _ssp_fail_closed()
        end
        if length(value) > 1 then
            if text.slice(value, 0, 1) is "0" then
                assert(no, "sys_semver_parse: " + label + " must not have leading zeros")
                _ssp_fail_closed()
            end
        end
        _ssp_require_safe_digits(value, label)
        give back to_number(value)
    end
    to _ssp_validate_identifier(value, label)
        set ssp_identifier_total to length(value)
        set ssp_identifier_index to 0
        while ssp_identifier_index < ssp_identifier_total
            if not _ssp_is_identifier_character(text.slice(value, ssp_identifier_index, 1)) then
                assert(no, "sys_semver_parse: " + label + " must contain only ASCII letters, digits, or hyphens")
                _ssp_fail_closed()
            end
            set ssp_identifier_index to ssp_identifier_index + 1
        end
        give back value
    end
    to _ssp_parse_prerelease(value)
        if length(value) > SSP_MAX_VERSION_LENGTH then
            assert(no, "sys_semver_parse: " + "prerelease must not exceed 4096 characters")
            _ssp_fail_closed()
        end
        _ssp_precheck_bytes(value, "prerelease", no)
        set ssp_prerelease_parts to text.split(value, ".")
        if length(ssp_prerelease_parts) > SSP_MAX_IDENTIFIERS then
            assert(no, "sys_semver_parse: " + "prerelease must not have more than 1024 identifiers")
            _ssp_fail_closed()
        end
        set ssp_prerelease_texts to []
        set ssp_prerelease_values to []
        for each ssp_prerelease_part in ssp_prerelease_parts
            if ssp_prerelease_part is "" then
                assert(no, "sys_semver_parse: " + "prerelease identifiers must not be empty")
                _ssp_fail_closed()
            end
            _ssp_validate_identifier(ssp_prerelease_part, "prerelease identifier")
            if _ssp_is_all_digits(ssp_prerelease_part) then
                if length(ssp_prerelease_part) > 1 then
                    if text.slice(ssp_prerelease_part, 0, 1) is "0" then
                        assert(no, "sys_semver_parse: " + "numeric prerelease identifiers must not have leading zeros")
                        _ssp_fail_closed()
                    end
                end
                set ssp_prerelease_texts to push(ssp_prerelease_texts, ssp_prerelease_part)
                if _ssp_is_safe_digits(ssp_prerelease_part) then
                    set ssp_prerelease_values to push(ssp_prerelease_values, to_number(ssp_prerelease_part))
                else
                    // Preserve canonical digit text for identifiers beyond the
                    // IEEE-754 safe integer range; comparison uses exact length
                    // plus lexicographic digit ordering.
                    set ssp_prerelease_values to push(ssp_prerelease_values, ssp_prerelease_part)
                end
            else
                set ssp_prerelease_texts to push(ssp_prerelease_texts, ssp_prerelease_part)
                set ssp_prerelease_values to push(ssp_prerelease_values, ssp_prerelease_part)
            end
        end
        give back {texts: ssp_prerelease_texts, values: ssp_prerelease_values}
    end
    to _ssp_parse_build(value)
        if length(value) > SSP_MAX_VERSION_LENGTH then
            assert(no, "sys_semver_parse: " + "build metadata must not exceed 4096 characters")
            _ssp_fail_closed()
        end
        _ssp_precheck_bytes(value, "build metadata", no)
        set ssp_build_parts to text.split(value, ".")
        if length(ssp_build_parts) > SSP_MAX_IDENTIFIERS then
            assert(no, "sys_semver_parse: " + "build metadata must not have more than 1024 identifiers")
            _ssp_fail_closed()
        end
        set ssp_build_texts to []
        for each ssp_build_part in ssp_build_parts
            if ssp_build_part is "" then
                assert(no, "sys_semver_parse: " + "build identifiers must not be empty")
                _ssp_fail_closed()
            end
            _ssp_validate_identifier(ssp_build_part, "build identifier")
            set ssp_build_texts to push(ssp_build_texts, ssp_build_part)
        end
        give back ssp_build_texts
    end
    to _ssp_split_version_text(work)
        set ssp_split_core_and_pre to work
        set ssp_split_build_text to ""
        set ssp_split_plus to text.index_of(work, "+")
        if ssp_split_plus is not nothing then
            set ssp_split_build_text to text.slice(work, ssp_split_plus + 1, length(work) - ssp_split_plus - 1)
            set ssp_split_core_and_pre to text.slice(work, 0, ssp_split_plus)
            if ssp_split_build_text is "" then
                assert(no, "sys_semver_parse: " + "build metadata must not be empty")
                _ssp_fail_closed()
            end
        end
        set ssp_split_core_text to ssp_split_core_and_pre
        set ssp_split_prerelease_text to ""
        set ssp_split_dash to text.index_of(ssp_split_core_and_pre, "-")
        if ssp_split_dash is not nothing then
            set ssp_split_core_text to text.slice(ssp_split_core_and_pre, 0, ssp_split_dash)
            set ssp_split_prerelease_text to text.slice(ssp_split_core_and_pre, ssp_split_dash + 1, length(ssp_split_core_and_pre) - ssp_split_dash - 1)
            if ssp_split_prerelease_text is "" then
                assert(no, "sys_semver_parse: " + "prerelease identifiers must not be empty")
                _ssp_fail_closed()
            end
        end
        give back {core_text: ssp_split_core_text, prerelease_text: ssp_split_prerelease_text, build_text: ssp_split_build_text}
    end
    to _ssp_parse_text_mode(version, strict)
        set ssp_parse_source to _ssp_require_text(version, "version")
        if length(ssp_parse_source) > SSP_MAX_VERSION_LENGTH then
            assert(no, "sys_semver_parse: " + "version must not exceed 4096 characters")
            _ssp_fail_closed()
        end
        _ssp_precheck_version_bytes(ssp_parse_source)
        set ssp_parse_work to ssp_parse_source
        if strict then
            if length(ssp_parse_source) is 0 then
                assert(no, "sys_semver_parse: " + "version must not be empty")
                _ssp_fail_closed()
            end
            if _ssp_is_whitespace(text.slice(ssp_parse_source, 0, 1)) or _ssp_is_whitespace(text.slice(ssp_parse_source, length(ssp_parse_source) - 1, 1)) then
                assert(no, "sys_semver_parse: " + "strict version must not contain surrounding whitespace")
                _ssp_fail_closed()
            end
            set ssp_parse_first to text.slice(ssp_parse_source, 0, 1)
            if ssp_parse_first is "v" or ssp_parse_first is "V" or ssp_parse_first is "=" then
                assert(no, "sys_semver_parse: " + "strict version must not contain a prefix")
                _ssp_fail_closed()
            end
        else
            set ssp_parse_work to _ssp_strip_version_prefix(_ssp_trim_ascii(ssp_parse_source), yes, yes, yes)
        end
        if length(ssp_parse_work) is 0 then
            assert(no, "sys_semver_parse: " + "version must not be empty")
            _ssp_fail_closed()
        end
        set ssp_parse_split to _ssp_split_version_text(ssp_parse_work)
        set ssp_parse_core_parts to text.split(ssp_parse_split.core_text, ".")
        if length(ssp_parse_core_parts) is not 3 then
            assert(no, "sys_semver_parse: " + "version must have major, minor, and patch components")
            _ssp_fail_closed()
        end
        set ssp_parse_major to _ssp_parse_numeric_component(ssp_parse_core_parts[0], "major version")
        set ssp_parse_minor to _ssp_parse_numeric_component(ssp_parse_core_parts[1], "minor version")
        set ssp_parse_patch to _ssp_parse_numeric_component(ssp_parse_core_parts[2], "patch version")
        set ssp_parse_prerelease_texts to []
        set ssp_parse_prerelease_values to []
        if ssp_parse_split.prerelease_text is not "" then
            set ssp_parse_prerelease_info to _ssp_parse_prerelease(ssp_parse_split.prerelease_text)
            set ssp_parse_prerelease_texts to ssp_parse_prerelease_info.texts
            set ssp_parse_prerelease_values to ssp_parse_prerelease_info.values
        end
        set ssp_parse_build_texts to []
        if ssp_parse_split.build_text is not "" then
            set ssp_parse_build_texts to _ssp_parse_build(ssp_parse_split.build_text)
        end
        set ssp_parse_canonical to to_text(ssp_parse_major) + "." + to_text(ssp_parse_minor) + "." + to_text(ssp_parse_patch)
        if ssp_parse_split.prerelease_text is not "" then
            set ssp_parse_canonical to ssp_parse_canonical + "-" + ssp_parse_split.prerelease_text
        end
        if ssp_parse_split.build_text is not "" then
            set ssp_parse_canonical to ssp_parse_canonical + "+" + ssp_parse_split.build_text
        end
        give back {major: ssp_parse_major, minor: ssp_parse_minor, patch: ssp_parse_patch, prerelease: ssp_parse_prerelease_texts, prerelease_ids: ssp_parse_prerelease_values, prerelease_text: ssp_parse_split.prerelease_text, build: ssp_parse_build_texts, build_text: ssp_parse_split.build_text, original: ssp_parse_canonical, source: ssp_parse_source, text: ssp_parse_canonical, version: ssp_parse_canonical}
    end
    to _ssp_parse_text(version)
        give back _ssp_parse_text_mode(version, no)
    end
    to _ssp_parse_text_strict(version)
        give back _ssp_parse_text_mode(version, yes)
    end
    to _ssp_partial_component(parts, position, label)
        if position >= length(parts) then
            give back nothing
        end
        set ssp_partial_part to parts[position]
        if ssp_partial_part is "" then
            assert(no, "sys_semver_parse: " + label + " must not be empty")
            _ssp_fail_closed()
        end
        if ssp_partial_part is "x" or ssp_partial_part is "X" or ssp_partial_part is "*" then
            give back nothing
        end
        give back _ssp_parse_numeric_component(ssp_partial_part, label)
    end
    to _ssp_any_partial()
        give back {major: nothing, minor: nothing, patch: nothing, prerelease: [], prerelease_ids: [], prerelease_text: "", build: [], build_text: ""}
    end
    to _ssp_parse_partial(value, label, allow_combined_prefix)
        set ssp_partial_source to _ssp_require_text(value, label)
        if length(ssp_partial_source) > SSP_MAX_VERSION_LENGTH then
            assert(no, "sys_semver_parse: " + label + " must not exceed 4096 characters")
            _ssp_fail_closed()
        end
        set ssp_partial_work to _ssp_trim_ascii(ssp_partial_source)
        if starts_with(ssp_partial_work, "==") then
            assert(no, "sys_semver_parse: " + label + " must not use the '==' operator")
            _ssp_fail_closed()
        end
        set ssp_partial_had_source to length(ssp_partial_work) > 0
        if not allow_combined_prefix and starts_with(ssp_partial_work, "=") then
            assert(no, "sys_semver_parse: " + label + " must not use an '=' prefix")
            _ssp_fail_closed()
        end
        set ssp_partial_work to _ssp_strip_version_prefix(ssp_partial_work, allow_combined_prefix, no, no)
        if length(ssp_partial_work) is 0 then
            if ssp_partial_had_source then
                assert(no, "sys_semver_parse: " + label + " must include a version")
                _ssp_fail_closed()
            end
            give back _ssp_any_partial()
        end
        set ssp_partial_split to _ssp_split_version_text(ssp_partial_work)
        set ssp_partial_core_parts to text.split(ssp_partial_split.core_text, ".")
        if length(ssp_partial_core_parts) > 3 then
            assert(no, "sys_semver_parse: " + label + " has too many core components")
            _ssp_fail_closed()
        end
        set ssp_partial_major to _ssp_partial_component(ssp_partial_core_parts, 0, label + " major")
        set ssp_partial_minor to _ssp_partial_component(ssp_partial_core_parts, 1, label + " minor")
        set ssp_partial_patch to _ssp_partial_component(ssp_partial_core_parts, 2, label + " patch")
        if ssp_partial_major is nothing then
            if ssp_partial_minor is not nothing or ssp_partial_patch is not nothing then
                assert(no, "sys_semver_parse: " + label + " wildcard must not be followed by concrete components")
                _ssp_fail_closed()
            end
        else if ssp_partial_minor is nothing then
            if ssp_partial_patch is not nothing then
                assert(no, "sys_semver_parse: " + label + " wildcard must not be followed by concrete components")
                _ssp_fail_closed()
            end
        end
        set ssp_partial_prerelease_texts to []
        set ssp_partial_prerelease_values to []
        if ssp_partial_split.prerelease_text is not "" then
            if ssp_partial_major is nothing or ssp_partial_minor is nothing or ssp_partial_patch is nothing then
                assert(no, "sys_semver_parse: " + label + " prerelease requires major, minor, and patch")
                _ssp_fail_closed()
            end
            set ssp_partial_prerelease_info to _ssp_parse_prerelease(ssp_partial_split.prerelease_text)
            set ssp_partial_prerelease_texts to ssp_partial_prerelease_info.texts
            set ssp_partial_prerelease_values to ssp_partial_prerelease_info.values
        end
        set ssp_partial_build_texts to []
        if ssp_partial_split.build_text is not "" then
            set ssp_partial_build_texts to _ssp_parse_build(ssp_partial_split.build_text)
        end
        give back {major: ssp_partial_major, minor: ssp_partial_minor, patch: ssp_partial_patch, prerelease: ssp_partial_prerelease_texts, prerelease_ids: ssp_partial_prerelease_values, prerelease_text: ssp_partial_split.prerelease_text, build: ssp_partial_build_texts, build_text: ssp_partial_split.build_text}
    end
    to _ssp_partial_is_any(partial)
        if partial.major is nothing then
            give back yes
        end
        give back no
    end
    to _ssp_partial_is_full(partial)
        if partial.major is nothing or partial.minor is nothing or partial.patch is nothing then
            give back no
        end
        give back yes
    end
    to _ssp_version_text(major, minor, patch, prerelease_text)
        set ssp_version_text_value to to_text(major) + "." + to_text(minor) + "." + to_text(patch)
        if prerelease_text is not nothing and prerelease_text is not "" then
            set ssp_version_text_value to ssp_version_text_value + "-" + to_text(prerelease_text)
        end
        give back ssp_version_text_value
    end
    to _ssp_full_version(major, minor, patch, prerelease_text)
        // Comparators are synthesized only from already validated partial
        // components, so build the parsed record directly instead of running
        // the full text parser once per generated comparator. This keeps
        // large-range expansion linear rather than revalidating every bound.
        set ssp_full_pre_text to ""
        if prerelease_text is not nothing and prerelease_text is not "" then
            set ssp_full_pre_text to prerelease_text
        end
        set ssp_full_pre_texts to []
        set ssp_full_pre_ids to []
        if ssp_full_pre_text is not "" then
            set ssp_full_pre_info to _ssp_parse_prerelease(ssp_full_pre_text)
            set ssp_full_pre_texts to ssp_full_pre_info.texts
            set ssp_full_pre_ids to ssp_full_pre_info.values
        end
        set ssp_full_canonical to to_text(major) + "." + to_text(minor) + "." + to_text(patch)
        if ssp_full_pre_text is not "" then
            set ssp_full_canonical to ssp_full_canonical + "-" + ssp_full_pre_text
        end
        give back {major: major, minor: minor, patch: patch, prerelease: ssp_full_pre_texts, prerelease_ids: ssp_full_pre_ids, prerelease_text: ssp_full_pre_text, build: [], build_text: "", original: ssp_full_canonical, source: ssp_full_canonical, text: ssp_full_canonical, version: ssp_full_canonical}
    end
    to _ssp_comparator(op, major, minor, patch, prerelease_text)
        give back {op: op, version: _ssp_full_version(major, minor, patch, prerelease_text)}
    end
    to _ssp_lower_bound(op, partial, prerelease_override)
        if partial.major is nothing then
            give back nothing
        end
        set ssp_lower_minor to partial.minor
        if ssp_lower_minor is nothing then
            set ssp_lower_minor to 0
        end
        set ssp_lower_patch to partial.patch
        if ssp_lower_patch is nothing then
            set ssp_lower_patch to 0
        end
        set ssp_lower_prerelease to prerelease_override
        if ssp_lower_prerelease is nothing or ssp_lower_prerelease is "" then
            if _ssp_partial_is_full(partial) then
                set ssp_lower_prerelease to partial.prerelease_text
            end
        end
        give back _ssp_comparator(op, partial.major, ssp_lower_minor, ssp_lower_patch, ssp_lower_prerelease)
    end
    to _ssp_impossible_comparator()
        give back {op: "impossible", version: _ssp_full_version(0, 0, 0, "")}
    end
    to _ssp_append_comparator(result, comparator)
        if comparator is nothing then
            give back result
        end
        give back push(result, comparator)
    end
    to _ssp_is_gte_zero(comparator)
        if comparator is nothing then
            give back no
        end
        if comparator.op is not ">=" then
            give back no
        end
        if comparator.version.major is not 0 then
            give back no
        end
        if comparator.version.minor is not 0 then
            give back no
        end
        if comparator.version.patch is not 0 then
            give back no
        end
        if length(comparator.version.prerelease_ids) > 0 then
            give back no
        end
        give back yes
    end
    to _ssp_set_has_zero_core_prerelease(comparators)
        // Dropping the non-prerelease '>=0.0.0' comparator is only
        // semantics-preserving while no comparator in the same set admits
        // prereleases of core tuple 0.0.0. Otherwise dropping it would let a
        // 0.0.0 prerelease slip past the lower bound (e.g. '>=0.0.0 <0.0.0-beta').
        for each ssp_zc_comparator in comparators
            if length(ssp_zc_comparator.version.prerelease_ids) > 0 then
                if ssp_zc_comparator.version.major is 0 and ssp_zc_comparator.version.minor is 0 and ssp_zc_comparator.version.patch is 0 then
                    give back yes
                end
            end
        end
        give back no
    end
    to _ssp_drop_gte_zero(comparators)
        set ssp_dgz_keep_gte_zero to _ssp_set_has_zero_core_prerelease(comparators)
        set ssp_dgz_result to []
        for each ssp_dgz_comparator in comparators
            if not _ssp_is_gte_zero(ssp_dgz_comparator) or ssp_dgz_keep_gte_zero then
                set ssp_dgz_result to push(ssp_dgz_result, ssp_dgz_comparator)
            end
        end
        give back ssp_dgz_result
    end
    to _ssp_bound_prerelease(op)
        if op is "<" then
            give back "0"
        end
        give back ""
    end
    to _ssp_next_major_comparator(op, major)
        if major >= SSP_SAFE_MAX then
            if op is ">=" then
                give back _ssp_impossible_comparator()
            end
            give back nothing
        end
        give back _ssp_comparator(op, major + 1, 0, 0, _ssp_bound_prerelease(op))
    end
    to _ssp_next_minor_comparator(op, major, minor)
        set ssp_next_minor_prerelease to _ssp_bound_prerelease(op)
        if minor < SSP_SAFE_MAX then
            give back _ssp_comparator(op, major, minor + 1, 0, ssp_next_minor_prerelease)
        end
        if major >= SSP_SAFE_MAX then
            if op is ">=" then
                give back _ssp_impossible_comparator()
            end
            give back nothing
        end
        give back _ssp_comparator(op, major + 1, 0, 0, ssp_next_minor_prerelease)
    end
    to _ssp_next_patch_comparator(op, major, minor, patch)
        set ssp_next_patch_prerelease to _ssp_bound_prerelease(op)
        if patch < SSP_SAFE_MAX then
            give back _ssp_comparator(op, major, minor, patch + 1, ssp_next_patch_prerelease)
        end
        if minor < SSP_SAFE_MAX then
            give back _ssp_comparator(op, major, minor + 1, 0, ssp_next_patch_prerelease)
        end
        if major >= SSP_SAFE_MAX then
            if op is ">=" then
                give back _ssp_impossible_comparator()
            end
            give back nothing
        end
        give back _ssp_comparator(op, major + 1, 0, 0, ssp_next_patch_prerelease)
    end
    to _ssp_expand_comparator(op, partial)
        if _ssp_partial_is_any(partial) then
            if op is ">" or op is "<" then
                give back [{op: "impossible", version: _ssp_full_version(0, 0, 0, "")}]
            end
            give back []
        end
        if op is "" or op is "=" then
            if _ssp_partial_is_full(partial) then
                give back [_ssp_comparator("=", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set ssp_expand_result to []
            set ssp_expand_lower to _ssp_lower_bound(">=", partial)
            if ssp_expand_lower is not nothing then
                set ssp_expand_result to push(ssp_expand_result, ssp_expand_lower)
            end
            if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", partial.major))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back ssp_expand_result
        end
        if op is ">=" then
            set ssp_expand_lower to _ssp_lower_bound(">=", partial)
            if ssp_expand_lower is nothing then
                give back []
            end
            give back [ssp_expand_lower]
        end
        if op is ">" then
            if _ssp_partial_is_full(partial) then
                give back [_ssp_comparator(">", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set ssp_expand_result to []
            if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator(">=", partial.major))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator(">=", partial.major, partial.minor))
            end
            give back ssp_expand_result
        end
        if op is "<" then
            if _ssp_partial_is_full(partial) then
                give back [_ssp_comparator("<", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            give back [_ssp_lower_bound("<", partial, _ssp_bound_prerelease("<"))]
        end
        if op is "<=" then
            if _ssp_partial_is_full(partial) then
                give back [_ssp_comparator("<=", partial.major, partial.minor, partial.patch, partial.prerelease_text)]
            end
            set ssp_expand_result to []
            if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", partial.major))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back ssp_expand_result
        end
        if op is "~" then
            set ssp_expand_result to []
            set ssp_expand_lower to _ssp_lower_bound(">=", partial)
            if ssp_expand_lower is not nothing then
                set ssp_expand_result to push(ssp_expand_result, ssp_expand_lower)
            end
            if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", partial.major))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", partial.major, partial.minor))
            end
            give back ssp_expand_result
        end
        if op is "^" then
            set ssp_expand_result to []
            set ssp_expand_lower to _ssp_lower_bound(">=", partial)
            if ssp_expand_lower is not nothing then
                set ssp_expand_result to push(ssp_expand_result, ssp_expand_lower)
            end
            if partial.major > 0 then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", partial.major))
            else if partial.minor is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_major_comparator("<", 0))
            else if partial.minor > 0 then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", 0, partial.minor))
            else if partial.patch is nothing then
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_minor_comparator("<", 0, 0))
            else
                set ssp_expand_result to _ssp_append_comparator(ssp_expand_result, _ssp_next_patch_comparator("<", 0, 0, partial.patch))
            end
            give back ssp_expand_result
        end
        assert(no, "sys_semver_parse: " + "unknown range operator '" + op + "'")
        _ssp_fail_closed()
        give back []
    end
    to _ssp_expand_hyphen(left_text, right_text)
        set ssp_hyphen_result to []
        set ssp_hyphen_left to _ssp_parse_partial(left_text, "hyphen range lower bound", no)
        if not _ssp_partial_is_any(ssp_hyphen_left) then
            set ssp_hyphen_lower to _ssp_lower_bound(">=", ssp_hyphen_left)
            if ssp_hyphen_lower is not nothing then
                set ssp_hyphen_result to push(ssp_hyphen_result, ssp_hyphen_lower)
            end
        end
        set ssp_hyphen_right to _ssp_parse_partial(right_text, "hyphen range upper bound", no)
        if not _ssp_partial_is_any(ssp_hyphen_right) then
            if _ssp_partial_is_full(ssp_hyphen_right) then
                set ssp_hyphen_result to push(ssp_hyphen_result, _ssp_comparator("<=", ssp_hyphen_right.major, ssp_hyphen_right.minor, ssp_hyphen_right.patch, ssp_hyphen_right.prerelease_text))
            else if ssp_hyphen_right.minor is nothing then
                set ssp_hyphen_result to _ssp_append_comparator(ssp_hyphen_result, _ssp_next_major_comparator("<", ssp_hyphen_right.major))
            else
                set ssp_hyphen_result to _ssp_append_comparator(ssp_hyphen_result, _ssp_next_minor_comparator("<", ssp_hyphen_right.major, ssp_hyphen_right.minor))
            end
        end
        give back ssp_hyphen_result
    end
    to _ssp_parse_comparator_token(token)
        set ssp_token_op to ""
        set ssp_token_body to token
        set ssp_token_reject_double_equals to no
        if starts_with(token, ">=") then
            set ssp_token_op to ">="
            set ssp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "<=") then
            set ssp_token_op to "<="
            set ssp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "==") then
            set ssp_token_op to "="
            set ssp_token_reject_double_equals to yes
            set ssp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, ">") then
            set ssp_token_op to ">"
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "<") then
            set ssp_token_op to "<"
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "~>") then
            set ssp_token_op to "~"
            set ssp_token_body to text.slice(token, 2, length(token) - 2)
        else if starts_with(token, "~") then
            set ssp_token_op to "~"
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "^") then
            set ssp_token_op to "^"
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        else if starts_with(token, "=") then
            set ssp_token_op to "="
            set ssp_token_body to text.slice(token, 1, length(token) - 1)
        end
        set ssp_token_body to _ssp_trim_ascii(ssp_token_body)
        if length(ssp_token_body) is 0 then
            if ssp_token_op is "" then
                give back []
            end
            assert(no, "sys_semver_parse: " + "range comparator '" + _ssp_error_token(token) + "' is missing a version")
            _ssp_fail_closed()
        end
        if _ssp_is_operator_character(text.slice(ssp_token_body, 0, 1)) then
            assert(no, "sys_semver_parse: " + "range comparator '" + _ssp_error_token(token) + "' has an invalid operator sequence")
            _ssp_fail_closed()
        end
        // Doubled equality is never an accepted exact-range alias. Handle it
        // before partial parsing so malformed operands after '==' still match
        // nothing instead of leaking a prefix error, while stacked operators
        // (for example '===1.2.3') were already rejected above.
        if ssp_token_reject_double_equals then
            give back [_ssp_impossible_comparator()]
        end
        set ssp_token_allow_combined to no
        if ssp_token_op is "" or ssp_token_op is "=" then
            set ssp_token_allow_combined to yes
        end
        set ssp_token_partial to _ssp_parse_partial(ssp_token_body, "range comparator version", ssp_token_allow_combined)
        give back _ssp_expand_comparator(ssp_token_op, ssp_token_partial)
    end
    to _ssp_parse_comparator_set(part)
        set ssp_set_trimmed to _ssp_normalize_whitespace(part)
        if length(ssp_set_trimmed) is 0 then
            give back []
        end
        if ssp_set_trimmed is "*" or ssp_set_trimmed is "x" or ssp_set_trimmed is "X" then
            give back []
        end
        set ssp_set_hyphen_parts to text.split(ssp_set_trimmed, " - ")
        if length(ssp_set_hyphen_parts) > 1 then
            if length(ssp_set_hyphen_parts) is not 2 then
                assert(no, "sys_semver_parse: " + "range may contain only one hyphen range")
                _ssp_fail_closed()
            end
            set ssp_set_hyphen_result to _ssp_expand_hyphen(ssp_set_hyphen_parts[0], ssp_set_hyphen_parts[1])
            give back _ssp_drop_gte_zero(ssp_set_hyphen_result)
        end
        set ssp_set_tokens to []
        for each ssp_set_raw_token in text.split(ssp_set_trimmed, " ")
            set ssp_set_token to _ssp_trim_ascii(ssp_set_raw_token)
            if length(ssp_set_token) > 0 then
                set ssp_set_tokens to push(ssp_set_tokens, ssp_set_token)
            end
        end
        set ssp_set_result to []
        set ssp_set_total to length(ssp_set_tokens)
        set ssp_set_index to 0
        while ssp_set_index < ssp_set_total
            set ssp_set_token to ssp_set_tokens[ssp_set_index]
            if ssp_set_token is ">" or ssp_set_token is ">=" or ssp_set_token is "<" or ssp_set_token is "<=" or ssp_set_token is "=" or ssp_set_token is "==" or ssp_set_token is "~" or ssp_set_token is "~>" or ssp_set_token is "^" then
                if ssp_set_index + 1 < length(ssp_set_tokens) then
                    set ssp_set_next_token to ssp_set_tokens[ssp_set_index + 1]
                    if length(ssp_set_next_token) > 0 then
                        if _ssp_is_operator_character(text.slice(ssp_set_next_token, 0, 1)) then
                            assert(no, "sys_semver_parse: " + "range comparator '" + _ssp_error_token(ssp_set_token + " " + ssp_set_next_token) + "' has an invalid operator sequence")
                            _ssp_fail_closed()
                        end
                    end
                    set ssp_set_token to ssp_set_token + ssp_set_next_token
                    set ssp_set_index to ssp_set_index + 1
                end
            end
            set ssp_set_expanded to _ssp_parse_comparator_token(ssp_set_token)
            for each ssp_set_comparator in ssp_set_expanded
                set ssp_set_result to push(ssp_set_result, ssp_set_comparator)
                if length(ssp_set_result) > SSP_MAX_COMPARATORS then
                    assert(no, "sys_semver_parse: " + "range must not contain more than 1024 comparators")
                    _ssp_fail_closed()
                end
            end
            set ssp_set_index to ssp_set_index + 1
        end
        give back _ssp_drop_gte_zero(ssp_set_result)
    end
    to _ssp_parse_range(range)
        set ssp_range_text to _ssp_require_text(range, "range")
        if length(ssp_range_text) > SSP_MAX_RANGE_LENGTH then
            assert(no, "sys_semver_parse: " + "range must not exceed 16384 characters")
            _ssp_fail_closed()
        end
        _ssp_precheck_range_bytes(ssp_range_text)
        set ssp_range_trimmed to _ssp_normalize_whitespace(ssp_range_text)
        if length(ssp_range_trimmed) is 0 then
            give back [[]]
        end
        set ssp_range_parts to text.split(ssp_range_trimmed, "||")
        if length(ssp_range_parts) > SSP_MAX_OR_BRANCHES then
            assert(no, "sys_semver_parse: " + "range must not contain more than 1024 OR branches")
            _ssp_fail_closed()
        end
        set ssp_range_sets to []
        set ssp_range_comparator_count to 0
        for each ssp_range_part in ssp_range_parts
            set ssp_range_set to _ssp_parse_comparator_set(ssp_range_part)
            set ssp_range_comparator_count to ssp_range_comparator_count + length(ssp_range_set)
            if ssp_range_comparator_count > SSP_MAX_COMPARATORS then
                assert(no, "sys_semver_parse: " + "range must not contain more than 1024 comparators")
                _ssp_fail_closed()
            end
            set ssp_range_sets to push(ssp_range_sets, ssp_range_set)
        end
        // Preserve every union branch so prerelease admission is evaluated
        // per branch, matching node-semver. An empty/wildcard branch still
        // matches all non-prerelease versions via _ssp_set_matches, while an
        // explicit prerelease branch in the same union remains reachable.
        give back ssp_range_sets
    end
    to _ssp_record_prerelease_list_text(value)
        if is_text(value.prerelease) then
            give back value.prerelease
        end
        if is_list(value.prerelease) then
            if length(value.prerelease) > SSP_MAX_IDENTIFIERS then
                assert(no, "sys_semver_parse: " + "version prerelease must not have more than 1024 identifiers")
                _ssp_fail_closed()
            end
            set ssp_record_pre_alt_parts to []
            set ssp_record_pre_alt_chars to 0
            for each ssp_record_pre_alt_item in value.prerelease
                if not is_text(ssp_record_pre_alt_item) and not is_number(ssp_record_pre_alt_item) then
                    assert(no, "sys_semver_parse: " + "version prerelease identifiers must be text or numbers")
                    _ssp_fail_closed()
                end
                if is_number(ssp_record_pre_alt_item) then
                    _ssp_require_whole(ssp_record_pre_alt_item, "prerelease identifier")
                end
                set ssp_record_pre_alt_item_text to to_text(ssp_record_pre_alt_item)
                if ssp_record_pre_alt_item_text is "" then
                    assert(no, "sys_semver_parse: " + "version prerelease identifiers must not be empty")
                    _ssp_fail_closed()
                end
                set ssp_record_pre_alt_chars to ssp_record_pre_alt_chars + length(ssp_record_pre_alt_item_text) + 1
                if ssp_record_pre_alt_chars > SSP_MAX_VERSION_LENGTH then
                    assert(no, "sys_semver_parse: " + "version prerelease must not exceed 4096 characters")
                    _ssp_fail_closed()
                end
                _ssp_precheck_bytes(ssp_record_pre_alt_item_text, "prerelease identifier", no)
                _ssp_validate_identifier(ssp_record_pre_alt_item_text, "prerelease identifier")
                set ssp_record_pre_alt_parts to push(ssp_record_pre_alt_parts, ssp_record_pre_alt_item_text)
            end
            give back text.join(ssp_record_pre_alt_parts, ".")
        end
        if value.prerelease is not nothing then
            assert(no, "sys_semver_parse: " + "version prerelease must be text, a list, or null")
            _ssp_fail_closed()
        end
        give back ""
    end
    to _ssp_record_prerelease_text(value, strict)
        set ssp_record_pre_fields to keys(value)
        set ssp_record_pre_has_text to "prerelease_text" is in ssp_record_pre_fields
        set ssp_record_pre_has_alt to "prerelease" is in ssp_record_pre_fields
        set ssp_record_pre_alt_present to no
        if ssp_record_pre_has_alt then
            if value.prerelease is not nothing then
                set ssp_record_pre_alt_present to yes
            end
        end
        set ssp_record_pre_text to ""
        if ssp_record_pre_has_text then
            if value.prerelease_text is not nothing and value.prerelease_text is not "" then
                set ssp_record_pre_text to _ssp_require_text(value.prerelease_text, "version prerelease_text")
            end
        end
        set ssp_record_pre_alt to ""
        if ssp_record_pre_has_alt then
            if strict or ssp_record_pre_text is "" then
                set ssp_record_pre_alt to _ssp_record_prerelease_list_text(value)
            end
        end
        if ssp_record_pre_text is not "" then
            _ssp_parse_prerelease(ssp_record_pre_text)
        end
        if ssp_record_pre_alt is not "" then
            _ssp_parse_prerelease(ssp_record_pre_alt)
        end
        if strict and ssp_record_pre_has_text and ssp_record_pre_alt_present then
            if ssp_record_pre_text is not ssp_record_pre_alt then
                assert(no, "sys_semver_parse: " + "version record prerelease fields conflict")
                _ssp_fail_closed()
            end
        end
        if ssp_record_pre_text is not "" then
            give back ssp_record_pre_text
        end
        give back ssp_record_pre_alt
    end
    to _ssp_record_build_list_text(value)
        if is_text(value.build) then
            give back value.build
        end
        if is_list(value.build) then
            if length(value.build) > SSP_MAX_IDENTIFIERS then
                assert(no, "sys_semver_parse: " + "version build must not have more than 1024 identifiers")
                _ssp_fail_closed()
            end
            set ssp_record_build_alt_parts to []
            set ssp_record_build_alt_chars to 0
            for each ssp_record_build_alt_item in value.build
                if not is_text(ssp_record_build_alt_item) and not is_number(ssp_record_build_alt_item) then
                    assert(no, "sys_semver_parse: " + "version build identifiers must be text or numbers")
                    _ssp_fail_closed()
                end
                if is_number(ssp_record_build_alt_item) then
                    _ssp_require_whole(ssp_record_build_alt_item, "build identifier")
                end
                set ssp_record_build_alt_item_text to to_text(ssp_record_build_alt_item)
                if ssp_record_build_alt_item_text is "" then
                    assert(no, "sys_semver_parse: " + "version build identifiers must not be empty")
                    _ssp_fail_closed()
                end
                set ssp_record_build_alt_chars to ssp_record_build_alt_chars + length(ssp_record_build_alt_item_text) + 1
                if ssp_record_build_alt_chars > SSP_MAX_VERSION_LENGTH then
                    assert(no, "sys_semver_parse: " + "version build must not exceed 4096 characters")
                    _ssp_fail_closed()
                end
                _ssp_precheck_bytes(ssp_record_build_alt_item_text, "build identifier", no)
                _ssp_validate_identifier(ssp_record_build_alt_item_text, "build identifier")
                set ssp_record_build_alt_parts to push(ssp_record_build_alt_parts, ssp_record_build_alt_item_text)
            end
            give back text.join(ssp_record_build_alt_parts, ".")
        end
        if value.build is not nothing then
            assert(no, "sys_semver_parse: " + "version build must be text, a list, or null")
            _ssp_fail_closed()
        end
        give back ""
    end
    to _ssp_record_build_text(value, strict)
        set ssp_record_build_fields to keys(value)
        set ssp_record_build_has_text to "build_text" is in ssp_record_build_fields
        set ssp_record_build_has_alt to "build" is in ssp_record_build_fields
        set ssp_record_build_alt_present to no
        if ssp_record_build_has_alt then
            if value.build is not nothing then
                set ssp_record_build_alt_present to yes
            end
        end
        set ssp_record_build_text_value to ""
        if ssp_record_build_has_text then
            if value.build_text is not nothing and value.build_text is not "" then
                set ssp_record_build_text_value to _ssp_require_text(value.build_text, "version build_text")
            end
        end
        set ssp_record_build_alt to ""
        if ssp_record_build_has_alt then
            if strict or ssp_record_build_text_value is "" then
                set ssp_record_build_alt to _ssp_record_build_list_text(value)
            end
        end
        if ssp_record_build_text_value is not "" then
            _ssp_parse_build(ssp_record_build_text_value)
        end
        if ssp_record_build_alt is not "" then
            _ssp_parse_build(ssp_record_build_alt)
        end
        if strict and ssp_record_build_has_text and ssp_record_build_alt_present then
            if ssp_record_build_text_value is not ssp_record_build_alt then
                assert(no, "sys_semver_parse: " + "version record build fields conflict")
                _ssp_fail_closed()
            end
        end
        if ssp_record_build_text_value is not "" then
            give back ssp_record_build_text_value
        end
        give back ssp_record_build_alt
    end
    to _ssp_check_record_agrees(value, parsed)
        set ssp_agree_fields to keys(value)
        if "major" is in ssp_agree_fields then
            set ssp_agree_major to _ssp_require_whole(value.major, "version major")
            if ssp_agree_major is not parsed.major then
                assert(no, "sys_semver_parse: " + "version record text conflicts with major field")
                _ssp_fail_closed()
            end
        end
        if "minor" is in ssp_agree_fields then
            set ssp_agree_minor to _ssp_require_whole(value.minor, "version minor")
            if ssp_agree_minor is not parsed.minor then
                assert(no, "sys_semver_parse: " + "version record text conflicts with minor field")
                _ssp_fail_closed()
            end
        end
        if "patch" is in ssp_agree_fields then
            set ssp_agree_patch to _ssp_require_whole(value.patch, "version patch")
            if ssp_agree_patch is not parsed.patch then
                assert(no, "sys_semver_parse: " + "version record text conflicts with patch field")
                _ssp_fail_closed()
            end
        end
        set ssp_agree_has_pre to no
        if "prerelease_text" is in ssp_agree_fields then
            if value.prerelease_text is not nothing then
                set ssp_agree_has_pre to yes
            end
        end
        if "prerelease" is in ssp_agree_fields then
            if value.prerelease is not nothing then
                set ssp_agree_has_pre to yes
            end
        end
        if ssp_agree_has_pre then
            set ssp_agree_pre to _ssp_record_prerelease_text(value, yes)
            if ssp_agree_pre is not parsed.prerelease_text then
                assert(no, "sys_semver_parse: " + "version record text conflicts with prerelease fields")
                _ssp_fail_closed()
            end
        end
        set ssp_agree_has_build to no
        if "build_text" is in ssp_agree_fields then
            if value.build_text is not nothing then
                set ssp_agree_has_build to yes
            end
        end
        if "build" is in ssp_agree_fields then
            if value.build is not nothing then
                set ssp_agree_has_build to yes
            end
        end
        if ssp_agree_has_build then
            set ssp_agree_build to _ssp_record_build_text(value, yes)
            if ssp_agree_build is not parsed.build_text then
                assert(no, "sys_semver_parse: " + "version record text conflicts with build fields")
                _ssp_fail_closed()
            end
        end
        if "version" is in ssp_agree_fields then
            set ssp_agree_version to _ssp_require_text(value.version, "version version")
            if length(ssp_agree_version) > SSP_MAX_VERSION_LENGTH then
                assert(no, "sys_semver_parse: " + "version version must not exceed 4096 characters")
                _ssp_fail_closed()
            end
            _ssp_precheck_version_bytes(ssp_agree_version)
            if ssp_agree_version is not parsed.text then
                assert(no, "sys_semver_parse: " + "version record text conflicts with version field")
                _ssp_fail_closed()
            end
        end
        if "prerelease_ids" is in ssp_agree_fields then
            if not is_list(value.prerelease_ids) then
                assert(no, "sys_semver_parse: " + "version prerelease_ids must be a list")
                _ssp_fail_closed()
            end
            if length(value.prerelease_ids) > SSP_MAX_IDENTIFIERS then
                assert(no, "sys_semver_parse: " + "version prerelease_ids must not have more than 1024 identifiers")
                _ssp_fail_closed()
            end
            set ssp_agree_pre_id_parts to []
            set ssp_agree_pre_id_chars to 0
            for each ssp_agree_pre_id in value.prerelease_ids
                if is_text(ssp_agree_pre_id) then
                    if ssp_agree_pre_id is "" then
                        assert(no, "sys_semver_parse: " + "version prerelease_ids identifiers must not be empty")
                        _ssp_fail_closed()
                    end
                    set ssp_agree_pre_id_text to ssp_agree_pre_id
                else if is_number(ssp_agree_pre_id) then
                    _ssp_require_whole(ssp_agree_pre_id, "prerelease identifier")
                    set ssp_agree_pre_id_text to to_text(ssp_agree_pre_id)
                else
                    assert(no, "sys_semver_parse: " + "version prerelease_ids identifiers must be text or numbers")
                    _ssp_fail_closed()
                end
                set ssp_agree_pre_id_chars to ssp_agree_pre_id_chars + length(ssp_agree_pre_id_text) + 1
                if ssp_agree_pre_id_chars > SSP_MAX_VERSION_LENGTH then
                    assert(no, "sys_semver_parse: " + "version prerelease_ids must not exceed 4096 characters")
                    _ssp_fail_closed()
                end
                if is_text(ssp_agree_pre_id) then
                    _ssp_precheck_bytes(ssp_agree_pre_id_text, "prerelease identifier", no)
                    _ssp_validate_identifier(ssp_agree_pre_id_text, "prerelease identifier")
                end
                set ssp_agree_pre_id_parts to push(ssp_agree_pre_id_parts, ssp_agree_pre_id_text)
            end
            if text.join(ssp_agree_pre_id_parts, ".") is not parsed.prerelease_text then
                assert(no, "sys_semver_parse: " + "version record text conflicts with prerelease_ids field")
                _ssp_fail_closed()
            end
        end
        if "original" is in ssp_agree_fields then
            set ssp_agree_original to _ssp_require_text(value.original, "version original")
            set ssp_agree_original_parsed to _ssp_parse_text(ssp_agree_original)
            if ssp_agree_original_parsed.text is not parsed.text then
                assert(no, "sys_semver_parse: " + "version record text conflicts with original field")
                _ssp_fail_closed()
            end
        end
    end
    to _ssp_record_to_version_mode(value, strict)
        if "text" is in keys(value) then
            set ssp_record_text_value to value.text
            if not is_text(ssp_record_text_value) then
                assert(no, "sys_semver_parse: " + "version text must be text")
                _ssp_fail_closed()
            end
            if ssp_record_text_value is not "" then
                if strict then
                    set ssp_record_parsed to _ssp_parse_text_strict(ssp_record_text_value)
                else
                    set ssp_record_parsed to _ssp_parse_text(ssp_record_text_value)
                end
                if strict then
                    _ssp_check_record_agrees(value, ssp_record_parsed)
                end
                give back ssp_record_parsed
            end
            if strict then
                assert(no, "sys_semver_parse: " + "version text must not be empty")
                _ssp_fail_closed()
            end
        end
        if not ("major" is in keys(value)) then
            assert(no, "sys_semver_parse: " + "version record must have a major field")
            _ssp_fail_closed()
        end
        if not ("minor" is in keys(value)) then
            assert(no, "sys_semver_parse: " + "version record must have a minor field")
            _ssp_fail_closed()
        end
        if not ("patch" is in keys(value)) then
            assert(no, "sys_semver_parse: " + "version record must have a patch field")
            _ssp_fail_closed()
        end
        set ssp_record_major to _ssp_require_whole(value.major, "version major")
        set ssp_record_minor to _ssp_require_whole(value.minor, "version minor")
        set ssp_record_patch to _ssp_require_whole(value.patch, "version patch")
        set ssp_record_prerelease to _ssp_record_prerelease_text(value, strict)
        set ssp_record_build to _ssp_record_build_text(value, strict)
        set ssp_record_text to to_text(ssp_record_major) + "." + to_text(ssp_record_minor) + "." + to_text(ssp_record_patch)
        if ssp_record_prerelease is not "" then
            set ssp_record_text to ssp_record_text + "-" + ssp_record_prerelease
        end
        if ssp_record_build is not "" then
            set ssp_record_text to ssp_record_text + "+" + ssp_record_build
        end
        set ssp_record_parsed to _ssp_parse_text(ssp_record_text)
        if strict then
            _ssp_check_record_agrees(value, ssp_record_parsed)
        end
        give back ssp_record_parsed
    end
    to _ssp_record_to_version(value)
        give back _ssp_record_to_version_mode(value, yes)
    end
    to _ssp_record_to_version_lax(value)
        give back _ssp_record_to_version_mode(value, no)
    end
    to _ssp_as_version(value)
        if is_record(value) then
            give back _ssp_record_to_version(value)
        end
        give back _ssp_parse_text(value)
    end
    to _ssp_compare_numbers(left, right)
        if left < right then
            give back -1
        end
        if left > right then
            give back 1
        end
        give back 0
    end
    to _ssp_character_rank(character)
        set ssp_character_result to text.index_of("-0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz", character)
        if ssp_character_result is nothing then
            give back -1
        end
        give back ssp_character_result
    end
    to _ssp_compare_text(left, right)
        set ssp_compare_text_index to 0
        set ssp_compare_text_limit to length(left)
        if length(right) < ssp_compare_text_limit then
            set ssp_compare_text_limit to length(right)
        end
        while ssp_compare_text_index < ssp_compare_text_limit
            set ssp_compare_text_left to _ssp_character_rank(text.slice(left, ssp_compare_text_index, 1))
            set ssp_compare_text_right to _ssp_character_rank(text.slice(right, ssp_compare_text_index, 1))
            if ssp_compare_text_left < ssp_compare_text_right then
                give back -1
            end
            if ssp_compare_text_left > ssp_compare_text_right then
                give back 1
            end
            set ssp_compare_text_index to ssp_compare_text_index + 1
        end
        give back _ssp_compare_numbers(length(left), length(right))
    end
    to _ssp_is_numeric_prerelease_identifier(value)
        if is_number(value) then
            give back yes
        end
        if is_text(value) and _ssp_is_all_digits(value) then
            give back yes
        end
        give back no
    end
    to _ssp_compare_numeric_identifier_text(left, right)
        if length(left) < length(right) then
            give back -1
        end
        if length(left) > length(right) then
            give back 1
        end
        give back _ssp_compare_text(left, right)
    end
    to _ssp_compare_prerelease(left, right)
        set ssp_compare_prerelease_limit to length(left)
        if length(right) < ssp_compare_prerelease_limit then
            set ssp_compare_prerelease_limit to length(right)
        end
        set ssp_compare_prerelease_index to 0
        while ssp_compare_prerelease_index < ssp_compare_prerelease_limit
            set ssp_compare_prerelease_left to left[ssp_compare_prerelease_index]
            set ssp_compare_prerelease_right to right[ssp_compare_prerelease_index]
            set ssp_compare_prerelease_left_number to _ssp_is_numeric_prerelease_identifier(ssp_compare_prerelease_left)
            set ssp_compare_prerelease_right_number to _ssp_is_numeric_prerelease_identifier(ssp_compare_prerelease_right)
            if ssp_compare_prerelease_left_number and ssp_compare_prerelease_right_number then
                if is_number(ssp_compare_prerelease_left) and is_number(ssp_compare_prerelease_right) then
                    set ssp_compare_prerelease_order to _ssp_compare_numbers(ssp_compare_prerelease_left, ssp_compare_prerelease_right)
                else
                    set ssp_compare_prerelease_order to _ssp_compare_numeric_identifier_text(to_text(ssp_compare_prerelease_left), to_text(ssp_compare_prerelease_right))
                end
                if ssp_compare_prerelease_order is not 0 then
                    give back ssp_compare_prerelease_order
                end
            else if ssp_compare_prerelease_left_number then
                give back -1
            else if ssp_compare_prerelease_right_number then
                give back 1
            else
                set ssp_compare_prerelease_order to _ssp_compare_text(to_text(ssp_compare_prerelease_left), to_text(ssp_compare_prerelease_right))
                if ssp_compare_prerelease_order is not 0 then
                    give back ssp_compare_prerelease_order
                end
            end
            set ssp_compare_prerelease_index to ssp_compare_prerelease_index + 1
        end
        give back _ssp_compare_numbers(length(left), length(right))
    end
    to _ssp_compare_versions(first, second)
        set ssp_compare_core to _ssp_compare_numbers(first.major, second.major)
        if ssp_compare_core is not 0 then
            give back ssp_compare_core
        end
        set ssp_compare_core to _ssp_compare_numbers(first.minor, second.minor)
        if ssp_compare_core is not 0 then
            give back ssp_compare_core
        end
        set ssp_compare_core to _ssp_compare_numbers(first.patch, second.patch)
        if ssp_compare_core is not 0 then
            give back ssp_compare_core
        end
        set ssp_compare_first_has_prerelease to length(first.prerelease_ids) > 0
        set ssp_compare_second_has_prerelease to length(second.prerelease_ids) > 0
        if not ssp_compare_first_has_prerelease and not ssp_compare_second_has_prerelease then
            give back 0
        end
        if not ssp_compare_first_has_prerelease then
            give back 1
        end
        if not ssp_compare_second_has_prerelease then
            give back -1
        end
        give back _ssp_compare_prerelease(first.prerelease_ids, second.prerelease_ids)
    end
    to _ssp_comparator_matches(version, comparator)
        if comparator.op is "impossible" then
            give back no
        end
        set ssp_match_order to _ssp_compare_versions(version, comparator.version)
        if comparator.op is "=" then
            if ssp_match_order is 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is ">" then
            if ssp_match_order > 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is ">=" then
            if ssp_match_order >= 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is "<" then
            if ssp_match_order < 0 then
                give back yes
            end
            give back no
        end
        if comparator.op is "<=" then
            if ssp_match_order <= 0 then
                give back yes
            end
            give back no
        end
        assert(no, "sys_semver_parse: " + "unknown comparator operator '" + comparator.op + "'")
        _ssp_fail_closed()
        give back no
    end
    to _ssp_set_allows_prerelease(version, comparator_set)
        if length(version.prerelease_ids) is 0 then
            give back yes
        end
        for each ssp_allow_comparator in comparator_set
            if ssp_allow_comparator.op is not "impossible" then
                if length(ssp_allow_comparator.version.prerelease_ids) > 0 then
                    if ssp_allow_comparator.version.major is version.major and ssp_allow_comparator.version.minor is version.minor and ssp_allow_comparator.version.patch is version.patch then
                        give back yes
                    end
                end
            end
        end
        give back no
    end
    to _ssp_set_matches(version, comparator_set)
        for each ssp_set_comparator in comparator_set
            if not _ssp_comparator_matches(version, ssp_set_comparator) then
                give back no
            end
        end
        if not _ssp_set_allows_prerelease(version, comparator_set) then
            give back no
        end
        give back yes
    end
    to semver_parse(version)
        if is_record(version) then
            give back _ssp_record_to_version(version)
        end
        give back _ssp_parse_text(version)
    end
    // Canonical SemVer 2.0.0 grammar: text must be exactly
    // major.minor.patch[-pre][+build] with no surrounding whitespace and no
    // v/= prefix. semver_parse keeps the documented compatibility allowances.
    to semver_parse_strict(version)
        if is_record(version) then
            set ssp_strict_fields to keys(version)
            if "text" is in ssp_strict_fields then
                set ssp_strict_text to _ssp_require_text(version.text, "version text")
                if ssp_strict_text is not "" then
                    set ssp_strict_parsed to _ssp_parse_text_strict(ssp_strict_text)
                    _ssp_check_record_agrees(version, ssp_strict_parsed)
                    give back ssp_strict_parsed
                end
            end
            give back _ssp_record_to_version(version)
        end
        give back _ssp_parse_text_strict(version)
    end
    // Explicit compatibility API: a non-empty record text field takes
    // precedence over contradictory structured fields, as in earlier releases.
    to semver_parse_lax(version)
        if is_record(version) then
            give back _ssp_record_to_version_lax(version)
        end
        give back _ssp_parse_text(version)
    end
    to semver_compare(first, second)
        set ssp_compare_first to _ssp_as_version(first)
        set ssp_compare_second to _ssp_as_version(second)
        give back _ssp_compare_versions(ssp_compare_first, ssp_compare_second)
    end
    to _ssp_parse_range_strict(range)
        set ssp_range_text to _ssp_require_text(range, "range")
        if length(ssp_range_text) > SSP_MAX_RANGE_LENGTH then
            assert(no, "sys_semver_parse: " + "range must not exceed 16384 characters")
            _ssp_fail_closed()
        end
        // Reject non-ASCII and malformed UTF-8 before formatting the '=='
        // diagnostic token. ASCII controls are still sanitized by the token
        // and rejected by the full pre-scan that follows.
        _ssp_precheck_range_non_ascii(ssp_range_text)
        set ssp_range_raw_check to _ssp_trim_ascii(ssp_range_text)
        if text.index_of(ssp_range_text, "==") is not nothing then
            assert(no, "sys_semver_parse: " + "range must not use the '==' operator in '" + _ssp_error_token(ssp_range_raw_check) + "'")
            _ssp_fail_closed()
        end
        _ssp_precheck_range_bytes(ssp_range_text)
        set ssp_range_trimmed to _ssp_normalize_whitespace(ssp_range_text)
        if length(ssp_range_trimmed) is 0 then
            assert(no, "sys_semver_parse: " + "range must not be empty")
            _ssp_fail_closed()
        end
        set ssp_range_parts to text.split(ssp_range_trimmed, "||")
        if length(ssp_range_parts) > SSP_MAX_OR_BRANCHES then
            assert(no, "sys_semver_parse: " + "range must not contain more than 1024 OR branches")
            _ssp_fail_closed()
        end
        set ssp_range_sets to []
        set ssp_range_comparator_count to 0
        for each ssp_range_part in ssp_range_parts
            set ssp_range_part_trimmed to _ssp_trim_ascii(ssp_range_part)
            if length(ssp_range_part_trimmed) is 0 then
                assert(no, "sys_semver_parse: " + "range must not contain an empty OR branch")
                _ssp_fail_closed()
            end
            set ssp_range_set to _ssp_parse_comparator_set(ssp_range_part)
            set ssp_range_comparator_count to ssp_range_comparator_count + length(ssp_range_set)
            if ssp_range_comparator_count > SSP_MAX_COMPARATORS then
                assert(no, "sys_semver_parse: " + "range must not contain more than 1024 comparators")
                _ssp_fail_closed()
            end
            set ssp_range_sets to push(ssp_range_sets, ssp_range_set)
        end
        // Keep each union branch independent: any-version branches only match
        // non-prerelease versions, and must not hide an explicit prerelease
        // branch from the same union (node-semver semantics).
        give back ssp_range_sets
    end
    to _ssp_satisfies_with_sets(version, range_sets)
        set ssp_satisfies_version to _ssp_as_version(version)
        for each ssp_satisfies_set in range_sets
            if _ssp_set_matches(ssp_satisfies_version, ssp_satisfies_set) then
                give back yes
            end
        end
        give back no
    end
    // Strict is the default: malformed ranges such as '==1.2.3' and empty OR
    // branches raise instead of being coerced into impossible/any matchers.
    to semver_satisfies(version, range)
        give back _ssp_satisfies_with_sets(version, _ssp_parse_range_strict(range))
    end
    to semver_satisfies_strict(version, range)
        give back _ssp_satisfies_with_sets(version, _ssp_parse_range_strict(range))
    end
    // Explicit compatibility API for callers that need the legacy lenient
    // behaviour: '==' matches nothing and an empty union branch matches every
    // non-pre-release version.
    to semver_satisfies_lax(version, range)
        give back _ssp_satisfies_with_sets(version, _ssp_parse_range(range))
    end
    to _ssp_next_safe(value, label)
        if value >= SSP_SAFE_MAX then
            assert(no, "sys_semver_parse: " + label + " exceeds the safe integer range")
            _ssp_fail_closed()
        end
        give back value + 1
    end
    to semver_bump(version, part)
        set ssp_bump_version to _ssp_as_version(version)
        if not is_text(part) then
            assert(no, "sys_semver_parse: " + "bump part must be text")
            _ssp_fail_closed()
        end
        if length(part) > SSP_MAX_VERSION_LENGTH then
            assert(no, "sys_semver_parse: " + "bump part must not exceed 4096 characters")
            _ssp_fail_closed()
        end
        _ssp_precheck_bump_part_bytes(part)
        set ssp_bump_part to text.lowercase(_ssp_trim_ascii(part))
        set ssp_bump_has_prerelease to length(ssp_bump_version.prerelease_ids) > 0
        // node-semver semantics: a pre-release sorts immediately before its
        // own release, so bumping a pre-release clears the pre-release first.
        // patch increments only for a release; minor increments for a release
        // or when patch is non-zero; major increments for a release or when
        // minor or patch is non-zero.
        if ssp_bump_part is "major" or ssp_bump_part is "breaking" or ssp_bump_part is "break" then
            set ssp_bump_major to ssp_bump_version.major
            if ssp_bump_version.minor is not 0 or ssp_bump_version.patch is not 0 or not ssp_bump_has_prerelease then
                set ssp_bump_major to _ssp_next_safe(ssp_bump_version.major, "major version")
            end
            give back to_text(ssp_bump_major) + ".0.0"
        end
        if ssp_bump_part is "minor" or ssp_bump_part is "feature" or ssp_bump_part is "feat" then
            set ssp_bump_minor to ssp_bump_version.minor
            if ssp_bump_version.patch is not 0 or not ssp_bump_has_prerelease then
                set ssp_bump_minor to _ssp_next_safe(ssp_bump_version.minor, "minor version")
            end
            give back to_text(ssp_bump_version.major) + "." + to_text(ssp_bump_minor) + ".0"
        end
        if ssp_bump_part is "patch" or ssp_bump_part is "fix" or ssp_bump_part is "bugfix" then
            set ssp_bump_patch to ssp_bump_version.patch
            if not ssp_bump_has_prerelease then
                set ssp_bump_patch to _ssp_next_safe(ssp_bump_version.patch, "patch version")
            end
            give back to_text(ssp_bump_version.major) + "." + to_text(ssp_bump_version.minor) + "." + to_text(ssp_bump_patch)
        end
        if ssp_bump_part is "release" or ssp_bump_part is "none" then
            give back to_text(ssp_bump_version.major) + "." + to_text(ssp_bump_version.minor) + "." + to_text(ssp_bump_version.patch)
        end
        assert(no, "sys_semver_parse: " + "unknown bump part '" + _ssp_error_token(part) + "'")
        _ssp_fail_closed()
        give back ""
    end
    export semver_parse, semver_parse_strict, semver_parse_lax, semver_compare, semver_satisfies, semver_satisfies_lax, semver_satisfies_strict, semver_bump
end
