module media_bmp_header
    constant BMP_SIGNATURE_TEXT to "BM"
    constant FILE_HEADER_SIZE to 14
    constant CORE_HEADER_SIZE to 12
    constant INFO_HEADER_SIZE to 40
    constant BITMAPV2INFOHEADER_SIZE to 52
    constant BITMAPV3INFOHEADER_SIZE to 56
    constant BITMAPV4HEADER_SIZE to 108
    constant BITMAPV5HEADER_SIZE to 124
    constant INT32_MIN to -2147483648
    constant MAX_DIMENSION to 1000000
    constant MAX_DECODED_PIXELS to 25000000
    constant MAX_IMAGE_SIZE to 67108864
    constant MAX_INPUT_SIZE to 67108864

    to _mbh_abort(message)
        // Assertion-independent, structurally non-returning failure guard.
        // Non-numeric conversion and the empty-list index both raise
        // unconditional runtime failures on conforming hosts.
        set mbh_abort_number to to_number("x" + message)
        set mbh_abort_empty to []
        give back mbh_abort_empty[0] + mbh_abort_number
    end

    to _mbh_fail(reason)
        set mbh_fail_message to "media_bmp_header: " + to_text(reason)
        assert(no, mbh_fail_message)
        give back _mbh_abort(mbh_fail_message)
    end

    to _mbh_is_byte(value)
        if not is_number(value) then
            give back no
        end
        // Reject NaN and infinities before math.floor, which is undefined for
        // non-finite inputs on some hosts.
        if value is not value then
            give back no
        end
        if value - value is not 0 then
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

    to _mbh_check_input_size(size)
        if size > MAX_INPUT_SIZE then
            _mbh_fail("BMP input exceeds maximum supported size")
        end
        give back nothing
    end

    to _mbh_text_char_limit()
        // Worst-case UTF-8 expansion is four bytes per text unit, so bounding
        // the character count first prevents amplification past MAX_INPUT_SIZE.
        give back math.floor(MAX_INPUT_SIZE / 4)
    end

    to _mbh_check_text_size(size)
        if size > _mbh_text_char_limit() then
            _mbh_fail("BMP text input exceeds maximum supported size")
        end
        give back nothing
    end

    to _mbh_header_prefix_limit()
        // No header field read by the parser lives beyond the largest file +
        // DIB header (14 + 124 bytes). Bitfield masks end even earlier (70).
        give back FILE_HEADER_SIZE + BITMAPV5HEADER_SIZE
    end

    to _mbh_validate_header_prefix(data)
        set mbh_limit to _mbh_header_prefix_limit()
        if length(data) < mbh_limit then
            set mbh_limit to length(data)
        end
        set mbh_index to 0
        while mbh_index < mbh_limit
            if not _mbh_is_byte(data[mbh_index]) then
                _mbh_fail("byte at index " + to_text(mbh_index) + " must be a whole number between 0 and 255")
            end
            set mbh_index to mbh_index + 1
        end
        give back nothing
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

    to _mbh_is_core_bit_count(value)
        if value is 1 or value is 4 or value is 8 or value is 24 then
            give back yes
        end
        give back no
    end

    to _mbh_is_info_bit_count(value)
        if value is 1 or value is 4 or value is 8 or value is 16 or value is 24 or value is 32 then
            give back yes
        end
        give back no
    end

    to _mbh_default_palette_entries(bit_count)
        if bit_count is 1 then
            give back 2
        end
        if bit_count is 4 then
            give back 16
        end
        if bit_count is 8 then
            give back 256
        end
        give back 0
    end

    to _mbh_validate_planes(planes)
        if planes is not 1 then
            _mbh_fail("BMP planes must be 1")
        end
    end

    to _mbh_validate_bit_count(bit_count, core)
        if core is yes then
            if not _mbh_is_core_bit_count(bit_count) then
                _mbh_fail("unsupported BMP core bit depth " + to_text(bit_count))
            end
        else
            if not _mbh_is_info_bit_count(bit_count) then
                _mbh_fail("unsupported BMP bit depth " + to_text(bit_count))
            end
        end
    end

    to _mbh_validate_compression(compression, bit_count)
        if compression is 0 then
            give back nothing
        end
        if compression is 1 then
            if bit_count is not 8 then
                _mbh_fail("BMP BI_RLE8 compression requires 8-bit pixels")
            end
            give back nothing
        end
        if compression is 2 then
            if bit_count is not 4 then
                _mbh_fail("BMP BI_RLE4 compression requires 4-bit pixels")
            end
            give back nothing
        end
        if compression is 3 or compression is 6 then
            if bit_count is not 16 then
                if bit_count is not 32 then
                    _mbh_fail("BMP bitfields compression requires 16-bit or 32-bit pixels")
                end
            end
            give back nothing
        end
        if compression is 4 or compression is 5 then
            if bit_count is not 8 and bit_count is not 16 and bit_count is not 24 and bit_count is not 32 then
                _mbh_fail("BMP JPEG/PNG compression requires 8, 16, 24, or 32-bit pixels")
            end
            give back nothing
        end
        if compression is 11 then
            if bit_count is not 32 then
                _mbh_fail("BMP BI_CMYK compression requires 32-bit pixels")
            end
            give back nothing
        end
        if compression is 12 then
            if bit_count is not 8 then
                _mbh_fail("BMP BI_CMYKRLE8 compression requires 8-bit pixels")
            end
            give back nothing
        end
        if compression is 13 then
            if bit_count is not 4 then
                _mbh_fail("BMP BI_CMYKRLE4 compression requires 4-bit pixels")
            end
            give back nothing
        end
        _mbh_fail("unsupported BMP compression " + to_text(compression))
    end

    to _mbh_palette_bytes(info, core, compression)
        if core is no and (compression is 4 or compression is 5) then
            // Embedded JPEG/PNG streams do not carry a BMP color table.
            give back 0
        end
        set mbh_entries to info.colors_used
        if core is yes then
            set mbh_entries to _mbh_default_palette_entries(info.bit_count)
        else if mbh_entries is 0 then
            set mbh_entries to _mbh_default_palette_entries(info.bit_count)
        end
        set mbh_max_entries to _mbh_default_palette_entries(info.bit_count)
        if mbh_entries > mbh_max_entries then
            _mbh_fail("BMP color table exceeds bit depth capacity")
        end
        if core is yes then
            give back mbh_entries * 3
        end
        give back mbh_entries * 4
    end

    to _mbh_mask_overlaps(first, second)
        set mbh_left to first
        set mbh_right to second
        set mbh_bit to 0
        while mbh_bit < 32
            if mbh_left mod 2 is 1 and mbh_right mod 2 is 1 then
                give back yes
            end
            set mbh_left to math.floor(mbh_left / 2)
            set mbh_right to math.floor(mbh_right / 2)
            set mbh_bit to mbh_bit + 1
        end
        give back no
    end

    to _mbh_bitfield_mask_count(compression)
        if compression is 6 then
            give back 4
        end
        give back 3
    end

    to _mbh_mask_end(dib_size, compression)
        if compression is 3 or compression is 6 then
            give back 54 + _mbh_bitfield_mask_count(compression) * 4
        end
        give back FILE_HEADER_SIZE + dib_size
    end

    to _mbh_validate_bitfield_masks(data, compression, bit_count)
        if compression is not 3 and compression is not 6 then
            give back nothing
        end
        set mbh_mask_count to _mbh_bitfield_mask_count(compression)
        set mbh_mask_start to 54
        set mbh_mask_end to mbh_mask_start + mbh_mask_count * 4
        if length(data) < mbh_mask_end then
            _mbh_fail("BMP bitfield masks are truncated")
        end
        set mbh_max_mask to 4294967295
        if bit_count is 16 then
            set mbh_max_mask to 65535
        end
        set mbh_seen_masks to []
        set mbh_index to 0
        while mbh_index < mbh_mask_count
            set mbh_mask to _mbh_u32le(data, mbh_mask_start + mbh_index * 4)
            if mbh_mask is 0 then
                _mbh_fail("BMP bitfield mask must be non-zero")
            end
            if mbh_mask > mbh_max_mask then
                _mbh_fail("BMP bitfield mask exceeds bit depth")
            end
            set mbh_previous to 0
            while mbh_previous < length(mbh_seen_masks)
                if _mbh_mask_overlaps(mbh_mask, mbh_seen_masks[mbh_previous]) then
                    _mbh_fail("BMP bitfield masks must not overlap")
                end
                set mbh_previous to mbh_previous + 1
            end
            set mbh_seen_masks to push(mbh_seen_masks, mbh_mask)
            set mbh_index to mbh_index + 1
        end
    end

    to is_bmp_signature(value)
        if is_text(value) then
            // Text signature checks inspect only the first two characters and
            // never materialize the full UTF-8 byte buffer.
            if length(value) < 2 or length(value) > _mbh_text_char_limit() then
                give back no
            end
            if text.slice(value, 0, 2) is not BMP_SIGNATURE_TEXT then
                give back no
            end
            give back yes
        end
        if not is_list(value) then
            give back no
        end
        set mbh_size to length(value)
        if mbh_size < 2 or mbh_size > MAX_INPUT_SIZE then
            give back no
        end
        if not _mbh_is_byte(value[0]) or not _mbh_is_byte(value[1]) then
            give back no
        end
        if value[0] is not 66 or value[1] is not 77 then
            give back no
        end
        // A BM-prefixed list still validates the remaining entries so a
        // non-byte value anywhere in the declared payload returns no.
        set mbh_index to 2
        while mbh_index < mbh_size
            if not _mbh_is_byte(value[mbh_index]) then
                give back no
            end
            set mbh_index to mbh_index + 1
        end
        give back yes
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
            // INT32_MIN has no representable positive counterpart in the BMP
            // signed-height field; reject it rather than accepting 2^31.
            if mbh_raw_height <= INT32_MIN then
                _mbh_fail("BMP height is out of range")
            end
            set mbh_height to 0 - mbh_raw_height
            set mbh_top_down to yes
        end
        give back {width: _mbh_s32le(data, 18), height: mbh_height, raw_height: mbh_raw_height, top_down: mbh_top_down, planes: _mbh_u16le(data, 26), bit_count: _mbh_u16le(data, 28), compression: _mbh_u32le(data, 30), image_size: _mbh_u32le(data, 34), x_pixels_per_meter: _mbh_s32le(data, 38), y_pixels_per_meter: _mbh_s32le(data, 42), colors_used: _mbh_u32le(data, 46), colors_important: _mbh_u32le(data, 50)}
    end

    to _mbh_validate_dimensions(info)
        if info.width <= 0 then
            _mbh_fail("BMP width must be positive")
        end
        if info.height <= 0 then
            _mbh_fail("BMP height must be non-zero")
        end
        if info.width > MAX_DIMENSION or info.height > MAX_DIMENSION then
            _mbh_fail("BMP dimensions exceed maximum supported size")
        end
    end

    to _mbh_required_image_size(info)
        // Dimensions are bounded before this call so the arithmetic cannot
        // overflow host numeric precision.
        set mbh_row_bits to info.width * info.bit_count
        set mbh_stride to math.floor((mbh_row_bits + 31) / 32) * 4
        give back mbh_stride * info.height
    end

    to _mbh_validate_payload(info, compression, data_offset, file_size)
        set mbh_available to file_size - data_offset
        // Every compression mode decodes to a full stride * height image, so
        // bound both decoded pixel count and decoded bytes (not just the
        // possibly tiny compressed payload) before accepting compressed
        // headers.
        if info.width * info.height > MAX_DECODED_PIXELS then
            _mbh_fail("BMP pixel payload exceeds maximum supported size")
        end
        set mbh_required to _mbh_required_image_size(info)
        if mbh_required > MAX_IMAGE_SIZE then
            _mbh_fail("BMP pixel payload exceeds maximum supported size")
        end
        if compression is 4 or compression is 5 then
            if info.image_size is 0 then
                _mbh_fail("BMP JPEG/PNG payload size must be positive")
            end
            if info.image_size > mbh_available then
                _mbh_fail("BMP image size exceeds available pixel data")
            end
            give back nothing
        end
        if compression is 1 or compression is 2 or compression is 12 or compression is 13 then
            if info.image_size > mbh_available then
                _mbh_fail("BMP image size exceeds available pixel data")
            end
            if mbh_available <= 0 then
                _mbh_fail("BMP pixel payload is truncated")
            end
            if info.image_size is 0 then
                _mbh_fail("BMP RLE payload size must be positive")
            end
            give back nothing
        end
        // Uncompressed RGB, CMYK, and bitfield formats need a full stride *
        // height buffer.
        if mbh_available < mbh_required then
            _mbh_fail("BMP pixel payload is truncated")
        end
        if info.image_size is not 0 then
            if info.image_size < mbh_required then
                _mbh_fail("BMP image size is smaller than pixel payload")
            end
            if info.image_size > mbh_available then
                _mbh_fail("BMP image size exceeds available pixel data")
            end
        end
        give back nothing
    end

    to _mbh_validate_orientation(info)
        if info.top_down is not yes then
            give back nothing
        end
        // Negative heights (top-down bitmaps) are only valid for uncompressed
        // and bitfield layouts, not RLE/JPEG/PNG/CMYKRLE streams.
        if info.compression is not 0 and info.compression is not 3 and info.compression is not 6 and info.compression is not 11 then
            _mbh_fail("BMP top-down orientation is not valid with compressed pixel data")
        end
        give back nothing
    end

    to _mbh_validate_palette_metadata(info, core, compression)
        if core is yes then
            give back nothing
        end
        if compression is 4 or compression is 5 then
            if info.colors_used is not 0 then
                _mbh_fail("BMP JPEG/PNG color table must be empty")
            end
            if info.colors_important is not 0 then
                _mbh_fail("BMP JPEG/PNG important color count must be zero")
            end
            give back nothing
        end
        set mbh_effective to info.colors_used
        if mbh_effective is 0 then
            set mbh_effective to _mbh_default_palette_entries(info.bit_count)
        end
        if info.colors_important > mbh_effective then
            _mbh_fail("BMP important color count exceeds colors used")
        end
        give back nothing
    end

    to _mbh_parse_header_context(data)
        _mbh_validate_header_prefix(data)
        if length(data) < FILE_HEADER_SIZE then
            _mbh_fail("BMP file header requires at least 14 bytes")
        end
        // Check the first two validated bytes directly instead of rescanning
        // the entire buffer through is_bmp_signature.
        if data[0] is not 66 or data[1] is not 77 then
            _mbh_fail("invalid BMP signature; expected BM")
        end
        if length(data) < 18 then
            _mbh_fail("BMP DIB header is truncated")
        end
        set mbh_file_size to _mbh_u32le(data, 2)
        set mbh_reserved1 to _mbh_u16le(data, 6)
        set mbh_reserved2 to _mbh_u16le(data, 8)
        set mbh_data_offset to _mbh_u32le(data, 10)
        set mbh_dib_size to _mbh_u32le(data, 14)
        if mbh_reserved1 is not 0 or mbh_reserved2 is not 0 then
            _mbh_fail("BMP reserved fields must be zero")
        end
        set mbh_info to nothing
        set mbh_is_core to no
        if mbh_dib_size is CORE_HEADER_SIZE then
            if length(data) < FILE_HEADER_SIZE + CORE_HEADER_SIZE then
                _mbh_fail("BMP core header is truncated")
            end
            set mbh_info to _mbh_core_info(data)
            set mbh_is_core to yes
        else if mbh_dib_size is INFO_HEADER_SIZE or mbh_dib_size is BITMAPV2INFOHEADER_SIZE or mbh_dib_size is BITMAPV3INFOHEADER_SIZE or mbh_dib_size is BITMAPV4HEADER_SIZE or mbh_dib_size is BITMAPV5HEADER_SIZE then
            if length(data) < FILE_HEADER_SIZE + mbh_dib_size then
                _mbh_fail("BMP info header is truncated")
            end
            set mbh_info to _mbh_info_info(data)
        else
            _mbh_fail("unsupported BMP DIB header size " + to_text(mbh_dib_size))
        end
        _mbh_validate_planes(mbh_info.planes)
        _mbh_validate_bit_count(mbh_info.bit_count, mbh_is_core)
        if mbh_is_core is no then
            _mbh_validate_compression(mbh_info.compression, mbh_info.bit_count)
            _mbh_validate_orientation(mbh_info)
        end
        _mbh_validate_palette_metadata(mbh_info, mbh_is_core, mbh_info.compression)
        set mbh_palette_bytes to _mbh_palette_bytes(mbh_info, mbh_is_core, mbh_info.compression)
        if mbh_is_core is no then
            _mbh_validate_bitfield_masks(data, mbh_info.compression, mbh_info.bit_count)
        end
        set mbh_mask_end to _mbh_mask_end(mbh_dib_size, mbh_info.compression)
        set mbh_header_end to FILE_HEADER_SIZE + mbh_dib_size
        if mbh_mask_end > mbh_header_end then
            set mbh_header_end to mbh_mask_end
        end
        set mbh_min_data_offset to mbh_header_end + mbh_palette_bytes
        if mbh_data_offset < mbh_min_data_offset then
            _mbh_fail("BMP pixel data offset overlaps header or palette")
        end
        give back {file_size: mbh_file_size, reserved1: mbh_reserved1, reserved2: mbh_reserved2, data_offset: mbh_data_offset, dib_size: mbh_dib_size, info: mbh_info}
    end

    to _mbh_validate_exact_length(ctx, data_length)
        if ctx.data_offset > data_length then
            _mbh_fail("BMP pixel data offset exceeds available data")
        end
        if ctx.file_size < ctx.data_offset then
            _mbh_fail("BMP file size is smaller than pixel data offset")
        end
        if ctx.file_size > data_length then
            _mbh_fail("BMP file size exceeds available data")
        end
        if data_length > ctx.file_size then
            _mbh_fail("BMP has trailing bytes beyond declared file size")
        end
        if ctx.file_size > MAX_INPUT_SIZE then
            _mbh_fail("BMP file size exceeds maximum supported size")
        end
        give back nothing
    end

    to _mbh_preflight_text(value, char_count)
        // Validate the bounded header prefix before converting a large text
        // value into a full byte array. Each text unit expands to between one
        // and four UTF-8 bytes, so total byte length is bounded by
        // [char_count, char_count * 4].
        set mbh_prefix_text to text.slice(value, 0, _mbh_header_prefix_limit())
        set mbh_prefix_bytes to bytes.from_text(mbh_prefix_text)
        set mbh_ctx to _mbh_parse_header_context(mbh_prefix_bytes)
        set mbh_max_bytes to char_count * 4
        if mbh_ctx.data_offset > mbh_max_bytes then
            _mbh_fail("BMP pixel data offset exceeds available data")
        end
        if mbh_ctx.file_size < mbh_ctx.data_offset then
            _mbh_fail("BMP file size is smaller than pixel data offset")
        end
        if mbh_ctx.file_size > mbh_max_bytes then
            _mbh_fail("BMP file size exceeds available data")
        end
        if char_count > mbh_ctx.file_size then
            _mbh_fail("BMP has trailing bytes beyond declared file size")
        end
        if mbh_ctx.file_size > MAX_INPUT_SIZE then
            _mbh_fail("BMP file size exceeds maximum supported size")
        end
        _mbh_validate_dimensions(mbh_ctx.info)
        _mbh_validate_payload(mbh_ctx.info, mbh_ctx.info.compression, mbh_ctx.data_offset, mbh_ctx.file_size)
        give back nothing
    end

    to _mbh_bytes(value)
        if is_text(value) then
            set mbh_chars to length(value)
            _mbh_check_text_size(mbh_chars)
            if mbh_chars > _mbh_header_prefix_limit() then
                _mbh_preflight_text(value, mbh_chars)
            end
            set mbh_text_bytes to bytes.from_text(value)
            _mbh_check_input_size(length(mbh_text_bytes))
            give back mbh_text_bytes
        end
        if not is_list(value) then
            _mbh_fail("data must be text or a list of byte values")
        end
        set mbh_size to length(value)
        _mbh_check_input_size(mbh_size)
        // Fail closed on every list element, including payload entries beyond
        // the header prefix, before any field is parsed.
        set mbh_index to 0
        while mbh_index < mbh_size
            if not _mbh_is_byte(value[mbh_index]) then
                _mbh_fail("byte at index " + to_text(mbh_index) + " must be a whole number between 0 and 255")
            end
            set mbh_index to mbh_index + 1
        end
        give back value
    end

    to parse_bmp_header(value)
        set mbh_data to _mbh_bytes(value)
        set mbh_ctx to _mbh_parse_header_context(mbh_data)
        _mbh_validate_exact_length(mbh_ctx, length(mbh_data))
        _mbh_validate_dimensions(mbh_ctx.info)
        _mbh_validate_payload(mbh_ctx.info, mbh_ctx.info.compression, mbh_ctx.data_offset, mbh_ctx.file_size)
        give back {signature: BMP_SIGNATURE_TEXT, magic: [66, 77], file_size: mbh_ctx.file_size, file_size_bytes: mbh_ctx.file_size, reserved1: mbh_ctx.reserved1, reserved2: mbh_ctx.reserved2, data_offset: mbh_ctx.data_offset, pixel_offset: mbh_ctx.data_offset, offset: mbh_ctx.data_offset, dib_header_size: mbh_ctx.dib_size, header_size: mbh_ctx.dib_size, width: mbh_ctx.info.width, height: mbh_ctx.info.height, height_raw: mbh_ctx.info.raw_height, top_down: mbh_ctx.info.top_down, planes: mbh_ctx.info.planes, bit_count: mbh_ctx.info.bit_count, bits_per_pixel: mbh_ctx.info.bit_count, bpp: mbh_ctx.info.bit_count, compression: mbh_ctx.info.compression, compression_name: _mbh_compression_name(mbh_ctx.info.compression), image_size: mbh_ctx.info.image_size, image_size_bytes: mbh_ctx.info.image_size, x_pixels_per_meter: mbh_ctx.info.x_pixels_per_meter, y_pixels_per_meter: mbh_ctx.info.y_pixels_per_meter, colors_used: mbh_ctx.info.colors_used, palette_size: mbh_ctx.info.colors_used, colors_important: mbh_ctx.info.colors_important, important_colors: mbh_ctx.info.colors_important}
    end

    to bmp_pixel_offset(value)
        set mbh_header to parse_bmp_header(value)
        give back mbh_header.data_offset
    end

    to bmp_dimensions(value)
        set mbh_header to parse_bmp_header(value)
        give back {width: mbh_header.width, height: mbh_header.height}
    end

    export parse_bmp_header, bmp_pixel_offset, bmp_dimensions, is_bmp_signature
end
