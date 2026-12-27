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
    set inner_rejected to no
    try
        R.add_route(inner_router, "GET", "/a" + nbsp + "b", "inner")
    catch error of Runtime failure
        set inner_rejected to text.contains(failure.message, "web_router:") and text.contains(failure.message, "Unicode whitespace")
    end
    expect inner_rejected to be yes
    expect R.route_count(inner_router) to be 0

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

test "web_router review: complete unicode Cf controls are rejected when encoded"
    import web_router as R
    set router to R.new_router()
    set router to R.add_route(router, "GET", "/f/:v", "f")

    to wr_rev_reject_encoded(target)
        try
            R.match_route(router, "GET", target)
        catch error of Runtime failure
            give back text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded control")
        end
        give back no
    end
    for each encoded in ["%D8%80", "%D8%81", "%D8%82", "%D8%83", "%D8%84", "%D8%85", "%D8%9C", "%DB%9D", "%DC%8F", "%E0%A2%90", "%E0%A2%91", "%E0%A3%A2", "%E1%A0%8E", "%EF%BF%B9", "%EF%BF%BB", "%F0%91%82%BD", "%F0%91%83%8D", "%F0%93%90%B0", "%F0%93%90%BF", "%F0%9B%B2%A0", "%F0%9B%B2%A3", "%F0%9D%85%B3", "%F0%9D%85%BA", "%F3%A0%80%81", "%F3%A0%80%A0", "%F3%A0%80%A5", "%F3%A0%81%BF"]
        expect wr_rev_reject_encoded("/f/" + encoded) to be yes
    end
    expect wr_rev_reject_encoded("/f/a%D8%9Cb") to be yes
    expect wr_rev_reject_encoded("/f/%F3%A0%80%81%F3%A0%81%BF") to be yes

    set pattern_rejected to no
    try
        R.add_route(router, "GET", "/cf/%F3%A0%80%81", "tag")
    catch error of Runtime failure
        set pattern_rejected to text.contains(failure.message, "web_router:") and text.contains(failure.message, "percent-encoded control")
    end
    expect pattern_rejected to be yes
    expect R.match_route(router, "GET", "/f/" + bytes.text([239, 191, 189])).params.v to be bytes.text([239, 191, 189])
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
