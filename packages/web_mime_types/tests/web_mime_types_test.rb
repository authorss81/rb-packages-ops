test "from_ext resolves common extensions"
    import web_mime_types
    expect web_mime_types.from_ext("html") to be "text/html"
    expect web_mime_types.from_ext(".css") to be "text/css"
    expect web_mime_types.from_ext("JSON") to be "application/json"
    expect web_mime_types.from_ext("photo.jpeg") to be "image/jpeg"
    expect web_mime_types.from_ext("archive.tar.gz") to be "application/gzip"
    expect web_mime_types.from_ext("/tmp/report.PDF") to be "application/pdf"
    expect web_mime_types.from_ext("C:\\Users\\report.HTML") to be "text/html"
end

test "from_ext handles aliases and paths"
    import web_mime_types
    expect web_mime_types.from_ext("htm") to be "text/html"
    expect web_mime_types.from_ext("jpeg") to be "image/jpeg"
    expect web_mime_types.from_ext("jpe") to be "image/jpeg"
    expect web_mime_types.from_ext("tif") to be "image/tiff"
    expect web_mime_types.from_ext("yml") to be "application/yaml"
    expect web_mime_types.from_ext("mjs") to be "text/javascript"
    expect web_mime_types.from_ext("webmanifest") to be "application/manifest+json"
    expect web_mime_types.from_ext("file.name.html#fragment") to be "text/html"
    expect web_mime_types.from_ext("file.html?raw=1") to be "text/html"
end

test "from_ext returns nothing for unknown or empty input"
    import web_mime_types
    expect web_mime_types.from_ext("nope") to be nothing
    expect web_mime_types.from_ext("") to be nothing
    expect web_mime_types.from_ext("file.") to be nothing
    expect web_mime_types.from_ext(nothing) to be nothing
    expect web_mime_types.from_ext(42) to be nothing
end

test "ext_for resolves canonical extensions"
    import web_mime_types
    expect web_mime_types.ext_for("text/html") to be "html"
    expect web_mime_types.ext_for("TEXT/HTML; charset=utf-8") to be "html"
    expect web_mime_types.ext_for("image/jpeg") to be "jpg"
    expect web_mime_types.ext_for("application/json") to be "json"
    expect web_mime_types.ext_for("image/svg+xml") to be "svg"
    expect web_mime_types.ext_for("application/pdf") to be "pdf"
    expect web_mime_types.ext_for("video/mp4") to be "mp4"
    expect web_mime_types.ext_for("font/woff2") to be "woff2"
end

test "ext_for returns nothing for unknown or invalid media types"
    import web_mime_types
    expect web_mime_types.ext_for("application/x-unknown") to be nothing
    expect web_mime_types.ext_for("garbage") to be nothing
    expect web_mime_types.ext_for("") to be nothing
    expect web_mime_types.ext_for(nothing) to be nothing
    expect web_mime_types.ext_for(["text/html"]) to be nothing
end

test "parse_header splits media type and charset"
    import web_mime_types
    set header to web_mime_types.parse_header("text/html; charset=UTF-8")
    expect header.media_type to be "text/html"
    expect header.type to be "text"
    expect header.subtype to be "html"
    expect header.charset to be "utf-8"
    expect length(header.parameters) to be 1
    expect header.parameters[0].name to be "charset"
    expect header.parameters[0].value to be "UTF-8"
end

test "parse_header handles quoted parameter values"
    import web_mime_types
    set header to web_mime_types.parse_header("multipart/form-data; boundary=\"----WebKit;123\"; charset=\"utf-8\"")
    expect header.media_type to be "multipart/form-data"
    expect header.type to be "multipart"
    expect header.subtype to be "form-data"
    expect header.charset to be "utf-8"
    expect length(header.parameters) to be 2
    expect header.parameters[0].name to be "boundary"
    expect header.parameters[0].value to be "----WebKit;123"
    expect header.parameters[1].name to be "charset"
end

test "parse_header normalises case and whitespace"
    import web_mime_types
    set header to web_mime_types.parse_header("  Application/JSON ; Charset = \"UTF-8\" ")
    expect header.media_type to be "application/json"
    expect header.type to be "application"
    expect header.subtype to be "json"
    expect header.charset to be "utf-8"
    expect header.parameters[0].name to be "charset"
end

test "parse_header supplies default charsets"
    import web_mime_types
    set text_header to web_mime_types.parse_header("text/plain")
    expect text_header.charset to be "utf-8"
    set json_header to web_mime_types.parse_header("application/problem+json")
    expect json_header.charset to be "utf-8"
    set svg_header to web_mime_types.parse_header("image/svg+xml")
    expect svg_header.charset to be "utf-8"
    set binary_header to web_mime_types.parse_header("application/pdf")
    expect binary_header.charset to be nothing
end

test "parse_header rejects malformed input"
    import web_mime_types
    expect web_mime_types.parse_header("") to be nothing
    expect web_mime_types.parse_header("not a media type") to be nothing
    expect web_mime_types.parse_header("text/") to be nothing
    expect web_mime_types.parse_header("/html") to be nothing
    expect web_mime_types.parse_header("text/html/extra") to be nothing
    expect web_mime_types.parse_header(nothing) to be nothing
    expect web_mime_types.parse_header(42) to be nothing
end

test "parse_header ignores empty parameter segments but rejects nameless parameters"
    import web_mime_types
    set header to web_mime_types.parse_header("text/plain; ; charset=utf-8;")
    expect length(header.parameters) to be 1
    expect header.parameters[0].name to be "charset"
    expect header.charset to be "utf-8"
    expect web_mime_types.parse_header("text/plain; ; charset=utf-8; =bad") to be nothing
