// Extra Slice 3 hardening for web_url_encode: real-world edge cases not
// covered by existing suites. Preserves all existing behavior.

test "extra hardening: component decode keeps plus while form decode maps it"
    import web_url_encode as F
    expect F.url_decode_component("a+b+c") to be "a+b+c"
    expect F.form_decode_component("a+b+c") to be "a b c"
    expect F.url_decode_component("%2B%20+") to be "+ +"
    expect F.form_decode_component("%2B%20+") to be "+  "
    expect F.url_encode_component("a+b c") to be "a%2Bb%20c"
    expect F.form_encode_component("a+b c") to be "a%2Bb+c"
end

test "extra hardening: parser handles tricky separators and empty segments"
    import web_url_encode as F
    expect F.form_urlencoded_parse_pairs("?") to be []
    expect F.form_urlencoded_parse_pairs("&&&") to be []
    expect F.form_urlencoded_parse_pairs("a=1&&b=2&") to be [["a", "1"], ["b", "2"]]
    expect F.form_urlencoded_parse_pairs("=&&=") to be [["", ""], ["", ""]]
    expect F.form_urlencoded_parse_pairs("a=%2B&b=+") to be [["a", "+"], ["b", " "]]
    set f to F.form_urlencoded_parse("a=1&b=&c")
    expect f.a to be "1"
    expect f.b to be ""
    expect f.c to be ""
end

test "extra hardening: encoded separators inside keys and values stay data"
    import web_url_encode as F
    set pairs to [
        ["a=b&c", "d=e&f"],
        ["q?x", "v?y"],
        ["semi;", "hash#"],
        ["plus+space", "plus+space"],
        ["percent%", "100%"]
    ]
    set encoded to F.form_urlencoded_build(pairs)
    expect encoded to be "a%3Db%26c=d%3De%26f&q%3Fx=v%3Fy&semi%3B=hash%23&plus%2Bspace=plus%2Bspace&percent%25=100%25"
    expect F.form_urlencoded_parse_pairs(encoded) to be pairs
end

test "extra hardening: malformed escape boundaries and non-scalar build values"
    import web_url_encode as F
    to fails_decode(v)
        try
            F.url_decode_component(v)
        catch e
            give back yes
        end
        give back no
    end
    to fails_build(v)
        try
            F.form_urlencoded_build(v)
        catch e
            give back yes
        end
        give back no
    end
    set bad to ["%", "%A", "%0Z", "%ZZ", "hello%", "100%2", "%E2%28%A1", "%C0%AF"]
    set bad_count to 0
    for each v in bad
        if fails_decode(v) is not yes then
            set bad_count to bad_count + 1
        end
    end
    expect bad_count to be 0
    expect fails_build({a: {nested: 1}}) to be yes
    expect fails_build([["a", ["ok", ["no"]]]]) to be yes
    expect fails_build([["a", ["ok", {x: 1}]]]) to be yes
    expect fails_build([{key: "a"}]) to be no
    expect F.form_urlencoded_build([{key: "a"}]) to be "a="
end

test "extra hardening: unicode roundtrip and NUL byte are stable"
    import web_url_encode as F
    set samples to ["", "A", " ", "+", "%", "café", "中文", "😀", "a é + %20 😀", "line\nbreak\ttab\r"]
    for each s in samples
        expect F.url_decode_component(F.url_encode_component(s)) to be s
        expect F.form_decode_component(F.form_encode_component(s)) to be s
    end
    set nul to bytes.text([0])
    expect F.url_encode_component("a" + nul + "b") to be "a%00b"
    expect F.url_decode_component("a%00b") to be "a" + nul + "b"
    expect F.form_encode_component("a" + nul + "b") to be "a%00b"
    expect F.form_decode_component("a%00b") to be "a" + nul + "b"
end

test "extra hardening: build accepts numbers/booleans/nothing and rejects bad keys"
    import web_url_encode as F
    expect F.form_urlencoded_build([[1, 2], [3.5, nothing], ["ok", yes], ["no", no]]) to be "1=2&3.5=&ok=yes&no=no"
    expect F.form_urlencoded_build({count: 0, flag: no}) to be "count=0&flag=no"
    to fails_build(v)
        try
            F.form_urlencoded_build(v)
        catch e
            give back yes
        end
        give back no
    end
    expect fails_build([[yes, "x"]]) to be yes
    expect fails_build([[no, "x"]]) to be yes
    expect fails_build([[{k: 1}, "x"]]) to be yes
    expect fails_build([[["k"], "x"]]) to be yes
    expect fails_build([["k", {v: 1}]]) to be yes
end
