// Hardening tests for the media_bmp_decode package.
//
// These tests extend the original suite without changing or deleting it. They
// cover arbitrary-width stride padding, non-zero row padding, top-down 32-bit
// alpha images, extended DIB headers, tolerated gaps and trailing bytes, and a
// broad matrix of malformed headers and truncated pixel data.
test "row_stride aligns every width from one through sixty-four"
    import media_bmp_decode to B
    set width to 1
    while width <= 64
        expect B.row_stride(width, 24) to be math.floor((width * 3 + 3) / 4) * 4
        expect B.row_stride(width, 32) to be width * 4
        set width to width + 1
    end
    expect B.row_stride({width: 7, bpp: 24}) to be 24
    expect B.row_stride({width: 7, bits_per_pixel: 32}) to be 28
    expect B.row_stride(1001, 24) to be 3004
    expect B.row_stride(999999, 24) to be 3000000
    expect B.row_stride(1000000, 24) to be 3000000
    expect B.row_stride(1000000, 32) to be 4000000
    set rejected to no
    set message to ""
    try
        B.row_stride(1000001, 24)
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
end
test "decode_bmp handles 24-bit bottom-up rows with non-zero padding at width five"
    import media_bmp_decode to B
    to mbd_u16(value)
        give back [value % 256, math.floor(value / 256) % 256]
    end
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    set width to 5
    set height to 2
    set stride to B.row_stride(width, 24)
    set pixel_size to stride * height
    set file_size to 54 + pixel_size
    set header to chain([66, 77], mbd_u32(file_size), mbd_u16(0), mbd_u16(0), mbd_u32(54), mbd_u32(40), mbd_u32(width), mbd_u32(height), mbd_u16(1), mbd_u16(24), mbd_u32(0), mbd_u32(pixel_size), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0))
    set bottom_row to [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 0]
    set top_row to [16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 99]
    set image to B.decode_bmp(chain(header, bottom_row, top_row))
    expect image.width to be 5
    expect image.height to be 2
    expect image.stride to be 16
    expect length(image.pixels) to be 40
    expect take(image.pixels, 4) to be [18, 17, 16, 255]
    expect image.pixels[16] to be 30
    expect image.pixels[17] to be 29
    expect image.pixels[18] to be 28
    expect image.pixels[19] to be 255
    expect image.pixels[20] to be 3
    expect image.pixels[21] to be 2
    expect image.pixels[22] to be 1
    expect image.pixels[23] to be 255
    set top_right to B.read_pixel(image, 4, 0)
    expect top_right.r to be 30
    expect top_right.g to be 29
    expect top_right.b to be 28
    expect top_right.a to be 255
    set bottom_left to B.read_pixel(image, 0, 1)
    expect bottom_left.r to be 3
    expect bottom_left.g to be 2
    expect bottom_left.b to be 1
    expect B.to_rgba(image) to be image.pixels
end
test "decode_bmp handles a top-down 32-bit image with alpha and zero image size"
    import media_bmp_decode to B
    to mbd_u16(value)
        give back [value % 256, math.floor(value / 256) % 256]
    end
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    to mbd_s32(value)
        set raw to value
        if value < 0 then
            set raw to 4294967296 + value
        end
        give back mbd_u32(raw)
    end
    set width to 3
    set height to 2
    set stride to B.row_stride(width, 32)
    set pixel_size to stride * height
    set file_size to 54 + pixel_size
    set header to chain([66, 77], mbd_u32(file_size), mbd_u16(0), mbd_u16(0), mbd_u32(54), mbd_u32(40), mbd_u32(width), mbd_s32(0 - height), mbd_u16(1), mbd_u16(32), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0))
    set top_row to [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]
    set bottom_row to [13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24]
    set image to B.decode_bmp(chain(header, top_row, bottom_row))
    expect image.height to be 2
    expect image.top_down to be yes
    expect image.bottom_up to be no
    expect image.bit_count to be 32
    expect image.row_stride to be 12
    expect image.pixels to be [3, 2, 1, 4, 7, 6, 5, 8, 11, 10, 9, 12, 15, 14, 13, 16, 19, 18, 17, 20, 23, 22, 21, 24]
    expect B.read_pixel(image, 2, 0).a to be 12
    expect B.read_pixel(image, 0, 1).a to be 16
    expect B.read_pixel(image, 2, 1).a to be 24
    expect B.read_pixel(image, 5).values to be [23, 22, 21, 24]
    expect B.to_rgba(image) to be image.pixels
