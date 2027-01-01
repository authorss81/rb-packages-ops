// Tests for the media_png_chunk package. Vectors were produced with Python's
// zlib and struct modules from the PNG specification.
test "is_png_signature accepts the eight byte signature"
    import media_png_chunk to P
    expect P.is_png_signature([137, 80, 78, 71, 13, 10, 26, 10]) to be yes
    expect P.is_png_signature([137, 80, 78, 71, 13, 10, 26, 10, 0]) to be yes
    expect P.is_png_signature([137, 80, 78, 71, 13, 10, 26, 11]) to be no
    expect P.is_png_signature([0, 80, 78, 71, 13, 10, 26, 10]) to be no
end
test "is_png_signature rejects short, invalid and wrong typed values"
    import media_png_chunk to P
    expect P.is_png_signature([]) to be no
    expect P.is_png_signature([137, 80, 78, 71]) to be no
    expect P.is_png_signature(nothing) to be no
    expect P.is_png_signature(42) to be no
    expect P.is_png_signature({value: 1}) to be no
    expect P.is_png_signature([137, 80, 78, 71, 13, 10, 26, 256]) to be no
    expect P.is_png_signature([137, 80, 78, 71, 13, 10, 26, 1.5]) to be no
end
test "chunk_type reads text, byte lists, chunks and records"
    import media_png_chunk to P
    set chunk to [0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85]
    expect P.chunk_type("IHDR") to be "IHDR"
    expect P.chunk_type([73, 72, 68, 82]) to be "IHDR"
    expect P.chunk_type(chunk) to be "IHDR"
    expect P.chunk_type({type: "IDAT", length: 0}) to be "IDAT"
    expect P.chunk_type({chunk_type: "IEND"}) to be "IEND"
end
test "chunk_type skips the PNG signature and honors an explicit offset"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85]
    set two to [0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    expect P.chunk_type(png) to be "IHDR"
    expect P.chunk_type(two, 25) to be "IEND"
end
test "chunk_type rejects malformed records, types and offsets"
    import media_png_chunk to P
    set caught to no
    try
        P.chunk_type({length: 3})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.chunk_type([73, 72, 49, 82])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.chunk_type([0, 0, 0, 1])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.chunk_type([0, 0, 0, 13, 73, 72], 0)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.chunk_type([0, 0, 0, 13, 73, 72, 68, 82], -1)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "decode_png_chunk reads an IHDR chunk envelope"
    import media_png_chunk to P
    set chunk to [0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85]
    set decoded to P.decode_png_chunk(chunk)
    expect decoded.type to be "IHDR"
    expect decoded.chunk_type to be "IHDR"
    expect decoded.length to be 13
    expect decoded.data_length to be 13
    expect decoded.offset to be 0
    expect decoded.data_offset to be 8
    expect decoded.crc_offset to be 21
    expect decoded.next to be 25
    expect decoded.end_offset to be 25
    expect decoded.total_size to be 25
    expect decoded.crc to be 981375829
    expect decoded.stored_crc to be 981375829
    expect decoded.computed_crc to be 981375829
    expect decoded.crc_ok to be yes
    expect decoded.critical to be yes
    expect decoded.ancillary to be no
    expect decoded.private to be no
    expect decoded.reserved to be no
    expect decoded.safe_to_copy to be no
    expect length(decoded.data) to be 13
    expect decoded.data[0] to be 0
    expect decoded.data[3] to be 1
    expect decoded.data[7] to be 1
    expect decoded.data[8] to be 8
    expect decoded.data[9] to be 0
end
test "decode_png_chunk reads ancillary text and physical chunks"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 15, 116, 69, 88, 116, 65, 117, 116, 104, 111, 114, 0, 111, 112, 101, 110, 99, 111, 100, 101, 7, 15, 164, 202, 0, 0, 0, 9, 112, 72, 89, 115, 0, 0, 11, 19, 0, 0, 11, 19, 1, 0, 154, 156, 24, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set text_chunk to P.decode_png_chunk(png, 33)
    expect text_chunk.type to be "tEXt"
    expect text_chunk.length to be 15
    expect text_chunk.ancillary to be yes
    expect text_chunk.private to be no
    expect text_chunk.reserved to be no
    expect text_chunk.safe_to_copy to be yes
    expect text_chunk.crc_ok to be yes
    expect text_chunk.crc to be 118465738
    expect text_chunk.data[0] to be 65
    expect text_chunk.data[6] to be 0
    expect text_chunk.next to be 60
    set phys_chunk to P.decode_png_chunk(png, text_chunk.next)
    expect phys_chunk.type to be "pHYs"
    expect phys_chunk.length to be 9
    expect phys_chunk.crc_ok to be yes
    expect phys_chunk.crc to be 10132504
    expect phys_chunk.data[2] to be 11
    expect phys_chunk.data[3] to be 19
    expect phys_chunk.data[8] to be 1
end
test "decode_png_chunk skips the signature when no offset is given"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85]
    set decoded to P.decode_png_chunk(png)
    expect decoded.type to be "IHDR"
    expect decoded.offset to be 8
    expect decoded.next to be 33
