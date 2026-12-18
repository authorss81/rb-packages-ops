// Tests for the media_bmp_decode package.
test "row_stride rounds every row up to a four-byte boundary"
    import media_bmp_decode to B
    expect B.row_stride(0, 24) to be 0
    expect B.row_stride(1, 24) to be 4
    expect B.row_stride(2, 24) to be 8
    expect B.row_stride(3, 24) to be 12
    expect B.row_stride(4, 24) to be 12
    expect B.row_stride(5, 24) to be 16
    expect B.row_stride(1, 32) to be 4
    expect B.row_stride(2, 32) to be 8
    expect B.row_stride(3, 32) to be 12
    expect B.row_stride(7, 32) to be 28
    expect B.row_stride(17, 24) to be 52
    expect B.row_stride({width: 3, bit_count: 32}) to be 12
    expect B.row_stride({width: 5, bits_per_pixel: 24}) to be 16
    expect B.row_stride(3) to be 12
end
test "row_stride rejects malformed widths and bit depths"
    import media_bmp_decode to B
    set bad_calls to [
        ["width", -1, 24],
        ["width", 1.5, 24],
        ["width", 1000001, 24],
        ["width", 9007199254740993, 24],
        ["bits", 2, 0],
        ["bits", 2, -24],
        ["bits", 2, 1.5],
        ["record", {height: 2}, 24]
    ]
    for each entry in bad_calls
        set rejected to no
        set message to ""
        try
            B.row_stride(entry[1], entry[2])
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
end
test "parse_bmp_header reads a 24-bit bottom-up BITMAPINFOHEADER"
    import media_bmp_decode to B
    set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set header to B.parse_bmp_header(data)
    expect header.signature to be "BM"
    expect header.magic to be [66, 77]
    expect header.file_size to be 70
    expect header.data_offset to be 54
    expect header.pixel_offset to be 54
    expect header.dib_header_size to be 40
    expect header.width to be 2
    expect header.height to be 2
    expect header.height_raw to be 2
    expect header.top_down to be no
    expect header.bottom_up to be yes
    expect header.planes to be 1
    expect header.bit_count to be 24
    expect header.bits_per_pixel to be 24
    expect header.bpp to be 24
    expect header.bytes_per_pixel to be 3
    expect header.compression to be 0
    expect header.compression_name to be "BI_RGB"
    expect header.row_stride to be 8
    expect header.stride to be 8
    expect header.pixel_data_size to be 16
    expect header.colors_used to be 0
