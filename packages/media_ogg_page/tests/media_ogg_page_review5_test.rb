// Round-5 review hardening: adversarial one-byte fragmentation of maximum
// pages (linear stream validation) and immutable capture/build-option
// whitelists that cannot be poisoned through module-scope mutable lists.

test "maximum page fragmented into one-byte chunks validates without rescanning"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 65024
        append("body", index % 251)
        set index to index + 1
    end
    set laces to []
    set index to 0
    while index < 254
        append("laces", 255)
        set index to index + 1
    end
    append("laces", 254)
    set page to P.build_page({body: body, segments: laces, bos: yes, eos: yes, sequence: 0, serial: 99})
    expect length(page) to be 65306
    set chunks to []
    for each byte in page
        set one to [byte]
        append("chunks", one)
    end
    expect P.validate_stream_chunks(chunks) to be yes
end

test "multiple maximum pages survive fragmented chunks under the stream budget"
    import media_ogg_page to P
    set body to []
    set index to 0
    while index < 65024
        append("body", index % 241)
        set index to index + 1
    end
    set laces to []
    set index to 0
    while index < 254
        append("laces", 255)
        set index to index + 1
    end
    append("laces", 254)
    set first to P.build_page({body: body, segments: laces, bos: yes, sequence: 0, serial: 7})
    set second to P.build_page({body: body, segments: laces, eos: yes, sequence: 1, serial: 7})
    set chunks to []
    // Two-byte chunks keep the total chunk count under OGG_MAX_CRC_CHUNKS
    // while still forcing fragmented body assembly on both maximum pages.
    set index to 0
    while index < length(first)
        set piece to [first[index]]
        if index + 1 < length(first) then
            append("piece", first[index + 1])
        end
        append("chunks", piece)
        set index to index + 2
    end
    set index to 0
    while index < length(second)
        set piece to [second[index]]
        if index + 1 < length(second) then
            append("piece", second[index + 1])
        end
        append("chunks", piece)
        set index to index + 2
    end
    expect P.validate_stream_chunks(chunks) to be yes
end

test "capture and build option whitelists are immutable literals"
    import media_ogg_page to P
    set capture_blocked to no
    try
        set capture to P.OGG_CAPTURE
    catch error of Runtime
        set capture_blocked to yes
    end
    expect capture_blocked to be yes

    set keys_blocked to no
    try
        set build_keys to P.OGG_BUILD_PAGE_KEYS
    catch error of Runtime
        set keys_blocked to yes
    end
    expect keys_blocked to be yes

    // Capture validation still rejects a near-miss and accepts a real page.
    set fake to [79, 103, 103, 84]
    while length(fake) < 27
        append("fake", 0)
    end
    expect P.is_ogg_page(fake) to be no
    set page to P.build_page({body: [1], segments: [1], serial: 1, sequence: 0})
    expect P.is_ogg_page(page) to be yes

    // Every documented alias still passes the immutable whitelist.
    set alias_page to P.build_page({
        stream_structure_version: 0,
        header_flags: 2,
        data: [9],
        lacing: [1],
        granule: 0,
        serial_number: 1,
        page_sequence: 0
    })
    expect P.is_ogg_page(alias_page) to be yes

    set caught to no
    try
        P.build_page({bogus_option: 1})
    catch error of Runtime
        set caught to yes
    end
    expect caught to be yes
end
