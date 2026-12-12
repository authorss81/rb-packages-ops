module media_bmp_header
    constant BMP_SIGNATURE_TEXT to "BM"
    constant FILE_HEADER_SIZE to 14
    constant CORE_HEADER_SIZE to 12
    constant INFO_HEADER_SIZE to 40
    to _mbh_fail(reason)
        assert(no, "media_bmp_header: " + reason)
        give back nothing
    end
    to _mbh_is_byte(value)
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
    to _mbh_bytes(value)
        if is_text(value) then
            give back bytes.from_text(value)
        end
        if not is_list(value) then
            _mbh_fail("data must be text or a list of byte values")
        end
        set mbh_result to []
        set mbh_index to 0
        while mbh_index < length(value)
            set mbh_item to value[mbh_index]
            if not _mbh_is_byte(mbh_item) then
                _mbh_fail("byte at index " + to_text(mbh_index) + " must be a whole number between 0 and 255")
            end
            set mbh_result to push(mbh_result, mbh_item)
            set mbh_index to mbh_index + 1
        end
        give back mbh_result
    end
    to _mbh_byte(data, index)
        if index < 0 or index >= length(data) then
            _mbh_fail("BMP header is truncated at byte " + to_text(index))
        end
        give back data[index]
    end
    to _mbh_u16le(data, offset)
        give back _mbh_byte(data, offset) + _mbh_byte(data, offset + 1) * 256
    end
    to _mbh_u32le(data, offset)
        set mbh_low to _mbh_u16le(data, offset)
        set mbh_high to _mbh_u16le(data, offset + 2)
        give back mbh_low + mbh_high * 65536
    end
    to _mbh_s32le(data, offset)
        set mbh_value to _mbh_u32le(data, offset)
        if mbh_value >= 2147483648 then
            give back mbh_value - 4294967296
        end
        give back mbh_value
    end
    to _mbh_compression_name(value)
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
    to is_bmp_signature(value)
        if is_text(value) then
            set mbh_data to bytes.from_text(value)
        else if is_list(value) then
            set mbh_data to value
        else
            give back no
        end
        if length(mbh_data) < 2 then
            give back no
        end
        if not _mbh_is_byte(mbh_data[0]) or not _mbh_is_byte(mbh_data[1]) then
            give back no
        end
        if mbh_data[0] is 66 and mbh_data[1] is 77 then
            give back yes
        end
        give back no
    end
    to _mbh_header_offset(data)
        if not is_bmp_signature(data) then
            _mbh_fail("invalid BMP signature; expected BM")
        end
        if length(data) < FILE_HEADER_SIZE then
            _mbh_fail("BMP file header requires at least 14 bytes")
        end
        give back _mbh_u32le(data, 10)
    end
    to bmp_pixel_offset(value)
        set mbh_data to _mbh_bytes(value)
        give back _mbh_header_offset(mbh_data)
    end
    to _mbh_core_info(data)
        set mbh_width to _mbh_u16le(data, 18)
        set mbh_height to _mbh_u16le(data, 20)
        give back {width: mbh_width, height: mbh_height, raw_height: mbh_height, top_down: no, planes: _mbh_u16le(data, 22), bit_count: _mbh_u16le(data, 24), compression: 0, image_size: 0, x_pixels_per_meter: 0, y_pixels_per_meter: 0, colors_used: 0, colors_important: 0}
    end
    to _mbh_info_info(data)
        set mbh_raw_height to _mbh_s32le(data, 22)
        set mbh_height to mbh_raw_height
        set mbh_top_down to no
        if mbh_raw_height < 0 then
            set mbh_height to 0 - mbh_raw_height
            set mbh_top_down to yes
        end
        give back {width: _mbh_s32le(data, 18), height: mbh_height, raw_height: mbh_raw_height, top_down: mbh_top_down, planes: _mbh_u16le(data, 26), bit_count: _mbh_u16le(data, 28), compression: _mbh_u32le(data, 30), image_size: _mbh_u32le(data, 34), x_pixels_per_meter: _mbh_s32le(data, 38), y_pixels_per_meter: _mbh_s32le(data, 42), colors_used: _mbh_u32le(data, 46), colors_important: _mbh_u32le(data, 50)}
    end
    to parse_bmp_header(value)
        set mbh_data to _mbh_bytes(value)
        if length(mbh_data) < FILE_HEADER_SIZE then
            _mbh_fail("BMP file header requires at least 14 bytes")
        end
        if not is_bmp_signature(mbh_data) then
            _mbh_fail("invalid BMP signature; expected BM")
        end
        if length(mbh_data) < 18 then
            _mbh_fail("BMP DIB header is truncated")
        end
        set mbh_file_size to _mbh_u32le(mbh_data, 2)
        set mbh_reserved1 to _mbh_u16le(mbh_data, 6)
        set mbh_reserved2 to _mbh_u16le(mbh_data, 8)
        set mbh_data_offset to _mbh_u32le(mbh_data, 10)
        set mbh_dib_size to _mbh_u32le(mbh_data, 14)
        set mbh_info to nothing
        if mbh_dib_size is CORE_HEADER_SIZE then
            if length(mbh_data) < FILE_HEADER_SIZE + CORE_HEADER_SIZE then
                _mbh_fail("BMP core header is truncated")
            end
            set mbh_info to _mbh_core_info(mbh_data)
        else if mbh_dib_size >= INFO_HEADER_SIZE then
            if length(mbh_data) < FILE_HEADER_SIZE + INFO_HEADER_SIZE then
                _mbh_fail("BMP info header is truncated")
            end
            set mbh_info to _mbh_info_info(mbh_data)
        else
            _mbh_fail("unsupported BMP DIB header size " + to_text(mbh_dib_size))
        end
        if mbh_info.width <= 0 then
            _mbh_fail("BMP width must be positive")
        end
        if mbh_info.height <= 0 then
            _mbh_fail("BMP height must be non-zero")
        end
        give back {signature: BMP_SIGNATURE_TEXT, magic: [66, 77], file_size: mbh_file_size, file_size_bytes: mbh_file_size, reserved1: mbh_reserved1, reserved2: mbh_reserved2, data_offset: mbh_data_offset, pixel_offset: mbh_data_offset, offset: mbh_data_offset, dib_header_size: mbh_dib_size, header_size: mbh_dib_size, width: mbh_info.width, height: mbh_info.height, height_raw: mbh_info.raw_height, top_down: mbh_info.top_down, planes: mbh_info.planes, bit_count: mbh_info.bit_count, bits_per_pixel: mbh_info.bit_count, bpp: mbh_info.bit_count, compression: mbh_info.compression, compression_name: _mbh_compression_name(mbh_info.compression), image_size: mbh_info.image_size, image_size_bytes: mbh_info.image_size, x_pixels_per_meter: mbh_info.x_pixels_per_meter, y_pixels_per_meter: mbh_info.y_pixels_per_meter, colors_used: mbh_info.colors_used, palette_size: mbh_info.colors_used, colors_important: mbh_info.colors_important, important_colors: mbh_info.colors_important}
    end
    to bmp_dimensions(value)
        set mbh_header to parse_bmp_header(value)
        give back {width: mbh_header.width, height: mbh_header.height}
    end
    export parse_bmp_header, bmp_pixel_offset, bmp_dimensions, is_bmp_signature
end
