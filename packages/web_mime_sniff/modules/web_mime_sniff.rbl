// web_mime_sniff - pure Redblue MIME type detection from extensions and paths.
//
// The registry follows the public mime-db dataset (MIT), Python's mimetypes
// module (PSF-2.0), Go's net/http/mime package (BSD-3-Clause), and the
// jshttp/mime-types package (MIT). The implementation is original pure Redblue.
//
// Every non-parameter local carries the module prefix `wms_` because Redblue
// assignment searches live scopes for an existing binding before creating one.
module web_mime_sniff
    constant WMS_MEDIA_TYPES to [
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

    // Unicode control/format table provenance: Unicode 18.0.0 UCD.
    // Generated from the union of UnicodeData.txt General_Category=Cf,
    // DerivedCoreProperties.txt Default_Ignorable_Code_Point, C1 controls
    // (U+0080..U+009F), line/paragraph separators (U+2028..U+2029), and the
    // Egyptian Hieroglyph format-control blocks U+13440 and U+13447..U+13455.
    // Each inclusive range below pins the exact version; regenerate and
    // bump WMS_UNICODE_CONTROL_TABLE_VERSION when upgrading Unicode data.
    // Sources:
    //   https://www.unicode.org/Public/18.0.0/ucd/UnicodeData.txt
    //   https://www.unicode.org/Public/18.0.0/ucd/DerivedCoreProperties.txt
    constant WMS_UNICODE_CONTROL_TABLE_VERSION to "18.0.0"
    constant WMS_UNICODE_CONTROL_RANGES to [
        [128, 159],
        [173, 173],
        [847, 847],
        [1536, 1541],
        [1564, 1564],
        [1757, 1757],
        [1807, 1807],
        [2192, 2193],
        [2274, 2274],
        [4447, 4448],
        [6068, 6069],
        [6155, 6159],
        [8203, 8207],
        [8232, 8238],
        [8288, 8303],
        [12644, 12644],
        [65024, 65039],
        [65279, 65279],
        [65440, 65440],
        [65520, 65531],
        [69821, 69821],
        [69837, 69837],
        [78896, 78911],
        [78912, 78912],
        [78919, 78933],
        [113824, 113827],
        [119155, 119162],
        [917504, 921599]
    ]
    // Unicode White_Space code points other than ASCII SP (U+0020) and
    // HTAB (U+0009). RFC 9110 OWS is only SP/HTAB, so multi-runtime trim()
    // or downstream parser disagreement must never normalize these away.
    constant WMS_UNICODE_NON_OWS_WHITESPACE_RANGES to [
        [11, 13],
        [133, 133],
        [160, 160],
        [5760, 5760],
        [8192, 8202],
        [8232, 8233],
        [8239, 8239],
        [8287, 8287],
        [12288, 12288]
    ]

    constant WMS_MAX_INPUT_BYTES to 4096
    constant WMS_ALLOWED_URL_SCHEMES to ["http", "https", "ftp", "ftps", "file", "ws", "wss", "git", "git+ssh", "ssh", "sftp", "svn", "svn+ssh", "s3"]
    constant WMS_NON_PATH_SCHEMES to ["data", "javascript", "vbscript", "mailto", "tel", "urn", "news", "sms", "cid", "mid", "blob", "about", "chrome", "magnet", "kerberos", "view-source", "jar", "filesystem", "resource", "wyciwyg", "moz-icon", "chrome-extension", "moz-extension", "safari-extension", "safari-web-extension", "ms-appx", "ms-appdata", "ms-appinstaller", "ms-settings", "ms-store", "webcal", "feed", "pcast", "itms", "itms-apps", "market", "intent", "android-app", "geo", "irc", "ircs", "mms", "rtsp", "rtmp", "gopher", "ldap", "ldaps"]
    constant WMS_SAFE_INLINE_TYPES to ["text/plain", "text/csv", "application/json", "image/png", "image/jpeg", "image/gif", "image/webp", "image/bmp", "image/x-icon", "image/avif", "audio/mpeg", "audio/ogg", "audio/wav", "audio/webm", "video/mp4", "video/webm", "video/ogg", "font/woff", "font/woff2", "font/ttf", "font/otf"]
    // Registered media types that are textual even though their top-level
    // kind is not text/*. Structured +json/+xml/+yaml/+toml suffixes are
    // classified by suffix rule and are intentionally not repeated here.
    // Keep this list in sync with WMS_MEDIA_TYPES; the exhaustive registry
    // test in tests/web_mime_sniff_slice10_review_fixes_test.rbl pins it.
    constant WMS_TEXTUAL_MEDIA_TYPES to [
        "application/json",
        "application/xml",
        "application/javascript",
        "application/ecmascript",
        "application/x-javascript",
        "application/graphql",
        "application/yaml",
        "application/x-yaml",
        "application/toml",
        "application/sql",
        "application/rtf",
        "application/x-www-form-urlencoded",
        "application/x-httpd-php",
        "application/x-httpd-php-source",
        "application/x-ndjson",
        "application/x-sh",
        "application/x-csh",
        "application/x-perl",
        "application/x-python",
        "application/x-ruby",
        "application/x-latex",
        "application/x-tex",
        "application/x-subrip",
        "application/x-json5",
        "application/x-hjson",
        "application/x-desktop",
        "application/x-registry",
        "application/x-plist",
        "application/x-pem-file",
        "application/postscript",
        "application/pgp-keys",
        "application/x-abiword",
        "application/vnd.apple.mpegurl",
        "application/x-mpegurl",
        "audio/x-mpegurl",
        "image/x-xbitmap",
        "image/x-xpixmap",
        "model/obj"
    ]

    export mime_from_extension
    export mime_from_path
    export extension_from_path
    export extension_from_mime
    export is_text_mime
    export is_registered_mime
    export is_safe_to_inline
    export registered_media_types
    export unicode_control_table_version

    to input_within_limit(value)
        if type_of(value) is not "text" then
            give back no
        end
        // Reject oversized input before allocating its full UTF-8 byte array.
        // Scan in bounded character chunks so multi-byte input cannot force a
        // large allocation before the byte cap is checked.
        set wms_il_i to 0
        set wms_il_count to 0
        set wms_il_len to length(value)
        while wms_il_i < wms_il_len
            set wms_il_chunk to 64
            if wms_il_i + wms_il_chunk > wms_il_len then
                set wms_il_chunk to wms_il_len - wms_il_i
            end
            set wms_il_count to wms_il_count + length(bytes.from_text(text.slice(value, wms_il_i, wms_il_chunk)))
            if wms_il_count > WMS_MAX_INPUT_BYTES then
                give back no
            end
            set wms_il_i to wms_il_i + wms_il_chunk
        end
        give back yes
    end

    to byte_at_or(bytes, index, fallback)
        if index < 0 then
            give back fallback
        end
        if index is greater than or equal to length(bytes) then
            give back fallback
        end
        give back bytes[index]
    end

    // Complete UTF-8 range check for C1 controls, invisible format, bidi,
    // tag, and variation-selector characters, pinned to Unicode 18.0.0.
    to codepoint_is_extended_control(codepoint)
        for each wms_ucr_range in WMS_UNICODE_CONTROL_RANGES
            if codepoint is greater than or equal to wms_ucr_range[0] and codepoint is less than or equal to wms_ucr_range[1] then
                give back yes
            end
        end
        give back no
    end

    to has_extended_control_character(value)
        if type_of(value) is not "text" then
            give back no
        end
        set wms_ec_bytes to bytes.from_text(value)
        // Fail closed on malformed UTF-8 before table lookup: invalid byte
        // sequences must never swallow a following valid control sequence.
        if not utf8_bytes_are_valid(wms_ec_bytes) then
            give back yes
        end
        set wms_ec_count to length(wms_ec_bytes)
        set wms_ec_i to 0
        while wms_ec_i < wms_ec_count
            set wms_ec_b0 to wms_ec_bytes[wms_ec_i]
            set wms_ec_cp to wms_ec_b0
            if wms_ec_b0 < 128 then
                set wms_ec_i to wms_ec_i + 1
            else if wms_ec_b0 < 194 then
                // Stray continuation byte: fail closed elsewhere, advance one.
                set wms_ec_i to wms_ec_i + 1
            else if wms_ec_b0 < 224 then
                set wms_ec_b1 to byte_at_or(wms_ec_bytes, wms_ec_i + 1, 0)
                set wms_ec_cp to (wms_ec_b0 - 192) * 64 + (wms_ec_b1 - 128)
                set wms_ec_i to wms_ec_i + 2
            else if wms_ec_b0 < 240 then
                set wms_ec_b1 to byte_at_or(wms_ec_bytes, wms_ec_i + 1, 0)
                set wms_ec_b2 to byte_at_or(wms_ec_bytes, wms_ec_i + 2, 0)
                set wms_ec_cp to (wms_ec_b0 - 224) * 4096 + (wms_ec_b1 - 128) * 64 + (wms_ec_b2 - 128)
                set wms_ec_i to wms_ec_i + 3
            else
                set wms_ec_b1 to byte_at_or(wms_ec_bytes, wms_ec_i + 1, 0)
                set wms_ec_b2 to byte_at_or(wms_ec_bytes, wms_ec_i + 2, 0)
                set wms_ec_b3 to byte_at_or(wms_ec_bytes, wms_ec_i + 3, 0)
                set wms_ec_cp to (wms_ec_b0 - 240) * 262144 + (wms_ec_b1 - 128) * 4096 + (wms_ec_b2 - 128) * 64 + (wms_ec_b3 - 128)
                set wms_ec_i to wms_ec_i + 4
            end
            if codepoint_is_extended_control(wms_ec_cp) then
                give back yes
            end
        end
        give back no
    end

    // Shared by raw extension/path input and trimmed media-type input:
    // reject all controls except horizontal tab (which RFC 9110 OWS and
    // surrounding whitespace trimming may legitimately carry).
    to has_non_tab_control_character(value)
        if type_of(value) is not "text" then
            give back no
        end
        if has_extended_control_character(value) then
            give back yes
        end
        set wms_ntc_bytes to bytes.from_text(value)
        for each wms_ntc_byte in wms_ntc_bytes
            if wms_ntc_byte < 32 then
                if wms_ntc_byte is not 9 then
                    give back yes
                end
            end
            if wms_ntc_byte is 127 then
                give back yes
            end
        end
        give back no
    end

    to has_control_character(value)
        if type_of(value) is not "text" then
            give back no
        end
        if has_non_tab_control_character(value) then
            give back yes
        end
        set wms_cc_bytes to bytes.from_text(value)
        for each wms_cc_byte in wms_cc_bytes
            if wms_cc_byte is 9 then
                give back yes
            end
        end
        give back no
    end

    to codepoint_is_non_ows_whitespace(codepoint)
        for each wms_nw_range in WMS_UNICODE_NON_OWS_WHITESPACE_RANGES
            if codepoint is greater than or equal to wms_nw_range[0] and codepoint is less than or equal to wms_nw_range[1] then
                give back yes
            end
        end
        give back no
    end

    to has_non_ows_whitespace_character(value)
        if type_of(value) is not "text" then
            give back no
        end
        set wms_nw_bytes to bytes.from_text(value)
        if not utf8_bytes_are_valid(wms_nw_bytes) then
            give back yes
        end
        set wms_nw_count to length(wms_nw_bytes)
        set wms_nw_i to 0
        while wms_nw_i < wms_nw_count
            set wms_nw_b0 to wms_nw_bytes[wms_nw_i]
            set wms_nw_cp to wms_nw_b0
            if wms_nw_b0 < 128 then
                set wms_nw_i to wms_nw_i + 1
            else if wms_nw_b0 < 224 then
                set wms_nw_b1 to byte_at_or(wms_nw_bytes, wms_nw_i + 1, 0)
                set wms_nw_cp to (wms_nw_b0 - 192) * 64 + (wms_nw_b1 - 128)
                set wms_nw_i to wms_nw_i + 2
            else if wms_nw_b0 < 240 then
                set wms_nw_b1 to byte_at_or(wms_nw_bytes, wms_nw_i + 1, 0)
                set wms_nw_b2 to byte_at_or(wms_nw_bytes, wms_nw_i + 2, 0)
                set wms_nw_cp to (wms_nw_b0 - 224) * 4096 + (wms_nw_b1 - 128) * 64 + (wms_nw_b2 - 128)
                set wms_nw_i to wms_nw_i + 3
            else
                set wms_nw_b1 to byte_at_or(wms_nw_bytes, wms_nw_i + 1, 0)
                set wms_nw_b2 to byte_at_or(wms_nw_bytes, wms_nw_i + 2, 0)
                set wms_nw_b3 to byte_at_or(wms_nw_bytes, wms_nw_i + 3, 0)
                set wms_nw_cp to (wms_nw_b0 - 240) * 262144 + (wms_nw_b1 - 128) * 4096 + (wms_nw_b2 - 128) * 64 + (wms_nw_b3 - 128)
                set wms_nw_i to wms_nw_i + 4
            end
            if codepoint_is_non_ows_whitespace(wms_nw_cp) then
                give back yes
            end
        end
        give back no
    end

    // RFC 9110 OWS trim restricted to ASCII SP and HTAB.
    to trim_ows(value)
        if type_of(value) is not "text" then
            give back ""
        end
        set wms_ows_len to length(value)
        set wms_ows_start to 0
        while wms_ows_start < wms_ows_len
            set wms_ows_ch to text.slice(value, wms_ows_start, 1)
            if wms_ows_ch is " " or wms_ows_ch is "\t" then
                set wms_ows_start to wms_ows_start + 1
            else
                break
            end
        end
        set wms_ows_end to wms_ows_len
        while wms_ows_end > wms_ows_start
            set wms_ows_ch to text.slice(value, wms_ows_end - 1, 1)
            if wms_ows_ch is " " or wms_ows_ch is "\t" then
                set wms_ows_end to wms_ows_end - 1
            else
                break
            end
        end
        give back text.slice(value, wms_ows_start, wms_ows_end - wms_ows_start)
    end

    to strip_query_and_fragment(value)
        set wms_v to value
        // Keep the Windows extended-length device prefix "\\?\" intact: its
        // question mark is a namespace marker, not a URL query delimiter.
        // A genuine "?" / "#" later in the path is still stripped.
        set wms_device_prefix to ""
        if starts_with(wms_v, "\\\\?\\") then
            set wms_device_prefix to "\\\\?\\"
            set wms_v to text.slice(wms_v, 4, length(wms_v) - 4)
        end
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
        give back wms_device_prefix + wms_v
    end

    to port_is_valid(value)
        if value is "" then
            give back no
        end
        // The longest valid decimal port (65535) is five digits.
        if length(value) is greater than 5 then
            give back no
        end
        set wms_digits to "0123456789"
        set wms_index to 0
        while wms_index < length(value)
            if text.index_of(wms_digits, text.slice(value, wms_index, 1)) is nothing then
                give back no
            end
            set wms_index to wms_index + 1
        end
        // A decimal port must fit in the unsigned 16-bit range (0..65535).
        if length(value) is 5 then
            set wms_limit to "65535"
            set wms_index to 0
            while wms_index < 5
                set wms_actual to text.index_of(wms_digits, text.slice(value, wms_index, 1))
                set wms_bound to text.index_of(wms_digits, text.slice(wms_limit, wms_index, 1))
                if wms_actual > wms_bound then
                    give back no
                end
                if wms_actual < wms_bound then
                    give back yes
                end
                set wms_index to wms_index + 1
            end
        end
        give back yes
    end

    to ipv4_segment_units(segment)
        set wms_digits to "0123456789"
        set wms_dots to 0
        set wms_start to 0
        set wms_i to 0
        set wms_len to length(segment)
        while wms_i < wms_len + 1
            set wms_boundary to no
            if wms_i is wms_len then
                set wms_boundary to yes
            else if text.slice(segment, wms_i, 1) is "." then
                set wms_boundary to yes
            end
            if wms_boundary then
                set wms_octet to text.slice(segment, wms_start, wms_i - wms_start)
                set wms_octet_len to length(wms_octet)
                if wms_octet_len < 1 or wms_octet_len > 3 then
                    give back -1
                end
                if wms_octet_len > 1 and text.slice(wms_octet, 0, 1) is "0" then
                    give back -1
                end
                set wms_j to 0
                while wms_j < wms_octet_len
                    if text.index_of(wms_digits, text.slice(wms_octet, wms_j, 1)) is nothing then
                        give back -1
                    end
                    set wms_j to wms_j + 1
                end
                if wms_octet_len is 3 then
                    set wms_first to text.index_of(wms_digits, text.slice(wms_octet, 0, 1))
                    if wms_first > 2 then
                        give back -1
                    end
                    if wms_first is 2 then
                        set wms_second to text.index_of(wms_digits, text.slice(wms_octet, 1, 1))
                        if wms_second > 5 then
                            give back -1
                        end
                        if wms_second is 5 then
                            set wms_third to text.index_of(wms_digits, text.slice(wms_octet, 2, 1))
                            if wms_third > 5 then
                                give back -1
                            end
                        end
                    end
                end
                set wms_dots to wms_dots + 1
                set wms_start to wms_i + 1
            end
            set wms_i to wms_i + 1
        end
        if wms_dots is not 4 then
            give back -1
        end
        give back 2
    end

    to ipv6_segment_units(segment, allow_ipv4)
        set wms_len to length(segment)
        if wms_len < 1 then
            give back -1
        end
        if text.index_of(segment, ".") is not nothing then
            if not allow_ipv4 then
                give back -1
            end
            give back ipv4_segment_units(segment)
        end
        if wms_len > 4 then
            give back -1
        end
        set wms_hex to "0123456789abcdefABCDEF"
        set wms_i to 0
        while wms_i < wms_len
            if text.index_of(wms_hex, text.slice(segment, wms_i, 1)) is nothing then
                give back -1
            end
            set wms_i to wms_i + 1
        end
        give back 1
    end

    to ipv6_part_units(part, allow_ipv4)
        if part is "" then
            give back 0
        end
        if starts_with(part, ":") or ends_with(part, ":") then
            give back -1
        end
        set wms_pv_total to 0
        set wms_pv_start to 0
        set wms_pv_i to 0
        set wms_pv_len to length(part)
        while wms_pv_i < wms_pv_len + 1
            set wms_pv_boundary to no
            if wms_pv_i is wms_pv_len then
                set wms_pv_boundary to yes
            else if text.slice(part, wms_pv_i, 1) is ":" then
                set wms_pv_boundary to yes
            end
            if wms_pv_boundary then
                set wms_pv_segment to text.slice(part, wms_pv_start, wms_pv_i - wms_pv_start)
                if wms_pv_segment is "" then
                    give back -1
                end
                set wms_pv_can_ipv4 to no
                if allow_ipv4 and wms_pv_i is wms_pv_len then
                    set wms_pv_can_ipv4 to yes
                end
                set wms_pv_units to ipv6_segment_units(wms_pv_segment, wms_pv_can_ipv4)
                if wms_pv_units < 0 then
                    give back -1
                end
                set wms_pv_total to wms_pv_total + wms_pv_units
                set wms_pv_start to wms_pv_i + 1
            end
            set wms_pv_i to wms_pv_i + 1
        end
        give back wms_pv_total
    end

    to ipv6_base_is_valid(base)
        if base is "" then
            give back no
        end
        if text.index_of(base, ":::") is not nothing then
            give back no
        end
        set wms_double to text.index_of(base, "::")
        if wms_double is nothing then
            set wms_units to ipv6_part_units(base, yes)
            if wms_units is 8 then
                give back yes
            end
            give back no
        end
        set wms_after to text.slice(base, wms_double + 2, length(base) - wms_double - 2)
        if text.index_of(wms_after, "::") is not nothing then
            give back no
        end
        set wms_left to text.slice(base, 0, wms_double)
        set wms_left_units to ipv6_part_units(wms_left, no)
        if wms_left_units < 0 then
            give back no
        end
        set wms_right_units to ipv6_part_units(wms_after, yes)
        if wms_right_units < 0 then
            give back no
        end
        if wms_left_units + wms_right_units > 7 then
            give back no
        end
        give back yes
    end

    to ipv6_literal_is_valid(inner)
        if inner is "" then
            give back no
        end
        set wms_base to inner
        set wms_zone_cut to text.index_of(inner, "%25")
        if wms_zone_cut is not nothing then
            if wms_zone_cut is 0 then
                give back no
            end
            set wms_zone to text.slice(inner, wms_zone_cut + 3, length(inner) - wms_zone_cut - 3)
            if wms_zone is "" then
                give back no
            end
            set wms_zone_chars to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~"
            set wms_zi to 0
            while wms_zi < length(wms_zone)
                if text.index_of(wms_zone_chars, text.slice(wms_zone, wms_zi, 1)) is nothing then
                    give back no
                end
                set wms_zi to wms_zi + 1
            end
            set wms_base to text.slice(inner, 0, wms_zone_cut)
        end
        if wms_base is "" then
            give back no
        end
        if text.index_of(wms_base, "%") is not nothing then
            give back no
        end
        give back ipv6_base_is_valid(wms_base)
    end

    to hex_pair_is_valid(value)
        if length(value) is not 2 then
            give back no
        end
        set wms_hex to "0123456789abcdef"
        set wms_hex_i to 0
        while wms_hex_i < 2
            if text.index_of(wms_hex, text.slice(value, wms_hex_i, 1)) is nothing then
                give back no
            end
            set wms_hex_i to wms_hex_i + 1
        end
        give back yes
    end

    to hex_pair_to_byte(pair)
        set wms_hpb_hi to text.index_of("0123456789abcdef", text.slice(pair, 0, 1))
        set wms_hpb_lo to text.index_of("0123456789abcdef", text.slice(pair, 1, 1))
        give back wms_hpb_hi * 16 + wms_hpb_lo
    end

    to utf8_bytes_are_valid(byte_values)
        // Strict WHATWG/Unicode UTF-8: rejects overlong encodings, surrogates,
        // truncated sequences, stray continuations, and codepoints above
        // U+10FFFF.
        set wms_u8_count to length(byte_values)
        set wms_u8_i to 0
        while wms_u8_i < wms_u8_count
            set wms_u8_b0 to byte_values[wms_u8_i]
            if wms_u8_b0 < 128 then
                set wms_u8_i to wms_u8_i + 1
            else if wms_u8_b0 is greater than or equal to 194 and wms_u8_b0 is less than or equal to 223 then
                if wms_u8_i + 1 is greater than or equal to wms_u8_count then
                    give back no
                end
                set wms_u8_b1 to byte_values[wms_u8_i + 1]
                if wms_u8_b1 < 128 or wms_u8_b1 > 191 then
                    give back no
                end
                set wms_u8_i to wms_u8_i + 2
            else if wms_u8_b0 is greater than or equal to 224 and wms_u8_b0 is less than or equal to 239 then
                if wms_u8_i + 2 is greater than or equal to wms_u8_count then
                    give back no
                end
                set wms_u8_b1 to byte_values[wms_u8_i + 1]
                set wms_u8_b2 to byte_values[wms_u8_i + 2]
                if wms_u8_b2 < 128 or wms_u8_b2 > 191 then
                    give back no
                end
                if wms_u8_b0 is 224 then
                    if wms_u8_b1 < 160 or wms_u8_b1 > 191 then
                        give back no
                    end
                else if wms_u8_b0 is 237 then
                    // Exclude UTF-16 surrogate halves U+D800..U+DFFF.
                    if wms_u8_b1 < 128 or wms_u8_b1 > 159 then
                        give back no
                    end
                else
                    if wms_u8_b1 < 128 or wms_u8_b1 > 191 then
                        give back no
                    end
                end
                set wms_u8_i to wms_u8_i + 3
            else if wms_u8_b0 is greater than or equal to 240 and wms_u8_b0 is less than or equal to 244 then
                if wms_u8_i + 3 is greater than or equal to wms_u8_count then
                    give back no
                end
                set wms_u8_b1 to byte_values[wms_u8_i + 1]
                set wms_u8_b2 to byte_values[wms_u8_i + 2]
                set wms_u8_b3 to byte_values[wms_u8_i + 3]
                if wms_u8_b2 < 128 or wms_u8_b2 > 191 then
                    give back no
                end
                if wms_u8_b3 < 128 or wms_u8_b3 > 191 then
                    give back no
                end
                if wms_u8_b0 is 240 then
                    if wms_u8_b1 < 144 or wms_u8_b1 > 191 then
                        give back no
                    end
                else if wms_u8_b0 is 244 then
                    if wms_u8_b1 < 128 or wms_u8_b1 > 143 then
                        give back no
                    end
                else
                    if wms_u8_b1 < 128 or wms_u8_b1 > 191 then
                        give back no
                    end
                end
                set wms_u8_i to wms_u8_i + 4
            else
                give back no
            end
        end
        give back yes
    end

    to authority_codepoint_is_forbidden(codepoint)
        // Unicode whitespace: C0 line controls, C1 NEL, all Zs space
        // separators, line/paragraph separators, and historic MVS.
        if codepoint is 9 or codepoint is 10 or codepoint is 11 or codepoint is 12 or codepoint is 13 then
            give back yes
        end
        if codepoint is 32 or codepoint is 133 or codepoint is 160 or codepoint is 5760 or codepoint is 6158 then
            give back yes
        end
        if codepoint is greater than or equal to 8192 and codepoint is less than or equal to 8202 then
            give back yes
        end
        if codepoint is 8232 or codepoint is 8233 or codepoint is 8239 or codepoint is 8287 or codepoint is 12288 then
            give back yes
        end
        // IDNA/UTS46 delimiter mappings and compatibility punctuation:
        // ideographic/fullwidth/halfwidth stops and slashes, dot leaders,
        // fraction/division/big slashes, compatibility forms, and fullwidth
        // ASCII punctuation/digits that NFKC maps into host delimiters.
        if codepoint is 8228 or codepoint is 8231 or codepoint is 8260 then
            give back yes
        end
        if codepoint is 8725 or codepoint is 8726 or codepoint is 10744 or codepoint is 10745 then
            give back yes
        end
        if codepoint is 12290 or codepoint is 65106 or codepoint is 65128 then
            give back yes
        end
        if codepoint is 65294 or codepoint is 65295 or codepoint is 65340 or codepoint is 65377 then
            give back yes
        end
        // Complete NFKC/UTS46 compatibility mappings to dot/slash/backslash
        // and to authority sub-delimiters. Enumerated from Unicode 18.0.0
        // NFKC so no compatibility spelling of a host delimiter slips through
        // percent-decoded authority validation.
        if codepoint is 8229 or codepoint is 8230 then
            give back yes
        end
        if codepoint is 8448 or codepoint is 8449 or codepoint is 8453 or codepoint is 8454 then
            give back yes
        end
        if codepoint is greater than or equal to 9352 and codepoint is less than or equal to 9371 then
            give back yes
        end
        if codepoint is 13250 or codepoint is 13255 or codepoint is 13272 then
            give back yes
        end
        if codepoint is 13448 then
            // Also fail closed on the miscounted U+3488 encoding cited by
            // review alongside U+2488 for compatibility-delimiter inputs.
            give back yes
        end
        if codepoint is 127232 then
            give back yes
        end
        if codepoint is 894 then
            give back yes
        end
        if codepoint is greater than or equal to 8263 and codepoint is less than or equal to 8265 then
            give back yes
        end
        if codepoint is 8316 or codepoint is 8332 then
            give back yes
        end
        if codepoint is greater than or equal to 10868 and codepoint is less than or equal to 10870 then
            give back yes
        end
        if codepoint is greater than or equal to 127233 and codepoint is less than or equal to 127242 then
            give back yes
        end
        if codepoint is greater than or equal to 65040 and codepoint is less than or equal to 65135 then
            give back yes
        end
        if codepoint is greater than or equal to 65281 and codepoint is less than or equal to 65305 then
            give back yes
        end
        if codepoint is greater than or equal to 65306 and codepoint is less than or equal to 65312 then
            give back yes
        end
        if codepoint is greater than or equal to 65339 and codepoint is less than or equal to 65344 then
            give back yes
        end
        if codepoint is greater than or equal to 65371 and codepoint is less than or equal to 65381 then
            give back yes
        end
        give back no
    end

    to authority_percent_is_valid(value)
        // Validate the authority as one UTF-8 byte stream: literal characters
        // contribute their own bytes and percent triplets contribute decoded
        // bytes, so a literal character interleaved inside a multi-byte
        // sequence (e.g. %C3a%A4) is rejected as malformed UTF-8.
        set wms_percent_i to 0
        set wms_len to length(value)
        set wms_decoded_bytes to []
        while wms_percent_i < wms_len
            if text.slice(value, wms_percent_i, 1) is "%" then
                if wms_percent_i + 2 is greater than or equal to wms_len then
                    give back no
                end
                set wms_pair to lowercase(text.slice(value, wms_percent_i + 1, 2))
                if not hex_pair_is_valid(wms_pair) then
                    give back no
                end
                set wms_byte to hex_pair_to_byte(wms_pair)
                // Percent-encoded ASCII (encoded delimiters, alphanumerics and
                // other non-normalized host forms) is forbidden; bytes 0x80
                // and above must form strict UTF-8 below.
                if wms_byte < 128 then
                    give back no
                end
                set wms_decoded_bytes to push(wms_decoded_bytes, wms_byte)
                set wms_percent_i to wms_percent_i + 3
            else
                for each wms_lit_byte in bytes.from_text(text.slice(value, wms_percent_i, 1))
                    set wms_decoded_bytes to push(wms_decoded_bytes, wms_lit_byte)
                end
                set wms_percent_i to wms_percent_i + 1
            end
        end
        if not utf8_bytes_are_valid(wms_decoded_bytes) then
            give back no
        end
        // U+0800 (E0 A0 80) is the first 3-byte sequence and is normalized
        // inconsistently by host parsers; fail closed on that boundary form.
        set wms_u8_j to 0
        while wms_u8_j + 2 < length(wms_decoded_bytes)
            if wms_decoded_bytes[wms_u8_j] is 224 and wms_decoded_bytes[wms_u8_j + 1] is 160 and wms_decoded_bytes[wms_u8_j + 2] is 128 then
                give back no
            end
            set wms_u8_j to wms_u8_j + 1
        end
        if length(wms_decoded_bytes) is 0 then
            give back yes
        end
        // Decode validated UTF-8 codepoints and reject Unicode whitespace and
        // IDNA/NFKC delimiter compatibility characters that host parsers can
        // map to spaces, dots, or slashes after percent-decoding.
        set wms_acp_i to 0
        set wms_acp_count to length(wms_decoded_bytes)
        while wms_acp_i < wms_acp_count
            set wms_acp_b0 to wms_decoded_bytes[wms_acp_i]
            set wms_acp_cp to wms_acp_b0
            if wms_acp_b0 < 128 then
                set wms_acp_i to wms_acp_i + 1
            else if wms_acp_b0 < 224 then
                set wms_acp_cp to (wms_acp_b0 - 192) * 64 + (wms_decoded_bytes[wms_acp_i + 1] - 128)
                set wms_acp_i to wms_acp_i + 2
            else if wms_acp_b0 < 240 then
                set wms_acp_cp to (wms_acp_b0 - 224) * 4096 + (wms_decoded_bytes[wms_acp_i + 1] - 128) * 64 + (wms_decoded_bytes[wms_acp_i + 2] - 128)
                set wms_acp_i to wms_acp_i + 3
            else
                set wms_acp_cp to (wms_acp_b0 - 240) * 262144 + (wms_decoded_bytes[wms_acp_i + 1] - 128) * 4096 + (wms_decoded_bytes[wms_acp_i + 2] - 128) * 64 + (wms_decoded_bytes[wms_acp_i + 3] - 128)
                set wms_acp_i to wms_acp_i + 4
            end
            if authority_codepoint_is_forbidden(wms_acp_cp) then
                give back no
            end
        end
        set wms_decoded_text to bytes.text(wms_decoded_bytes)
        if has_control_character(wms_decoded_text) then
            give back no
        end
        if has_extended_control_character(wms_decoded_text) then
            give back no
        end
        give back yes
    end

    to url_authority_is_valid(authority, scheme)
        if authority is "" then
            // Only file URLs may carry an empty authority (file:///path).
            if scheme is "file" then
                give back yes
            end
            give back no
        end
        if text.index_of(authority, "\\") is not nothing then
            give back no
        end
        if text.index_of(authority, " ") is not nothing then
            give back no
        end
        // Raw controls and non-ASCII bytes never belong in an authority:
        // hosts must be ASCII (IDNA/punycode) and anything else is
        // percent-encoded. This also blocks NBSP and other Unicode spaces
        // that trim() would otherwise leave inside the host.
        set wms_authority_bytes to bytes.from_text(authority)
        for each wms_byte in wms_authority_bytes
            if wms_byte is less than 33 then
                give back no
            end
            if wms_byte is greater than 126 then
                give back no
            end
        end
        // Characters that RFC 3986 forbids in a reg-name or userinfo and
        // that URL parsers disagree about fail closed.
        set wms_forbidden to "\"<>{}|^`"
        set wms_fi to 0
        while wms_fi < length(wms_forbidden)
            if text.index_of(authority, text.slice(wms_forbidden, wms_fi, 1)) is not nothing then
                give back no
            end
            set wms_fi to wms_fi + 1
        end
        set wms_at to text.last_index_of(authority, "@")
        set wms_first_at to text.index_of(authority, "@")
        if wms_first_at is not nothing and wms_first_at is not wms_at then
            give back no
        end
        set wms_hostport to authority
        if wms_at is not nothing then
            // Empty userinfo ("@host") or a dangling "@" ("user@") is invalid.
            if wms_at is 0 then
                give back no
            end
            if wms_at is length(authority) - 1 then
                give back no
            end
            set wms_userinfo to text.slice(authority, 0, wms_at)
            if not authority_percent_is_valid(wms_userinfo) then
                give back no
            end
            if text.index_of(wms_userinfo, "[") is not nothing then
                give back no
            end
            if text.index_of(wms_userinfo, "]") is not nothing then
                give back no
            end
            set wms_hostport to text.slice(authority, wms_at + 1, length(authority) - wms_at - 1)
        end
        if wms_hostport is "" then
            give back no
        end
        if starts_with(wms_hostport, "[") then
            // Bracketed IPv6 literal, optionally followed by ":port".
            set wms_close to text.index_of(wms_hostport, "]")
            if wms_close is nothing then
                give back no
            end
            if wms_close is 1 then
                give back no
            end
            set wms_inner to text.slice(wms_hostport, 1, wms_close - 1)
            if not ipv6_literal_is_valid(wms_inner) then
                give back no
            end
            set wms_tail_start to wms_close + 1
            set wms_tail to text.slice(wms_hostport, wms_tail_start, length(wms_hostport) - wms_tail_start)
            if wms_tail is "" then
                give back yes
            end
            if not starts_with(wms_tail, ":") then
                give back no
            end
            if not port_is_valid(text.slice(wms_tail, 1, length(wms_tail) - 1)) then
                give back no
            end
            give back yes
        end
        // Reject host-confusing RFC 3986 sub-delims ";" "=" "," in a
        // reg-name host. URL parsers disagree on whether these begin matrix
        // parameters, key/value pairs, or remain part of the host; their
        // percent-encoded forms are rejected below as non-normalized. Other
        // sub-delims that existing documented hosts rely on (for example
        // parentheses in "(sub).example.com") remain accepted.
        set wms_reg_host to wms_hostport
        set wms_reg_colon to text.index_of(wms_hostport, ":")
        if wms_reg_colon is not nothing then
            set wms_reg_host to text.slice(wms_hostport, 0, wms_reg_colon)
        end
        if wms_reg_host is "" then
            give back no
        end
        set wms_host_forbidden to ";=,"
        set wms_hfi to 0
        while wms_hfi < length(wms_host_forbidden)
            if text.index_of(wms_reg_host, text.slice(wms_host_forbidden, wms_hfi, 1)) is not nothing then
                give back no
            end
            set wms_hfi to wms_hfi + 1
        end
        // Percent-encoded reg-name hosts must use valid, normalized triplets:
        // encoded delimiters/controls and non-normalized ASCII forms are a
        // parser-differential (host confusion) hazard. Bracketed IPv6
        // literals are handled above so RFC 6874 "%25" zone IDs still work.
        if not authority_percent_is_valid(wms_hostport) then
            give back no
        end
        // Unbracketed brackets are always malformed in an authority.
        if text.index_of(wms_hostport, "[") is not nothing then
            give back no
        end
        if text.index_of(wms_hostport, "]") is not nothing then
            give back no
        end
        set wms_colon to text.index_of(wms_hostport, ":")
        if wms_colon is nothing then
            give back yes
        end
        set wms_host to text.slice(wms_hostport, 0, wms_colon)
        if wms_host is "" then
            give back no
        end
        if not port_is_valid(text.slice(wms_hostport, wms_colon + 1, length(wms_hostport) - wms_colon - 1)) then
            give back no
        end
        give back yes
    end

    // A leading "//" owns the URL authority; any later "://" is ordinary
    // path text, not a scheme marker. Keep this single check ahead of all
    // "://" scans in authority detection and stripping.
    to is_protocol_relative_url(value)
        give back starts_with(value, "//")
    end

    to strip_url_authority(value)
        if is_protocol_relative_url(value) then
            if length(value) is 2 then
                give back ""
            end
            set wms_pr_rest to text.slice(value, 2, length(value) - 2)
            set wms_pr_slash to text.index_of(wms_pr_rest, "/")
            set wms_pr_bslash to text.index_of(wms_pr_rest, "\\")
            if wms_pr_bslash is not nothing then
                if wms_pr_slash is nothing then
                    give back ""
                end
                if wms_pr_bslash < wms_pr_slash then
                    give back ""
                end
            end
            if wms_pr_slash is nothing then
                give back ""
            end
            set wms_pr_authority to text.slice(wms_pr_rest, 0, wms_pr_slash)
            if not url_authority_is_valid(wms_pr_authority, "") then
                give back ""
            end
            give back text.slice(wms_pr_rest, wms_pr_slash, length(wms_pr_rest) - wms_pr_slash)
        end
        set wms_marker to text.index_of(value, "://")
        if wms_marker is not nothing then
            set wms_after to wms_marker + 3
            if wms_after is greater than or equal to length(value) then
                give back ""
            end
            set wms_scheme to lowercase(text.slice(value, 0, wms_marker))
            set wms_rest to text.slice(value, wms_after, length(value) - wms_after)
            set wms_slash to text.index_of(wms_rest, "/")
            set wms_bslash to text.index_of(wms_rest, "\\")
            if wms_bslash is not nothing then
                if wms_slash is nothing then
                    give back ""
                end
                if wms_bslash < wms_slash then
                    give back ""
                end
            end
            if wms_slash is nothing then
                give back ""
            end
            set wms_authority to text.slice(wms_rest, 0, wms_slash)
            if not url_authority_is_valid(wms_authority, wms_scheme) then
                give back ""
            end
            give back text.slice(wms_rest, wms_slash, length(wms_rest) - wms_slash)
        end
        give back value
    end

    to scheme_is_allowed(value, scheme)
        for each wms_name in WMS_ALLOWED_URL_SCHEMES
            if scheme is wms_name then
                give back yes
            end
        end
        give back no
    end

    to has_percent_encoded_scheme(value)
        set wms_cut to length(value)
        set wms_slash to text.index_of(value, "/")
        if wms_slash is not nothing then
            if wms_slash < wms_cut then
                set wms_cut to wms_slash
            end
        end
        set wms_bslash to text.index_of(value, "\\")
        if wms_bslash is not nothing then
            if wms_bslash < wms_cut then
                set wms_cut to wms_bslash
            end
        end
        set wms_head to lowercase(text.slice(value, 0, wms_cut))
        if text.index_of(wms_head, "%3a") is not nothing then
            give back yes
        end
        // A double-encoded delimiter (%253A) decodes once to %3A, so any
        // literal %25 in the scheme region is treated as hostile.
        if text.index_of(wms_head, "%25") is not nothing then
            give back yes
        end
        set wms_colon to text.index_of(wms_head, ":")
        if wms_colon is not nothing then
            set wms_prefix to text.slice(wms_head, 0, wms_colon)
            if text.index_of(wms_prefix, "%") is not nothing then
                give back yes
            end
        end
        give back no
    end

    to percent_decode_valid_triplets(value)
        // Decode every valid %HH triplet in one layer into a UTF-8 string.
        // Invalid escapes stay literal so callers can decide whether to fail
        // closed; malformed UTF-8 returns nothing.
        set wms_pdvt_parts to []
        set wms_pdvt_i to 0
        set wms_pdvt_len to length(value)
        while wms_pdvt_i < wms_pdvt_len
            set wms_pdvt_consumed to no
            if text.slice(value, wms_pdvt_i, 1) is "%" then
                if wms_pdvt_i + 2 < wms_pdvt_len then
                    set wms_pdvt_pair to lowercase(text.slice(value, wms_pdvt_i + 1, 2))
                    if hex_pair_is_valid(wms_pdvt_pair) then
                        set wms_pdvt_parts to push(wms_pdvt_parts, hex_pair_to_byte(wms_pdvt_pair))
                        set wms_pdvt_i to wms_pdvt_i + 3
                        set wms_pdvt_consumed to yes
                    end
                end
            end
            if wms_pdvt_consumed is no then
                set wms_pdvt_ch to text.slice(value, wms_pdvt_i, 1)
                for each wms_pdvt_lit in bytes.from_text(wms_pdvt_ch)
                    set wms_pdvt_parts to push(wms_pdvt_parts, wms_pdvt_lit)
                end
                set wms_pdvt_i to wms_pdvt_i + 1
            end
        end
        if not utf8_bytes_are_valid(wms_pdvt_parts) then
            give back nothing
        end
        give back bytes.text(wms_pdvt_parts)
    end

    to payload_has_encoded_path_delimiter(payload)
        set wms_probe to lowercase(payload)
        set wms_round to 0
        while wms_round < 16
            if text.index_of(wms_probe, "%") is nothing then
                give back no
            end
            if text.index_of(wms_probe, "%2f") is not nothing then
                give back yes
            end
            if text.index_of(wms_probe, "%5c") is not nothing then
                give back yes
            end
            set wms_next to percent_decode_valid_triplets(wms_probe)
            if wms_next is nothing then
                give back yes
            end
            if wms_next is wms_probe then
                give back no
            end
            set wms_probe to wms_next
            set wms_round to wms_round + 1
        end
        // Excessive recursive encoding is suspicious; fail closed.
        if text.index_of(wms_probe, "%") is not nothing then
            give back yes
        end
        give back no
    end

    to has_non_path_scheme(value)
        if has_percent_encoded_scheme(value) then
            give back yes
        end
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
                if scheme_is_allowed(value, wms_scheme) then
                    give back no
                end
                give back yes
            end
        end
        if scheme_is_allowed(value, wms_scheme) then
            give back yes
        end
        for each wms_name in WMS_NON_PATH_SCHEMES
            if wms_scheme is wms_name then
                give back yes
            end
        end
        // Unknown schemes that still carry a path-shaped payload are opaque
        // URIs, not filenames: reject "foo:/file.txt", "foo:dir/file.txt" and
        // their backslash variants. Plain colon-bearing names such as
        // "report:2024.pdf" remain valid filenames.
        if wms_after_start < length(value) then
            set wms_payload to text.slice(value, wms_after_start, length(value) - wms_after_start)
            if text.index_of(wms_payload, "/") is not nothing then
                give back yes
            end
            if text.index_of(wms_payload, "\\") is not nothing then
                give back yes
            end
            if payload_has_encoded_path_delimiter(wms_payload) then
                give back yes
            end
        end
        give back no
    end

    // Explicitly separate URL mode from local-filesystem mode. Only URLs with
    // an allowed scheme authority ("scheme://...") or a protocol-relative
    // authority ("//...") may have query, fragment, or matrix parameters
    // stripped. Local filesystem names containing "?" or "#" (outside the
    // Windows \\?\ device prefix) are ambiguous across URL/OS parsers and
    // fail closed, as do ambiguous semicolon tails (e.g. "payload.txt#x=.php"
    // is really ".php" under local-path semantics).
    to has_url_authority_marker(value)
        if is_protocol_relative_url(value) then
            give back yes
        end
        set wms_uam_marker to text.index_of(value, "://")
        if wms_uam_marker is nothing then
            give back no
        end
        if wms_uam_marker is 0 then
            give back no
        end
        set wms_uam_scheme to lowercase(text.slice(value, 0, wms_uam_marker))
        if scheme_is_allowed(value, wms_uam_scheme) then
            give back yes
        end
        give back no
    end

    to has_malformed_authority_marker(value)
        if is_protocol_relative_url(value) then
            give back no
        end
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
        if not scheme_is_allowed(value, wms_prefix) then
            give back yes
        end
        give back no
    end

    to strip_path_parameters(value)
        // Collect semicolon and equals positions in one pass, then walk the
        // semicolons right-to-left using offsets only. No tail is sliced or
        // rescanned, so worst-case 4 KiB inputs stay linear.
        set wms_sp_semis to []
        set wms_sp_equals to []
        set wms_sp_dot to nothing
        set wms_sp_i to 0
        set wms_sp_len to length(value)
        while wms_sp_i < wms_sp_len
            set wms_sp_ch to text.slice(value, wms_sp_i, 1)
            if wms_sp_ch is ";" then
                set wms_sp_semis to push(wms_sp_semis, wms_sp_i)
            else if wms_sp_ch is "=" then
                set wms_sp_equals to push(wms_sp_equals, wms_sp_i)
            else if wms_sp_ch is "." then
                if wms_sp_dot is nothing then
                    set wms_sp_dot to wms_sp_i
                end
            end
            set wms_sp_i to wms_sp_i + 1
        end
        if length(wms_sp_semis) is 0 then
            give back value
        end
        set wms_sp_end to wms_sp_len
        set wms_sp_index to length(wms_sp_semis) - 1
        set wms_sp_eq_index to length(wms_sp_equals) - 1
        set wms_sp_done to no
        while wms_sp_index >= 0
            if wms_sp_done is no then
                set wms_sp_semi to wms_sp_semis[wms_sp_index]
                set wms_sp_eq_scan to yes
                while wms_sp_eq_scan is yes
                    if wms_sp_eq_index < 0 then
                        set wms_sp_eq_scan to no
                    else if wms_sp_equals[wms_sp_eq_index] >= wms_sp_end then
                        set wms_sp_eq_index to wms_sp_eq_index - 1
                    else
                        set wms_sp_eq_scan to no
                    end
                end
                set wms_sp_has_equals to no
                if wms_sp_eq_index >= 0 then
                    if wms_sp_equals[wms_sp_eq_index] > wms_sp_semi then
                        set wms_sp_has_equals to yes
                    end
                end
                set wms_sp_head_has_dot to no
                if wms_sp_dot is not nothing then
                    if wms_sp_dot < wms_sp_semi then
                        set wms_sp_head_has_dot to yes
                    end
                end
                if wms_sp_has_equals or wms_sp_head_has_dot then
                    set wms_sp_end to wms_sp_semi
                else if wms_sp_end is wms_sp_len then
                    // The rightmost tail in a URL path segment is treated as
                    // a matrix parameter regardless of "=" or "." placement.
                    set wms_sp_end to wms_sp_semi
                else
                    set wms_sp_done to yes
                end
            end
            set wms_sp_index to wms_sp_index - 1
        end
        set wms_sp_result to text.slice(value, 0, wms_sp_end)
        if starts_with(wms_sp_result, ";") then
            // Matrix-only leading segment has no filename stem.
            give back ""
        end
        give back wms_sp_result
    end

    to strip_backslash_authority(value)
        if not starts_with(value, "\\\\") then
            give back value
        end
        // Extended-length / device paths (\\?\..., \\.\...) are local
        // filesystem paths, not network authorities.
        if starts_with(value, "\\\\?\\") then
            give back value
        end
        if starts_with(value, "\\\\.\\") then
            give back value
        end
        // A UNC path is \\host\share\file...: URL parsers and Windows
        // disagree about \\host\file forms, so require a non-empty host, a
        // non-empty share, and at least one path component before sniffing an
        // extension. This rejects \\example.html and \\cdn.js, which other
        // parsers treat as an authority/host rather than a filename.
        set wms_rest to text.slice(value, 2, length(value) - 2)
        set wms_components to 0
        set wms_component_start to 0
        set wms_i to 0
        set wms_len to length(wms_rest)
        while wms_i <= wms_len
            set wms_is_separator to no
            if wms_i < wms_len then
                set wms_char to text.slice(wms_rest, wms_i, 1)
                if wms_char is "\\" or wms_char is "/" then
                    set wms_is_separator to yes
                end
            else
                set wms_is_separator to yes
            end
            if wms_is_separator then
                if wms_i is wms_component_start then
                    // Empty component: "\\", "\\host\\share", or a trailing
                    // separator fail closed.
                    give back ""
                end
                set wms_components to wms_components + 1
                set wms_component_start to wms_i + 1
            end
            set wms_i to wms_i + 1
        end
        if wms_components < 3 then
            give back ""
        end
        give back value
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

    to local_drive_remainder(value)
        // Strip a Windows drive prefix (C:...) after an optional extended-length
        // or device marker so local basename parsing sees the true filename.
        set wms_ldr_v to value
        if starts_with(wms_ldr_v, "\\\\?\\") or starts_with(wms_ldr_v, "\\\\.\\") then
            set wms_ldr_v to text.slice(wms_ldr_v, 4, length(wms_ldr_v) - 4)
        end
        if length(wms_ldr_v) >= 2 then
            if text.slice(wms_ldr_v, 1, 1) is ":" then
                if text.index_of("abcdefghijklmnopqrstuvwxyz", lowercase(text.slice(wms_ldr_v, 0, 1))) is not nothing then
                    give back text.slice(wms_ldr_v, 2, length(wms_ldr_v) - 2)
                end
            end
        end
        give back value
    end

    to local_basename(value)
        give back basename(local_drive_remainder(value))
    end

    to is_all_dots(value)
        if value is "" then
            give back no
        end
        set wms_index to 0
        while wms_index < length(value)
            if text.slice(value, wms_index, 1) is not "." then
                give back no
            end
            set wms_index to wms_index + 1
        end
        give back yes
    end

    to is_ascii_extension(value)
        if value is "" then
            give back no
        end
        set wms_ascii_bytes to bytes.from_text(value)
        for each wms_ascii_byte in wms_ascii_bytes
            if wms_ascii_byte is greater than or equal to 48 and wms_ascii_byte is less than or equal to 57 then
                // ASCII digits.
            else if wms_ascii_byte is greater than or equal to 65 and wms_ascii_byte is less than or equal to 90 then
                // ASCII uppercase letters.
            else if wms_ascii_byte is greater than or equal to 97 and wms_ascii_byte is less than or equal to 122 then
                // ASCII lowercase letters.
            else
                give back no
            end
        end
        give back yes
    end

    to percent_pair_is_control(pair)
        if pair is "7f" then
            give back yes
        end
        set wms_ppc_lead to text.slice(pair, 0, 1)
        if wms_ppc_lead is "0" or wms_ppc_lead is "1" then
            give back yes
        end
        give back no
    end

    to percent_run_has_extended_control(byte_values)
        if length(byte_values) is 0 then
            give back no
        end
        if not utf8_bytes_are_valid(byte_values) then
            // Malformed percent-encoded UTF-8 fails closed.
            give back yes
        end
        if has_extended_control_character(bytes.text(byte_values)) then
            give back yes
        end
        give back no
    end

    to has_percent_encoded_control(value)
        set wms_pec_i to 0
        set wms_pec_len to length(value)
        set wms_pec_run to []
        while wms_pec_i < wms_pec_len
            set wms_pec_consumed to no
            if text.slice(value, wms_pec_i, 1) is "%" then
                if wms_pec_i + 2 < wms_pec_len then
                    set wms_pec_pair to lowercase(text.slice(value, wms_pec_i + 1, 2))
                    if hex_pair_is_valid(wms_pec_pair) then
                        if percent_pair_is_control(wms_pec_pair) then
                            give back yes
                        end
                        // Accumulate consecutive percent triplets so encoded
                        // multi-byte C1/bidi/format controls (e.g. %C2%80 or
                        // %E2%80%AE) are decoded and rejected as UTF-8 too.
                        set wms_pec_run to push(wms_pec_run, hex_pair_to_byte(wms_pec_pair))
                        set wms_pec_consumed to yes
                        set wms_pec_i to wms_pec_i + 3
                    end
                end
            end
            if wms_pec_consumed is no then
                if percent_run_has_extended_control(wms_pec_run) then
                    give back yes
                end
                set wms_pec_run to []
                set wms_pec_i to wms_pec_i + 1
            end
        end
        if percent_run_has_extended_control(wms_pec_run) then
            give back yes
        end
        give back no
    end

    to has_nested_percent_encoded_control(value)
        // Reject percent-encoded controls hidden behind one or more layers of
        // encoding (e.g. %2500 -> %00 or split %25%30%41 -> %0A) anywhere in
        // the raw input, before query/fragment stripping can hide them. Every
        // valid triplet is decoded per layer, not only %25.
        set wms_hnp_probe to value
        set wms_hnp_round to 0
        while wms_hnp_round < 16
            if text.index_of(wms_hnp_probe, "%") is nothing then
                give back no
            end
            if has_percent_encoded_control(wms_hnp_probe) then
                give back yes
            end
            set wms_hnp_next to percent_decode_valid_triplets(wms_hnp_probe)
            if wms_hnp_next is nothing then
                give back yes
            end
            if wms_hnp_next is wms_hnp_probe then
                give back no
            end
            set wms_hnp_probe to wms_hnp_next
            set wms_hnp_round to wms_hnp_round + 1
        end
        // Excessive nested encoding is treated as hostile (fail closed).
        if text.index_of(wms_hnp_probe, "%") is not nothing then
            give back yes
        end
        give back no
    end

    to percent_decode_once(value)
        // Decode one percent layer into raw bytes, then require the resulting
        // byte stream (literal text plus decoded triplets) to be strict UTF-8
        // free of controls and extended format characters. This rejects
        // overlong sequences, surrogates, truncated/stray bytes, and C1/bidi
        // controls that per-triplet checks would miss.
        set wms_pd_bytes to []
        set wms_pd_i to 0
        set wms_pd_len to length(value)
        while wms_pd_i < wms_pd_len
            set wms_pd_ch to text.slice(value, wms_pd_i, 1)
            if wms_pd_ch is "%" then
                if wms_pd_i + 2 is greater than or equal to wms_pd_len then
                    give back nothing
                end
                set wms_pd_pair to lowercase(text.slice(value, wms_pd_i + 1, 2))
                if not hex_pair_is_valid(wms_pd_pair) then
                    give back nothing
                end
                if percent_pair_is_control(wms_pd_pair) then
                    give back nothing
                end
                set wms_pd_bytes to push(wms_pd_bytes, hex_pair_to_byte(wms_pd_pair))
                set wms_pd_i to wms_pd_i + 3
            else
                for each wms_pd_lit in bytes.from_text(wms_pd_ch)
                    set wms_pd_bytes to push(wms_pd_bytes, wms_pd_lit)
                end
                set wms_pd_i to wms_pd_i + 1
            end
        end
        if not utf8_bytes_are_valid(wms_pd_bytes) then
            give back nothing
        end
        set wms_pd_out to bytes.text(wms_pd_bytes)
        if has_control_character(wms_pd_out) then
            give back nothing
        end
        give back wms_pd_out
    end

    to percent_decode_deep(value)
        set wms_pdd_current to value
        set wms_pdd_round to 0
        while wms_pdd_round < 8
            if text.index_of(wms_pdd_current, "%") is nothing then
                give back wms_pdd_current
            end
            set wms_pdd_next to percent_decode_once(wms_pdd_current)
            if wms_pdd_next is nothing then
                give back nothing
            end
            if wms_pdd_next is wms_pdd_current then
                // Only preserved non-ASCII (%C3%A9 style) triplets remain;
                // they are already normalized and decode no further here.
                give back wms_pdd_current
            end
            set wms_pdd_current to wms_pdd_next
            set wms_pdd_round to wms_pdd_round + 1
        end
        if text.index_of(wms_pdd_current, "%") is not nothing then
            give back nothing
        end
        give back wms_pdd_current
    end

    to path_codepoint_is_forbidden(codepoint)
        // ASCII SP is legal inside filesystem/URL paths even though it is
        // forbidden in authorities; ASCII controls are rejected by the path
        // control guards. Every NFKC/UTS46 compatibility delimiter mapping
        // from the authority table also fails closed for non-ASCII paths.
        if codepoint < 128 then
            give back no
        end
        give back authority_codepoint_is_forbidden(codepoint)
    end

    to has_forbidden_path_codepoint(value)
        if type_of(value) is not "text" then
            give back no
        end
        set wms_fpc_bytes to bytes.from_text(value)
        if not utf8_bytes_are_valid(wms_fpc_bytes) then
            give back yes
        end
        set wms_fpc_count to length(wms_fpc_bytes)
        set wms_fpc_i to 0
        while wms_fpc_i < wms_fpc_count
            set wms_fpc_b0 to wms_fpc_bytes[wms_fpc_i]
            set wms_fpc_cp to wms_fpc_b0
            if wms_fpc_b0 < 128 then
                set wms_fpc_i to wms_fpc_i + 1
            else if wms_fpc_b0 < 194 then
                give back yes
            else if wms_fpc_b0 < 224 then
                set wms_fpc_b1 to byte_at_or(wms_fpc_bytes, wms_fpc_i + 1, 0)
                set wms_fpc_cp to (wms_fpc_b0 - 192) * 64 + (wms_fpc_b1 - 128)
                set wms_fpc_i to wms_fpc_i + 2
            else if wms_fpc_b0 < 240 then
                set wms_fpc_b1 to byte_at_or(wms_fpc_bytes, wms_fpc_i + 1, 0)
                set wms_fpc_b2 to byte_at_or(wms_fpc_bytes, wms_fpc_i + 2, 0)
                set wms_fpc_cp to (wms_fpc_b0 - 224) * 4096 + (wms_fpc_b1 - 128) * 64 + (wms_fpc_b2 - 128)
                set wms_fpc_i to wms_fpc_i + 3
            else
                set wms_fpc_b1 to byte_at_or(wms_fpc_bytes, wms_fpc_i + 1, 0)
                set wms_fpc_b2 to byte_at_or(wms_fpc_bytes, wms_fpc_i + 2, 0)
                set wms_fpc_b3 to byte_at_or(wms_fpc_bytes, wms_fpc_i + 3, 0)
                set wms_fpc_cp to (wms_fpc_b0 - 240) * 262144 + (wms_fpc_b1 - 128) * 4096 + (wms_fpc_b2 - 128) * 64 + (wms_fpc_b3 - 128)
                set wms_fpc_i to wms_fpc_i + 4
            end
            if wms_fpc_cp >= 128 then
                if path_codepoint_is_forbidden(wms_fpc_cp) then
                    give back yes
                end
            end
        end
        give back no
    end

    to decoded_path_is_valid(value)
        set wms_dpv_path to percent_decode_deep(value)
        if wms_dpv_path is nothing then
            give back nothing
        end
        if has_forbidden_path_codepoint(wms_dpv_path) then
            give back nothing
        end
        if has_non_ows_whitespace_character(wms_dpv_path) then
            give back nothing
        end
        if text.index_of(wms_dpv_path, "?") is not nothing then
            give back nothing
        end
        if text.index_of(wms_dpv_path, "#") is not nothing then
            give back nothing
        end
        give back wms_dpv_path
    end

    // Local filesystem paths and URLs are segmented differently. A local
    // name containing "?" or "#" (outside the Windows \\?\ device prefix)
    // is ambiguous across URL/OS parsers and fails closed. Semicolons are
    // legal in local stems (report;final.pdf), but a semicolon after an
    // extension dot or combined with "=" is an ambiguous parameter/extension
    // tail and also fails closed.
    // Extended-length UNC forms (\\?\UNC\host\share\file and
    // \\.\UNC\host\share\file) still require non-empty host, share, and file
    // components; host/share-like single components must not resolve.
    to device_unc_is_valid(value)
        if starts_with(value, "\\\\?\\") or starts_with(value, "\\\\.\\") then
            set wms_duv_rest to text.slice(value, 4, length(value) - 4)
            if length(wms_duv_rest) >= 3 then
                if lowercase(text.slice(wms_duv_rest, 0, 3)) is "unc" then
                    if length(wms_duv_rest) is 3 then
                        give back no
                    end
                    set wms_duv_sep to text.slice(wms_duv_rest, 3, 1)
                    if wms_duv_sep is not "\\" and wms_duv_sep is not "/" then
                        give back yes
                    end
                    set wms_duv_tail to text.slice(wms_duv_rest, 4, length(wms_duv_rest) - 4)
                    set wms_duv_count to 0
                    set wms_duv_start to 0
                    set wms_duv_i to 0
                    set wms_duv_len to length(wms_duv_tail)
                    while wms_duv_i <= wms_duv_len
                        set wms_duv_is_sep to no
                        if wms_duv_i < wms_duv_len then
                            set wms_duv_ch to text.slice(wms_duv_tail, wms_duv_i, 1)
                            if wms_duv_ch is "\\" or wms_duv_ch is "/" then
                                set wms_duv_is_sep to yes
                            end
                        else
                            set wms_duv_is_sep to yes
                        end
                        if wms_duv_is_sep then
                            if wms_duv_i is wms_duv_start then
                                give back no
                            end
                            set wms_duv_count to wms_duv_count + 1
                            set wms_duv_start to wms_duv_i + 1
                        end
                        set wms_duv_i to wms_duv_i + 1
                    end
                    if wms_duv_count < 3 then
                        give back no
                    end
                end
            end
        end
        give back yes
    end

    to local_path_delimiters_are_valid(value)
        if not device_unc_is_valid(value) then
            give back no
        end
        if not local_colon_tails_are_valid(value) then
            give back no
        end
        set wms_lpdv_v to value
        if starts_with(wms_lpdv_v, "\\\\?\\") then
            set wms_lpdv_v to text.slice(wms_lpdv_v, 4, length(wms_lpdv_v) - 4)
        end
        if text.index_of(wms_lpdv_v, "?") is not nothing then
            give back no
        end
        if text.index_of(wms_lpdv_v, "#") is not nothing then
            give back no
        end
        give back yes
    end

    // Windows NTFS alternate data streams attach ":stream" after a filename
    // (including ":stream.txt" or "::$DATA.txt"), so a later colon can make a
    // Windows parser see the base extension while other parsers see the stream
    // tail's extension. Allow only the drive-letter colon, and for ordinary
    // local filenames keep documented colon-bearing stems such as
    // "report:2024.pdf" while rejecting colons in the extension/tail region.
    to local_colon_tails_are_valid(value)
        set wms_lct_v to value
        set wms_lct_device to no
        if starts_with(wms_lct_v, "\\\\?\\") or starts_with(wms_lct_v, "\\\\.\\") then
            set wms_lct_v to text.slice(wms_lct_v, 4, length(wms_lct_v) - 4)
            set wms_lct_device to yes
        end
        if starts_with(wms_lct_v, "\\\\") then
            // UNC path: no colon is valid after the leading \\ prefix.
            set wms_lct_unc_rest to text.slice(wms_lct_v, 2, length(wms_lct_v) - 2)
            if text.index_of(wms_lct_unc_rest, ":") is not nothing then
                give back no
            end
            give back yes
        end
        if length(wms_lct_v) >= 2 then
            set wms_lct_drive_letter to text.slice(wms_lct_v, 0, 1)
            if text.slice(wms_lct_v, 1, 1) is ":" then
                if text.index_of("abcdefghijklmnopqrstuvwxyz", lowercase(wms_lct_drive_letter)) is not nothing then
                    set wms_lct_drive_rest to text.slice(wms_lct_v, 2, length(wms_lct_v) - 2)
                    if text.index_of(wms_lct_drive_rest, ":") is not nothing then
                        give back no
                    end
                    give back yes
                end
            end
        end
        if wms_lct_device then
            // Device paths other than a drive path (for example \\?\UNC\...)
            // must not carry any colon after the device marker.
            if text.index_of(wms_lct_v, ":") is not nothing then
                give back no
            end
            give back yes
        end
        set wms_lct_base to basename(wms_lct_v)
        set wms_lct_colon to text.index_of(wms_lct_base, ":")
        if wms_lct_colon is nothing then
            give back yes
        end
        // More than one colon in a basename is never a documented colon name;
        // it is either malformed or an ADS stream tail.
        set wms_lct_colon2 to text.index_of(text.slice(wms_lct_base, wms_lct_colon + 1, length(wms_lct_base) - wms_lct_colon - 1), ":")
        if wms_lct_colon2 is not nothing then
            give back no
        end
        set wms_lct_dot to text.index_of(wms_lct_base, ".")
        if wms_lct_dot is not nothing then
            if wms_lct_colon > wms_lct_dot then
                give back no
            end
            // Even if the first colon is in the stem, no colon may appear at
            // or after the first extension dot.
            set wms_lct_scan to wms_lct_dot
            while wms_lct_scan < length(wms_lct_base)
                if text.slice(wms_lct_base, wms_lct_scan, 1) is ":" then
                    give back no
                end
                set wms_lct_scan to wms_lct_scan + 1
            end
        end
        give back yes
    end

    to local_basename_has_ambiguous_semicolon(value)
        if text.index_of(value, ";") is nothing then
            give back no
        end
        if text.index_of(value, "=") is not nothing then
            give back yes
        end
        // A semicolon after the first dot is an ambiguous extension tail.
        set wms_lbas_dot to text.index_of(value, ".")
        if wms_lbas_dot is nothing then
            give back no
        end
        set wms_lbas_i to wms_lbas_dot + 1
        while wms_lbas_i < length(value)
            if text.slice(value, wms_lbas_i, 1) is ";" then
                give back yes
            end
            set wms_lbas_i to wms_lbas_i + 1
        end
        give back no
    end

    to decoded_delimiter_parity_is_valid(raw_value, decoded_value)
        // Fail closed when percent decoding introduces path separators or
        // local parameter delimiter syntax (%2F, %5C, %3B, %3D) that was not
        // present literally in the raw path.
        set wms_ddp_delims to ["/", "\\", ";", "="]
        for each wms_ddp_delim in wms_ddp_delims
            set wms_ddp_raw_count to 0
            set wms_ddp_i to 0
            while wms_ddp_i < length(raw_value)
                if text.slice(raw_value, wms_ddp_i, 1) is wms_ddp_delim then
                    set wms_ddp_raw_count to wms_ddp_raw_count + 1
                end
                set wms_ddp_i to wms_ddp_i + 1
            end
            set wms_ddp_dec_count to 0
            set wms_ddp_i to 0
            while wms_ddp_i < length(decoded_value)
                if text.slice(decoded_value, wms_ddp_i, 1) is wms_ddp_delim then
                    set wms_ddp_dec_count to wms_ddp_dec_count + 1
                end
                set wms_ddp_i to wms_ddp_i + 1
            end
            if wms_ddp_dec_count > wms_ddp_raw_count then
                give back no
            end
        end
        give back yes
    end

    to local_decoded_path_is_valid(raw_value, decoded_value)
        if has_non_ows_whitespace_character(decoded_value) then
            give back no
        end
        if not local_path_delimiters_are_valid(decoded_value) then
            give back no
        end
        if not decoded_delimiter_parity_is_valid(raw_value, decoded_value) then
            give back no
        end
        if local_basename_has_ambiguous_semicolon(trim_ows(basename(decoded_value))) then
            give back no
        end
        give back yes
    end

    // URL paths are separated from an authority by "/", but some servers
    // and proxies strip that leading slash or normalize backslashes into
    // separators. Reject paths whose post-slash remainder begins with a
    // backslash, including \\server\share and \\.\ / \\?\ device
    // namespaces, and reuse the local UNC/device validator on that component.
    to url_path_delimiters_are_valid(value)
        set wms_updv_path to value
        while starts_with(wms_updv_path, "/")
            set wms_updv_path to text.slice(wms_updv_path, 1, length(wms_updv_path) - 1)
        end
        if starts_with(wms_updv_path, "\\") then
            give back no
        end
        if not device_unc_is_valid(wms_updv_path) then
            give back no
        end
        give back yes
    end

    to url_decoded_path_is_valid(raw_value, decoded_value)
        if has_non_ows_whitespace_character(decoded_value) then
            give back no
        end
        if not url_path_delimiters_are_valid(decoded_value) then
            give back no
        end
        if not decoded_delimiter_parity_is_valid(raw_value, decoded_value) then
            give back no
        end
        // Windows-backed URL handlers and proxies may reinterpret a colon
        // tail as an NTFS alternate data stream; apply ADS checks to decoded
        // URL paths just like local paths.
        if not local_colon_tails_are_valid(decoded_value) then
            give back no
        end
        give back yes
    end

    to extension_from_decoded_path(decoded_path, allow_dotfile, is_url)
        set wms_edp_base to basename(decoded_path)
        if not is_url then
            set wms_edp_base to local_basename(decoded_path)
        end
        if is_url then
            set wms_edp_base to trim_ows(strip_path_parameters(wms_edp_base))
        else
            set wms_edp_base to trim_ows(wms_edp_base)
        end
        if wms_edp_base is "" or wms_edp_base is "." or wms_edp_base is ".." then
            give back ""
        end
        set wms_edp_dot to text.last_index_of(wms_edp_base, ".")
        if wms_edp_dot is nothing then
            give back ""
        end
        if wms_edp_dot is 0 then
            if not allow_dotfile then
                give back ""
            end
            if length(wms_edp_base) is 1 then
                give back ""
            end
            set wms_edp_ext to text.slice(wms_edp_base, 1, length(wms_edp_base) - 1)
            if not is_ascii_extension(wms_edp_ext) then
                give back ""
            end
            give back lowercase(wms_edp_ext)
        end
        if wms_edp_dot is length(wms_edp_base) - 1 then
            give back ""
        end
        if is_all_dots(text.slice(wms_edp_base, 0, wms_edp_dot)) then
            give back ""
        end
        set wms_edp_ext to text.slice(wms_edp_base, wms_edp_dot + 1, length(wms_edp_base) - wms_edp_dot - 1)
        if not is_ascii_extension(wms_edp_ext) then
            give back ""
        end
        give back lowercase(wms_edp_ext)
    end

    to normalize_extension(value)
        if type_of(value) is not "text" then
            give back ""
        end
        if not input_within_limit(value) then
            give back ""
        end
        if has_non_tab_control_character(value) then
            give back ""
        end
        if has_non_ows_whitespace_character(value) then
            give back ""
        end
        set wms_v to trim_ows(value)
        if wms_v is "" then
            give back ""
        end
        if has_control_character(wms_v) then
            give back ""
        end
        if has_nested_percent_encoded_control(wms_v) then
            give back ""
        end
        if has_forbidden_path_codepoint(wms_v) then
            give back ""
        end
        set wms_is_url to has_url_authority_marker(wms_v)
        if wms_is_url then
            set wms_v to strip_query_and_fragment(wms_v)
        else if not local_path_delimiters_are_valid(wms_v) then
            give back ""
        end
        if has_malformed_authority_marker(wms_v) then
            give back ""
        end
        if has_non_path_scheme(wms_v) then
            give back ""
        end
        set wms_v to strip_backslash_authority(wms_v)
        if wms_v is "" then
            give back ""
        end
        set wms_has_authority to no
        if text.index_of(wms_v, "://") is not nothing then
            set wms_has_authority to yes
        end
        if is_protocol_relative_url(wms_v) then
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
        if wms_is_url then
            if not url_path_delimiters_are_valid(wms_v) then
                give back ""
            end
        end
        if not wms_is_url then
            if local_drive_remainder(wms_v) is not wms_v then
                set wms_has_separator to yes
            end
        end
        if wms_is_url then
            if not local_colon_tails_are_valid(wms_v) then
                give back ""
            end
        end
        set wms_decoded_path to nothing
        if text.index_of(wms_v, "%") is not nothing then
            set wms_decoded_path to decoded_path_is_valid(wms_v)
            if wms_decoded_path is nothing then
                give back ""
            end
            if wms_is_url then
                if not url_decoded_path_is_valid(wms_v, wms_decoded_path) then
                    give back ""
                end
            else
                if not local_decoded_path_is_valid(wms_v, wms_decoded_path) then
                    give back ""
                end
            end
        end
        if wms_is_url then
            set wms_base to basename(wms_v)
        else
            set wms_base to local_basename(wms_v)
        end
        set wms_base_raw to wms_base
        if wms_is_url then
            set wms_base to trim_ows(strip_path_parameters(wms_base))
            if wms_base is not wms_base_raw then
                if text.last_index_of(wms_base, ".") is nothing then
                    give back ""
                end
            end
        else
            set wms_base to trim_ows(wms_base)
            if local_basename_has_ambiguous_semicolon(wms_base) then
                give back ""
            end
        end
        if wms_base is "" or wms_base is "." or wms_base is ".." then
            give back ""
        end
        set wms_dot to text.last_index_of(wms_base, ".")
        set wms_result to ""
        if wms_dot is nothing then
            if wms_has_authority or wms_has_separator then
                give back ""
            end
            if not is_ascii_extension(wms_base) then
                give back ""
            end
            set wms_result to lowercase(wms_base)
        else if wms_dot is 0 then
            // A leading-dot basename is a bare dotfile extension only when
            // the input itself is not a path or URL authority. Paths such as
            // "/tmp/.php" and "https://host/.php" must agree with
            // extension_from_path, which rejects leading-dot-only basenames.
            if wms_has_authority or wms_has_separator then
                give back ""
            end
            if length(wms_base) is 1 then
                give back ""
            end
            set wms_raw_ext to text.slice(wms_base, 1, length(wms_base) - 1)
            if not is_ascii_extension(wms_raw_ext) then
                give back ""
            end
            set wms_result to lowercase(wms_raw_ext)
        else if wms_dot is length(wms_base) - 1 then
            give back ""
        else
            // Reject names whose stem is only dots ("..txt", "...txt") while
            // preserving a single leading dot ("..hidden.txt", "...tar.gz").
            if is_all_dots(text.slice(wms_base, 0, wms_dot)) then
                give back ""
            end
            set wms_raw_ext to text.slice(wms_base, wms_dot + 1, length(wms_base) - wms_dot - 1)
            if not is_ascii_extension(wms_raw_ext) then
                give back ""
            end
            set wms_result to lowercase(wms_raw_ext)
        end
        if wms_decoded_path is not nothing then
            set wms_allow_dotfile to no
            if wms_dot is 0 then
                set wms_allow_dotfile to yes
            end
            set wms_decoded_ext to extension_from_decoded_path(wms_decoded_path, wms_allow_dotfile, wms_is_url)
            if wms_decoded_ext is not wms_result then
                give back ""
            end
        end
        give back wms_result
    end

    to extension_from_path(value)
        if type_of(value) is not "text" then
            give back nothing
        end
        if not input_within_limit(value) then
            give back nothing
        end
        if has_non_tab_control_character(value) then
            give back nothing
        end
        if has_non_ows_whitespace_character(value) then
            give back nothing
        end
        set wms_v to trim_ows(value)
        if wms_v is "" then
            give back nothing
        end
        if has_control_character(wms_v) then
            give back nothing
        end
        if has_nested_percent_encoded_control(wms_v) then
            give back nothing
        end
        if has_forbidden_path_codepoint(wms_v) then
            give back nothing
        end
        set wms_efp_is_url to has_url_authority_marker(wms_v)
        if wms_efp_is_url then
            set wms_v to strip_query_and_fragment(wms_v)
        else if not local_path_delimiters_are_valid(wms_v) then
            give back nothing
        end
        if has_malformed_authority_marker(wms_v) then
            give back nothing
        end
        if has_non_path_scheme(wms_v) then
            give back nothing
        end
        set wms_v to strip_backslash_authority(wms_v)
        if wms_v is "" then
            give back nothing
        end
        set wms_v to strip_url_authority(wms_v)
        if wms_efp_is_url then
            if not url_path_delimiters_are_valid(wms_v) then
                give back nothing
            end
            if not local_colon_tails_are_valid(wms_v) then
                give back nothing
            end
        end
        set wms_decoded_path to nothing
        if text.index_of(wms_v, "%") is not nothing then
            set wms_decoded_path to decoded_path_is_valid(wms_v)
            if wms_decoded_path is nothing then
                give back nothing
            end
            if wms_efp_is_url then
                if not url_decoded_path_is_valid(wms_v, wms_decoded_path) then
                    give back nothing
                end
            else
                if not local_decoded_path_is_valid(wms_v, wms_decoded_path) then
                    give back nothing
                end
            end
        end
        if wms_efp_is_url then
            set wms_base to basename(wms_v)
        else
            set wms_base to local_basename(wms_v)
        end
        if wms_efp_is_url then
            set wms_base to trim_ows(strip_path_parameters(wms_base))
        else
            set wms_base to trim_ows(wms_base)
            if local_basename_has_ambiguous_semicolon(wms_base) then
                give back nothing
            end
        end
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
        if is_all_dots(text.slice(wms_base, 0, wms_dot)) then
            give back nothing
        end
        set wms_raw_ext to text.slice(wms_base, wms_dot + 1, length(wms_base) - wms_dot - 1)
        if not is_ascii_extension(wms_raw_ext) then
            give back nothing
        end
        set wms_result to lowercase(wms_raw_ext)
        if wms_decoded_path is not nothing then
            set wms_decoded_ext to extension_from_decoded_path(wms_decoded_path, no, wms_efp_is_url)
            if wms_decoded_ext is not wms_result then
                give back nothing
            end
        end
        give back wms_result
    end

    to media_for_extension(extension)
        for each wms_row in WMS_MEDIA_TYPES
            if wms_row.ext is extension then
                give back wms_row.media_type
            end
        end
        give back nothing
    end

    to has_unbalanced_quotes(value)
        set wms_quoted to no
        set wms_escaped to no
        set wms_index to 0
        while wms_index < length(value)
            set wms_ch to text.slice(value, wms_index, 1)
            if wms_escaped then
                set wms_escaped to no
            else if wms_quoted then
                if wms_ch is "\\" then
                    set wms_escaped to yes
                else if wms_ch is "\"" then
                    set wms_quoted to no
                end
            else
                if wms_ch is "\"" then
                    set wms_quoted to yes
                end
            end
            set wms_index to wms_index + 1
        end
        if wms_quoted then
            give back yes
        end
        if wms_escaped then
            give back yes
        end
        give back no
    end

    to split_semicolons(value)
        set wms_out to []
        set wms_start to 0
        set wms_quoted to no
        set wms_escaped to no
        set wms_i to 0
        set wms_length to length(value)
        while wms_i < wms_length
            set wms_ch to text.slice(value, wms_i, 1)
            if wms_quoted then
                if wms_escaped then
                    set wms_escaped to no
                else
                    if wms_ch is "\\" then
                        set wms_escaped to yes
                    else
                        if wms_ch is "\"" then
                            set wms_quoted to no
                        end
                    end
                end
            else
                if wms_ch is "\"" then
                    set wms_quoted to yes
                else
                    if wms_ch is ";" then
                        set wms_out to push(wms_out, text.slice(value, wms_start, wms_i - wms_start))
                        set wms_start to wms_i + 1
                    end
                end
            end
            set wms_i to wms_i + 1
        end
        set wms_out to push(wms_out, text.slice(value, wms_start, wms_length - wms_start))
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

    to is_parameter_token(value)
        if type_of(value) is not "text" then
            give back no
        end
        if value is "" then
            give back no
        end
        // RFC 9110 tchar includes "*" for parameter names (e.g. charset*).
        set wms_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789!#$%&'*+-.^_`|~"
        set wms_index to 0
        while wms_index < length(value)
            if text.index_of(wms_allowed, text.slice(value, wms_index, 1)) is nothing then
                give back no
            end
            set wms_index to wms_index + 1
        end
        give back yes
    end

    to parameter_is_valid(chunk)
        // RFC 9110 parameter = token OWS "=" OWS ( token / quoted-string ).
        // Every semicolon-delimited chunk after the media type must match so
        // malformed trailing, empty, or valueless parameters fail closed.
        set wms_p to trim_ows(chunk)
        if wms_p is "" then
            give back no
        end
        set wms_eq to text.index_of(wms_p, "=")
        if wms_eq is nothing or wms_eq is 0 then
            give back no
        end
        set wms_name to trim_ows(text.slice(wms_p, 0, wms_eq))
        if not is_parameter_token(wms_name) then
            give back no
        end
        set wms_val to trim_ows(text.slice(wms_p, wms_eq + 1, length(wms_p) - wms_eq - 1))
        if wms_val is "" then
            give back no
        end
        if text.slice(wms_val, 0, 1) is "\"" then
            if length(wms_val) < 2 then
                give back no
            end
            if text.slice(wms_val, length(wms_val) - 1, 1) is not "\"" then
                give back no
            end
            set wms_inner_len to length(wms_val) - 2
            set wms_qi to 0
            while wms_qi < wms_inner_len
                set wms_qch to text.slice(wms_val, wms_qi + 1, 1)
                if wms_qch is "\\" then
                    if wms_qi + 1 is greater than or equal to wms_inner_len then
                        give back no
                    end
                    set wms_qi to wms_qi + 2
                else
                    if wms_qch is "\"" then
                        give back no
                    end
                    set wms_qi to wms_qi + 1
                end
            end
            give back yes
        end
        if not is_parameter_token(wms_val) then
            give back no
        end
        give back yes
    end

    to normalize_media_type(value)
        if type_of(value) is not "text" then
            give back nothing
        end
        if not input_within_limit(value) then
            give back nothing
        end
        if has_non_tab_control_character(value) then
            give back nothing
        end
        if has_non_ows_whitespace_character(value) then
            give back nothing
        end
        set wms_v to trim_ows(value)
        if wms_v is "" then
            give back nothing
        end
        if has_non_tab_control_character(wms_v) then
            give back nothing
        end
        if has_unbalanced_quotes(wms_v) then
            give back nothing
        end
        set wms_chunks to split_semicolons(wms_v)
        set wms_v to trim_ows(wms_chunks[0])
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
        // Validate strictly ASCII tokens before case folding so Unicode
        // case-fold equivalents (e.g. U+212A KELVIN SIGN) cannot smuggle
        // non-ASCII input into registered media types.
        if not is_media_token(wms_kind) then
            give back nothing
        end
        if not is_media_token(wms_subtype) then
            give back nothing
        end
        set wms_param_i to 1
        while wms_param_i < length(wms_chunks)
            if not parameter_is_valid(wms_chunks[wms_param_i]) then
                give back nothing
            end
            set wms_param_i to wms_param_i + 1
        end
        give back lowercase(wms_kind) + "/" + lowercase(wms_subtype)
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
        // A +zip container suffix denotes a binary archive even under text/*.
        if ends_with(wms_subtype, "+zip") then
            give back no
        end
        for each wms_textual_type in WMS_TEXTUAL_MEDIA_TYPES
            if media_type is wms_textual_type then
                give back yes
            end
        end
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
        if media_type is "application/x-hjson" then
            give back yes
        end
        if media_type is "application/x-desktop" then
            give back yes
        end
        if media_type is "application/x-registry" then
            give back yes
        end
        if media_type is "application/x-plist" then
            give back yes
        end
        if media_type is "application/x-pem-file" then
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

    to registered_media_types()
        // Canonical-first unique media type list in registry order.
        set wms_rmt_out to []
        for each wms_rmt_row in WMS_MEDIA_TYPES
            set wms_rmt_seen to no
            for each wms_rmt_existing in wms_rmt_out
                if wms_rmt_existing is wms_rmt_row.media_type then
                    set wms_rmt_seen to yes
                end
            end
            if not wms_rmt_seen then
                set wms_rmt_out to push(wms_rmt_out, wms_rmt_row.media_type)
            end
        end
        give back wms_rmt_out
    end

    to unicode_control_table_version()
        give back WMS_UNICODE_CONTROL_TABLE_VERSION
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
        for each wms_row in WMS_MEDIA_TYPES
            if wms_row.media_type is wms_media_type then
                // Canonical round-trip only: an extension alias must never
                // resolve through a different primary media type. Otherwise
                // a non-allowlisted alias such as application/vnd.api+json
                // could return "json" and launder through allowlisted
                // application/json via mime_from_extension().
                if media_for_extension(wms_row.ext) is wms_media_type then
                    give back wms_row.ext
                end
            end
        end
        // Never synthesize a registered extension (json/xml/yaml/toml/zip)
        // for an unregistered structured-suffix media type. Returning such
        // an extension would let mime_from_extension(extension_from_mime(..))
        // launder application/evil+json into allowlisted application/json.
        give back nothing
    end

    to media_for_media_type(media_type)
        for each wms_row in WMS_MEDIA_TYPES
            if wms_row.media_type is media_type then
                give back wms_row.media_type
            end
        end
        give back nothing
    end

    to is_registered_mime(value)
        set wms_media_type to normalize_media_type(value)
        if wms_media_type is nothing then
            give back no
        end
        if media_for_media_type(wms_media_type) is nothing then
            give back no
        end
        give back yes
    end

    to is_text_mime(value)
        set wms_media_type to normalize_media_type(value)
        if wms_media_type is nothing then
            give back no
        end
        if is_textual(wms_media_type) then
            give back yes
        end
        give back no
    end

    to unquote_parameter_value(value)
        set wms_upv to trim_ows(value)
        if length(wms_upv) >= 2 then
            if text.slice(wms_upv, 0, 1) is "\"" then
                if text.slice(wms_upv, length(wms_upv) - 1, 1) is "\"" then
                    set wms_inner to text.slice(wms_upv, 1, length(wms_upv) - 2)
                    set wms_out to ""
                    set wms_i to 0
                    while wms_i < length(wms_inner)
                        set wms_ch to text.slice(wms_inner, wms_i, 1)
                        if wms_ch is "\\" then
                            if wms_i + 1 < length(wms_inner) then
                                set wms_i to wms_i + 1
                                set wms_ch to text.slice(wms_inner, wms_i, 1)
                            end
                        end
                        set wms_out to wms_out + wms_ch
                        set wms_i to wms_i + 1
                    end
                    give back wms_out
                end
            end
        end
        give back wms_upv
    end

    to charset_is_inline_safe(charset)
        // Positive allowlist: only inert UTF-8/ASCII and single-byte legacy
        // labels may accompany textual inline content. Anything unknown or
        // stateful fails closed, covering UTF-7/16/32, ISO-2022, SCSU, BOCS,
        // EBCDIC, UTF-EBCDIC, and their canonical aliases.
        if type_of(charset) is not "text" then
            give back no
        end
        set wms_cs_raw to trim_ows(charset)
        if wms_cs_raw is "" then
            give back no
        end
        // Enforce strict ASCII allowlisted label bytes before lowercasing so
        // Unicode case-folding confusables (e.g. U+212A KELVIN SIGN -> "k")
        // cannot smuggle quoted non-ASCII labels onto the safe allowlist.
        set wms_cs_allowed to "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-_.:"
        set wms_cs_i to 0
        while wms_cs_i < length(wms_cs_raw)
            if text.index_of(wms_cs_allowed, text.slice(wms_cs_raw, wms_cs_i, 1)) is nothing then
                give back no
            end
            set wms_cs_i to wms_cs_i + 1
        end
        set wms_cs to lowercase(wms_cs_raw)
        set wms_safe_exact to [
            "utf-8",
            "utf8",
            "unicode-1-1-utf-8",
            "unicode11utf8",
            "unicode20utf8",
            "x-unicode20utf8",
            "us-ascii",
            "ascii",
            "ansi_x3.4-1968",
            "ansi_x3.4-1986",
            "iso-ir-6",
            "iso646-us",
            "iso_646.irv:1991",
            "us",
            "ibm367",
            "cp367",
            "csascii",
            "iso-8859-1",
            "iso-8859-2",
            "iso-8859-3",
            "iso-8859-4",
            "iso-8859-5",
            "iso-8859-6",
            "iso-8859-7",
            "iso-8859-8",
            "iso-8859-9",
            "iso-8859-10",
            "iso-8859-11",
            "iso-8859-13",
            "iso-8859-14",
            "iso-8859-15",
            "iso-8859-16",
            "iso8859-1",
            "iso8859-2",
            "iso8859-15",
            "latin1",
            "latin2",
            "l1",
            "l2",
            "cp819",
            "ibm819",
            "windows-1250",
            "windows-1251",
            "windows-1252",
            "windows-1253",
            "windows-1254",
            "windows-1255",
            "windows-1256",
            "windows-1257",
            "windows-1258",
            "cp1250",
            "cp1251",
            "cp1252",
            "cp1253",
            "cp1254",
            "cp1255",
            "cp1256",
            "cp1257",
            "cp1258",
            "x-cp1252",
            "koi8-r",
            "koi8-u",
            "macintosh",
            "x-mac-cyrillic"
        ]
        for each wms_safe_cs in wms_safe_exact
            if wms_cs is wms_safe_cs then
                give back yes
            end
        end
        give back no
    end

    to has_inline_hostile_charset(value)
        // Use dedicated loop variables: Redblue variables are function-wide,
        // so unquote_parameter_value's internal wms_i would otherwise clobber
        // the chunk cursor and skip parameters after the first charset.
        set wms_hic_chunks to split_semicolons(trim_ows(value))
        set wms_hic_i to 1
        while wms_hic_i < length(wms_hic_chunks)
            set wms_hic_chunk to wms_hic_chunks[wms_hic_i]
            set wms_hic_eq to text.index_of(wms_hic_chunk, "=")
            if wms_hic_eq is not nothing then
                set wms_hic_name to lowercase(trim_ows(text.slice(wms_hic_chunk, 0, wms_hic_eq)))
                if wms_hic_name is "charset" then
                    set wms_hic_val to unquote_parameter_value(text.slice(wms_hic_chunk, wms_hic_eq + 1, length(wms_hic_chunk) - wms_hic_eq - 1))
                    if not charset_is_inline_safe(wms_hic_val) then
                        give back yes
                    end
                end
            end
            set wms_hic_i to wms_hic_i + 1
        end
        give back no
    end

    to is_safe_to_inline(value)
        set wms_media_type to normalize_media_type(value)
        if wms_media_type is nothing then
            give back no
        end
        if media_for_media_type(wms_media_type) is nothing then
            give back no
        end
        for each wms_safe in WMS_SAFE_INLINE_TYPES
            if wms_media_type is wms_safe then
                if is_textual(wms_media_type) then
                    // Textual inline content can be reinterpreted by charset
                    // sniffers. Reject stateful/UTF-7/16/32 families even when
                    // the media type itself is on the inline allowlist.
                    if has_inline_hostile_charset(value) then
                        give back no
                    end
                end
                give back yes
            end
        end
        give back no
    end
end
