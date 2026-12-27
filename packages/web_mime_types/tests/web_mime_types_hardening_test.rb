test "normalize_media_type rejects wildcards controls non-ASCII and parameters"
    import web_mime_types
    expect web_mime_types.normalize_media_type("  Application/Vnd.Api+JSON  ") to be "application/vnd.api+json"
    expect web_mime_types.normalize_media_type("text/plain") to be "text/plain"
    expect web_mime_types.normalize_media_type("text/*") to be nothing
    expect web_mime_types.normalize_media_type("*/*") to be nothing
    expect web_mime_types.normalize_media_type("*/json") to be nothing
    expect web_mime_types.normalize_media_type("te*t/html") to be nothing
    expect web_mime_types.normalize_media_type("text/ht*ml") to be nothing
    expect web_mime_types.normalize_media_type("text/plain\r\nX-Injected: yes") to be nothing
    expect web_mime_types.normalize_media_type("text/plain\u0000") to be nothing
    expect web_mime_types.normalize_media_type("text/plain\u007F") to be nothing
    expect web_mime_types.normalize_media_type("text/plain\u0085") to be nothing
    expect web_mime_types.normalize_media_type("text/pl\u212Ain") to be nothing
    expect web_mime_types.normalize_media_type("t\u00E9xt/plain") to be nothing
    expect web_mime_types.normalize_media_type("text/plain; charset=utf-8") to be nothing
    expect web_mime_types.normalize_media_type("text/plain; charset=\"utf-8\"") to be nothing
    expect web_mime_types.normalize_media_type("text / html") to be nothing
    expect web_mime_types.normalize_media_type("text/") to be nothing
    expect web_mime_types.normalize_media_type("/html") to be nothing
    expect web_mime_types.normalize_media_type("") to be nothing
    expect web_mime_types.normalize_media_type(nothing) to be nothing
    expect web_mime_types.normalize_media_type(42) to be nothing
end

test "normalize_media_type enforces exact header byte boundaries"
    import web_mime_types
    set exact_prefix to "text/plain"
    set ep_i to 0
    while ep_i < 8192 - 10
        set exact_prefix to exact_prefix + " "
        set ep_i to ep_i + 1
    end
    expect length(bytes.from_text(exact_prefix)) to be 8192
    expect web_mime_types.normalize_media_type(exact_prefix) to be "text/plain"
    expect web_mime_types.normalize_media_type(exact_prefix + " ") to be nothing
    set wide to "text/plain/"
    set wd_i to 0
    while wd_i < 4091
        set wide to wide + "\u00E9"
        set wd_i to wd_i + 1
    end
    expect length(wide) <= 8192 to be yes
    expect length(bytes.from_text(wide)) > 8192 to be yes
    expect web_mime_types.normalize_media_type(wide) to be nothing
end

test "normalize_ext ignores extensionless paths with separators"
    import web_mime_types
    expect web_mime_types.normalize_ext("/srv/uploads/html") to be ""
    expect web_mime_types.normalize_ext("/srv/uploads/html?download=1") to be ""
    expect web_mime_types.normalize_ext("C:\\Users\\html") to be ""
    expect web_mime_types.from_ext("/srv/uploads/html") to be nothing
    expect web_mime_types.normalize_ext("/srv/uploads/index.html") to be "html"
    expect web_mime_types.normalize_ext("html") to be "html"
end

test "parse_header rejects token injection and malformed tokens"
    import web_mime_types
    expect web_mime_types.parse_header("text/html\r\nX-Injected: yes") to be nothing
    expect web_mime_types.parse_header("text/html\nX-Injected: yes") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=utf-8\r\n") to be nothing
    expect web_mime_types.parse_header("text / html") to be nothing
    expect web_mime_types.parse_header("text/ html") to be nothing
    expect web_mime_types.parse_header("te xt/html") to be nothing
    expect web_mime_types.parse_header("text/ht ml") to be nothing
    expect web_mime_types.parse_header("text/html; bad name=value") to be nothing
end

