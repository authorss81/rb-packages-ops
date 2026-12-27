// Regression tests for the second review pass. These pin the ASCII-only
// whitespace contract, complete Unicode Cf rejection/sanitization, and the
// method-token handling of '#' characters. Existing behaviour is preserved.

test "web_router review: unicode whitespace is not trimmed from methods or targets"
    import web_router as R
    set nbsp to bytes.text([194, 160])
    set em_space to bytes.text([226, 128, 131])
    set ideographic_space to bytes.text([227, 128, 128])

    set router to R.new_router()
    set router to R.add_route(router, "GET", "/admin", "admin")

    to wr_rev_reject_method(value)
        try
            R.add_route(router, value, "/m", "m")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    to wr_rev_reject_request_method(value)
        try
            R.match_route(router, value, "/admin")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    to wr_rev_reject_path(value)
        try
            R.match_route(router, "GET", value)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    for each space in [nbsp, em_space, ideographic_space]
        expect wr_rev_reject_method("GET" + space) to be yes
        expect wr_rev_reject_method(space + "GET") to be yes
        expect wr_rev_reject_request_method("GET" + space) to be yes
        expect wr_rev_reject_request_method(space + "GET") to be yes

        expect wr_rev_reject_path("/admin" + space) to be yes
        expect wr_rev_reject_path(space + "/admin") to be yes
        expect wr_rev_reject_path(space) to be yes
        expect wr_rev_reject_path("/admin" + space + "?x=1") to be yes
    end

    expect wr_rev_reject_request_method(" GET ") to be yes
    expect wr_rev_reject_path("  /admin  ") to be yes
    set trimmed_router to R.add_route(R.new_router(), " GET ", "/admin", "admin")
    expect trimmed_router.routes[0].methods to be ["GET"]
    expect R.match_route(trimmed_router, "GET", "/admin").handler to be "admin"

    set inner_router to R.new_router()
    set inner_router to R.add_route(inner_router, "GET", "/a" + nbsp + "b", "inner")
    expect R.match_route(inner_router, "GET", "/a" + nbsp + "b").handler to be "inner"

    to wr_rev_reject_pattern(value)
        try
            R.add_route(R.new_router(), "GET", value, "h")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    for each space in [nbsp, em_space, ideographic_space]
        expect wr_rev_reject_pattern(space) to be yes
        expect wr_rev_reject_pattern("/x" + space) to be yes
        expect wr_rev_reject_pattern(space + "/x") to be yes
    end
end

test "web_router review: complete unicode Cf controls are rejected raw"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    set controls to []
    set controls to push(controls, bytes.text([216, 128]))
    set controls to push(controls, bytes.text([216, 129]))
    set controls to push(controls, bytes.text([216, 130]))
    set controls to push(controls, bytes.text([216, 131]))
    set controls to push(controls, bytes.text([216, 132]))
    set controls to push(controls, bytes.text([216, 133]))
    set controls to push(controls, bytes.text([216, 156]))
    set controls to push(controls, bytes.text([219, 157]))
    set controls to push(controls, bytes.text([220, 143]))
    set controls to push(controls, bytes.text([224, 162, 144]))
    set controls to push(controls, bytes.text([224, 162, 145]))
    set controls to push(controls, bytes.text([224, 163, 162]))
    set controls to push(controls, bytes.text([225, 160, 142]))
    set controls to push(controls, bytes.text([239, 191, 185]))
    set controls to push(controls, bytes.text([239, 191, 187]))
    set controls to push(controls, bytes.text([240, 145, 130, 189]))
    set controls to push(controls, bytes.text([240, 145, 131, 141]))
    set controls to push(controls, bytes.text([240, 147, 144, 176]))
    set controls to push(controls, bytes.text([240, 147, 144, 191]))
    set controls to push(controls, bytes.text([240, 155, 178, 160]))
    set controls to push(controls, bytes.text([240, 155, 178, 163]))
    set controls to push(controls, bytes.text([240, 157, 133, 179]))
    set controls to push(controls, bytes.text([240, 157, 133, 186]))
    set controls to push(controls, bytes.text([243, 160, 128, 129]))
    set controls to push(controls, bytes.text([243, 160, 128, 160]))
    set controls to push(controls, bytes.text([243, 160, 129, 191]))

    to wr_rev_reject_pattern(value)
        try
            R.add_route(router, "GET", "/x" + value, "h")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and length(router.routes) is 1
        end
        give back no
    end

    to wr_rev_reject_path(value)
        try
            R.match_route(router, "GET", "/f/a" + value + "b")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    to wr_rev_reject_method(value)
        try
            R.add_route(router, "GET" + value, "/m", "m")
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:")
        end
        give back no
    end

    for each control in controls
        expect wr_rev_reject_pattern(control) to be yes
        expect wr_rev_reject_path(control) to be yes
        expect wr_rev_reject_method(control) to be yes
    end