end
test "decode_png_chunk exposes a CRC mismatch without hiding the payload"
    import media_png_chunk to P
    set chunk to [0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 170]
    set decoded to P.decode_png_chunk(chunk)
    expect decoded.type to be "IHDR"
    expect decoded.length to be 13
    expect decoded.crc_ok to be no
    expect decoded.crc to be 981375914
    expect decoded.computed_crc to be 981375829
end
test "decode_png_chunk rejects truncated envelopes and payloads"
    import media_png_chunk to P
    set caught to no
    try
        P.decode_png_chunk([])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.decode_png_chunk([0, 0, 0, 13, 73, 72, 68, 82])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.decode_png_chunk([0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "decode_png_chunk rejects oversized and malformed chunks"
    import media_png_chunk to P
    set caught to no
    try
        P.decode_png_chunk([255, 255, 255, 255, 73, 68, 65, 84, 0, 0, 0, 0])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.decode_png_chunk([0, 0, 0, 0, 73, 72, 49, 82, 0, 0, 0, 0])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.decode_png_chunk([0, 0, 0, 0, 73, 69, 78, 68, 0, 0, 0, 0], -1)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.decode_png_chunk([0, 0, 0, 0, 73, 69, 78, 68, 0, 0, 0, 0], 0.5)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.decode_png_chunk(42)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "parse_png_header reads an 8-bit grayscale image"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set header to P.parse_png_header(png)
    expect header.signature to be "PNG"
    expect header.magic to be [137, 80, 78, 71, 13, 10, 26, 10]
    expect header.width to be 1
    expect header.height to be 1
    expect header.bit_depth to be 8
    expect header.color_type to be 0
    expect header.color_type_name to be "grayscale"
    expect header.channels to be 1
    expect header.bits_per_pixel to be 8
    expect header.compression to be 0
    expect header.compression_name to be "deflate"
    expect header.filter to be 0
    expect header.filter_name to be "adaptive"
    expect header.interlace to be 0
    expect header.interlace_name to be "none"
    expect header.chunk_length to be 13
    expect header.chunk_type to be "IHDR"
    expect header.crc to be 981375829
    expect header.crc_ok to be yes
    expect header.data_offset to be 16
    expect header.header_size to be 33
    expect header.offset to be 33
    expect header.next to be 33
    expect header.chunk.type to be "IHDR"
end
test "parse_png_header reads truecolor alpha and indexed images"
    import media_png_chunk to P
    set rgba to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 2, 0, 0, 0, 2, 8, 6, 0, 0, 0, 114, 182, 13, 36, 0, 0, 0, 23, 73, 68, 65, 84, 120, 156, 99, 248, 207, 192, 240, 159, 225, 63, 144, 100, 0, 145, 255, 255, 255, 7, 0, 70, 203, 8, 248, 123, 120, 78, 208, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set rgba_header to P.parse_png_header(rgba)
    expect rgba_header.width to be 2
    expect rgba_header.height to be 2
    expect rgba_header.color_type to be 6
    expect rgba_header.color_type_name to be "truecolor_alpha"
    expect rgba_header.channels to be 4
    expect rgba_header.bits_per_pixel to be 32
    set indexed to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, 0, 40, 203, 52, 187, 0, 0, 0, 6, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 210, 135, 239, 113, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set indexed_header to P.parse_png_header(indexed)
    expect indexed_header.color_type to be 3
    expect indexed_header.color_type_name to be "indexed"
    expect indexed_header.channels to be 1
    expect indexed_header.bits_per_pixel to be 8
end
test "parse_png_header reads the Adam7 interlace flag"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 1, 77, 121, 171, 195]
    set header to P.parse_png_header(png)
    expect header.interlace to be 1
    expect header.interlace_name to be "adam7"
    expect header.crc_ok to be yes
end
test "parse_png_header rejects a bad signature and short input"
    import media_png_chunk to P
    set bad_signature to [0, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85]
    set caught to no
    try
        P.parse_png_header([])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header([137, 80, 78, 71])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header(bad_signature)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "parse_png_header rejects a non-IHDR first chunk"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 3, 116, 69, 88, 116, 107, 0, 118, 203, 4, 243, 144, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    try
        P.parse_png_header(png)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "parse_png_header rejects an IHDR with the wrong length"
    import media_png_chunk to P
    set chunk to [0, 0, 0, 14, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 0, 201, 57, 52, 109]
    set png to chain([137, 80, 78, 71, 13, 10, 26, 10], chunk)
    set caught to no
    try
        P.parse_png_header(png)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "parse_png_header validates compression, filter and interlace"
    import media_png_chunk to P
    set bad_compression to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 1, 0, 0, 59, 188, 241, 98]
    set bad_filter to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 1, 0, 35, 101, 170, 20]
    set bad_interlace to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 2, 212, 112, 250, 121]
    set caught to no
    try
        P.parse_png_header(bad_compression)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header(bad_filter)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header(bad_interlace)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "parse_png_header validates bit depth and color type pairs"
    import media_png_chunk to P
    set bad_combo to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 4, 6, 0, 0, 0, 218, 229, 41, 136]
    set bad_depth to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 3, 0, 0, 0, 0, 77, 174, 170, 68]
    set bad_color to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 5, 0, 0, 0, 13, 160, 107, 103]
    set caught to no
    try
        P.parse_png_header(bad_combo)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header(bad_depth)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header(bad_color)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "parse_png_header rejects zero width and height"
    import media_png_chunk to P
    set zero_width to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 0, 0, 0, 0, 1, 8, 0, 0, 0, 0, 213, 188, 240, 107]
    set zero_height to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 0, 8, 0, 0, 0, 0, 241, 34, 72, 240]
    set caught to no
    try
        P.parse_png_header(zero_width)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header(zero_height)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "parse_png_header can defer CRC validation"
    import media_png_chunk to P
    set bad_crc to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 2, 0, 0, 0, 2, 8, 6, 0, 0, 0, 114, 182, 13, 219]
    set caught to no
    try
        P.parse_png_header(bad_crc)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set header to P.parse_png_header(bad_crc, no)
    expect header.width to be 2
    expect header.height to be 2
    expect header.crc_ok to be no
    set caught to no
    try
        P.parse_png_header(bad_crc, "no")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "read_png_chunks returns every chunk of a minimal PNG"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set chunks to P.read_png_chunks(png)
    expect length(chunks) to be 3
    expect chunks[0].type to be "IHDR"
    expect chunks[0].length to be 13
    expect chunks[0].crc_ok to be yes
    expect chunks[1].type to be "IDAT"
    expect chunks[1].length to be 10
    expect chunks[1].crc_ok to be yes
    expect chunks[2].type to be "IEND"
    expect chunks[2].length to be 0
    expect chunks[2].crc_ok to be yes
    expect chunks[2].next to be length(png)
