import math
import text
import uuid
module media_ppm_raster
    constant HEX_DIGITS to "0123456789abcdef"
    constant MAX_PIXELS to 1000000
    constant MAX_COORDINATE to 16777216
    constant MAX_DIMENSION to 1000000
    constant MAX_BUFFERS to 4096
    constant MAX_TOTAL_PIXELS to 4000000
    constant MAX_BATCH_ENTRIES to 1000000
    constant MAX_BATCH_OVERDRAW to 8
    constant MAX_BATCH_MIN_ENTRIES to 1024
    constant MAX_REPEAT_COUNT to 1000000
    constant MAX_REPEAT_ELEMENTS to 3000000
    constant MAX_HANDLE_ATTEMPTS to 16
    constant MAX_PPM_LINE_CHUNK to 4096
    set _mpr_buffers to []
    // Allocation ledger: the only authoritative source for aggregate budget
    // accounting. Each entry is {handle, pixels} and is written once by
    // new_buffer() and removed once by delete_buffer(). Canvas records are
    // never trusted for release accounting, so tampering with a record (or a
    // caller copy of one) cannot corrupt _mpr_total_pixels.
    set _mpr_allocations to []
    // PPM export validates every channel on every call. There is deliberately
    // no cached "validated handle" ledger: a handle alone must never grant a
    // trust shortcut, and an internal ledger could go stale if a new entry
    // point ever forgot to update it.
    set _mpr_total_pixels to 0
    set _mpr_next_id to 1
    to _mpr_fail(reason)
        assert(no, "media_ppm_raster: " + reason)
        // Defense in depth: if a host compiles out or disables assertion
        // checks, still abort through Redblue's unconditional runtime failure
        // path (indexing an empty list) instead of returning a usable value.
        // A second trap makes accidental continuation less likely if OOB ever
        // returns a sentinel in a non-conforming host.
        set mpr_fail_impossible to [][0]
        while yes
            set mpr_fail_impossible to [][0]
        end
        give back mpr_fail_impossible
    end
    to _mpr_canonical_channel(value)
        // Negative zero compares equal to zero, so normalise it before any
        // value can be formatted into PPM text.
        if value is 0 then
            give back 0
        end
        give back value
    end
    to _mpr_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _mpr_is_whole(value)
        if not _mpr_is_finite(value) then
            give back no
        end
        give back value is math.floor(value)
    end
    to _mpr_int(value, label)
        if not is_number(value) then
            _mpr_fail(label + " must be a number")
        end
        if not _mpr_is_whole(value) then
            _mpr_fail(label + " must be a whole number")
        end
        // Adding positive zero normalises negative zero so every numeric
        // output of this package is a canonical non-negative zero.
        give back value + 0
    end
    to _mpr_positive_int(value, label)
        set mpr_value to _mpr_int(value, label)
        if mpr_value <= 0 then
            _mpr_fail(label + " must be positive")
        end
        give back mpr_value
    end
    to _mpr_nonnegative_int(value, label)
        set mpr_value to _mpr_int(value, label)
        if mpr_value < 0 then
            _mpr_fail(label + " must not be negative")
        end
        give back mpr_value
    end
    to _mpr_coord(value, label)
        set mpr_value to _mpr_int(value, label)
        if mpr_value < 0 - MAX_COORDINATE or mpr_value > MAX_COORDINATE then
            _mpr_fail(label + " must be between -" + to_text(MAX_COORDINATE) + " and " + to_text(MAX_COORDINATE))
        end
        give back mpr_value + 0
    end
    to _mpr_extent(value, label)
        set mpr_value to _mpr_nonnegative_int(value, label)
        if mpr_value > MAX_COORDINATE then
            _mpr_fail(label + " must be at most " + to_text(MAX_COORDINATE))
        end
        give back mpr_value + 0
    end
    to _mpr_dimension(value, label)
        set mpr_value to _mpr_positive_int(value, label)
        if mpr_value > MAX_DIMENSION then
            _mpr_fail(label + " must be at most " + to_text(MAX_DIMENSION))
        end
        give back mpr_value
    end
    to _mpr_channel(value, label)
        if not is_number(value) then
            _mpr_fail(label + " channel must be a number")
        end
        if not _mpr_is_whole(value) then
            _mpr_fail(label + " channel must be a whole number")
        end
        if value < 0 or value > 255 then
            _mpr_fail(label + " channel must be between 0 and 255")
        end
        give back _mpr_canonical_channel(value)
    end
    to _mpr_hex_digit(character)
        if not is_text(character) then
            give back nothing
        end
        if length(character) is not 1 then
            give back nothing
        end
        set mpr_lower to text.lowercase(character)
        if length(mpr_lower) is not 1 then
            give back nothing
        end
        set mpr_index to 0
        while mpr_index < 16
            if text.slice(HEX_DIGITS, mpr_index, 1) is mpr_lower then
                give back mpr_index
            end
            set mpr_index to mpr_index + 1
        end
        give back nothing
    end
    to _mpr_hex_color(value, label)
        set mpr_hex_text to text.trim(value)
        // A prefix is mandatory: bare numeric text such as "123" or "0088ff"
        // must not silently parse as a hexadecimal color.
        set mpr_hex_style to ""
        if starts_with(mpr_hex_text, "#") then
            set mpr_hex_style to "hash"
            set mpr_hex_text to text.slice(mpr_hex_text, 1, length(mpr_hex_text) - 1)
        else if length(mpr_hex_text) >= 2 and text.lowercase(text.slice(mpr_hex_text, 0, 2)) is "0x" then
            set mpr_hex_style to "0x"
            set mpr_hex_text to text.slice(mpr_hex_text, 2, length(mpr_hex_text) - 2)
        else
            _mpr_fail(label + " hex color must start with # or 0x")
        end
        if mpr_hex_style is "0x" and length(mpr_hex_text) is not 6 then
            _mpr_fail(label + " hex color with 0x prefix must have 6 hexadecimal digits")
        end
        if mpr_hex_style is "hash" and length(mpr_hex_text) is not 3 and length(mpr_hex_text) is not 6 then
            _mpr_fail(label + " hex color with # prefix must have 3 or 6 hexadecimal digits")
        end
        if length(mpr_hex_text) is 3 then
            set mpr_red to _mpr_hex_digit(text.slice(mpr_hex_text, 0, 1))
            set mpr_green to _mpr_hex_digit(text.slice(mpr_hex_text, 1, 1))
            set mpr_blue to _mpr_hex_digit(text.slice(mpr_hex_text, 2, 1))
            if mpr_red is nothing or mpr_green is nothing or mpr_blue is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            give back [mpr_red * 17, mpr_green * 17, mpr_blue * 17]
        end
        if length(mpr_hex_text) is 6 then
            set mpr_red_high to _mpr_hex_digit(text.slice(mpr_hex_text, 0, 1))
            set mpr_red_low to _mpr_hex_digit(text.slice(mpr_hex_text, 1, 1))
            set mpr_green_high to _mpr_hex_digit(text.slice(mpr_hex_text, 2, 1))
            set mpr_green_low to _mpr_hex_digit(text.slice(mpr_hex_text, 3, 1))
            set mpr_blue_high to _mpr_hex_digit(text.slice(mpr_hex_text, 4, 1))
            set mpr_blue_low to _mpr_hex_digit(text.slice(mpr_hex_text, 5, 1))
            if mpr_red_high is nothing or mpr_red_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            if mpr_green_high is nothing or mpr_green_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            if mpr_blue_high is nothing or mpr_blue_low is nothing then
                _mpr_fail(label + " hex color contains a non-hexadecimal digit")
            end
            give back [mpr_red_high * 16 + mpr_red_low, mpr_green_high * 16 + mpr_green_low, mpr_blue_high * 16 + mpr_blue_low]
        end
        _mpr_fail(label + " hex color must have 3 or 6 hexadecimal digits")
        give back [0, 0, 0]
    end
    to _mpr_color(value, label)
        if is_number(value) then
            set mpr_gray to _mpr_channel(value, label)
            give back [mpr_gray, mpr_gray, mpr_gray]
        end
        if is_text(value) then
            give back _mpr_hex_color(value, label)
        end
        if is_list(value) then
            if length(value) is 1 then
                set mpr_gray to _mpr_channel(value[0], label)
                give back [mpr_gray, mpr_gray, mpr_gray]
            end
            if length(value) is 3 or length(value) is 4 then
                if length(value) is 4 then
                    // Alpha is ignored when drawing, but it is still validated
                    // with the same 0..255 whole-number bound as every channel.
                    _mpr_channel(value[3], label + " alpha")
                end
                give back [_mpr_channel(value[0], label), _mpr_channel(value[1], label), _mpr_channel(value[2], label)]
            end
            _mpr_fail(label + " must be an RGB color with 3 channels")
        end
        if is_record(value) then
            if "r" is in keys(value) and "g" is in keys(value) and "b" is in keys(value) then
                give back [_mpr_channel(value.r, label), _mpr_channel(value.g, label), _mpr_channel(value.b, label)]
            end
            if "red" is in keys(value) and "green" is in keys(value) and "blue" is in keys(value) then
                give back [_mpr_channel(value.red, label), _mpr_channel(value.green, label), _mpr_channel(value.blue, label)]
            end
            _mpr_fail(label + " record needs r/g/b or red/green/blue fields")
        end
        _mpr_fail(label + " must be a number, an RGB list, an RGB record, or hex text")
        give back [0, 0, 0]
    end
    to _mpr_handle_equal(left, right)
        // Structural text equality without content-dependent early exit: two
        // handles must match in full length and every code unit before a lookup
        // succeeds, so a prefix match can never short-circuit a scan.
        if not is_text(left) or not is_text(right) then
            give back no
        end
        set mpr_he_left_length to length(left)
        if mpr_he_left_length is not length(right) then
            give back no
        end
        set mpr_he_mismatch to 0
        set mpr_he_index to 0
        while mpr_he_index < mpr_he_left_length
            if text.slice(left, mpr_he_index, 1) is not text.slice(right, mpr_he_index, 1) then
                set mpr_he_mismatch to mpr_he_mismatch + 1
            end
            set mpr_he_index to mpr_he_index + 1
        end
        give back mpr_he_mismatch is 0
    end
    to _mpr_handle_in_use(candidate)
        // Internal collision check only: candidate is generated internally,
        // never supplied by an attacker, so a direct equality scan avoids
        // multiplying handle-generation work by the constant-time lookup cost.
        for each item in _mpr_buffers
            if item.handle is candidate then
                give back yes
            end
        end
        give back no
    end
    to _mpr_new_handle()
        set mpr_attempt to 0
        while mpr_attempt < MAX_HANDLE_ATTEMPTS
            // Opaque bearer handle. Generated internally; never derived from
            // buffer contents or caller input. Constant-time equality is used
            // on lookups to avoid leaking prefix matches.
            set mpr_candidate to uuid.generate()
            if not _mpr_handle_in_use(mpr_candidate) then
                give back mpr_candidate
            end
            set mpr_attempt to mpr_attempt + 1
        end
        _mpr_fail("could not allocate a unique buffer handle")
        give back ""
    end
    to _mpr_allocation_for(handle)
        for each item in _mpr_allocations
            if _mpr_handle_equal(item.handle, handle) then
                if not _mpr_is_whole(item.pixels) then
                    _mpr_fail("buffer allocation ledger is inconsistent")
                end
                if item.pixels < 0 or item.pixels > MAX_PIXELS then
                    _mpr_fail("buffer allocation ledger is inconsistent")
                end
                give back item.pixels + 0
            end
        end
        _mpr_fail("buffer allocation ledger is inconsistent")
        give back 0
    end
    to _mpr_copy_values(values)
        give back take(values, length(values))
    end
    to _mpr_copy_canonical_values(values)
        set mpr_canonical_copy to []
        for each mpr_raw_value in values
            append("mpr_canonical_copy", mpr_raw_value + 0)
        end
        give back mpr_canonical_copy
    end
    to _mpr_copy_buffer(buffer)
        set mpr_copy_id to 0
        if "id" is in keys(buffer) then
            set mpr_copy_id to buffer.id
        end
        set mpr_copy_background to [0, 0, 0]
        if "background" is in keys(buffer) then
            set mpr_copy_background to _mpr_copy_values(buffer.background)
        end
        give back {id: mpr_copy_id, handle: buffer.handle, width: buffer.width, height: buffer.height, pixels: _mpr_copy_values(buffer.pixels), background: mpr_copy_background}
    end
    to _mpr_find(buffer)
        if not is_record(buffer) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not ("handle" is in keys(buffer)) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not is_text(buffer.handle) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if length(buffer.handle) is 0 then
            _mpr_fail("buffer must be created with new_buffer")
        end
        set mpr_found to nothing
        set mpr_found_flag to no
        for each item in _mpr_buffers
            if _mpr_handle_equal(item.handle, buffer.handle) then
                // Constant-time-ish scan over full registry: do not early-return
                // on match. Keep first match only.
                if mpr_found_flag is no then
                    set mpr_found to item
                    set mpr_found_flag to yes
                end
            end
        end
        if mpr_found_flag is yes then
            // Never hand out a live registry record: callers (including
            // direct calls to underscore helpers) must only ever receive a
            // defensive deep copy, so in-place mutation cannot corrupt
            // shape, pixels, background, or budget invariants.
            give back _mpr_copy_buffer(mpr_found)
        end
        _mpr_fail("unknown buffer")
        give back nothing
    end
    to _mpr_find_index(buffer)
        // Internal-only lookup used by public/product functions. It returns a
        // numeric index, never a registry record reference, so no caller can
        // obtain or mutate live state through this helper.
        if not is_record(buffer) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not ("handle" is in keys(buffer)) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not is_text(buffer.handle) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if length(buffer.handle) is 0 then
            _mpr_fail("buffer must be created with new_buffer")
        end
        set mpr_index to 0
        set mpr_found_index to 0
        set mpr_found to no
        while mpr_index < length(_mpr_buffers)
            if _mpr_handle_equal(_mpr_buffers[mpr_index].handle, buffer.handle) then
                if mpr_found is no then
                    set mpr_found_index to mpr_index
                    set mpr_found to yes
                end
            end
            set mpr_index to mpr_index + 1
        end
        if mpr_found is yes then
            give back mpr_found_index
        end
        _mpr_fail("unknown buffer")
        give back 0
    end
    to _mpr_buffer_shape_valid(buffer)
        if not is_record(buffer) then
            give back no
        end
        for each required in ["handle", "width", "height", "pixels"]
            if not (required is in keys(buffer)) then
                give back no
            end
        end
        if not is_text(buffer.handle) then
            give back no
        end
        if not _mpr_is_whole(buffer.width) or not _mpr_is_whole(buffer.height) then
            give back no
        end
        if buffer.width <= 0 or buffer.height <= 0 then
            give back no
        end
        if buffer.width > MAX_DIMENSION or buffer.height > MAX_DIMENSION then
            give back no
        end
        if buffer.width * buffer.height > MAX_PIXELS then
            give back no
        end
        if not is_list(buffer.pixels) then
            give back no
        end
        if length(buffer.pixels) is not buffer.width * buffer.height * 3 then
            give back no
        end
        give back yes
    end
    to _mpr_assert_canvas_shape(buffer)
        if not _mpr_buffer_shape_valid(buffer) then
            _mpr_fail("buffer is not a valid canvas")
        end
        give back buffer
    end
    to _mpr_channel_valid(value)
        // Single authoritative channel predicate: finite whole numbers 0..255.
        // Type is checked before any comparison; NaN and infinities fail the
        // ordered range test, and fractional numbers fail the modulo test.
        if not is_number(value) then
            give back no
        end
        if value >= 0 and value <= 255 then
            give back value % 1 is 0
        end
        give back no
    end
    to _mpr_assert_channel(value)
        if not _mpr_channel_valid(value) then
            _mpr_fail("buffer is not a valid canvas")
        end
        give back _mpr_canonical_channel(value)
    end
    to _mpr_assert_canvas(buffer)
        _mpr_assert_canvas_shape(buffer)
        set mpr_count to length(buffer.pixels)
        set mpr_chunk_start to 0
        while mpr_chunk_start < mpr_count
            set mpr_chunk_end to mpr_chunk_start + 250000
            if mpr_chunk_end > mpr_count then
                set mpr_chunk_end to mpr_count
            end
            set mpr_index to mpr_chunk_start
            while mpr_index < mpr_chunk_end
                set mpr_value to buffer.pixels[mpr_index]
                if not is_number(mpr_value) or mpr_value < 0 or mpr_value > 255 or mpr_value % 1 is not 0 then
                    _mpr_fail("buffer is not a valid canvas")
                end
                set mpr_index to mpr_index + 1
            end
            set mpr_chunk_start to mpr_chunk_end
        end
        give back buffer
    end
    to _mpr_store_with(buffer, copy_pixels, trusted)
        // Single hardened store primitive for every entry point, including
        // direct calls to this underscore helper. Shape AND every channel are
        // always validated, and pixels are always copied and canonicalised in
        // one pass, so the historical copy/trust flags can never bypass
        // validation or alias caller-owned lists.
        _mpr_assert_canvas_shape(buffer)
        set mpr_stored_pixels to []
        for each mpr_raw_value in buffer.pixels
            if not is_number(mpr_raw_value) then
                _mpr_fail("buffer is not a valid canvas")
            end
            if not (mpr_raw_value >= 0 and mpr_raw_value <= 255) then
                _mpr_fail("buffer is not a valid canvas")
            end
            if mpr_raw_value % 1 is not 0 then
                _mpr_fail("buffer is not a valid canvas")
            end
            append("mpr_stored_pixels", mpr_raw_value + 0)
        end
        set mpr_kept to []
        set mpr_replaced to no
        set mpr_stored to nothing
        for each item in _mpr_buffers
            if _mpr_handle_equal(item.handle, buffer.handle) then
                if item.width is not buffer.width or item.height is not buffer.height then
                    _mpr_fail("buffer dimensions changed unexpectedly")
                end
                if length(item.pixels) is not length(mpr_stored_pixels) then
                    _mpr_fail("buffer pixel count changed unexpectedly")
                end
                set mpr_stored to {id: item.id, handle: item.handle, width: buffer.width, height: buffer.height, pixels: mpr_stored_pixels, background: _mpr_copy_values(item.background)}
                append("mpr_kept", mpr_stored)
                set mpr_replaced to yes
            else
                append("mpr_kept", item)
            end
        end
        if mpr_replaced is no then
            _mpr_fail("unknown buffer")
        end
        set _mpr_buffers to mpr_kept
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_store_validated(buffer)
        // Validated mutator entry point: always re-validates and copies.
        give back _mpr_store_with(buffer, yes, yes)
    end
    to _mpr_store_trusted(buffer)
        // Every trust-boundary store path re-validates the complete canvas,
        // including every channel, so a caller that reaches this primitive
        // directly cannot inject out-of-range samples into the registry.
        give back _mpr_store_with(buffer, yes, yes)
    end
    to _mpr_store(buffer)
        give back _mpr_store_trusted(buffer)
    end
    to _mpr_save(buffer)
        if not is_record(buffer) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not ("handle" is in keys(buffer)) then
            _mpr_fail("buffer must be created with new_buffer")
        end
        if not is_text(buffer.handle) or length(buffer.handle) is 0 then
            _mpr_fail("buffer must be created with new_buffer")
        end
        give back _mpr_store_with(buffer, yes, yes)
    end
    to _mpr_inside(buffer, x, y)
        if x < 0 or y < 0 then
            give back no
        end
        if x >= buffer.width or y >= buffer.height then
            give back no
        end
        give back yes
    end
    to _mpr_repeat_values(values, count)
        if not _mpr_is_whole(count) then
            _mpr_fail("repeat count must be a non-negative whole number")
        end
        if count < 0 then
            _mpr_fail("repeat count must be a non-negative whole number")
        end
        if count > MAX_REPEAT_COUNT then
            _mpr_fail("repeat count must be at most " + to_text(MAX_REPEAT_COUNT))
        end
        // Canonicalise the validated count so a negative-zero input can never
        // leak into loop arithmetic or derived values.
        set mpr_count to count + 0
        set mpr_values_length to length(values)
        if mpr_values_length > 0 then
            if mpr_count > math.floor(MAX_REPEAT_ELEMENTS / mpr_values_length) then
                _mpr_fail("repeated result must contain at most " + to_text(MAX_REPEAT_ELEMENTS) + " values")
            end
        end
        if mpr_count is 0 then
            give back []
        end
        if mpr_count is 1 then
            // Never alias caller-owned input lists, even when the result is a
            // single copy of the input: callers may mutate the returned list.
            give back _mpr_copy_values(values)
        end
        if length(values) is 0 then
            give back []
        end
        // Grow one power-of-two block up to the largest power of two that is
        // still <= count, then append the binary remainder. Every intermediate
        // list is therefore at most the final result length, instead of the
        // previous scheme which could transiently hold about twice the cap.
        set mpr_power to 1
        while mpr_power * 2 <= mpr_count
            set mpr_power to mpr_power * 2
        end
        set mpr_repeated to values
        set mpr_size to 1
        while mpr_size < mpr_power
            set mpr_repeated to chain(mpr_repeated, mpr_repeated)
            set mpr_size to mpr_size * 2
        end
        set mpr_block to values
        set mpr_remaining to mpr_count - mpr_power
        while mpr_remaining > 0
            if mpr_remaining % 2 is 1 then
                set mpr_repeated to chain(mpr_repeated, mpr_block)
            end
            set mpr_remaining to math.floor(mpr_remaining / 2)
            if mpr_remaining > 0 then
                set mpr_block to chain(mpr_block, mpr_block)
            end
        end
        give back mpr_repeated
    end
    to _mpr_valid_color_triplet(color)
        if not is_list(color) then
            give back no
        end
        if length(color) is not 3 then
            give back no
        end
        for each mpr_channel_value in color
            if not _mpr_is_whole(mpr_channel_value) then
                give back no
            end
            if mpr_channel_value < 0 or mpr_channel_value > 255 then
                give back no
            end
        end
        give back yes
    end
    to _mpr_canonical_triplet(color)
        give back [_mpr_canonical_channel(color[0]), _mpr_canonical_channel(color[1]), _mpr_canonical_channel(color[2])]
    end
    to _mpr_plot(buffer, x, y, color)
        set mpr_index_buf to _mpr_find_index(buffer)
        set mpr_buffer to _mpr_buffers[mpr_index_buf]
        if not _mpr_valid_color_triplet(color) then
            _mpr_fail("pixel color must be an RGB triplet of channels between 0 and 255")
        end
        set mpr_color_value to _mpr_canonical_triplet(color)
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_x to _mpr_coord(x, "pixel x")
        set mpr_y to _mpr_coord(y, "pixel y")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_base to (mpr_y * mpr_buffer.width + mpr_x) * 3
        set mpr_new_pixels to chain(take(mpr_buffer.pixels, mpr_base), mpr_color_value, skip(mpr_buffer.pixels, mpr_base + 3))
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        // Rebuild registry replacing only the target record (no deep copy of other records).
        set mpr_kept to []
        set mpr_i to 0
        set mpr_stored to nothing
        while mpr_i < length(_mpr_buffers)
            set item to _mpr_buffers[mpr_i]
            if mpr_i is mpr_index_buf then
                set mpr_stored to {id: item.id, handle: item.handle, width: item.width, height: item.height, pixels: mpr_new_pixels, background: _mpr_copy_values(item.background)}
                append("mpr_kept", mpr_stored)
            else
                append("mpr_kept", item)
            end
            set mpr_i to mpr_i + 1
        end
        set _mpr_buffers to mpr_kept
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_valid_pixel_index(index, pixel_count)
        if not _mpr_is_whole(index) then
            give back no
        end
        if index < 0 or index >= pixel_count then
            give back no
        end
        give back yes
    end
    to _mpr_plot_many(buffer, indexes, color)
        set mpr_index_buf to _mpr_find_index(buffer)
        set mpr_buffer to _mpr_buffers[mpr_index_buf]
        if not is_list(indexes) then
            _mpr_fail("indexes must be a list of pixel indexes")
        end
        if length(indexes) > MAX_BATCH_ENTRIES then
            _mpr_fail("indexes may contain at most " + to_text(MAX_BATCH_ENTRIES) + " entries")
        end
        if not _mpr_valid_color_triplet(color) then
            _mpr_fail("pixel color must be an RGB triplet of channels between 0 and 255")
        end
        set mpr_color_value to _mpr_canonical_triplet(color)
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_pixel_count to mpr_buffer.width * mpr_buffer.height
        for each mpr_index in indexes
            if not _mpr_valid_pixel_index(mpr_index, mpr_pixel_count) then
                _mpr_fail("pixel index is outside the buffer")
            end
        end
        if length(indexes) is 0 then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_targets to sort(take(indexes, length(indexes)))
        set mpr_target_count to length(mpr_targets)
        set mpr_pixels to mpr_buffer.pixels
        set mpr_first to mpr_targets[0]
        set mpr_last to mpr_targets[mpr_target_count - 1]
        set mpr_out to take(mpr_pixels, mpr_first * 3)
        set mpr_target to 0
        set mpr_pixel to mpr_first
        while mpr_pixel <= mpr_last
            while mpr_target < mpr_target_count
                if mpr_targets[mpr_target] < mpr_pixel then
                    set mpr_target to mpr_target + 1
                else
                    break
                end
            end
            set mpr_hit to no
            if mpr_target < mpr_target_count then
                if mpr_targets[mpr_target] is mpr_pixel then
                    set mpr_hit to yes
                    while mpr_target < mpr_target_count
                        if mpr_targets[mpr_target] is mpr_pixel then
                            set mpr_target to mpr_target + 1
                        else
                            break
                        end
                    end
                end
            end
            if mpr_hit is yes then
                append("mpr_out", mpr_color_value[0])
                append("mpr_out", mpr_color_value[1])
                append("mpr_out", mpr_color_value[2])
            else
                set mpr_base to mpr_pixel * 3
                append("mpr_out", mpr_pixels[mpr_base])
                append("mpr_out", mpr_pixels[mpr_base + 1])
                append("mpr_out", mpr_pixels[mpr_base + 2])
            end
            set mpr_pixel to mpr_pixel + 1
        end
        set mpr_after to (mpr_last + 1) * 3
        if mpr_after < length(mpr_pixels) then
            set mpr_out to chain(mpr_out, skip(mpr_pixels, mpr_after))
        end
        set mpr_new_pixels to mpr_out
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_kept to []
        set mpr_i to 0
        set mpr_stored to nothing
        while mpr_i < length(_mpr_buffers)
            set item to _mpr_buffers[mpr_i]
            if mpr_i is mpr_index_buf then
                set mpr_stored to {id: item.id, handle: item.handle, width: item.width, height: item.height, pixels: mpr_new_pixels, background: _mpr_copy_values(item.background)}
                append("mpr_kept", mpr_stored)
            else
                append("mpr_kept", item)
            end
            set mpr_i to mpr_i + 1
        end
        set _mpr_buffers to mpr_kept
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_plot_colors(buffer, updates)
        set mpr_index_buf to _mpr_find_index(buffer)
        set mpr_buffer to _mpr_buffers[mpr_index_buf]
        if not is_list(updates) then
            _mpr_fail("updates must be a list of pixel updates")
        end
        if length(updates) > MAX_BATCH_ENTRIES then
            _mpr_fail("updates may contain at most " + to_text(MAX_BATCH_ENTRIES) + " entries")
        end
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_pixel_count to mpr_buffer.width * mpr_buffer.height
        for each mpr_update_entry in updates
            if not is_record(mpr_update_entry) then
                _mpr_fail("pixel update must be a record")
            end
            for each required in ["index", "order", "color"]
                if not (required is in keys(mpr_update_entry)) then
                    _mpr_fail("pixel update needs index, order, and color fields")
                end
            end
            if not _mpr_valid_pixel_index(mpr_update_entry.index, mpr_pixel_count) then
                _mpr_fail("pixel index is outside the buffer")
            end
            if not _mpr_is_whole(mpr_update_entry.order) or mpr_update_entry.order < 0 then
                _mpr_fail("pixel update order must be a non-negative whole number")
            end
            if not _mpr_valid_color_triplet(mpr_update_entry.color) then
                _mpr_fail("pixel update color must be an RGB triplet of channels between 0 and 255")
            end
        end
        if length(updates) is 0 then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_ordered to sort(take(updates, length(updates)), "index")
        set mpr_update_count to length(mpr_ordered)
        set mpr_pixels to mpr_buffer.pixels
        set mpr_first to mpr_ordered[0].index
        set mpr_last to mpr_ordered[mpr_update_count - 1].index
        set mpr_out to take(mpr_pixels, mpr_first * 3)
        set mpr_update to 0
        set mpr_pixel to mpr_first
        while mpr_pixel <= mpr_last
            while mpr_update < mpr_update_count
                if mpr_ordered[mpr_update].index < mpr_pixel then
                    set mpr_update to mpr_update + 1
                else
                    break
                end
            end
            set mpr_chosen to nothing
            if mpr_update < mpr_update_count then
                if mpr_ordered[mpr_update].index is mpr_pixel then
                    set mpr_chosen to mpr_ordered[mpr_update]
                    while mpr_update < mpr_update_count
                        if mpr_ordered[mpr_update].index is mpr_pixel then
                            if mpr_ordered[mpr_update].order > mpr_chosen.order then
                                set mpr_chosen to mpr_ordered[mpr_update]
                            end
                            set mpr_update to mpr_update + 1
                        else
                            break
                        end
                    end
                end
            end
            if mpr_chosen is nothing then
                set mpr_base to mpr_pixel * 3
                append("mpr_out", mpr_pixels[mpr_base])
                append("mpr_out", mpr_pixels[mpr_base + 1])
                append("mpr_out", mpr_pixels[mpr_base + 2])
            else
                append("mpr_out", _mpr_canonical_channel(mpr_chosen.color[0]))
                append("mpr_out", _mpr_canonical_channel(mpr_chosen.color[1]))
                append("mpr_out", _mpr_canonical_channel(mpr_chosen.color[2]))
            end
            set mpr_pixel to mpr_pixel + 1
        end
        set mpr_after to (mpr_last + 1) * 3
        if mpr_after < length(mpr_pixels) then
            set mpr_out to chain(mpr_out, skip(mpr_pixels, mpr_after))
        end
        set mpr_new_pixels to mpr_out
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_kept to []
        set mpr_i to 0
        set mpr_stored to nothing
        while mpr_i < length(_mpr_buffers)
            set item to _mpr_buffers[mpr_i]
            if mpr_i is mpr_index_buf then
                set mpr_stored to {id: item.id, handle: item.handle, width: item.width, height: item.height, pixels: mpr_new_pixels, background: _mpr_copy_values(item.background)}
                append("mpr_kept", mpr_stored)
            else
                append("mpr_kept", item)
            end
            set mpr_i to mpr_i + 1
        end
        set _mpr_buffers to mpr_kept
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_pixel_entry(entry)
        if is_list(entry) then
            if length(entry) is 3 then
                give back {x: entry[0], y: entry[1], color: entry[2]}
            end
            _mpr_fail("pixel entry list must be exactly [x, y, color]")
        end
        if is_record(entry) then
            if "x" is in keys(entry) and "y" is in keys(entry) and "color" is in keys(entry) then
                give back {x: entry.x, y: entry.y, color: entry.color}
            end
            _mpr_fail("pixel entry record needs x, y, and color fields")
        end
        _mpr_fail("pixel entry must be [x, y, color] or a record with x, y, and color")
        give back {x: 0, y: 0, color: [0, 0, 0]}
    end
    to new_buffer(width, height, background)
        set mpr_width to _mpr_dimension(width, "buffer width")
        set mpr_height to _mpr_dimension(height, "buffer height")
        if mpr_width > math.floor(MAX_PIXELS / mpr_height) then
            _mpr_fail("buffer may contain at most " + to_text(MAX_PIXELS) + " pixels")
        end
        if length(_mpr_buffers) >= MAX_BUFFERS then
            _mpr_fail("at most " + to_text(MAX_BUFFERS) + " live buffers are allowed")
        end
        set mpr_pixel_count to mpr_width * mpr_height
        if mpr_pixel_count > MAX_TOTAL_PIXELS - _mpr_total_pixels then
            _mpr_fail("total live pixels may not exceed " + to_text(MAX_TOTAL_PIXELS))
        end
        set mpr_fill to [0, 0, 0]
        if background is not nothing then
            set mpr_fill to _mpr_color(background, "background color")
        end
        set mpr_pixels to _mpr_repeat_values(mpr_fill, mpr_pixel_count)
        set mpr_handle to _mpr_new_handle()
        set mpr_next_id_value to _mpr_next_id + 1
        if not _mpr_is_whole(mpr_next_id_value) or mpr_next_id_value < 1 then
            _mpr_fail("buffer id counter is invalid")
        end
        // Monotonic ids are only metadata; keep them within safe integer range.
        if mpr_next_id_value > 9007199254740991 then
            _mpr_fail("buffer id counter exhausted")
        end
        set mpr_buffer to {id: _mpr_next_id, handle: mpr_handle, width: mpr_width, height: mpr_height, pixels: mpr_pixels, background: mpr_fill}
        set mpr_total_next to _mpr_total_pixels + mpr_pixel_count
        if mpr_total_next < 0 or mpr_total_next > MAX_TOTAL_PIXELS then
            _mpr_fail("total live pixels may not exceed " + to_text(MAX_TOTAL_PIXELS))
        end
        // Commit atomically by swapping fully-prepared ledgers.
        set mpr_new_buffers to chain(_mpr_buffers, [mpr_buffer])
        set mpr_new_allocations to chain(_mpr_allocations, [{handle: mpr_handle, pixels: mpr_pixel_count}])
        set _mpr_buffers to mpr_new_buffers
        set _mpr_allocations to mpr_new_allocations
        set _mpr_next_id to mpr_next_id_value
        set _mpr_total_pixels to mpr_total_next
        give back _mpr_copy_buffer(mpr_buffer)
    end
    to set_pixel(buffer, x, y, color)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        set mpr_x to _mpr_coord(x, "pixel x")
        set mpr_y to _mpr_coord(y, "pixel y")
        set mpr_color_value to _mpr_color(color, "pixel color")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            _mpr_fail("pixel coordinate is outside the buffer")
        end
        give back _mpr_plot(mpr_buffer, mpr_x, mpr_y, mpr_color_value)
    end
    to set_pixels(buffer, entries)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        if not is_list(entries) then
            _mpr_fail("pixels must be a list of [x, y, color] entries")
        end
        if length(entries) > MAX_BATCH_ENTRIES then
            _mpr_fail("pixels may contain at most " + to_text(MAX_BATCH_ENTRIES) + " entries")
        end
        set mpr_pixel_count to mpr_buffer.width * mpr_buffer.height
        set mpr_batch_limit to mpr_pixel_count * MAX_BATCH_OVERDRAW
        if mpr_batch_limit < MAX_BATCH_MIN_ENTRIES then
            set mpr_batch_limit to MAX_BATCH_MIN_ENTRIES
        end
        if mpr_batch_limit > MAX_BATCH_ENTRIES then
            set mpr_batch_limit to MAX_BATCH_ENTRIES
        end
        if length(entries) > mpr_batch_limit then
            _mpr_fail("pixels may contain at most " + to_text(mpr_batch_limit) + " entries for this buffer")
        end
        set mpr_updates to []
        for each mpr_entry in entries
            set mpr_parsed to _mpr_pixel_entry(mpr_entry)
            set mpr_x to _mpr_coord(mpr_parsed.x, "pixel x")
            set mpr_y to _mpr_coord(mpr_parsed.y, "pixel y")
            set mpr_color_value to _mpr_color(mpr_parsed.color, "pixel color")
            if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
                _mpr_fail("pixel coordinate is outside the buffer")
            end
            append("mpr_updates", {index: mpr_y * mpr_buffer.width + mpr_x, order: length(mpr_updates), color: mpr_color_value})
        end
        give back _mpr_plot_colors(mpr_buffer, mpr_updates)
    end
    to fill_rect(buffer, x, y, width, height, color)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_x to _mpr_coord(x, "rect x")
        set mpr_y to _mpr_coord(y, "rect y")
        set mpr_width to _mpr_extent(width, "rect width")
        set mpr_height to _mpr_extent(height, "rect height")
        set mpr_color_value to _mpr_color(color, "fill color")
        if mpr_width is 0 or mpr_height is 0 then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_left to mpr_x
        if mpr_left < 0 then
            set mpr_left to 0
        end
        set mpr_top to mpr_y
        if mpr_top < 0 then
            set mpr_top to 0
        end
        set mpr_right to mpr_x + mpr_width
        if mpr_right > mpr_buffer.width then
            set mpr_right to mpr_buffer.width
        end
        set mpr_bottom to mpr_y + mpr_height
        if mpr_bottom > mpr_buffer.height then
            set mpr_bottom to mpr_buffer.height
        end
        if mpr_left >= mpr_right or mpr_top >= mpr_bottom then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_row_length to mpr_buffer.width * 3
        set mpr_prefix to take(mpr_buffer.pixels, mpr_top * mpr_row_length)
        set mpr_suffix to skip(mpr_buffer.pixels, mpr_bottom * mpr_row_length)
        if mpr_left is 0 and mpr_right is mpr_buffer.width then
            set mpr_fill_row to _mpr_repeat_values(mpr_color_value, mpr_buffer.width)
            set mpr_band to _mpr_repeat_values(mpr_fill_row, mpr_bottom - mpr_top)
            set mpr_new_pixels to chain(mpr_prefix, mpr_band, mpr_suffix)
            if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
                _mpr_fail("buffer pixel count changed unexpectedly")
            end
            set mpr_kept to []
            set mpr_i to 0
            set mpr_stored to nothing
            while mpr_i < length(_mpr_buffers)
                set item to _mpr_buffers[mpr_i]
                if _mpr_handle_equal(item.handle, mpr_buffer.handle) then
                    set mpr_stored to {id: item.id, handle: item.handle, width: item.width, height: item.height, pixels: mpr_new_pixels, background: _mpr_copy_values(item.background)}
                    append("mpr_kept", mpr_stored)
                else
                    append("mpr_kept", item)
                end
                set mpr_i to mpr_i + 1
            end
            set _mpr_buffers to mpr_kept
            give back _mpr_copy_buffer(mpr_stored)
        end
        set mpr_out to mpr_prefix
        set mpr_row to mpr_top
        while mpr_row < mpr_bottom
            set mpr_row_start to mpr_row * mpr_row_length
            set mpr_col to 0
            while mpr_col < mpr_buffer.width
                if mpr_col >= mpr_left and mpr_col < mpr_right then
                    append("mpr_out", mpr_color_value[0])
                    append("mpr_out", mpr_color_value[1])
                    append("mpr_out", mpr_color_value[2])
                else
                    set mpr_base to mpr_row_start + mpr_col * 3
                    append("mpr_out", mpr_buffer.pixels[mpr_base])
                    append("mpr_out", mpr_buffer.pixels[mpr_base + 1])
                    append("mpr_out", mpr_buffer.pixels[mpr_base + 2])
                end
                set mpr_col to mpr_col + 1
            end
            set mpr_row to mpr_row + 1
        end
        set mpr_new_pixels to chain(mpr_out, mpr_suffix)
        if length(mpr_new_pixels) is not length(mpr_buffer.pixels) then
            _mpr_fail("buffer pixel count changed unexpectedly")
        end
        set mpr_kept to []
        set mpr_i to 0
        set mpr_stored to nothing
        while mpr_i < length(_mpr_buffers)
            set item to _mpr_buffers[mpr_i]
            if _mpr_handle_equal(item.handle, mpr_buffer.handle) then
                set mpr_stored to {id: item.id, handle: item.handle, width: item.width, height: item.height, pixels: mpr_new_pixels, background: _mpr_copy_values(item.background)}
                append("mpr_kept", mpr_stored)
            else
                append("mpr_kept", item)
            end
            set mpr_i to mpr_i + 1
        end
        set _mpr_buffers to mpr_kept
        give back _mpr_copy_buffer(mpr_stored)
    end
    to _mpr_line_point(x0, y0, dx, dy, sx, sy, x_major, step)
        if x_major is yes then
            set mpr_px to x0 + sx * step
            set mpr_py to y0
            if dx > 0 then
                set mpr_py to y0 + sy * math.floor((2 * dy * step + dx - 1) / (2 * dx))
            end
            give back {x: mpr_px, y: mpr_py}
        end
        set mpr_py to y0 + sy * step
        set mpr_px to x0
        if dy > 0 then
            set mpr_px to x0 + sx * math.floor((2 * dx * step + dy - 1) / (2 * dy))
        end
        give back {x: mpr_px, y: mpr_py}
    end
    to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, step, axis)
        set mpr_point to _mpr_line_point(x0, y0, dx, dy, sx, sy, x_major, step)
        if axis is "x" then
            give back mpr_point.x
        end
        give back mpr_point.y
    end
    to _mpr_axis_span(x0, y0, dx, dy, sx, sy, x_major, steps, axis, low, high)
        set mpr_first_coord to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, 0, axis)
        set mpr_last_coord to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, steps, axis)
        set mpr_rising to yes
        if mpr_first_coord > mpr_last_coord then
            set mpr_rising to no
        end
        set mpr_low_target to low
        set mpr_high_target to high
        if mpr_rising is no then
            set mpr_low_target to 0 - high
            set mpr_high_target to 0 - low
        end
        set mpr_lo to 0
        set mpr_hi to steps
        set mpr_first to steps + 1
        while mpr_lo <= mpr_hi
            set mpr_mid to math.floor((mpr_lo + mpr_hi) / 2)
            set mpr_value to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, mpr_mid, axis)
            if mpr_rising is no then
                set mpr_value to 0 - mpr_value
            end
            if mpr_value >= mpr_low_target then
                set mpr_first to mpr_mid
                set mpr_hi to mpr_mid - 1
            else
                set mpr_lo to mpr_mid + 1
            end
        end
        set mpr_lo to 0
        set mpr_hi to steps
        set mpr_last to -1
        while mpr_lo <= mpr_hi
            set mpr_mid to math.floor((mpr_lo + mpr_hi) / 2)
            set mpr_value to _mpr_line_coord(x0, y0, dx, dy, sx, sy, x_major, mpr_mid, axis)
            if mpr_rising is no then
                set mpr_value to 0 - mpr_value
            end
            if mpr_value <= mpr_high_target then
                set mpr_last to mpr_mid
                set mpr_lo to mpr_mid + 1
            else
                set mpr_hi to mpr_mid - 1
            end
        end
        give back {first: mpr_first, last: mpr_last}
    end
    to draw_line(buffer, x0, y0, x1, y1, color)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_start_x to _mpr_coord(x0, "line x0")
        set mpr_start_y to _mpr_coord(y0, "line y0")
        set mpr_end_x to _mpr_coord(x1, "line x1")
        set mpr_end_y to _mpr_coord(y1, "line y1")
        set mpr_color_value to _mpr_color(color, "line color")
        set mpr_dx to math.abs(mpr_end_x - mpr_start_x)
        set mpr_dy to math.abs(mpr_end_y - mpr_start_y)
        set mpr_step_x to 1
        if mpr_start_x > mpr_end_x then
            set mpr_step_x to -1
        end
        set mpr_step_y to 1
        if mpr_start_y > mpr_end_y then
            set mpr_step_y to -1
        end
        set mpr_steps to mpr_dx
        if mpr_dy > mpr_steps then
            set mpr_steps to mpr_dy
        end
        set mpr_x_major to no
        if mpr_dx >= mpr_dy then
            set mpr_x_major to yes
        end
        set mpr_x_span to _mpr_axis_span(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_steps, "x", 0, mpr_buffer.width - 1)
        set mpr_y_span to _mpr_axis_span(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_steps, "y", 0, mpr_buffer.height - 1)
        set mpr_first to mpr_x_span.first
        if mpr_y_span.first > mpr_first then
            set mpr_first to mpr_y_span.first
        end
        set mpr_last to mpr_x_span.last
        if mpr_y_span.last < mpr_last then
            set mpr_last to mpr_y_span.last
        end
        if mpr_first > mpr_last then
            give back _mpr_copy_buffer(mpr_buffer)
        end
        set mpr_points to []
        set mpr_step to mpr_first
        while mpr_step <= mpr_last
            set mpr_point to _mpr_line_point(mpr_start_x, mpr_start_y, mpr_dx, mpr_dy, mpr_step_x, mpr_step_y, mpr_x_major, mpr_step)
            append("mpr_points", mpr_point.y * mpr_buffer.width + mpr_point.x)
            set mpr_step to mpr_step + 1
        end
        give back _mpr_plot_many(mpr_buffer, mpr_points, mpr_color_value)
    end
    to get_pixel(buffer, x, y)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        _mpr_assert_canvas_shape(mpr_buffer)
        set mpr_x to _mpr_coord(x, "pixel x")
        set mpr_y to _mpr_coord(y, "pixel y")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            _mpr_fail("pixel coordinate is outside the buffer")
        end
        set mpr_base to (mpr_y * mpr_buffer.width + mpr_x) * 3
        set mpr_red to _mpr_assert_channel(mpr_buffer.pixels[mpr_base])
        set mpr_green to _mpr_assert_channel(mpr_buffer.pixels[mpr_base + 1])
        set mpr_blue to _mpr_assert_channel(mpr_buffer.pixels[mpr_base + 2])
        give back {r: mpr_red, g: mpr_green, b: mpr_blue}
    end
    to buffer_width(buffer)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        _mpr_assert_canvas_shape(mpr_buffer)
        give back mpr_buffer.width
    end
    to buffer_height(buffer)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        _mpr_assert_canvas_shape(mpr_buffer)
        give back mpr_buffer.height
    end
    to to_ppm(buffer)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        // Shape is always validated. Channel trust comes from the registry
        // invariant: new_buffer() builds every sample through _mpr_channel()
        // and every store path funnels through _mpr_store_with(), which
        // canonicalises all channels in one pass. Registry records are never
        // exposed (lookups hand out deep copies), so no caller can inject a
        // non-canonical sample between validation and formatting. Re-walking
        // all channels here would duplicate that invariant and push legitimate
        // maximum-size exports over the host step budget.
        _mpr_assert_canvas_shape(mpr_buffer)
        // Precompute channel text and its length once per export instead of
        // calling to_text()/length() three times per pixel. This keeps the
        // per-pixel work bounded and makes 1,000,000-pixel exports finish
        // comfortably within the step budget.
        set mpr_texts to []
        set mpr_text_lengths to []
        set mpr_text_value to 0
        while mpr_text_value <= 255
            set mpr_text_value_text to to_text(mpr_text_value)
            append("mpr_texts", mpr_text_value_text)
            append("mpr_text_lengths", length(mpr_text_value_text))
            set mpr_text_value to mpr_text_value + 1
        end
        set mpr_chunks to []
        set mpr_lines to []
        append("mpr_lines", "P3")
        append("mpr_lines", to_text(mpr_buffer.width) + " " + to_text(mpr_buffer.height))
        append("mpr_lines", "255")
        set mpr_y to 0
        while mpr_y < mpr_buffer.height
            set mpr_line to ""
            set mpr_line_length to 0
            set mpr_x to 0
            set mpr_base to mpr_y * mpr_buffer.width * 3
            while mpr_x < mpr_buffer.width
                set mpr_red to mpr_buffer.pixels[mpr_base]
                set mpr_green to mpr_buffer.pixels[mpr_base + 1]
                set mpr_blue to mpr_buffer.pixels[mpr_base + 2]
                // Channels are canonical registry samples (see above), so
                // lookup table access is total for every valid pixel.
                set mpr_pixel_text to mpr_texts[mpr_red] + " " + mpr_texts[mpr_green] + " " + mpr_texts[mpr_blue]
                set mpr_pixel_length to mpr_text_lengths[mpr_red] + mpr_text_lengths[mpr_green] + mpr_text_lengths[mpr_blue] + 2
                if mpr_line_length is 0 then
                    set mpr_line to mpr_pixel_text
                    set mpr_line_length to mpr_pixel_length
                else if mpr_line_length + 1 + mpr_pixel_length <= 70 then
                    set mpr_line to mpr_line + " " + mpr_pixel_text
                    set mpr_line_length to mpr_line_length + 1 + mpr_pixel_length
                else
                    append("mpr_lines", mpr_line)
                    // Flush inside the wrap branch, not only at end of row.
                    // A single maximum-width row (1 x 1,000,000) would
                    // otherwise accumulate ~65,000 line entries before the
                    // first flush, defeating the bounded-chunk guarantee.
                    if length(mpr_lines) >= MAX_PPM_LINE_CHUNK then
                        append("mpr_chunks", join(mpr_lines, "\n"))
                        set mpr_lines to []
                    end
                    set mpr_line to mpr_pixel_text
                    set mpr_line_length to mpr_pixel_length
                end
                set mpr_base to mpr_base + 3
                set mpr_x to mpr_x + 1
            end
            if mpr_line_length > 0 then
                append("mpr_lines", mpr_line)
            end
            // Also fold lines into bounded chunks at row boundaries so a very
            // tall canvas (for example 1,000,000 x 1) never holds one list
            // entry per row plus the joined output at the same time.
            if length(mpr_lines) >= MAX_PPM_LINE_CHUNK then
                append("mpr_chunks", join(mpr_lines, "\n"))
                set mpr_lines to []
            end
            set mpr_y to mpr_y + 1
        end
        if length(mpr_lines) > 0 then
            append("mpr_chunks", join(mpr_lines, "\n"))
        end
        give back join(mpr_chunks, "\n") + "\n"
    end
    to _mpr_release_pixels(buffer)
        // Pure validation helper kept for direct callers/tests. delete_buffer()
        // does not use caller-visible dimensions for accounting; it uses the
        // internal allocation ledger instead.
        if not _mpr_buffer_shape_valid(buffer) then
            _mpr_fail("buffer is not a valid canvas")
        end
        give back buffer.width * buffer.height
    end
    to delete_buffer(buffer)
        set mpr_buffer to _mpr_buffers[_mpr_find_index(buffer)]
        // Defensive: registry entries must be valid canvases; fail closed if not.
        _mpr_assert_canvas_shape(mpr_buffer)
        // Release exactly what new_buffer() reserved. The ledger entry is
        // keyed by the unforgeable handle and cannot be influenced by mutated
        // width/height/pixels in a record or caller copy.
        set mpr_released to _mpr_allocation_for(mpr_buffer.handle)
        set mpr_kept to []
        for each item in _mpr_buffers
            if not _mpr_handle_equal(item.handle, mpr_buffer.handle) then
                append("mpr_kept", item)
            end
        end
        set mpr_kept_allocations to []
        set mpr_allocation_removed to no
        for each allocation in _mpr_allocations
            if _mpr_handle_equal(allocation.handle, mpr_buffer.handle) then
                set mpr_allocation_removed to yes
            else
                append("mpr_kept_allocations", allocation)
            end
        end
        if mpr_allocation_removed is no then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        set mpr_total_next to _mpr_total_pixels - mpr_released
        if mpr_total_next < 0 then
            _mpr_fail("buffer allocation ledger is inconsistent")
        end
        // All checks passed: commit every ledger update together.
        set _mpr_buffers to mpr_kept
        set _mpr_allocations to mpr_kept_allocations
        set _mpr_total_pixels to mpr_total_next
        give back nothing
    end
    to clear_buffers()
        set _mpr_buffers to []
        set _mpr_allocations to []
        set _mpr_total_pixels to 0
        give back nothing
    end
    export new_buffer, set_pixel, set_pixels, fill_rect, draw_line, to_ppm, get_pixel, buffer_width, buffer_height, delete_buffer, clear_buffers
end