end
test "parse_bmp_header accepts extended DIB header sizes for BI_RGB bitmaps"
    import media_bmp_decode to B
    to mbd_u16(value)
        give back [value % 256, math.floor(value / 256) % 256]
    end
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    to mbd_bmp(dib_size)
        set dib to chain(mbd_u32(dib_size), mbd_u32(1), mbd_u32(1), mbd_u16(1), mbd_u16(24), mbd_u32(0), mbd_u32(4), mbd_u32(2835), mbd_u32(2835), mbd_u32(0), mbd_u32(0))
        while length(dib) < dib_size
            append("dib", 0)
        end
        set file_size to 14 + dib_size + 4
        give back chain([66, 77], mbd_u32(file_size), mbd_u16(0), mbd_u16(0), mbd_u32(14 + dib_size), dib, [10, 20, 30, 0])
    end
    for each dib_size in [52, 56, 64, 108, 124]
        set data to mbd_bmp(dib_size)
        set header to B.parse_bmp_header(data)
        expect header.dib_header_size to be dib_size
        expect header.header_end to be 14 + dib_size
        expect header.data_offset to be 14 + dib_size
        expect header.width to be 1
        expect header.height to be 1
        expect header.bit_count to be 24
        expect header.compression to be 0
        expect header.row_stride to be 4
        expect header.pixel_data_size to be 4
        set image to B.decode_bmp(data)
        expect image.pixels to be [30, 20, 10, 255]
    end
    set rejected to no
    set message to ""
    try
        B.parse_bmp_header(take(mbd_bmp(56), 40))
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
end
test "decode_bmp tolerates a gap before pixels and trailing bytes after the declared size"
    import media_bmp_decode to B
    to mbd_u16(value)
        give back [value % 256, math.floor(value / 256) % 256]
    end
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    to mbd_dib(width, height, bit_count, image_size)
        give back chain(mbd_u32(40), mbd_u32(width), mbd_u32(height), mbd_u16(1), mbd_u16(bit_count), mbd_u32(0), mbd_u32(image_size), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0))
    end
    set gap_header to chain([66, 77], mbd_u32(64), mbd_u16(0), mbd_u16(0), mbd_u32(60), mbd_dib(1, 1, 24, 4))
    set gap_data to chain(gap_header, [0, 0, 0, 0, 0, 0], [7, 8, 9, 0])
    set gap_image to B.decode_bmp(gap_data)
    expect gap_image.data_offset to be 60
    expect gap_image.pixels to be [9, 8, 7, 255]
    set trailing_header to chain([66, 77], mbd_u32(58), mbd_u16(0), mbd_u16(0), mbd_u32(54), mbd_dib(1, 1, 24, 4))
    set trailing_data to chain(trailing_header, [7, 8, 9, 0], [1, 2, 3, 4, 5, 6, 7])
    set trailing_header_record to B.parse_bmp_header(trailing_data)
    expect trailing_header_record.file_size to be 58
    set trailing_image to B.decode_bmp(trailing_data)
    expect trailing_image.pixels to be [9, 8, 7, 255]
