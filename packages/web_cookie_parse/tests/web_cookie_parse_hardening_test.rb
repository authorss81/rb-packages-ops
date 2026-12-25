// Slice 2 hardening tests for the web_cookie_parse package.
//
// These tests extend the original suite without changing it. They cover stray
// quotes, empty and reserved pairs, header label variants, attribute
// validation and canonicalisation, injection attempts, round-trip stability,
// malformed-input tolerance, and large inputs.

test "web_cookie_parse hardening: stray quotes inside request values are rejected"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a=foo\"bar; b=2\"; c=3")
    expect keys(cookies) to be ["c"]
    expect cookies.a is nothing to be yes
    expect cookies.b is nothing to be yes
    expect cookies.c to be "3"
    set single to W.parse_cookie_header("a=three\"four; b=5")
    expect keys(single) to be ["b"]
    expect single.a is nothing to be yes
    expect single.b to be "5"
end

test "web_cookie_parse hardening: quoted request values cannot hide separators"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a=\"one;two\"; b=three\"four; c=\"x\"")
    expect keys(cookies) to be ["c"]
    expect cookies.a is nothing to be yes
    expect cookies.b is nothing to be yes
    expect cookies.c to be "x"
    set spaced to W.parse_cookie_header("a = \"one;two\" ; b=2")
    expect keys(spaced) to be ["b"]
    expect spaced.a is nothing to be yes
    expect spaced.b to be "2"
end

test "web_cookie_parse hardening: empty values and whitespace around equals are preserved"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a = 1 ; b = \"two\" ; c = ; d=")
    expect keys(cookies) to be ["a", "b", "c", "d"]
    expect cookies.a to be "1"
    expect cookies.b to be "two"
    expect cookies.c to be ""
    expect cookies.d to be ""
end

test "web_cookie_parse hardening: cookie names are case-sensitive and duplicates keep the last value"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("A=1; a=2; A=3")
    expect keys(cookies) to be ["A", "a"]
    expect W.get_cookie_value(cookies, "A") to be "3"
    expect W.get_cookie_value(cookies, "a") to be "2"
end

test "web_cookie_parse hardening: reserved dollar entries are skipped but dollar values survive"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("$Version=1; a=$b; $Path=/x; b=2")
    expect keys(cookies) to be ["a", "b"]
    expect cookies.a to be "$b"
    expect cookies.b to be "2"
end

test "web_cookie_parse hardening: RFC 6265 token punctuation belongs to cookie names"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a:b=1; c.d=2; e_f=3; g-h=4")
    expect keys(cookies) to be ["c.d", "e_f", "g-h"]
    expect W.get_cookie_value(cookies, "a:b") is nothing to be yes
    expect W.get_cookie_value(cookies, "c.d") to be "2"
    expect W.get_cookie_value(cookies, "e_f") to be "3"
    expect W.get_cookie_value(cookies, "g-h") to be "4"
end

test "web_cookie_parse hardening: header labels are case-insensitive and Set-Cookie is rejected"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header(["COOKIE: a=1", "cookie: b=2", "Set-Cookie: c=3; Path=/; Secure"])
    expect keys(cookies) to be ["a", "b"]
    expect cookies.a to be "1"
    expect cookies.b to be "2"
    expect cookies.c is nothing to be yes
    set labeled to W.parse_cookie_header("  SeT-CoOkIe:  sid = xyz ; HttpOnly")
    expect length(keys(labeled)) to be 0
    set bare to W.parse_cookie_header("  COOKIE:  sid = xyz ; theme = dark")
    expect keys(bare) to be ["sid", "theme"]
    expect bare.sid to be "xyz"
end

test "web_cookie_parse hardening: non-text items in a header list are ignored"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header(["a=1", nothing, 42, yes, ""])
    expect keys(cookies) to be ["a"]
    expect cookies.a to be "1"
    set wrong to W.parse_cookie_header(42)
    expect length(keys(wrong)) to be 0
    set wrong_list to W.parse_cookie_header([42, nothing])
    expect length(keys(wrong_list)) to be 0