end
test "read_png_chunks keeps ancillary chunks in order"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 15, 116, 69, 88, 116, 65, 117, 116, 104, 111, 114, 0, 111, 112, 101, 110, 99, 111, 100, 101, 7, 15, 164, 202, 0, 0, 0, 9, 112, 72, 89, 115, 0, 0, 11, 19, 0, 0, 11, 19, 1, 0, 154, 156, 24, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set chunks to P.read_png_chunks(png)
    expect length(chunks) to be 5
    expect chunks[0].type to be "IHDR"
    expect chunks[1].type to be "tEXt"
    expect chunks[1].ancillary to be yes
    expect chunks[2].type to be "pHYs"
    expect chunks[2].ancillary to be yes
    expect chunks[3].type to be "IDAT"
    expect chunks[3].critical to be yes
    expect chunks[4].type to be "IEND"
    expect P.chunk_type(chunks[1]) to be "tEXt"
    expect chunks[1].data[6] to be 0
end
test "read_png_chunks rejects a CRC mismatch by default"
    import media_png_chunk to P
    set bad_ihdr to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 170, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set bad_idat to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 142, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    try
        P.read_png_chunks(bad_ihdr)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks(bad_idat)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "read_png_chunks can defer CRC validation"
    import media_png_chunk to P
    set bad_idat to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 142, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set chunks to P.read_png_chunks(bad_idat, no)
    expect length(chunks) to be 3
    expect chunks[1].type to be "IDAT"
    expect chunks[1].crc_ok to be no
    expect chunks[2].type to be "IEND"
