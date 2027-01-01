// Review round 9: encode/build amplification caps, safe numeric range,
// fail-closed refusal, caller-scope shadowing, and strict error provenance.

test "review round9: encode input and output caps reject before amplification"
    import web_url_encode as F
    to wue_r9_encode_fails(value)
        set wue_r9_encode_result to "sentinel"
        try
            set wue_r9_encode_result to F.form_encode_component(value)
        catch error of Runtime
            if wue_r9_encode_result is "sentinel" and text.contains(to_text(error.message), "web_url_encode: ") then
                give back yes
            end
        end
        give back no
    end
    set chunk to "a"
    while length(chunk) < 1048576
        set chunk to chunk + chunk
    end
    set at_cap to text.slice(chunk, 0, 1048576)
    set over_cap to at_cap + "a"
    expect length(over_cap) to be 1048577
    expect wue_r9_encode_fails(over_cap) to be yes
    set pct to "%"
    while length(pct) < 400000
        set pct to pct + pct
    end
    set pct400 to text.slice(pct, 0, 400000)
    expect length(pct400) to be 400000
    expect wue_r9_encode_fails(pct400) to be yes
    set decode_result to "sentinel"
    try
        set decode_result to F.url_encode_component(pct400)
    catch error of Runtime
        expect decode_result to be "sentinel"
        expect text.contains(to_text(error.message), "web_url_encode: ") to be yes
    end
    expect decode_result to be "sentinel"
    expect F.url_encode_component("abc") to be "abc"
end

test "review round9: build output cap rejects aggregate amplification"
    import web_url_encode as F
    set chunk to "a"
    while length(chunk) < 524289
        set chunk to chunk + chunk
    end
    set half to text.slice(chunk, 0, 524289)
    expect length(half) to be 524289
    set caught to no
    set returned to "sentinel"
    try
        set returned to F.form_urlencoded_build([["a", half], ["b", half]])
    catch error of Runtime
        if returned is "sentinel" and text.contains(to_text(error.message), "web_url_encode: ") then
            set caught to yes
        end
    end
    expect caught to be yes
    expect returned to be "sentinel"
    set caught_list to no
    set returned_list to "sentinel"
    try
        set returned_list to F.form_urlencoded_build([[{key: "a", value: half}]])
    catch error of Runtime
        if returned_list is "sentinel" and text.contains(to_text(error.message), "web_url_encode: ") then
            set caught_list to yes
        end
    end
    expect caught_list to be yes
end

test "review round9: unsafe numeric magnitudes are rejected everywhere"
    import web_url_encode as F
    to wue_r9_numeric_fails(action)
        set wue_r9_numeric_result to "sentinel"
        try
            if action is "component" then
                set wue_r9_numeric_result to F.url_encode_component(9007199254740992)
            else if action is "form_component" then
                set wue_r9_numeric_result to F.form_encode_component(-9007199254740992)
            else if action is "key" then
                set wue_r9_numeric_result to F.form_urlencoded_build([[9007199254740992, "v"]])
            else
                set wue_r9_numeric_result to F.form_urlencoded_build([["k", 9007199254740992]])
            end
        catch error of Runtime
            if wue_r9_numeric_result is "sentinel" and text.contains(to_text(error.message), "web_url_encode: ") then
                give back yes
            end
        end
        give back no
    end
    expect wue_r9_numeric_fails("component") to be yes
    expect wue_r9_numeric_fails("form_component") to be yes
    expect wue_r9_numeric_fails("key") to be yes
    expect wue_r9_numeric_fails("value") to be yes
    expect F.form_urlencoded_build({k: 9007199254740991}) to be "k=9007199254740991"
    expect F.form_urlencoded_build({k: -9007199254740991}) to be "k=-9007199254740991"
    expect F.form_urlencoded_build({k: 42}) to be "k=42"
    expect F.form_urlencoded_build({k: 1.5}) to be "k=1.5"
end

test "review round9: refusal aborts unconditionally and cannot fall through"
    import web_url_encode as F
    to wue_r9_refuse_aborts()
        set wue_r9_refuse_result to "sentinel"
        try
            set wue_r9_refuse_result to F.refuse("synthetic refusal")
        catch error of Runtime
            if wue_r9_refuse_result is "sentinel" and text.contains(to_text(error.message), "web_url_encode: synthetic refusal") then
                give back yes
            end
        end
        give back no
    end
    expect wue_r9_refuse_aborts() to be yes
    to wue_r9_bad_encode_aborts()
        set wue_r9_bad_result to "sentinel"
        try
            set wue_r9_bad_result to F.url_encode_component({})
        catch error of Runtime
            if wue_r9_bad_result is "sentinel" and text.contains(to_text(error.message), "web_url_encode: ") then
                give back yes
            end
        end
        give back no
    end
    expect wue_r9_bad_encode_aborts() to be yes
end

test "review round9: caller shadows of modules and builtins cannot hijack helpers"
    import web_url_encode as F
    to wue_r9_shadow_probe()
        import web_url_encode as S
        set text to {join: 0, slice: 0, split: 0, index_of: 0, contains: 0}
        set bytes to {from_text: 0, text: 0}
        set hex to {encode: 0}
        set collections to {namedtuple: 0, get: 0, put: 0, field: 0, defaultdict: 0}
        set keys to 0
        set push to 0
        set length to 0
        set uppercase to 0
        set to_text to 0
        set is_text to 0
        set is_number to 0
        set is_list to 0
        set is_record to 0
        set starts_with to 0
        set probe_encoded to S.form_urlencoded_build([["a", "x y"], ["b", 1]])
        set probe_pairs to S.form_urlencoded_parse_pairs("a=x+y&b=%31")
        set probe_decoded to S.url_decode_component("x%20y")
        set probe_form to S.form_urlencoded_parse("k=1&k=2")
        set probe_error to no
        set probe_message to ""
        set probe_result to "sentinel"
        try
            set probe_result to S.form_urlencoded_build(42)
        catch error of Runtime
            if probe_result is "sentinel" then
                set probe_error to yes
                set probe_message to error.message
            end
        end
        give back {encoded: probe_encoded, pair_key: probe_pairs[0][0], pair_value: probe_pairs[1][1], decoded: probe_decoded, field: probe_form.k, build_error: probe_error, message: probe_message}
    end
    set probe to wue_r9_shadow_probe()
    expect probe.encoded to be "a=x+y&b=1"
    expect probe.pair_key to be "a"
    expect probe.pair_value to be "1"
    expect probe.decoded to be "x y"
    expect probe.field to be "2"
    expect probe.build_error to be yes
    expect text.contains(to_text(probe.message), "web_url_encode: ") to be yes
    expect F.url_encode_component("a b") to be "a%20b"
end

test "review round9: malformed decode errors preserve provenance and sentinel"
    import web_url_encode as F
    to wue_r9_decode_fails(value)
        set wue_r9_decode_result to "sentinel"
        try
            set wue_r9_decode_result to F.url_decode_component(value)
        catch error of Runtime
            if wue_r9_decode_result is "sentinel" and text.contains(to_text(error.message), "web_url_encode: ") then
                give back yes
            end
        end
        give back no
    end
    set bad to ["%", "%2", "%GG", "%FF", "%C0%80", "%ED%A0%80", "%F0%9F%98"]
    set failures to 0
    for each value in bad
        if wue_r9_decode_fails(value) is not yes then
            set failures to failures + 1
        end
    end
    expect failures to be 0
    expect F.url_decode_component("%41") to be "A"
end
