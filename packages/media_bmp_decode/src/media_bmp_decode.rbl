// media_bmp_decode - pure Redblue Windows BMP header parser and pixel decoder.
//
// Only uncompressed (BI_RGB) 24-bit and 32-bit bitmaps are decoded. The reader
// validates the BM signature, declared file size, DIB header size, plane count,
// bit depth, compression method, pixel-data offset, and the 4-byte aligned row
// stride before returning any pixels. File rows are bottom-up unless the signed
// height is negative (top-down); decoded output is always top-down RGBA.
//
// Header layout follows the Microsoft BITMAPFILEHEADER, BITMAPCOREHEADER, and
// BITMAPINFOHEADER structures. Validation and decode semantics are modelled on
// golang.org/x/image/bmp (BSD-3-Clause), the Rust image crate (MIT OR
// Apache-2.0), and the public-domain BMP specification. This is an original
// pure Redblue implementation with no FFI or native shims.
module media_bmp_decode
    constant BMP_SIGNATURE_TEXT to "BM"
    constant FILE_HEADER_SIZE to 14
    constant CORE_HEADER_SIZE to 12
    constant INFO_HEADER_SIZE to 40
    constant BI_RGB to 0
    constant MAX_PIXELS to 1000000
    constant MAX_DIMENSION to 1000000
    constant MAX_STRIDE to 4000000
    constant CHUNK_SIZE to 250000
    constant FULL_DETAIL_BYTES to 1000000
    constant DIB_SIZES to [12, 40, 52, 56, 64, 108, 124]

    to _mbd_fail(reason)
        assert(no, "media_bmp_decode: " + reason)
        give back nothing
    end

    to _mbd_chunk_end(total, start, size)
        set mbd_ce_end to start + size
        if mbd_ce_end > total then
            set mbd_ce_end to total
        end
        give back mbd_ce_end
    end

    to _mbd_is_finite(value)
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

    to _mbd_is_whole(value)
        if not _mbd_is_finite(value) then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        give back yes
    end

    to _mbd_is_byte(value)
        if not _mbd_is_whole(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    to _mbd_require_byte(value, label)
        if not _mbd_is_byte(value) then
            _mbd_fail(label + " must be a finite whole number from 0 to 255")
        end
        give back value
    end

    to _mbd_validate_rgba_buffer(values, label)
        set mbd_vrb_index to 0
        while mbd_vrb_index < length(values)
            set mbd_vrb_end to _mbd_chunk_end(length(values), mbd_vrb_index, CHUNK_SIZE)
            while mbd_vrb_index < mbd_vrb_end
                set mbd_vrb_value to values[mbd_vrb_index]
                if not is_number(mbd_vrb_value) or mbd_vrb_value < 0 or mbd_vrb_value > 255 or mbd_vrb_value is not mbd_vrb_value or mbd_vrb_value is not math.floor(mbd_vrb_value) then
                    _mbd_fail(label + " channel at index " + to_text(mbd_vrb_index) + " must be a finite whole number from 0 to 255")
                end
                set mbd_vrb_index to mbd_vrb_index + 1
            end
        end
        give back values
    end

    to _mbd_nonnegative_int(value, label)
        if not _mbd_is_whole(value) then
            _mbd_fail(label + " must be a whole number")
        end
        if value < 0 then
            _mbd_fail(label + " must not be negative")
        end
        give back value
    end

    to _mbd_bytes(value, label)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _mbd_fail(label + " must be text or a list of byte values")
        end
        set mbd_b_index to 0
        while mbd_b_index < length(value)
            set mbd_b_end to _mbd_chunk_end(length(value), mbd_b_index, CHUNK_SIZE)
            while mbd_b_index < mbd_b_end
                set mbd_b_item to value[mbd_b_index]
                if not is_number(mbd_b_item) or mbd_b_item < 0 or mbd_b_item > 255 or mbd_b_item is not mbd_b_item or mbd_b_item is not math.floor(mbd_b_item) then
                    _mbd_fail("byte at index " + to_text(mbd_b_index) + " must be a whole number from 0 to 255")
                end
                set mbd_b_index to mbd_b_index + 1
            end
        end
        give back value
    end

    to _mbd_byte(data, index, label)
        if index < 0 or index >= length(data) then
            _mbd_fail(label + " is truncated at byte " + to_text(index))
        end
        give back data[index]
    end

    to _mbd_u16le(data, offset, label)
        give back _mbd_byte(data, offset, label) + _mbd_byte(data, offset + 1, label) * 256
    end

    to _mbd_u32le(data, offset, label)
        set mbd_u32_low to _mbd_u16le(data, offset, label)
        set mbd_u32_high to _mbd_u16le(data, offset + 2, label)
        give back mbd_u32_low + mbd_u32_high * 65536
    end

    to _mbd_s32le(data, offset, label)
        set mbd_s32_value to _mbd_u32le(data, offset, label)
        if mbd_s32_value >= 2147483648 then
            give back mbd_s32_value - 4294967296
        end
        give back mbd_s32_value
    end

    to _mbd_compression_name(value)
        if value is 0 then
            give back "BI_RGB"
        end
        if value is 1 then
            give back "BI_RLE8"
        end
        if value is 2 then
            give back "BI_RLE4"
        end
        if value is 3 then
            give back "BI_BITFIELDS"
        end
        if value is 4 then
            give back "BI_JPEG"
        end
        if value is 5 then
            give back "BI_PNG"
        end
        if value is 6 then
            give back "BI_ALPHABITFIELDS"
        end
        if value is 11 then
            give back "BI_CMYK"
        end
        if value is 12 then
            give back "BI_CMYKRLE8"
        end
        if value is 13 then
            give back "BI_CMYKRLE4"
        end
        give back "BI_UNKNOWN"
    end

    to _mbd_dib_supported(value)
        for each mbd_ds_size in DIB_SIZES
            if value is mbd_ds_size then
                give back yes
            end
        end
        give back no
    end

    to is_bmp_signature(value)
        if is_text(value) then
            set mbd_sig_text to bytes.from_text(value)
            if length(mbd_sig_text) < 2 then
                give back no
            end
            if mbd_sig_text[0] is 66 and mbd_sig_text[1] is 77 then
                give back yes
            end
            give back no
        end
        if is_list(value) then
            if length(value) < 2 then
                give back no
            end
            if not _mbd_is_byte(value[0]) or not _mbd_is_byte(value[1]) then
                give back no
            end
            if value[0] is 66 and value[1] is 77 then
                give back yes
            end
            give back no
        end
        give back no
    end

    to row_stride(width, bit_count)
        set mbd_rs_width to width
        set mbd_rs_bits to bit_count
        if is_record(width) then
            if not ("width" is in keys(width)) then
                _mbd_fail("row_stride image record needs a width field")
            end
            set mbd_rs_width to width.width
            if "bit_count" is in keys(width) then
                set mbd_rs_bits to width.bit_count
            else if "bits_per_pixel" is in keys(width) then
                set mbd_rs_bits to width.bits_per_pixel
            else if "bpp" is in keys(width) then
                set mbd_rs_bits to width.bpp
            else if bit_count is nothing then
                _mbd_fail("row_stride image record needs a bit_count field")
            end
        end
        if mbd_rs_bits is nothing then
            set mbd_rs_bits to 24
        end
        if not _mbd_is_whole(mbd_rs_width) then
            _mbd_fail("row_stride width must be a whole number")
        end
        if mbd_rs_width < 0 then
            _mbd_fail("row_stride width must not be negative")
        end
        if mbd_rs_width > MAX_DIMENSION then
            _mbd_fail("row_stride width must be at most " + to_text(MAX_DIMENSION))
        end
        if not _mbd_is_whole(mbd_rs_bits) then
            _mbd_fail("row_stride bit_count must be a whole number")
        end
        if mbd_rs_bits <= 0 then
            _mbd_fail("row_stride bit_count must be positive")
        end
        if mbd_rs_bits is not 24 and mbd_rs_bits is not 32 then
            _mbd_fail("row_stride bit_count must be 24 or 32")
        end
        set mbd_rs_bits_total to mbd_rs_width * mbd_rs_bits
        set mbd_rs_raw_bytes to math.floor((mbd_rs_bits_total + 7) / 8)
        set mbd_rs_stride to math.floor((mbd_rs_raw_bytes + 3) / 4) * 4
        if mbd_rs_stride > MAX_STRIDE then
            _mbd_fail("row_stride byte length must be at most " + to_text(MAX_STRIDE))
        end
        give back mbd_rs_stride
    end

    to _mbd_core_header(data, dib_size)
        give back {
            width: _mbd_u16le(data, 18, "BMP core header"),
            height_raw: _mbd_u16le(data, 20, "BMP core header"),
            height: _mbd_u16le(data, 20, "BMP core header"),
            top_down: no,
            planes: _mbd_u16le(data, 22, "BMP core header"),
            bit_count: _mbd_u16le(data, 24, "BMP core header"),
            compression: 0,
            image_size: 0,
            x_pixels_per_meter: 0,
            y_pixels_per_meter: 0,
            colors_used: 0,
            colors_important: 0
        }
    end

    to _mbd_info_header(data, dib_size)
        set mbd_ih_height_raw to _mbd_s32le(data, 22, "BMP info header")
        set mbd_ih_height to mbd_ih_height_raw
        set mbd_ih_top_down to no
        if mbd_ih_height_raw < 0 then
            set mbd_ih_height to 0 - mbd_ih_height_raw
            set mbd_ih_top_down to yes
        end
        give back {
            width: _mbd_s32le(data, 18, "BMP info header"),
            height_raw: mbd_ih_height_raw,
            height: mbd_ih_height,
            top_down: mbd_ih_top_down,
            planes: _mbd_u16le(data, 26, "BMP info header"),
            bit_count: _mbd_u16le(data, 28, "BMP info header"),
            compression: _mbd_u32le(data, 30, "BMP info header"),
            image_size: _mbd_u32le(data, 34, "BMP info header"),
            x_pixels_per_meter: _mbd_s32le(data, 38, "BMP info header"),
            y_pixels_per_meter: _mbd_s32le(data, 42, "BMP info header"),
            colors_used: _mbd_u32le(data, 46, "BMP info header"),
            colors_important: _mbd_u32le(data, 50, "BMP info header")
        }
    end

    to _mbd_parse_header(mbd_data)
        if length(mbd_data) < FILE_HEADER_SIZE then
            _mbd_fail("BMP file header requires at least 14 bytes")
        end
        if not is_bmp_signature(mbd_data) then
            _mbd_fail("invalid BMP signature; expected BM")
        end
        if length(mbd_data) < 18 then
            _mbd_fail("BMP DIB header size is truncated")
        end
        set mbd_file_size to _mbd_u32le(mbd_data, 2, "BMP file header")
        set mbd_reserved1 to _mbd_u16le(mbd_data, 6, "BMP file header")
        set mbd_reserved2 to _mbd_u16le(mbd_data, 8, "BMP file header")
        set mbd_data_offset to _mbd_u32le(mbd_data, 10, "BMP file header")
        set mbd_dib_size to _mbd_u32le(mbd_data, 14, "BMP DIB header")
        if not _mbd_dib_supported(mbd_dib_size) then
            _mbd_fail("unsupported BMP DIB header size " + to_text(mbd_dib_size))
        end
        if mbd_dib_size > length(mbd_data) - FILE_HEADER_SIZE then
            _mbd_fail("BMP DIB header is truncated; declared " + to_text(mbd_dib_size) + " bytes")
        end
        set mbd_info to nothing
        if mbd_dib_size is CORE_HEADER_SIZE then
            set mbd_info to _mbd_core_header(mbd_data, mbd_dib_size)
        else
            if length(mbd_data) < FILE_HEADER_SIZE + INFO_HEADER_SIZE then
                _mbd_fail("BMP info header requires at least 40 bytes")
            end
            set mbd_info to _mbd_info_header(mbd_data, mbd_dib_size)
        end
        set mbd_header_end to FILE_HEADER_SIZE + mbd_dib_size
        if mbd_file_size < mbd_header_end then
            _mbd_fail("BMP file size " + to_text(mbd_file_size) + " is smaller than its header")
        end
        if mbd_data_offset < mbd_header_end then
            _mbd_fail("BMP pixel-data offset " + to_text(mbd_data_offset) + " overlaps the header")
        end
        if mbd_file_size < mbd_data_offset then
            _mbd_fail("BMP file size " + to_text(mbd_file_size) + " is smaller than the pixel-data offset")
        end
        if mbd_file_size > length(mbd_data) then
            _mbd_fail("declared BMP file size " + to_text(mbd_file_size) + " exceeds available data " + to_text(length(mbd_data)))
        end
        if mbd_info.width <= 0 then
            _mbd_fail("BMP width must be positive")
        end
        if mbd_info.height <= 0 then
            _mbd_fail("BMP height must be non-zero")
        end
        if mbd_info.width > MAX_DIMENSION then
            _mbd_fail("BMP width must be at most " + to_text(MAX_DIMENSION))
        end
        if mbd_info.height > MAX_DIMENSION then
            _mbd_fail("BMP height must be at most " + to_text(MAX_DIMENSION))
        end
        if mbd_info.width * mbd_info.height > MAX_PIXELS then
            _mbd_fail("BMP image may contain at most " + to_text(MAX_PIXELS) + " pixels")
        end
        if mbd_info.planes is not 1 then
            _mbd_fail("BMP plane count must be 1")
        end
        if mbd_info.bit_count is not 24 and mbd_info.bit_count is not 32 then
            _mbd_fail("unsupported BMP bit depth " + to_text(mbd_info.bit_count) + "; expected 24 or 32")
        end
        if mbd_info.compression is not BI_RGB then
            _mbd_fail("unsupported BMP compression " + to_text(mbd_info.compression) + " (" + _mbd_compression_name(mbd_info.compression) + ")")
        end
        if mbd_info.colors_used > 0 then
            _mbd_fail("BMP palette entries are not supported for 24-bit or 32-bit images")
        end
        set mbd_stride to row_stride(mbd_info.width, mbd_info.bit_count)
        set mbd_bytes_per_pixel to math.floor(mbd_info.bit_count / 8)
        set mbd_pixel_data_size to mbd_stride * mbd_info.height
        give back {
            signature: BMP_SIGNATURE_TEXT,
            magic: [66, 77],
            file_size: mbd_file_size,
            file_size_bytes: mbd_file_size,
            reserved1: mbd_reserved1,
            reserved2: mbd_reserved2,
            data_offset: mbd_data_offset,
            pixel_offset: mbd_data_offset,
            offset: mbd_data_offset,
            dib_header_size: mbd_dib_size,
            header_size: mbd_dib_size,
            header_end: mbd_header_end,
            width: mbd_info.width,
            height: mbd_info.height,
            height_raw: mbd_info.height_raw,
            raw_height: mbd_info.height_raw,
            top_down: mbd_info.top_down,
            bottom_up: not mbd_info.top_down,
            planes: mbd_info.planes,
            bit_count: mbd_info.bit_count,
            bits_per_pixel: mbd_info.bit_count,
            bpp: mbd_info.bit_count,
            bytes_per_pixel: mbd_bytes_per_pixel,
            compression: mbd_info.compression,
            compression_name: _mbd_compression_name(mbd_info.compression),
            image_size: mbd_info.image_size,
            image_size_bytes: mbd_info.image_size,
            x_pixels_per_meter: mbd_info.x_pixels_per_meter,
            y_pixels_per_meter: mbd_info.y_pixels_per_meter,
            colors_used: mbd_info.colors_used,
            palette_size: mbd_info.colors_used,
            colors_important: mbd_info.colors_important,
            important_colors: mbd_info.colors_important,
            row_stride: mbd_stride,
            stride: mbd_stride,
            pixel_data_size: mbd_pixel_data_size,
            pixel_bytes: mbd_pixel_data_size
        }
    end

    to parse_bmp_header(value)
        set mbd_data to _mbd_bytes(value, "BMP data")
        give back _mbd_parse_header(mbd_data)
    end

    to _mbd_pixel_record(red, green, blue, alpha, x, y)
        set mbd_pr_values to [red, green, blue, alpha]
        give back {
            r: red,
            g: green,
            b: blue,
            a: alpha,
            red: red,
            green: green,
            blue: blue,
            alpha: alpha,
            values: mbd_pr_values,
            rgba: mbd_pr_values,
            x: x,
            y: y
        }
    end

    to _mbd_read_pixel_at(data, offset, bit_count, x, y)
        set mbd_rp_offset to _mbd_nonnegative_int(offset, "pixel offset")
        set mbd_rp_bits to _mbd_nonnegative_int(bit_count, "pixel bit depth")
        if mbd_rp_bits is not 24 and mbd_rp_bits is not 32 then
            _mbd_fail("read_pixel bit depth must be 24 or 32")
        end
        set mbd_rp_size to math.floor(mbd_rp_bits / 8)
        if mbd_rp_offset + mbd_rp_size > length(data) then
            _mbd_fail("pixel data is truncated at byte " + to_text(mbd_rp_offset))
        end
        set mbd_rp_blue to data[mbd_rp_offset]
        set mbd_rp_green to data[mbd_rp_offset + 1]
        set mbd_rp_red to data[mbd_rp_offset + 2]
        set mbd_rp_alpha to 255
        if mbd_rp_bits is 32 then
            set mbd_rp_alpha to data[mbd_rp_offset + 3]
        end
        set mbd_rp_pixel to _mbd_pixel_record(mbd_rp_red, mbd_rp_green, mbd_rp_blue, mbd_rp_alpha, x, y)
        set mbd_rp_pixel.index to mbd_rp_offset
        set mbd_rp_pixel.source_offset to mbd_rp_offset
        set mbd_rp_pixel.source_bytes to [mbd_rp_blue, mbd_rp_green, mbd_rp_red, mbd_rp_alpha]
        give back mbd_rp_pixel
    end

    to _mbd_image_flat(image)
        if not is_record(image) then
            _mbd_fail("read_pixel image must be a decoded image record or BMP data")
        end
        if not ("width" is in keys(image)) or not ("height" is in keys(image)) then
            _mbd_fail("read_pixel image record needs width and height fields")
        end
        set mbd_if_width to _mbd_nonnegative_int(image.width, "image width")
        set mbd_if_height to _mbd_nonnegative_int(image.height, "image height")
        if "rgba" is in keys(image) then
            if is_list(image.rgba) then
                if length(image.rgba) is mbd_if_width * mbd_if_height * 4 then
                    _mbd_validate_rgba_buffer(image.rgba, "image rgba")
                    give back {kind: "flat", data: image.rgba, width: mbd_if_width, height: mbd_if_height}
                end
            end
        end
        if "pixels" is in keys(image) then
            if not is_list(image.pixels) then
                _mbd_fail("read_pixel image pixels must be a list")
            end
            if length(image.pixels) is mbd_if_width * mbd_if_height * 4 then
                if length(image.pixels) is 0 or is_number(image.pixels[0]) then
                    _mbd_validate_rgba_buffer(image.pixels, "image pixels")
                    give back {kind: "flat", data: image.pixels, width: mbd_if_width, height: mbd_if_height}
                end
            end
            if length(image.pixels) is mbd_if_width * mbd_if_height then
                give back {kind: "nested", data: image.pixels, width: mbd_if_width, height: mbd_if_height}
            end
        end
        if "data" is in keys(image) then
            if is_list(image.data) then
                if length(image.data) is mbd_if_width * mbd_if_height * 4 then
                    _mbd_validate_rgba_buffer(image.data, "image data")
                    give back {kind: "flat", data: image.data, width: mbd_if_width, height: mbd_if_height}
                end
            end
        end
        _mbd_fail("read_pixel image record needs an rgba, pixels, or data list with RGBA values")
        give back nothing
    end

    to _mbd_read_image_pixel(image, x, y)
        set mbd_ip_x to _mbd_nonnegative_int(x, "pixel x")
        set mbd_ip_y to _mbd_nonnegative_int(y, "pixel y")
        set mbd_ip_flat to _mbd_image_flat(image)
        if mbd_ip_x >= mbd_ip_flat.width or mbd_ip_y >= mbd_ip_flat.height then
            _mbd_fail("pixel coordinate (" + to_text(mbd_ip_x) + ", " + to_text(mbd_ip_y) + ") is outside the image")
        end
        set mbd_ip_index to mbd_ip_y * mbd_ip_flat.width + mbd_ip_x
        if mbd_ip_flat.kind is "flat" then
            set mbd_ip_base to mbd_ip_index * 4
            if mbd_ip_base + 3 >= length(mbd_ip_flat.data) then
                _mbd_fail("image pixel data is truncated")
            end
            set mbd_ip_pixel to _mbd_pixel_record(mbd_ip_flat.data[mbd_ip_base], mbd_ip_flat.data[mbd_ip_base + 1], mbd_ip_flat.data[mbd_ip_base + 2], mbd_ip_flat.data[mbd_ip_base + 3], mbd_ip_x, mbd_ip_y)
            set mbd_ip_pixel.index to mbd_ip_index
            give back mbd_ip_pixel
        end
        set mbd_ip_value to mbd_ip_flat.data[mbd_ip_index]
        if is_list(mbd_ip_value) then
            if length(mbd_ip_value) < 3 then
                _mbd_fail("image pixel needs at least three channels")
            end
            set mbd_ip_red to _mbd_require_byte(mbd_ip_value[0], "image pixel red")
            set mbd_ip_green to _mbd_require_byte(mbd_ip_value[1], "image pixel green")
            set mbd_ip_blue to _mbd_require_byte(mbd_ip_value[2], "image pixel blue")
            set mbd_ip_alpha to 255
            if length(mbd_ip_value) >= 4 then
                set mbd_ip_alpha to _mbd_require_byte(mbd_ip_value[3], "image pixel alpha")
            end
            set mbd_ip_pixel to _mbd_pixel_record(mbd_ip_red, mbd_ip_green, mbd_ip_blue, mbd_ip_alpha, mbd_ip_x, mbd_ip_y)
            set mbd_ip_pixel.index to mbd_ip_index
            give back mbd_ip_pixel
        end
        if is_record(mbd_ip_value) then
            if not ("r" is in keys(mbd_ip_value)) or not ("g" is in keys(mbd_ip_value)) or not ("b" is in keys(mbd_ip_value)) then
                _mbd_fail("image pixel record needs r, g, and b fields")
            end
            set mbd_ip_red to _mbd_require_byte(mbd_ip_value.r, "image pixel red")
            set mbd_ip_green to _mbd_require_byte(mbd_ip_value.g, "image pixel green")
            set mbd_ip_blue to _mbd_require_byte(mbd_ip_value.b, "image pixel blue")
            set mbd_ip_alpha to 255
            if "a" is in keys(mbd_ip_value) then
                set mbd_ip_alpha to _mbd_require_byte(mbd_ip_value.a, "image pixel alpha")
            else if "alpha" is in keys(mbd_ip_value) then
                set mbd_ip_alpha to _mbd_require_byte(mbd_ip_value.alpha, "image pixel alpha")
            end
            set mbd_ip_pixel to _mbd_pixel_record(mbd_ip_red, mbd_ip_green, mbd_ip_blue, mbd_ip_alpha, mbd_ip_x, mbd_ip_y)
            set mbd_ip_pixel.index to mbd_ip_index
            give back mbd_ip_pixel
        end
        _mbd_fail("image pixel must be a list or record")
        give back nothing
    end

    to _mbd_validate_decoded_size(header, data)
        if header.width * header.height > MAX_PIXELS then
            _mbd_fail("BMP image may contain at most " + to_text(MAX_PIXELS) + " pixels")
        end
        if header.file_size > length(data) then
            _mbd_fail("declared BMP file size " + to_text(header.file_size) + " exceeds available data " + to_text(length(data)))
        end
        set mbd_vds_required to header.data_offset + header.pixel_data_size
        if header.file_size < mbd_vds_required then
            _mbd_fail("declared BMP file size " + to_text(header.file_size) + " is smaller than pixel data ending at " + to_text(mbd_vds_required))
        end
        if length(data) < mbd_vds_required then
            _mbd_fail("BMP pixel data is truncated; need " + to_text(mbd_vds_required) + " bytes but have " + to_text(length(data)))
        end
        if header.image_size is not 0 then
            if header.image_size < header.pixel_data_size then
                _mbd_fail("BMP image size field " + to_text(header.image_size) + " is smaller than the padded pixel data " + to_text(header.pixel_data_size))
            end
            if header.image_size > length(data) - header.data_offset then
                _mbd_fail("BMP image size field " + to_text(header.image_size) + " exceeds available pixel data")
            end
        end
    end

    to decode_bmp(value)
        set mbd_data to _mbd_bytes(value, "BMP data")
        set mbd_header to _mbd_parse_header(mbd_data)
        _mbd_validate_decoded_size(mbd_header, mbd_data)
        set mbd_width to mbd_header.width
        set mbd_height to mbd_header.height
        set mbd_bit_count to mbd_header.bit_count
        set mbd_bpp_bytes to mbd_header.bytes_per_pixel
        set mbd_stride to mbd_header.row_stride
        set mbd_offset to mbd_header.data_offset
        set mbd_full_detail to length(mbd_data) <= FULL_DETAIL_BYTES
        set mbd_rgba to []
        set mbd_pixel_lists to []
        set mbd_rows to []
        set mbd_pixel_rows to []
        set mbd_row_chunk_start to 0
        while mbd_row_chunk_start < mbd_height
            set mbd_row_chunk_end to _mbd_chunk_end(mbd_height, mbd_row_chunk_start, CHUNK_SIZE)
            set mbd_row to mbd_row_chunk_start
            while mbd_row < mbd_row_chunk_end
                set mbd_src_row to mbd_row
                if mbd_header.top_down is no then
                    set mbd_src_row to mbd_height - 1 - mbd_row
                end
                set mbd_row_start to mbd_offset + mbd_src_row * mbd_stride
                set mbd_row_bytes to []
                set mbd_row_pixels to []
                set mbd_column_chunk_start to 0
                while mbd_column_chunk_start < mbd_width
                    set mbd_column_chunk_end to _mbd_chunk_end(mbd_width, mbd_column_chunk_start, CHUNK_SIZE)
                    set mbd_column to mbd_column_chunk_start
                    while mbd_column < mbd_column_chunk_end
                        set mbd_src to mbd_row_start + mbd_column * mbd_bpp_bytes
                        set mbd_blue to mbd_data[mbd_src]
                        set mbd_green to mbd_data[mbd_src + 1]
                        set mbd_red to mbd_data[mbd_src + 2]
                        set mbd_alpha to 255
                        if mbd_bit_count is 32 then
                            set mbd_alpha to mbd_data[mbd_src + 3]
                        end
                        append("mbd_rgba", mbd_red)
                        append("mbd_rgba", mbd_green)
                        append("mbd_rgba", mbd_blue)
                        append("mbd_rgba", mbd_alpha)
                        if mbd_full_detail is yes then
                            set mbd_pixel to [mbd_red, mbd_green, mbd_blue, mbd_alpha]
                            append("mbd_row_bytes", mbd_red)
                            append("mbd_row_bytes", mbd_green)
                            append("mbd_row_bytes", mbd_blue)
                            append("mbd_row_bytes", mbd_alpha)
                            append("mbd_row_pixels", mbd_pixel)
                            append("mbd_pixel_lists", mbd_pixel)
                        end
                        set mbd_column to mbd_column + 1
                    end
                    set mbd_column_chunk_start to mbd_column_chunk_end
                end
                if mbd_full_detail is yes then
                    append("mbd_rows", mbd_row_bytes)
                    append("mbd_pixel_rows", mbd_row_pixels)
                end
                set mbd_row to mbd_row + 1
            end
            set mbd_row_chunk_start to mbd_row_chunk_end
        end
        give back {
            width: mbd_width,
            height: mbd_height,
            top_down: mbd_header.top_down,
            bottom_up: mbd_header.bottom_up,
            bit_count: mbd_bit_count,
            bits_per_pixel: mbd_bit_count,
            bpp: mbd_bit_count,
            compression: mbd_header.compression,
            compression_name: mbd_header.compression_name,
            stride: mbd_stride,
            row_stride: mbd_stride,
            data_offset: mbd_offset,
            pixel_offset: mbd_offset,
            file_size: mbd_header.file_size,
            dib_header_size: mbd_header.dib_header_size,
            channels: 4,
            pixel_count: mbd_width * mbd_height,
            pixels: mbd_rgba,
            rgba: mbd_rgba,
            data: mbd_rgba,
            pixel_data: mbd_rgba,
            raw: mbd_rgba,
            pixel_lists: mbd_pixel_lists,
            rgba_pixels: mbd_pixel_lists,
            pixels_rgba: mbd_pixel_lists,
            rows: mbd_rows,
            row_bytes: mbd_rows,
            pixel_rows: mbd_pixel_rows,
            header: mbd_header
        }
    end
    to _mbd_read_image_index(image, index)
        set mbd_ii_index to _mbd_nonnegative_int(index, "pixel index")
        set mbd_ii_flat to _mbd_image_flat(image)
        if mbd_ii_index >= mbd_ii_flat.width * mbd_ii_flat.height then
            _mbd_fail("pixel index " + to_text(mbd_ii_index) + " is outside the image")
        end
        set mbd_ii_x to mbd_ii_index % mbd_ii_flat.width
        set mbd_ii_y to math.floor(mbd_ii_index / mbd_ii_flat.width)
        set mbd_ii_pixel to _mbd_read_image_pixel(image, mbd_ii_x, mbd_ii_y)
        set mbd_ii_pixel.index to mbd_ii_index
        give back mbd_ii_pixel
    end

    to _mbd_validate_pixel_offset(header, data, offset)
        set mbd_vpo_offset to _mbd_nonnegative_int(offset, "pixel offset")
        if mbd_vpo_offset < header.data_offset then
            _mbd_fail("pixel offset " + to_text(mbd_vpo_offset) + " is before the pixel-data offset " + to_text(header.data_offset))
        end
        set mbd_vpo_required to header.data_offset + header.pixel_data_size
        if mbd_vpo_offset >= mbd_vpo_required then
            _mbd_fail("pixel offset " + to_text(mbd_vpo_offset) + " is outside the pixel data")
        end
        set mbd_vpo_relative to mbd_vpo_offset - header.data_offset
        set mbd_vpo_column to mbd_vpo_relative % header.row_stride
        set mbd_vpo_pixel_span to header.width * header.bytes_per_pixel
        if mbd_vpo_column + header.bytes_per_pixel > mbd_vpo_pixel_span then
            _mbd_fail("pixel offset " + to_text(mbd_vpo_offset) + " points into row padding")
        end
        if mbd_vpo_column % header.bytes_per_pixel is not 0 then
            _mbd_fail("pixel offset " + to_text(mbd_vpo_offset) + " is not aligned to a pixel boundary")
        end
        if mbd_vpo_offset + header.bytes_per_pixel > length(data) then
            _mbd_fail("pixel data is truncated at byte " + to_text(mbd_vpo_offset))
        end
    end

    to read_pixel(image, x, y, bit_count)
        if is_record(image) then
            if y is nothing then
                give back _mbd_read_image_index(image, x)
            end
            give back _mbd_read_image_pixel(image, x, y)
        end
        set mbd_read_data to _mbd_bytes(image, "BMP data")
        if bit_count is not nothing then
            give back _mbd_read_pixel_at(mbd_read_data, x, bit_count, x, y)
        end
        if y is nothing then
            set mbd_read_header to _mbd_parse_header(mbd_read_data)
            _mbd_validate_decoded_size(mbd_read_header, mbd_read_data)
            _mbd_validate_pixel_offset(mbd_read_header, mbd_read_data, x)
            give back _mbd_read_pixel_at(mbd_read_data, x, mbd_read_header.bit_count, x, 0)
        end
        set mbd_read_image to decode_bmp(mbd_read_data)
        give back _mbd_read_image_pixel(mbd_read_image, x, y)
    end

    to _mbd_image_rgba(image)
        if not is_record(image) then
            _mbd_fail("image must be a decoded image record with rgba, pixels, or data")
        end
        if not ("width" is in keys(image)) or not ("height" is in keys(image)) then
            _mbd_fail("image record needs width and height fields")
        end
        set mbd_ir_flat to _mbd_image_flat(image)
        if mbd_ir_flat.kind is "flat" then
            give back mbd_ir_flat.data
        end
        set mbd_ir_out to []
        set mbd_ir_index to 0
        set mbd_ir_total to mbd_ir_flat.width * mbd_ir_flat.height
        while mbd_ir_index < mbd_ir_total
            set mbd_ir_end to _mbd_chunk_end(mbd_ir_total, mbd_ir_index, CHUNK_SIZE)
            while mbd_ir_index < mbd_ir_end
                set mbd_ir_pixel to mbd_ir_flat.data[mbd_ir_index]
                if not is_list(mbd_ir_pixel) then
                    _mbd_fail("image pixels must be lists of at least three channels")
                end
                if length(mbd_ir_pixel) < 3 then
                    _mbd_fail("image pixel needs at least three channels")
                end
                set mbd_ir_red to _mbd_require_byte(mbd_ir_pixel[0], "image pixel red")
                set mbd_ir_green to _mbd_require_byte(mbd_ir_pixel[1], "image pixel green")
                set mbd_ir_blue to _mbd_require_byte(mbd_ir_pixel[2], "image pixel blue")
                set mbd_ir_alpha to 255
                if length(mbd_ir_pixel) >= 4 then
                    set mbd_ir_alpha to _mbd_require_byte(mbd_ir_pixel[3], "image pixel alpha")
                end
                append("mbd_ir_out", mbd_ir_red)
                append("mbd_ir_out", mbd_ir_green)
                append("mbd_ir_out", mbd_ir_blue)
                append("mbd_ir_out", mbd_ir_alpha)
                set mbd_ir_index to mbd_ir_index + 1
            end
        end
        give back mbd_ir_out
    end

    to _mbd_rgba_pixel(first, second, third, fourth)
        if is_record(first) then
            if not ("b" is in keys(first)) or not ("g" is in keys(first)) or not ("r" is in keys(first)) then
                _mbd_fail("pixel record needs b, g, and r fields")
            end
            set mbd_rgp_b to _mbd_require_byte(first.b, "pixel record blue")
            set mbd_rgp_g to _mbd_require_byte(first.g, "pixel record green")
            set mbd_rgp_r to _mbd_require_byte(first.r, "pixel record red")
            set mbd_rgp_a to 255
            if "a" is in keys(first) then
                set mbd_rgp_a to _mbd_require_byte(first.a, "pixel record alpha")
            end
            if "alpha" is in keys(first) then
                set mbd_rgp_a to _mbd_require_byte(first.alpha, "pixel record alpha")
            end
            give back _mbd_pixel_record(mbd_rgp_r, mbd_rgp_g, mbd_rgp_b, mbd_rgp_a, 0, 0)
        end
        if is_list(first) then
            if length(first) < 3 then
                _mbd_fail("pixel list needs at least three BGR channels")
            end
            set mbd_rgp_b to _mbd_require_byte(first[0], "pixel list blue")
            set mbd_rgp_g to _mbd_require_byte(first[1], "pixel list green")
            set mbd_rgp_r to _mbd_require_byte(first[2], "pixel list red")
            set mbd_rgp_a to 255
            if length(first) >= 4 then
                set mbd_rgp_a to _mbd_require_byte(first[3], "pixel list alpha")
            end
            give back [mbd_rgp_r, mbd_rgp_g, mbd_rgp_b, mbd_rgp_a]
        end
        if not is_number(first) then
            _mbd_fail("to_rgba pixel needs a BGR list, a BGR record, or numeric channels")
        end
        if second is nothing or third is nothing then
            _mbd_fail("to_rgba numeric pixel needs blue, green, and red channels")
        end
        set mbd_rgp_b to _mbd_require_byte(first, "to_rgba blue")
        set mbd_rgp_g to _mbd_require_byte(second, "to_rgba green")
        set mbd_rgp_r to _mbd_require_byte(third, "to_rgba red")
        set mbd_rgp_a to 255
        if fourth is not nothing then
            set mbd_rgp_a to _mbd_require_byte(fourth, "to_rgba alpha")
        end
        give back [mbd_rgp_r, mbd_rgp_g, mbd_rgp_b, mbd_rgp_a]
    end

    to _mbd_flat_channels(count, hint)
        if hint is not nothing then
            if is_text(hint) then
                if hint is "bgr" or hint is "rgb" then
                    give back 3
                end
                if hint is "bgra" or hint is "rgba" then
                    give back 4
                end
                _mbd_fail("to_rgba flat buffer channel hint must be bgr or bgra")
            end
            if _mbd_is_whole(hint) then
                if hint is 3 or hint is 4 then
                    give back hint
                end
                _mbd_fail("to_rgba flat buffer channel count must be 3 or 4")
            end
            _mbd_fail("to_rgba flat buffer channel hint must be 3, 4, bgr, or bgra")
        end
        set mbd_fc_bgr to count % 3 is 0
        set mbd_fc_bgra to count % 4 is 0
        if mbd_fc_bgr and not mbd_fc_bgra then
            give back 3
        end
        if mbd_fc_bgra and not mbd_fc_bgr then
            give back 4
        end
        if mbd_fc_bgr and mbd_fc_bgra then
            _mbd_fail("to_rgba cannot infer BGR or BGRA for a " + to_text(count) + "-byte flat buffer; pass a channel count of 3 or 4")
        end
        _mbd_fail("to_rgba flat buffer length must be a multiple of 3 (BGR) or 4 (BGRA)")
    end

    to _mbd_flat_rgba(values, channels)
        set mbd_fr_out to []
        set mbd_fr_index to 0
        while mbd_fr_index < length(values)
            set mbd_fr_end to _mbd_chunk_end(length(values), mbd_fr_index, CHUNK_SIZE)
            while mbd_fr_index < mbd_fr_end
                if not _mbd_is_byte(values[mbd_fr_index]) or not _mbd_is_byte(values[mbd_fr_index + 1]) or not _mbd_is_byte(values[mbd_fr_index + 2]) then
                    _mbd_fail("flat BGR buffer channels must be whole numbers from 0 to 255")
                end
                set mbd_fr_alpha to 255
                if channels is 4 then
                    if not _mbd_is_byte(values[mbd_fr_index + 3]) then
                        _mbd_fail("flat BGRA buffer alpha must be a whole number from 0 to 255")
                    end
                    set mbd_fr_alpha to values[mbd_fr_index + 3]
                end
                append("mbd_fr_out", values[mbd_fr_index + 2])
                append("mbd_fr_out", values[mbd_fr_index + 1])
                append("mbd_fr_out", values[mbd_fr_index])
                append("mbd_fr_out", mbd_fr_alpha)
                set mbd_fr_index to mbd_fr_index + channels
            end
        end
        give back mbd_fr_out
    end

    to _mbd_u32_soft(data, offset)
        if offset < 0 or offset + 3 >= length(data) then
            give back nothing
        end
        set mbd_us_index to offset
        while mbd_us_index < offset + 4
            if not _mbd_is_byte(data[mbd_us_index]) then
                give back nothing
            end
            set mbd_us_index to mbd_us_index + 1
        end
        give back _mbd_u32le(data, offset, "BMP header")
    end

    to _mbd_bmp_intent(data)
        if not is_bmp_signature(data) then
            give back no
        end
        if length(data) < FILE_HEADER_SIZE then
            give back no
        end
        set mbd_bi_dib to _mbd_u32_soft(data, 14)
        if mbd_bi_dib is nothing or not _mbd_dib_supported(mbd_bi_dib) then
            give back no
        end
        set mbd_bi_file_size to _mbd_u32_soft(data, 2)
        set mbd_bi_offset to _mbd_u32_soft(data, 10)
        if mbd_bi_file_size is nothing or mbd_bi_offset is nothing then
            give back no
        end
        set mbd_bi_header_end to FILE_HEADER_SIZE + mbd_bi_dib
        if mbd_bi_file_size < mbd_bi_header_end then
            give back no
        end
        if mbd_bi_offset < mbd_bi_header_end then
            give back no
        end
        if mbd_bi_offset > mbd_bi_file_size then
            give back no
        end
        give back yes
    end

    to to_rgba(first, second, third, fourth)
        if first is nothing then
            _mbd_fail("to_rgba needs BMP data, a decoded image, or a BGR pixel")
        end
        if is_record(first) then
            if ("width" is in keys(first)) and (("rgba" is in keys(first)) or ("pixels" is in keys(first)) or ("data" is in keys(first))) then
                give back _mbd_image_rgba(first)
            end
            give back _mbd_rgba_pixel(first, second, third, fourth)
        end
        if is_text(first) then
            set mbd_tr_data to bytes.from_text(first)
            if is_bmp_signature(mbd_tr_data) and length(mbd_tr_data) >= FILE_HEADER_SIZE then
                give back _mbd_image_rgba(decode_bmp(mbd_tr_data))
            end
            _mbd_fail("to_rgba text must contain BMP file bytes")
        end
        if is_list(first) then
            if _mbd_bmp_intent(first) then
                give back _mbd_image_rgba(decode_bmp(first))
            end
            if length(first) > 0 and is_list(first[0]) then
                set mbd_tr_pixels to []
                set mbd_tr_pixel_index to 0
                while mbd_tr_pixel_index < length(first)
                    set mbd_tr_pixel_end to _mbd_chunk_end(length(first), mbd_tr_pixel_index, CHUNK_SIZE)
                    while mbd_tr_pixel_index < mbd_tr_pixel_end
                        set mbd_tr_pixel to first[mbd_tr_pixel_index]
                        set mbd_tr_rgba to _mbd_rgba_pixel(mbd_tr_pixel, nothing, nothing, nothing)
                        append("mbd_tr_pixels", mbd_tr_rgba)
                        set mbd_tr_pixel_index to mbd_tr_pixel_index + 1
                    end
                end
                give back mbd_tr_pixels
            end
            if length(first) > 4 then
                set mbd_tr_numbers to yes
                set mbd_tr_item_index to 0
                while mbd_tr_item_index < length(first)
                    set mbd_tr_item_end to _mbd_chunk_end(length(first), mbd_tr_item_index, CHUNK_SIZE)
                    while mbd_tr_item_index < mbd_tr_item_end
                        if not is_number(first[mbd_tr_item_index]) then
                            set mbd_tr_numbers to no
                        end
                        set mbd_tr_item_index to mbd_tr_item_index + 1
                    end
                end
                if mbd_tr_numbers is yes then
                    set mbd_tr_channels to _mbd_flat_channels(length(first), second)
                    if length(first) % mbd_tr_channels is not 0 then
                        _mbd_fail("to_rgba flat buffer length " + to_text(length(first)) + " is not a multiple of " + to_text(mbd_tr_channels))
                    end
                    give back _mbd_flat_rgba(first, mbd_tr_channels)
                end
            end
            give back _mbd_rgba_pixel(first, second, third, fourth)
        end
        give back _mbd_rgba_pixel(first, second, third, fourth)
    end

    export parse_bmp_header, row_stride, decode_bmp, read_pixel, to_rgba, is_bmp_signature
end