end

test "parse_header keeps parameters in order"
    import web_mime_types
    set header to web_mime_types.parse_header("text/plain; charset=utf-8; format=flowed")
    expect length(header.parameters) to be 2
    expect header.parameters[0].name to be "charset"
    expect header.parameters[0].value to be "utf-8"
    expect header.parameters[1].name to be "format"
    expect header.parameters[1].value to be "flowed"
    expect header.charset to be "utf-8"
end

test "parse_header rejects empty unquoted parameter values"
    import web_mime_types
    expect web_mime_types.parse_header("text/html; charset=") to be nothing
    expect web_mime_types.parse_header("text/plain; boundary=") to be nothing
    set header to web_mime_types.parse_header("text/plain; boundary=\"\"")
    expect header.parameters[0].value to be ""
end

test "parse_header validates quoted charset without trimming"
    import web_mime_types
    expect web_mime_types.parse_header("text/html; charset=\" \"") to be nothing
    expect web_mime_types.parse_header("text/html; charset=\" utf-8 \"") to be nothing
    expect web_mime_types.parse_header("text/html; charset=\"ut\\\"f-8\"") to be nothing
end

test "parse_header rejects malformed and duplicate parameters"
    import web_mime_types
    expect web_mime_types.parse_header("text/plain; charset=utf-8; charset=latin1") to be nothing
    expect web_mime_types.parse_header("text/plain; charset=\"utf-8") to be nothing
end

test "parse_header rejects oversized headers before conversion"
    import web_mime_types
    set huge to "a"
    set step to 0
    while step < 14
        set huge to huge + huge
        set step to step + 1
    end
    expect web_mime_types.parse_header("text/plain; x=" + huge) to be nothing
end

test "is_text recognises textual media types"
    import web_mime_types
    expect web_mime_types.is_text("text/html") to be yes
    expect web_mime_types.is_text("text/whatever") to be yes
    expect web_mime_types.is_text("application/json") to be yes
    expect web_mime_types.is_text("application/problem+json") to be yes
    expect web_mime_types.is_text("application/geo+json") to be yes
    expect web_mime_types.is_text("application/xhtml+xml") to be yes
    expect web_mime_types.is_text("image/svg+xml") to be yes
    expect web_mime_types.is_text("application/x-www-form-urlencoded") to be yes
end

test "is_text rejects binary and invalid media types"
    import web_mime_types
    expect web_mime_types.is_text("application/+json") to be no
    expect web_mime_types.is_text("application/+xml") to be no
    expect web_mime_types.is_text("application/+yaml") to be no
    expect web_mime_types.is_text("application/+toml") to be no
    expect web_mime_types.is_text("application/octet-stream") to be no
    expect web_mime_types.is_text("image/png") to be no
    expect web_mime_types.is_text("video/mp4") to be no
    expect web_mime_types.is_text("application/pdf") to be no
    expect web_mime_types.is_text("garbage") to be no
    expect web_mime_types.is_text("") to be no
    expect web_mime_types.is_text(nothing) to be no
    expect web_mime_types.is_text(42) to be no
end

test "charset returns explicit and default charsets"
    import web_mime_types
    expect web_mime_types.charset("text/html") to be "utf-8"
    expect web_mime_types.charset("text/plain; charset=ISO-8859-1") to be "iso-8859-1"
    expect web_mime_types.charset("text/plain; charset=\" utf-8 \"") to be nothing
    expect web_mime_types.charset("application/json") to be "utf-8"
    expect web_mime_types.charset("application/xml; charset=\"UTF-16\"") to be "utf-16"
    expect web_mime_types.charset("image/png") to be nothing
    expect web_mime_types.charset("nope") to be nothing
    expect web_mime_types.charset(nothing) to be nothing
end

test "registry covers archives, fonts, media, and documents"
    import web_mime_types
    expect web_mime_types.from_ext("zip") to be "application/zip"
    expect web_mime_types.from_ext("7z") to be "application/x-7z-compressed"
    expect web_mime_types.from_ext("epub") to be "application/epub+zip"
    expect web_mime_types.from_ext("woff2") to be "font/woff2"
    expect web_mime_types.from_ext("wasm") to be "application/wasm"
    expect web_mime_types.from_ext("avif") to be "image/avif"
    expect web_mime_types.from_ext("flac") to be "audio/flac"
    expect web_mime_types.from_ext("mkv") to be "video/x-matroska"
    expect web_mime_types.from_ext("docx") to be "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
end

test "extension and media type round trips"
    import web_mime_types
    expect web_mime_types.ext_for(web_mime_types.from_ext("webp")) to be "webp"
    expect web_mime_types.ext_for(web_mime_types.from_ext("csv")) to be "csv"
    expect web_mime_types.ext_for(web_mime_types.from_ext("pdf")) to be "pdf"
    expect web_mime_types.from_ext(web_mime_types.ext_for("application/pdf")) to be "application/pdf"
    expect web_mime_types.from_ext(web_mime_types.ext_for("video/mp4")) to be "video/mp4"
end

test "legacy and alias media types resolve"
    import web_mime_types
    expect web_mime_types.ext_for("application/javascript") to be "js"
    expect web_mime_types.ext_for("application/xhtml+xml") to be "xhtml"
    expect web_mime_types.ext_for("text/xml") to be "xml"
    expect web_mime_types.ext_for("application/vnd.api+json") to be "json"
    expect web_mime_types.is_text("application/ld+json") to be yes
    expect web_mime_types.charset("application/atom+xml") to be "utf-8"
end
