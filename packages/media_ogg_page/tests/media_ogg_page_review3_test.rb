// Round-3 review hardening: arithmetic decimal bounds without to_text
// expansion and removal of mutable module-level CRC/XOR lookup caches.



test "public page API remains available after internal helper privatization"
    import media_ogg_page to P
    set page to P.build_page({body: [1, 2, 3], segments: [3], bos: yes, eos: yes, sequence: 0, serial: 7})
    set header to P.parse_page_header(page)
    expect header.ok to be yes
    expect header.body to be [1, 2, 3]
    expect P.compute_crc32("123456789", no) to be 2309065087
end
