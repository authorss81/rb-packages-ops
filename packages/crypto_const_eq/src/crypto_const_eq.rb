// crypto_const_eq — constant-time byte/text equality and secret masking.
//
// Security contract:
//   * equal_bytes / equal_text compare contents without an early exit, but
//     input lengths are NOT secret: validation, conversion, and iteration
//     counts can reveal the lengths of either input.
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
//     conversion are linear and bounded by the documented caps; byte-list
//     validation scans the full list length in a fixed-length pass before
//     rejecting malformed elements, so the invalid position is not revealed by
//     loop exit. Malformed input never falls back to a sentinel value: the
//     abort helper uses collections.field({}, message), a documented runtime
//     failure for a missing record field, independent of assertion settings.
//   * Lazy module state is initialized once per loaded module instance by the
//     single-threaded Redblue runtime. Public APIs take no callbacks, so no
//     caller code can re-enter initialization; all entries use the same guard.
//     The published runtime table is immutable and holds no caller or request
//     data. Hosts that may invoke module functions concurrently must serialize
//     access around first initialization; no concurrent initialization is
//     claimed or supported.
module crypto_const_eq
    constant CCE_MAX_PADDING to 65536
    constant CCE_MAX_INPUT_LENGTH to 65536
    constant CCE_MAX_INPUT_BYTES to 65536
    constant CCE_MAX_OUTPUT_LENGTH to 65536
    constant CCE_MAX_HEX_OUTPUT_LENGTH to 131072
    constant CCE_MAX_MASK_LENGTH to 4096
    constant CCE_MAX_SAFE_INTEGER to 9007199254740991

    // Module-private closure table. All helpers and implementations are
    // nested inside equal_bytes below and stored here only, so no internal
    // function, runtime table, or constant is reachable through the import
    // namespace. Callers can only reach the documented public API.
    set cce_runtime to nothing

    to equal_bytes(first, second)
        if cce_runtime is not nothing then
            set cce_call_equal_bytes to cce_runtime.equal_bytes
            give back cce_call_equal_bytes(first, second)
        end
        to _cce_abort(message)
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

        to _cce_fail(reason)
            if not is_text(reason) then
                give back _cce_abort("crypto_const_eq: failure")
            end
            give back _cce_abort("crypto_const_eq: " + reason)
        end

        to _cce_is_byte(value)
            if not is_number(value) then
                give back no
            end
            // Reject NaN and infinities without depending on NaN comparisons.
            if value - value is not 0 then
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

        to _cce_integer(value, label)
            if not is_number(value) then
                give back _cce_fail(label + " must be a number")
            end
            if value - value is not 0 then
                give back _cce_fail(label + " must be finite")
            end
            if value is not math.floor(value) then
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
            give back math.floor(value) + 0
        end

        to _cce_bounded_integer(value, label, maximum)
            set cce_bounded to _cce_integer(value, label)
            if cce_bounded > maximum then
                give back _cce_fail(label + " is too large")
            end
            give back cce_bounded
        end

        to _cce_bytes(value, label)
            if is_text(value) then
                if length(value) > CCE_MAX_INPUT_LENGTH then
                    give back _cce_fail(label + " must be at most " + to_text(CCE_MAX_INPUT_LENGTH) + " characters")
                end
                // UTF-8 uses at least one byte per code point, so the
                // code-point cap already bounds conversion work. Conversion
                // may create an intermediate of at most 4x the code-point cap
                // (262,144 bytes); reject over-cap encoded results immediately
                // before any comparison, padding, or hex encoding allocation.
                set cce_text_bytes to nothing
                try
                    set cce_text_bytes to bytes.from_text(value)
                catch error
                    // Host conversion failures (for example a lone surrogate
                    // supplied across a host boundary) must not escape as a
                    // bare host error outside the package fail-closed prefix.
                    give back _cce_fail(label + " could not be converted to UTF-8 bytes")
                end
                if not is_list(cce_text_bytes) then
                    give back _cce_fail(label + " could not be converted to UTF-8 bytes")
                end
                if length(cce_text_bytes) > CCE_MAX_INPUT_BYTES then
                    give back _cce_fail(label + " must be at most " + to_text(CCE_MAX_INPUT_BYTES) + " UTF-8 bytes")
                end
                set cce_text_result to []
                set cce_text_index to 0
                while cce_text_index < length(cce_text_bytes)
                    set cce_text_byte to cce_text_bytes[cce_text_index]
                    if not _cce_is_byte(cce_text_byte) then
                        give back _cce_fail(label + " could not be converted to UTF-8 bytes")
                    end
                    append("cce_text_result", math.floor(cce_text_byte) + 0)
                    set cce_text_index to cce_text_index + 1
                end
                give back cce_text_result
            end
            if not is_list(value) then
                give back _cce_fail(label + " must be text or a list of byte values")
            end
            if length(value) > CCE_MAX_INPUT_LENGTH then
                give back _cce_fail(label + " must contain at most " + to_text(CCE_MAX_INPUT_LENGTH) + " byte values")
            end
            // Fixed-length validation pass: scan every element instead of
            // returning at the first malformed index, so validation work does
            // not reveal where a malformed byte sits.
            set cce_valid to yes
            set cce_index to 0
            while cce_index < length(value)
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
            while cce_index < length(value)
                // Canonicalize accepted whole-number floats and negative zero
                // so internal byte lists never carry -0 or fractional-typed 0.
                append("cce_result", math.floor(value[cce_index]) + 0)
                set cce_index to cce_index + 1
            end
            give back cce_result
        end

        to _cce_compare(first, second)
            set cce_left to _cce_bytes(first, "first value")
            set cce_right to _cce_bytes(second, "second value")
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

        to _cce_impl_equal_bytes(first, second)
            give back _cce_compare(first, second)
        end

        to _cce_impl_equal_text(first, second)
            if not is_text(first) then
                give back _cce_fail("first value must be text")
            end
            if not is_text(second) then
                give back _cce_fail("second value must be text")
            end
            give back _cce_compare(first, second)
        end

        to _cce_zero_bytes(count)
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

        to _cce_impl_zero_pad(value, target_length, side)
            set cce_data to _cce_bytes(value, "value")
            if target_length is nothing then
                give back _cce_fail("target length is required")
            end
            set cce_target to _cce_bounded_integer(target_length, "target length", CCE_MAX_PADDING)
            set cce_size to length(cce_data)
            if cce_target < cce_size then
                give back _cce_fail("target length must be at least the input length")
            end
            set cce_side to "left"
            if side is not nothing then
                if not is_text(side) then
                    give back _cce_fail("padding side must be text")
                end
                if length(side) > 16 then
                    give back _cce_fail("padding side must be left or right")
                end
                set cce_side to lowercase(trim(side))
                if cce_side is not "left" and cce_side is not "right" then
                    give back _cce_fail("padding side must be left or right")
                end
            end
            set cce_padding to _cce_zero_bytes(cce_target - cce_size)
            if cce_side is "right" then
                give back chain(cce_data, cce_padding)
            end
            give back chain(cce_padding, cce_data)
        end

        to _cce_repeat(value, count)
            if not is_text(value) then
                give back _cce_fail("repeat value must be text")
            end
            set cce_repeat_count to _cce_bounded_integer(count, "repeat count", CCE_MAX_OUTPUT_LENGTH)
            set cce_repeat_unit to length(value)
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
            give back text.join(cce_pieces, "")
        end

        to _cce_mask_settings(options, suffix)
            set cce_prefix to 4
            set cce_suffix to 4
            set cce_mask to "*"
            if is_record(options) then
                if suffix is not nothing then
                    give back _cce_fail("mask options record must not be combined with a suffix argument")
                end
                // Validate the exact allowlisted key set by inspecting key
                // names only, never by structural equality on caller values:
                // structural equality could recurse into arbitrary/deeply
                // nested or amplified values before bounded scalar validation
                // runs. Records over the four-key cardinality fail before any
                // value is read, and unknown/non-text/duplicate keys fail
                // without echoing untrusted key names. Values are fetched only
                // for allowlisted keys and validated individually below.
                set cce_option_candidates to ["keep", "prefix", "suffix", "mask"]
                set cce_option_names to keys(options)
                if length(cce_option_names) > 4 then
                    give back _cce_fail("unknown mask option")
                end
                set cce_option_seen to []
                set cce_option_index to 0
                while cce_option_index < length(cce_option_names)
                    set cce_option_name to cce_option_names[cce_option_index]
                    if not is_text(cce_option_name) then
                        give back _cce_fail("unknown mask option")
                    end
                    if not (cce_option_name is in cce_option_candidates) then
                        give back _cce_fail("unknown mask option")
                    end
                    if cce_option_name is in cce_option_seen then
                        give back _cce_fail("unknown mask option")
                    end
                    set cce_option_seen to push(cce_option_seen, cce_option_name)
                    set cce_option_index to cce_option_index + 1
                end
                if "keep" is in cce_option_seen then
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
                    if length(cce_option_mask) is 0 then
                        give back _cce_fail("mask must not be empty")
                    end
                    if length(cce_option_mask) > CCE_MAX_MASK_LENGTH then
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

        to _cce_impl_mask_secret(secret, keep, suffix)
            if not is_text(secret) then
                give back _cce_fail("secret must be text")
            end
            // mask_secret is code-point bounded only; the UTF-8 byte cap does
            // not apply because masking never converts the secret to bytes.
            set cce_secret_length to length(secret)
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
            set cce_mask_length to length(cce_mask)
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
            set cce_head to text.slice(secret, 0, cce_prefix)
            set cce_tail to text.slice(secret, cce_secret_length - cce_suffix, cce_suffix)
            give back cce_head + _cce_repeat(cce_mask, cce_hidden) + cce_tail
        end

        to _cce_impl_hex_encode(value, style)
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
                    if length(style) > 32 then
                        give back _cce_fail("hex style is too long")
                    end
                    set cce_style to lowercase(trim(style))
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
            set cce_encoded to hex.encode(cce_data)
            if length(cce_encoded) > CCE_MAX_HEX_OUTPUT_LENGTH then
                give back _cce_fail("hex output is too large")
            end
            if cce_upper then
                give back uppercase(cce_encoded)
            end
            give back cce_encoded
        end

        set cce_runtime to {
            equal_bytes: _cce_impl_equal_bytes,
            equal_text: _cce_impl_equal_text,
            zero_pad: _cce_impl_zero_pad,
            mask_secret: _cce_impl_mask_secret,
            hex_encode: _cce_impl_hex_encode
        }
        set cce_call_equal_bytes to cce_runtime.equal_bytes
        give back cce_call_equal_bytes(first, second)
    end

    to equal_text(first, second)
        if cce_runtime is nothing then
            set cce_bootstrap to equal_bytes([], [])
        end
        set cce_call_equal_text to cce_runtime.equal_text
        give back cce_call_equal_text(first, second)
    end

    to zero_pad(value, target_length, side)
        if cce_runtime is nothing then
            set cce_bootstrap to equal_bytes([], [])
        end
        set cce_call_zero_pad to cce_runtime.zero_pad
        give back cce_call_zero_pad(value, target_length, side)
    end

    to mask_secret(secret, keep, suffix)
        if cce_runtime is nothing then
            set cce_bootstrap to equal_bytes([], [])
        end
        set cce_call_mask_secret to cce_runtime.mask_secret
        give back cce_call_mask_secret(secret, keep, suffix)
    end

    to hex_encode(value, style)
        if cce_runtime is nothing then
            set cce_bootstrap to equal_bytes([], [])
        end
        set cce_call_hex_encode to cce_runtime.hex_encode
        give back cce_call_hex_encode(value, style)
    end

    export equal_bytes, equal_text, zero_pad, mask_secret, hex_encode
end