end
test "read_png_chunks rejects missing, duplicate and malformed structure"
    import media_png_chunk to P
    set no_iend to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113]
    set duplicate to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set iend_data to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 1, 73, 69, 78, 68, 120, 143, 196, 182, 239]
    set text_first to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 3, 116, 69, 88, 116, 107, 0, 118, 203, 4, 243, 144, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    try
        P.read_png_chunks(no_iend)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks(duplicate)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks(iend_data)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks(text_first)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "read_png_chunks rejects empty, short and non-PNG inputs"
    import media_png_chunk to P
    set caught to no
    try
        P.read_png_chunks([])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks([137, 80, 78, 71])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks([0, 80, 78, 71, 13, 10, 26, 10])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks("not a PNG")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks([137, 80, 78, 71, 13, 10, 26, 10], "strict")
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "png_crc32 matches the PNG reference checksum"
    import media_png_chunk to P
    expect P.png_crc32([]) to be 0
    expect P.png_crc32("IHDR") to be 2829168138
    expect P.png_crc32([73, 72, 68, 82]) to be 2829168138
    expect P.png_crc32("123456789") to be 3421780262
    set caught to no
    try
        P.png_crc32([256])
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "decode and read agree on chunk offsets and totals"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set chunks to P.read_png_chunks(png)
    set offset to 8
    for each chunk in chunks
        set decoded to P.decode_png_chunk(png, offset)
        expect decoded.offset to be offset
        expect decoded.type to be chunk.type
        expect decoded.length to be chunk.length
        expect decoded.crc to be chunk.crc
        expect decoded.crc_ok to be yes
        set offset to decoded.next
    end
    expect offset to be length(png)
end
test "is_png_signature rejects non-byte trailing entries"
    import media_png_chunk to P
    expect P.is_png_signature([137, 80, 78, 71, 13, 10, 26, 10, 999]) to be no
    expect P.is_png_signature([137, 80, 78, 71, 13, 10, 26, 10, -1]) to be no
    expect P.is_png_signature([137, 80, 78, 71, 13, 10, 26, 10, 1.5]) to be no
end
test "chunk_type validates record fields and explicit offsets"
    import media_png_chunk to P
    set caught to no
    set message to ""
    try
        P.chunk_type({type: "IHDR\nX"})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "exactly four bytes") to be yes
    set caught to no
    try
        P.chunk_type({type: "ihdr"})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "reserved bit") to be yes
    set caught to no
    try
        P.chunk_type({type: "IHDR"}, -5)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "must not be negative") to be yes
    set caught to no
    try
        P.chunk_type({chunk_type: "IEND"}, 1.5)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    expect P.chunk_type({type: "IHDR"}, 3) to be "IHDR"
    expect P.chunk_type({type: [73, 72, 68, 82]}) to be "IHDR"
    expect P.chunk_type({chunk_type: [73, 69, 78, 68]}) to be "IEND"
