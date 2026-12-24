// Regression tests for review findings:
// - builder rejects unsafe numeric keys even when list expansion would produce no pairs
// - decode/parse char precheck rejects overlong input before byte conversion
// - encode rejects when actual encoded output exceeds limit (actual output accounting)

test "review fix: form_urlencoded_build rejects unsafe numeric key with empty list value"
    import web_url_encode as F
    to wue_rf_build_fails(value)
        try
            F.form_urlencoded_build(value)
        catch problem
            give back yes
        end
        give back no
    end
    // Unsafe integer (beyond 2^53-1) as key with empty list value must be rejected.
    expect wue_rf_build_fails([{key: 9007199254740992, value: []}]) to be yes
    expect wue_rf_build_fails([[9007199254740992, []]]) to be yes
    expect wue_rf_build_fails([{key: -9007199254740992, value: []}]) to be yes
    // Safe numeric keys still work (including with empty list).
    expect F.form_urlencoded_build([{key: 42, value: []}]) to be ""
    expect F.form_urlencoded_build([[42, []]]) to be ""
    expect F.form_urlencoded_build([{key: 0, value: "ok"}]) to be "0=ok"
    expect F.form_urlencoded_build([{key: -1, value: "ok"}]) to be "-1=ok"
end

test "review fix: form_urlencoded_build rejects unsafe numeric key even with non-empty value"
    import web_url_encode as F
    to wue_rf_build_fails2(value)
        try
            F.form_urlencoded_build(value)
        catch problem
            give back yes
        end
        give back no
    end
    expect wue_rf_build_fails2([{key: 9007199254740992, value: ["x"]}]) to be yes
    expect wue_rf_build_fails2([[9007199254740992, "x"]]) to be yes
    expect F.form_urlencoded_build([{key: 9007199254740991, value: "ok"}]) to be "9007199254740991=ok"
    expect F.form_urlencoded_build([{key: -9007199254740991, value: "ok"}]) to be "-9007199254740991=ok"
end

test "review fix: percent_decode rejects overlong char input before byte conversion"
    import web_url_encode as F
    // overlong ASCII string (length > 1048576 chars) should be rejected by char precheck
    set s to "aaaaaaaaaa"
    set i to 0
    while i < 17
        set s to s + s
        set i to i + 1
    end
    set s to text.slice(s, 0, 1048600)
    expect length(s) to be 1048600
    to wue_rf_decode_fails(value)
        try
            F.url_decode_component(value)
        catch problem
            give back yes
        end
        give back no
    end
    expect wue_rf_decode_fails(s) to be yes
    to wue_rf_form_decode_fails(value)
        try
            F.form_decode_component(value)
        catch problem
            give back yes
        end
        give back no
    end
    expect wue_rf_form_decode_fails(s) to be yes
end

test "review fix: form_urlencoded_parse rejects overlong query before byte conversion"
    import web_url_encode as F
    set s to "aaaaaaaaaa"
    set i to 0
    while i < 17
        set s to s + s
        set i to i + 1
    end
    set s to text.slice(s, 0, 1048600)
    expect length(s) to be 1048600
    to wue_rf_parse_fails(value)
        try
            F.form_urlencoded_parse(value)
        catch problem
            give back yes
        end
        give back no
    end
    expect wue_rf_parse_fails(s) to be yes
    to wue_rf_pairs_fails(value)
        try
            F.form_urlencoded_parse_pairs(value)
        catch problem
            give back yes
        end
        give back no
    end
    expect wue_rf_pairs_fails(s) to be yes
end

test "review fix: encode uses actual output length and still rejects true overflow"
    import web_url_encode as F
    // Unreserved chars encode 1:1 (no 3x blowup) - accepted.
    expect F.url_encode_component("hello-world_~.txt") to be "hello-world_~.txt"
    expect F.form_encode_component("hello-world_~.txt") to be "hello-world_~.txt"
    // Space encodes to 3 chars in component form; actual output accounting applies.
    expect F.url_encode_component("a b") to be "a%20b"
    expect F.form_encode_component("a b") to be "a+b"
    // Overlong input is rejected by char/byte precheck.
    to wue_rf_enc_fails(value)
        try
            F.url_encode_component(value)
        catch problem
            give back yes
        end
        give back no
    end
    set s to "aaaaaaaaaa"
    set i to 0
    while i < 17
        set s to s + s
        set i to i + 1
    end
    set s to text.slice(s, 0, 1048577)
    expect length(s) to be 1048577
    expect wue_rf_enc_fails(s) to be yes
end
