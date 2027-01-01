// Slice 3 edge-case tests for web_router. These complement the nominal,
// hardening and stress suites with adversarial request targets, malformed
// text, percent-decoding boundaries, parameter naming, precedence, registry
// detachment and bounded large-input checks. Every existing behaviour is
// preserved; the only new rejection is for raw ASCII control characters,
// which are never valid in an HTTP request-target or route pattern.

test "web_router edge: raw ASCII control characters are rejected"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    to wr_e_reject_pattern(value)
        try
            R.add_route(router, "GET", value, "h")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_e_reject_pattern("/x" + bytes.text([1])) to be yes
    expect wr_e_reject_pattern("/x" + bytes.text([9])) to be yes
    expect wr_e_reject_pattern("/x" + bytes.text([31])) to be yes
    expect wr_e_reject_pattern("/x" + bytes.text([127])) to be yes

    to wr_e_reject_path(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_e_reject_path("/f/a" + bytes.text([1])) to be yes
    expect wr_e_reject_path("/f/a" + bytes.text([9])) to be yes
    expect wr_e_reject_path("/f/a" + bytes.text([127])) to be yes

    to wr_e_reject_method(value)
        try
            R.add_route(router, value, "/m", "m")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_e_reject_method("GET" + bytes.text([9])) to be yes
    expect wr_e_reject_method("GET" + bytes.text([127])) to be yes

    to wr_e_reject_segments(value)
        try
            R.split_segments(value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_e_reject_segments("a" + bytes.text([1]) + "b") to be yes
    expect wr_e_reject_segments("a" + bytes.text([127]) + "b") to be yes
end

test "web_router edge: raw Unicode Cc and Cf controls are rejected"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    set controls to []
    set controls to push(controls, bytes.text([194, 133]))
    set controls to push(controls, bytes.text([194, 159]))
    set controls to push(controls, bytes.text([226, 128, 168]))
    set controls to push(controls, bytes.text([226, 128, 169]))
    set controls to push(controls, bytes.text([226, 128, 170]))
    set controls to push(controls, bytes.text([226, 128, 174]))
    set controls to push(controls, bytes.text([226, 129, 166]))
    set controls to push(controls, bytes.text([226, 129, 169]))
    set controls to push(controls, bytes.text([226, 128, 139]))
    set controls to push(controls, bytes.text([239, 187, 191]))

    to wr_e_reject_control_pattern(value)
        try
            R.add_route(router, "GET", value, "h")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    to wr_e_reject_control_path(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    to wr_e_reject_control_method(value)
        try
            R.add_route(router, value, "/m", "m")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    for each control in controls
        expect wr_e_reject_control_pattern("/x" + control) to be yes
        expect wr_e_reject_control_path("/f/a" + control + "b") to be yes
        expect wr_e_reject_control_method("GET" + control) to be yes
    end
end

test "web_router edge: percent-encoded ASCII controls are rejected in captures"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    to wr_edge_reject_encoded(target)
        try
            R.match_route(router, "GET", target)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded control")
        end
        give back no
    end
    expect wr_edge_reject_encoded("/f/%09") to be yes
    expect wr_edge_reject_encoded("/f/%7F") to be yes
    expect wr_edge_reject_encoded("/f/%1F") to be yes
    expect wr_edge_reject_encoded("/f/%0D%0A") to be yes
    expect wr_edge_reject_encoded("/f/%00") to be yes
    expect wr_edge_reject_encoded("/f/a%00b") to be yes
end

test "web_router edge: encoded C1, separator and bidi controls are rejected"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    to wr_edge_reject_encoded_cf(target)
        try
            R.match_route(router, "GET", target)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded control")
        end
        give back no
    end
    expect wr_edge_reject_encoded_cf("/f/%C2%85") to be yes
    expect wr_edge_reject_encoded_cf("/f/%C2%9F") to be yes
    expect wr_edge_reject_encoded_cf("/f/%E2%80%A8") to be yes
    expect wr_edge_reject_encoded_cf("/f/%E2%80%A9") to be yes
    expect wr_edge_reject_encoded_cf("/f/%E2%80%AA") to be yes
    expect wr_edge_reject_encoded_cf("/f/%E2%80%AE") to be yes
    expect wr_edge_reject_encoded_cf("/f/%E2%81%A6") to be yes
    expect wr_edge_reject_encoded_cf("/f/%E2%81%A9") to be yes
    expect wr_edge_reject_encoded_cf("/f/%E2%80%8B") to be yes
    expect wr_edge_reject_encoded_cf("/f/%EF%BB%BF") to be yes
    expect wr_edge_reject_encoded_cf("/f/a%C2%85b") to be yes
    expect wr_edge_reject_encoded_cf("/f/%C2%85%E2%80%A8") to be yes
end

test "web_router edge: percent escapes decode at every boundary position"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    expect R.match_route(router, "GET", "/f/%41").params.v to be "A"
    expect R.match_route(router, "GET", "/f/x%41").params.v to be "xA"
    expect R.match_route(router, "GET", "/f/%41x").params.v to be "Ax"
    expect R.match_route(router, "GET", "/f/%41%42").params.v to be "AB"
    expect R.match_route(router, "GET", "/f/%2F").params.v to be "%2F"
    to wr_edge_reject_malformed_escape(path)
        try
            R.match_route(router, "GET", path)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "malformed percent-encoding")
        end
        give back no
    end
    expect wr_edge_reject_malformed_escape("/f/%4") to be yes
    expect wr_edge_reject_malformed_escape("/f/%") to be yes
    expect wr_edge_reject_malformed_escape("/f/%%") to be yes
    expect wr_edge_reject_malformed_escape("/f/%41%") to be yes
    expect wr_edge_reject_malformed_escape("/f/%G1") to be yes
    expect wr_edge_reject_malformed_escape("/f/%2%65") to be yes
end

test "web_router edge: encoded slash and backslash stay inside one parameter"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    expect R.match_route(router, "GET", "/f/a%2Fb").params.v to be "a%2Fb"
    expect R.match_route(router, "GET", "/f/a%5Cb").params.v to be "a%5Cb"
    expect R.match_route(router, "GET", "/f/a%2fb").params.v to be "a%2Fb"
    expect R.match_route(router, "GET", "/f/a%2Fb").raw_params.v to be "a%2Fb"
    expect R.match_route(router, "GET", "/f/a%2fb").raw_params.v to be "a%2fb"
    expect R.match_route(router, "GET", "/f/a/b").matched to be no

    set explicit to R.new_router({decode_separators: yes})
    set explicit to R.add_route(explicit, "GET", "/f/:v", "f")
    expect R.match_route(explicit, "GET", "/f/a%2Fb").matched to be no
    expect R.match_route(explicit, "GET", "/f/a%5Cb").matched to be no
    expect R.match_route(explicit, "GET", "/f/a%2Fb").status to be 404
    expect R.match_route(explicit, "GET", "/f/plain").params.v to be "plain"
end

test "web_router edge: dot segments are rejected before routing"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a/:x/b", "dotted")
    set router to R.add_route(router, "GET", "/static", "static")

    to wr_edge_reject_match(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_edge_reject_match("/a/../b") to be yes
    expect wr_edge_reject_match("/a/./b") to be yes
    expect wr_edge_reject_match("/static/..") to be yes
    expect wr_edge_reject_match("/a/%2E%2E/b") to be yes
    expect wr_edge_reject_match("/a/%2e%2e/b") to be yes
    expect wr_edge_reject_match("/a/%252E%252E/b") to be yes
    expect wr_edge_reject_match("/a/%2F../b") to be yes

    to wr_edge_reject_pattern(value)
        try
            R.add_route(R.new_router(), "GET", value, "h")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_edge_reject_pattern("/a/../b") to be yes
    expect wr_edge_reject_pattern("/a/%2E%2E/b") to be yes
    expect wr_edge_reject_pattern("/a b") to be yes
    expect wr_edge_reject_pattern("/a\\b") to be yes
end

test "web_router edge: parameter names allow underscores, digits and hyphens"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/u/:user-id/:_id/:User9", "u")
    set result to R.match_route(router, "GET", "/u/1/2/bob")
    expect result.matched to be yes
    expect collections.field(result.params, "user-id") to be "1"
    expect result.params._id to be "2"
    expect result.params.User9 to be "bob"
end

test "web_router edge: case-insensitive unicode static segments"
    import web_router as R
    set router to R.new_router({case_sensitive: no})
    set router to R.add_route(router, "GET", "/Café/:id", "cafe")

    expect R.match_route(router, "GET", "/café/1").handler to be "cafe"
    expect R.match_route(router, "GET", "/CAFÉ/2").handler to be "cafe"
    expect R.match_route(router, "GET", "/caf%C3%A9/3").handler to be "cafe"
end

test "web_router edge: unknown options are ignored and nothing means defaults"
    import web_router as R
    expect R.new_router({unknown: 1}).case_sensitive to be yes
    expect R.new_router({case_sensitive: " off ", extra: []}).case_sensitive to be no
    expect R.new_router(nothing).case_sensitive to be yes
end

test "web_router edge: request methods and targets reject raw surrounding spaces"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "  get  ", "/x", "x")

    expect router.routes[0].methods to be ["GET"]
    expect R.match_route(router, "get", "/x").handler to be "x"
    expect R.match_route(router, "GET", "/x?q=hello%20world").handler to be "x"
    set query_space_message to ""
    try
        R.match_route(router, "GET", "/x?q=hello world")
    catch error of Runtime failure
        set query_space_message to failure.message
    end
    expect text.contains(query_space_message, "web_router:") to be yes

    set method_message to ""
    try
        R.match_route(router, " get ", "/x")
    catch error of Runtime failure
        set method_message to failure.message
    end
    expect text.contains(method_message, "web_router:") to be yes

    set path_message to ""
    try
        R.match_route(router, "GET", "  /x  ")
    catch error of Runtime failure
        set path_message to failure.message
    end
    expect text.contains(path_message, "web_router:") to be yes
end

test "web_router edge: wildcard aliases and duplicate methods collapse"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, ["any", "all", "*"], "/a", "a")
    set router to R.add_route(router, ["get", "GET", "get"], "/b", "b")

    expect router.routes[0].methods to be ["*"]
    expect router.routes[1].methods to be ["GET"]
end

test "web_router edge: invalid method is rejected even beside a wildcard"
    import web_router as R
    set router to R.new_router()

    to wr_e_reject_method_list(value)
        try
            R.add_route(router, value, "/a", "a")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_e_reject_method_list(["*", "BAD METHOD"]) to be yes
    expect wr_e_reject_method_list(["*", ""]) to be yes
    expect wr_e_reject_method_list([]) to be yes
end

test "web_router edge: route records keep metadata and arbitrary handlers"
    import web_router as R
    set router to R.new_router()
    set handler to {kind: "record", nested: [1, 2, 3]}
    set router to R.add_route(router, {method: "GET", path: "/m", handler: handler, name: "meta"})

    expect router.routes[0].name to be "meta"
    expect R.match_route(router, "GET", "/m").handler.kind to be "record"
    expect R.match_route(router, "GET", "/m").handler.nested[2] to be 3
end

test "web_router edge: allowed_methods is empty for unknown paths"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x", "x")

    expect R.allowed_methods(router, "/nope") to be []
    expect R.allowed_methods(router, "/x") to be ["GET", "HEAD"]
end

test "web_router edge: identical routes keep the first registration"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/dup", "first")
    set router to R.add_route(router, "GET", "/dup", "second")

    expect R.route_count(router) to be 2
    expect R.match_route(router, "GET", "/dup").handler to be "first"
end

test "web_router edge: HEAD fallback prefers GET over wildcard"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/h", "get")
    set router to R.add_route(router, "*", "/h", "any")
    set result to R.match_route(router, "HEAD", "/h")

    expect result.handler to be "get"
    expect result.route_method to be "GET"
    expect result.head_fallback to be yes
end

test "web_router edge: explicit HEAD route beats wildcard and GET"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/h", "get")
    set router to R.add_route(router, "*", "/h", "any")
    set router to R.add_route(router, "HEAD", "/h", "head")
    set result to R.match_route(router, "HEAD", "/h")

    expect result.handler to be "head"
    expect result.route_method to be "HEAD"
    expect result.head_fallback to be no
end

test "web_router edge: long segments and deep catch-all paths"
    import web_router as R
    set router to R.new_router()
    set long to ""
    set index to 0
    while index < 2000
        set long to long + "a"
        set index to index + 1
    end
    set router to R.add_route(router, "GET", "/long/:value", "long")
    expect R.match_route(router, "GET", "/long/" + long).params.value to be long

    set router to R.add_route(router, "GET", "/deep/*rest", "deep")
    set path to "/deep"
    set index to 0
    while index < 200
        set path to path + "/s" + to_text(index)
        set index to index + 1
    end
    set deep to R.match_route(router, "GET", path)
    expect deep.matched to be yes
    expect deep.handler to be "deep"
    expect text.contains(deep.params.rest, "s0") to be yes
    expect text.contains(deep.params.rest, "s199") to be yes
end

test "web_router edge: long request segments, methods and escapes stay linear"
    import web_router as R
    set long to "a"
    set index to 0
    while index < 16
        set long to long + long
        set index to index + 1
    end

    set empty_router to R.new_router()
    expect R.match_route(empty_router, "GET", "/" + long).status to be 404

    set router to R.add_route(empty_router, "GET", "/f/:v", "f")
    set result to R.match_route(router, "GET", "/f/" + long)
    expect result.matched to be yes
    expect length(result.params.v) to be length(long)

    set encoded to "%41"
    set index to 0
    while index < 14
        set encoded to encoded + encoded
        set index to index + 1
    end
    set decoded to R.match_route(router, "GET", "/f/" + encoded)
    expect decoded.matched to be yes
    expect length(decoded.params.v) to be 16384

    set method to "A"
    set index to 0
    while index < 16
        set method to method + method
        set index to index + 1
    end
    set long_method to R.match_route(router, method, "/f/x")
    expect long_method.status to be 405
    expect long_method.method_allowed to be no
    expect long_method.allowed_methods to be ["GET", "HEAD"]
end

test "web_router edge: interleaved escapes decode per octet"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    set mixed to "%41x"
    set index to 0
    while index < 6
        set mixed to mixed + mixed
        set index to index + 1
    end
    set result to R.match_route(router, "GET", "/f/" + mixed)
    expect result.matched to be yes
    expect length(result.params.v) to be 128
    expect text.slice(result.params.v, 0, 8) to be "AxAxAxAx"
    expect text.slice(result.params.v, 120, 8) to be "AxAxAxAx"

    to wr_edge_reject_malformed(target)
        try
            R.match_route(router, "GET", target)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded UTF-8")
        end
        give back no
    end
    expect R.match_route(router, "GET", "/f/%41%42x%43").params.v to be "ABxC"
    expect R.match_route(router, "GET", "/f/%c3%a9%41").params.v to be "éA"
    expect wr_edge_reject_malformed("/f/%C3x%41") to be yes
    expect wr_edge_reject_malformed("/f/%41x%C3%42") to be yes
    expect wr_edge_reject_malformed("/f/%41%FF%42") to be yes
    expect wr_edge_reject_malformed("/f/%41%C3") to be yes
    expect wr_edge_reject_malformed("/f/%C3%41") to be yes
    expect wr_edge_reject_malformed("/f/%FF%41") to be yes
end

test "web_router edge: malformed UTF-8 runs recover per octet at every boundary"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    expect R.match_route(router, "GET", "/f/%E2%82%AC").params.v to be "€"
    expect R.match_route(router, "GET", "/f/%E2%82%AC%41").params.v to be "€A"
    expect R.match_route(router, "GET", "/f/%F0%9F%92%A9").params.v to be "💩"
    for each malformed in ["%C3%28", "%41%C3", "%E2%82%41", "%F0%9F%92%41", "%F0%9F%92", "%C3%FF", "%80%80", "%C0%AF", "%ED%A0%80"]
        set malformed_message to ""
        try
            R.match_route(router, "GET", "/f/" + malformed)
        catch error of Runtime failure
            set malformed_message to failure.message
        end
        expect text.contains(malformed_message, "web_router:") to be yes
        expect text.contains(malformed_message, "percent-encoded UTF-8") to be yes
    end
end

test "web_router edge: large escaped payloads decode completely under the step budget"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    to wr_e_encoded(copies)
        set encoded to "%41x"
        set index to 0
        while index < copies
            set encoded to encoded + encoded
            set index to index + 1
        end
        give back encoded
    end

    set small to wr_e_encoded(11)
    set large to wr_e_encoded(14)
    set small_result to R.match_route(router, "GET", "/f/" + small)
    set large_result to R.match_route(router, "GET", "/f/" + large)
    expect small_result.matched to be yes
    expect large_result.matched to be yes
    expect length(small_result.params.v) to be 4096
    expect length(large_result.params.v) to be 32768
    expect text.slice(large_result.params.v, 0, 8) to be "AxAxAxAx"
    expect text.slice(large_result.params.v, 32760, 8) to be "AxAxAxAx"
end

test "web_router edge: long parameter names and catch-all stars register linearly"
    import web_router as R
    set name to "a"
    set index to 0
    while index < 15
        set name to name + name
        set index to index + 1
    end

    set router to R.new_router()
    set router to R.add_route(router, "GET", "/:" + name, "param")
    expect length(router.routes[0].param_names[0]) to be length(name)
    expect R.match_route(router, "GET", "/value").matched to be yes

    set stars to "*"
    set index to 0
    while index < 15
        set stars to stars + stars
        set index to index + 1
    end
    set router to R.add_route(router, "GET", "/" + stars, "stars")
    expect router.routes[1].param_names[0] to be "wildcard"
    expect R.match_route(router, "GET", "/any/deep").handler to be "stars"
end

test "web_router edge: trailing and repeated request slashes reject"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a", "a")

    expect R.match_route(router, "GET", "/a").handler to be "a"
    to wr_edge_reject_slash(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end
    expect wr_edge_reject_slash("/a/") to be yes
    expect wr_edge_reject_slash("//a///") to be yes
    expect wr_edge_reject_slash("///") to be yes
end

test "web_router edge: path-only and nil-method request forms"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x", "x")

    expect R.match_route(router, "/x").handler to be "x"
    expect R.match_route(router, nothing, "/x").handler to be "x"
    set swap_message to ""
    try
        R.match_route(router, "/x", "GET")
    catch error of Runtime failure
        set swap_message to failure.message
    end
    expect text.contains(swap_message, "web_router:") to be yes
end

test "web_router edge: encoded pattern first segment matches both hex cases"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a%3Fb/:id", "q")
    set router to R.add_route(router, "GET", "/a%23b/:id", "h")

    expect R.match_route(router, "GET", "/a%3Fb/1").handler to be "q"
    expect R.match_route(router, "GET", "/a%3fb/1").handler to be "q"
    expect R.match_route(router, "GET", "/a%23b/1").handler to be "h"
    expect R.match_route(router, "GET", "/a%23b/1?x=1").handler to be "h"
end

test "web_router edge: malformed UTF-8 sequences are rejected"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    for each malformed in ["%C0%AF", "%ED%A0%80", "%F0%80%80%AF", "%F4%90%80%80"]
        set malformed_message to ""
        try
            R.match_route(router, "GET", "/f/" + malformed)
        catch error of Runtime failure
            set malformed_message to failure.message
        end
        expect text.contains(malformed_message, "web_router:") to be yes
        expect text.contains(malformed_message, "percent-encoded UTF-8") to be yes
    end
    for each malformed in ["%80", "%C3", "%FF", "%FE", "%F8%80%80%80"]
        set message to ""
        try
            R.match_route(router, "GET", "/f/" + malformed)
        catch error of Runtime failure
            set message to failure.message
        end
        expect text.contains(message, "web_router:") to be yes
        expect text.contains(message, "percent-encoded UTF-8") to be yes
    end
end

test "web_router edge: NUL is rejected in optional and wildcard captures"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/o/:v?", "o")
    set router to R.add_route(router, "GET", "/w/*rest", "w")

    to wr_edge_reject_nul(target)
        try
            R.match_route(router, "GET", target)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded control")
        end
        give back no
    end
    expect wr_edge_reject_nul("/o/a%00b") to be yes
    expect wr_edge_reject_nul("/w/a%00b") to be yes
    expect wr_edge_reject_nul("/w/%00") to be yes
end

test "web_router edge: matrix parameters stay inside their segment"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a;v=1/:id", "matrix")

    set result to R.match_route(router, "GET", "/a;v=1/7?x=1")
    expect result.matched to be yes
    expect result.handler to be "matrix"
    expect result.params.id to be "7"
    expect R.match_route(router, "GET", "/a/7").status to be 404
end

test "web_router edge: query strings may contain slashes without changing the path"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/a/:id", "a")

    set result to R.match_route(router, "GET", "/a/1?next=/b/c#frag/too")
    expect result.matched to be yes
    expect result.path to be "/a/1"
    expect result.params.id to be "1"
end

test "web_router edge: encoded query and fragment markers stay in captures"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/q/:v", "q")

    expect R.match_route(router, "GET", "/q/x%3Fy").params.v to be "x?y"
    expect R.match_route(router, "GET", "/q/x%23y").params.v to be "x#y"
    expect R.match_route(router, "GET", "/q/x%3Fy?real=1").params.v to be "x?y"
end

test "web_router edge: zero-length optional and catch-all precedence at root"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/*rest", "wild")
    set router to R.add_route(router, "GET", "/:id?", "optional")
    set router to R.add_route(router, "GET", "/", "home")

    expect R.match_route(router, "GET", "/").handler to be "home"
    expect R.match_route(router, "GET", "/x").handler to be "optional"
    expect R.match_route(router, "GET", "/x/y").handler to be "wild"
    expect R.match_route(router, "GET", "/x/y").params.rest to be "x/y"
end

test "web_router edge: method_allowed uses positional arguments and rejects ambiguous forms"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/x", "x")
    set router to R.add_route(router, "*", "/any", "any")

    expect R.method_allowed(router, "GET", "/x") to be yes
    expect R.method_allowed(router, "/x") to be yes
    expect R.method_allowed(router, "POST", "/x") to be no
    expect R.method_allowed(router, "BREW", "/any") to be yes

    set swapped_message to ""
    try
        R.method_allowed(router, "/x", "GET")
    catch error of Runtime failure
        set swapped_message to failure.message
    end
    expect text.contains(swapped_message, "web_router:") to be yes

    set ambiguous_message to ""
    try
        R.method_allowed(router, "BREW")
    catch error of Runtime failure
        set ambiguous_message to failure.message
    end
    expect text.contains(ambiguous_message, "web_router:") to be yes
end

test "web_router edge: released snapshots stay detached when ids are reused"
    import web_router as R
    set old to R.new_router()
    set old to R.add_route(old, "GET", "/old", "old")
    R.release_router(old)

    set live to R.new_router()
    set live to R.add_route(live, "GET", "/live", "live")

    set old to R.add_route(old, "GET", "/late", "late")
    expect R.match_route(old, "GET", "/late").handler to be "late"
    expect R.match_route(live, "GET", "/late").status to be 404
    expect R.match_route(live, "GET", "/live").handler to be "live"

    set old to R.clear_routes(old)
    expect R.route_count(old) to be 0
    expect R.match_route(old, "GET", "/late").status to be 404
    expect R.match_route(live, "GET", "/live").handler to be "live"
end
