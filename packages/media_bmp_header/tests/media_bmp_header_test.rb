test "is_bmp_signature accepts BM text and byte lists"
    import media_bmp_header to B
    set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    expect B.is_bmp_signature("BM") to be yes
    expect B.is_bmp_signature([66, 77]) to be yes
    expect B.is_bmp_signature(data) to be yes
    expect B.is_bmp_signature([66, 77, 0, 0]) to be yes
end
test "is_bmp_signature rejects other or short values"
    import media_bmp_header to B
    expect B.is_bmp_signature("BA") to be no
    expect B.is_bmp_signature("bm") to be no
    expect B.is_bmp_signature([66]) to be no
    expect B.is_bmp_signature([]) to be no
    expect B.is_bmp_signature("") to be no
end
test "is_bmp_signature rejects invalid types and bytes without failing"
    import media_bmp_header to B
    expect B.is_bmp_signature(nothing) to be no
    expect B.is_bmp_signature(42) to be no
    expect B.is_bmp_signature({value: 1}) to be no
    expect B.is_bmp_signature([256, 77]) to be no
    expect B.is_bmp_signature([66, 1.5]) to be no
end
test "parse_bmp_header reads a 24-bit BITMAPINFOHEADER"
    import media_bmp_header to B
    set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set header to B.parse_bmp_header(data)
    expect header.signature to be "BM"
    expect header.magic to be [66, 77]
    expect header.file_size to be 70
    expect header.file_size_bytes to be 70
    expect header.reserved1 to be 0
    expect header.reserved2 to be 0
    expect header.data_offset to be 54
    expect header.pixel_offset to be 54
    expect header.offset to be 54
    expect header.dib_header_size to be 40
    expect header.header_size to be 40
    expect header.width to be 2
    expect header.height to be 2
    expect header.height_raw to be 2
    expect header.top_down to be no
    expect header.planes to be 1
    expect header.bit_count to be 24
    expect header.bits_per_pixel to be 24
    expect header.bpp to be 24
    expect header.compression to be 0
    expect header.compression_name to be "BI_RGB"
    expect header.image_size to be 0
    expect header.x_pixels_per_meter to be 2835
    expect header.y_pixels_per_meter to be 2835
    expect header.colors_used to be 0
    expect header.palette_size to be 0
    expect header.colors_important to be 0
end
test "parse_bmp_header reads a 32-bit single pixel image"
    import media_bmp_header to B
    set data to [66, 77, 58, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 32, 0, 0, 0, 0, 0, 4, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set header to B.parse_bmp_header(data)
    expect header.width to be 1
    expect header.height to be 1
    expect header.bit_count to be 32
    expect header.image_size to be 4
    expect header.compression_name to be "BI_RGB"
end
test "parse_bmp_header normalizes top-down heights"
    import media_bmp_header to B
    set data to [66, 77, 102, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 4, 0, 0, 0, 253, 255, 255, 255, 1, 0, 24, 0, 0, 0, 0, 0, 48, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set header to B.parse_bmp_header(data)
    expect header.width to be 4
    expect header.height to be 3
    expect header.height_raw to be -3
    expect header.top_down to be yes
    expect header.image_size to be 48
end
test "parse_bmp_header reads a 12-byte core header"
    import media_bmp_header to B
    set data to [66, 77, 42, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 2, 0, 2, 0, 1, 0, 24, 0]
    set header to B.parse_bmp_header(data)
    expect header.dib_header_size to be 12
    expect header.width to be 2
    expect header.height to be 2
    expect header.height_raw to be 2
    expect header.top_down to be no
    expect header.planes to be 1
    expect header.bit_count to be 24
    expect header.compression to be 0
    expect header.compression_name to be "BI_RGB"
    expect header.image_size to be 0
    expect header.colors_used to be 0
end
test "parse_bmp_header names RLE and bitfield compression"
    import media_bmp_header to B
    set rle_data to [66, 77, 62, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 8, 0, 1, 0, 0, 0, 8, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0]
    set rle to B.parse_bmp_header(rle_data)
    expect rle.bit_count to be 8
    expect rle.compression to be 1
    expect rle.compression_name to be "BI_RLE8"
    expect rle.colors_used to be 2
    expect rle.colors_important to be 2
    set fields_data to [66, 77, 58, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 32, 0, 3, 0, 0, 0, 4, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set fields to B.parse_bmp_header(fields_data)
    expect fields.bit_count to be 32
    expect fields.compression to be 3
    expect fields.compression_name to be "BI_BITFIELDS"
    expect fields.image_size to be 4
end
test "bmp_pixel_offset reads the file header offset"
    import media_bmp_header to B
    set info_data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set only_header to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0]
    set core_data to [66, 77, 42, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 2, 0, 2, 0, 1, 0, 24, 0]
    expect B.bmp_pixel_offset(info_data) to be 54
    expect B.bmp_pixel_offset(only_header) to be 54
    expect B.bmp_pixel_offset(core_data) to be 26
end
test "bmp_dimensions returns width and height"
    import media_bmp_header to B
    set info_data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set wide_data to [66, 77, 58, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 32, 0, 0, 0, 0, 0, 4, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set topdown_data to [66, 77, 102, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 4, 0, 0, 0, 253, 255, 255, 255, 1, 0, 24, 0, 0, 0, 0, 0, 48, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    expect B.bmp_dimensions(info_data) to be {width: 2, height: 2}
    expect B.bmp_dimensions(wide_data) to be {width: 1, height: 1}
    expect B.bmp_dimensions(topdown_data) to be {width: 4, height: 3}
end
test "bmp_pixel_offset rejects a short or non-BMP header"
    import media_bmp_header to B
    set caught to no
    try
        B.bmp_pixel_offset([66, 77, 70, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.bmp_pixel_offset([66, 88, 0, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "parse_bmp_header rejects files shorter than the file header"
    import media_bmp_header to B
    set caught to no
    try
        B.parse_bmp_header([])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.parse_bmp_header([66, 77, 70, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "parse_bmp_header rejects a missing BM signature"
    import media_bmp_header to B
    set caught to no
    try
        B.parse_bmp_header([66, 88, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0])
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "parse_bmp_header rejects a truncated DIB header"
    import media_bmp_header to B
    set only_header to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0]
    set truncated to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0]
    set caught to no
    try
        B.parse_bmp_header(only_header)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.parse_bmp_header(truncated)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "parse_bmp_header rejects an unsupported DIB header size"
    import media_bmp_header to B
    set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 20, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set caught to no
    try
        B.parse_bmp_header(data)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "parse_bmp_header rejects non-positive dimensions"
    import media_bmp_header to B
    set zero_width to [66, 77, 54, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set zero_height to [66, 77, 54, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set caught to no
    try
        B.parse_bmp_header(zero_width)
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.parse_bmp_header(zero_height)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
test "parse_bmp_header rejects non-byte values and wrong types"
    import media_bmp_header to B
    set caught to no
    try
        B.parse_bmp_header([66, 77, 256])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.parse_bmp_header([66, 77, 1.5])
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.parse_bmp_header("not a byte list")
    catch problem
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        B.parse_bmp_header(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end