test "parse_header rejects C0, DEL, and C1 control bytes"
    import web_mime_types
    expect web_mime_types.parse_header("text/plain\u0000") to be nothing
    expect web_mime_types.parse_header("text/plain\u0001") to be nothing
    expect web_mime_types.parse_header("text/plain\u000B") to be nothing
    expect web_mime_types.parse_header("text/plain\u000C") to be nothing
    expect web_mime_types.parse_header("text/plain\u001F") to be nothing
    expect web_mime_types.parse_header("text/plain\u007F") to be nothing
    expect web_mime_types.parse_header("text/plain\u0080") to be nothing
    expect web_mime_types.parse_header("text/plain\u0085") to be nothing
    expect web_mime_types.parse_header("text/plain\u009F") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=utf-8\u0000") to be nothing
end

test "parse_header rejects unterminated quoted parameters"
    import web_mime_types
    expect web_mime_types.parse_header("text/plain; boundary=\"unterminated") to be nothing
    expect web_mime_types.parse_header("text/plain; boundary=\"escaped\\\"") to be nothing
end

test "parse_header accepts RFC token punctuation and tab OWS"
    import web_mime_types
    set vendor to web_mime_types.parse_header("Application/Vnd.Api+JSON")
    expect vendor.media_type to be "application/vnd.api+json"
    set tabbed to web_mime_types.parse_header("text/plain;\tcharset=\"UTF-8\"")
    expect tabbed.charset to be "utf-8"
    expect tabbed.parameters[0].name to be "charset"
    set punctuation to web_mime_types.parse_header("application/x_a.b-c+d; note=!#$%&'*+-.^_`|~09")
    expect punctuation.media_type to be "application/x_a.b-c+d"
    expect punctuation.parameters[0].value to be "!#$%&'*+-.^_`|~09"
end

test "parse_header rejects wildcards while parse_media_range accepts valid ranges"
    import web_mime_types
    expect web_mime_types.parse_header("text/*") to be nothing
    expect web_mime_types.parse_header("*/*") to be nothing
    expect web_mime_types.parse_header("*/json") to be nothing
    expect web_mime_types.parse_header("te*t/html") to be nothing
    expect web_mime_types.parse_header("text/ht*ml") to be nothing
    set any_type to web_mime_types.parse_media_range("*/*")
    expect any_type.media_type to be "*/*"
    expect any_type.type to be "*"
    expect any_type.subtype to be "*"
    set text_range to web_mime_types.parse_media_range("TEXT/*")
    expect text_range.media_type to be "text/*"
    expect text_range.charset to be "utf-8"
    expect web_mime_types.parse_media_range("*/json") to be nothing
    expect web_mime_types.parse_media_range("te*t/html") to be nothing
    expect web_mime_types.parse_media_range("text/ht*ml") to be nothing
end

test "parse_header rejects non-ASCII case folding attacks"
    import web_mime_types
    expect web_mime_types.parse_header("text/plain; char\u212Aet=utf-8") to be nothing
    expect web_mime_types.parse_header("text/pl\u212Ain") to be nothing
    expect web_mime_types.parse_header("t\u00E9xt/plain") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=utf\u00E98") to be nothing
    set legacy to web_mime_types.parse_header("text/plain; charset=ISO-8859-1")
    expect legacy.charset to be "iso-8859-1"
end

test "parse_header handles escaped quotes and empty parameter lists"
    import web_mime_types
    set quoted to web_mime_types.parse_header("text/plain; note=\"a;b\\\"c\"")
    expect quoted.parameters[0].value to be "a;b\"c"
    set trailing to web_mime_types.parse_header("text/plain;")
    expect trailing.media_type to be "text/plain"
    expect length(trailing.parameters) to be 0
    set doubled to web_mime_types.parse_header("text/plain;; ;format=flowed;")
    expect length(doubled.parameters) to be 1
    expect doubled.parameters[0].name to be "format"
end