end
test "parse_bmp_header rejects malformed planes, depths, compression, palettes, and sizing"
    import media_bmp_decode to B
    to mbd_u16(value)
        give back [value % 256, math.floor(value / 256) % 256]
    end
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    to mbd_patch(data, offset, values)
        give back chain(take(data, offset), values, skip(data, offset + length(values)))
    end
    set valid to chain([66, 77], mbd_u32(58), mbd_u16(0), mbd_u16(0), mbd_u32(54), mbd_u32(40), mbd_u32(1), mbd_u32(1), mbd_u16(1), mbd_u16(24), mbd_u32(0), mbd_u32(4), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0), [10, 20, 30, 0])
    set bad_inputs to [
        mbd_patch(valid, 26, mbd_u16(0)),
        mbd_patch(valid, 26, mbd_u16(2)),
        mbd_patch(valid, 28, mbd_u16(1)),
        mbd_patch(valid, 28, mbd_u16(4)),
        mbd_patch(valid, 28, mbd_u16(8)),
        mbd_patch(valid, 28, mbd_u16(16)),
        mbd_patch(valid, 28, mbd_u16(48)),
        mbd_patch(valid, 30, mbd_u32(1)),
        mbd_patch(valid, 30, mbd_u32(2)),
        mbd_patch(valid, 30, mbd_u32(3)),
        mbd_patch(valid, 30, mbd_u32(4)),
        mbd_patch(valid, 30, mbd_u32(5)),
        mbd_patch(valid, 30, mbd_u32(6)),
        mbd_patch(valid, 46, mbd_u32(1)),
        mbd_patch(valid, 46, mbd_u32(256)),
        mbd_patch(valid, 14, mbd_u32(13)),
        mbd_patch(valid, 14, mbd_u32(16)),
        mbd_patch(valid, 14, mbd_u32(20)),
        mbd_patch(valid, 14, mbd_u32(36)),
        mbd_patch(valid, 14, mbd_u32(41)),
        mbd_patch(valid, 14, mbd_u32(56)),
        mbd_patch(valid, 14, mbd_u32(128)),
        mbd_patch(valid, 18, mbd_u32(0)),
        mbd_patch(valid, 22, mbd_u32(0)),
        mbd_patch(valid, 18, mbd_u32(4294967295)),
        mbd_patch(valid, 18, mbd_u32(1000001)),
        mbd_patch(valid, 22, mbd_u32(2147483648)),
        mbd_patch(mbd_patch(valid, 18, mbd_u32(1001)), 22, mbd_u32(1000)),
        mbd_patch(valid, 2, mbd_u32(0)),
        mbd_patch(valid, 2, mbd_u32(40)),
        mbd_patch(valid, 2, mbd_u32(200)),
        mbd_patch(valid, 10, mbd_u32(53)),
        mbd_patch(valid, 10, mbd_u32(59)),
        mbd_patch(valid, 0, [66, 88]),
        take(valid, 57)
    ]
    for each data in bad_inputs
        set rejected to no
        set message to ""
        try
            B.parse_bmp_header(data)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
end
test "decode_bmp rejects inconsistent file sizes and truncated pixel data"
    import media_bmp_decode to B
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    to mbd_patch(data, offset, values)
        give back chain(take(data, offset), values, skip(data, offset + length(values)))
    end
    set valid to chain([66, 77], mbd_u32(58), [0, 0, 0, 0], mbd_u32(54), mbd_u32(40), mbd_u32(1), mbd_u32(1), [1, 0, 24, 0], mbd_u32(0), mbd_u32(4), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0), [10, 20, 30, 0])
    set bad_inputs to [
        mbd_patch(valid, 2, mbd_u32(57)),
        mbd_patch(valid, 2, mbd_u32(55)),
        mbd_patch(valid, 34, mbd_u32(4294967295)),
        mbd_patch(take(valid, 57), 2, mbd_u32(57))
    ]
    for each data in bad_inputs
        set rejected to no
        set message to ""
        try
            B.decode_bmp(data)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
end
test "decode_bmp rejects every truncated prefix of a padded 24-bit image"
    import media_bmp_decode to B
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    to mbd_patch(data, offset, values)
        give back chain(take(data, offset), values, skip(data, offset + length(values)))
    end
    set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 0, 0, 0, 255, 0, 0, 0, 0, 0, 255, 255, 255, 255, 0, 0]
    set full to B.decode_bmp(data)
    expect full.width to be 2
    expect full.height to be 2
    expect length(full.pixels) to be 16
    set cut to 54
    while cut < length(data)
        set truncated to mbd_patch(take(data, cut), 2, mbd_u32(cut))
        set parsed to no
        try
            B.parse_bmp_header(truncated)
            set parsed to yes
        catch error of Runtime
            set parsed to no
        end
        expect parsed to be yes
        set rejected to no
        set message to ""
        try
            B.decode_bmp(truncated)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
        set cut to cut + 1
    end
