module crypto_const_eq
    to _cce_fail(reason)
        set cce_ignored to to_number("crypto_const_eq: " + reason)
        give back cce_ignored
    end

    to _cce_is_byte(value)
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

    to _cce_integer(value, label)
        if not is_number(value) then
            _cce_fail(label + " must be a number")
        end
        if value is not math.floor(value) then
            _cce_fail(label + " must be a whole number")
        end
        if value < 0 then
            _cce_fail(label + " must not be negative")
        end
        give back value
    end

    to _cce_bytes(value, label)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _cce_fail(label + " must be text or a list of byte values")
        end
        set cce_result to []
        set cce_index to 0
        while cce_index < length(value)
            set cce_item to value[cce_index]
            if not _cce_is_byte(cce_item) then
                _cce_fail(label + " contains a value that is not a byte")
            end
            set cce_result to push(cce_result, cce_item)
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

    to equal_bytes(first, second)
        give back _cce_compare(first, second)
    end

    to equal_text(first, second)
        if not is_text(first) then
            _cce_fail("first value must be text")
        end
        if not is_text(second) then
            _cce_fail("second value must be text")
        end
        give back _cce_compare(first, second)
    end

    to zero_pad(value, target_length, side)
        set cce_data to _cce_bytes(value, "value")
        if target_length is nothing then
            _cce_fail("target length is required")
        end
        set cce_target to _cce_integer(target_length, "target length")
        set cce_size to length(cce_data)
        if cce_target < cce_size then
            _cce_fail("target length must be at least the input length")
        end
        set cce_side to "left"
        if side is not nothing then
            if not is_text(side) then
                _cce_fail("padding side must be text")
            end
            set cce_side to lowercase(trim(side))
            if cce_side is not "left" and cce_side is not "right" then
                _cce_fail("padding side must be left or right")
            end
        end
        set cce_padding to []
        set cce_index to 0
        while cce_index < cce_target - cce_size
            set cce_padding to push(cce_padding, 0)
            set cce_index to cce_index + 1
        end
        if cce_side is "right" then
            give back chain(cce_data, cce_padding)
        end
        give back chain(cce_padding, cce_data)
    end

    to _cce_repeat(value, count)
        set cce_repeated to ""
        set cce_index to 0
        while cce_index < count
            set cce_repeated to cce_repeated + value
            set cce_index to cce_index + 1
        end
        give back cce_repeated
    end

    to _cce_mask_settings(options, suffix)
        set cce_prefix to 4
        set cce_suffix to 4
        set cce_mask to "*"
        if is_record(options) then
            if "keep" is in keys(options) then
                set cce_prefix to _cce_integer(options.keep, "keep")
                set cce_suffix to cce_prefix
            end
            if "prefix" is in keys(options) then
                set cce_prefix to _cce_integer(options.prefix, "prefix")
            end
            if "suffix" is in keys(options) then
                set cce_suffix to _cce_integer(options.suffix, "suffix")
            end
            if "mask" is in keys(options) then
                if not is_text(options.mask) then
                    _cce_fail("mask must be text")
                end
                if length(options.mask) is 0 then
                    _cce_fail("mask must not be empty")
                end
                set cce_mask to options.mask
            end
            give back {prefix: cce_prefix, suffix: cce_suffix, mask: cce_mask}
        end
        if options is not nothing then
            set cce_prefix to _cce_integer(options, "keep")
            set cce_suffix to cce_prefix
        end
        if suffix is not nothing then
            set cce_suffix to _cce_integer(suffix, "suffix")
        end
        give back {prefix: cce_prefix, suffix: cce_suffix, mask: cce_mask}
    end

    to mask_secret(secret, keep, suffix)
        if not is_text(secret) then
            _cce_fail("secret must be text")
        end
        set cce_settings to _cce_mask_settings(keep, suffix)
        set cce_prefix to cce_settings.prefix
        set cce_suffix to cce_settings.suffix
        set cce_mask to cce_settings.mask
        if length(secret) is 0 then
            give back ""
        end
        if cce_prefix + cce_suffix >= length(secret) then
            give back _cce_repeat(cce_mask, length(secret))
        end
        set cce_hidden to length(secret) - cce_prefix - cce_suffix
        set cce_head to text.slice(secret, 0, cce_prefix)
        set cce_tail to text.slice(secret, length(secret) - cce_suffix, cce_suffix)
        give back cce_head + _cce_repeat(cce_mask, cce_hidden) + cce_tail
    end

    to hex_encode(value, style)
        set cce_data to _cce_bytes(value, "value")
        set cce_encoded to hex.encode(cce_data)
        if style is yes then
            give back uppercase(cce_encoded)
        end
        if is_text(style) then
            set cce_style to lowercase(trim(style))
            if cce_style is "upper" or cce_style is "uppercase" then
                give back uppercase(cce_encoded)
            end
        end
        give back cce_encoded
    end

    export all
end
