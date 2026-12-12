// net_http_auth - pure Redblue HTTP Authorization header parsing.
//
// Supports Basic (RFC 7617) and Bearer (RFC 6750) credentials.
// - Scheme matching is case-insensitive.
// - Exactly one ASCII space separates scheme and credentials.
// - Basic decoding uses strict padded base64, splits on the first colon only,
//   and rejects embedded control characters. Errors never echo credentials.
// - Bearer tokens must match the RFC 6750 b64token character set and reject
//   whitespace/control characters.
// - Redaction helpers avoid exposing secrets in logs.

module net_http_auth
    export parse_authorization, encode_basic, decode_basic, parse_bearer, is_valid_token, redact_header

    constant NHA_B64_ALPHABET to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    constant NHA_B64TOKEN to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~+/="

    to _nha_err(code)
        give back {ok: no, error: code}
    end

    to _nha_char_code(character)
        set nha_bytes to bytes.from_text(character)
        if length(nha_bytes) is 1 then
            give back nha_bytes[0]
        end
        give back 256
    end

    to _nha_is_ascii(text_value)
        set nha_i to 0
        while nha_i < length(text_value)
            if _nha_char_code(text.slice(text_value, nha_i, 1)) >= 128 then
                give back no
            end
            set nha_i to nha_i + 1
        end
        give back yes
    end

    to _nha_has_control(text_value)
        set nha_i to 0
        while nha_i < length(text_value)
            set nha_code to _nha_char_code(text.slice(text_value, nha_i, 1))
            if nha_code < 32 then
                give back yes
            end
            if nha_code is 127 then
                give back yes
            end
            set nha_i to nha_i + 1
        end
        give back no
    end

    to _nha_lower(text_value)
        set nha_upper to "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
        set nha_lower to "abcdefghijklmnopqrstuvwxyz"
        set nha_out to ""
        set nha_i to 0
        while nha_i < length(text_value)
            set nha_ch to text.slice(text_value, nha_i, 1)
            set nha_pos to text.index_of(nha_upper, nha_ch)
            if nha_pos is not nothing then
                set nha_out to nha_out + text.slice(nha_lower, nha_pos, 1)
            else
                set nha_out to nha_out + nha_ch
            end
            set nha_i to nha_i + 1
        end
        give back nha_out
    end

    to _nha_is_space(ch)
        if ch is " " then
            give back yes
        end
        if ch is "\t" then
            give back yes
        end
        if ch is "\r" then
            give back yes
        end
        if ch is "\n" then
            give back yes
        end
        give back no
    end

    to _nha_has_whitespace(text_value)
        set nha_i to 0
        while nha_i < length(text_value)
            if _nha_is_space(text.slice(text_value, nha_i, 1)) then
                give back yes
            end
            set nha_i to nha_i + 1
        end
        give back no
    end

    to _nha_b64_val(ch)
        set nha_code to _nha_char_code(ch)
        if nha_code >= 65 and nha_code <= 90 then
            give back nha_code - 65
        end
        if nha_code >= 97 and nha_code <= 122 then
            give back nha_code - 71
        end
        if nha_code >= 48 and nha_code <= 57 then
            give back nha_code + 4
        end
        if ch is "+" then
            give back 62
        end
        if ch is "/" then
            give back 63
        end
        give back nothing
    end

    to _nha_b64_decode_strict(encoded)
        if not is_text(encoded) then
            give back _nha_err("invalid_base64")
        end
        set nha_len to length(encoded)
        if nha_len is 0 then
            give back _nha_err("invalid_base64")
        end
        if nha_len % 4 is not 0 then
            give back _nha_err("invalid_base64")
        end
        if _nha_has_whitespace(encoded) then
            give back _nha_err("invalid_base64")
        end
        if not _nha_is_ascii(encoded) then
            give back _nha_err("invalid_base64")
        end

        set nha_bytes_out to []
        set nha_i to 0
        set nha_seen_pad to no
        while nha_i < nha_len
            set nha_chunk to text.slice(encoded, nha_i, 4)
            set nha_c0 to text.slice(nha_chunk, 0, 1)
            set nha_c1 to text.slice(nha_chunk, 1, 1)
            set nha_c2 to text.slice(nha_chunk, 2, 1)
            set nha_c3 to text.slice(nha_chunk, 3, 1)

            if nha_c0 is "=" or nha_c1 is "=" then
                give back _nha_err("invalid_base64")
            end

            set nha_v0 to _nha_b64_val(nha_c0)
            set nha_v1 to _nha_b64_val(nha_c1)
            if nha_v0 is nothing or nha_v1 is nothing then
                give back _nha_err("invalid_base64")
            end

            if nha_c2 is "=" then
                if nha_c3 is not "=" then
                    give back _nha_err("invalid_base64")
                end
                if nha_i + 4 is not nha_len then
                    give back _nha_err("invalid_base64")
                end
                if (nha_v1 % 16) is not 0 then
                    give back _nha_err("invalid_base64")
                end
                set nha_b0 to (nha_v0 * 4) + math.floor(nha_v1 / 16)
                set nha_bytes_out to push(nha_bytes_out, nha_b0)
                set nha_seen_pad to yes
            else
                set nha_v2 to _nha_b64_val(nha_c2)
                if nha_v2 is nothing then
                    give back _nha_err("invalid_base64")
                end
                if nha_c3 is "=" then
                    if nha_i + 4 is not nha_len then
                        give back _nha_err("invalid_base64")
                    end
                    if (nha_v2 % 4) is not 0 then
                        give back _nha_err("invalid_base64")
                    end
                    set nha_b0 to (nha_v0 * 4) + math.floor(nha_v1 / 16)
                    set nha_b1 to ((nha_v1 % 16) * 16) + math.floor(nha_v2 / 4)
                    set nha_bytes_out to push(nha_bytes_out, nha_b0)
                    set nha_bytes_out to push(nha_bytes_out, nha_b1)
                    set nha_seen_pad to yes
                else
                    if nha_seen_pad then
                        give back _nha_err("invalid_base64")
                    end
                    set nha_v3 to _nha_b64_val(nha_c3)
                    if nha_v3 is nothing then
                        give back _nha_err("invalid_base64")
                    end
                    set nha_b0 to (nha_v0 * 4) + math.floor(nha_v1 / 16)
                    set nha_b1 to ((nha_v1 % 16) * 16) + math.floor(nha_v2 / 4)
                    set nha_b2 to ((nha_v2 % 4) * 64) + nha_v3
                    set nha_bytes_out to push(nha_bytes_out, nha_b0)
                    set nha_bytes_out to push(nha_bytes_out, nha_b1)
                    set nha_bytes_out to push(nha_bytes_out, nha_b2)
                end
            end

            set nha_i to nha_i + 4
        end

        set nha_decoded to ""
        try
            set nha_decoded to bytes.text(nha_bytes_out)
        catch nha_decode_err
            give back _nha_err("invalid_base64")
        end
        give back {ok: yes, value: nha_decoded, bytes: nha_bytes_out}
    end

    to _nha_b64_encode_bytes(byte_list)
        set nha_out to ""
        set nha_i to 0
        set nha_n to length(byte_list)
        while nha_i < nha_n
            set nha_b0 to byte_list[nha_i]
            set nha_b1 to 0
            set nha_b2 to 0
            set nha_has_b1 to no
            set nha_has_b2 to no
            if nha_i + 1 < nha_n then
                set nha_b1 to byte_list[nha_i + 1]
                set nha_has_b1 to yes
            end
            if nha_i + 2 < nha_n then
                set nha_b2 to byte_list[nha_i + 2]
                set nha_has_b2 to yes
            end

            set nha_i0 to math.floor(nha_b0 / 4)
            set nha_i1 to ((nha_b0 % 4) * 16)
            if nha_has_b1 then
                set nha_i1 to nha_i1 + math.floor(nha_b1 / 16)
            end
            set nha_out to nha_out + text.slice(NHA_B64_ALPHABET, nha_i0, 1)
            set nha_out to nha_out + text.slice(NHA_B64_ALPHABET, nha_i1, 1)

            if nha_has_b1 then
                set nha_i2 to ((nha_b1 % 16) * 4)
                if nha_has_b2 then
                    set nha_i2 to nha_i2 + math.floor(nha_b2 / 64)
                end
                set nha_out to nha_out + text.slice(NHA_B64_ALPHABET, nha_i2, 1)
                if nha_has_b2 then
                    set nha_i3 to nha_b2 % 64
                    set nha_out to nha_out + text.slice(NHA_B64_ALPHABET, nha_i3, 1)
                else
                    set nha_out to nha_out + "="
                end
            else
                set nha_out to nha_out + "=="
            end

            set nha_i to nha_i + 3
        end
        give back nha_out
    end

    to _nha_split_scheme(header)
        if not is_text(header) then
            give back _nha_err("invalid_header")
        end
        if _nha_has_control(header) then
            give back _nha_err("invalid_header")
        end
        set nha_space to text.index_of(header, " ")
        if nha_space is nothing then
            give back _nha_err("invalid_header")
        end
        if nha_space is 0 then
            give back _nha_err("invalid_header")
        end
        set nha_rest to text.slice(header, nha_space + 1, length(header) - nha_space - 1)
        if length(nha_rest) is 0 then
            give back _nha_err("invalid_header")
        end
        if text.slice(nha_rest, 0, 1) is " " then
            give back _nha_err("invalid_header")
        end
        set nha_scheme to text.slice(header, 0, nha_space)
        give back {ok: yes, scheme: nha_scheme, credentials: nha_rest}
    end

    to decode_basic(encoded)
        set nha_dec to _nha_b64_decode_strict(encoded)
        if nha_dec.ok is no then
            give back _nha_err("invalid_basic_credentials")
        end
        set nha_plain to nha_dec.value
        if not _nha_is_ascii(nha_plain) then
            give back _nha_err("invalid_basic_credentials")
        end
        if _nha_has_control(nha_plain) then
            give back _nha_err("invalid_basic_credentials")
        end
        set nha_colon to text.index_of(nha_plain, ":")
        if nha_colon is nothing then
            give back _nha_err("invalid_basic_credentials")
        end
        set nha_user to text.slice(nha_plain, 0, nha_colon)
        set nha_pass to text.slice(nha_plain, nha_colon + 1, length(nha_plain) - nha_colon - 1)
        give back {ok: yes, scheme: "Basic", user: nha_user, password: nha_pass}
    end

    to encode_basic(user, password)
        if not is_text(user) or not is_text(password) then
            give back _nha_err("invalid_basic_input")
        end
        if not _nha_is_ascii(user) or not _nha_is_ascii(password) then
            give back _nha_err("invalid_basic_input")
        end
        if _nha_has_control(user) or _nha_has_control(password) then
            give back _nha_err("invalid_basic_input")
        end
        if text.index_of(user, ":") is not nothing then
            give back _nha_err("invalid_basic_input")
        end
        set nha_plain to user + ":" + password
        set nha_bytes to bytes.from_text(nha_plain)
        set nha_encoded to _nha_b64_encode_bytes(nha_bytes)
        give back {ok: yes, value: "Basic " + nha_encoded, credentials: nha_encoded}
    end

    to is_valid_token(token)
        if not is_text(token) then
            give back no
        end
        if length(token) is 0 then
            give back no
        end
        if not _nha_is_ascii(token) then
            give back no
        end
        if _nha_has_whitespace(token) then
            give back no
        end
        set nha_i to 0
        while nha_i < length(token)
            set nha_ch to text.slice(token, nha_i, 1)
            if text.index_of(NHA_B64TOKEN, nha_ch) is nothing then
                give back no
            end
            set nha_i to nha_i + 1
        end
        give back yes
    end

    to parse_bearer(header)
        set nha_parts to _nha_split_scheme(header)
        if nha_parts.ok is no then
            give back _nha_err("invalid_bearer_header")
        end
        if _nha_lower(nha_parts.scheme) is not "bearer" then
            give back _nha_err("invalid_bearer_scheme")
        end
        set nha_token to nha_parts.credentials
        if is_valid_token(nha_token) is no then
            give back _nha_err("invalid_bearer_token")
        end
        give back {ok: yes, scheme: "Bearer", token: nha_token}
    end

    to parse_authorization(header)
        set nha_parts to _nha_split_scheme(header)
        if nha_parts.ok is no then
            give back _nha_err("invalid_authorization")
        end
        set nha_scheme to _nha_lower(nha_parts.scheme)
        if nha_scheme is "basic" then
            give back decode_basic(nha_parts.credentials)
        end
        if nha_scheme is "bearer" then
            set nha_token to nha_parts.credentials
            if is_valid_token(nha_token) is no then
                give back _nha_err("invalid_bearer_token")
            end
            give back {ok: yes, scheme: "Bearer", token: nha_token}
        end
        give back _nha_err("unsupported_scheme")
    end

    to redact_header(header)
        if not is_text(header) then
            give back "<invalid>"
        end
        set nha_parts to _nha_split_scheme(header)
        if nha_parts.ok is no then
            give back "<redacted>"
        end
        set nha_scheme to nha_parts.scheme
        set nha_lower_scheme to _nha_lower(nha_scheme)
        if nha_lower_scheme is "basic" then
            give back "Basic <redacted>"
        end
        if nha_lower_scheme is "bearer" then
            set nha_token to nha_parts.credentials
            if length(nha_token) <= 4 then
                give back "Bearer <redacted>"
            end
            set nha_tail to text.slice(nha_token, length(nha_token) - 4, 4)
            give back "Bearer <redacted:" + nha_tail + ">"
        end
        give back nha_scheme + " <redacted>"
    end
end
