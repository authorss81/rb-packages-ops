// crypto_const_eq — constant-time byte/text equality and secret masking.
//
// Security contract:
//   * equal_bytes / equal_text compare contents without an early exit, but
//     input lengths are NOT secret: validation, conversion, and iteration
//     counts can reveal the lengths of either input.
//   * Constant-time timing scope: the branch-free byte-content comparison is
//     constant-time with respect to content only for pre-encoded byte-list
//     inputs and ASCII-only text, where each code point has a fixed one-byte
//     UTF-8 representation and conversion work depends only on the documented
//     non-secret length. Non-ASCII text is supported for correctness by
//     equal_bytes and equal_text through bounded whole-text UTF-8 conversion
//     (bytes.from_text), but UTF-8 encoders branch on scalar ranges/widths, so
//     that conversion can leak multibyte-class distribution/content timing.
//     Non-ASCII text inputs are NOT covered by the constant-time guarantee.
//     Timing-sensitive callers handling non-ASCII secrets must pre-encode to a
//     byte list outside the comparison and call
//     equal_bytes(preencoded_left, preencoded_right). zero_pad and hex_encode
//     also perform bounded text-to-byte conversion, with the same ASCII-only
//     timing scope.
//   * All public inputs are capped (CCE_MAX_INPUT_LENGTH / CCE_MAX_INPUT_BYTES)
//     and masked/hex output is bounded (CCE_MAX_OUTPUT_LENGTH /
//     CCE_MAX_HEX_OUTPUT_LENGTH) before allocation. Text is rejected by
//     code-point count (<= 65,536) before UTF-8 conversion; because one code
//     point can encode to up to 4 UTF-8 bytes, that conversion is bounded to
//     at most a 4x intermediate (262,144 bytes). Byte-oriented APIs
//     (equal_bytes, equal_text, zero_pad, hex_encode) reject encoded text over
//     CCE_MAX_INPUT_BYTES before comparison, padding, or encoding.
//     mask_secret is code-point bounded only (<= 65,536 code points), does not
//     convert to UTF-8 bytes, and bounds its output by CCE_MAX_OUTPUT_LENGTH
//     code points before allocation.
//   * Text masking uses Redblue text.length/text.slice, which count Unicode
//     code points, not grapheme clusters. Combining marks, ZWJ sequences,
//     flags, and skin-tone modifiers can therefore be split by a mask
//     boundary; callers needing grapheme safety must pre-segment inputs.
//   * Timing/validation contract: lengths are not secret. Input validation and
//     conversion are linear and bounded by the documented caps. Byte-list
//     validation scans the full list before rejecting malformed elements, and
//     host-dependent text conversion/length/string operations are wrapped in
//     the fail-closed prefix, but malformed-input validation is NOT
//     constant-time: per-element validation branches and conversion failures
//     can vary with malformed values/types or positions, so callers must not
//     rely on malformed-input timing to hide where or how an input is bad.
//     Malformed input never falls back to a sentinel value: the abort helper
//     uses collections.field({}, message), a documented runtime failure for a
//     missing record field, independent of assertion settings.
//   * Module state is initialized eagerly while the module is loaded, before
//     any export becomes callable, so there is no lazy-init race: every public
//     entry reads the same already-published immutable runtime table. Public
//     APIs take no callbacks, mutate no module state after load, and hold no
//     caller or request data; concurrent host calls after import are read-only
//     and need no initialization lock.
module crypto_const_eq
    constant CCE_MAX_PADDING to 65536
    constant CCE_MAX_INPUT_LENGTH to 65536
    constant CCE_MAX_INPUT_BYTES to 65536
    constant CCE_MAX_OUTPUT_LENGTH to 65536
    constant CCE_MAX_HEX_OUTPUT_LENGTH to 131072
    constant CCE_MAX_MASK_LENGTH to 4096
    constant CCE_MAX_SAFE_INTEGER to 9007199254740991

    // Module-private helper closures and runtime table are declared below at
    // module scope but not exported, so no internal function, runtime table,
    // or constant is reachable through the import namespace. Callers can only
    // reach the documented public API. The table is built eagerly at module
    // load before any host can invoke a public function.

    set _cce_abort to to(message)
        set cce_abort_message to "crypto_const_eq: failure"
        if is_text(message) then
            if contains(message, "crypto_const_eq:") then
                set cce_abort_message to message
            else
                set cce_abort_message to "crypto_const_eq: " + message
            end
        end
        // Assert-independent, documented runtime failure primitive: a
        // missing record-field lookup always raises a Runtime failure and
        // includes the package-prefixed message. The non-text text.slice
        // below is an independent second failure primitive; neither path
        // depends on assertion settings or on host-specific sentinel
        // behavior for arithmetic or out-of-bounds indexing.
        set cce_abort_field to collections.field({}, cce_abort_message)
        give back text.slice(nothing, 0, 1)
    end

    set _cce_fail to to(reason)
        if not is_text(reason) then
            give back _cce_abort("crypto_const_eq: failure")
        end
        give back _cce_abort("crypto_const_eq: " + reason)
    end

    set _cce_is_byte to to(value)
        if not is_number(value) then
            give back no
        end
        if not _cce_is_finite_number(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        set cce_byte_floor to nothing
        try
            set cce_byte_floor to math.floor(value)
        catch cce_byte_floor_error
            give back no
        end
        if not is_number(cce_byte_floor) or value is not cce_byte_floor then
            give back no
        end
        give back yes
    end

    set _cce_integer to to(value, label)
        if not is_number(value) then
            give back _cce_fail(label + " must be a number")
        end
        // Reject NaN and infinities without escaping bare host arithmetic
        // errors.
        if not _cce_is_finite_number(value) then
            give back _cce_fail(label + " is not a finite number")
        end
        set cce_integer_floor to nothing
        try
            set cce_integer_floor to math.floor(value)
        catch cce_integer_floor_error
            give back _cce_fail(label + " is not a finite number")
        end
        if not is_number(cce_integer_floor) then
            give back _cce_fail(label + " is not a finite number")
        end
        if value is not cce_integer_floor then
            give back _cce_fail(label + " must be a whole number")
        end
        if value < 0 then
            give back _cce_fail(label + " must not be negative")
        end
        if value > CCE_MAX_SAFE_INTEGER then
            give back _cce_fail(label + " must be a safe whole number")
        end
        // Canonicalize accepted whole-number floats and negative zero so
        // internal lengths/indices never carry -0 or fractional typing.
        give back cce_integer_floor + 0
    end

    set _cce_is_finite_number to to(value)
        if not is_number(value) then
            give back no
        end
        set cce_finite_ok to no
        try
            if value - value is 0 then
                set cce_finite_ok to yes
            end
        catch cce_finite_error
            set cce_finite_ok to no
        end
        give back cce_finite_ok
    end

    set _cce_bounded_integer to to(value, label, maximum)
        set cce_bounded to _cce_integer(value, label)
        if cce_bounded > maximum then
            give back _cce_fail(label + " is too large")
        end
        give back cce_bounded
    end

    set _cce_safe_length to to(value, label)
        set cce_safe_len to nothing
        try
            set cce_safe_len to length(value)
        catch cce_safe_len_error
            give back _cce_fail(label + " could not be measured")
        end
        if not _cce_is_finite_number(cce_safe_len) then
            give back _cce_fail(label + " could not be measured")
        end
        if cce_safe_len < 0 then
            give back _cce_fail(label + " could not be measured")
        end
        if cce_safe_len is not math.floor(cce_safe_len) then
            give back _cce_fail(label + " could not be measured")
        end
        give back cce_safe_len + 0
    end

    set _cce_safe_lowercase_trim to to(value, label)
        set cce_slt_result to nothing
        try
            set cce_slt_result to lowercase(trim(value))
        catch cce_slt_error
            give back _cce_fail(label + " could not be normalized")
        end
        if not is_text(cce_slt_result) then
            give back _cce_fail(label + " could not be normalized")
        end
        give back cce_slt_result
    end

    set _cce_safe_slice to to(value, start, count, label)
        set cce_ss_result to nothing
        try
            set cce_ss_result to text.slice(value, start, count)
        catch cce_ss_error
            give back _cce_fail(label + " could not be sliced")
        end
        if not is_text(cce_ss_result) then
            give back _cce_fail(label + " could not be sliced")
        end
        give back cce_ss_result
    end

    set _cce_safe_uppercase to to(value, label)
        set cce_su_result to nothing
        try
            set cce_su_result to uppercase(value)
        catch cce_su_error
            give back _cce_fail(label + " could not be normalized")
        end
        if not is_text(cce_su_result) then
            give back _cce_fail(label + " could not be normalized")
        end
        give back cce_su_result
    end

    set _cce_text_utf8 to to(value, label)
        // Ordinary bounded whole-text conversion for byte-oriented APIs
        // (equal_bytes/equal_text text inputs, zero_pad, hex_encode). The
        // code-point cap is checked before conversion and the encoded-byte cap
        // immediately after, bounding the intermediate to at most 4x the
        // code-point cap. ASCII-only text has a fixed one-byte representation;
        // non-ASCII conversion is content-dependent and is outside the
        // constant-time contract, so timing-sensitive callers must pass
        // pre-encoded byte lists instead.
        set cce_text_length to _cce_safe_length(value, label)
        if cce_text_length > CCE_MAX_INPUT_LENGTH then
            give back _cce_fail(label + " must be at most " + to_text(CCE_MAX_INPUT_LENGTH) + " characters")
        end
        set cce_text_bytes to nothing
        try
            set cce_text_bytes to bytes.from_text(value)
        catch cce_text_error
            // Host conversion failures (for example a lone surrogate
            // supplied across a host boundary) must not escape as a
            // bare host error outside the package fail-closed prefix.
            give back _cce_fail(label + " could not be converted to UTF-8 bytes")
        end
        if not is_list(cce_text_bytes) then
            give back _cce_fail(label + " could not be converted to UTF-8 bytes")
        end
        set cce_text_bytes_length to _cce_safe_length(cce_text_bytes, label)
        if cce_text_bytes_length > CCE_MAX_INPUT_BYTES then
            give back _cce_fail(label + " must be at most " + to_text(CCE_MAX_INPUT_BYTES) + " UTF-8 bytes")
        end
        set cce_text_result to []
        set cce_text_index to 0
        while cce_text_index < cce_text_bytes_length
            set cce_text_byte to cce_text_bytes[cce_text_index]
            if not _cce_is_byte(cce_text_byte) then
                give back _cce_fail(label + " could not be converted to UTF-8 bytes")
            end
            append("cce_text_result", math.floor(cce_text_byte) + 0)
            set cce_text_index to cce_text_index + 1
        end
        give back cce_text_result
    end

    set _cce_bytes to to(value, label)
        if is_text(value) then
            give back _cce_text_utf8(value, label)
        end
        if not is_list(value) then
            give back _cce_fail(label + " must be text or a list of byte values")
        end
        set cce_byte_count to _cce_safe_length(value, label)
        if cce_byte_count > CCE_MAX_INPUT_BYTES then
            give back _cce_fail(label + " must contain at most " + to_text(CCE_MAX_INPUT_BYTES) + " byte values")
        end
        // Scan every element before rejecting malformed input so rejection
        // does not short-circuit on the first malformed element. This
        // validation pass is not constant-time: per-element checks branch on
        // element type/value, so malformed-input timing is not a secrecy
        // guarantee.
        set cce_valid to yes
        set cce_index to 0
        while cce_index < cce_byte_count
            if not _cce_is_byte(value[cce_index]) then
                set cce_valid to no
            end
            set cce_index to cce_index + 1
        end
        if not cce_valid then
            give back _cce_fail(label + " contains a value that is not a byte")
        end
        set cce_result to []
        set cce_index to 0
        while cce_index < cce_byte_count
            // Canonicalize accepted whole-number floats and negative zero
            // so internal byte lists never carry -0 or fractional-typed 0.
            append("cce_result", math.floor(value[cce_index]) + 0)
            set cce_index to cce_index + 1
        end
        give back cce_result
    end

    set _cce_compare_normalized to to(cce_left, cce_right)
        set cce_left_length to length(cce_left)
        set cce_right_length to length(cce_right)
        set cce_length_delta to cce_left_length - cce_right_length
        // Fold the length difference into the same accumulator used for byte
        // differences so neither mismatched lengths nor mismatched bytes exit
        // the loop early. Lengths themselves are not secret: the loop count and
        // input validation can reveal them.
        set cce_difference to cce_length_delta * cce_length_delta
        set cce_longest to cce_left_length
        if cce_right_length > cce_longest then
            set cce_longest to cce_right_length
        end
        set cce_index to 0
        while cce_index < cce_longest
            set cce_a to 0
            set cce_b to 0
            if cce_index < cce_left_length then
                set cce_a to cce_left[cce_index]
            end
            if cce_index < cce_right_length then
                set cce_b to cce_right[cce_index]
            end
            set cce_byte_delta to cce_a - cce_b
            set cce_difference to cce_difference + cce_byte_delta * cce_byte_delta
            set cce_index to cce_index + 1
        end
        if cce_difference is 0 then
            give back yes
        end
        give back no
    end

    set _cce_compare to to(first, second)
        set cce_left to _cce_bytes(first, "first value")
        if not is_list(cce_left) then
            give back cce_left
        end
        set cce_right to _cce_bytes(second, "second value")
        if not is_list(cce_right) then
            give back cce_right
        end
        give back _cce_compare_normalized(cce_left, cce_right)
    end

    set _cce_impl_equal_bytes to to(first, second)
        give back _cce_compare(first, second)
    end

    set _cce_impl_equal_text to to(first, second)
        if not is_text(first) then
            give back _cce_fail("first value must be text")
        end
        if not is_text(second) then
            give back _cce_fail("second value must be text")
        end
        // ASCII-only text stays on the constant-time contract through the
        // bounded conversion below. Non-ASCII text is accepted for
        // correctness but its UTF-8 conversion is content-dependent and not
        // constant-time; pre-encode non-ASCII secrets and use equal_bytes.
        give back _cce_compare(first, second)
    end

    set _cce_zero_bytes to to(count)
        set cce_zero_count to _cce_bounded_integer(count, "zero byte count", CCE_MAX_PADDING)
        if cce_zero_count <= 0 then
            give back []
        end
        set cce_zeros to []
        set cce_block to [0]
        set cce_left to cce_zero_count
        while cce_left > 0
            if cce_left % 2 is 1 then
                set cce_zeros to chain(cce_zeros, cce_block)
            end
            set cce_left to math.floor(cce_left / 2)
            if cce_left > 0 then
                set cce_block to chain(cce_block, cce_block)
            end
        end
        give back cce_zeros
    end

    set _cce_impl_zero_pad to to(value, target_length, side)
        // Validate all scalar arguments before converting/copying the value
        // so invalid scalar arguments fail closed with consistent precedence
        // and bounded work.
        if target_length is nothing then
            give back _cce_fail("target length is required")
        end
        set cce_target to _cce_bounded_integer(target_length, "target length", CCE_MAX_PADDING)
        set cce_side to "left"
        if side is not nothing then
            if not is_text(side) then
                give back _cce_fail("padding side must be text")
            end
            set cce_side_length to _cce_safe_length(side, "padding side")
            if cce_side_length > 16 then
                give back _cce_fail("padding side must be left or right")
            end
            set cce_side to _cce_safe_lowercase_trim(side, "padding side")
            if cce_side is not "left" and cce_side is not "right" then
                give back _cce_fail("padding side must be left or right")
            end
        end
        set cce_data to _cce_bytes(value, "value")
        set cce_size to _cce_safe_length(cce_data, "value")
        if cce_target < cce_size then
            give back _cce_fail("target length must be at least the input length")
        end
        set cce_padding to _cce_zero_bytes(cce_target - cce_size)
        if cce_side is "right" then
            give back chain(cce_data, cce_padding)
        end
        give back chain(cce_padding, cce_data)
    end

    set _cce_repeat to to(value, count)
        if not is_text(value) then
            give back _cce_fail("repeat value must be text")
        end
        set cce_repeat_count to _cce_bounded_integer(count, "repeat count", CCE_MAX_OUTPUT_LENGTH)
        set cce_repeat_unit to _cce_safe_length(value, "repeat value")
        if cce_repeat_unit > CCE_MAX_OUTPUT_LENGTH then
            give back _cce_fail("repeat value is too long")
        end
        if cce_repeat_count <= 0 or cce_repeat_unit is 0 then
            give back ""
        end
        // Check amplification with division before building any buffer.
        if cce_repeat_count > math.floor(CCE_MAX_OUTPUT_LENGTH / cce_repeat_unit) then
            give back _cce_fail("repeated text length is too large")
        end
        set cce_repeat_result to nothing
        try
            set cce_pieces to []
            set cce_block to value
            set cce_left to cce_repeat_count
            while cce_left > 0
                if cce_left % 2 is 1 then
                    set cce_pieces to push(cce_pieces, cce_block)
                end
                set cce_left to math.floor(cce_left / 2)
                if cce_left > 0 then
                    set cce_block to cce_block + cce_block
                end
            end
            set cce_repeat_result to text.join(cce_pieces, "")
        catch cce_repeat_error
            set cce_repeat_result to nothing
        end
        if not is_text(cce_repeat_result) then
            give back _cce_fail("repeated text could not be built")
        end
        give back cce_repeat_result
    end

    set _cce_mask_settings to to(options, suffix)
        set cce_prefix to 4
        set cce_suffix to 4
        set cce_mask to "*"
        if is_record(options) then
            if suffix is not nothing then
                give back _cce_fail("mask options record must not be combined with a suffix argument")
            end
            // Bounded fixed-schema admission: probe only the four
            // allowlisted field names through collections.field, then
            // compare the record against a same-shape record built from
            // those already-fetched value references. Reference equality
            // is identity-fast and does not recurse into nested/amplified
            // payloads. Any extra key (including a hostile record with
            // millions of fields) makes the shapes differ and fails
            // closed without enumerating or materializing record keys.
            set cce_option_candidates to ["keep", "prefix", "suffix", "mask"]
            set cce_option_probe_names to []
            set cce_option_probe_values to []
            for each cce_option_candidate in cce_option_candidates
                set cce_option_probe_found to no
                set cce_option_probe_value to nothing
                try
                    set cce_option_probe_value to collections.field(options, cce_option_candidate)
                    set cce_option_probe_found to yes
                catch cce_option_probe_error
                    set cce_option_probe_found to no
                end
                if cce_option_probe_found then
                    set cce_option_probe_names to push(cce_option_probe_names, cce_option_candidate)
                    set cce_option_probe_values to push(cce_option_probe_values, cce_option_probe_value)
                end
            end
            set cce_option_exact to collections.namedtuple(cce_option_probe_names, cce_option_probe_values)
            if options is not cce_option_exact then
                give back _cce_fail("unknown mask option")
            end
            set cce_option_seen to cce_option_probe_names
            if "keep" is in cce_option_seen then
                if "prefix" is in cce_option_seen or "suffix" is in cce_option_seen then
                    give back _cce_fail("keep cannot be combined with prefix or suffix")
                end
                set cce_prefix to _cce_bounded_integer(collections.field(options, "keep"), "keep", CCE_MAX_INPUT_LENGTH)
                set cce_suffix to cce_prefix
            end
            if "prefix" is in cce_option_seen then
                set cce_prefix to _cce_bounded_integer(collections.field(options, "prefix"), "prefix", CCE_MAX_INPUT_LENGTH)
            end
            if "suffix" is in cce_option_seen then
                set cce_suffix to _cce_bounded_integer(collections.field(options, "suffix"), "suffix", CCE_MAX_INPUT_LENGTH)
            end
            if "mask" is in cce_option_seen then
                set cce_option_mask to collections.field(options, "mask")
                if not is_text(cce_option_mask) then
                    give back _cce_fail("mask must be text")
                end
                set cce_option_mask_length to _cce_safe_length(cce_option_mask, "mask")
                if cce_option_mask_length is 0 then
                    give back _cce_fail("mask must not be empty")
                end
                if cce_option_mask_length > CCE_MAX_MASK_LENGTH then
                    give back _cce_fail("mask is too long")
                end
                set cce_mask to cce_option_mask
            end
            give back {prefix: cce_prefix, suffix: cce_suffix, mask: cce_mask}
        end
        if options is not nothing then
            set cce_prefix to _cce_bounded_integer(options, "keep", CCE_MAX_INPUT_LENGTH)
            set cce_suffix to cce_prefix
        end
        if suffix is not nothing then
            set cce_suffix to _cce_bounded_integer(suffix, "suffix", CCE_MAX_INPUT_LENGTH)
        end
        give back {prefix: cce_prefix, suffix: cce_suffix, mask: cce_mask}
    end

    set _cce_impl_mask_secret to to(secret, keep, suffix)
        if not is_text(secret) then
            give back _cce_fail("secret must be text")
        end
        // mask_secret is code-point bounded only; the UTF-8 byte cap does
        // not apply because masking never converts the secret to bytes.
        set cce_secret_length to _cce_safe_length(secret, "secret")
        if cce_secret_length > CCE_MAX_INPUT_LENGTH then
            give back _cce_fail("secret must be at most " + to_text(CCE_MAX_INPUT_LENGTH) + " characters")
        end
        set cce_settings to _cce_mask_settings(keep, suffix)
        set cce_prefix to cce_settings.prefix
        set cce_suffix to cce_settings.suffix
        set cce_mask to cce_settings.mask
        if cce_secret_length is 0 then
            give back ""
        end
        set cce_mask_length to _cce_safe_length(cce_mask, "mask")
        // Compare without adding prefix and suffix, avoiding unsafe large sums.
        if cce_prefix >= cce_secret_length or cce_suffix >= cce_secret_length - cce_prefix then
            // Full masking multiplies secret code points by mask length.
            if cce_mask_length > math.floor(CCE_MAX_OUTPUT_LENGTH / cce_secret_length) then
                give back _cce_fail("masked output is too large")
            end
            give back _cce_repeat(cce_mask, cce_secret_length)
        end
        set cce_hidden to cce_secret_length - cce_prefix - cce_suffix
        set cce_visible to cce_prefix + cce_suffix
        if cce_visible > CCE_MAX_OUTPUT_LENGTH then
            give back _cce_fail("masked output is too large")
        end
        // Check visible + hidden * mask length without multiplying first.
        if cce_hidden > math.floor((CCE_MAX_OUTPUT_LENGTH - cce_visible) / cce_mask_length) then
            give back _cce_fail("masked output is too large")
        end
        // Codepoint-based contract: boundaries split by text.length/slice.
        set cce_head to _cce_safe_slice(secret, 0, cce_prefix, "secret")
        set cce_tail to _cce_safe_slice(secret, cce_secret_length - cce_suffix, cce_suffix, "secret")
        set cce_masked_middle to _cce_repeat(cce_mask, cce_hidden)
        set cce_masked_result to nothing
        try
            set cce_masked_result to cce_head + cce_masked_middle + cce_tail
        catch cce_masked_error
            set cce_masked_result to nothing
        end
        if not is_text(cce_masked_result) then
            give back _cce_fail("masked text could not be assembled")
        end
        give back cce_masked_result
    end

    set _cce_impl_hex_encode to to(value, style)
        // Validate style before touching or encoding the value so invalid
        // style plus maximal input does no unnecessary allocation/work.
        set cce_upper to no
        if style is nothing or style is no then
            set cce_upper to no
        else
            if style is yes then
                set cce_upper to yes
            else
                if not is_text(style) then
                    give back _cce_fail("hex style must be text, yes, no, or nothing")
                end
                set cce_style_length to _cce_safe_length(style, "hex style")
                if cce_style_length > 32 then
                    give back _cce_fail("hex style is too long")
                end
                set cce_style to _cce_safe_lowercase_trim(style, "hex style")
                if cce_style is "upper" or cce_style is "uppercase" then
                    set cce_upper to yes
                else
                    if cce_style is "lower" or cce_style is "lowercase" then
                        set cce_upper to no
                    else
                        // Do not reflect caller-controlled style text into
                        // logs/errors.
                        give back _cce_fail("unknown hex style")
                    end
                end
            end
        end
        set cce_data to _cce_bytes(value, "value")
        set cce_encoded to nothing
        try
            set cce_encoded to hex.encode(cce_data)
        catch cce_hex_error
            give back _cce_fail("value could not be hex encoded")
        end
        if not is_text(cce_encoded) then
            give back _cce_fail("value could not be hex encoded")
        end
        if _cce_safe_length(cce_encoded, "hex output") > CCE_MAX_HEX_OUTPUT_LENGTH then
            give back _cce_fail("hex output is too large")
        end
        if cce_upper then
            give back _cce_safe_uppercase(cce_encoded, "hex output")
        end
        give back cce_encoded
    end

    // Eager module-load runtime table: every implementation closure is
    // created at module load time and referenced here directly, so no public
    // call can race lazy initialization or observe a partially-built table.
    set cce_runtime to {
        equal_bytes: _cce_impl_equal_bytes,
        equal_text: _cce_impl_equal_text,
        zero_pad: _cce_impl_zero_pad,
        mask_secret: _cce_impl_mask_secret,
        hex_encode: _cce_impl_hex_encode
    }

    to equal_bytes(first, second)
        set cce_call_equal_bytes to cce_runtime.equal_bytes
        give back cce_call_equal_bytes(first, second)
    end

    to equal_text(first, second)
        set cce_call_equal_text to cce_runtime.equal_text
        give back cce_call_equal_text(first, second)
    end

    to zero_pad(value, target_length, side)
        set cce_call_zero_pad to cce_runtime.zero_pad
        give back cce_call_zero_pad(value, target_length, side)
    end

    to mask_secret(secret, keep, suffix)
        set cce_call_mask_secret to cce_runtime.mask_secret
        give back cce_call_mask_secret(secret, keep, suffix)
    end

    to hex_encode(value, style)
        set cce_call_hex_encode to cce_runtime.hex_encode
        give back cce_call_hex_encode(value, style)
    end

    export equal_bytes, equal_text, zero_pad, mask_secret, hex_encode
end