end
test "row_stride rejects unsupported bit depths and caps stride length"
    import media_bmp_decode to B
    set bad_bits to [1, 2, 8, 15, 16, 23, 25, 31, 33, 48, 64, 1000000000]
    for each bits in bad_bits
        set rejected to no
        set message to ""
        try
            B.row_stride(10, bits)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set rejected to no
    set message to ""
    try
        B.row_stride({width: 10, bpp: 1000000000})
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    expect B.row_stride(1000000, 24) to be 3000000
    expect B.row_stride(1000000, 32) to be 4000000
end
test "to_rgba rejects fractional and out-of-range channels on every path"
    import media_bmp_decode to B
    set bad_pixels to [
        [256, 0, 0],
        [0, 256, 0],
        [0, 0, 256],
        [-1, 0, 0],
        [0, -1, 0],
        [0, 0, -1],
        [1.5, 0, 0],
        [0, 2.5, 0],
        [0, 0, 3.5],
        [0, 0, 0, 1000],
        [0, 0, 0, -1],
        [0, 0, 0, 1.5]
    ]
    for each pixel in bad_pixels
        set rejected to no
        set message to ""
        try
            B.to_rgba(pixel)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set bad_numeric to [
        [256, 0, 0, nothing],
        [0, 256, 0, nothing],
        [0, 0, 256, nothing],
        [-1, 0, 0, nothing],
        [1.5, 0, 0, nothing],
        [0, 0, 0, 1000],
        [0, 0, 0, -1],
        [0, 0, 0, 1.5]
    ]
    for each args in bad_numeric
        set rejected to no
        set message to ""
        try
            B.to_rgba(args[0], args[1], args[2], args[3])
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set bad_records to [
        {b: 256, g: 0, r: 0},
        {b: 0, g: 256, r: 0},
        {b: 0, g: 0, r: 256},
        {b: -1, g: 0, r: 0},
        {b: 1.5, g: 0, r: 0},
        {b: 0, g: 0, r: 0, a: 1000},
        {b: 0, g: 0, r: 0, a: -1},
        {b: 0, g: 0, r: 0, a: 1.5},
        {b: 0, g: 0, r: 0, alpha: 999},
        {r: 0, g: 0}
    ]
    for each record in bad_records
        set rejected to no
        set message to ""
        try
            B.to_rgba(record)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set bad_images to [
        {width: 1, height: 1, rgba: [1.5, 0, 0, 255]},
        {width: 1, height: 1, rgba: [1, 2, 300, 255]},
        {width: 1, height: 1, pixels: [1, 2, 3, -1]},
        {width: 1, height: 1, pixels: [1, 2, 3, 999]},
        {width: 1, height: 1, data: [1, 2, 3, 4.5]},
        {width: 1, height: 1, pixels: [[1, 2, 300, 255]]},
        {width: 1, height: 1, pixels: [[1, 2, 3, 1.5]]}
    ]
    for each image in bad_images
        set rejected to no
        set message to ""
        try
            B.to_rgba(image)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set bad_flats to [
        [1, 2, 300],
        [1, 2, -1],
        [1, 2, 3, 4, 5, 6.5],
        [1, 2, 3, 4, 5, -1]
    ]
    for each flat in bad_flats
        set rejected to no
        set message to ""
        try
            B.to_rgba(flat)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
