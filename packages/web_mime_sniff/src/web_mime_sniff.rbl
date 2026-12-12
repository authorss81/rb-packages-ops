// web_mime_sniff - pure Redblue MIME type detection from extensions and paths.
//
// The registry follows the public mime-db dataset (MIT), Python's mimetypes
// module (PSF-2.0), Go's net/http/mime package (BSD-3-Clause), and the
// jshttp/mime-types package (MIT). The implementation is original pure Redblue.
//
// Every non-parameter local carries the module prefix `wms_` because Redblue
// assignment searches live scopes for an existing binding before creating one.
module web_mime_sniff
    set MEDIA_TYPES to [
        {media_type: "text/html", ext: "html"},
        {media_type: "text/plain", ext: "txt"},
        {media_type: "text/css", ext: "css"},
        {media_type: "text/csv", ext: "csv"},
        {media_type: "text/tab-separated-values", ext: "tsv"},
        {media_type: "text/javascript", ext: "js"},
        {media_type: "text/markdown", ext: "md"},
        {media_type: "text/calendar", ext: "ics"},
        {media_type: "text/vcard", ext: "vcf"},
        {media_type: "application/rtf", ext: "rtf"},
        {media_type: "text/rtf", ext: "rtf"},
        {media_type: "text/x-shellscript", ext: "sh"},
        {media_type: "text/x-c", ext: "c"},
        {media_type: "text/x-c++", ext: "cpp"},
        {media_type: "text/x-python", ext: "py"},
        {media_type: "text/x-ruby", ext: "rb"},
        {media_type: "text/x-java-source", ext: "java"},
        {media_type: "text/x-perl", ext: "pl"},
        {media_type: "text/x-php", ext: "php"},
        {media_type: "text/x-go", ext: "go"},
        {media_type: "text/x-rust", ext: "rs"},
        {media_type: "text/x-lua", ext: "lua"},
        {media_type: "application/yaml", ext: "yaml"},
        {media_type: "text/x-yaml", ext: "yaml"},
        {media_type: "application/toml", ext: "toml"},
        {media_type: "text/x-toml", ext: "toml"},
        {media_type: "text/x-ini", ext: "ini"},
        {media_type: "text/x-diff", ext: "diff"},
        {media_type: "text/x-patch", ext: "patch"},
        {media_type: "text/x-tex", ext: "tex"},
        {media_type: "text/x-rst", ext: "rst"},
        {media_type: "text/x-vcard", ext: "vcf"},
        {media_type: "application/json", ext: "json"},
        {media_type: "application/ld+json", ext: "jsonld"},
        {media_type: "application/xml", ext: "xml"},
        {media_type: "text/xml", ext: "xml"},
        {media_type: "application/xhtml+xml", ext: "xhtml"},
        {media_type: "application/javascript", ext: "js"},
        {media_type: "application/ecmascript", ext: "es"},
        {media_type: "application/pdf", ext: "pdf"},
        {media_type: "application/zip", ext: "zip"},
        {media_type: "application/gzip", ext: "gz"},
        {media_type: "application/x-tar", ext: "tar"},
        {media_type: "application/x-7z-compressed", ext: "7z"},
        {media_type: "application/x-rar-compressed", ext: "rar"},
        {media_type: "application/vnd.rar", ext: "rar"},
        {media_type: "application/x-bzip2", ext: "bz2"},
        {media_type: "application/x-xz", ext: "xz"},
        {media_type: "application/zstd", ext: "zst"},
        {media_type: "application/x-lzma", ext: "lzma"},
        {media_type: "application/x-compress", ext: "z"},
        {media_type: "application/wasm", ext: "wasm"},
        {media_type: "application/octet-stream", ext: "bin"},
        {media_type: "application/msword", ext: "doc"},
        {media_type: "application/vnd.openxmlformats-officedocument.wordprocessingml.document", ext: "docx"},
        {media_type: "application/vnd.ms-excel", ext: "xls"},
        {media_type: "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet", ext: "xlsx"},
        {media_type: "application/vnd.ms-powerpoint", ext: "ppt"},
        {media_type: "application/vnd.openxmlformats-officedocument.presentationml.presentation", ext: "pptx"},
        {media_type: "application/vnd.oasis.opendocument.text", ext: "odt"},
        {media_type: "application/vnd.oasis.opendocument.spreadsheet", ext: "ods"},
        {media_type: "application/vnd.oasis.opendocument.presentation", ext: "odp"},
        {media_type: "application/vnd.oasis.opendocument.graphics", ext: "odg"},
        {media_type: "application/epub+zip", ext: "epub"},
        {media_type: "application/graphql", ext: "graphql"},
        {media_type: "application/x-yaml", ext: "yaml"},
        {media_type: "application/sql", ext: "sql"},
        {media_type: "application/atom+xml", ext: "atom"},
        {media_type: "application/rss+xml", ext: "rss"},
        {media_type: "application/manifest+json", ext: "webmanifest"},
        {media_type: "application/vnd.api+json", ext: "json"},
        {media_type: "application/geo+json", ext: "geojson"},
        {media_type: "application/topo+json", ext: "topojson"},
        {media_type: "application/x-ndjson", ext: "ndjson"},
        {media_type: "application/x-httpd-php", ext: "php"},
        {media_type: "application/x-shockwave-flash", ext: "swf"},
        {media_type: "application/java-archive", ext: "jar"},
        {media_type: "application/vnd.android.package-archive", ext: "apk"},
        {media_type: "application/x-msdownload", ext: "exe"},
        {media_type: "application/x-iso9660-image", ext: "iso"},
        {media_type: "application/x-apple-diskimage", ext: "dmg"},
        {media_type: "application/vnd.microsoft.portable-executable", ext: "exe"},
        {media_type: "application/x-msi", ext: "msi"},
        {media_type: "application/x-debian-package", ext: "deb"},
        {media_type: "application/x-rpm", ext: "rpm"},
        {media_type: "application/vnd.apple.installer+xml", ext: "mpkg"},
        {media_type: "application/x-httpd-php-source", ext: "phps"},
        {media_type: "application/x-latex", ext: "latex"},
        {media_type: "application/x-tex", ext: "tex"},
        {media_type: "application/x-sh", ext: "sh"},
        {media_type: "application/x-csh", ext: "csh"},
        {media_type: "application/x-perl", ext: "pl"},
        {media_type: "application/x-python", ext: "py"},
        {media_type: "application/x-ruby", ext: "rb"},
        {media_type: "application/x-javascript", ext: "js"},
        {media_type: "application/x-www-form-urlencoded", ext: "form"},
        {media_type: "application/x-ipynb+json", ext: "ipynb"},
        {media_type: "application/vnd.google-earth.kml+xml", ext: "kml"},
        {media_type: "application/vnd.google-earth.kmz", ext: "kmz"},
        {media_type: "font/woff", ext: "woff"},
        {media_type: "font/woff2", ext: "woff2"},
        {media_type: "font/ttf", ext: "ttf"},
        {media_type: "font/otf", ext: "otf"},
        {media_type: "application/vnd.ms-fontobject", ext: "eot"},
        {media_type: "application/font-sfnt", ext: "sfnt"},
        {media_type: "image/png", ext: "png"},
        {media_type: "image/jpeg", ext: "jpg"},
        {media_type: "image/gif", ext: "gif"},
        {media_type: "image/webp", ext: "webp"},
        {media_type: "image/svg+xml", ext: "svg"},
        {media_type: "image/bmp", ext: "bmp"},
        {media_type: "image/tiff", ext: "tiff"},
        {media_type: "image/x-icon", ext: "ico"},
        {media_type: "image/vnd.microsoft.icon", ext: "ico"},
        {media_type: "image/avif", ext: "avif"},
        {media_type: "image/heic", ext: "heic"},
        {media_type: "image/heif", ext: "heif"},
        {media_type: "image/apng", ext: "apng"},
        {media_type: "image/jxl", ext: "jxl"},
        {media_type: "image/psd", ext: "psd"},
        {media_type: "image/x-xcf", ext: "xcf"},
        {media_type: "audio/mpeg", ext: "mp3"},
        {media_type: "audio/ogg", ext: "ogg"},
        {media_type: "audio/wav", ext: "wav"},
        {media_type: "audio/webm", ext: "weba"},
        {media_type: "audio/aac", ext: "aac"},
        {media_type: "audio/flac", ext: "flac"},
        {media_type: "audio/mp4", ext: "m4a"},
        {media_type: "audio/midi", ext: "mid"},
        {media_type: "audio/opus", ext: "opus"},
        {media_type: "audio/x-ms-wma", ext: "wma"},
        {media_type: "audio/x-aiff", ext: "aiff"},
        {media_type: "video/mp4", ext: "mp4"},
        {media_type: "video/webm", ext: "webm"},
        {media_type: "video/ogg", ext: "ogv"},
        {media_type: "video/mpeg", ext: "mpeg"},
        {media_type: "video/quicktime", ext: "mov"},
        {media_type: "video/x-msvideo", ext: "avi"},
        {media_type: "video/x-matroska", ext: "mkv"},
        {media_type: "video/3gpp", ext: "3gp"},
        {media_type: "video/x-flv", ext: "flv"},
        {media_type: "video/mp2t", ext: "ts"},
        {media_type: "video/x-ms-wmv", ext: "wmv"},
        {media_type: "video/x-m4v", ext: "m4v"},
        {media_type: "application/vnd.apple.mpegurl", ext: "m3u8"},
        {media_type: "application/x-mpegurl", ext: "m3u8"},
        {media_type: "text/html", ext: "htm"},
        {media_type: "text/plain", ext: "text"},
        {media_type: "text/plain", ext: "log"},
        {media_type: "text/plain", ext: "conf"},
        {media_type: "text/plain", ext: "cfg"},
        {media_type: "text/plain", ext: "properties"},
        {media_type: "text/plain", ext: "env"},
        {media_type: "image/jpeg", ext: "jpeg"},
        {media_type: "image/jpeg", ext: "jpe"},
        {media_type: "image/tiff", ext: "tif"},
        {media_type: "application/yaml", ext: "yml"},
        {media_type: "text/javascript", ext: "mjs"},
        {media_type: "text/javascript", ext: "cjs"},
        {media_type: "text/markdown", ext: "markdown"},
        {media_type: "application/json", ext: "map"},
        {media_type: "text/x-c", ext: "h"},
        {media_type: "text/x-c++", ext: "hpp"},
        {media_type: "text/x-c++", ext: "cc"},
        {media_type: "text/x-c++", ext: "cxx"},
        {media_type: "text/x-c", ext: "hh"},
        {media_type: "application/x-httpd-php", ext: "phtml"},
        {media_type: "video/mpeg", ext: "mpg"},
        {media_type: "audio/wav", ext: "wave"},
        {media_type: "audio/midi", ext: "midi"},
        {media_type: "image/x-icon", ext: "cur"},
        {media_type: "application/x-font-woff", ext: "woff"},
        {media_type: "application/font-woff", ext: "woff"},
        {media_type: "application/font-woff2", ext: "woff2"},
        {media_type: "application/x-font-ttf", ext: "ttf"},
        {media_type: "application/x-font-otf", ext: "otf"},
        {media_type: "application/x-font-truetype", ext: "ttf"},
        {media_type: "application/x-font-opentype", ext: "otf"},
        {media_type: "application/vnd.ms-opentype", ext: "otf"},
        {media_type: "application/x-rar", ext: "rar"},
        {media_type: "application/x-zip-compressed", ext: "zip"},
        {media_type: "application/x-gzip", ext: "gz"},
        {media_type: "application/x-bzip", ext: "bz"},
        {media_type: "application/gzip", ext: "tgz"},
        {media_type: "application/x-compressed-tar", ext: "tgz"},
        {media_type: "application/x-gtar", ext: "gtar"},
        {media_type: "application/x-ustar", ext: "ustar"},
        {media_type: "image/jpeg", ext: "jfif"},
        {media_type: "image/jpeg", ext: "pjpeg"},
        {media_type: "image/jpeg", ext: "pjp"},
        {media_type: "image/svg+xml", ext: "svgz"},
        {media_type: "audio/ogg", ext: "oga"},
        {media_type: "audio/ogg", ext: "spx"},
        {media_type: "application/ogg", ext: "ogx"},
        {media_type: "audio/mp4", ext: "m4p"},
        {media_type: "audio/x-mpegurl", ext: "m3u"},
        {media_type: "video/quicktime", ext: "qt"},
        {media_type: "video/3gpp2", ext: "3g2"},
        {media_type: "video/mpeg", ext: "mpe"},
        {media_type: "video/mpeg", ext: "m1v"},
        {media_type: "video/mpeg", ext: "m2v"},
        {media_type: "application/java-archive", ext: "war"},
        {media_type: "application/java-archive", ext: "ear"},
        {media_type: "application/postscript", ext: "ps"},
        {media_type: "application/postscript", ext: "eps"},
        {media_type: "application/postscript", ext: "ai"},
        {media_type: "application/x-dvi", ext: "dvi"},
        {media_type: "application/x-httpd-php", ext: "php3"},
        {media_type: "application/x-httpd-php", ext: "php4"},
        {media_type: "application/x-httpd-php", ext: "php5"},
        {media_type: "text/x-csharp", ext: "cs"},
        {media_type: "text/x-vb", ext: "vb"},
        {media_type: "text/x-swift", ext: "swift"},
        {media_type: "text/x-kotlin", ext: "kt"},
        {media_type: "text/x-kotlin", ext: "kts"},
        {media_type: "text/x-scala", ext: "scala"},
        {media_type: "text/x-clojure", ext: "clj"},
        {media_type: "text/x-clojure", ext: "cljs"},
        {media_type: "text/x-clojure", ext: "cljc"},
        {media_type: "text/x-clojure", ext: "edn"},
        {media_type: "text/x-haskell", ext: "hs"},
        {media_type: "text/x-erlang", ext: "erl"},
        {media_type: "text/x-erlang", ext: "hrl"},
        {media_type: "text/x-elixir", ext: "ex"},
        {media_type: "text/x-elixir", ext: "exs"},
        {media_type: "text/x-julia", ext: "jl"},
        {media_type: "text/x-r", ext: "r"},
        {media_type: "text/x-dart", ext: "dart"},
        {media_type: "text/x-groovy", ext: "groovy"},
        {media_type: "text/x-zig", ext: "zig"},
        {media_type: "text/x-nim", ext: "nim"},
        {media_type: "text/x-lisp", ext: "lisp"},
        {media_type: "text/x-lisp", ext: "lsp"},
        {media_type: "text/x-scheme", ext: "scm"},
        {media_type: "text/x-scheme", ext: "ss"},
        {media_type: "text/x-fortran", ext: "f"},
        {media_type: "text/x-fortran", ext: "f90"},
        {media_type: "text/x-fortran", ext: "f95"},
        {media_type: "text/x-fortran", ext: "f03"},
        {media_type: "text/x-fortran", ext: "f08"},
        {media_type: "text/x-fortran", ext: "for"},
        {media_type: "text/x-pascal", ext: "pas"},
        {media_type: "text/x-asm", ext: "asm"},
        {media_type: "text/x-asm", ext: "s"},
        {media_type: "text/x-vbscript", ext: "vbs"},
        {media_type: "text/x-batch", ext: "bat"},
        {media_type: "text/x-batch", ext: "cmd"},
        {media_type: "text/x-powershell", ext: "ps1"},
        {media_type: "text/x-powershell", ext: "psm1"},
        {media_type: "text/x-powershell", ext: "psd1"},
        {media_type: "text/x-solidity", ext: "sol"},
        {media_type: "text/x-proto", ext: "proto"},
        {media_type: "text/x-thrift", ext: "thrift"},
        {media_type: "text/x-tcl", ext: "tcl"},
        {media_type: "text/x-awk", ext: "awk"},
        {media_type: "text/x-sed", ext: "sed"},
        {media_type: "text/x-cmake", ext: "cmake"},
        {media_type: "text/x-scss", ext: "scss"},
        {media_type: "text/x-sass", ext: "sass"},
        {media_type: "text/x-less", ext: "less"},
        {media_type: "text/x-stylus", ext: "styl"},
        {media_type: "text/x-handlebars-template", ext: "hbs"},
        {media_type: "text/x-mustache-template", ext: "mustache"},
        {media_type: "text/x-ejs", ext: "ejs"},
        {media_type: "text/x-pug", ext: "pug"},
        {media_type: "text/x-pug", ext: "jade"},
        {media_type: "text/x-haml", ext: "haml"},
        {media_type: "text/x-slim", ext: "slim"},
        {media_type: "text/x-liquid", ext: "liquid"},
        {media_type: "text/x-twig", ext: "twig"},
        {media_type: "text/x-jinja", ext: "jinja"},
        {media_type: "text/x-jinja", ext: "jinja2"},
        {media_type: "text/x-erb", ext: "erb"},
        {media_type: "text/x-bibtex", ext: "bib"},
        {media_type: "text/x-org", ext: "org"},
        {media_type: "text/x-asciidoc", ext: "adoc"},
        {media_type: "text/x-asciidoc", ext: "asciidoc"},
        {media_type: "text/x-textile", ext: "textile"},
        {media_type: "text/x-mediawiki", ext: "wiki"},
        {media_type: "application/x-ndjson", ext: "jsonl"},
        {media_type: "application/x-hjson", ext: "hjson"},
        {media_type: "application/x-plist", ext: "plist"},
        {media_type: "application/x-desktop", ext: "desktop"},
        {media_type: "application/x-registry", ext: "reg"},
        {media_type: "application/vnd.sqlite3", ext: "sqlite"},
        {media_type: "application/vnd.sqlite3", ext: "sqlite3"},
        {media_type: "application/vnd.sqlite3", ext: "db"},
        {media_type: "application/x-lz4", ext: "lz4"},
        {media_type: "application/x-lzip", ext: "lz"},
        {media_type: "application/x-lzh-compressed", ext: "lzh"},
        {media_type: "application/x-lzh-compressed", ext: "lha"},
        {media_type: "application/x-ace-compressed", ext: "ace"},
        {media_type: "application/x-cpio", ext: "cpio"},
        {media_type: "application/vnd.ms-cab-compressed", ext: "cab"},
        {media_type: "application/x-msdownload", ext: "dll"},
        {media_type: "application/x-ios-app", ext: "ipa"},
        {media_type: "application/x-xpinstall", ext: "xpi"},
        {media_type: "application/x-snap", ext: "snap"},
        {media_type: "image/x-xbitmap", ext: "xbm"},
        {media_type: "image/x-xpixmap", ext: "xpm"},
        {media_type: "image/x-portable-pixmap", ext: "ppm"},
        {media_type: "image/x-portable-graymap", ext: "pgm"},
        {media_type: "image/x-portable-bitmap", ext: "pbm"},
        {media_type: "image/x-portable-anymap", ext: "pnm"},
        {media_type: "image/x-tga", ext: "tga"},
        {media_type: "image/x-pcx", ext: "pcx"},
        {media_type: "image/x-rgb", ext: "rgb"},
        {media_type: "image/x-cmu-raster", ext: "ras"},
        {media_type: "image/vnd.dds", ext: "dds"},
        {media_type: "image/ktx", ext: "ktx"},
        {media_type: "image/ktx2", ext: "ktx2"},
        {media_type: "image/jp2", ext: "jp2"},
        {media_type: "image/jpx", ext: "jpx"},
        {media_type: "image/jpm", ext: "jpm"},
        {media_type: "image/jxr", ext: "jxr"},
        {media_type: "image/x-exr", ext: "exr"},
        {media_type: "image/x-hdr", ext: "hdr"},
        {media_type: "image/x-icns", ext: "icns"},
        {media_type: "image/wmf", ext: "wmf"},
        {media_type: "image/emf", ext: "emf"},
        {media_type: "image/x-canon-cr2", ext: "cr2"},
        {media_type: "image/x-nikon-nef", ext: "nef"},
        {media_type: "image/x-sony-arw", ext: "arw"},
        {media_type: "image/x-adobe-dng", ext: "dng"},
        {media_type: "image/x-olympus-orf", ext: "orf"},
        {media_type: "image/x-fujifilm-raf", ext: "raf"},
        {media_type: "audio/x-aiff", ext: "aif"},
        {media_type: "audio/x-aiff", ext: "aifc"},
        {media_type: "audio/x-m4b", ext: "m4b"},
        {media_type: "audio/x-ms-wax", ext: "wax"},
        {media_type: "audio/x-musepack", ext: "mpc"},
        {media_type: "audio/x-ape", ext: "ape"},
        {media_type: "audio/x-wavpack", ext: "wv"},
        {media_type: "audio/x-dsf", ext: "dsf"},
        {media_type: "audio/x-dff", ext: "dff"},
        {media_type: "audio/x-amr", ext: "amr"},
        {media_type: "audio/x-au", ext: "au"},
        {media_type: "audio/x-au", ext: "snd"},
        {media_type: "audio/x-caf", ext: "caf"},
        {media_type: "audio/x-matroska", ext: "mka"},
        {media_type: "audio/x-pn-realaudio", ext: "ra"},
        {media_type: "audio/x-pn-realaudio", ext: "ram"},
        {media_type: "video/x-ms-asf", ext: "asf"},
        {media_type: "video/x-ms-vob", ext: "vob"},
        {media_type: "video/x-dv", ext: "dv"},
        {media_type: "video/x-f4v", ext: "f4v"},
        {media_type: "video/x-mng", ext: "mng"},
        {media_type: "video/x-sgi-movie", ext: "movie"},
        {media_type: "video/mp2t", ext: "m2ts"},
        {media_type: "video/mp2t", ext: "mts"},
        {media_type: "video/x-ogm+ogg", ext: "ogm"},
        {media_type: "font/collection", ext: "ttc"},
        {media_type: "application/x-mobipocket-ebook", ext: "mobi"},
        {media_type: "application/x-mobipocket-ebook", ext: "prc"},
        {media_type: "application/vnd.amazon.ebook", ext: "azw"},
        {media_type: "application/vnd.amazon.ebook", ext: "azw3"},
        {media_type: "application/x-fictionbook+xml", ext: "fb2"},
        {media_type: "application/vnd.comicbook+zip", ext: "cbz"},
        {media_type: "application/vnd.comicbook-rar", ext: "cbr"},
        {media_type: "application/x-abiword", ext: "abw"},
        {media_type: "application/vnd.visio", ext: "vsd"},
        {media_type: "application/vnd.visio", ext: "vsdx"},
        {media_type: "application/vnd.ms-project", ext: "mpp"},
        {media_type: "application/vnd.ms-outlook", ext: "msg"},
        {media_type: "application/vnd.apple.pages", ext: "pages"},
        {media_type: "application/vnd.apple.numbers", ext: "numbers"},
        {media_type: "application/vnd.apple.keynote", ext: "keynote"},
        {media_type: "application/pkcs12", ext: "p12"},
        {media_type: "application/pkcs12", ext: "pfx"},
        {media_type: "application/pkcs7-signature", ext: "p7s"},
        {media_type: "application/x-x509-ca-cert", ext: "crt"},
        {media_type: "application/x-x509-ca-cert", ext: "der"},
        {media_type: "application/x-pem-file", ext: "pem"},
        {media_type: "application/pgp-signature", ext: "sig"},
        {media_type: "application/pgp-keys", ext: "asc"},
        {media_type: "application/gpg-keys", ext: "gpg"},
        {media_type: "application/gpg-keys", ext: "pgp"},
        {media_type: "application/vnd.tcpdump.pcap", ext: "pcap"},
        {media_type: "application/vnd.tcpdump.pcap", ext: "cap"},
        {media_type: "application/x-pcapng", ext: "pcapng"},
        {media_type: "text/troff", ext: "man"},
        {media_type: "text/vtt", ext: "vtt"},
        {media_type: "application/x-subrip", ext: "srt"},
        {media_type: "application/ttml+xml", ext: "ttml"},
        {media_type: "application/x-json5", ext: "json5"},
        {media_type: "model/gltf+json", ext: "gltf"},
        {media_type: "model/gltf-binary", ext: "glb"},
        {media_type: "model/obj", ext: "obj"},
        {media_type: "model/stl", ext: "stl"},
        {media_type: "model/vnd.usdz+zip", ext: "usdz"},
        {media_type: "application/x-blender", ext: "blend"}
    ]

    export mime_from_extension
    export mime_from_path
    export extension_from_mime
    export is_text_mime

    to has_extended_control_character(value)
        set wms_controls to "\u0080\u0081\u0082\u0083\u0084\u0085\u0086\u0087\u0088\u0089\u008a\u008b\u008c\u008d\u008e\u008f\u0090\u0091\u0092\u0093\u0094\u0095\u0096\u0097\u0098\u0099\u009a\u009b\u009c\u009d\u009e\u009f\u2028\u2029"
        set wms_index to 0
        while wms_index < length(value)
            set wms_character to text.slice(value, wms_index, 1)
            if text.index_of(wms_controls, wms_character) is not nothing then
                give back yes
            end
            set wms_index to wms_index + 1
        end
        give back no
    end

    to has_control_character(value)
        if type_of(value) is not "text" then
            give back no
        end
        if has_extended_control_character(value) then
            give back yes
        end
        set wms_bytes to bytes.from_text(value)
        for each wms_byte in wms_bytes
            if wms_byte < 32 then
                give back yes
            end
            if wms_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to has_media_control_character(value)
        if type_of(value) is not "text" then
            give back no
        end
        if has_extended_control_character(value) then
            give back yes
        end
        set wms_bytes to bytes.from_text(value)
        for each wms_byte in wms_bytes
            if wms_byte < 32 then
                if wms_byte is not 9 then
                    give back yes
                end
            end
            if wms_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to has_untrimmed_control_character(value)
        if type_of(value) is not "text" then
            give back no
        end
        if has_extended_control_character(value) then
            give back yes
        end
        set wms_bytes to bytes.from_text(value)
        for each wms_byte in wms_bytes
            if wms_byte < 32 then
                if wms_byte is not 9 then
                    give back yes
                end
            end
            if wms_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to strip_query_and_fragment(value)
        set wms_v to value
        set wms_question to text.index_of(wms_v, "?")
        set wms_hash to text.index_of(wms_v, "#")
        set wms_cut to nothing
        if wms_question is not nothing then
            set wms_cut to wms_question
        end
        if wms_hash is not nothing then
            if wms_cut is nothing then
                set wms_cut to wms_hash
            else if wms_hash < wms_cut then
                set wms_cut to wms_hash
            end
        end
        if wms_cut is not nothing then
            set wms_v to text.slice(wms_v, 0, wms_cut)
        end
        give back wms_v
    end

    to strip_url_authority(value)
        set wms_marker to text.index_of(value, "://")
        if wms_marker is not nothing then
            set wms_after to wms_marker + 3
            if wms_after is greater than or equal to length(value) then
                give back ""
            end
            set wms_rest to text.slice(value, wms_after, length(value) - wms_after)
            set wms_slash to text.index_of(wms_rest, "/")
            if wms_slash is nothing then
                give back ""
            end
            give back text.slice(wms_rest, wms_slash, length(wms_rest) - wms_slash)
        end
        if starts_with(value, "//") then
            if length(value) is 2 then
                give back ""
            end
            set wms_rest to text.slice(value, 2, length(value) - 2)
            set wms_slash to text.index_of(wms_rest, "/")
            if wms_slash is nothing then
                give back ""
            end
            give back text.slice(wms_rest, wms_slash, length(wms_rest) - wms_slash)
        end
        give back value
    end

    to has_non_path_scheme(value)
        set wms_colon to text.index_of(value, ":")
        if wms_colon is nothing then
            give back no
        end
        set wms_scheme to lowercase(text.slice(value, 0, wms_colon))
        set wms_scheme_length to length(wms_scheme)
        if wms_scheme_length is 0 then
            give back no
        end
        set wms_letters to "abcdefghijklmnopqrstuvwxyz"
        if text.index_of(wms_letters, text.slice(wms_scheme, 0, 1)) is nothing then
            give back no
        end
        set wms_scheme_chars to "abcdefghijklmnopqrstuvwxyz0123456789+-."
        set wms_index to 1
        while wms_index < wms_scheme_length
            if text.index_of(wms_scheme_chars, text.slice(wms_scheme, wms_index, 1)) is nothing then
                give back no
            end
            set wms_index to wms_index + 1
        end
        if wms_scheme_length is 1 then
            give back no
        end
        set wms_after_start to wms_colon + 1
        if wms_after_start < length(value) then
            set wms_after to text.slice(value, wms_after_start, length(value) - wms_after_start)
            if starts_with(wms_after, "//") then
                give back no
            end
        end
        set wms_non_path to ["data", "javascript", "vbscript", "mailto", "tel", "urn", "news", "sms", "cid", "mid", "blob", "about", "chrome", "magnet", "kerberos", "http", "https", "ftp", "ws", "wss", "file", "git", "ssh", "sftp"]
        for each wms_name in wms_non_path
            if wms_scheme is wms_name then
                give back yes
            end
        end
        give back no
    end

    to has_malformed_authority_marker(value)
        set wms_marker to text.index_of(value, "://")
        if wms_marker is nothing then
            give back no
        end
        if wms_marker is 0 then
            give back yes
        end
        set wms_prefix to lowercase(text.slice(value, 0, wms_marker))
        set wms_letters to "abcdefghijklmnopqrstuvwxyz"
        if text.index_of(wms_letters, text.slice(wms_prefix, 0, 1)) is nothing then
            give back yes
        end
        set wms_scheme_chars to "abcdefghijklmnopqrstuvwxyz0123456789+-."
        set wms_index to 1
        while wms_index < length(wms_prefix)
            if text.index_of(wms_scheme_chars, text.slice(wms_prefix, wms_index, 1)) is nothing then
                give back yes
            end
            set wms_index to wms_index + 1
        end
        give back no
    end

    to strip_path_parameters(value)
        set wms_semi to text.index_of(value, ";")
        if wms_semi is nothing then
            give back value
        end
        set wms_dot to text.last_index_of(value, ".")
        if wms_dot is not nothing then
            if wms_semi < wms_dot then
                set wms_head to text.slice(value, 0, wms_semi)
                set wms_has_head_dot to no
                if text.index_of(wms_head, ".") is not nothing then
                    set wms_has_head_dot to yes
                end
                if wms_has_head_dot is no then
                    set wms_tail to text.slice(value, wms_semi, length(value) - wms_semi)
                    if text.index_of(wms_tail, "=") is nothing then
                        give back value
                    end
                end
            end
        end
        give back text.slice(value, 0, wms_semi)
    end

    to basename(value)
        set wms_slash to text.last_index_of(value, "/")
        set wms_backslash to text.last_index_of(value, "\\")
        set wms_separator to wms_slash
        if wms_backslash is not nothing then
            if wms_separator is nothing then
                set wms_separator to wms_backslash
            else if wms_backslash > wms_separator then
                set wms_separator to wms_backslash
            end
        end
        if wms_separator is nothing then
            give back value
        end
        give back text.slice(value, wms_separator + 1, length(value) - wms_separator - 1)
    end

    to normalize_extension(value)
        if type_of(value) is not "text" then
            give back ""
        end
        if has_untrimmed_control_character(value) then
            give back ""
        end
        set wms_v to trim(value)
        if wms_v is "" then
            give back ""
        end
        if has_control_character(wms_v) then
            give back ""
        end
        set wms_v to strip_query_and_fragment(wms_v)
        if has_malformed_authority_marker(wms_v) then
            give back ""
        end
        if has_non_path_scheme(wms_v) then
            give back ""
        end
        set wms_has_authority to no
        if text.index_of(wms_v, "://") is not nothing then
            set wms_has_authority to yes
        end
        if starts_with(wms_v, "//") then
            set wms_has_authority to yes
        end
        set wms_has_separator to no
        if text.index_of(wms_v, "/") is not nothing then
            set wms_has_separator to yes
        end
        if text.index_of(wms_v, "\\") is not nothing then
            set wms_has_separator to yes
        end
        set wms_v to strip_url_authority(wms_v)
        set wms_base to basename(wms_v)
        set wms_base_raw to wms_base
        set wms_base to trim(strip_path_parameters(wms_base))
        if wms_base is not wms_base_raw then
            if text.last_index_of(wms_base, ".") is nothing then
                give back ""
            end
        end
        if wms_base is "" or wms_base is "." or wms_base is ".." then
            give back ""
        end
        set wms_dot to text.last_index_of(wms_base, ".")
        if wms_dot is nothing then
            if wms_has_authority or wms_has_separator then
                give back ""
            end
            give back lowercase(wms_base)
        end
        if wms_dot is 0 then
            if length(wms_base) is 1 then
                give back ""
            end
            give back lowercase(text.slice(wms_base, 1, length(wms_base) - 1))
        end
        if wms_dot is length(wms_base) - 1 then
            give back ""
        end
        give back lowercase(text.slice(wms_base, wms_dot + 1, length(wms_base) - wms_dot - 1))
    end

    to extension_from_path(value)
        if type_of(value) is not "text" then
            give back nothing
        end
        if has_untrimmed_control_character(value) then
            give back nothing
        end
        set wms_v to trim(value)
        if wms_v is "" then
            give back nothing
        end
        if has_control_character(wms_v) then
            give back nothing
        end
        set wms_v to strip_query_and_fragment(wms_v)
        if has_malformed_authority_marker(wms_v) then
            give back nothing
        end
        if has_non_path_scheme(wms_v) then
            give back nothing
        end
        set wms_v to strip_url_authority(wms_v)
        set wms_base to basename(wms_v)
        set wms_base to trim(strip_path_parameters(wms_base))
        if wms_base is "" or wms_base is "." or wms_base is ".." then
            give back nothing
        end
        set wms_dot to text.last_index_of(wms_base, ".")
        if wms_dot is nothing then
            give back nothing
        end
        if wms_dot is 0 then
            give back nothing
        end
        if wms_dot is length(wms_base) - 1 then
            give back nothing
        end
        give back lowercase(text.slice(wms_base, wms_dot + 1, length(wms_base) - wms_dot - 1))
    end

    to media_for_extension(extension)
        for each wms_row in MEDIA_TYPES
            if wms_row.ext is extension then
                give back wms_row.media_type
            end
        end
        give back nothing
    end

    to split_semicolons(value)
        set wms_out to []
        set wms_current to []
        set wms_quoted to no
        set wms_escaped to no
        set wms_i to 0
        while wms_i < length(value)
            set wms_ch to text.slice(value, wms_i, 1)
            if wms_quoted then
                if wms_escaped then
                    set wms_escaped to no
                    set wms_current to push(wms_current, wms_ch)
                else
                    if wms_ch is "\\" then
                        set wms_escaped to yes
                        set wms_current to push(wms_current, wms_ch)
                    else
                        if wms_ch is "\"" then
                            set wms_quoted to no
                            set wms_current to push(wms_current, wms_ch)
                        else
                            set wms_current to push(wms_current, wms_ch)
                        end
                    end
                end
            else
                if wms_ch is "\"" then
                    set wms_quoted to yes
                    set wms_current to push(wms_current, wms_ch)
                else
                    if wms_ch is ";" then
                        set wms_out to push(wms_out, text.join(wms_current, ""))
                        set wms_current to []
                    else
                        set wms_current to push(wms_current, wms_ch)
                    end
                end
            end
            set wms_i to wms_i + 1
        end
        set wms_out to push(wms_out, text.join(wms_current, ""))
        give back wms_out
    end

    to is_media_token(value)
        if type_of(value) is not "text" then
            give back no
        end
        if value is "" then
            give back no
        end
        set wms_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!#$%&'+-.^_`|~"
        set wms_index to 0
        while wms_index < length(value)
            set wms_character to text.slice(value, wms_index, 1)
            if text.index_of(wms_allowed, wms_character) is nothing then
                give back no
            end
            set wms_index to wms_index + 1
        end
        give back yes
    end

    to normalize_media_type(value)
        if type_of(value) is not "text" then
            give back nothing
        end
        if has_untrimmed_control_character(value) then
            give back nothing
        end
        set wms_v to trim(value)
        if wms_v is "" then
            give back nothing
        end
        if has_media_control_character(wms_v) then
            give back nothing
        end
        set wms_chunks to split_semicolons(wms_v)
        set wms_v to lowercase(trim(wms_chunks[0]))
        if wms_v is "" then
            give back nothing
        end
        set wms_slash to text.index_of(wms_v, "/")
        if wms_slash is nothing then
            give back nothing
        end
        set wms_kind to text.slice(wms_v, 0, wms_slash)
        set wms_start to wms_slash + 1
        set wms_rest to length(wms_v) - wms_start
        if wms_rest < 1 then
            give back nothing
        end
        set wms_subtype to text.slice(wms_v, wms_start, wms_rest)
        if starts_with(wms_subtype, "+") then
            give back nothing
        end
        if not is_media_token(wms_kind) then
            give back nothing
        end
        if not is_media_token(wms_subtype) then
            give back nothing
        end
        give back wms_kind + "/" + wms_subtype
    end

    to is_textual(media_type)
        if media_type is nothing then
            give back no
        end
        set wms_slash to text.index_of(media_type, "/")
        if wms_slash is nothing then
            give back no
        end
        set wms_kind to text.slice(media_type, 0, wms_slash)
        set wms_subtype to text.slice(media_type, wms_slash + 1, length(media_type) - wms_slash - 1)
        if wms_kind is "text" then
            give back yes
        end
        if media_type is "application/json" then
            give back yes
        end
        if media_type is "application/ld+json" then
            give back yes
        end
        if media_type is "application/xml" then
            give back yes
        end
        if media_type is "application/xhtml+xml" then
            give back yes
        end
        if media_type is "application/javascript" then
            give back yes
        end
        if media_type is "application/ecmascript" then
            give back yes
        end
        if media_type is "application/x-javascript" then
            give back yes
        end
        if media_type is "application/graphql" then
            give back yes
        end
        if media_type is "application/yaml" then
            give back yes
        end
        if media_type is "application/x-yaml" then
            give back yes
        end
        if media_type is "application/toml" then
            give back yes
        end
        if media_type is "application/sql" then
            give back yes
        end
        if media_type is "application/rtf" then
            give back yes
        end
        if media_type is "application/atom+xml" then
            give back yes
        end
        if media_type is "application/rss+xml" then
            give back yes
        end
        if media_type is "application/manifest+json" then
            give back yes
        end
        if media_type is "application/vnd.api+json" then
            give back yes
        end
        if media_type is "application/x-www-form-urlencoded" then
            give back yes
        end
        if media_type is "application/x-httpd-php" then
            give back yes
        end
        if media_type is "application/x-httpd-php-source" then
            give back yes
        end
        if media_type is "application/x-ndjson" then
            give back yes
        end
        if media_type is "application/x-sh" then
            give back yes
        end
        if media_type is "application/x-csh" then
            give back yes
        end
        if media_type is "application/x-perl" then
            give back yes
        end
        if media_type is "application/x-python" then
            give back yes
        end
        if media_type is "application/x-ruby" then
            give back yes
        end
        if media_type is "application/x-latex" then
            give back yes
        end
        if media_type is "application/x-tex" then
            give back yes
        end
        if media_type is "application/x-subrip" then
            give back yes
        end
        if media_type is "application/x-json5" then
            give back yes
        end
        if media_type is "model/obj" then
            give back yes
        end
        if media_type is "image/svg+xml" then
            give back yes
        end
        if ends_with(wms_subtype, "+json") then
            give back yes
        end
        if ends_with(wms_subtype, "+xml") then
            give back yes
        end
        if ends_with(wms_subtype, "+yaml") then
            give back yes
        end
        if ends_with(wms_subtype, "+toml") then
            give back yes
        end
        give back no
    end

    to mime_from_extension(value)
        set wms_ext to normalize_extension(value)
        if wms_ext is "" then
            give back nothing
        end
        give back media_for_extension(wms_ext)
    end

    to mime_from_path(value)
        set wms_ext to extension_from_path(value)
        if wms_ext is nothing then
            give back nothing
        end
        give back media_for_extension(wms_ext)
    end

    to extension_from_mime(value)
        set wms_media_type to normalize_media_type(value)
        if wms_media_type is nothing then
            give back nothing
        end
        for each wms_row in MEDIA_TYPES
            if wms_row.media_type is wms_media_type then
                give back wms_row.ext
            end
        end
        set wms_slash to text.index_of(wms_media_type, "/")
        set wms_subtype to text.slice(wms_media_type, wms_slash + 1, length(wms_media_type) - wms_slash - 1)
        if ends_with(wms_subtype, "+json") then
            give back "json"
        end
        if ends_with(wms_subtype, "+xml") then
            give back "xml"
        end
        if ends_with(wms_subtype, "+yaml") then
            give back "yaml"
        end
        if ends_with(wms_subtype, "+toml") then
            give back "toml"
        end
        if ends_with(wms_subtype, "+zip") then
            give back "zip"
        end
        give back nothing
    end

    to is_text_mime(value)
        set wms_media_type to normalize_media_type(value)
        if wms_media_type is nothing then
            give back no
        end
        give back is_textual(wms_media_type)
    end
end
