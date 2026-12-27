// Tests for the web_url_encode package.

test "web_url_encode: url_encode_component keeps unreserved bytes"
    import web_url_encode as F
    expect F.url_encode_component("AZaz09-._~") to be "AZaz09-._~"
    expect F.url_encode_component("") to be ""
end

test "web_url_encode: url_encode_component percent-encodes reserved bytes"
    import web_url_encode as F
    expect F.url_encode_component("a b/c?d=e&f") to be "a%20b%2Fc%3Fd%3De%26f"
    expect F.url_encode_component("café") to be "caf%C3%A9"
    expect F.url_encode_component("a+b") to be "a%2Bb"
    expect F.url_encode_component("%") to be "%25"
    expect F.url_encode_component("~!*'()") to be "~%21%2A%27%28%29"
end

test "web_url_encode: url_encode_component converts non-text values"
    import web_url_encode as F
    expect F.url_encode_component(42) to be "42"
end

test "web_url_encode: url_decode_component decodes escapes and keeps plus"
    import web_url_encode as F
    expect F.url_decode_component("caf%C3%A9%20a+b") to be "café a+b"
    expect F.url_decode_component("a%2Bb") to be "a+b"
    expect F.url_decode_component("a%2bb") to be "a+b"
    expect F.url_decode_component("100%25") to be "100%"
    expect F.url_decode_component("AZaz09-._~") to be "AZaz09-._~"
    expect F.url_decode_component("") to be ""
end

test "web_url_encode: component encode and decode round trip"
    import web_url_encode as F
    set original to "a b&c=d/é+%"
    expect F.url_decode_component(F.url_encode_component(original)) to be original
end

