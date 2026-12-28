// Slice 2 stress tests for web_url_encode. These keep runtimes bounded while
// exercising large components, many form pairs, long escape runs, duplicate
// keys, list expansion, and every printable ASCII byte through both codecs.

test "web_url_encode stress: large mixed component round trips"
    import web_url_encode as F
    to wue_s_repeat(chunk, count)
        set parts to []
        set index to 0
        while index < count
            set parts to push(parts, chunk)
            set index to index + 1
        end
        give back text.join(parts, "")
    end
    set original to wue_s_repeat("A z09-._~&=/+%é€😀\t\n", 400)
    set encoded to F.url_encode_component(original)
    expect F.url_decode_component(encoded) to be original
    expect length(encoded) > length(original) to be yes
    set form_encoded to F.form_encode_component(original)
    expect F.form_decode_component(form_encoded) to be original
end

test "web_url_encode stress: every printable ASCII byte round trips"
    import web_url_encode as F
    set code to 32
    while code <= 126
        set character to bytes.text([code])
        expect F.url_decode_component(F.url_encode_component(character)) to be character
        expect F.form_decode_component(F.form_encode_component(character)) to be character
        set code to code + 1
    end
end

test "web_url_encode stress: UTF-8 boundary sequences round trip"
    import web_url_encode as F
    set sequences to [
        [0],
        [1, 2, 3],
        [9, 10, 13],
        [127],
        [194, 128],
        [223, 191],
        [224, 160, 128],
        [237, 159, 191],
        [239, 191, 191],
        [240, 144, 128, 128],
        [244, 143, 191, 191]
    ]
    for each sequence in sequences
        set text to bytes.text(sequence)
        set encoded to F.url_encode_component(text)
        expect encoded to be uppercase(encoded)
        expect F.url_decode_component(encoded) to be text
        set form_encoded to F.form_encode_component(text)
        expect form_encoded to be uppercase(form_encoded)
        expect F.form_decode_component(form_encoded) to be text
    end
end

test "web_url_encode stress: six hundred unique form pairs parse in order"
    import web_url_encode as F
    set parts to []
    set index to 0
    while index < 600
        set parts to push(parts, "k" + to_text(index) + "=v" + to_text(index) + "+x")
        set index to index + 1
    end
    set query to text.join(parts, "&")
    set pairs to F.form_urlencoded_parse_pairs(query)
    expect length(pairs) to be 600
    expect pairs[0] to be ["k0", "v0 x"]
    expect pairs[599] to be ["k599", "v599 x"]
    set form to F.form_urlencoded_parse(query)
    expect form.k0 to be "v0 x"
    expect form.k599 to be "v599 x"
    expect length(keys(form)) to be 600
end

test "web_url_encode stress: five hundred duplicate keys keep the last value"
    import web_url_encode as F
    set parts to []
    set index to 0
    while index < 500
        set parts to push(parts, "a=" + to_text(index))
        set index to index + 1
    end
    set query to text.join(parts, "&")
    set pairs to F.form_urlencoded_parse_pairs(query)
    expect length(pairs) to be 500
    expect pairs[0] to be ["a", "0"]
    expect pairs[499] to be ["a", "499"]
    set form to F.form_urlencoded_parse(query)
    expect form.a to be "499"
    expect length(keys(form)) to be 1
end

test "web_url_encode stress: builder handles many pairs and expanded lists"
    import web_url_encode as F
    set pairs to []
    set index to 0
    while index < 400
        set pairs to push(pairs, ["k" + to_text(index), "v " + to_text(index)])
        set index to index + 1
    end
    set encoded to F.form_urlencoded_build(pairs)
    set decoded to F.form_urlencoded_parse_pairs(encoded)
    expect length(decoded) to be 400
    expect decoded[0] to be ["k0", "v 0"]
    expect decoded[399] to be ["k399", "v 399"]
    set tags to []
    set index to 0
    while index < 300
        set tags to push(tags, "tag " + to_text(index))
        set index to index + 1
    end
    set expanded to F.form_urlencoded_build({tag: tags})
    expect length(F.form_urlencoded_parse_pairs(expanded)) to be 300
    set expanded_form to F.form_urlencoded_parse(expanded)
    expect expanded_form.tag to be "tag 299"
end

test "web_url_encode stress: long percent escape runs decode linearly"
    import web_url_encode as F
    to wue_s_repeat(chunk, count)
        set parts to []
        set index to 0
        while index < count
            set parts to push(parts, chunk)
            set index to index + 1
        end
        give back text.join(parts, "")
    end
    set query to wue_s_repeat("%41%42%43", 1000)
    expect F.url_decode_component(query) to be wue_s_repeat("ABC", 1000)
    set mixed to wue_s_repeat("%2b%2B%25%7e", 500)
    expect F.url_decode_component(mixed) to be wue_s_repeat("++%~", 500)
end

test "web_url_encode stress: reserved-heavy values survive build and parse"
    import web_url_encode as F
    to wue_s_repeat(chunk, count)
        set parts to []
        set index to 0
        while index < count
            set parts to push(parts, chunk)
            set index to index + 1
        end
        give back text.join(parts, "")
    end
    set value to wue_s_repeat("a&b=c d+e/f?g#h%i", 200)
    set encoded to F.form_urlencoded_build([["v", value]])
    set decoded to F.form_urlencoded_parse(encoded)
    expect decoded.v to be value
    set component to F.url_encode_component(value)
    expect F.url_decode_component(component) to be value
end
