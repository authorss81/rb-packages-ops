test "mime_from_extension resolves common extensions"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("html") to be "text/html"
    expect web_mime_sniff.mime_from_extension(".css") to be "text/css"
    expect web_mime_sniff.mime_from_extension("JSON") to be "application/json"
    expect web_mime_sniff.mime_from_extension("photo.jpeg") to be "image/jpeg"
    expect web_mime_sniff.mime_from_extension("archive.tar.gz") to be "application/gzip"
    expect web_mime_sniff.mime_from_extension("/tmp/report.PDF") to be "application/pdf"
    expect web_mime_sniff.mime_from_extension("  .TXT  ") to be "text/plain"
end

test "mime_from_extension handles aliases and modern formats"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("htm") to be "text/html"
    expect web_mime_sniff.mime_from_extension("jpeg") to be "image/jpeg"
    expect web_mime_sniff.mime_from_extension("jpe") to be "image/jpeg"
    expect web_mime_sniff.mime_from_extension("tif") to be "image/tiff"
    expect web_mime_sniff.mime_from_extension("yml") to be "application/yaml"
    expect web_mime_sniff.mime_from_extension("mjs") to be "text/javascript"
    expect web_mime_sniff.mime_from_extension("cjs") to be "text/javascript"
    expect web_mime_sniff.mime_from_extension("webmanifest") to be "application/manifest+json"
    expect web_mime_sniff.mime_from_extension("svg") to be "image/svg+xml"
    expect web_mime_sniff.mime_from_extension("wasm") to be "application/wasm"
    expect web_mime_sniff.mime_from_extension("avif") to be "image/avif"
    expect web_mime_sniff.mime_from_extension("woff2") to be "font/woff2"
    expect web_mime_sniff.mime_from_extension("tgz") to be "application/gzip"
    expect web_mime_sniff.mime_from_extension("docx") to be "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
end

test "mime_from_extension handles paths, queries, and fragments"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("file.name.html#fragment") to be "text/html"
    expect web_mime_sniff.mime_from_extension("file.html?raw=1") to be "text/html"
    expect web_mime_sniff.mime_from_extension("https://example.com/a/b/photo.WEBP?size=2") to be "image/webp"
    expect web_mime_sniff.mime_from_extension("C:\\docs\\notes.MD") to be "text/markdown"
end

test "mime_from_extension returns nothing for unknown or invalid input"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("nope") to be nothing
    expect web_mime_sniff.mime_from_extension("") to be nothing
    expect web_mime_sniff.mime_from_extension("   ") to be nothing
    expect web_mime_sniff.mime_from_extension("file.") to be nothing
    expect web_mime_sniff.mime_from_extension(".bashrc") to be nothing
    expect web_mime_sniff.mime_from_extension(nothing) to be nothing
    expect web_mime_sniff.mime_from_extension(42) to be nothing
    expect web_mime_sniff.mime_from_extension([]) to be nothing
    expect web_mime_sniff.mime_from_extension({}) to be nothing
end

test "mime_from_extension ignores extensionless path segments"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("html") to be "text/html"
    expect web_mime_sniff.mime_from_extension(".html") to be "text/html"
    expect web_mime_sniff.mime_from_extension("/tmp/html") to be nothing
    expect web_mime_sniff.mime_from_extension("./json") to be nothing
    expect web_mime_sniff.mime_from_extension("https://example.com/json") to be nothing
    expect web_mime_sniff.mime_from_extension("https://example.com/css/") to be nothing
    expect web_mime_sniff.mime_from_extension("//cdn.example.com/js") to be nothing
    expect web_mime_sniff.mime_from_extension("C:\\docs\\html") to be nothing
    expect web_mime_sniff.mime_from_extension("C:/docs/html") to be nothing
    expect web_mime_sniff.mime_from_extension("/tmp/report.PDF") to be "application/pdf"
    expect web_mime_sniff.mime_from_extension("https://example.com/a/b/photo.WEBP?size=2") to be "image/webp"
end

test "mime_from_path resolves local, Windows, and URL paths"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_path("/srv/site/index.HTML") to be "text/html"
    expect web_mime_sniff.mime_from_path("./assets/app.min.JS") to be "text/javascript"
    expect web_mime_sniff.mime_from_path("C:\\Users\\me\\Report.DOCX") to be "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
    expect web_mime_sniff.mime_from_path("https://example.com/img/photo.PNG?x=1#top") to be "image/png"
    expect web_mime_sniff.mime_from_path("https://example.com/data/report.csv?download=yes") to be "text/csv"
    expect web_mime_sniff.mime_from_path("archive.tar.gz") to be "application/gzip"
    expect web_mime_sniff.mime_from_path("clip.m4v") to be "video/x-m4v"