end

test "web_cookie_parse hardening: malformed request headers never raise and stay parseable"
    import web_cookie_parse as W
    set samples to ["", ";", "=", "=;=", "Set-Cookie:", "Cookie:", "\r\n", "\u0000", "a=\"", "a=\\", "a=;Path", "a=1;;;", "  =  ", "a=\"x; b=2", ";;;;", "a===", "a=;;b", "$Version=1; $Path=/; a=1"]
    for each sample in samples
        set cookies to W.parse_cookie_header(sample)
        expect is_record(cookies) to be yes
    end
end

test "web_cookie_parse hardening: invalid Max-Age attributes are dropped on parse"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("a=b; Max-Age=abc; Path=/")
    expect cookie.max_age is nothing to be yes
    expect cookie.path to be "/"
    expect length(keys(cookie.attributes)) to be 1
    set spaced to W.parse_set_cookie("a=b; Max-Age= -1")
    expect spaced.max_age to be "-1"
    set zero to W.parse_set_cookie("a=b; Max-Age=0")
    expect zero.max_age to be "0"
    set missing to W.parse_set_cookie("a=b; Max-Age=")
    expect missing.max_age is nothing to be yes
end

test "web_cookie_parse hardening: SameSite values are validated and canonicalised"
    import web_cookie_parse as W
    set lax to W.parse_set_cookie("a=b; SameSite=lAx")
    expect lax.same_site to be "Lax"
    expect lax.attributes.same_site to be "Lax"
    set none to W.parse_set_cookie("a=b; samesite=none")
    expect none.same_site is nothing to be yes
    expect none.secure to be no
    set strict to W.parse_set_cookie("a=b; SAMESITE=STRICT")
    expect strict.same_site to be "Strict"
    set bad to W.parse_set_cookie("a=b; SameSite=sideways; Path=/")
    expect bad.same_site is nothing to be yes
    expect length(keys(bad.attributes)) to be 1
    set flag_only to W.parse_set_cookie("a=b; SameSite")
    expect flag_only.same_site is nothing to be yes
end

test "web_cookie_parse hardening: Priority values are validated and canonicalised"
    import web_cookie_parse as W
    expect W.parse_set_cookie("a=b; Priority=high").priority to be "High"
    expect W.parse_set_cookie("a=b; priority=MEDIUM").priority to be "Medium"
    expect W.parse_set_cookie("a=b; PRIORITY=Low").priority to be "Low"
    set bad to W.parse_set_cookie("a=b; Priority=urgent; Secure")
    expect bad.priority is nothing to be yes
    expect bad.secure to be yes
    expect length(keys(bad.attributes)) to be 1
end

test "web_cookie_parse hardening: empty known attributes are omitted while unknown empties survive"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("a=b; Path=; Domain=; Expires=; Max-Age=; SameSite=; Priority=; X-Empty=")
    expect cookie.path is nothing to be yes
    expect cookie.domain is nothing to be yes
    expect cookie.expires is nothing to be yes
    expect cookie.max_age is nothing to be yes
    expect cookie.same_site is nothing to be yes
    expect cookie.priority is nothing to be yes
    expect length(keys(cookie.attributes)) to be 1
    expect cookie.attributes.x_empty to be ""
end

test "web_cookie_parse hardening: quoted attribute values with separators and escapes are rejected"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("a=b; Path=\"x;y\"; X=\"q\\\"r\"")
    expect cookie.path is nothing to be yes
    expect cookie.attributes.x is nothing to be yes
    set safe to W.parse_set_cookie("a=b; Path=\" /ok \"; X=\"plain\"")
    expect safe.path to be "/ok"
    expect safe.attributes.x to be "plain"
    set values to W.cookie_attributes("Set-Cookie: a=b; Domain=\"e;x\"; SameSite=None")
    expect values.domain is nothing to be yes
    expect values.same_site is nothing to be yes
    expect "secure" is in keys(values) to be no
