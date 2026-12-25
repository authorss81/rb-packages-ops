// Review round 10: exact encode output accounting, decode character pre-cap
// guarding, and key-domain rejection before empty-list expansion.

test "round10: encode counts actual encoded output rather than worst case"
    import web_url_encode as F
    to wue_r10_repeat(unit, count)
        set wue_r10_out to unit
        while length(wue_r10_out) < count
            set wue_r10_out to wue_r10_out + wue_r10_out
        end
        give back text.slice(wue_r10_out, 0, count)
    end
    set plain_cap to wue_r10_repeat("a", 1048576)
    expect length(plain_cap) to be 1048576
    expect F.url_encode_component(plain_cap) to be plain_cap
    set mid_plain to wue_r10_repeat("a", 400000)
    expect F.url_encode_component(mid_plain) to be mid_plain
    set exact_prefix to wue_r10_repeat("a", 1048573)
    set exact_input to exact_prefix + "%"
    expect length(exact_input) to be 1048574
    set exact_output to F.url_encode_component(exact_input)
    expect length(exact_output) to be 1048576
    set over_output to exact_prefix + "a%"
    expect length(over_output) to be 1048575
    set over_caught to no
    try
        set wue_r10_over to F.url_encode_component(over_output)
    catch error of Runtime
        if text.contains(to_text(error.message), "web_url_encode: ") and text.contains(to_text(error.message), "maximum length") then
            set over_caught to yes
        end
    end
    expect over_caught to be yes
    set multibyte to wue_r10_repeat("€", 100000)
    expect length(multibyte) to be 100000
    set encoded_euro to F.url_encode_component(multibyte)
    expect length(encoded_euro) to be 900000
    expect text.contains(encoded_euro, "%E2%82%AC") to be yes
end

test "round10: decode rejects oversized multibyte input before conversion"
    import web_url_encode as F
    to wue_r10_repeat2(unit, count)
        set wue_r10_out2 to unit
        while length(wue_r10_out2) < count
            set wue_r10_out2 to wue_r10_out2 + wue_r10_out2
        end
        give back text.slice(wue_r10_out2, 0, count)
    end
    set ascii_over to wue_r10_repeat2("a", 1048577)
    expect length(ascii_over) to be 1048577
    set ascii_failed to no
    try
        set wue_r10_decode_ascii to F.url_decode_component(ascii_over)
    catch error of Runtime
        if text.contains(to_text(error.message), "web_url_encode: ") and text.contains(to_text(error.message), "maximum length") then
            set ascii_failed to yes
        end
    end
    expect ascii_failed to be yes
    expect F.url_decode_component("ééé") to be "ééé"
    set char_over to wue_r10_repeat2("é", 1048577)
    expect length(char_over) to be 1048577
    set multibyte_failed to no
    try
        set wue_r10_decode_char to F.url_decode_component(char_over)
    catch error of Runtime
        if text.contains(to_text(error.message), "web_url_encode: ") and text.contains(to_text(error.message), "maximum length") then
            set multibyte_failed to yes
        end
    end
    expect multibyte_failed to be yes
    set byte_over to wue_r10_repeat2("é", 600000)
    set byte_failed to no
    try
        set wue_r10_decode_bytes to F.url_decode_component(byte_over)
    catch error of Runtime
        if text.contains(to_text(error.message), "web_url_encode: ") and text.contains(to_text(error.message), "maximum length") then
            set byte_failed to yes
        end
    end
    expect byte_failed to be yes
    set just_under to wue_r10_repeat2("é", 300000)
    expect length(just_under) to be 300000
    expect F.url_decode_component(just_under) to be just_under
end

test "round10: builder validates unsafe numeric keys before empty-list expansion"
    import web_url_encode as F
    to wue_r10_build_fails(value)
        try
            set wue_r10_build_result to F.form_urlencoded_build(value)
        catch error of Runtime
            if text.contains(to_text(error.message), "web_url_encode: ") then
                give back yes
            end
        end
        give back no
    end
    expect wue_r10_build_fails([{key: 9007199254740992, value: []}]) to be yes
    expect wue_r10_build_fails([{key: -9007199254740992, value: []}]) to be yes
    expect wue_r10_build_fails([[9007199254740992, []]]) to be yes
    expect wue_r10_build_fails([[1.0e21, []]]) to be yes
    expect wue_r10_build_fails([[9007199254740992, "v"]]) to be yes
    expect F.form_urlencoded_build([["a", []]]) to be ""
    expect F.form_urlencoded_build([{key: "a", value: []}]) to be ""
    expect F.form_urlencoded_build([["a", "b"]]) to be "a=b"
    expect F.form_urlencoded_build({k: 9007199254740991}) to be "k=9007199254740991"
end