end

test "mime_from_path returns nothing when there is no usable extension"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_path("/srv/site/index") to be nothing
    expect web_mime_sniff.mime_from_path("/srv/site/") to be nothing
    expect web_mime_sniff.mime_from_path("./dir.with.dot/file") to be nothing
    expect web_mime_sniff.mime_from_path(".gitignore") to be nothing
    expect web_mime_sniff.mime_from_path("file.") to be nothing
    expect web_mime_sniff.mime_from_path(".") to be nothing
    expect web_mime_sniff.mime_from_path("..") to be nothing
    expect web_mime_sniff.mime_from_path("") to be nothing
    expect web_mime_sniff.mime_from_path(nothing) to be nothing
    expect web_mime_sniff.mime_from_path(42) to be nothing
    expect web_mime_sniff.mime_from_path([]) to be nothing
end

test "extension_from_mime resolves canonical extensions"
    import web_mime_sniff
    expect web_mime_sniff.extension_from_mime("text/html") to be "html"
    expect web_mime_sniff.extension_from_mime("TEXT/HTML; charset=utf-8") to be "html"
    expect web_mime_sniff.extension_from_mime("image/jpeg") to be "jpg"
    expect web_mime_sniff.extension_from_mime("application/json") to be "json"
    expect web_mime_sniff.extension_from_mime("image/svg+xml") to be "svg"
    expect web_mime_sniff.extension_from_mime("application/pdf") to be "pdf"
    expect web_mime_sniff.extension_from_mime("application/gzip") to be "gz"
    expect web_mime_sniff.extension_from_mime("application/x-tar") to be "tar"
    expect web_mime_sniff.extension_from_mime("text/plain") to be "txt"
end

test "extension_from_mime handles parameters, whitespace, and structured suffixes"
    import web_mime_sniff
    expect web_mime_sniff.extension_from_mime("  Application/JSON ; charset=UTF-8 ") to be "json"
    expect web_mime_sniff.extension_from_mime("text/html; charset=\"utf-8\"") to be "html"
    expect web_mime_sniff.extension_from_mime("multipart/form-data; boundary=\"a;b\"") to be nothing
    expect web_mime_sniff.extension_from_mime("application/problem+json") to be "json"
    expect web_mime_sniff.extension_from_mime("application/geo+xml") to be "xml"
    expect web_mime_sniff.extension_from_mime("application/custom+yaml") to be "yaml"
    expect web_mime_sniff.extension_from_mime("application/custom+toml") to be "toml"
end

test "extension_from_mime returns nothing for unknown or invalid input"
    import web_mime_sniff
    expect web_mime_sniff.extension_from_mime("application/x-unknown") to be nothing
    expect web_mime_sniff.extension_from_mime("garbage") to be nothing
    expect web_mime_sniff.extension_from_mime("text/") to be nothing
    expect web_mime_sniff.extension_from_mime("/html") to be nothing
    expect web_mime_sniff.extension_from_mime("text/html/extra") to be nothing
    expect web_mime_sniff.extension_from_mime("text/plain text") to be nothing
    expect web_mime_sniff.extension_from_mime("") to be nothing
    expect web_mime_sniff.extension_from_mime(nothing) to be nothing
    expect web_mime_sniff.extension_from_mime(42) to be nothing
    expect web_mime_sniff.extension_from_mime([]) to be nothing
end

test "is_text_mime recognises textual media types"
    import web_mime_sniff
    expect web_mime_sniff.is_text_mime("text/html") to be yes
    expect web_mime_sniff.is_text_mime("text/whatever") to be yes
    expect web_mime_sniff.is_text_mime("TEXT/PLAIN; charset=utf-8") to be yes
    expect web_mime_sniff.is_text_mime("application/json") to be yes
    expect web_mime_sniff.is_text_mime("application/problem+json") to be yes
    expect web_mime_sniff.is_text_mime("application/geo+xml") to be yes
    expect web_mime_sniff.is_text_mime("application/xhtml+xml") to be yes
    expect web_mime_sniff.is_text_mime("image/svg+xml") to be yes
    expect web_mime_sniff.is_text_mime("application/x-www-form-urlencoded") to be yes
    expect web_mime_sniff.is_text_mime("application/x-ndjson") to be yes
    expect web_mime_sniff.is_text_mime("application/yaml") to be yes
    expect web_mime_sniff.is_text_mime("text/x-python") to be yes