test "parse_header rejects malformed parameter grammar and duplicates"
    import web_mime_types
    expect web_mime_types.parse_header("text/plain; charset=utf-8; charset=ascii") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=UTF-8; Charset=utf-8") to be nothing
    expect web_mime_types.parse_header("text/plain; format=flowed; format=fixed") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=\"utf 8\"") to be nothing
    expect web_mime_types.parse_header("text/plain; format=bad value") to be nothing
    expect web_mime_types.parse_header("text/plain; format=\"bad\"extra") to be nothing
    expect web_mime_types.parse_header("text/plain; bare; format=flowed") to be nothing
    expect web_mime_types.parse_header("text/plain; =bad") to be nothing
    expect web_mime_types.parse_header("text/plain; bad name=x") to be nothing
    expect web_mime_types.parse_header("text/plain; format=flowed; bare") to be nothing
    expect web_mime_types.parse_header("text/html; charset=utf-8; charset=bad value") to be nothing
    expect web_mime_types.parse_header("text/html; charset=\"utf-8\"junk") to be nothing
    expect web_mime_types.parse_header("text/plain; a=1; =bad") to be nothing
end

test "parse_header enforces parameter count boundaries"
    import web_mime_types
    set ok_params to "text/plain"
    set op_i to 0
    while op_i < 256
        set ok_params to ok_params + "; p" + to_text(op_i) + "=v"
        set op_i to op_i + 1
    end
    set ok_header to web_mime_types.parse_header(ok_params)
    expect ok_header.media_type to be "text/plain"
    expect length(ok_header.parameters) to be 256
    set too_many to ok_params + "; p256=v"
    expect web_mime_types.parse_header(too_many) to be nothing
end

test "parse_header enforces exact header byte boundaries"
    import web_mime_types
    set prefix to "text/plain; x="
    set exact_value to ""
    set ev_i to 0
    while ev_i < 8192 - 14
        set exact_value to exact_value + "a"
        set ev_i to ev_i + 1
    end
    set exact to prefix + exact_value
    expect length(bytes.from_text(exact)) to be 8192
    set exact_header to web_mime_types.parse_header(exact)
    expect exact_header.media_type to be "text/plain"
    expect exact_header.parameters[0].value to be exact_value
    expect web_mime_types.parse_header(exact + "a") to be nothing

    // Multi-byte input must be rejected without converting the whole string.
    set wide to "text/plain; x="
    set wd_i to 0
    while wd_i < 4090
        set wide to wide + "\u00E9"
        set wd_i to wd_i + 1
    end
    expect length(bytes.from_text(wide)) > 8192 to be yes
    expect web_mime_types.parse_header(wide) to be nothing
end

test "from_ext enforces exact byte boundaries including multi-byte input"
    import web_mime_types
    set exact_prefix to ""
    set ep_i to 0
    while ep_i < 4091
        set exact_prefix to exact_prefix + "a"
        set ep_i to ep_i + 1
    end
    set exact_path to exact_prefix + ".html"
    expect length(bytes.from_text(exact_path)) to be 4096
    expect web_mime_types.from_ext(exact_path) to be "text/html"
    expect web_mime_types.from_ext(exact_path + "a") to be nothing
    expect web_mime_types.normalize_ext(exact_path) to be "html"
    expect web_mime_types.normalize_ext(exact_path + "a") to be ""
    set wide_path to ""
    set wp_i to 0
    while wp_i < 2047
        set wide_path to wide_path + "\u00E9"
        set wp_i to wp_i + 1
    end
    set wide_path to wide_path + ".html"
    expect length(bytes.from_text(wide_path)) > 4096 to be yes
    expect web_mime_types.from_ext(wide_path) to be nothing
end

test "from_ext strips query and fragment in either order"
    import web_mime_types
    expect web_mime_types.from_ext("report.csv?download=1#section") to be "text/csv"
    expect web_mime_types.from_ext("report.csv#section?download=1") to be "text/csv"
    expect web_mime_types.from_ext("/srv/site/index.HTML") to be "text/html"
    expect web_mime_types.from_ext("file.") to be nothing
    expect web_mime_types.from_ext("?html") to be nothing
    expect web_mime_types.from_ext("MKV") to be "video/x-matroska"
end