end

test "web_router review: complete unicode Cf controls are sanitized when encoded"
    import web_router as R
    set replacement to bytes.text([239, 191, 189])
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    expect R.match_route(router, "GET", "/f/%D8%80").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%D8%81").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%D8%82").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%D8%83").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%D8%84").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%D8%85").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%D8%9C").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%DB%9D").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%DC%8F").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%E0%A2%90").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%E0%A2%91").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%E0%A3%A2").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%E1%A0%8E").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%EF%BF%B9").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%EF%BF%BB").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F0%91%82%BD").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F0%91%83%8D").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F0%93%90%B0").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F0%93%90%BF").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F0%9B%B2%A0").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F0%9B%B2%A3").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F0%9D%85%B3").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F0%9D%85%BA").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F3%A0%80%81").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F3%A0%80%A0").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F3%A0%80%A5").params.v to be replacement
    expect R.match_route(router, "GET", "/f/%F3%A0%81%BF").params.v to be replacement

    expect R.match_route(router, "GET", "/f/a%D8%9Cb").params.v to be "a" + replacement + "b"
    expect R.match_route(router, "GET", "/f/%F3%A0%80%81%F3%A0%81%BF").params.v to be replacement + replacement

    set static_router to R.new_router()
    set static_router to R.add_route(static_router, "GET", "/cf/%F3%A0%80%81", "tag")
    expect R.match_route(static_router, "GET", "/cf/%F3%A0%80%81").handler to be "tag"
    expect R.match_route(static_router, "GET", "/cf/" + replacement).handler to be "tag"
end

test "web_router review: hash-containing method tokens stay methods"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "X#Y", "/x", "hash-method")

    expect router.routes[0].methods to be ["X#Y"]
    expect router.routes[0].pattern to be "/x"
    expect R.match_route(router, "X#Y", "/x").handler to be "hash-method"
    expect R.method_allowed(router, "X#Y", "/x") to be yes

    set swap_message to ""
    try
        R.match_route(router, "/x", "X#Y")
    catch error of Runtime failure
        set swap_message to failure.message
    end
    expect text.contains(swap_message, "web_router:") to be yes
    set method_swap_message to ""
    try
        R.method_allowed(router, "/x", "X#Y")
    catch error of Runtime failure
        set method_swap_message to failure.message
    end
    expect text.contains(method_swap_message, "web_router:") to be yes

    set short to R.new_router()
    set short_rejected to no
    try
        R.add_route(short, "X#Y", "/short")
    catch error of Runtime failure
        set short_rejected to text.contains(failure.message, "web_router:")
    end
    expect short_rejected to be yes
    expect R.route_count(short) to be 0

    set valid_short to R.new_router()
    set valid_short to R.add_route(valid_short, "/short", "short-handler")
    expect valid_short.routes[0].methods to be ["GET"]
    expect valid_short.routes[0].pattern to be "/short"
    expect valid_short.routes[0].handler to be "short-handler"
    expect R.match_route(valid_short, "GET", "/short").handler to be "short-handler"

    set plain to R.new_router()
    set plain to R.add_route(plain, "GET", "/plain", "plain")
    expect R.match_route(plain, "GET", "/plain#frag").path to be "/plain"
    expect R.match_route(plain, "GET", "/plain#frag").handler to be "plain"
end
