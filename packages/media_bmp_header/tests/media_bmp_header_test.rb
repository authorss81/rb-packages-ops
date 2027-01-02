test "is_bmp_signature accepts BM text and byte lists"
    import media_bmp_header to B
    set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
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
    set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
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
    set data to [66, 77, 58, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 32, 0, 0, 0, 0, 0, 4, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set header to B.parse_bmp_header(data)
    expect header.width to be 1
    expect header.height to be 1
    expect header.bit_count to be 32
    expect header.image_size to be 4
    expect header.compression_name to be "BI_RGB"
end

test "parse_bmp_header normalizes top-down heights"
    import media_bmp_header to B
    set data to [66, 77, 102, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 4, 0, 0, 0, 253, 255, 255, 255, 1, 0, 24, 0, 0, 0, 0, 0, 48, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set header to B.parse_bmp_header(data)
    expect header.width to be 4
    expect header.height to be 3
    expect header.height_raw to be -3
    expect header.top_down to be yes
    expect header.image_size to be 48
end

test "parse_bmp_header reads a 12-byte core header"
    import media_bmp_header to B
    set data to [66, 77, 42, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 2, 0, 2, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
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

test "parse_bmp_header names RLE, bitfield, and embedded stream compression"
    import media_bmp_header to B
    set rle_data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 62, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 8, 0, 1, 0, 0, 0, 8, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set rle to B.parse_bmp_header(rle_data)
    expect rle.bit_count to be 8
    expect rle.compression to be 1
    expect rle.compression_name to be "BI_RLE8"
    expect rle.colors_used to be 2
    expect rle.colors_important to be 2
    set fields_data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 66, 0, 0, 0, 40, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 32, 0, 3, 0, 0, 0, 4, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 255, 0, 0, 255, 0, 0, 255, 0, 0, 0, 0, 0, 0, 0]
    set fields to B.parse_bmp_header(fields_data)
    expect fields.bit_count to be 32
    expect fields.compression to be 3
    expect fields.compression_name to be "BI_BITFIELDS"
    expect fields.image_size to be 4
    set jpeg_data to [66, 77, 58, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 4, 0, 0, 0, 4, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set jpeg to B.parse_bmp_header(jpeg_data)
    expect jpeg.compression to be 4
    expect jpeg.compression_name to be "BI_JPEG"
end

test "bmp_pixel_offset validates the complete structure"
    import media_bmp_header to B
    set info_data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set core_data to [66, 77, 42, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 2, 0, 2, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    expect B.bmp_pixel_offset(info_data) to be 54
    expect B.bmp_pixel_offset(core_data) to be 26
    set only_header to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0]
    set caught to no
    set message to ""
    try
        B.bmp_pixel_offset(only_header)
    catch error of Runtime problem
        set caught to yes
        set message to problem.message
    end
    expect caught to be yes
    expect contains(message, "media_bmp_header:") to be yes
    expect contains(message, "BMP DIB header is truncated") to be yes
end

test "bmp_dimensions returns width and height"
    import media_bmp_header to B
    set info_data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set wide_data to [66, 77, 58, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 32, 0, 0, 0, 0, 0, 4, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set topdown_data to [66, 77, 102, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 4, 0, 0, 0, 253, 255, 255, 255, 1, 0, 24, 0, 0, 0, 0, 0, 48, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    expect B.bmp_dimensions(info_data) to be {width: 2, height: 2}
    expect B.bmp_dimensions(wide_data) to be {width: 1, height: 1}
    expect B.bmp_dimensions(topdown_data) to be {width: 4, height: 3}
end

test "parse_bmp_header rejects short, non-BMP, and malformed DIB inputs with reasons"
    import media_bmp_header to B
    to expect_reject(data, fragment)
        set caught to no
        set message to ""
        try
            B.parse_bmp_header(data)
        catch error of Runtime problem
            set caught to yes
            set message to problem.message
        end
        expect caught to be yes
        expect contains(message, "media_bmp_header:") to be yes
        expect contains(message, fragment) to be yes
    end
    expect_reject([], "BMP file header requires at least 14 bytes")
    expect_reject([66, 77, 70, 0], "BMP file header requires at least 14 bytes")
    expect_reject([66, 88, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0], "invalid BMP signature; expected BM")
    expect_reject([66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0], "BMP DIB header is truncated")
    expect_reject([66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0], "BMP info header is truncated")
    expect_reject([66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 20, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0], "unsupported BMP DIB header size 20")
end

test "parse_bmp_header rejects non-positive dimensions with reasons"
    import media_bmp_header to B
    set base to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    to put_u32(base, offset, value)
        set out to []
        set i to 0
        while i < length(base)
            if i is offset then
                set out to push(out, value mod 256)
            else if i is offset + 1 then
                set out to push(out, math.floor(value / 256) mod 256)
            else if i is offset + 2 then
                set out to push(out, math.floor(value / 65536) mod 256)
            else if i is offset + 3 then
                set out to push(out, math.floor(value / 16777216) mod 256)
            else
                set out to push(out, base[i])
            end
            set i to i + 1
        end
        give back out
    end
    to expect_reject(data, fragment)
        set caught to no
        set message to ""
        try
            B.parse_bmp_header(data)
        catch error of Runtime problem
            set caught to yes
            set message to problem.message
        end
        expect caught to be yes
        expect contains(message, fragment) to be yes
    end
    expect_reject(put_u32(base, 18, 0), "BMP width must be positive")
    expect_reject(put_u32(base, 18, 4294967295), "BMP width must be positive")
    expect_reject(put_u32(base, 22, 0), "BMP height must be non-zero")
    expect_reject(put_u32(base, 22, 2147483648), "BMP height is out of range")
end

test "parse_bmp_header rejects non-byte values and wrong types with reasons"
    import media_bmp_header to B
    to expect_reject(data, fragment)
        set caught to no
        set message to ""
        try
            B.parse_bmp_header(data)
        catch error of Runtime problem
            set caught to yes
            set message to problem.message
        end
        expect caught to be yes
        expect contains(message, "media_bmp_header:") to be yes
        expect contains(message, fragment) to be yes
    end
    expect_reject([66, 77, 256], "byte at index 2 must be a whole number between 0 and 255")
    expect_reject([66, 77, 1.5], "byte at index 2 must be a whole number between 0 and 255")
    expect_reject("not a byte list", "invalid BMP signature; expected BM")
    expect_reject(42, "data must be text or a list of byte values")
end

test "is_bmp_signature rejects non-finite, nil, boolean, sparse, and Unicode edge cases"
    import media_bmp_header to B
    expect B.is_bmp_signature(nothing) to be no
    expect B.is_bmp_signature(yes) to be no
    expect B.is_bmp_signature(no) to be no
    expect B.is_bmp_signature([66, nothing]) to be no
    expect B.is_bmp_signature([66, yes]) to be no
    expect B.is_bmp_signature([66, []]) to be no
    expect B.is_bmp_signature("B☃") to be no
    expect B.is_bmp_signature("BM☃") to be yes
    // Host boundary: non-finite construction must fail with the host reason
    // instead of being silently accepted through a catch-all.
    set rejected to 0
    set leaked to 0
    try
        set nan_probe to to_number("NaN")
        set leaked to leaked + 1
    catch error of Runtime problem
        set rejected to rejected + 1
        expect contains(problem.message, "NaN is not a finite number") to be yes
    end
    try
        set inf_probe to to_number("Infinity")
        set leaked to leaked + 1
    catch error of Runtime problem
        set rejected to rejected + 1
        expect contains(problem.message, "infinity is not a finite number") to be yes
    end
    expect rejected to be 2
    expect leaked to be 0
    expect B._mbh_is_byte(0) to be yes
    expect B._mbh_is_byte(255) to be yes
    expect B._mbh_is_byte(256) to be no
    expect B._mbh_is_byte(nothing) to be no
end

test "parse_bmp_header rejects nothing, booleans, sparse lists, and Unicode text"
    import media_bmp_header to B
    to expect_reject(data, fragment)
        set caught to no
        set message to ""
        try
            B.parse_bmp_header(data)
        catch error of Runtime problem
            set caught to yes
            set message to problem.message
        end
        expect caught to be yes
        expect contains(message, "media_bmp_header:") to be yes
        expect contains(message, fragment) to be yes
    end
    expect_reject(nothing, "data must be text or a list of byte values")
    expect_reject(yes, "data must be text or a list of byte values")
    expect_reject(no, "data must be text or a list of byte values")
    expect_reject("not a byte list", "invalid BMP signature; expected BM")
    expect_reject("B☃", "BMP file header requires at least 14 bytes")
    expect_reject([66, 77, nothing], "byte at index 2 must be a whole number between 0 and 255")
    expect_reject([66, 77, yes], "byte at index 2 must be a whole number between 0 and 255")
    expect_reject([66, 77, []], "byte at index 2 must be a whole number between 0 and 255")
    expect_reject([66, 77, 1.5], "byte at index 2 must be a whole number between 0 and 255")
end

test "parse_bmp_header validates offsets, file size, planes, and bit depth"
    import media_bmp_header to B
    to put_u16(base, offset, value)
        set out to []
        set i to 0
        while i < length(base)
            if i is offset then
                set out to push(out, value mod 256)
            else if i is offset + 1 then
                set out to push(out, math.floor(value / 256) mod 256)
            else
                set out to push(out, base[i])
            end
            set i to i + 1
        end
        give back out
    end
    to put_u32(base, offset, value)
        set out to []
        set i to 0
        while i < length(base)
            if i is offset then
                set out to push(out, value mod 256)
            else if i is offset + 1 then
                set out to push(out, math.floor(value / 256) mod 256)
            else if i is offset + 2 then
                set out to push(out, math.floor(value / 65536) mod 256)
            else if i is offset + 3 then
                set out to push(out, math.floor(value / 16777216) mod 256)
            else
                set out to push(out, base[i])
            end
            set i to i + 1
        end
        give back out
    end
    to padded(base, total_length)
        set out to base
        while length(out) < total_length
            set out to push(out, 0)
        end
        give back out
    end
    to expect_reject(data, fragment)
        set caught to no
        set message to ""
        try
            B.parse_bmp_header(data)
        catch error of Runtime problem
            set caught to yes
            set message to problem.message
        end
        expect caught to be yes
        expect contains(message, "media_bmp_header:") to be yes
        expect contains(message, fragment) to be yes
    end
    set base to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    expect B.parse_bmp_header(base).width to be 2
    // data_offset must not overlap the file/DIB headers, exceed the buffer,
    // or leave too little room for the declared pixel payload.
    expect_reject(put_u32(base, 10, 0), "pixel data offset overlaps header or palette")
    expect_reject(put_u32(base, 10, 13), "pixel data offset overlaps header or palette")
    expect_reject(put_u32(base, 10, 14), "pixel data offset overlaps header or palette")
    expect_reject(put_u32(base, 10, 53), "pixel data offset overlaps header or palette")
    expect_reject(put_u32(base, 10, 55), "pixel payload is truncated")
    expect_reject(put_u32(base, 10, 71), "pixel data offset exceeds available data")
    expect_reject(put_u32(base, 10, 4294967295), "pixel data offset exceeds available data")
    // file_size must be consistent with data_offset and the supplied buffer.
    expect_reject(put_u32(base, 2, 53), "BMP file size is smaller than pixel data offset")
    expect_reject(put_u32(base, 2, 71), "BMP file size exceeds available data")
    expect_reject(put_u32(base, 2, 4294967295), "BMP file size exceeds available data")
    expect_reject(put_u32(base, 2, 69), "BMP has trailing bytes beyond declared file size")
    // planes must be exactly 1.
    expect_reject(put_u16(base, 26, 0), "BMP planes must be 1")
    expect_reject(put_u16(base, 26, 2), "BMP planes must be 1")
    // Arbitrary bit depths are rejected.
    set bad_depths to [0, 2, 3, 7, 9, 12, 15, 20, 31, 33, 64]
    set i to 0
    while i < length(bad_depths)
        expect_reject(put_u16(base, 28, bad_depths[i]), "unsupported BMP bit depth")
        set i to i + 1
    end
    // Valid plain bit depths parse when the payload matches.
    expect B.parse_bmp_header(put_u16(base, 28, 16)).bit_count to be 16
    expect B.parse_bmp_header(put_u16(base, 28, 32)).bit_count to be 32
    // Compression must match the bit depth and be allowlisted.
    expect_reject(put_u32(base, 30, 1), "BI_RLE8 compression requires 8-bit pixels")
    expect_reject(put_u16(put_u32(base, 30, 2), 28, 8), "BI_RLE4 compression requires 4-bit pixels")
    expect_reject(put_u32(base, 30, 3), "bitfields compression requires 16-bit or 32-bit pixels")
    expect_reject(put_u32(base, 30, 11), "BI_CMYK compression requires 32-bit pixels")
    expect_reject(put_u32(base, 30, 12), "BI_CMYKRLE8 compression requires 8-bit pixels")
    expect_reject(put_u32(base, 30, 13), "BI_CMYKRLE4 compression requires 4-bit pixels")
    expect_reject(put_u32(base, 30, 99), "unsupported BMP compression 99")
    expect B.parse_bmp_header(put_u16(base, 28, 32)).compression_name to be "BI_RGB"
    expect B.parse_bmp_header(put_u16(put_u32(base, 30, 11), 28, 32)).compression_name to be "BI_CMYK"
    // Palette bytes are counted in the minimum data_offset.
    set rle_base to put_u16(put_u32(base, 30, 1), 28, 8)
    set rle_base to put_u32(rle_base, 46, 2)
    set rle_base to put_u32(rle_base, 34, 8)
    set rle_base to put_u32(rle_base, 10, 62)
    set rle_base to put_u32(rle_base, 2, 70)
    expect_reject(put_u32(rle_base, 10, 61), "pixel data offset overlaps header or palette")
    expect B.parse_bmp_header(rle_base).colors_used to be 2
    // Default palette for 8-bit images is 256 entries (1024 bytes).
    set default_palette to put_u16(base, 28, 8)
    set default_palette to put_u32(default_palette, 10, 1078)
    set default_palette to put_u32(default_palette, 2, 1086)
    set default_palette to padded(default_palette, 1086)
    expect_reject(put_u32(default_palette, 10, 1077), "pixel data offset overlaps header or palette")
    expect B.parse_bmp_header(default_palette).data_offset to be 1078
    expect_reject(put_u32(rle_base, 46, 257), "color table exceeds bit depth capacity")
    // Core headers use unsigned 16-bit dimensions and 3-byte palette entries.
    set core_base to [66, 77, 42, 0, 0, 0, 0, 0, 0, 0, 26, 0, 0, 0, 12, 0, 0, 0, 2, 0, 2, 0, 1, 0, 24, 0]
    set core_base to padded(core_base, 42)
    expect B.parse_bmp_header(core_base).dib_header_size to be 12
    expect_reject(put_u16(core_base, 22, 0), "BMP planes must be 1")
    expect_reject(put_u16(core_base, 22, 2), "BMP planes must be 1")
    expect_reject(put_u16(core_base, 24, 0), "unsupported BMP core bit depth")
    expect_reject(put_u16(core_base, 24, 16), "unsupported BMP core bit depth")
    expect_reject(put_u16(core_base, 24, 32), "unsupported BMP core bit depth")
    set core8 to put_u16(core_base, 24, 8)
    set core8 to put_u32(core8, 10, 794)
    set core8 to put_u32(core8, 2, 802)
    set core8 to padded(core8, 802)
    expect_reject(put_u32(core8, 10, 793), "pixel data offset overlaps header or palette")
    expect B.parse_bmp_header(core8).bit_count to be 8
end

test "parse_bmp_header isolates caller input and returned nested values"
    import media_bmp_header to B
    set data to [66, 77, 70, 0, 0, 0, 0, 0, 0, 0, 54, 0, 0, 0, 40, 0, 0, 0, 2, 0, 0, 0, 2, 0, 0, 0, 1, 0, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 19, 11, 0, 0, 19, 11, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    set original_length to length(data)
    set header to B.parse_bmp_header(data)
    append("data", 0)
    expect length(data) to be original_length + 1
    expect length(header.magic) to be 2
    expect header.width to be 2
    expect header.height to be 2
    expect header.data_offset to be 54
    set magic_alias to header.magic
    append("magic_alias", 99)
    expect magic_alias to be [66, 77, 99]
    expect header.magic to be [66, 77]
    expect B.is_bmp_signature([66, 77]) to be yes
end