end
test "parse_png_header accepts 16-bit truecolor and grayscale alpha"
    import media_png_chunk to P
    set truecolor to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 2, 0, 0, 0, 2, 16, 2, 0, 0, 0, 173, 68, 70, 48]
    set grayalpha to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 2, 0, 0, 0, 2, 16, 4, 0, 0, 0, 136, 47, 25, 236]
    set truecolor_header to P.parse_png_header(truecolor)
    expect truecolor_header.bit_depth to be 16
    expect truecolor_header.color_type to be 2
    expect truecolor_header.color_type_name to be "truecolor"
    expect truecolor_header.channels to be 3
    expect truecolor_header.bits_per_pixel to be 48
    set grayalpha_header to P.parse_png_header(grayalpha)
    expect grayalpha_header.bit_depth to be 16
    expect grayalpha_header.color_type to be 4
    expect grayalpha_header.color_type_name to be "grayscale_alpha"
    expect grayalpha_header.channels to be 2
    expect grayalpha_header.bits_per_pixel to be 32
end
test "parse_png_header enforces the dimension limit"
    import media_png_chunk to P
    set maximum to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 127, 255, 255, 255, 0, 0, 0, 1, 8, 0, 0, 0, 0, 133, 93, 108, 1]
    set too_wide to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 128, 0, 0, 0, 0, 0, 0, 1, 8, 0, 0, 0, 0, 117, 214, 213, 124]
    set header to P.parse_png_header(maximum)
    expect header.width to be 2147483647
    expect header.height to be 1
    set caught to no
    set message to ""
    try
        P.parse_png_header(too_wide)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "width exceeds the specification limit") to be yes
end
test "parse_png_header rejects oversized IHDR without reading its payload"
    import media_png_chunk to P
    set truncated to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 100, 73, 72, 68, 82, 0, 0, 0]
    set complete to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 20, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 66, 84, 185, 133]
    set caught to no
    set message to ""
    try
        P.parse_png_header(truncated)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "IHDR chunk must be 13 bytes") to be yes
    set caught to no
    try
        P.parse_png_header(complete)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "read_png_chunks validates the IHDR envelope and fields"
    import media_png_chunk to P
    set bad_length to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 0, 73, 72, 68, 82, 168, 161, 174, 10, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set bad_color to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 5, 0, 0, 0, 13, 160, 107, 103, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    set message to ""
    try
        P.read_png_chunks(bad_length)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "IHDR chunk must be 13 bytes") to be yes
    set caught to no
    try
        P.read_png_chunks(bad_color)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "not valid for color type 5") to be yes
end
test "read_png_chunks handles many small chunks in linear time"
    import media_png_chunk to P
    set png to []
    for each signature_byte in [137, 80, 78, 71, 13, 10, 26, 10]
        append("png", signature_byte)
    end
    for each ihdr_byte in [0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85]
        append("png", ihdr_byte)
    end
    set text_chunk to [0, 0, 0, 0, 116, 69, 88, 116, 150, 66, 197, 133]
    set index to 0
    while index < 8000
        for each text_byte in text_chunk
            append("png", text_byte)
        end
        set index to index + 1
    end
    for each idat_byte in [0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113]
        append("png", idat_byte)
    end
    for each iend_byte in [0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
        append("png", iend_byte)
    end
    set started to time.now()
    set chunks to P.read_png_chunks(png, no)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect length(chunks) to be 8003
    expect chunks[0].type to be "IHDR"
    expect chunks[1].type to be "tEXt"
    expect chunks[4000].type to be "tEXt"
    expect chunks[8000].type to be "tEXt"
    expect chunks[8001].type to be "IDAT"
    expect chunks[8002].type to be "IEND"
    expect elapsed < 15 to be yes
end
test "attacker sized inputs avoid quadratic copying"
    import media_png_chunk to P
    set large to []
    set index to 0
    while index < 40000
        append("large", 0)
        set index to index + 1
    end
    set started to time.now()
    set caught to no
    try
        P.read_png_chunks(large)
    catch error of Runtime
        set caught to yes
    end
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect caught to be yes
    expect elapsed < 5 to be yes
    set payload to [0, 0, 125, 0, 73, 68, 65, 84]
    set index to 0
    while index < 32000
        append("payload", 0)
        set index to index + 1
    end
    for each crc_byte in [0, 0, 0, 0]
        append("payload", crc_byte)
    end
    set started to time.now()
    set decoded to P.decode_png_chunk(payload, 0, no)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect decoded.length to be 32000
    expect elapsed < 5 to be yes
    set probe to []
    set index to 0
    while index < 39992
        append("probe", 0)
        set index to index + 1
    end
    for each type_byte in [0, 0, 0, 0, 73, 69, 78, 68]
        append("probe", type_byte)
    end
    set started to time.now()
    set chunk_name to P.chunk_type(probe, 39992)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect chunk_name to be "IEND"
    expect elapsed < 5 to be yes
end
test "read_png_chunks and decode_png_chunk skip large CRC work"
    import media_png_chunk to P
    set big_chunk to [0, 0, 31, 64, 73, 68, 65, 84]
    set index to 0
    while index < 8000
        set big_chunk to push(big_chunk, 0)
        set index to index + 1
    end
    set index to 0
    while index < 4
        set big_chunk to push(big_chunk, 0)
        set index to index + 1
    end
    set decoded to P.decode_png_chunk(big_chunk, 0, no)
    expect decoded.length to be 8000
    expect decoded.computed_crc to be nothing
    expect decoded.crc_ok to be no
    expect decoded.crc_verified to be no
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85]
    for each chunk_byte in big_chunk
        set png to push(png, chunk_byte)
    end
    for each iend_byte in [0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
        set png to push(png, iend_byte)
    end
    set chunks to P.read_png_chunks(png, no)
    expect length(chunks) to be 3
    expect chunks[1].type to be "IDAT"
    expect chunks[1].length to be 8000
    expect chunks[1].computed_crc to be nothing
end
test "read_png_chunks rejects a lowercase reserved type bit"
    import media_png_chunk to P
    set reserved_chunk to [0, 0, 0, 0, 116, 69, 120, 116, 3, 198, 225, 39]
    set caught to no
    set message to ""
    try
        P.decode_png_chunk(reserved_chunk)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "reserved bit") to be yes
