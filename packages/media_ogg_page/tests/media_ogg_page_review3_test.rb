// Round-3 review hardening: arithmetic decimal bounds without to_text
// expansion and removal of mutable module-level CRC/XOR lookup caches.

test "decimal bounds reject oversized magnitude and scale without text expansion"
    import media_ogg_page to P
    set upper_text to "1"
    while length(upper_text) < 39
        set upper_text to upper_text + "0"
    end
    expect P._mop_decimal_is_bounded(decimal.from_text(upper_text)) to be no
    expect P._mop_decimal_is_bounded(decimal.from_text("-" + upper_text)) to be no
    expect P._mop_decimal_is_finite(decimal.from_text(upper_text)) to be no

    set below_text to ""
    set index to 0
    while index < 38
        set below_text to below_text + "9"
        set index to index + 1
    end
    expect P._mop_decimal_is_bounded(decimal.from_text(below_text)) to be yes

    // Preserve legitimate small fractions while rejecting long-scale values.
    expect P._mop_decimal_is_bounded(decimal.from_text("1.25")) to be yes
    expect P._mop_decimal_is_bounded(decimal.from_text("-0.5")) to be yes
    expect P._mop_decimal_is_finite(decimal.from_text("1.25")) to be yes
    expect P._mop_decimal_is_finite(decimal.from_text("-0.5")) to be yes

    // Maximum supported fractional scale still fits the arithmetic and text
    // bounds, while overlong fractional text is rejected before parsing.
    set max_scale_text to "0.123456789012345678"
    set max_scale to decimal.from_text(max_scale_text)
    expect P._mop_decimal_is_bounded(max_scale) to be yes
    expect P._mop_decimal_is_finite(max_scale) to be yes
    set long_scale_text to "0."
    set index to 0
    while index < 200
        set long_scale_text to long_scale_text + "0"
        set index to index + 1
    end
    set long_scale_text to long_scale_text + "1"
    set caught to no
    try
        P.build_page({body: [1], segments: [1], serial: long_scale_text})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set exponent_bomb_text to "1e"
    set index to 0
    while index < 500
        set exponent_bomb_text to exponent_bomb_text + "9"
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        P.build_page({body: [1], segments: [1], serial: exponent_bomb_text})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_ogg_page") to be yes
    expect text.contains(message, "at most 64") to be yes

    set negative_exponent_text to "1e-999999999"
    set caught to no
    try
        P.build_page({body: [1], segments: [1], sequence: negative_exponent_text})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes

    set decimal_option to decimal.from_text(upper_text)
    set caught to no
    set message to ""
    try
        P.build_page({body: [1], segments: [1], granule_position: decimal_option})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_ogg_page") to be yes
end

test "CRC and XOR tables are rebuilt deterministically with no poisonable module cache"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3, 4, 5], segments: [5], serial: 42, sequence: 3})
    set expected to P.compute_crc32(page)
    expect expected to be P.compute_crc32(page, yes)

    set crc_cache_blocked to no
    try
        set crate to P._mop_crc_table_cache
    catch error of Runtime
        set crc_cache_blocked to yes
    end
    expect crc_cache_blocked to be yes

    set xor_cache_blocked to no
    try
        set xtable to P._mop_xor_table_cache
    catch error of Runtime
        set xor_cache_blocked to yes
    end
    expect xor_cache_blocked to be yes

    // Fresh reference tables agree with each other and with direct XOR.
    set crc_ref_a to P._mop_crc_table_ref()
    set crc_ref_b to P._mop_crc_table_ref()
    expect length(crc_ref_a) to be 256
    expect crc_ref_a[0] to be 0
    expect crc_ref_a[1] to be 79764919
    expect crc_ref_a[255] to be 2985771188
    set index to 0
    while index < 256
        expect crc_ref_a[index] to be crc_ref_b[index]
        set index to index + 1
    end

    set xor_removed to no
    try
        set xor_ref_a to P._mop_xor_table_ref()
    catch error of Runtime
        set xor_removed to yes
    end
    expect xor_removed to be yes
    set sample to 0
    while sample < 256
        expect P._mop_xor8(sample, 0) to be sample
        expect P._mop_xor8(sample, 255) to be 255 - sample
        expect P._mop_xor8(sample, 17) to be P._mop_xor8(17, sample)
        set sample to sample + 1
    end

    // Repeated CRC work remains stable after materializing large tables.
    expect P.compute_crc32(page) to be expected
    expect P.validate_crc(page) to be yes
    set rebuilt to P.build_page({body: [1, 2, 3, 4, 5], segments: [5], serial: 42, sequence: 3})
    expect rebuilt to be page
end