end

test "web_cookie_parse hardening: stray quotes in attributes cannot hide later attributes"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("a=b; X=foo\"bar; Path=/p; Y=2\"")
    expect cookie.path to be "/p"
    expect cookie.attributes.x is nothing to be yes
    expect cookie.attributes.y is nothing to be yes
    set attrs to W.cookie_attributes("Set-Cookie: sid=1; X=foo\"bar; Path=/p; Y=2\"")
    expect attrs.path to be "/p"
    expect attrs.x is nothing to be yes
    expect attrs.y is nothing to be yes
end

test "web_cookie_parse hardening: unknown attribute keys are normalised and first value wins"
    import web_cookie_parse as W
    set cookie to W.parse_set_cookie("a=b; X-Custom=1; x custom = 2; X_CUSTOM=3; Secure; secure=no")
    expect cookie.attributes.x_custom to be "1"
    expect cookie.attributes.x__custom to be "3"
    expect cookie.secure to be yes
    expect keys(cookie.attributes) to be ["x_custom", "x__custom", "secure"]
end

test "web_cookie_parse hardening: malformed Set-Cookie text returns empty records safely"
    import web_cookie_parse as W
    set samples to ["", "   ", ";", "=", "=value; Path=/", "justname", "Secure; HttpOnly; Path=/", "; Path=/; Secure", "Set-Cookie:", "Cookie: a=1"]
    for each sample in samples
        set cookie to W.parse_set_cookie(sample)
        expect cookie.name to be ""
        expect cookie.value to be ""
        expect length(keys(cookie.attributes)) to be 0
    end
end

test "web_cookie_parse hardening: Set-Cookie lists drop invalid entries and keep valid records"
    import web_cookie_parse as W
    set cookies to W.parse_set_cookie(["a=1; Path=/", 42, nothing, {name: "b", value: "2", path: "/two"}, "bad", "c=3; Secure"])
    expect length(cookies) to be 3
    expect cookies[0].name to be "a"
    expect cookies[0].path to be "/"
    expect cookies[1].name to be "b"
    expect cookies[1].path to be "/two"
    expect cookies[2].name to be "c"
    expect cookies[2].secure to be yes
    expect W.parse_set_cookie(42).name to be ""
end

test "web_cookie_parse hardening: serializer trims and rejects whitespace-only names"
    import web_cookie_parse as W
    expect W.serialize_cookie("  sid  ", "v", {}) to be "sid=v"
    expect W.serialize_cookie("\tsid\t", "v", {}) to be "sid=v"
    expect W.serialize_cookie("\tsid\n", "v", {}) to be ""
    expect W.serialize_cookie("\rsid", "v", {}) to be ""
    expect W.serialize_cookie("   ", "v", {}) to be ""
    expect W.serialize_cookie({name: "  ", value: "v"}) to be ""
end

test "web_cookie_parse hardening: serializer trims textual attributes and omits blank ones"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {path: " /p ", domain: "  ", expires: " E "}) to be "a=b; Path=/p; Expires=E"
    expect W.serialize_cookie("a", "b", {path: "   ", domain: "\t", expires: "  "}) to be "a=b"
    expect W.serialize_cookie("a", "b", {expires: "\n"}) to be ""
    expect W.serialize_cookie("a", "b", {max_age: " 60 "}) to be "a=b; Max-Age=60"
end