end
test "to_rgba rejects non-finite channel inputs"
    import media_bmp_decode to B
    set rejected to no
    set message to ""
    try
        B.to_rgba(1e309, 0, 0)
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "finite") to be yes
    set rejected to no
    set message to ""
    try
        set huge to 1e308
        B.to_rgba([huge * huge, 0, 0])
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "finite") to be yes
end
test "read_pixel validates crafted image channels and records"
    import media_bmp_decode to B
    set bad_images to [
        {width: 1, height: 1, rgba: [1.5, 0, 0, 255]},
        {width: 1, height: 1, rgba: [1, 2, 300, 255]},
        {width: 1, height: 1, pixels: [1, 2, 3, -1]},
        {width: 1, height: 1, pixels: [1, 2, 3, 999]},
        {width: 1, height: 1, data: [1, 2, 3, 4.5]},
        {width: 1, height: 1, pixels: [[1, 2, 300, 255]]},
        {width: 1, height: 1, pixels: [[1, 2, 3, 1.5]]},
        {width: 1, height: 1, pixels: [{r: 300, g: 0, b: 0}]},
        {width: 1, height: 1, pixels: [{r: 1.5, g: 0, b: 0}]},
        {width: 1, height: 1, pixels: [{r: 1, g: 0}]},
        {width: 1, height: 1, pixels: [{r: 0, g: 0, b: 0, a: 999}]},
        {width: 1, height: 1, pixels: [{r: 0, g: 0, b: 0, alpha: -1}]}
    ]
    for each image in bad_images
        set rejected to no
        set message to ""
        try
            B.read_pixel(image, 0, 0)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set good_record to B.read_pixel({width: 1, height: 1, pixels: [{r: 1, g: 2, b: 3, a: 4}]}, 0, 0)
    expect good_record.values to be [1, 2, 3, 4]
    set good_default_alpha to B.read_pixel({width: 1, height: 1, pixels: [{r: 1, g: 2, b: 3}]}, 0, 0)
    expect good_default_alpha.a to be 255
end
test "to_rgba rejects malformed BMP-like buffers instead of treating them as BGR"
    import media_bmp_decode to B
    to mbd_u16(value)
        give back [value % 256, math.floor(value / 256) % 256]
    end
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    to mbd_patch(data, offset, values)
        give back chain(take(data, offset), values, skip(data, offset + length(values)))
    end
    set valid to chain([66, 77], mbd_u32(58), mbd_u16(0), mbd_u16(0), mbd_u32(54), mbd_u32(40), mbd_u32(1), mbd_u32(1), mbd_u16(1), mbd_u16(24), mbd_u32(0), mbd_u32(4), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0), [10, 20, 30, 0])
    expect B.to_rgba(valid) to be [30, 20, 10, 255]
    set bad_bmps to [
        mbd_patch(valid, 2, mbd_u32(0)),
        mbd_patch(valid, 2, mbd_u32(200)),
        mbd_patch(valid, 10, mbd_u32(53)),
        mbd_patch(valid, 10, mbd_u32(59)),
        mbd_patch(valid, 14, mbd_u32(13)),
        mbd_patch(valid, 14, mbd_u32(999)),
        mbd_patch(valid, 18, mbd_u32(0)),
        mbd_patch(valid, 22, mbd_u32(0)),
        mbd_patch(valid, 26, mbd_u16(2)),
        mbd_patch(valid, 28, mbd_u16(8)),
        mbd_patch(valid, 30, mbd_u32(1)),
        mbd_patch(valid, 46, mbd_u32(1)),
        take(valid, 18),
        take(valid, 30),
        take(valid, 40)
    ]
    for each data in bad_bmps
        set rejected to no
        set message to ""
        try
            B.to_rgba(data)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set text_rejected to no
    set message to ""
    try
        B.to_rgba(bytes.text(take(valid, 20)))
    catch error of Runtime
        set text_rejected to yes
        set message to to_text(error)
    end
    expect text_rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    set bgr_like_bmp to [66, 77, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]
    set bgr_rgba to B.to_rgba(bgr_like_bmp)
    expect length(bgr_rgba) to be 24
    expect bgr_rgba[0] to be 1
    expect bgr_rgba[1] to be 77
    expect bgr_rgba[2] to be 66
    expect bgr_rgba[3] to be 255