test "from_ext rejects controls, NUL suffix smuggling, and non-ASCII"
    import web_mime_types
    expect web_mime_types.from_ext("image.png\u0000.html") to be nothing
    expect web_mime_types.from_ext("file.txt\r\nx.jpg") to be nothing
    expect web_mime_types.from_ext("file.html\u007F") to be nothing
    expect web_mime_types.from_ext("file.html\u0085") to be nothing
    expect web_mime_types.from_ext("m\u212Av") to be nothing
    expect web_mime_types.from_ext("f\u00E9.html") to be nothing
    expect web_mime_types.from_ext("photo.jpeg;x=1") to be nothing
end

test "from_ext enforces bounded input"
    import web_mime_types
    set huge_ext to ""
    set he_i to 0
    while he_i < 4100
        set huge_ext to huge_ext + "a"
        set he_i to he_i + 1
    end
    set huge_path to huge_ext + ".html"
    expect web_mime_types.from_ext(huge_path) to be nothing
end

test "charset handles malformed values and suffix media types"
    import web_mime_types
    expect web_mime_types.charset("application/vnd.custom+json") to be "utf-8"
    expect web_mime_types.charset("text/plain; charset=\"\"") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=\"\"") to be nothing
    expect web_mime_types.charset("text/plain; charset=\"ISO-8859-1\"") to be "iso-8859-1"
    expect web_mime_types.charset("text/plain; charset=\"bad") to be nothing
    expect web_mime_types.is_text("application/vnd.custom+xml") to be yes
    expect web_mime_types.is_text("application/vnd.custom+yaml") to be yes
    expect web_mime_types.is_text("application/octet-stream") to be no
end

test "parse_header returned parameters are independent defensive copies"
    import web_mime_types
    set first to web_mime_types.parse_header("text/plain; charset=utf-8; format=flowed")
    set second to web_mime_types.parse_header("text/plain; charset=utf-8; format=flowed")
    set view to first.parameters
    append("view", {name: "extra", value: "x"})
    expect length(view) to be 3
    expect length(first.parameters) to be 2
    set first.parameters to push(first.parameters, {name: "extra", value: "x"})
    expect length(first.parameters) to be 3
    expect length(second.parameters) to be 2
    expect second.parameters[0].name to be "charset"
    expect second.parameters[0].value to be "utf-8"
    expect first.charset to be "utf-8"
    expect second.charset to be "utf-8"
    expect length(second.parameters) to be 2
end

test "parse_header validates charset names strictly"
    import web_mime_types
    expect web_mime_types.parse_header("text/plain; charset=*") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=\"*\"") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=123") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=\"123\"") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=9utf-8") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=utf*8") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=+utf-8") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=!utf-8") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=utf/8") to be nothing
    expect web_mime_types.charset("text/plain; charset=*") to be nothing
    expect web_mime_types.charset("text/plain; charset=123") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=UTF-8").charset to be "utf-8"
    expect web_mime_types.parse_header("text/plain; charset=\"ISO-8859-1\"").charset to be "iso-8859-1"
    expect web_mime_types.parse_header("text/plain; charset=x-user_defined.1").charset to be "x-user_defined.1"
end

test "from_ext rejects embedded tab while trimming OWS edges"
    import web_mime_types
    expect web_mime_types.from_ext("file\t.html") to be nothing
    expect web_mime_types.from_ext("/srv/site/file\t.html") to be nothing
    expect web_mime_types.from_ext("file.html\t?download=1") to be nothing
    expect web_mime_types.from_ext("file.html#frag\tment") to be nothing
    expect web_mime_types.from_ext("\tfile.html\t") to be "text/html"
    expect web_mime_types.from_ext(" file.html ") to be "text/html"
    expect web_mime_types.normalize_ext("file\t.html") to be ""
    expect web_mime_types.normalize_ext("\tfile.html\t") to be "html"
end

