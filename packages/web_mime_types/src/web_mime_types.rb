module web_mime_types
    set TYPES to [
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
    export is_text
    export charset

    to lower_trim(lt_value)
        return lowercase(trim(lt_value))
    end

    to strip_quotes(sq_value)
        set sq_n to length(sq_value)
        if sq_n < 2 then
            return sq_value
        end
        if starts_with(sq_value, "\"") and ends_with(sq_value, "\"") then
            if sq_n is 2 then
                return ""
            end
            set sq_inner to text.slice(sq_value, 1, sq_n - 2)
            set sq_out to ""
            set sq_i to 0
            while sq_i < length(sq_inner)
                set sq_ch to text.slice(sq_inner, sq_i, 1)
                if sq_ch is "\\" and sq_i + 1 < length(sq_inner) then
                    set sq_i to sq_i + 1
                    set sq_out to sq_out + text.slice(sq_inner, sq_i, 1)
                else
                    set sq_out to sq_out + sq_ch
                end
                set sq_i to sq_i + 1
            end
            return sq_out
        end
        return sq_value
    end

    to split_semicolons(ss_value)
        set ss_out to []
        set ss_current to ""
        set ss_quoted to no
        set ss_escaped to no
        set ss_i to 0
        while ss_i < length(ss_value)
            set ss_ch to text.slice(ss_value, ss_i, 1)
            if ss_quoted then
                if ss_escaped then
                    set ss_escaped to no
                    set ss_current to ss_current + ss_ch
                else
                    if ss_ch is "\\" then
                        set ss_escaped to yes
                        set ss_current to ss_current + ss_ch
                    else
                        if ss_ch is "\"" then
                            set ss_quoted to no
                            set ss_current to ss_current + ss_ch
                        else
                            set ss_current to ss_current + ss_ch
                        end
                    end
                end
            else
                if ss_ch is "\"" then
                    set ss_quoted to yes
                    set ss_current to ss_current + ss_ch
                else
                    if ss_ch is ";" then
                        set ss_out to push(ss_out, ss_current)
                        set ss_current to ""
                    else
                        set ss_current to ss_current + ss_ch
                    end
                end
            end
            set ss_i to ss_i + 1
        end
        set ss_out to push(ss_out, ss_current)
        return ss_out
    end

    to normalize_media_type(nm_value)
        set nm_v to lower_trim(nm_value)
        if nm_v is "" then
            return nothing
        end
        set nm_slash to text.index_of(nm_v, "/")
        if nm_slash is nothing then
            return nothing
        end
        set nm_kind to trim(text.slice(nm_v, 0, nm_slash))
        set nm_start to nm_slash + 1
        set nm_rest to length(nm_v) - nm_start
        if nm_rest < 1 then
            return nothing
        end
        set nm_subtype to trim(text.slice(nm_v, nm_start, nm_rest))
        if nm_kind is "" or nm_subtype is "" then
            return nothing
        end
        if contains(nm_kind, "/") or contains(nm_subtype, "/") then
            return nothing
        end
        return nm_kind + "/" + nm_subtype
    end

    to normalize_ext(ne_value)
        set ne_v to lower_trim(ne_value)
        if ne_v is "" then
            return ""
        end
        set ne_q to text.index_of(ne_v, "?")
        if ne_q is not nothing then
            set ne_v to text.slice(ne_v, 0, ne_q)
        end
        set ne_h to text.index_of(ne_v, "#")
        if ne_h is not nothing then
            set ne_v to text.slice(ne_v, 0, ne_h)
        end
        set ne_slash to text.last_index_of(ne_v, "/")
        if ne_slash is not nothing then
            set ne_v to text.slice(ne_v, ne_slash + 1, length(ne_v) - ne_slash - 1)
        end
        set ne_dot to text.last_index_of(ne_v, ".")
        if ne_dot is not nothing then
            set ne_v to text.slice(ne_v, ne_dot + 1, length(ne_v) - ne_dot - 1)
        end
        return ne_v
    end

    to parse_parameters(pp_chunks)
        set pp_params to []
        set pp_i to 1
        while pp_i < length(pp_chunks)
            set pp_item to trim(pp_chunks[pp_i])
            if pp_item is not "" then
                set pp_eq to text.index_of(pp_item, "=")
                set pp_name to pp_item
                set pp_value to ""
                if pp_eq is not nothing then
                    set pp_name to trim(text.slice(pp_item, 0, pp_eq))
                    set pp_value to trim(text.slice(pp_item, pp_eq + 1, length(pp_item) - pp_eq - 1))
                end
                set pp_name to lowercase(pp_name)
                set pp_value to strip_quotes(pp_value)
                if pp_name is not "" then
                    set pp_params to push(pp_params, {name: pp_name, value: pp_value})
                end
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
        if ends_with(it_subtype, "+json") then
            return yes
        end
        if ends_with(it_subtype, "+xml") then
            return yes
        end
        if ends_with(it_subtype, "+yaml") then
            return yes
        end
        if ends_with(it_subtype, "+toml") then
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

    to parse_header(ph_value)
        if type_of(ph_value) is not "text" then
            return nothing
        end
        set ph_v to trim(ph_value)
        if ph_v is "" then
            return nothing
        end
        set ph_chunks to split_semicolons(ph_v)
        set ph_media_type to normalize_media_type(ph_chunks[0])
        if ph_media_type is nothing then
            return nothing
        end
        set ph_slash to text.index_of(ph_media_type, "/")
        set ph_kind to text.slice(ph_media_type, 0, ph_slash)
        set ph_subtype to text.slice(ph_media_type, ph_slash + 1, length(ph_media_type) - ph_slash - 1)
        set ph_params to parse_parameters(ph_chunks)
        set ph_cs to find_parameter(ph_params, "charset")
        if ph_cs is not nothing then
            set ph_cs to lowercase(ph_cs)
            if ph_cs is "" then
                set ph_cs to nothing
            end
        end
        if ph_cs is nothing then
            set ph_cs to default_charset(ph_media_type)
        end
        return {media_type: ph_media_type, type: ph_kind, subtype: ph_subtype, charset: ph_cs, parameters: ph_params}
    end

    to from_ext(fe_value)
        if type_of(fe_value) is not "text" then
            return nothing
        end
        set fe_ext to normalize_ext(fe_value)
        if fe_ext is "" then
            return nothing
        end
        for each fe_row in TYPES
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
        for each ef_row in TYPES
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