test "web_cookie_parse hardening: textual extra attributes are validated and canonicalised"
    import web_cookie_parse as W
    set header to W.serialize_cookie("a", "b", {attributes: ["max-age=abc", "max-age=60", "samesite=lax", "SameSite=bogus", "priority=high", "priority=urgent", "secure=yes", "secure=no", "X = 1", "=x"]})
    expect header to be "a=b; Max-Age=60; SameSite=Lax; Priority=High; Secure; X=1"
    expect W.serialize_cookie("a", "b", {attributes: "max-age=60"}) to be "a=b; Max-Age=60"
    expect W.serialize_cookie("a", "b", {attributes: "same_site=none"}) to be "a=b; SameSite=None; Secure"
end

test "web_cookie_parse hardening: textual extras cannot duplicate explicit options"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {path: "/base", attributes: ["Path=/override", "SameSite=None"]}) to be "a=b; Path=/base; SameSite=None; Secure"
    expect W.serialize_cookie("a", "b", {secure: yes, attributes: ["secure=no", "secure=yes"]}) to be "a=b; Secure"
    expect W.serialize_cookie("a", "b", {max_age: 60, attributes: ["max-age=30"]}) to be "a=b; Max-Age=60"
end

test "web_cookie_parse hardening: list and record extras validate known attributes too"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {attributes: [["max-age", "abc"], ["max-age", "30"], ["priority", "low"], ["same_site", "bogus"], ["secure", "no"]]}) to be ""
    expect W.serialize_cookie("a", "b", {attributes: {max_age: "abc", priority: "low", same_site: "lax", secure: yes}}) to be ""
end

test "web_cookie_parse hardening: serializer handles record call forms and extra option aliases"
    import web_cookie_parse as W
    expect W.serialize_cookie({key: "sid", value: "v", path: "/"}) to be "sid=v; Path=/"
    expect W.serialize_cookie("sid", {value: "v", path: "/"}) to be "sid=v; Path=/"
    expect W.serialize_cookie("a", "b", {same_site: yes}) to be "a=b; SameSite=Strict"
    expect W.serialize_cookie("a", "b", {secure: "OFF", http_only: "ON"}) to be "a=b; HttpOnly"
    expect W.serialize_cookie("a", "b", {priority: 5}) to be ""
end

test "web_cookie_parse hardening: unicode and odd names become RFC 6265 tokens"
    import web_cookie_parse as W
    expect W.serialize_cookie("café", "v", {}) to be "caf%C3%A9=v"
    expect W.serialize_cookie("bad name", "v", {}) to be "bad%20name=v"
    expect W.serialize_cookie("a\tb", "v", {}) to be "a%09b=v"
    expect W.serialize_cookie("a", "b", {path: "/café"}) to be "a=b; Path=/caf%C3%A9"
end

test "web_cookie_parse hardening: text extras cannot inject header structure"
    import web_cookie_parse as W
    set header to W.serialize_cookie("a", "b", {attributes: ["X=1\r\nSet-Cookie: evil=1; Path=/", "Y=2\nSecure"]})
    expect contains(header, "\r") to be no
    expect contains(header, "\n") to be no
    expect contains(header, "; Path") to be no
    expect contains(header, "; Secure") to be no
    expect contains(header, "\r\nSet-Cookie:") to be no
    expect contains(header, "Set-Cookie:") to be yes
    set name_header to W.serialize_cookie("n\r\nX", "v", {})
    expect contains(name_header, "\r") to be no
    expect contains(name_header, "\n") to be no
end

test "web_cookie_parse hardening: safe serialized values round-trip and serialization is stable"
    import web_cookie_parse as W
    set values to ["", "abc", "a=b", "123", "a_b-c.d~", "x%20y", "a b", "tab\there"]
    for each value in values
        set header to W.serialize_cookie("k", value, {path: "/"})
        set parsed to W.parse_set_cookie(header)
        expect parsed.name to be "k"
        expect parsed.path to be "/"
        if value is "a b" then
            expect parsed.value to be "a b"
            expect W.serialize_cookie(parsed) to be header
        else if value is "tab\there" then
            expect parsed.value to be "tab%09here"
            expect W.serialize_cookie(parsed) to be "k=tab%2509here; Path=/"
        else if value is "x%20y" then
            expect parsed.value to be "x%2520y"
            expect W.serialize_cookie(parsed) to be "k=x%252520y; Path=/"
        else
            expect parsed.value to be value
            expect W.serialize_cookie(parsed) to be header
        end
    end