test "parse_media_range rejects malformed parameters and duplicates"
    import web_mime_types
    expect web_mime_types.parse_media_range("text/*; charset=utf-8; charset=ascii") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=UTF-8; Charset=utf-8") to be nothing
    expect web_mime_types.parse_media_range("text/*; format=flowed; format=fixed") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=\"utf 8\"") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=\"\"") to be nothing
    expect web_mime_types.parse_media_range("text/*; format=\"bad\"extra") to be nothing
    expect web_mime_types.parse_media_range("text/*; format=bad value") to be nothing
    expect web_mime_types.parse_media_range("text/*; format=") to be nothing
    expect web_mime_types.parse_media_range("text/*; bare") to be nothing
    expect web_mime_types.parse_media_range("text/*; =bad") to be nothing
    expect web_mime_types.parse_media_range("text/*; bad name=x") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=\"unterminated") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=\"escaped\\\"") to be nothing
end

test "parse_media_range rejects controls non-ASCII and oversized input"
    import web_mime_types
    expect web_mime_types.parse_media_range("text/*\u0000") to be nothing
    expect web_mime_types.parse_media_range("text/*\r\nX-Injected: yes") to be nothing
    expect web_mime_types.parse_media_range("text/*\nX-Injected: yes") to be nothing
    expect web_mime_types.parse_media_range("text/*\u007F") to be nothing
    expect web_mime_types.parse_media_range("text/*\u0085") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=utf-8\u0000") to be nothing
    expect web_mime_types.parse_media_range("text / *") to be nothing
    expect web_mime_types.parse_media_range("text/*/extra") to be nothing
    expect web_mime_types.parse_media_range("t\u00E9xt/*") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=utf\u00E98") to be nothing
    expect web_mime_types.parse_media_range("text/*; char\u212Aet=utf-8") to be nothing
    expect web_mime_types.parse_media_range("text/pl\u212Ain*") to be nothing
    set huge_prefix to "text/*; x="
    set huge_value to ""
    set hv_i to 0
    while hv_i < 8192
        set huge_value to huge_value + "a"
        set hv_i to hv_i + 1
    end
    expect web_mime_types.parse_media_range(huge_prefix + huge_value) to be nothing
end

test "parse_media_range validates charsets with the same strict grammar"
    import web_mime_types
    expect web_mime_types.parse_media_range("text/*; charset=*") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=\"*\"") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=123") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=\"123\"") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=9utf-8") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=utf*8") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=+utf-8") to be nothing
    expect web_mime_types.parse_media_range("text/*; charset=UTF-8").charset to be "utf-8"
    expect web_mime_types.parse_media_range("text/*; charset=ISO-8859-1").charset to be "iso-8859-1"
    expect web_mime_types.parse_media_range("application/*; charset=utf8").charset to be "utf8"
    expect web_mime_types.parse_media_range("*/*").charset to be nothing
end

test "registry lookups stay isolated from caller mutations"
    import web_mime_types
    set baseline_media to web_mime_types.from_ext("html")
    set baseline_ext to web_mime_types.ext_for("text/html")
    set first to web_mime_types.parse_header("text/html; charset=utf-8; format=flowed")
    set view to first.parameters
    append("view", {name: "extra", value: "x"})
    set first_param to first.parameters[0]
    set first_param.value to "poison"
    set first_param.name to "poison"
    set first.media_type to "image/png"
    set first.charset to "evil"
    set first.parameters to []
    expect web_mime_types.from_ext("html") to be baseline_media
    expect web_mime_types.ext_for("text/html") to be baseline_ext
    expect web_mime_types.parse_header("text/html").media_type to be "text/html"
    expect web_mime_types.parse_header("text/html").charset to be "utf-8"
    expect length(web_mime_types.parse_header("text/html").parameters) to be 0
    set second to web_mime_types.parse_header("text/plain; charset=utf-8; format=flowed")
    expect second.media_type to be "text/plain"
    expect second.charset to be "utf-8"
    expect second.parameters[0].name to be "charset"
    expect second.parameters[0].value to be "utf-8"
    expect second.parameters[1].name to be "format"
    expect second.parameters[1].value to be "flowed"
    expect web_mime_types.is_text("text/html") to be yes
    expect web_mime_types.charset("text/html") to be "utf-8"
end