end

test "is_text_mime rejects binary, malformed, and non-text values"
    import web_mime_sniff
    expect web_mime_sniff.is_text_mime("application/octet-stream") to be no
    expect web_mime_sniff.is_text_mime("image/png") to be no
    expect web_mime_sniff.is_text_mime("video/mp4") to be no
    expect web_mime_sniff.is_text_mime("audio/mpeg") to be no
    expect web_mime_sniff.is_text_mime("application/pdf") to be no
    expect web_mime_sniff.is_text_mime("application/zip") to be no
    expect web_mime_sniff.is_text_mime("garbage") to be no
    expect web_mime_sniff.is_text_mime("html") to be no
    expect web_mime_sniff.is_text_mime("text/") to be no
    expect web_mime_sniff.is_text_mime("") to be no
    expect web_mime_sniff.is_text_mime(nothing) to be no
    expect web_mime_sniff.is_text_mime(42) to be no
    expect web_mime_sniff.is_text_mime([]) to be no
end

test "extension and media type round trips"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension(web_mime_sniff.extension_from_mime("image/webp")) to be "image/webp"
    expect web_mime_sniff.mime_from_extension(web_mime_sniff.extension_from_mime("text/csv")) to be "text/csv"
    expect web_mime_sniff.mime_from_extension(web_mime_sniff.extension_from_mime("application/pdf")) to be "application/pdf"
    expect web_mime_sniff.mime_from_extension(web_mime_sniff.extension_from_mime("video/mp4")) to be "video/mp4"
    expect web_mime_sniff.mime_from_extension(web_mime_sniff.extension_from_mime("font/woff2")) to be "font/woff2"
end

test "URL authority is not treated as a filename"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("https://example.zip") to be nothing
    expect web_mime_sniff.mime_from_extension("https://cdn.js") to be nothing
    expect web_mime_sniff.mime_from_path("https://example.com") to be nothing
    expect web_mime_sniff.mime_from_path("https://example.com/") to be nothing
    expect web_mime_sniff.mime_from_path("https://example.com?q=1") to be nothing
    expect web_mime_sniff.mime_from_path("https://") to be nothing
    expect web_mime_sniff.mime_from_extension("https://") to be nothing
    expect web_mime_sniff.mime_from_path("https://example.com/data/archive.zip") to be "application/zip"
    expect web_mime_sniff.mime_from_path("https://user:pass@example.com:8443/files/report.pdf") to be "application/pdf"
    expect web_mime_sniff.mime_from_path("//example.html") to be nothing
    expect web_mime_sniff.mime_from_path("//example.zip") to be nothing
    expect web_mime_sniff.mime_from_extension("//example.html") to be nothing
    expect web_mime_sniff.mime_from_extension("//cdn.js") to be nothing
    expect web_mime_sniff.mime_from_extension("//example.com") to be nothing
    expect web_mime_sniff.mime_from_extension("//example.com/") to be nothing
    expect web_mime_sniff.mime_from_extension("//") to be nothing
    expect web_mime_sniff.mime_from_path("//") to be nothing
    expect web_mime_sniff.mime_from_path("//example.com/data/archive.zip") to be "application/zip"
    expect web_mime_sniff.mime_from_extension("//cdn.example.com/assets/app.js") to be "text/javascript"
end

test "URL path parameters are ignored"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_path("/download/report.pdf;jsessionid=ABC") to be "application/pdf"
    expect web_mime_sniff.mime_from_extension("report.PDF;jsessionid=ABC") to be "application/pdf"
    expect web_mime_sniff.mime_from_path("/files;matrix=1/data.csv") to be "text/csv"
    expect web_mime_sniff.mime_from_extension("notes.txt;preview=1") to be "text/plain"
    expect web_mime_sniff.mime_from_path("https://example.com/a/report.pdf;jsessionid=ABC?x=1") to be "application/pdf"
    expect web_mime_sniff.mime_from_extension("semi;colon.txt") to be "text/plain"
end