test "web_url_encode: url_decode_component rejects invalid percent escapes"
    import web_url_encode as F
    set caught to no
    try
        F.url_decode_component("bad%")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        F.url_decode_component("bad%2")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        F.url_decode_component("bad%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        F.url_decode_component("bad%G0")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_encode: form component codec maps space and plus"
    import web_url_encode as F
    expect F.form_encode_component("hello world") to be "hello+world"
    expect F.form_encode_component("a+b") to be "a%2Bb"
    expect F.form_encode_component("café au lait") to be "caf%C3%A9+au+lait"
    expect F.form_decode_component("hello+world") to be "hello world"
    expect F.form_decode_component("a%2Bb") to be "a+b"
    expect F.form_decode_component("caf%C3%A9+au+lait") to be "café au lait"
end

test "web_url_encode: form component codec round trips"
    import web_url_encode as F
    set original to "one two+three%four&five=é"
    expect F.form_decode_component(F.form_encode_component(original)) to be original
end

test "web_url_encode: form_urlencoded_parse decodes names and values"
    import web_url_encode as F
    set form to F.form_urlencoded_parse("q=hello+world&name=caf%C3%A9")
    expect form.q to be "hello world"
    expect form.name to be "café"
end

test "web_url_encode: form_urlencoded_parse accepts a leading question mark"
    import web_url_encode as F
    set form to F.form_urlencoded_parse("?a=1&b=2")
    expect form.a to be "1"
    expect form.b to be "2"
end

test "web_url_encode: form_urlencoded_parse handles bare keys and empty separators"
    import web_url_encode as F
    set form to F.form_urlencoded_parse("&&flag&odd=&&")
    expect form.flag to be ""
    expect form.odd to be ""
    expect length(keys(form)) to be 2
end

test "web_url_encode: form_urlencoded_parse splits only on the first equals"
    import web_url_encode as F
    set form to F.form_urlencoded_parse("token=a=b%3Dc&empty=")
    expect form.token to be "a=b=c"
    expect form.empty to be ""
end

test "web_url_encode: form_urlencoded_parse keeps the last duplicate name"
    import web_url_encode as F
    set form to F.form_urlencoded_parse("a=1&a=2&b=3")
    expect form.a to be "2"
    expect form.b to be "3"
    expect length(keys(form)) to be 2
end

test "web_url_encode: form_urlencoded_parse handles empty and nothing input"
    import web_url_encode as F
    set empty to F.form_urlencoded_parse("")
    expect length(keys(empty)) to be 0
    set missing to F.form_urlencoded_parse(nothing)
    expect length(keys(missing)) to be 0
end

test "web_url_encode: form_urlencoded_parse rejects non-text and invalid escapes"
    import web_url_encode as F
    set caught to no
    try
        set form to F.form_urlencoded_parse(42)
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set form to F.form_urlencoded_parse("bad=%zz")
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        set form to F.form_urlencoded_parse("bad=%2")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_encode: form_urlencoded_parse_pairs preserves order and duplicates"
    import web_url_encode as F
    set pairs to F.form_urlencoded_parse_pairs("tag=red&tag=blue&q=hello+world")
    expect pairs to be [["tag", "red"], ["tag", "blue"], ["q", "hello world"]]
    expect F.form_urlencoded_parse_pairs("") to be []
    expect F.form_urlencoded_parse_pairs(nothing) to be []
    expect F.form_urlencoded_parse_pairs("?x=1&&y") to be [["x", "1"], ["y", ""]]
end

test "web_url_encode: form_urlencoded_build encodes a record"
    import web_url_encode as F
    expect F.form_urlencoded_build({q: "hello world"}) to be "q=hello+world"
    expect F.form_urlencoded_build({text: "AZaz09-._~"}) to be "text=AZaz09-._~"
    expect F.form_urlencoded_build({word: "café"}) to be "word=caf%C3%A9"
    expect F.form_urlencoded_build({n: 42}) to be "n=42"
    expect F.form_urlencoded_build({plus: "a+b"}) to be "plus=a%2Bb"
end

test "web_url_encode: form_urlencoded_build encodes pairs and record items"
    import web_url_encode as F
    set pairs to [["a", "1 2"], {key: "b", value: "x&y"}]
    expect F.form_urlencoded_build(pairs) to be "a=1+2&b=x%26y"
end

test "web_url_encode: form_urlencoded_build expands list values"
    import web_url_encode as F
    expect F.form_urlencoded_build({tag: ["red", "blue"]}) to be "tag=red&tag=blue"
    expect F.form_urlencoded_build({tag: ["a b", "c+d"]}) to be "tag=a+b&tag=c%2Bd"
end

test "web_url_encode: form_urlencoded_build renders nothing as an empty value"
    import web_url_encode as F
    expect F.form_urlencoded_build({flag: nothing}) to be "flag="
    expect F.form_urlencoded_build(nothing) to be ""
    expect F.form_urlencoded_build({}) to be ""
    expect F.form_urlencoded_build([]) to be ""
end

test "web_url_encode: form_urlencoded_build rejects malformed input"
    import web_url_encode as F
    set caught to no
    try
        F.form_urlencoded_build(42)
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        F.form_urlencoded_build([["only-key"]])
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        F.form_urlencoded_build([42])
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_encode: build and parse a form round trip"
    import web_url_encode as F
    set encoded to F.form_urlencoded_build([["q", "hello world"], ["tag", "a&b"], ["word", "café"], ["empty", ""]])
    expect encoded to be "q=hello+world&tag=a%26b&word=caf%C3%A9&empty="
    set decoded to F.form_urlencoded_parse(encoded)
    expect decoded.q to be "hello world"
    expect decoded.tag to be "a&b"
    expect decoded.word to be "café"
    expect decoded.empty to be ""
end

test "web_url_encode: control bytes, lowercase escapes and invalid UTF-8"
    import web_url_encode as F
    expect F.url_encode_component(bytes.text([0, 9, 10, 13])) to be "%00%09%0A%0D"
    expect F.url_decode_component("%00%09%0A%0D") to be bytes.text([0, 9, 10, 13])
    expect F.url_decode_component("%7e%2b%41") to be "~+A"
    set caught to no
    try
        F.url_decode_component("%FF")
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught to no
    try
        F.form_urlencoded_parse("a=%ED%A0%80")
    catch error
        set caught to yes
    end
    expect caught to be yes
end

test "web_url_encode: parse preserves empty keys and encoded duplicates"
    import web_url_encode as F
    expect F.form_urlencoded_parse_pairs("=x") to be [["", "x"]]
    expect F.form_urlencoded_parse_pairs("a=1&%61=2") to be [["a", "1"], ["a", "2"]]
    set form to F.form_urlencoded_parse("a=1&%61=2")
    expect form.a to be "2"
    expect length(keys(form)) to be 1
end

test "web_url_encode: builder rejects extra pair fields and nested values"
    import web_url_encode as F
    set caught to no
    try
        F.form_urlencoded_build([["a", "b", "c"]])
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        F.form_urlencoded_build({a: {b: 1}})
    catch error
        set caught to yes
    end
    expect caught to be yes

    set caught to no
    try
        F.form_urlencoded_build({a: [["b", "c"]]})
    catch error
        set caught to yes
    end
    expect caught to be yes

    expect F.form_urlencoded_build([{key: "a"}]) to be "a="
end
