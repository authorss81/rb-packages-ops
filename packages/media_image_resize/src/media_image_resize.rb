// media_image_resize — pure Redblue image resampling and geometry helpers.
//
// An image is a record {width, height, pixels} whose pixels are stored in
// row-major order. Each pixel is either one number (grayscale) or a non-empty
// list of numbers (for example RGB or RGBA). A list of rows is also accepted
// on input, so [[p00, p01], [p10, p11]] is equivalent to the flattened form.
//
// Resampling maps destination pixel centers back to source coordinates. Edge
// coordinates are clamped, which keeps single-row and single-column images
// well defined. Whole-number inputs produce whole-number outputs after
// bilinear interpolation; fractional inputs keep fractional results.
module media_image_resize
    constant MIR_PI to 3.141592653589793
    constant MIR_MAX_DIMENSION to 1000000
    constant MIR_MAX_PIXELS to 4000000
    constant MIR_MAX_CHANNELS to 256
    constant MIR_MAX_SAMPLE_MAGNITUDE to 1e300
    to _mir_fail(reason)
        assert(no, "media_image_resize: " + reason)
        give back nothing
    end
    to _mir_is_finite(value)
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
    to _mir_is_whole(value)
        if not _mir_is_finite(value) then
            give back no
        end
        give back value is math.floor(value)
    end
    to _mir_positive_int(value, label)
        if not is_number(value) then
            give back _mir_fail(label + " must be a number")
        end
        if not _mir_is_finite(value) then
            give back _mir_fail(label + " must be a finite number")
        end
        if not _mir_is_whole(value) then
            give back _mir_fail(label + " must be a whole number")
        end
        if value <= 0 then
            give back _mir_fail(label + " must be positive")
        end
        if value > MIR_MAX_DIMENSION then
            give back _mir_fail(label + " must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        give back value
    end
    to _mir_nonnegative_int(value, label)
        if not is_number(value) then
            give back _mir_fail(label + " must be a number")
        end
        if not _mir_is_finite(value) then
            give back _mir_fail(label + " must be a finite number")
        end
        if not _mir_is_whole(value) then
            give back _mir_fail(label + " must be a whole number")
        end
        if value < 0 then
            give back _mir_fail(label + " must not be negative")
        end
        if value > MIR_MAX_DIMENSION then
            give back _mir_fail(label + " must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        give back value
    end
    to _mir_pixel_is_valid(pixel)
        if is_number(pixel) then
            give back _mir_is_finite(pixel)
        end
        if not is_list(pixel) then
            give back no
        end
        if length(pixel) is 0 then
            give back no
        end
        set mir_valid to yes
        for each mir_channel in pixel
            if not _mir_is_finite(mir_channel) then
                set mir_valid to no
            end
        end
        give back mir_valid
    end
    to _mir_pixel_in_range(pixel)
        if not _mir_pixel_is_valid(pixel) then
            give back no
        end
        if not is_list(pixel) then
            give back math.abs(pixel) <= MIR_MAX_SAMPLE_MAGNITUDE
        end
        for each mir_channel in pixel
            if math.abs(mir_channel) > MIR_MAX_SAMPLE_MAGNITUDE then
                give back no
            end
        end
        give back yes
    end
    to _mir_pixel_width(pixel)
        if is_list(pixel) then
            give back length(pixel)
        end
        give back 1
    end
    to _mir_validate_background(image, background)
        if background is nothing then
            give back nothing
        end
        if not _mir_pixel_is_valid(background) then
            _mir_fail("rotation background must be a number or a non-empty list of finite numbers")
        end
        if _mir_pixel_width(background) is not _mir_pixel_width(image.pixels[0]) then
            _mir_fail("rotation background must match the image channel count")
        end
        if not _mir_pixel_in_range(background) then
            _mir_fail("rotation background channels must have magnitude at most " + to_text(MIR_MAX_SAMPLE_MAGNITUDE))
        end
        give back background
    end
    to _mir_copy_pixel(pixel)
        if not is_list(pixel) then
            give back pixel
        end
        set mir_copy to []
        for each mir_channel in pixel
            set mir_copy to push(mir_copy, mir_channel)
        end
        give back mir_copy
    end
    to _mir_copy_image(image)
        set mir_pixels to []
        for each mir_pixel in image.pixels
            set mir_pixels to push(mir_pixels, _mir_copy_pixel(mir_pixel))
        end
        give back {width: image.width, height: image.height, pixels: mir_pixels}
    end
    to _mir_validate_pixels(raw, width, height)
        set mir_width to _mir_positive_int(width, "image width")
        set mir_height to _mir_positive_int(height, "image height")
        if not is_list(raw) then
            _mir_fail("image pixels must be a list")
        end
        if mir_width * mir_height > MIR_MAX_PIXELS then
            _mir_fail("image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        if length(raw) is not mir_width * mir_height then
            _mir_fail("image pixels length must equal width times height")
        end
        set mir_channel_count to 0
        set mir_channel_known to no
        set mir_shape_known to no
        set mir_shape_is_list to no
        for each mir_pixel in raw
            if not _mir_pixel_is_valid(mir_pixel) then
                _mir_fail("every pixel must be a number or a non-empty list of finite numbers")
            end
            set mir_pixel_channels to _mir_pixel_width(mir_pixel)
            if mir_pixel_channels > MIR_MAX_CHANNELS then
                _mir_fail("image pixels must use at most " + to_text(MIR_MAX_CHANNELS) + " channels")
            end
            set mir_pixel_is_list to is_list(mir_pixel)
            if mir_shape_known then
                if mir_pixel_is_list is not mir_shape_is_list then
                    _mir_fail("image pixels must either all be numbers or all be lists")
                end
            else
                set mir_shape_is_list to mir_pixel_is_list
                set mir_shape_known to yes
            end
            if mir_channel_known then
                if mir_pixel_channels is not mir_channel_count then
                    _mir_fail("image pixels must use a consistent channel count")
                end
            else
                set mir_channel_count to mir_pixel_channels
                set mir_channel_known to yes
            end
            if not _mir_pixel_in_range(mir_pixel) then
                _mir_fail("pixel channels must have magnitude at most " + to_text(MIR_MAX_SAMPLE_MAGNITUDE))
            end
        end
        give back {width: mir_width, height: mir_height, pixels: raw}
    end
    to _mir_image_from_rows(rows)
        if not is_list(rows) then
            _mir_fail("image rows must be a list")
        end
        if length(rows) is 0 then
            _mir_fail("image must contain at least one row")
        end
        set mir_height to length(rows)
        if mir_height > MIR_MAX_DIMENSION then
            _mir_fail("image height must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        set mir_first to rows[0]
        if not is_list(mir_first) then
            _mir_fail("image rows must be lists of pixels")
        end
        set mir_width to length(mir_first)
        if mir_width is 0 then
            _mir_fail("image rows must contain at least one pixel")
        end
        if mir_width > MIR_MAX_DIMENSION then
            _mir_fail("image width must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        if mir_width * mir_height > MIR_MAX_PIXELS then
            _mir_fail("image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        set mir_pixels to []
        set mir_y to 0
        while mir_y < mir_height
            set mir_row to rows[mir_y]
            if not is_list(mir_row) then
                _mir_fail("image rows must be lists of pixels")
            end
            if length(mir_row) is not mir_width then
                _mir_fail("image rows must all have the same length")
            end
            set mir_x to 0
            while mir_x < mir_width
                set mir_pixels to push(mir_pixels, mir_row[mir_x])
                set mir_x to mir_x + 1
            end
            set mir_y to mir_y + 1
        end
        give back _mir_validate_pixels(mir_pixels, mir_width, mir_height)
    end
    to _mir_normalize(image)
        if is_record(image) then
            if not ("width" is in keys(image)) then
                _mir_fail("image record needs a width field")
            end
            if not ("height" is in keys(image)) then
                _mir_fail("image record needs a height field")
            end
            set mir_width to _mir_positive_int(collections.field(image, "width"), "image width")
            set mir_height to _mir_positive_int(collections.field(image, "height"), "image height")
            if mir_width * mir_height > MIR_MAX_PIXELS then
                _mir_fail("image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
            end
            set mir_raw to nothing
            if "pixels" is in keys(image) then
                set mir_raw to collections.field(image, "pixels")
            else if "data" is in keys(image) then
                set mir_raw to collections.field(image, "data")
            else
                _mir_fail("image record needs a pixels or data list")
            end
            if not is_list(mir_raw) then
                _mir_fail("image pixels must be a list")
            end
            if length(mir_raw) is not mir_width * mir_height then
                if length(mir_raw) is mir_height then
                    set mir_rows_ok to yes
                    for each mir_row in mir_raw
                        if not is_list(mir_row) then
                            set mir_rows_ok to no
                        else if length(mir_row) is not mir_width then
                            set mir_rows_ok to no
                        end
                    end
                    if mir_rows_ok then
                        give back _mir_image_from_rows(mir_raw)
                    end
                end
                _mir_fail("image pixels length must equal width times height")
            end
            give back _mir_validate_pixels(mir_raw, mir_width, mir_height)
        end
        if is_list(image) then
            give back _mir_image_from_rows(image)
        end
        _mir_fail("image must be a record with width, height, and pixels, or a list of rows")
        give back nothing
    end
    to _mir_all_whole(image)
        set mir_all_whole to yes
        for each mir_pixel in image.pixels
            if is_list(mir_pixel) then
                for each mir_channel in mir_pixel
                    if not _mir_is_whole(mir_channel) then
                        set mir_all_whole to no
                    end
                end
            else
                if not _mir_is_whole(mir_pixel) then
                    set mir_all_whole to no
                end
            end
        end
        give back mir_all_whole
    end
    to _mir_pixel_values(pixel)
        if is_list(pixel) then
            give back pixel
        end
        give back [pixel]
    end
    to _mir_source_coord(index, source_size, target_size)
        set mir_coord to (index + 0.5) * source_size / target_size - 0.5
        if mir_coord < 0 then
            set mir_coord to 0
        end
        if mir_coord > source_size - 1 then
            set mir_coord to source_size - 1
        end
        give back mir_coord
    end
    to _mir_build_pixel(values, template, should_round)
        if is_list(template) then
            set mir_out to []
            for each mir_value in values
                if should_round then
                    set mir_out to push(mir_out, math.round(mir_value))
                else
                    set mir_out to push(mir_out, mir_value)
                end
            end
            give back mir_out
        end
        if should_round then
            give back math.round(values[0])
        end
        give back values[0]
    end
    to _mir_bilinear_pixel(image, source_x, source_y, should_round)
        set mir_x0 to math.floor(source_x)
        set mir_y0 to math.floor(source_y)
        set mir_x1 to mir_x0 + 1
        set mir_y1 to mir_y0 + 1
        if mir_x0 < 0 then
            set mir_x0 to 0
        end
        if mir_y0 < 0 then
            set mir_y0 to 0
        end
        if mir_x0 > image.width - 1 then
            set mir_x0 to image.width - 1
        end
        if mir_y0 > image.height - 1 then
            set mir_y0 to image.height - 1
        end
        if mir_x1 < 0 then
            set mir_x1 to 0
        end
        if mir_y1 < 0 then
            set mir_y1 to 0
        end
        if mir_x1 > image.width - 1 then
            set mir_x1 to image.width - 1
        end
        if mir_y1 > image.height - 1 then
            set mir_y1 to image.height - 1
        end
        set mir_fx to source_x - mir_x0
        set mir_fy to source_y - mir_y0
        if mir_fx < 0 then
            set mir_fx to 0
        end
        if mir_fx > 1 then
            set mir_fx to 1
        end
        if mir_fy < 0 then
            set mir_fy to 0
        end
        if mir_fy > 1 then
            set mir_fy to 1
        end
        set mir_p00 to image.pixels[mir_y0 * image.width + mir_x0]
        set mir_p10 to image.pixels[mir_y0 * image.width + mir_x1]
        set mir_p01 to image.pixels[mir_y1 * image.width + mir_x0]
        set mir_p11 to image.pixels[mir_y1 * image.width + mir_x1]
        set mir_v00 to _mir_pixel_values(mir_p00)
        set mir_v10 to _mir_pixel_values(mir_p10)
        set mir_v01 to _mir_pixel_values(mir_p01)
        set mir_v11 to _mir_pixel_values(mir_p11)
        set mir_out to []
        set mir_index to 0
        while mir_index < length(mir_v00)
            set mir_top to mir_v00[mir_index] * (1 - mir_fx) + mir_v10[mir_index] * mir_fx
            set mir_bottom to mir_v01[mir_index] * (1 - mir_fx) + mir_v11[mir_index] * mir_fx
            set mir_value to mir_top * (1 - mir_fy) + mir_bottom * mir_fy
            set mir_out to push(mir_out, mir_value)
            set mir_index to mir_index + 1
        end
        give back _mir_build_pixel(mir_out, mir_p00, should_round)
    end
    to _mir_blank_pixel(image, background)
        set mir_first to image.pixels[0]
        set mir_first_is_list to is_list(mir_first)
        if background is not nothing then
            if mir_first_is_list then
                if is_list(background) then
                    give back _mir_copy_pixel(background)
                end
                give back [background]
            end
            if is_list(background) then
                give back background[0]
            end
            give back background
        end
        if not mir_first_is_list then
            give back 0
        end
        set mir_out to []
        set mir_index to 0
        while mir_index < length(mir_first)
            set mir_out to push(mir_out, 0)
            set mir_index to mir_index + 1
        end
        give back mir_out
    end
    to _mir_rotate_exact(image, turns)
        set image to _mir_normalize(image)
        if turns is 0 then
            give back _mir_copy_image(image)
        end
        set mir_dst_width to image.width
        set mir_dst_height to image.height
        if turns is 1 or turns is 3 then
            set mir_dst_width to image.height
            set mir_dst_height to image.width
        end
        set mir_pixels to []
        set mir_dy to 0
        while mir_dy < mir_dst_height
            set mir_dx to 0
            while mir_dx < mir_dst_width
                set mir_sx to 0
                set mir_sy to 0
                if turns is 1 then
                    set mir_sx to mir_dy
                    set mir_sy to image.height - 1 - mir_dx
                else if turns is 2 then
                    set mir_sx to image.width - 1 - mir_dx
                    set mir_sy to image.height - 1 - mir_dy
                else
                    set mir_sx to image.width - 1 - mir_dy
                    set mir_sy to mir_dx
                end
                set mir_pixel to image.pixels[mir_sy * image.width + mir_sx]
                set mir_pixels to push(mir_pixels, _mir_copy_pixel(mir_pixel))
                set mir_dx to mir_dx + 1
            end
            set mir_dy to mir_dy + 1
        end
        give back {width: mir_dst_width, height: mir_dst_height, pixels: mir_pixels}
    end
    to _mir_normalize_angle(degrees)
        if not is_number(degrees) then
            give back _mir_fail("angle must be a number")
        end
        if not _mir_is_finite(degrees) then
            give back _mir_fail("angle must be a finite number")
        end
        set mir_angle to degrees % 360
        while mir_angle < 0
            set mir_angle to mir_angle + 360
        end
        while mir_angle >= 360
            set mir_angle to mir_angle - 360
        end
        give back mir_angle
    end
    to _mir_rotate_free(image, angle, expand, background)
        set image to _mir_normalize(image)
        if not _mir_is_finite(angle) then
            _mir_fail("angle must be a finite number")
        end
        if not (expand is yes or expand is no) then
            _mir_fail("expand must be yes or no")
        end
        set background to _mir_validate_background(image, background)
        set mir_radians to angle * MIR_PI / 180
        set mir_cos to math.cos(mir_radians)
        set mir_sin to math.sin(mir_radians)
        set mir_abs_cos to math.abs(mir_cos)
        set mir_abs_sin to math.abs(mir_sin)
        set mir_dst_width to image.width
        set mir_dst_height to image.height
        if expand then
            set mir_dst_width to math.ceil(image.width * mir_abs_cos + image.height * mir_abs_sin)
            set mir_dst_height to math.ceil(image.width * mir_abs_sin + image.height * mir_abs_cos)
        end
        if mir_dst_width < 1 then
            set mir_dst_width to 1
        end
        if mir_dst_height < 1 then
            set mir_dst_height to 1
        end
        if mir_dst_width > MIR_MAX_DIMENSION or mir_dst_height > MIR_MAX_DIMENSION then
            _mir_fail("rotated image dimensions must be at most " + to_text(MIR_MAX_DIMENSION))
        end
        if mir_dst_width * mir_dst_height > MIR_MAX_PIXELS then
            _mir_fail("rotated image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        set mir_should_round to _mir_all_whole(image)
        set mir_blank to _mir_blank_pixel(image, background)
        set mir_src_cx to (image.width - 1) / 2
        set mir_src_cy to (image.height - 1) / 2
        set mir_dst_cx to (mir_dst_width - 1) / 2
        set mir_dst_cy to (mir_dst_height - 1) / 2
        set mir_pixels to []
        set mir_dy to 0
        while mir_dy < mir_dst_height
            set mir_dx to 0
            while mir_dx < mir_dst_width
                set mir_ux to mir_dx - mir_dst_cx
                set mir_uy to mir_dy - mir_dst_cy
                set mir_sx to mir_cos * mir_ux + mir_sin * mir_uy + mir_src_cx
                set mir_sy to (0 - mir_sin) * mir_ux + mir_cos * mir_uy + mir_src_cy
                if mir_sx < 0 or mir_sy < 0 or mir_sx > image.width - 1 or mir_sy > image.height - 1 then
                    set mir_pixels to push(mir_pixels, _mir_copy_pixel(mir_blank))
                else
                    set mir_pixel to _mir_bilinear_pixel(image, mir_sx, mir_sy, mir_should_round)
                    set mir_pixels to push(mir_pixels, mir_pixel)
                end
                set mir_dx to mir_dx + 1
            end
            set mir_dy to mir_dy + 1
        end
        give back {width: mir_dst_width, height: mir_dst_height, pixels: mir_pixels}
    end
    to resize_nearest(image, new_width, new_height)
        set mir_image to _mir_normalize(image)
        set mir_width to _mir_positive_int(new_width, "target width")
        set mir_height to _mir_positive_int(new_height, "target height")
        if mir_width * mir_height > MIR_MAX_PIXELS then
            _mir_fail("target image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        set mir_pixels to []
        set mir_y to 0
        while mir_y < mir_height
            set mir_source_y to math.floor((mir_y + 0.5) * mir_image.height / mir_height)
            if mir_source_y > mir_image.height - 1 then
                set mir_source_y to mir_image.height - 1
            end
            set mir_x to 0
            while mir_x < mir_width
                set mir_source_x to math.floor((mir_x + 0.5) * mir_image.width / mir_width)
                if mir_source_x > mir_image.width - 1 then
                    set mir_source_x to mir_image.width - 1
                end
                set mir_pixel to mir_image.pixels[mir_source_y * mir_image.width + mir_source_x]
                set mir_pixels to push(mir_pixels, _mir_copy_pixel(mir_pixel))
                set mir_x to mir_x + 1
            end
            set mir_y to mir_y + 1
        end
        give back {width: mir_width, height: mir_height, pixels: mir_pixels}
    end
    to resize_bilinear(image, new_width, new_height)
        set mir_image to _mir_normalize(image)
        set mir_width to _mir_positive_int(new_width, "target width")
        set mir_height to _mir_positive_int(new_height, "target height")
        if mir_width * mir_height > MIR_MAX_PIXELS then
            _mir_fail("target image must contain at most " + to_text(MIR_MAX_PIXELS) + " pixels")
        end
        set mir_should_round to _mir_all_whole(mir_image)
        set mir_pixels to []
        set mir_y to 0
        while mir_y < mir_height
            set mir_source_y to _mir_source_coord(mir_y, mir_image.height, mir_height)
            set mir_x to 0
            while mir_x < mir_width
                set mir_source_x to _mir_source_coord(mir_x, mir_image.width, mir_width)
                set mir_pixel to _mir_bilinear_pixel(mir_image, mir_source_x, mir_source_y, mir_should_round)
                set mir_pixels to push(mir_pixels, mir_pixel)
                set mir_x to mir_x + 1
            end
            set mir_y to mir_y + 1
        end
        give back {width: mir_width, height: mir_height, pixels: mir_pixels}
    end
    to crop_image(image, x, y, width, height)
        set mir_image to _mir_normalize(image)
        set mir_x to _mir_nonnegative_int(x, "crop x")
        set mir_y to _mir_nonnegative_int(y, "crop y")
        set mir_width to _mir_positive_int(width, "crop width")
        set mir_height to _mir_positive_int(height, "crop height")
        if mir_x >= mir_image.width then
            _mir_fail("crop x is outside the image")
        end
        if mir_y >= mir_image.height then
            _mir_fail("crop y is outside the image")
        end
        set mir_right to mir_x + mir_width
        set mir_bottom to mir_y + mir_height
        if mir_right > mir_image.width then
            set mir_right to mir_image.width
        end
        if mir_bottom > mir_image.height then
            set mir_bottom to mir_image.height
        end
        set mir_out_width to mir_right - mir_x
        set mir_out_height to mir_bottom - mir_y
        set mir_pixels to []
        set mir_dy to 0
        while mir_dy < mir_out_height
            set mir_dx to 0
            while mir_dx < mir_out_width
                set mir_source_x to mir_x + mir_dx
                set mir_source_y to mir_y + mir_dy
                set mir_pixel to mir_image.pixels[mir_source_y * mir_image.width + mir_source_x]
                set mir_pixels to push(mir_pixels, _mir_copy_pixel(mir_pixel))
                set mir_dx to mir_dx + 1
            end
            set mir_dy to mir_dy + 1
        end
        give back {width: mir_out_width, height: mir_out_height, pixels: mir_pixels}
    end
    to rotate_image(image, degrees, expand, background)
        set mir_image to _mir_normalize(image)
        set mir_angle to _mir_normalize_angle(degrees)
        set mir_expand to yes
        if expand is not nothing then
            if not (expand is yes or expand is no) then
                _mir_fail("expand must be yes or no")
            end
            set mir_expand to expand
        end
        if background is not nothing then
            set background to _mir_validate_background(mir_image, background)
        end
        if mir_angle is 0 then
            give back _mir_copy_image(mir_image)
        end
        if mir_angle is 90 then
            give back _mir_rotate_exact(mir_image, 1)
        end
        if mir_angle is 180 then
            give back _mir_rotate_exact(mir_image, 2)
        end
        if mir_angle is 270 then
            give back _mir_rotate_exact(mir_image, 3)
        end
        give back _mir_rotate_free(mir_image, mir_angle, mir_expand, background)
    end
    export resize_bilinear, resize_nearest, crop_image, rotate_image
end