end
test "read_png_chunks stops at the first IEND"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set chunks to P.read_png_chunks(png)
    expect length(chunks) to be 3
    expect chunks[2].type to be "IEND"
    expect chunks[2].next to be 67
end
test "every export rejects nil input"
    import media_png_chunk to P
    expect P.is_png_signature(nothing) to be no
    set caught to no
    try
        P.chunk_type(nothing)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.decode_png_chunk(nothing)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.parse_png_header(nothing)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.read_png_chunks(nothing)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        P.png_crc32(nothing)
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
test "malformed inputs raise descriptive Runtime errors"
    import media_png_chunk to P
    set caught to no
    set message to ""
    try
        P.decode_png_chunk([])
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "truncated at byte 0") to be yes
    set caught to no
    try
        P.parse_png_header([0, 80, 78, 71, 13, 10, 26, 10])
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "invalid PNG signature") to be yes
    set caught to no
    try
        P.read_png_chunks([137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85])
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "missing the IEND chunk") to be yes
end

test "read_png_chunks accepts a palette image with consecutive IDAT chunks"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, 0, 40, 203, 52, 187, 0, 0, 0, 6, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 210, 135, 239, 113, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 68, 65, 84, 53, 175, 6, 30, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set chunks to P.read_png_chunks(png)
    expect length(chunks) to be 5
    expect chunks[0].type to be "IHDR"
    expect chunks[1].type to be "PLTE"
    expect chunks[1].length to be 6
    expect chunks[1].critical to be yes
    expect chunks[1].data[0] to be 255
    expect chunks[1].data[4] to be 255
    expect chunks[2].type to be "IDAT"
    expect chunks[2].length to be 10
    expect chunks[3].type to be "IDAT"
    expect chunks[3].length to be 0
    expect chunks[4].type to be "IEND"
end
test "read_png_chunks rejects malformed PLTE chunks"
    import media_png_chunk to P
    set bad_length to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, 0, 40, 203, 52, 187, 0, 0, 0, 4, 80, 76, 84, 69, 255, 0, 0, 0, 106, 166, 168, 139, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set after_idat to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, 0, 40, 203, 52, 187, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 6, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 210, 135, 239, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set duplicate to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, 0, 40, 203, 52, 187, 0, 0, 0, 6, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 210, 135, 239, 113, 0, 0, 0, 6, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 210, 135, 239, 113, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    set message to ""
    try
        P.read_png_chunks(bad_length)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "multiple of 3") to be yes
    set caught to no
    try
        P.read_png_chunks(after_idat)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "before IDAT") to be yes
    set caught to no
    try
        P.read_png_chunks(duplicate)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "more than one PLTE") to be yes
