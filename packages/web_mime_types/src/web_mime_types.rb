module web_mime_types
    // Registry rows are immutable module-private constants. Public lookups
    // return fresh text/records only, so callers cannot poison global MIME
    // resolution by mutating returned values.
    constant _WMT_TYPES to [
        {media_type: "text/html", ext: "html"},
        {media_type: "text/plain", ext: "txt"},
        {media_type: "text/css", ext: "css"},
        {media_type: "text/csv", ext: "csv"},
        {media_type: "text/javascript", ext: "js"},
        {media_type: "text/markdown", ext: "md"},
        {media_type: "text/calendar", ext: "ics"},
        {media_type: "text/vcard", ext: "vcf"},
        {media_type: "text/rtf", ext: "rtf"},
        {media_type: "text/x-shellscript", ext: "sh"},
        {media_type: "text/x-c", ext: "c"},
        {media_type: "text/x-c++", ext: "cpp"},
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
        {media_type: "application/x-bzip2", ext: "bz2"},
        {media_type: "application/x-xz", ext: "xz"},
        {media_type: "application/zstd", ext: "zst"},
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
        {media_type: "application/epub+zip", ext: "epub"},
        {media_type: "application/graphql", ext: "graphql"},
        {media_type: "application/yaml", ext: "yaml"},
        {media_type: "application/toml", ext: "toml"},
        {media_type: "application/sql", ext: "sql"},
        {media_type: "application/rtf", ext: "rtf"},
        {media_type: "application/atom+xml", ext: "atom"},
        {media_type: "application/rss+xml", ext: "rss"},
        {media_type: "application/manifest+json", ext: "webmanifest"},
        {media_type: "application/vnd.api+json", ext: "json"},
        {media_type: "application/x-httpd-php", ext: "php"},
        {media_type: "application/x-shockwave-flash", ext: "swf"},
        {media_type: "application/java-archive", ext: "jar"},
        {media_type: "font/woff", ext: "woff"},
        {media_type: "font/woff2", ext: "woff2"},
        {media_type: "font/ttf", ext: "ttf"},
        {media_type: "font/otf", ext: "otf"},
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
        {media_type: "audio/mpeg", ext: "mp3"},
        {media_type: "audio/ogg", ext: "ogg"},
        {media_type: "audio/wav", ext: "wav"},
        {media_type: "audio/webm", ext: "weba"},
        {media_type: "audio/aac", ext: "aac"},
        {media_type: "audio/flac", ext: "flac"},
        {media_type: "audio/mp4", ext: "m4a"},
        {media_type: "audio/midi", ext: "mid"},
        {media_type: "audio/opus", ext: "opus"},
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
        {media_type: "text/html", ext: "htm"},
        {media_type: "text/plain", ext: "text"},
        {media_type: "text/plain", ext: "log"},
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
        {media_type: "application/x-httpd-php", ext: "phtml"}
    ]

    export from_ext
    export ext_for
    export parse_header
    export parse_media_range
    export is_text
    export charset
    export normalize_ext
    export normalize_media_type

    set _WMT_TOKEN_CHARS to "!#$%&'*+-.^_`|~0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz"
    set _WMT_MAX_HEADER_BYTES to 8192
    set _WMT_MAX_EXT_BYTES to 4096
    set _WMT_MAX_PARAMETERS to 256

    to _wmt_is_token_byte(tb_byte)
        if type_of(tb_byte) is not "number" then
            return no
        end
        if tb_byte >= 48 and tb_byte <= 57 then
            return yes
        end
        if tb_byte >= 65 and tb_byte <= 90 then
            return yes
        end
        if tb_byte >= 97 and tb_byte <= 122 then
            return yes
        end
        if tb_byte is 33 or tb_byte is 35 or tb_byte is 36 or tb_byte is 37 or tb_byte is 38 or tb_byte is 39 then
            return yes
        end
        if tb_byte is 42 or tb_byte is 43 or tb_byte is 45 or tb_byte is 46 or tb_byte is 94 or tb_byte is 95 or tb_byte is 96 or tb_byte is 124 or tb_byte is 126 then
            return yes
        end
        return no
    end

    to _wmt_is_token_char(tc_value)
        if type_of(tc_value) is not "text" then
            return no
        end
        set tc_bytes to bytes.from_text(tc_value)
        if length(tc_bytes) is not 1 then
            return no
        end
        return _wmt_is_token_byte(tc_bytes[0])
    end

    to _wmt_is_token(tok_value)
        if type_of(tok_value) is not "text" then
            return no
        end
        set tok_bytes to bytes.from_text(tok_value)
        set tok_n to length(tok_bytes)
        if tok_n < 1 then
            return no
        end
        set tok_i to 0
        while tok_i < tok_n
            if not _wmt_is_token_byte(tok_bytes[tok_i]) then
                return no
            end
            set tok_i to tok_i + 1
        end
        return yes
    end

    to _wmt_is_safe_ascii(value, max_bytes)
        if type_of(value) is not "text" then
            return no
        end
        if length(value) > max_bytes then
            return no
        end
        // Bound character length first, then scan the converted bytes once.
        // Any non-ASCII character expands to bytes >= 127 and is rejected, so
        // validation stays linear even on multi-byte input.
        set sa_bytes to bytes.from_text(value)
        if length(sa_bytes) > max_bytes then
            return no
        end
        set sa_i to 0
        while sa_i < length(sa_bytes)
            set sa_b to sa_bytes[sa_i]
            if sa_b is not 9 then
                if sa_b < 32 or sa_b >= 127 then
                    return no
                end
            end
            set sa_i to sa_i + 1
        end
        return yes
    end

    to _wmt_has_control(chv_value)
        if type_of(chv_value) is not "text" then
            return yes
        end
        set chv_bytes to bytes.from_text(chv_value)
        set chv_i to 0
        while chv_i < length(chv_bytes)
            set chv_b to chv_bytes[chv_i]
            if (chv_b < 32 and chv_b is not 9) or chv_b is 127 or (chv_b >= 128 and chv_b <= 159) then
                return yes
            end
            set chv_i to chv_i + 1
        end
        return no
    end

    to _wmt_has_tab(tab_value)
        if type_of(tab_value) is not "text" then
            return yes
        end
        set tab_bytes to bytes.from_text(tab_value)
        set tab_i to 0
        while tab_i < length(tab_bytes)
            if tab_bytes[tab_i] is 9 then
                return yes
            end
            set tab_i to tab_i + 1
        end
        return no
    end

    to _wmt_is_charset(cs_value)
        if type_of(cs_value) is not "text" then
            return no
        end
        set cs_bytes to bytes.from_text(cs_value)
        set cs_n to length(cs_bytes)
        if cs_n < 1 then
            return no
        end
        set cs_first to cs_bytes[0]
        if not ((cs_first >= 65 and cs_first <= 90) or (cs_first >= 97 and cs_first <= 122)) then
            return no
        end
        set cs_i to 1
        while cs_i < cs_n
            set cs_b to cs_bytes[cs_i]
            set cs_ok to no
            if cs_b >= 48 and cs_b <= 57 then
                set cs_ok to yes
            end
            if cs_b >= 65 and cs_b <= 90 then
                set cs_ok to yes
            end
            if cs_b >= 97 and cs_b <= 122 then
                set cs_ok to yes
            end
            if cs_b is 43 or cs_b is 45 or cs_b is 46 or cs_b is 95 then
                set cs_ok to yes
            end
            if cs_ok is no then
                return no
            end
            set cs_i to cs_i + 1
        end
        return yes
    end

    to _wmt_ascii_lower(value)
        if type_of(value) is not "text" then
            return nothing
        end
        set al_bytes to bytes.from_text(value)
        set al_out to []
        set al_i to 0
        while al_i < length(al_bytes)
            set al_b to al_bytes[al_i]
            if al_b >= 65 and al_b <= 90 then
                set al_b to al_b + 32
            end
            set al_out to push(al_out, al_b)
            set al_i to al_i + 1
        end
        return bytes.text(al_out)
    end

    to _wmt_ascii_trim(value)
        if type_of(value) is not "text" then
            return nothing
        end
        set at_bytes to bytes.from_text(value)
        set at_start to 0
        set at_stop to length(at_bytes)
        while at_start < at_stop
            set at_b to at_bytes[at_start]
            if at_b is not 32 and at_b is not 9 then
                break
            end
            set at_start to at_start + 1
        end
        while at_stop > at_start
            set at_b to at_bytes[at_stop - 1]
            if at_b is not 32 and at_b is not 9 then
                break
            end
            set at_stop to at_stop - 1
        end
        if at_start is 0 and at_stop is length(at_bytes) then
            return value
        end
        set at_out to []
        set at_i to at_start
        while at_i < at_stop
            set at_out to push(at_out, at_bytes[at_i])
            set at_i to at_i + 1
        end
        return bytes.text(at_out)
    end

    to lower_trim(lt_value)
        if type_of(lt_value) is not "text" then
            return nothing
        end
        return _wmt_ascii_lower(_wmt_ascii_trim(lt_value))
    end

    to strip_quotes(sq_value)
        if type_of(sq_value) is not "text" then
            return nothing
        end
        set sq_bytes to bytes.from_text(sq_value)
        set sq_n to length(sq_bytes)
        if sq_n < 2 then
            return sq_value
        end
        if sq_bytes[0] is not 34 or sq_bytes[sq_n - 1] is not 34 then
            return sq_value
        end
        if sq_n is 2 then
            return ""
        end
        set sq_out to []
        set sq_i to 1
        set sq_stop to sq_n - 1
        while sq_i < sq_stop
            set sq_b to sq_bytes[sq_i]
            if sq_b is 92 and sq_i + 1 < sq_stop then
                set sq_i to sq_i + 1
                set sq_b to sq_bytes[sq_i]
            end
            set sq_out to push(sq_out, sq_b)
            set sq_i to sq_i + 1
        end
        return bytes.text(sq_out)
    end

    to split_semicolons(ss_value)
        if type_of(ss_value) is not "text" then
            return nothing
        end
        set ss_bytes to bytes.from_text(ss_value)
        set ss_out to []
        set ss_current to []
        set ss_quoted to no
        set ss_escaped to no
        set ss_i to 0
        while ss_i < length(ss_bytes)
            set ss_b to ss_bytes[ss_i]
            if ss_quoted then
                set ss_current to push(ss_current, ss_b)
                if ss_escaped then
                    set ss_escaped to no
                else
                    if ss_b is 92 then
                        set ss_escaped to yes
                    else
                        if ss_b is 34 then
                            set ss_quoted to no
                        end
                    end
                end
            else
                if ss_b is 34 then
                    set ss_quoted to yes
                    set ss_current to push(ss_current, ss_b)
                else
                    if ss_b is 59 then
                        set ss_out to push(ss_out, bytes.text(ss_current))
                        set ss_current to []
                    else
                        set ss_current to push(ss_current, ss_b)
                    end
                end
            end
            set ss_i to ss_i + 1
        end
        if ss_quoted then
            return nothing
        end
        set ss_out to push(ss_out, bytes.text(ss_current))
        return ss_out
    end

    to _wmt_normalize_media_type(nm_value, nm_allow_wildcard)
        if type_of(nm_value) is not "text" then
            return nothing
        end
        if not _wmt_is_safe_ascii(nm_value, _WMT_MAX_HEADER_BYTES) then
            return nothing
        end
        set nm_v to _wmt_ascii_lower(_wmt_ascii_trim(nm_value))
        if nm_v is "" then
            return nothing
        end
        set nm_slash to text.index_of(nm_v, "/")
        if nm_slash is nothing then
            return nothing
        end
        set nm_kind to text.slice(nm_v, 0, nm_slash)
        set nm_rest to length(nm_v) - nm_slash - 1
        if nm_rest < 1 then
            return nothing
        end
        set nm_subtype to text.slice(nm_v, nm_slash + 1, nm_rest)
        if not _wmt_is_token(nm_kind) or not _wmt_is_token(nm_subtype) then
            return nothing
        end
        if nm_allow_wildcard then
            if contains(nm_kind, "*") and nm_kind is not "*" then
                return nothing
            end
            if contains(nm_subtype, "*") and nm_subtype is not "*" then
                return nothing
            end
            if nm_kind is "*" and nm_subtype is not "*" then
                return nothing
            end
        else
            if contains(nm_kind, "*") or contains(nm_subtype, "*") then
                return nothing
            end
        end
        return nm_kind + "/" + nm_subtype
    end

    to normalize_media_type(nm_value)
        return _wmt_normalize_media_type(nm_value, no)
    end

    to normalize_ext(ne_value)
        if type_of(ne_value) is not "text" then
            return ""
        end
        if not _wmt_is_safe_ascii(ne_value, _WMT_MAX_EXT_BYTES) then
            return ""
        end
        set ne_v to _wmt_ascii_trim(ne_value)
        if ne_v is "" then
            return ""
        end
        if _wmt_has_tab(ne_v) then
            return ""
        end
        set ne_v to _wmt_ascii_lower(ne_v)
        set ne_q to text.index_of(ne_v, "?")
        if ne_q is not nothing then
            set ne_v to text.slice(ne_v, 0, ne_q)
        end
        set ne_h to text.index_of(ne_v, "#")
        if ne_h is not nothing then
            set ne_v to text.slice(ne_v, 0, ne_h)
        end
        set ne_slash to text.last_index_of(ne_v, "/")
        set ne_bslash to text.last_index_of(ne_v, "\\")
        if ne_bslash is not nothing then
            if ne_slash is nothing then
                set ne_slash to ne_bslash
            else
                if ne_bslash > ne_slash then
                    set ne_slash to ne_bslash
                end
            end
        end
        set ne_has_sep to no
        if ne_slash is not nothing then
            set ne_has_sep to yes
            set ne_v to text.slice(ne_v, ne_slash + 1, length(ne_v) - ne_slash - 1)
        end
        set ne_dot to text.last_index_of(ne_v, ".")
        if ne_dot is not nothing then
            set ne_v to text.slice(ne_v, ne_dot + 1, length(ne_v) - ne_dot - 1)
        else
            if ne_has_sep then
                return ""
            end
        end
        if ne_v is "" then
            return ""
        end
        set ne_bytes to bytes.from_text(ne_v)
        set ne_i to 0
        while ne_i < length(ne_bytes)
            set ne_b to ne_bytes[ne_i]
            if not ((ne_b >= 48 and ne_b <= 57) or (ne_b >= 97 and ne_b <= 122)) then
                return ""
            end
            set ne_i to ne_i + 1
        end
        return ne_v
    end

    to _wmt_is_valid_quoted_string(qs_value)
        if type_of(qs_value) is not "text" then
            return no
        end
        set qs_bytes to bytes.from_text(qs_value)
        set qs_n to length(qs_bytes)
        if qs_n < 2 then
            return no
        end
        if qs_bytes[0] is not 34 or qs_bytes[qs_n - 1] is not 34 then
            return no
        end
        set qs_i to 1
        set qs_stop to qs_n - 1
        while qs_i < qs_stop
            set qs_b to qs_bytes[qs_i]
            if qs_b is 92 then
                set qs_i to qs_i + 1
                if qs_i >= qs_stop then
                    return no
                end
                set qs_b to qs_bytes[qs_i]
                if qs_b is not 9 and (qs_b < 32 or qs_b >= 127) then
                    return no
                end
            else
                if qs_b is 34 then
                    return no
                end
                if qs_b is not 9 and (qs_b < 32 or qs_b >= 127) then
                    return no
                end
            end
            set qs_i to qs_i + 1
        end
        return yes
    end

    to parse_parameters(pp_chunks)
        if pp_chunks is nothing then
            return nothing
        end
        set pp_params to []
        set pp_seen to []
        set pp_i to 1
        while pp_i < length(pp_chunks)
            set pp_item to _wmt_ascii_trim(pp_chunks[pp_i])
            if pp_item is not "" then
                set pp_eq to text.index_of(pp_item, "=")
                if pp_eq is nothing then
                    return nothing
                end
                set pp_name to _wmt_ascii_lower(_wmt_ascii_trim(text.slice(pp_item, 0, pp_eq)))
                if not _wmt_is_token(pp_name) then
                    return nothing
                end
                set pp_raw to _wmt_ascii_trim(text.slice(pp_item, pp_eq + 1, length(pp_item) - pp_eq - 1))
                set pp_value to ""
                if starts_with(pp_raw, "\"") then
                    if not _wmt_is_valid_quoted_string(pp_raw) then
                        return nothing
                    end
                    set pp_value to strip_quotes(pp_raw)
                else
                    if pp_raw is "" then
                        return nothing
                    end
                    if not _wmt_is_token(pp_raw) then
                        return nothing
                    end
                    set pp_value to pp_raw
                end
                if contains(pp_seen, pp_name) then
                    return nothing
                end
                if length(pp_params) >= _WMT_MAX_PARAMETERS then
                    return nothing
                end
                set pp_seen to push(pp_seen, pp_name)
                set pp_params to push(pp_params, {name: pp_name, value: pp_value})
            end
            set pp_i to pp_i + 1
        end
        return pp_params
    end

    to find_parameter(fp_params, fp_wanted)
        for each fp_item in fp_params
            if fp_item.name is fp_wanted then
                return fp_item.value
            end
        end
        return nothing
    end

    to is_textual(it_media_type)
        if it_media_type is nothing then
            return no
        end
        set it_slash to text.index_of(it_media_type, "/")
        if it_slash is nothing then
            return no
        end
        set it_kind to text.slice(it_media_type, 0, it_slash)
        set it_subtype to text.slice(it_media_type, it_slash + 1, length(it_media_type) - it_slash - 1)
        if it_kind is "text" then
            return yes
        end
        if it_media_type is "application/json" then
            return yes
        end
        if it_media_type is "application/ld+json" then
            return yes
        end
        if it_media_type is "application/xml" then
            return yes
        end
        if it_media_type is "application/xhtml+xml" then
            return yes
        end
        if it_media_type is "application/javascript" then
            return yes
        end
        if it_media_type is "application/ecmascript" then
            return yes
        end
        if it_media_type is "application/graphql" then
            return yes
        end
        if it_media_type is "application/yaml" then
            return yes
        end
        if it_media_type is "application/toml" then
            return yes
        end
        if it_media_type is "application/sql" then
            return yes
        end
        if it_media_type is "application/rtf" then
            return yes
        end
        if it_media_type is "application/atom+xml" then
            return yes
        end
        if it_media_type is "application/rss+xml" then
            return yes
        end
        if it_media_type is "application/manifest+json" then
            return yes
        end
        if it_media_type is "application/vnd.api+json" then
            return yes
        end
        if it_media_type is "application/x-www-form-urlencoded" then
            return yes
        end
        if it_media_type is "application/x-httpd-php" then
            return yes
        end
        if it_media_type is "application/x-ndjson" then
            return yes
        end
        if it_media_type is "image/svg+xml" then
            return yes
        end
        if ends_with(it_subtype, "+json") and length(it_subtype) > 5 then
            return yes
        end
        if ends_with(it_subtype, "+xml") and length(it_subtype) > 4 then
            return yes
        end
        if ends_with(it_subtype, "+yaml") and length(it_subtype) > 5 then
            return yes
        end
        if ends_with(it_subtype, "+toml") and length(it_subtype) > 5 then
            return yes
        end
        return no
    end

    to default_charset(dc_media_type)
        if is_textual(dc_media_type) then
            return "utf-8"
        end
        return nothing
    end

    to _wmt_parse_header_value(ph_value, ph_allow_wildcard)
        if type_of(ph_value) is not "text" then
            return nothing
        end
        if not _wmt_is_safe_ascii(ph_value, _WMT_MAX_HEADER_BYTES) then
            return nothing
        end
        if _wmt_has_control(ph_value) then
            return nothing
        end
        set ph_v to _wmt_ascii_trim(ph_value)
        if ph_v is "" then
            return nothing
        end
        set ph_chunks to split_semicolons(ph_v)
        if ph_chunks is nothing then
            return nothing
        end
        set ph_media_type to _wmt_normalize_media_type(ph_chunks[0], ph_allow_wildcard)
        if ph_media_type is nothing then
            return nothing
        end
        set ph_slash to text.index_of(ph_media_type, "/")
        set ph_kind to text.slice(ph_media_type, 0, ph_slash)
        set ph_subtype to text.slice(ph_media_type, ph_slash + 1, length(ph_media_type) - ph_slash - 1)
        set ph_params to parse_parameters(ph_chunks)
        if ph_params is nothing then
            return nothing
        end
        set ph_cs to find_parameter(ph_params, "charset")
        if ph_cs is not nothing then
            set ph_cs to _wmt_ascii_lower(ph_cs)
            if ph_cs is "" then
                return nothing
            end
            if not _wmt_is_charset(ph_cs) then
                return nothing
            end
        end
        if ph_cs is nothing then
            set ph_cs to default_charset(ph_media_type)
        end
        return {media_type: ph_media_type, type: ph_kind, subtype: ph_subtype, charset: ph_cs, parameters: ph_params}
    end

    to parse_header(ph_value)
        return _wmt_parse_header_value(ph_value, no)
    end

    to parse_media_range(pmr_value)
        return _wmt_parse_header_value(pmr_value, yes)
    end

    to from_ext(fe_value)
        if type_of(fe_value) is not "text" then
            return nothing
        end
        set fe_ext to normalize_ext(fe_value)
        if fe_ext is "" then
            return nothing
        end
        for each fe_row in _WMT_TYPES
            if fe_row.ext is fe_ext then
                return fe_row.media_type
            end
        end
        return nothing
    end

    to ext_for(ef_value)
        set ef_header to parse_header(ef_value)
        if ef_header is nothing then
            return nothing
        end
        for each ef_row in _WMT_TYPES
            if ef_row.media_type is ef_header.media_type then
                return ef_row.ext
            end
        end
        return nothing
    end

    to is_text(ist_value)
        set ist_header to parse_header(ist_value)
        if ist_header is nothing then
            return no
        end
        return is_textual(ist_header.media_type)
    end

    to charset(cs_value)
        set cs_header to parse_header(cs_value)
        if cs_header is nothing then
            return nothing
        end
        return cs_header.charset
    end
end
