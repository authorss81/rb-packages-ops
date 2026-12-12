// Hardening coverage for media_gif_lzw: default decode limits must reject
// expansion bombs with catchable package errors before the VM step budget is
// exhausted, oversized inputs must be rejected before conversion/scans, and
// the reset_dictionary reverse fields must have unambiguous semantics.

test "default max_output stops an expansion bomb with a package error"
    import media_gif_lzw to L
    set codes to [256, 0]
    set next_code to 258
    set stop to 258 + 1100
    while next_code < stop
        append("codes", next_code)
        set next_code to next_code + 1
    end
    append("codes", 257)
    set caught to no
    set message to ""
    try
        L.lzw_decode_codes(codes, 8)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_gif_lzw: decoded output exceeds max_output") to be yes
end
test "explicit max_output can still admit the same expansion stream"
    import media_gif_lzw to L
    set codes to [256, 0]
    set next_code to 258
    set stop to 258 + 1100
    while next_code < stop
        append("codes", next_code)
        set next_code to next_code + 1
    end
    append("codes", 257)
    set expanded to L.lzw_decode_codes(codes, 8, {max_output: 700000})
    expect length(expanded) to be 606651
    expect expanded[0] to be 0
    expect expanded[606650] to be 0
end
test "default max_input rejects oversized code lists before conversion"
    import media_gif_lzw to L
    set codes to []
    set index to 0
    while index < 524289
        append("codes", 256)
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        L.lzw_decode_codes(codes, 8)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_gif_lzw: input exceeds max_input") to be yes
    expect text.contains(message, "codes") to be yes
end
test "default max_input rejects oversized packed lists before byte validation"
    import media_gif_lzw to L
    set packed to []
    set index to 0
    while index < 524289
        append("packed", 0)
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        L.lzw_decode(packed, 8)
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_gif_lzw: input exceeds max_input") to be yes
    expect text.contains(message, "bytes") to be yes
end
test "decoded text input is limited by its UTF-8 byte count"
    import media_gif_lzw to L
    set caught to no
    set message to ""
    try
        L.lzw_decode("é", 8, {max_input: 1})
    catch error of Runtime
        set caught to yes
        set message to to_text(error)
    end
    expect caught to be yes
    expect text.contains(message, "media_gif_lzw: input exceeds max_input") to be yes
end
test "reset_dictionary exposes literal and transition reverse tables separately"
    import media_gif_lzw to L
    set state to L.reset_dictionary(2)
    expect length(collections.field(state.reverse, "entries")) to be 0
    expect length(collections.field(state.transitions, "entries")) to be 0
    expect length(collections.field(state.literal_reverse, "entries")) to be 4
    expect length(collections.field(state.reverse_literals, "entries")) to be 4
    expect collections.get(state.literal_reverse, "0").value to be 0
    expect collections.get(state.literal_reverse, "3").value to be 3
    expect collections.get(state.reverse, "0").value to be nothing
    set wider to L.reset_dictionary(3)
    expect length(collections.field(wider.literal_reverse, "entries")) to be 8
    expect collections.get(wider.literal_reverse, "7").value to be 7
end
test "reset_dictionary reverse tables use encoder-compatible pair keys"
    import media_gif_lzw to L
    set state to L.reset_dictionary(2)
    set pairs to collections.put(state.transitions, "4,0", 6)
    expect collections.get(pairs, "4,0").value to be 6
    expect collections.get(state.transitions, "4,0").value to be nothing
end
test "default decode limits still round-trip a compressed stream near the 512x512 scale"
    import media_gif_lzw to L
    set data to []
    set index to 0
    while index < 262144
        append("data", (index * 37 + math.floor(index / 7)) % 256)
        set index to index + 1
    end
    set packed to L.lzw_encode(data, 8)
    expect length(packed) < 524288 to be yes
    expect L.lzw_decode(packed, 8) to be data
end