end
test "to_rgba enforces decoded image buffer dimensions"
    import media_bmp_decode to B
    set bad_images to [
        {width: 2, height: 2, rgba: [1, 2, 3, 4]},
        {width: 2, height: 2, rgba: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20]},
        {width: 2, height: 2, pixels: [1, 2, 3]},
        {width: 2, height: 2, pixels: [[1, 2, 3, 4]]},
        {width: 2, height: 2, pixels: []},
        {width: 2, height: 2, data: [1, 2, 3]},
        {width: 1, rgba: [1, 2, 3, 255]},
        {height: 1, rgba: [1, 2, 3, 255]}
    ]
    for each image in bad_images
        set rejected to no
        set message to ""
        try
            B.to_rgba(image)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set nested to B.to_rgba({width: 2, height: 1, pixels: [[1, 2, 3, 4], [5, 6, 7, 8]]})
    expect nested to be [1, 2, 3, 4, 5, 6, 7, 8]
    set split to B.to_rgba({width: 2, height: 1, pixels: [1, 2, 3, 4, 5, 6, 7, 8]})
    expect split to be [1, 2, 3, 4, 5, 6, 7, 8]
end
test "to_rgba treats small-field BM-prefixed buffers as raw BGR pixels"
    import media_bmp_decode to B
    set small_fields to [
        [66, 77, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        [66, 77, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
        [66, 77, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    ]
    for each data in small_fields
        set rgba to B.to_rgba(data)
        expect length(rgba) to be math.floor(length(data) / 3) * 4
        expect rgba[0] to be data[2]
        expect rgba[1] to be data[1]
        expect rgba[2] to be data[0]
        expect rgba[3] to be 255
    end
end
test "decode_bmp handles a full-cap image larger than one million bytes"
    import media_bmp_decode to B
    to mbd_big_u16(value)
        give back [value % 256, math.floor(value / 256) % 256]
    end
    to mbd_big_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    set width to 1000
    set height to 1000
    set stride to B.row_stride(width, 24)
    set pixel_size to stride * height
    set file_size to 54 + pixel_size
    set header to chain([66, 77], mbd_big_u32(file_size), mbd_big_u16(0), mbd_big_u16(0), mbd_big_u32(54), mbd_big_u32(40), mbd_big_u32(width), mbd_big_u32(height), mbd_big_u16(1), mbd_big_u16(24), mbd_big_u32(0), mbd_big_u32(pixel_size), mbd_big_u32(0), mbd_big_u32(0), mbd_big_u32(0), mbd_big_u32(0))
    set large_pixels to [0, 0, 0, 0, 0, 0, 0, 0]
    set i to 0
    while i < 19
        set large_pixels to chain(large_pixels, large_pixels)
        set i to i + 1
    end
    set data to chain(header, take(large_pixels, pixel_size))
    expect length(data) to be 3000054
    set image to B.decode_bmp(data)
    expect image.width to be 1000
    expect image.height to be 1000
    expect image.pixel_count to be 1000000
    expect length(image.pixels) to be 4000000
    expect take(image.pixels, 4) to be [0, 0, 0, 255]
    expect length(image.rows) to be 0
end
test "to_rgba validates RGBA buffers larger than one million bytes"
    import media_bmp_decode to B
    set large_buffer to [0, 0, 0, 0, 0, 0, 0, 0]
    set i to 0
    while i < 17
        set large_buffer to chain(large_buffer, large_buffer)
        set i to i + 1
    end
    expect length(large_buffer) to be 1048576
    set image to {width: 262144, height: 1, rgba: large_buffer}
    set rgba to B.to_rgba(image)
    expect length(rgba) to be 1048576
    expect rgba[1048575] to be 0
end
test "to_rgba converts flat buffers larger than one million bytes"
    import media_bmp_decode to B
    set large_buffer to [0, 0, 0, 0, 0, 0, 0, 0]
    set i to 0
    while i < 17
        set large_buffer to chain(large_buffer, large_buffer)
        set i to i + 1
    end
    expect length(large_buffer) to be 1048576
    set rgba to B.to_rgba(large_buffer, 4)
    expect length(rgba) to be 1048576
    expect rgba[1048575] to be 0
end