test "canonical media types round trip for yaml, toml, and rtf"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("yaml") to be "application/yaml"
    expect web_mime_sniff.mime_from_extension("yml") to be "application/yaml"
    expect web_mime_sniff.mime_from_extension("toml") to be "application/toml"
    expect web_mime_sniff.mime_from_extension("rtf") to be "application/rtf"
    expect web_mime_sniff.extension_from_mime("application/yaml") to be "yaml"
    expect web_mime_sniff.extension_from_mime("application/toml") to be "toml"
    expect web_mime_sniff.extension_from_mime("application/rtf") to be "rtf"
    expect web_mime_sniff.mime_from_extension(web_mime_sniff.extension_from_mime("application/yaml")) to be "application/yaml"
    expect web_mime_sniff.mime_from_extension(web_mime_sniff.extension_from_mime("application/toml")) to be "application/toml"
    expect web_mime_sniff.mime_from_extension(web_mime_sniff.extension_from_mime("application/rtf")) to be "application/rtf"
end

test "malformed and wildcard media types are rejected"
    import web_mime_sniff
    expect web_mime_sniff.is_text_mime("application/*+json") to be no
    expect web_mime_sniff.is_text_mime("application/*+xml") to be no
    expect web_mime_sniff.is_text_mime("text/*") to be no
    expect web_mime_sniff.extension_from_mime("application/*+json") to be nothing
    expect web_mime_sniff.extension_from_mime("text/*") to be nothing
    expect web_mime_sniff.extension_from_mime("text / html") to be nothing
    expect web_mime_sniff.is_text_mime("text / html") to be no
    expect web_mime_sniff.extension_from_mime("text/ html") to be nothing
    expect web_mime_sniff.extension_from_mime("text/\thtml") to be nothing
    expect web_mime_sniff.extension_from_mime("text/html ") to be "html"
    expect web_mime_sniff.extension_from_mime("application/+json") to be nothing
    expect web_mime_sniff.extension_from_mime("application/++json") to be nothing
    expect web_mime_sniff.extension_from_mime("text/+xml") to be nothing
    expect web_mime_sniff.extension_from_mime("application/+json; charset=utf-8") to be nothing
    expect web_mime_sniff.is_text_mime("application/+json") to be no
    expect web_mime_sniff.is_text_mime("application/++json") to be no
    expect web_mime_sniff.is_text_mime("text/+xml") to be no
    expect web_mime_sniff.is_text_mime("application/+json; charset=utf-8") to be no
end

test "quoted semicolons in parameters are preserved"
    import web_mime_sniff
    expect web_mime_sniff.extension_from_mime("text/html; note=\"a;b\"") to be "html"
    expect web_mime_sniff.is_text_mime("text/html; note=\"a;b\"") to be yes
    expect web_mime_sniff.extension_from_mime("image/png; note=\"a;b\"") to be "png"
    expect web_mime_sniff.is_text_mime("image/png; note=\"a;b\"") to be no
    expect web_mime_sniff.extension_from_mime("text/html; note=\"a;b\"; charset=utf-8") to be "html"
end

test "mime_from_extension handles hidden names, repeated dots, and mixed case"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("file..txt") to be "text/plain"
    expect web_mime_sniff.mime_from_extension(".hidden.txt") to be "text/plain"
    expect web_mime_sniff.mime_from_extension("UPPER.HTML") to be "text/html"
    expect web_mime_sniff.mime_from_extension("file.tar.bz2") to be "application/x-bzip2"
    expect web_mime_sniff.mime_from_extension("file.tar.xz") to be "application/x-xz"
    expect web_mime_sniff.mime_from_extension("file.7z") to be "application/x-7z-compressed"
    expect web_mime_sniff.mime_from_extension("file.webmanifest") to be "application/manifest+json"
    expect web_mime_sniff.mime_from_extension("file.txt/") to be nothing
    expect web_mime_sniff.mime_from_extension("file.txt/extra") to be nothing
end

test "mime_from_path handles Windows separators, hidden files, and parameter placement"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_path("C:\\Users\\me\\file.TXT") to be "text/plain"
    expect web_mime_sniff.mime_from_path("C:\\Users\\me\\file") to be nothing
    expect web_mime_sniff.mime_from_path("C:\\Users\\me\\.bashrc") to be nothing
    expect web_mime_sniff.mime_from_path("/tmp/.env") to be nothing
    expect web_mime_sniff.mime_from_path("file..txt") to be "text/plain"
    expect web_mime_sniff.mime_from_path("file.txt?x=1") to be "text/plain"
    expect web_mime_sniff.mime_from_path("file.txt#frag") to be "text/plain"
    expect web_mime_sniff.mime_from_path("file.txt;v=1") to be "text/plain"
    expect web_mime_sniff.mime_from_path("file;v=1.txt") to be nothing