end
test "parse_bmp_header reads a core header and a top-down info header"
    import media_bmp_decode to B
    set core to [66, 77, 30, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 1, 0, 1, 0, 1, 0, 24, 0, 0, 0, 0, 0]
    set core_header to B.parse_bmp_header(core)
    expect core_header.dib_header_size to be 12
    expect core_header.width to be 1
    expect core_header.height to be 1
    expect core_header.top_down to be no
    expect core_header.bit_count to be 24
    expect core_header.compression to be 0
    set top_down to [66, 77, 66, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 3, 0, 0, 0, 255, 255, 255, 255, 1, 0, 24, 0, 0, 0, 0, 0, 12, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set top_header to B.parse_bmp_header(top_down)
    expect top_header.width to be 3
    expect top_header.height to be 1
    expect top_header.height_raw to be -1
    expect top_header.top_down to be yes
    expect top_header.bottom_up to be no
    expect top_header.row_stride to be 12
end
test "parse_bmp_header rejects malformed headers"
    import media_bmp_decode to B
    to mbd_patch(data, offset, values)
        give back chain(take(data, offset), values, skip(data, offset + length(values)))
    end
    set valid to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set bad_inputs to [
        [],
        [66, 77, 70, 0],
        mbd_patch(valid, 0, [66, 88]),
        mbd_patch(valid, 2, [0, 0, 0, 0]),
        mbd_patch(valid, 10, [20, 0, 0, 0]),
        mbd_patch(valid, 14, [20, 0, 0, 0]),
        mbd_patch(valid, 18, [0, 0, 0, 0]),
        mbd_patch(valid, 22, [0, 0, 0, 0]),
        mbd_patch(valid, 26, [2, 0]),
        mbd_patch(valid, 28, [8, 0]),
        mbd_patch(valid, 30, [1, 0, 0, 0]),
        mbd_patch(valid, 46, [1, 0, 0, 0]),
        take(valid, 60),
        "not a BMP file",
        42,
        [66, 77, 256]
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
test "decode_bmp decodes a 24-bit bottom-up BMP with BGR ordering and padding"
    import media_bmp_decode to B
    set header to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set bottom_row to [255, 0, 0, 0, 255, 0, 0, 0]
    set top_row to [0, 0, 255, 255, 255, 255, 0, 0]
    set data to chain(header, bottom_row, top_row)
    set image to B.decode_bmp(data)
    expect image.width to be 2
    expect image.height to be 2
    expect image.top_down to be no
    expect image.bit_count to be 24
    expect image.stride to be 8
    expect image.channels to be 4
    expect image.pixel_count to be 4
    expect image.pixels to be [255, 0, 0, 255, 255, 255, 255, 255, 0, 0, 255, 255, 0, 255, 0, 255]
    expect image.rgba to be image.pixels
    expect image.pixel_lists to be [[255, 0, 0, 255], [255, 255, 255, 255], [0, 0, 255, 255], [0, 255, 0, 255]]
    expect image.rows to be [[255, 0, 0, 255, 255, 255, 255, 255], [0, 0, 255, 255, 0, 255, 0, 255]]
end
test "decode_bmp decodes a top-down 24-bit BMP"
    import media_bmp_decode to B
    set data to [66, 77, 66, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 3, 0, 0, 0, 255, 255, 255, 255, 1, 0, 24, 0, 0, 0, 0, 0, 12, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 0, 255, 0, 255, 0, 0, 0, 0, 0]
    set image to B.decode_bmp(data)
    expect image.width to be 3
    expect image.height to be 1
    expect image.top_down to be yes
    expect image.pixels to be [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255]
end
test "decode_bmp decodes 32-bit BGRA rows with alpha preserved"
    import media_bmp_decode to B
    set header to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 32, 0, 0, 0, 0, 0, 16, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set bottom_row to [255, 0, 0, 128, 0, 255, 0, 64]
    set top_row to [0, 0, 255, 200, 255, 255, 255, 0]
    set image to B.decode_bmp(chain(header, bottom_row, top_row))
    expect image.bit_count to be 32
    expect image.pixels to be [255, 0, 0, 200, 255, 255, 255, 0, 0, 0, 255, 128, 0, 255, 0, 64]
    expect B.read_pixel(image, 0, 0).a to be 200
    expect B.read_pixel(image, 1, 0).a to be 0
    expect B.read_pixel(image, 0, 1).a to be 128
    expect B.read_pixel(image, 1, 1).a to be 64
end
test "decode_bmp decodes a 12-byte core header image"
    import media_bmp_decode to B
    set data to [66, 77, 30, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 1, 0, 1, 0, 1, 0, 24, 0, 0, 0, 255, 0]
    set image to B.decode_bmp(data)
    expect image.width to be 1
    expect image.height to be 1
    expect image.pixels to be [255, 0, 0, 255]
end
test "decode_bmp rejects truncated pixel data and inconsistent sizes"
    import media_bmp_decode to B
    to mbd_patch(data, offset, values)
        give back chain(take(data, offset), values, skip(data, offset + length(values)))
    end
    set header to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set data to chain(header, [255, 0, 0, 0, 255, 0, 0, 0], [0, 0, 255, 255, 255, 255, 0, 0])
    set bad_inputs to [
        take(data, 60),
        mbd_patch(data, 2, [255, 255, 255, 255]),
        mbd_patch(data, 2, [40, 0, 0, 0]),
        mbd_patch(data, 2, [60, 0, 0, 0]),
        mbd_patch(data, 34, [255, 255, 255, 255]),
        mbd_patch(data, 10, [60, 0, 0, 0])
    ]
    for each bad in bad_inputs
        set rejected to no
        set message to ""
        try
            B.decode_bmp(bad)
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
    set ok_before_mutation to B.decode_bmp(data)
    expect ok_before_mutation.width to be 2
    expect length(ok_before_mutation.pixels) to be 16
end
test "decode_bmp accepts text input and rejects invalid byte lists"
    import media_bmp_decode to B
    set data to [66, 77, 30, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 1, 0, 1, 0, 1, 0, 24, 0, 0, 0, 127, 0]
    set image to B.decode_bmp(bytes.text(data))
    expect image.pixels to be [127, 0, 0, 255]
    set rejected to no
    set message to ""
    try
        B.decode_bmp([66, 77, 1.5])
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    set rejected to no
    set message to ""
    try
        B.decode_bmp(nothing)
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
end
test "read_pixel reads decoded images, raw BMP data, and byte offsets"
    import media_bmp_decode to B
    set header to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set data to chain(header, [255, 0, 0, 0, 255, 0, 0, 0], [0, 0, 255, 255, 255, 255, 0, 0])
    set image to B.decode_bmp(data)
    set top_left to B.read_pixel(image, 0, 0)
    expect top_left.r to be 255
    expect top_left.g to be 0
    expect top_left.b to be 0
    expect top_left.a to be 255
    expect top_left.values to be [255, 0, 0, 255]
    set bottom_right to B.read_pixel(image, 1, 1)
    expect bottom_right.r to be 0
    expect bottom_right.g to be 255
    expect bottom_right.b to be 0
    set by_index to B.read_pixel(image, 3)
    expect by_index.g to be 255
    expect by_index.index to be 3
    expect B.read_pixel(data, 0, 0).r to be 255
    set first_file_pixel to B.read_pixel(data, 54)
    expect first_file_pixel.b to be 255
    expect first_file_pixel.a to be 255
    set low_level to B.read_pixel(data, 54, 0, 24)
    expect low_level.b to be 255
    expect low_level.source_offset to be 54
    set rejected to no
    set message to ""
    try
        B.read_pixel(data, 0)
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    set rejected to no
    set message to ""
    try
        B.read_pixel(data, 55)
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    set rejected to no
    set message to ""
    try
        B.read_pixel(data, 60)
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    set rejected to no
    set message to ""
    try
        B.read_pixel(image, 2, 0)
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    set rejected to no
    set message to ""
    try
        B.read_pixel(image, -1, 0)
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
end
test "read_pixel works with nested pixel lists and row records"
    import media_bmp_decode to B
    set image to {width: 2, height: 1, pixels: [[10, 20, 30, 40], [50, 60, 70, 80]]}
    set first to B.read_pixel(image, 0, 0)
    expect first.r to be 10
    expect first.g to be 20
    expect first.b to be 30
    expect first.a to be 40
    set second to B.read_pixel(image, 1, 0)
    expect second.r to be 50
    expect second.a to be 80
end
test "to_rgba converts BGR pixels to RGBA and decoded images to byte lists"
    import media_bmp_decode to B
    expect B.to_rgba([255, 0, 0]) to be [0, 0, 255, 255]
    expect B.to_rgba([0, 255, 0, 128]) to be [0, 255, 0, 128]
    expect B.to_rgba(255, 0, 0) to be [0, 0, 255, 255]
    expect B.to_rgba(255, 0, 0, 64) to be [0, 0, 255, 64]
    set pixel to B.to_rgba({b: 255, g: 0, r: 0, a: 64})
    expect pixel.r to be 0
    expect pixel.g to be 0
    expect pixel.b to be 255
    expect pixel.a to be 64
    expect pixel.values to be [0, 0, 255, 64]
    set nested to B.to_rgba([[255, 0, 0], [0, 255, 0]])
    expect nested to be [[0, 0, 255, 255], [0, 255, 0, 255]]
    set header to [66, 77, 30, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 1, 0, 1, 0, 1, 0, 24, 0, 0, 0, 255, 0]
    set image to B.decode_bmp(header)
    expect B.to_rgba(image) to be [255, 0, 0, 255]
    expect B.to_rgba(header) to be [255, 0, 0, 255]
end
test "to_rgba rejects empty and malformed pixel inputs"
    import media_bmp_decode to B
    set bad_inputs to [
        [nothing, nothing],
        [[1, 2], nothing],
        [{g: 1, r: 2}, nothing],
        [1, 2],
        ["BM", nothing]
    ]
    for each args in bad_inputs
        set rejected to no
        set message to ""
        try
            B.to_rgba(args[0], args[1])
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
end
test "is_bmp_signature accepts BM text and byte lists only"
    import media_bmp_decode to B
    expect B.is_bmp_signature("BM") to be yes
    expect B.is_bmp_signature([66, 77]) to be yes
    expect B.is_bmp_signature([66, 77, 0, 0]) to be yes
    expect B.is_bmp_signature("BA") to be no
    expect B.is_bmp_signature([66]) to be no
    expect B.is_bmp_signature([]) to be no
    expect B.is_bmp_signature(nothing) to be no
    expect B.is_bmp_signature([256, 77]) to be no
    expect B.is_bmp_signature([66, 1.5]) to be no
end
test "to_rgba converts longer flat BGR and BGRA buffers without guessing"
    import media_bmp_decode to B
    expect B.to_rgba([1, 2, 3, 4, 5, 6]) to be [3, 2, 1, 255, 6, 5, 4, 255]
    expect B.to_rgba([1, 2, 3, 4, 5, 6, 7, 8]) to be [3, 2, 1, 4, 7, 6, 5, 8]
    expect B.to_rgba([1, 2, 3, 4, 5, 6], 3) to be [3, 2, 1, 255, 6, 5, 4, 255]
    expect B.to_rgba([1, 2, 3, 4, 5, 6, 7, 8], 4) to be [3, 2, 1, 4, 7, 6, 5, 8]
    expect B.to_rgba([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], "bgr") to be [3, 2, 1, 255, 6, 5, 4, 255, 9, 8, 7, 255, 12, 11, 10, 255]
    expect B.to_rgba([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], "bgra") to be [3, 2, 1, 4, 7, 6, 5, 8, 11, 10, 9, 12]
    set bad_calls to [
        [[1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12], nothing],
        [[1, 2, 3, 4, 5], nothing],
        [[1, 2, 3, 4, 5, 6], 5],
        [[1, 2, 3, 4, 5, 6], "rgba"]
    ]
    for each entry in bad_calls
        set rejected to no
        set message to ""
        try
            B.to_rgba(entry[0], entry[1])
        catch error of Runtime
            set rejected to yes
            set message to to_text(error)
        end
        expect rejected to be yes
        expect text.contains(message, "media_bmp_decode:") to be yes
    end
end
test "to_rgba does not mistake a flat BGR buffer for BMP data"
    import media_bmp_decode to B
    set bgr_like_bmp to [66, 77, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]
    set rgba to B.to_rgba(bgr_like_bmp)
    expect length(rgba) to be 24
    expect rgba[0] to be 1
    expect rgba[1] to be 77
    expect rgba[2] to be 66
    expect rgba[3] to be 255
end
test "read_pixel decodes raw BMP rows 24 and 32 instead of treating them as bit depths"
    import media_bmp_decode to B
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    set width to 60
    set height to 33
    set stride to B.row_stride(width, 24)
    set pixel_size to stride * height
    set file_size to 54 + pixel_size
    set data to chain([66, 77], mbd_u32(file_size), [0, 0, 0, 0], mbd_u32(54), mbd_u32(40), mbd_u32(width), mbd_u32(height), [1, 0, 24, 0], mbd_u32(0), mbd_u32(pixel_size), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0))
    set image_bytes to []
    set row to 0
    while row < height
        set row_bytes to []
        set column to 0
        while column < width
            append("row_bytes", column)
            append("row_bytes", row)
            append("row_bytes", 7)
            set column to column + 1
        end
        while length(row_bytes) < stride
            append("row_bytes", 0)
        end
        for each item in row_bytes
            append("image_bytes", item)
        end
        set row to row + 1
    end
    set data to chain(data, image_bytes)
    set pixel_24 to B.read_pixel(data, 57, 24)
    expect pixel_24.r to be 7
    expect pixel_24.g to be 8
    expect pixel_24.b to be 57
    expect pixel_24.a to be 255
    set pixel_32 to B.read_pixel(data, 57, 32)
    expect pixel_32.r to be 7
    expect pixel_32.g to be 0
    expect pixel_32.b to be 57
end
test "to_rgba rejects malformed nested pixel lists"
    import media_bmp_decode to B
    set bad_images to [
        {width: 1, height: 1, pixels: [[1, 2]]},
        {width: 2, height: 1, pixels: [[1, 2, 3], 42]},
        {width: 1, height: 1, pixels: [[1, 2, 256]]},
        {width: 1, height: 1, pixels: [[1, 2, 3, -1]]},
        {width: 1, height: 1, pixels: [[1, 2, 3, 999]]}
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
end
test "parse_bmp_header enforces dimension and pixel caps"
    import media_bmp_decode to B
    to mbd_u32(value)
        give back [value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 16777216) % 256]
    end
    to mbd_header(width, height)
        give back chain([66, 77], mbd_u32(54), [0, 0, 0, 0], mbd_u32(54), mbd_u32(40), mbd_u32(width), mbd_u32(height), [1, 0, 24, 0], mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0), mbd_u32(0))
    end
    set boundary to B.parse_bmp_header(mbd_header(1000, 1000))
    expect boundary.width to be 1000
    expect boundary.height to be 1000
    set rejected to no
    set message to ""
    try
        B.parse_bmp_header(mbd_header(1001, 1000))
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    set rejected to no
    set message to ""
    try
        B.decode_bmp(mbd_header(1001, 1000))
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
    set rejected to no
    set message to ""
    try
        B.parse_bmp_header(mbd_header(1000001, 1))
    catch error of Runtime
        set rejected to yes
        set message to to_text(error)
    end
    expect rejected to be yes
    expect text.contains(message, "media_bmp_decode:") to be yes
end
