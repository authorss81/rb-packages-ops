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
    set _mpr_buffers to []
    set _mpr_total_pixels to 0
    set _mpr_next_id to 1
    to _mpr_fail(reason)
        assert(no, "media_ppm_raster: " + reason)
        give back nothing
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
        give back value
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
        give back mpr_value
    end
    to _mpr_extent(value, label)
        set mpr_value to _mpr_nonnegative_int(value, label)
        if mpr_value > MAX_COORDINATE then
            _mpr_fail(label + " must be at most " + to_text(MAX_COORDINATE))
        end
        give back mpr_value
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
        give back value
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
        set mpr_hex_has_prefix to no
        if starts_with(mpr_hex_text, "#") then
            set mpr_hex_text to text.slice(mpr_hex_text, 1, length(mpr_hex_text) - 1)
        else if length(mpr_hex_text) >= 2 and text.lowercase(text.slice(mpr_hex_text, 0, 2)) is "0x" then
            set mpr_hex_has_prefix to yes
            set mpr_hex_text to text.slice(mpr_hex_text, 2, length(mpr_hex_text) - 2)
        end
        if mpr_hex_has_prefix is yes and length(mpr_hex_text) is not 6 then
            _mpr_fail(label + " hex color with 0x prefix must have 6 hexadecimal digits")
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
                    set mpr_alpha to _mpr_int(value[3], label + " alpha")
                    if mpr_alpha < 0 then
                        _mpr_fail(label + " alpha must not be negative")
                    end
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
    to _mpr_handle_in_use(candidate)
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
            set mpr_candidate to uuid.generate()
            if not _mpr_handle_in_use(mpr_candidate) then
                give back mpr_candidate
            end
            set mpr_attempt to mpr_attempt + 1
        end
        _mpr_fail("could not allocate a unique buffer handle")
        give back ""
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
        for each item in _mpr_buffers
            if item.handle is buffer.handle then
                give back item
            end
        end
        _mpr_fail("unknown buffer")
        give back nothing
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
        if not _mpr_is_whole(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end
    to _mpr_assert_channel(value)
        if not _mpr_channel_valid(value) then
            _mpr_fail("buffer is not a valid canvas")
        end
        give back value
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
                _mpr_assert_channel(buffer.pixels[mpr_index])
                set mpr_index to mpr_index + 1
            end
            set mpr_chunk_start to mpr_chunk_end
        end
        give back buffer
    end
    to _mpr_store(buffer)
        _mpr_assert_canvas(buffer)
        give back _mpr_store_trusted(buffer)
    end
    to _mpr_store_trusted(buffer)
        set mpr_kept to []
        set mpr_replaced to no
        for each item in _mpr_buffers
            if item.handle is buffer.handle then
                if item.width is not buffer.width or item.height is not buffer.height then
                    _mpr_fail("buffer dimensions changed unexpectedly")
                end
                if length(item.pixels) is not length(buffer.pixels) then
                    _mpr_fail("buffer pixel count changed unexpectedly")
                end
                append("mpr_kept", buffer)
                set mpr_replaced to yes
            else
                append("mpr_kept", item)
            end
        end
        if mpr_replaced is no then
            _mpr_fail("unknown buffer")
        end
        set _mpr_buffers to mpr_kept
        give back buffer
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
        _mpr_assert_canvas(buffer)
        give back _mpr_store_trusted(buffer)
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
        set mpr_values_length to length(values)
        if mpr_values_length > 0 then
            if count > math.floor(MAX_REPEAT_ELEMENTS / mpr_values_length) then
                _mpr_fail("repeated result must contain at most " + to_text(MAX_REPEAT_ELEMENTS) + " values")
            end
        end
        set mpr_repeated to []
        set mpr_block to values
        set mpr_remaining to count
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
    to _mpr_plot(buffer, x, y, color)
        set mpr_buffer to _mpr_find(buffer)
        if not _mpr_valid_color_triplet(color) then
            _mpr_fail("pixel color must be an RGB triplet of channels between 0 and 255")
        end
        _mpr_assert_canvas_shape(mpr_buffer)
        if not _mpr_inside(mpr_buffer, x, y) then
            give back mpr_buffer
        end
        set mpr_base to (y * mpr_buffer.width + x) * 3
        set mpr_buffer.pixels to chain(take(mpr_buffer.pixels, mpr_base), color, skip(mpr_buffer.pixels, mpr_base + 3))
        give back _mpr_store_trusted(mpr_buffer)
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
        set mpr_buffer to _mpr_find(buffer)
        if not is_list(indexes) then
            _mpr_fail("indexes must be a list of pixel indexes")
        end
        if length(indexes) > MAX_BATCH_ENTRIES then
            _mpr_fail("indexes may contain at most " + to_text(MAX_BATCH_ENTRIES) + " entries")
        end
        if not _mpr_valid_color_triplet(color) then
            _mpr_fail("pixel color must be an RGB triplet of channels between 0 and 255")
        end
        set mpr_pixel_count to mpr_buffer.width * mpr_buffer.height
        for each mpr_index in indexes
            if not _mpr_valid_pixel_index(mpr_index, mpr_pixel_count) then
                _mpr_fail("pixel index is outside the buffer")
            end
        end
        if length(indexes) is 0 then
            give back mpr_buffer
        end
        set mpr_targets to sort(indexes)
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
                append("mpr_out", color[0])
                append("mpr_out", color[1])
                append("mpr_out", color[2])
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
        set mpr_buffer.pixels to mpr_out
        give back _mpr_store_trusted(mpr_buffer)
    end
    to _mpr_plot_colors(buffer, updates)
        set mpr_buffer to _mpr_find(buffer)
        if not is_list(updates) then
            _mpr_fail("updates must be a list of pixel updates")
        end
        if length(updates) > MAX_BATCH_ENTRIES then
            _mpr_fail("updates may contain at most " + to_text(MAX_BATCH_ENTRIES) + " entries")
        end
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
            give back mpr_buffer
        end
        set mpr_ordered to sort(updates, "index")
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
                append("mpr_out", mpr_chosen.color[0])
                append("mpr_out", mpr_chosen.color[1])
                append("mpr_out", mpr_chosen.color[2])
            end
            set mpr_pixel to mpr_pixel + 1
        end
        set mpr_after to (mpr_last + 1) * 3
        if mpr_after < length(mpr_pixels) then
            set mpr_out to chain(mpr_out, skip(mpr_pixels, mpr_after))
        end
        set mpr_buffer.pixels to mpr_out
        give back _mpr_store_trusted(mpr_buffer)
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
        set mpr_buffer to {id: _mpr_next_id, handle: mpr_handle, width: mpr_width, height: mpr_height, pixels: mpr_pixels, background: mpr_fill}
        append("_mpr_buffers", mpr_buffer)
        set _mpr_next_id to _mpr_next_id + 1
        set _mpr_total_pixels to _mpr_total_pixels + mpr_pixel_count
        give back mpr_buffer
    end
    to set_pixel(buffer, x, y, color)
        set mpr_buffer to _mpr_find(buffer)
        set mpr_x to _mpr_coord(x, "pixel x")
        set mpr_y to _mpr_coord(y, "pixel y")
        set mpr_color_value to _mpr_color(color, "pixel color")
        if not _mpr_inside(mpr_buffer, mpr_x, mpr_y) then
            _mpr_fail("pixel coordinate is outside the buffer")
        end
        give back _mpr_plot(mpr_buffer, mpr_x, mpr_y, mpr_color_value)
    end
    to set_pixels(buffer, entries)
        set mpr_buffer to _mpr_find(buffer)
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
        set mpr_buffer to _mpr_find(buffer)
        set mpr_x to _mpr_coord(x, "rect x")
        set mpr_y to _mpr_coord(y, "rect y")
        set mpr_width to _mpr_extent(width, "rect width")
        set mpr_height to _mpr_extent(height, "rect height")
        set mpr_color_value to _mpr_color(color, "fill color")
        if mpr_width is 0 or mpr_height is 0 then
            give back mpr_buffer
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
            give back mpr_buffer
        end
        set mpr_row_length to mpr_buffer.width * 3
        set mpr_prefix to take(mpr_buffer.pixels, mpr_top * mpr_row_length)
        set mpr_suffix to skip(mpr_buffer.pixels, mpr_bottom * mpr_row_length)
        if mpr_left is 0 and mpr_right is mpr_buffer.width then
            set mpr_fill_row to _mpr_repeat_values(mpr_color_value, mpr_buffer.width)
            set mpr_band to _mpr_repeat_values(mpr_fill_row, mpr_bottom - mpr_top)
            set mpr_buffer.pixels to chain(mpr_prefix, mpr_band, mpr_suffix)
            give back _mpr_store_trusted(mpr_buffer)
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
        set mpr_buffer.pixels to chain(mpr_out, mpr_suffix)
        give back _mpr_store_trusted(mpr_buffer)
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
        set mpr_buffer to _mpr_find(buffer)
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
            give back mpr_buffer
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
        set mpr_buffer to _mpr_find(buffer)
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
        give back _mpr_find(buffer).width
    end
    to buffer_height(buffer)
        give back _mpr_find(buffer).height
    end
    to to_ppm(buffer)
        set mpr_buffer to _mpr_find(buffer)
        _mpr_assert_canvas_shape(mpr_buffer)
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
                if not is_number(mpr_red) or not is_number(mpr_green) or not is_number(mpr_blue) or mpr_red < 0 or mpr_red > 255 or mpr_red % 1 is not 0 or mpr_green < 0 or mpr_green > 255 or mpr_green % 1 is not 0 or mpr_blue < 0 or mpr_blue > 255 or mpr_blue % 1 is not 0 then
                    _mpr_fail("buffer is not a valid canvas")
                end
                set mpr_pixel_text to to_text(mpr_red) + " " + to_text(mpr_green) + " " + to_text(mpr_blue)
                set mpr_pixel_length to length(mpr_pixel_text)
                if mpr_line_length is 0 then
                    set mpr_line to mpr_pixel_text
                    set mpr_line_length to mpr_pixel_length
                else if mpr_line_length + 1 + mpr_pixel_length <= 70 then
                    set mpr_line to mpr_line + " " + mpr_pixel_text
                    set mpr_line_length to mpr_line_length + 1 + mpr_pixel_length
                else
                    append("mpr_lines", mpr_line)
                    set mpr_line to mpr_pixel_text
                    set mpr_line_length to mpr_pixel_length
                end
                set mpr_base to mpr_base + 3
                set mpr_x to mpr_x + 1
            end
            if mpr_line_length > 0 then
                append("mpr_lines", mpr_line)
            end
            set mpr_y to mpr_y + 1
        end
        give back join(mpr_lines, "\n") + "\n"
    end
    to delete_buffer(buffer)
        set mpr_buffer to _mpr_find(buffer)
        set mpr_kept to []
        for each item in _mpr_buffers
            if item.handle is not mpr_buffer.handle then
                append("mpr_kept", item)
            end
        end
        set _mpr_buffers to mpr_kept
        set _mpr_total_pixels to _mpr_total_pixels - mpr_buffer.width * mpr_buffer.height
        if _mpr_total_pixels < 0 then
            set _mpr_total_pixels to 0
        end
        give back nothing
    end
    to clear_buffers()
        set _mpr_buffers to []
        set _mpr_total_pixels to 0
        give back nothing
    end
    export new_buffer, set_pixel, set_pixels, fill_rect, draw_line, to_ppm, get_pixel, buffer_width, buffer_height, delete_buffer, clear_buffers
end