end

test "web_cookie_parse hardening: get_cookie_value handles junk and nested shapes"
    import web_cookie_parse as W
    expect W.get_cookie_value(42, "a") is nothing to be yes
    expect W.get_cookie_value(nothing, "a") is nothing to be yes
    expect W.get_cookie_value([nothing, 42], "a") is nothing to be yes
    expect W.get_cookie_value({}, "a") is nothing to be yes
    expect W.get_cookie_value({cookies: {a: "1"}}, "a") to be "1"
    expect W.get_cookie_value({cookies: 42}, "a") is nothing to be yes
    expect W.get_cookie_value({pairs: [["a", "1"], {name: "a", value: "2"}]}, "a") to be "2"
    expect W.get_cookie_value({a: nothing}, "a") is nothing to be yes
    // Nested pairs charge every item against the shared raw-byte budget.
    set huge to text.pad("", 65536, "x")
    set pair_items to []
    set pair_index to 0
    while pair_index < 20
        append("pair_items", ["a", huge])
        set pair_index to pair_index + 1
    end
    expect W.get_cookie_value({pairs: pair_items}, "a") is nothing to be yes
    // Structured record pair items and nested containers are charged too.
    set record_pair_items to []
    set record_pair_index to 0
    while record_pair_index < 20
        append("record_pair_items", {name: "a", value: huge})
        set record_pair_index to record_pair_index + 1
    end
    expect W.get_cookie_value({pairs: record_pair_items}, "a") is nothing to be yes
    set nested_container_items to []
    set nested_container_index to 0
    while nested_container_index < 20
        append("nested_container_items", ["a", [huge, huge]])
        set nested_container_index to nested_container_index + 1
    end
    expect W.get_cookie_value({pairs: nested_container_items}, "a") is nothing to be yes
    expect W.get_cookie_value({cookies: {b: "1"}, pairs: [["a", "2"]]}, "a") to be "2"
end

test "web_cookie_parse hardening: cookie_attributes handles junk and mixed lists"
    import web_cookie_parse as W
    expect length(keys(W.cookie_attributes(42))) to be 0
    expect length(keys(W.cookie_attributes(yes))) to be 0
    expect length(keys(W.cookie_attributes([]))) to be 0
    set attrs to W.cookie_attributes(["Set-Cookie: sid=1; Path=/one", {name: "Path", value: "/two"}, ["Secure", yes], "Cookie: a=1", "HttpOnly"])
    expect attrs.path to be "/one"
    expect attrs.secure to be yes
    expect attrs.http_only to be yes
    expect length(keys(attrs)) to be 3
    set nested to W.cookie_attributes({name: "a", value: "b", attributes: {path: "/x", secure: yes}})
    expect nested.path to be "/x"
    expect nested.secure to be yes
end

test "web_cookie_parse hardening: parses hundreds of cookies without losing order or values"
    import web_cookie_parse as W
    set parts to []
    set index to 0
    while index < 500
        set parts to push(parts, "c" + to_text(index) + "=v" + to_text(index))
        set index to index + 1
    end
    set header to text.join(parts, "; ")
    set cookies to W.parse_cookie_header(header)
    expect length(keys(cookies)) to be 500
    expect keys(cookies)[0] to be "c0"
    expect keys(cookies)[499] to be "c499"
    expect W.get_cookie_value(cookies, "c0") to be "v0"
    expect W.get_cookie_value(cookies, "c250") to be "v250"
    expect W.get_cookie_value(cookies, "c499") to be "v499"
end