end
test "read_png_chunks enforces palette rules for grayscale and indexed images"
    import media_png_chunk to P
    set grayscale_plte to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 6, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 210, 135, 239, 113, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set missing_plte to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, 0, 40, 203, 52, 187, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    set message to ""
    try
        P.read_png_chunks(grayscale_plte)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "grayscale") to be yes
    set caught to no
    try
        P.read_png_chunks(missing_plte)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "requires a PLTE") to be yes
end
test "read_png_chunks rejects non-consecutive IDAT chunks"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 3, 116, 69, 88, 116, 107, 0, 118, 203, 4, 243, 144, 0, 0, 0, 0, 73, 68, 65, 84, 53, 175, 6, 30, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    set message to ""
    try
        P.read_png_chunks(png)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "consecutive") to be yes
end
test "read_png_chunks accepts an empty ancillary chunk"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 0, 116, 69, 88, 116, 150, 66, 197, 133, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set chunks to P.read_png_chunks(png)
    expect length(chunks) to be 4
    expect chunks[1].type to be "tEXt"
    expect chunks[1].length to be 0
    expect length(chunks[1].data) to be 0
    expect chunks[1].crc_ok to be yes
    expect chunks[1].next to be 45
end
test "read_png_chunks enforces the palette entry limit"
    import media_png_chunk to P
    set png to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, 0, 40, 203, 52, 187]
    set palette to []
    set palette_index to 0
    while palette_index < 771
        set palette to push(palette, 0)
        set palette_index to palette_index + 1
    end
    set plte_body to [80, 76, 84, 69]
    for each plte_byte in palette
        set plte_body to push(plte_body, plte_byte)
    end
    for each plte_byte in [0, 0, 3, 3]
        set png to push(png, plte_byte)
    end
    for each plte_byte in plte_body
        set png to push(png, plte_byte)
    end
    set plte_crc to P.png_crc32(plte_body)
    set png to push(png, math.floor(plte_crc / 16777216) % 256)
    set png to push(png, math.floor(plte_crc / 65536) % 256)
    set png to push(png, math.floor(plte_crc / 256) % 256)
    set png to push(png, plte_crc % 256)
    for each tail_byte in [0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
        set png to push(png, tail_byte)
    end
    set caught to no
    set message to ""
    try
        P.read_png_chunks(png)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "between 1 and 256") to be yes
end
test "read_png_chunks rejects a PNG without image data"
    import media_png_chunk to P
    set no_idat to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set indexed_no_idat to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 3, 0, 0, 0, 40, 203, 52, 187, 0, 0, 0, 6, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 210, 135, 239, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set empty_idat to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 58, 126, 155, 85, 0, 0, 0, 0, 73, 68, 65, 84, 53, 175, 6, 30, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    set message to ""
    try
        P.read_png_chunks(no_idat)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "no IDAT") to be yes
    set caught to no
    try
        P.read_png_chunks(indexed_no_idat)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "no IDAT") to be yes
    set caught to no
    try
        P.read_png_chunks(empty_idat)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "no image data") to be yes
end
test "read_png_chunks caps palette entries at the indexed bit depth"
    import media_png_chunk to P
    set too_many to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 1, 3, 0, 0, 0, 37, 219, 86, 202, 0, 0, 0, 9, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 0, 0, 255, 45, 74, 205, 138, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set within_limit to [137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82, 0, 0, 0, 1, 0, 0, 0, 1, 1, 3, 0, 0, 0, 37, 219, 86, 202, 0, 0, 0, 6, 80, 76, 84, 69, 255, 0, 0, 0, 255, 0, 210, 135, 239, 113, 0, 0, 0, 10, 73, 68, 65, 84, 120, 156, 99, 96, 0, 0, 0, 2, 0, 1, 72, 175, 164, 113, 0, 0, 0, 0, 73, 69, 78, 68, 174, 66, 96, 130]
    set caught to no
    set message to ""
    try
        P.read_png_chunks(too_many)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "more entries") to be yes
    set chunks to P.read_png_chunks(within_limit)
    expect length(chunks) to be 4
    expect chunks[1].type to be "PLTE"
    expect chunks[2].type to be "IDAT"
end