end

test "extension_from_mime covers structured types and canonical office formats"
    import web_mime_sniff
    expect web_mime_sniff.extension_from_mime("application/vnd.openxmlformats-officedocument.wordprocessingml.document") to be "docx"
    expect web_mime_sniff.extension_from_mime("application/vnd.openxmlformats-officedocument.spreadsheetml.sheet") to be "xlsx"
    expect web_mime_sniff.extension_from_mime("application/ld+json") to be "jsonld"
    expect web_mime_sniff.extension_from_mime("application/manifest+json") to be "webmanifest"
    expect web_mime_sniff.extension_from_mime("application/vnd.api+json") to be "json"
    expect web_mime_sniff.extension_from_mime("application/geo+json") to be "geojson"
    expect web_mime_sniff.extension_from_mime("application/x-ipynb+json") to be "ipynb"
    expect web_mime_sniff.extension_from_mime("application/vnd.google-earth.kml+xml") to be "kml"
    expect web_mime_sniff.extension_from_mime("application/epub+zip") to be "epub"
    expect web_mime_sniff.extension_from_mime("application/octet-stream") to be "bin"
    expect web_mime_sniff.extension_from_mime("TEXT/PLAIN; CHARSET=UTF-8") to be "txt"
    expect web_mime_sniff.extension_from_mime("text/html;charset=utf-8") to be "html"
    expect web_mime_sniff.extension_from_mime("text/html ;charset=utf-8") to be "html"
    expect web_mime_sniff.extension_from_mime(" application/json ") to be "json"
end

test "is_text_mime covers source, feed, and structured suffix families"
    import web_mime_sniff
    expect web_mime_sniff.is_text_mime("application/javascript") to be yes
    expect web_mime_sniff.is_text_mime("application/x-yaml") to be yes
    expect web_mime_sniff.is_text_mime("application/toml") to be yes
    expect web_mime_sniff.is_text_mime("application/rtf") to be yes
    expect web_mime_sniff.is_text_mime("text/rtf") to be yes
    expect web_mime_sniff.is_text_mime("application/x-sh") to be yes
    expect web_mime_sniff.is_text_mime("application/x-tex") to be yes
    expect web_mime_sniff.is_text_mime("application/atom+xml") to be yes
    expect web_mime_sniff.is_text_mime("application/manifest+json") to be yes
    expect web_mime_sniff.is_text_mime("application/x-ipynb+json") to be yes
    expect web_mime_sniff.is_text_mime("application/x-www-form-urlencoded; charset=utf-8") to be yes
    expect web_mime_sniff.is_text_mime("multipart/form-data; boundary=abc") to be no
    expect web_mime_sniff.is_text_mime("application/octet-stream; charset=utf-8") to be no
end

test "path parameters on extensionless names do not crash"
    import web_mime_sniff
    expect web_mime_sniff.mime_from_extension("file;v=1") to be nothing
    expect web_mime_sniff.mime_from_path("/download;jsessionid=ABC") to be nothing
    expect web_mime_sniff.mime_from_extension("https://example.com/download;jsessionid=ABC") to be nothing
    expect web_mime_sniff.mime_from_path("https://example.com/download;jsessionid=ABC?x=1") to be nothing
    expect web_mime_sniff.mime_from_extension("data:text/plain;base64,SGVsbG8=") to be nothing
    expect web_mime_sniff.mime_from_extension(";") to be nothing
    expect web_mime_sniff.mime_from_path(";") to be nothing
    expect web_mime_sniff.mime_from_path("file;v=1") to be nothing
    expect web_mime_sniff.mime_from_extension("file;") to be nothing
    expect web_mime_sniff.mime_from_path("//example.com/download;jsessionid=ABC") to be nothing
    expect web_mime_sniff.mime_from_extension("file.txt;v=1") to be "text/plain"
    expect web_mime_sniff.mime_from_extension("semi;colon.txt") to be "text/plain"
    expect web_mime_sniff.mime_from_extension("file;v=1.txt") to be nothing
end