test "web_cookie_parse hardening: a thousand duplicate cookies collapse to the last value"
    import web_cookie_parse as W
    set parts to []
    set index to 0
    while index < 1000
        set parts to push(parts, "dup=" + to_text(index))
        set index to index + 1
    end
    set cookies to W.parse_cookie_header(text.join(parts, "; "))
    expect length(keys(cookies)) to be 1
    expect cookies.dup to be "999"
end

test "web_cookie_parse hardening: very long values survive serialize and parse"
    import web_cookie_parse as W
    set long_value to text.pad("", 20000, "abcdefghij")
    expect length(long_value) to be 20000
    set header to W.serialize_cookie("big", long_value, {})
    set parsed to W.parse_set_cookie(header)
    expect parsed.name to be "big"
    expect length(parsed.value) to be 20000
    expect parsed.value to be long_value
end

test "web_cookie_parse hardening: hundreds of extra attributes serialize and parse"
    import web_cookie_parse as W
    set extras to []
    set index to 0
    while index < 300
        set extras to push(extras, ["X-" + to_text(index), to_text(index)])
        set index to index + 1
    end
    set header to W.serialize_cookie("a", "b", {attributes: extras})
    set parsed to W.parse_set_cookie(header)
    expect parsed.name to be "a"
    expect length(keys(parsed.attributes)) to be 300
    expect parsed.attributes.x_0 to be "0"
    expect parsed.attributes.x_299 to be "299"
end

test "web_cookie_parse hardening: large Set-Cookie lists parse in order"
    import web_cookie_parse as W
    set lines to []
    set index to 0
    while index < 200
        set lines to push(lines, "s" + to_text(index) + "=" + to_text(index) + "; Path=/p" + to_text(index) + "; Secure")
        set index to index + 1
    end
    set cookies to W.parse_set_cookie(lines)
    expect length(cookies) to be 200
    expect cookies[0].name to be "s0"
    expect cookies[0].path to be "/p0"
    expect cookies[199].name to be "s199"
    expect cookies[199].path to be "/p199"
    expect cookies[199].secure to be yes
end

test "web_cookie_parse hardening: an unterminated quote cannot keep unsafe request values"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header("a=\"x;y\"; b=\"unterminated; c=3")
    expect keys(cookies) to be ["c"]
    expect cookies.a is nothing to be yes
    expect cookies.b is nothing to be yes
    expect cookies.c to be "3"
    set cookie to W.parse_set_cookie("a=\"x;y\"; Path=\"p;q\"; Z=\"unterminated; Secure")
    expect cookie.name to be ""
    expect cookie.value to be ""
    expect cookie.path is nothing to be yes
    expect cookie.attributes.z is nothing to be yes
    expect cookie.secure to be no
end

test "web_cookie_parse hardening: duplicate extra attributes keep the first valid value"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {attributes: ["SameSite=Lax", "SameSite=Strict"]}) to be "a=b; SameSite=Lax"
    expect W.serialize_cookie("a", "b", {attributes: [["X", "1"], ["X", "2"]]}) to be "a=b; X=1"
    expect W.serialize_cookie("a", "b", {attributes: [{name: "Path", value: "/x"}, {name: "Path", value: "/y"}]}) to be "a=b; Path=/x"
    expect W.serialize_cookie("a", "b", {attributes: {path: "/a", Path: "/b"}}) to be "a=b; Path=/a"
end

test "web_cookie_parse hardening: SameSite None always emits Secure"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {same_site: "none"}) to be "a=b; SameSite=None; Secure"
    expect W.serialize_cookie("a", "b", {same_site: "none", secure: no}) to be "a=b; SameSite=None; Secure"
    expect W.serialize_cookie("a", "b", {same_site: "none", secure: yes}) to be "a=b; SameSite=None; Secure"
    expect W.serialize_cookie("a", "b", {attributes: ["SameSite=None"]}) to be "a=b; SameSite=None; Secure"
    expect W.serialize_cookie("a", "b", {attributes: ["SameSite=None", "Secure"]}) to be "a=b; SameSite=None; Secure"
end

test "web_cookie_parse hardening: cookie_attributes refuses unlabeled cookie pairs"
    import web_cookie_parse as W
    set attrs to W.cookie_attributes("X-Custom=1; Path=/p; Secure")
    expect length(keys(attrs)) to be 0
    set labeled to W.cookie_attributes("Set-Cookie: X-Custom=1; Path=/p; Secure")
    expect labeled.path to be "/p"
    expect labeled.secure to be yes
    expect length(keys(labeled)) to be 2
    set listed to W.cookie_attributes(["X-Custom=1; Path=/p"])
    expect length(keys(listed)) to be 0
end

test "web_cookie_parse hardening: an explicit nothing does not shadow a later alias"
    import web_cookie_parse as W
    expect W.serialize_cookie("a", "b", {path: nothing, Path: "/"}) to be "a=b; Path=/"
    expect W.serialize_cookie("a", "b", {same_site: nothing, SameSite: "Lax"}) to be "a=b; SameSite=Lax"
    expect W.serialize_cookie("a", "b", {secure: nothing, Secure: yes}) to be "a=b; Secure"
end

test "web_cookie_parse hardening: record entries in header lists are parsed as cookies"
    import web_cookie_parse as W
    set cookies to W.parse_cookie_header(["a=1", {name: "b", value: "2"}])
    expect keys(cookies) to be ["a", "b"]
    expect cookies.b to be "2"
    set overwritten to W.parse_cookie_header([{name: "d", value: "1"}, "d=2"])
    expect length(keys(overwritten)) to be 1
    expect overwritten.d to be "2"
end

test "web_cookie_parse hardening: thousands of duplicate cookies stay bounded"
    import web_cookie_parse as W
    set header_parts to []
    set index to 0
    while index < 4000
        set header_parts to push(header_parts, "dup=1")
        set index to index + 1
    end
    set header to text.join(header_parts, "; ")
    expect length(header) is less than 131072 to be yes
    set cookies to W.parse_cookie_header(header)
    expect length(keys(cookies)) to be 1
    expect cookies.dup to be "1"
end

test "web_cookie_parse hardening: thousands of unique cookies parse in linear time"
    import web_cookie_parse as W
    set header_parts to []
    set index to 0
    while index < 4000
        set header_parts to push(header_parts, "c" + to_text(index) + "=v" + to_text(index))
        set index to index + 1
    end
    set header to text.join(header_parts, "; ")
    expect length(header) is less than 131072 to be yes
    set cookies to W.parse_cookie_header(header)
    expect length(keys(cookies)) to be 4000
    expect keys(cookies)[0] to be "c0"
    expect keys(cookies)[3999] to be "c3999"
    expect W.get_cookie_value(cookies, "c0") to be "v0"
    expect W.get_cookie_value(cookies, "c3999") to be "v3999"
end

test "web_cookie_parse hardening: oversized headers and values are rejected before scanning"
    import web_cookie_parse as W
    set huge to text.pad("", 140000, "abcdefghij")
    expect length(huge) to be 140000
    set cookies to W.parse_cookie_header("a=" + huge)
    expect length(keys(cookies)) to be 0
    set cookie to W.parse_set_cookie("a=" + huge)
    expect cookie.name to be ""
    expect length(keys(cookie.attributes)) to be 0
    set huge_value to text.pad("", 70000, "abcdefghij")
    expect length(huge_value) to be 70000
    expect W.serialize_cookie("big", huge_value, {}) to be ""
    set parsed_value to W.parse_set_cookie("big=" + huge_value)
    expect parsed_value.name to be ""
    set parsed_cookie to W.parse_cookie_header("big=" + huge_value)
    expect length(keys(parsed_cookie)) to be 0
end
