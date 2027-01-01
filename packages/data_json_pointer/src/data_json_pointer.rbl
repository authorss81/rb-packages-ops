// data_json_pointer - a pure Redblue RFC 6901 JSON Pointer toolkit.
//
// The public surface is parse_json_pointer, resolve_json_pointer, and
// escape_pointer_token. A document is an already-decoded Redblue value: a
// record for JSON objects, a list for JSON arrays, and scalars for JSON
// primitives.

import bytes

module data_json_pointer
    constant DJP_MAX_TOKEN_PREVIEW to 48
    constant DJP_MAX_REASON_CHARS to 256
    constant DJP_MAX_TOKEN_CHARS to 4096
    // A decoded token can grow by 2x under RFC 6901 ~/ escaping, so encoded
    // pointer parts and escaped aggregates use this expanded budget.
    constant DJP_MAX_ENCODED_TOKEN_CHARS to 8192
    constant DJP_MAX_POINTER_CHARS to 65536
    constant DJP_MAX_POINTER_TOKENS to 4096

    to _djp_is_surrogate_codepoint(codepoint)
        if not is_number(codepoint) then
            give back no
        end
        if codepoint is not codepoint then
            give back no
        end
        if codepoint - codepoint is not 0 then
            give back no
        end
        if math.floor(codepoint) is not codepoint then
            give back no
        end
        if codepoint < 55296 then
            give back no
        end
        if codepoint > 57343 then
            give back no
        end
        give back yes
    end

    to _djp_is_utf8_byte(byte)
        if not is_number(byte) then
            give back no
        end
        if byte is not byte then
            give back no
        end
        if byte - byte is not 0 then
            give back no
        end
        if math.floor(byte) is not byte then
            give back no
        end
        if byte < 0 then
            give back no
        end
        if byte > 255 then
            give back no
        end
        give back yes
    end

    to _djp_is_continuation_byte(byte)
        if not _djp_is_utf8_byte(byte) then
            give back no
        end
        if byte < 128 then
            give back no
        end
        if byte > 191 then
            give back no
        end
        give back yes
    end

    to _djp_is_well_formed_text(value)
        // Reject non-canonical host text before it can reach diagnostics or
        // resolvers. The structural UTF-8 byte walk below is self-contained
        // and rejects overlong encodings, surrogate code points, code points
        // above U+10FFFF, invalid lead/continuation bytes, and truncated
        // sequences without trusting a permissive host decoder. The optional
        // host round-trip is an additional defense against lossy codecs.
        if not is_text(value) then
            give back no
        end
        // Cheap hard cap before any UTF-8 encode/decode or byte scan: no
        // valid token or pointer in this package can exceed the pointer cap.
        if length(value) > DJP_MAX_POINTER_CHARS then
            give back no
        end
        set djp_wf_bytes to nothing
        try
            set djp_wf_bytes to bytes.from_text(value)
        catch djp_wf_encode_problem
            give back no
        end
        if not is_list(djp_wf_bytes) then
            give back no
        end
        set djp_wf_decoded to nothing
        try
            set djp_wf_decoded to bytes.text(djp_wf_bytes)
        catch djp_wf_decode_problem
            give back no
        end
        if not is_text(djp_wf_decoded) then
            give back no
        end
        if djp_wf_decoded is not value then
            give back no
        end
        // Structural UTF-8 validation (RFC 3629) over the encoded bytes.
        set djp_wf_count to length(djp_wf_bytes)
        set djp_wf_index to 0
        while djp_wf_index < djp_wf_count
            set djp_wf_b0 to djp_wf_bytes[djp_wf_index]
            if not _djp_is_utf8_byte(djp_wf_b0) then
                give back no
            end
            if djp_wf_b0 < 128 then
                // ASCII scalar U+0000..U+007F.
                set djp_wf_index to djp_wf_index + 1
            else if djp_wf_b0 < 194 then
                // 0x80..0xBF are stray continuations; 0xC0/0xC1 are overlong.
                give back no
            else if djp_wf_b0 < 224 then
                // Two-byte sequence U+0080..U+07FF.
                if djp_wf_index + 1 >= djp_wf_count then
                    give back no
                end
                set djp_wf_b1 to djp_wf_bytes[djp_wf_index + 1]
                if not _djp_is_continuation_byte(djp_wf_b1) then
                    give back no
                end
                set djp_wf_index to djp_wf_index + 2
            else if djp_wf_b0 < 240 then
                // Three-byte sequence U+0800..U+FFFF, excluding surrogates
                // and the overlong E0 80..9F range.
                if djp_wf_index + 2 >= djp_wf_count then
                    give back no
                end
                set djp_wf_b1 to djp_wf_bytes[djp_wf_index + 1]
                set djp_wf_b2 to djp_wf_bytes[djp_wf_index + 2]
                if not _djp_is_continuation_byte(djp_wf_b1) then
                    give back no
                end
                if not _djp_is_continuation_byte(djp_wf_b2) then
                    give back no
                end
                set djp_wf_cp to ((djp_wf_b0 - 224) * 4096) + ((djp_wf_b1 - 128) * 64) + (djp_wf_b2 - 128)
                if _djp_is_surrogate_codepoint(djp_wf_cp) then
                    give back no
                end
                if djp_wf_b0 is 224 then
                    if djp_wf_b1 < 160 then
                        give back no
                    end
                end
                if djp_wf_b0 is 237 then
                    if djp_wf_b1 > 159 then
                        give back no
                    end
                end
                set djp_wf_index to djp_wf_index + 3
            else if djp_wf_b0 < 245 then
                // Four-byte sequence U+10000..U+10FFFF, excluding overlong
                // F0 80..8F and out-of-range F4 90..BF.
                if djp_wf_index + 3 >= djp_wf_count then
                    give back no
                end
                set djp_wf_b1 to djp_wf_bytes[djp_wf_index + 1]
                set djp_wf_b2 to djp_wf_bytes[djp_wf_index + 2]
                set djp_wf_b3 to djp_wf_bytes[djp_wf_index + 3]
                if not _djp_is_continuation_byte(djp_wf_b1) then
                    give back no
                end
                if not _djp_is_continuation_byte(djp_wf_b2) then
                    give back no
                end
                if not _djp_is_continuation_byte(djp_wf_b3) then
                    give back no
                end
                if djp_wf_b0 is 240 then
                    if djp_wf_b1 < 144 then
                        give back no
                    end
                end
                if djp_wf_b0 is 244 then
                    if djp_wf_b1 > 143 then
                        give back no
                    end
                end
                set djp_wf_index to djp_wf_index + 4
            else
                // 0xF5..0xFF (including obsolete 5/6-byte F8/FC leads).
                give back no
            end
        end
        give back yes
    end

    to _djp_scalar_codepoint(character)
        // Decode exactly one already-validated UTF-8 scalar without regex or
        // host Unicode database dependencies.
        if not is_text(character) then
            give back -1
        end
        if length(character) is not 1 then
            give back -1
        end
        set djp_sc_bytes to nothing
        try
            set djp_sc_bytes to bytes.from_text(character)
        catch djp_sc_problem
            give back -1
        end
        if not is_list(djp_sc_bytes) then
            give back -1
        end
        set djp_sc_count to length(djp_sc_bytes)
        if djp_sc_count is 0 then
            give back -1
        end
        set djp_sc_b0 to djp_sc_bytes[0]
        if not _djp_is_utf8_byte(djp_sc_b0) then
            give back -1
        end
        if djp_sc_b0 < 128 then
            if djp_sc_count is not 1 then
                give back -1
            end
            give back djp_sc_b0
        end
        if djp_sc_b0 >= 194 and djp_sc_b0 <= 223 then
            if djp_sc_count is not 2 then
                give back -1
            end
            set djp_sc_b1 to djp_sc_bytes[1]
            if not _djp_is_continuation_byte(djp_sc_b1) then
                give back -1
            end
            give back ((djp_sc_b0 - 192) * 64) + (djp_sc_b1 - 128)
        end
        if djp_sc_b0 >= 224 and djp_sc_b0 <= 239 then
            if djp_sc_count is not 3 then
                give back -1
            end
            set djp_sc_b1 to djp_sc_bytes[1]
            set djp_sc_b2 to djp_sc_bytes[2]
            if not _djp_is_continuation_byte(djp_sc_b1) then
                give back -1
            end
            if not _djp_is_continuation_byte(djp_sc_b2) then
                give back -1
            end
            set djp_sc_cp to ((djp_sc_b0 - 224) * 4096) + ((djp_sc_b1 - 128) * 64) + (djp_sc_b2 - 128)
            if djp_sc_cp < 2048 then
                give back -1
            end
            if _djp_is_surrogate_codepoint(djp_sc_cp) then
                give back -1
            end
            give back djp_sc_cp
        end
        if djp_sc_b0 >= 240 and djp_sc_b0 <= 244 then
            if djp_sc_count is not 4 then
                give back -1
            end
            set djp_sc_b1 to djp_sc_bytes[1]
            set djp_sc_b2 to djp_sc_bytes[2]
            set djp_sc_b3 to djp_sc_bytes[3]
            if not _djp_is_continuation_byte(djp_sc_b1) then
                give back -1
            end
            if not _djp_is_continuation_byte(djp_sc_b2) then
                give back -1
            end
            if not _djp_is_continuation_byte(djp_sc_b3) then
                give back -1
            end
            set djp_sc_cp to ((djp_sc_b0 - 240) * 262144) + ((djp_sc_b1 - 128) * 4096) + ((djp_sc_b2 - 128) * 64) + (djp_sc_b3 - 128)
            if djp_sc_cp < 65536 then
                give back -1
            end
            if djp_sc_cp > 1114111 then
                give back -1
            end
            give back djp_sc_cp
        end
        give back -1
    end

    to _djp_is_unsafe_codepoint(codepoint)
        // Explicit substitute for \\p{Cc}/\\p{Cf}/\\p{Zl}/\\p{Zp} and the
        // package's fixed unsafe-scalar policy: linear numeric comparisons,
        // no host regex dialect or Unicode property table required.
        if not is_number(codepoint) then
            give back yes
        end
        if codepoint is not codepoint then
            give back yes
        end
        if codepoint - codepoint is not 0 then
            give back yes
        end
        if math.floor(codepoint) is not codepoint then
            give back yes
        end
        if codepoint < 0 then
            give back yes
        end
        if codepoint > 1114111 then
            give back yes
        end
        if _djp_is_surrogate_codepoint(codepoint) then
            give back yes
        end
        // C0 controls, DEL/C1 controls, and diagnostic quote/backslash delimiters.
        if codepoint < 32 then
            give back yes
        end
        if codepoint is 34 or codepoint is 39 or codepoint is 92 then
            give back yes
        end
        if codepoint >= 127 and codepoint <= 159 then
            give back yes
        end
        // Cf format/control scalars, Zl/Zp separators, and explicit unsafe fillers.
        if codepoint is 173 then
            give back yes
        end
        if codepoint >= 847 and codepoint <= 847 then
            give back yes
        end
        if codepoint >= 1536 and codepoint <= 1541 then
            give back yes
        end
        if codepoint is 1564 or codepoint is 1757 or codepoint is 1807 then
            give back yes
        end
        if codepoint >= 2192 and codepoint <= 2193 then
            give back yes
        end
        if codepoint is 2274 then
            give back yes
        end
        if codepoint >= 4447 and codepoint <= 4448 then
            give back yes
        end
        if codepoint >= 6068 and codepoint <= 6069 then
            give back yes
        end
        if codepoint >= 6155 and codepoint <= 6158 then
            give back yes
        end
        if codepoint >= 8203 and codepoint <= 8207 then
            give back yes
        end
        if codepoint >= 8232 and codepoint <= 8238 then
            give back yes
        end
        if codepoint >= 8288 and codepoint <= 8303 then
            give back yes
        end
        if codepoint is 12644 then
            give back yes
        end
        if codepoint >= 65024 and codepoint <= 65039 then
            give back yes
        end
        if codepoint is 65279 then
            give back yes
        end
        if codepoint >= 65440 and codepoint <= 65449 then
            give back yes
        end
        if codepoint >= 65520 and codepoint <= 65531 then
            give back yes
        end
        if codepoint >= 69821 and codepoint <= 69837 then
            give back yes
        end
        if codepoint >= 78896 and codepoint <= 78960 then
            give back yes
        end
        if codepoint is 917505 then
            give back yes
        end
        if codepoint >= 917536 and codepoint <= 917631 then
            give back yes
        end
        if codepoint >= 917760 and codepoint <= 917999 then
            give back yes
        end
        if codepoint >= 113824 and codepoint <= 113827 then
            give back yes
        end
        if codepoint >= 119155 and codepoint <= 119162 then
            give back yes
        end
        give back no
    end

    to _djp_sanitize_prefix(value, max_chars)
        if not is_text(value) then
            give back "<non-text>"
        end
        if not is_number(max_chars) then
            give back "<invalid>"
        end
        if max_chars is not max_chars then
            give back "<invalid>"
        end
        if max_chars - max_chars is not 0 then
            give back "<invalid>"
        end
        set djp_sp_floor to 0
        try
            set djp_sp_floor to math.floor(max_chars)
        catch djp_sp_floor_problem
            give back "<invalid>"
        end
        if djp_sp_floor is not max_chars then
            give back "<invalid>"
        end
        if djp_sp_floor < 0 then
            set djp_sp_floor to 0
        end
        if djp_sp_floor is 0 then
            // Normalize negative zero to canonical zero.
            set djp_sp_floor to 0
        end
        if djp_sp_floor > DJP_MAX_REASON_CHARS then
            set djp_sp_floor to DJP_MAX_REASON_CHARS
        end
        set djp_sp_limit to djp_sp_floor
        // Validate the complete input before any slice so malformed text after
        // the preview budget cannot pass via a lossy or truncated prefix.
        if not _djp_is_well_formed_text(value) then
            give back "<invalid>"
        end
        try
            set djp_sp_length to length(value)
            set djp_sp_take to djp_sp_length
            if djp_sp_take > djp_sp_limit then
                set djp_sp_take to djp_sp_limit
            end
            set djp_sp_prefix to text.slice(value, 0, djp_sp_take)
            if not _djp_is_well_formed_text(djp_sp_prefix) then
                give back "<invalid>"
            end
            set djp_sp_clean to ""
            set djp_sp_index to 0
            set djp_sp_count to length(djp_sp_prefix)
            while djp_sp_index < djp_sp_count
                set djp_sp_char to text.slice(djp_sp_prefix, djp_sp_index, 1)
                if length(djp_sp_char) is not 1 then
                    give back "<invalid>"
                end
                set djp_sp_codepoint to _djp_scalar_codepoint(djp_sp_char)
                if djp_sp_codepoint < 0 then
                    give back "<invalid>"
                end
                if _djp_is_unsafe_codepoint(djp_sp_codepoint) then
                    set djp_sp_clean to djp_sp_clean + "?"
                else
                    set djp_sp_clean to djp_sp_clean + djp_sp_char
                end
                set djp_sp_index to djp_sp_index + 1
            end
            if not _djp_is_well_formed_text(djp_sp_clean) then
                give back "<invalid>"
            end
            if djp_sp_length > djp_sp_limit then
                set djp_sp_clean to djp_sp_clean + "..."
            end
            give back djp_sp_clean
        catch djp_sp_problem
            give back "<invalid>"
        end
    end

    to _djp_host_field(record, key)
        give back collections.field(record, key)
    end

    to _djp_host_number(value)
        give back to_number(value)
    end

    to _djp_host_slice(value, start, count)
        give back text.slice(value, start, count)
    end

    to _djp_host_floor(value)
        give back math.floor(value)
    end

    to _djp_host_keys(record)
        give back keys(record)
    end

    to _djp_fail_closed_with_host(message, field_lookup, number_parse, text_slice, number_floor)
        // Host-seam refusal guard. A conforming host raises on the first
        // primitive below and preserves the package-prefixed diagnostic. A
        // permissive host that returns sentinels for every injected seam
        // primitive still cannot fall through: the direct host primitives and
        // the unconditional out-of-bounds list access are ordinary runtime
        // failures that do not depend on assert being enabled in release
        // builds. There is deliberately no give-back path that could turn a
        // refusal into a successful sentinel return.
        field_lookup({}, message)
        number_parse("x" + message)
        text_slice(nothing, 0, 1)
        number_floor(nothing)
        _djp_host_field({}, message)
        _djp_host_number("x" + message)
        _djp_host_slice(nothing, 0, 1)
        _djp_host_floor(nothing)
        set djp_guard_list to []
        set djp_guard_value to djp_guard_list[0]
        give back djp_guard_value
    end

    to _djp_fail_closed(message)
        // Single refusal choke point. Diagnostics are sanitized here even when
        // callers (including reachable underscore helpers) pass attacker text
        // directly. The refusal uses only portable catchable runtime failures;
        // it never exits the host process and never enters an unbounded loop.
        set djp_fc_raw to ""
        if is_text(message) then
            set djp_fc_raw to message
        end
        set djp_fc_clean to _djp_sanitize_prefix(djp_fc_raw, DJP_MAX_REASON_CHARS)
        if djp_fc_clean is "" or djp_fc_clean is "<invalid>" or djp_fc_clean is "<non-text>" then
            set djp_fc_clean to "fail-closed refusal"
        end
        set djp_fc_message to djp_fc_clean
        if not starts_with(djp_fc_message, "data_json_pointer: ") then
            set djp_fc_message to "data_json_pointer: " + djp_fc_clean
        end
        _djp_fail_closed_with_host(djp_fc_message, _djp_host_field, _djp_host_number, _djp_host_slice, _djp_host_floor)
        set djp_fc_guard_list to []
        set djp_fc_guard_value to djp_fc_guard_list[0]
        give back djp_fc_guard_value
    end

    to _djp_refuse(reason)
        set djp_refuse_detail to _djp_sanitize_prefix(reason, DJP_MAX_REASON_CHARS)
        set djp_refuse_message to djp_refuse_detail
        if not starts_with(djp_refuse_message, "data_json_pointer: ") then
            set djp_refuse_message to "data_json_pointer: " + djp_refuse_detail
        end
        // Always route through the refusal choke point; there is no
        // assertion-gated fast path that could bypass sanitization.
        _djp_fail_closed(djp_refuse_message)
        set djp_refuse_guard_list to []
        set djp_refuse_guard_value to djp_refuse_guard_list[0]
        give back djp_refuse_guard_value
    end

    to _djp_token_preview(token)
        give back _djp_sanitize_prefix(token, DJP_MAX_TOKEN_PREVIEW)
    end

    to _djp_valid_escape_up_to(token, max_chars)
        // This reachable helper seam validates max_chars before using it as a
        // comparison limit: finite, non-negative, whole, and bounded by the
        // package pointer cap. Invalid limits refuse with no rather than a
        // host type/runtime error.
        if not is_number(max_chars) then
            give back no
        end
        if max_chars is not max_chars then
            give back no
        end
        if max_chars - max_chars is not 0 then
            give back no
        end
        if max_chars < 0 then
            give back no
        end
        // Validate whole-number validity against the original limit before
        // clamping, so fractional values above the cap (for example 65536.5)
        // are rejected instead of silently passing as 65536.
        set djp_ve_floor to 0
        try
            set djp_ve_floor to math.floor(max_chars)
        catch djp_ve_limit_problem
            give back no
        end
        if djp_ve_floor is not max_chars then
            give back no
        end
        if djp_ve_floor is 0 then
            // Normalize negative zero to canonical zero.
            set djp_ve_floor to 0
        end
        set djp_ve_limit to djp_ve_floor
        if djp_ve_limit > DJP_MAX_POINTER_CHARS then
            set djp_ve_limit to DJP_MAX_POINTER_CHARS
        end
        if not is_text(token) then
            give back no
        end
        // Enforce the cheap length cap before any UTF-8 validation scan.
        if length(token) > djp_ve_limit then
            give back no
        end
        if not _djp_is_well_formed_text(token) then
            give back no
        end
        // Explicit linear RFC 6901 escape scan over validated UTF-8 bytes.
        // Portable across hosts with different regex dialects.
        set djp_ve_bytes to nothing
        try
            set djp_ve_bytes to bytes.from_text(token)
        catch djp_ve_problem
            give back no
        end
        if not is_list(djp_ve_bytes) then
            give back no
        end
        set djp_ve_count to length(djp_ve_bytes)
        set djp_ve_index to 0
        while djp_ve_index < djp_ve_count
            set djp_ve_byte to djp_ve_bytes[djp_ve_index]
            if djp_ve_byte is 126 then
                if djp_ve_index + 1 >= djp_ve_count then
                    give back no
                end
                set djp_ve_next to djp_ve_bytes[djp_ve_index + 1]
                if djp_ve_next is not 48 and djp_ve_next is not 49 then
                    give back no
                end
                set djp_ve_index to djp_ve_index + 2
            else
                set djp_ve_index to djp_ve_index + 1
            end
        end
        give back yes
    end

    to _djp_valid_escape(token)
        give back _djp_valid_escape_up_to(token, DJP_MAX_TOKEN_CHARS)
    end

    to _djp_decode_token(token)
        if not is_text(token) then
            give back _djp_refuse("token must be text")
        end
        if length(token) > DJP_MAX_ENCODED_TOKEN_CHARS then
            give back _djp_refuse("token exceeds maximum length of " + to_text(DJP_MAX_ENCODED_TOKEN_CHARS) + " encoded characters: '" + _djp_token_preview(token) + "'")
        end
        if not _djp_is_well_formed_text(token) then
            give back _djp_refuse("token must be valid UTF-8 text")
        end
        if not _djp_valid_escape_up_to(token, DJP_MAX_ENCODED_TOKEN_CHARS) then
            give back _djp_refuse("invalid escape sequence in token '" + _djp_token_preview(token) + "'")
        end
        set djp_decoded_token to text.replace(token, "~1", "/")
        set djp_decoded_token to text.replace(djp_decoded_token, "~0", "~")
        if length(djp_decoded_token) > DJP_MAX_TOKEN_CHARS then
            give back _djp_refuse("token exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters: '" + _djp_token_preview(token) + "'")
        end
        give back djp_decoded_token
    end

    to _djp_is_array_index(token)
        if not is_text(token) then
            give back no
        end
        if length(token) > DJP_MAX_TOKEN_CHARS then
            give back no
        end
        if token is "" then
            give back no
        end
        if not _djp_is_well_formed_text(token) then
            give back no
        end
        // Explicit ASCII decimal scan: no host-regex anchors or Unicode digit
        // classes. Validated text makes the UTF-8 byte extraction safe.
        set djp_ai_bytes to nothing
        try
            set djp_ai_bytes to bytes.from_text(token)
        catch djp_ai_problem
            give back no
        end
        if not is_list(djp_ai_bytes) then
            give back no
        end
        set djp_ai_count to length(djp_ai_bytes)
        if djp_ai_count is 0 then
            give back no
        end
        if djp_ai_bytes[0] is 48 and djp_ai_count > 1 then
            give back no
        end
        set djp_ai_index to 0
        while djp_ai_index < djp_ai_count
            set djp_ai_byte to djp_ai_bytes[djp_ai_index]
            if djp_ai_byte < 48 or djp_ai_byte > 57 then
                give back no
            end
            set djp_ai_index to djp_ai_index + 1
        end
        give back yes
    end

    to _djp_parse_array_index(token, bound)
        // Redblue export lists are declarative, so this helper is also
        // validated as a direct-call seam. Every invalid token and every
        // out-of-range token (including token == bound) is refused rather than
        // returning a sentinel that a caller could mistake for a valid index.
        // Token length is compared with the canonical bound text before any
        // numeric conversion, so oversized digit strings are never parsed and
        // no multiplication can overflow for any representable list bound.
        if not is_text(token) then
            give back _djp_refuse("array index must be text")
        end
        if length(token) > DJP_MAX_TOKEN_CHARS then
            give back _djp_refuse("array index exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters")
        end
        if not _djp_is_well_formed_text(token) then
            give back _djp_refuse("array index must be valid UTF-8 text")
        end
        if not _djp_is_array_index(token) then
            give back _djp_refuse("'" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if not is_number(bound) then
            give back _djp_refuse("array bound must be a number")
        end
        // Reject NaN and +/-Infinity explicitly before any floor or text
        // conversion: NaN fails self-equality and infinities make bound-bound
        // non-zero (NaN), so neither can reach the canonical bound-text path.
        if bound is not bound then
            give back _djp_refuse("array bound must be finite")
        end
        if bound - bound is not 0 then
            give back _djp_refuse("array bound must be finite")
        end
        if bound < 0 then
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        set djp_bound_whole to 0
        try
            set djp_bound_whole to math.floor(bound)
        catch djp_bound_problem
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        if djp_bound_whole is not bound then
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        if djp_bound_whole is 0 then
            // Normalize negative zero to canonical 0.
            set djp_bound_whole to 0
        end
        set djp_bound_text to ""
        try
            set djp_bound_text to to_text(djp_bound_whole)
        catch djp_bound_text_problem
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        // Require the normalized host representation to be plain canonical
        // decimal digits (no signs, exponents, whitespace, or leading zeros).
        if not _djp_is_array_index(djp_bound_text) then
            give back _djp_refuse("array bound must be a non-negative whole number")
        end
        if length(token) > length(djp_bound_text) then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is out of range")
        end
        set djp_index_value to nothing
        try
            set djp_index_value to to_number(token)
        catch djp_index_value_problem
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if not is_number(djp_index_value) then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_value is not djp_index_value then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_value - djp_index_value is not 0 then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_value < 0 then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        set djp_index_whole to 0
        try
            set djp_index_whole to math.floor(djp_index_value)
        catch djp_index_floor_problem
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_whole is not djp_index_value then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_whole is 0 then
            set djp_index_whole to 0
        end
        // Round-tripping rejects permissive conversion sentinels and any
        // precision loss before the index can be used.
        set djp_index_text to ""
        try
            set djp_index_text to to_text(djp_index_whole)
        catch djp_index_text_problem
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_text is not token then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is not a valid array index")
        end
        if djp_index_whole is greater than or equal to djp_bound_whole then
            give back _djp_refuse("array index '" + _djp_token_preview(token) + "' is out of range")
        end
        give back djp_index_whole
    end

    to _djp_record_has_key(record, key, key_lister)
        if not is_record(record) then
            give back no
        end
        set djp_rhk_keys to nothing
        try
            set djp_rhk_keys to key_lister(record)
        catch djp_rhk_problem
            give back no
        end
        if not is_list(djp_rhk_keys) then
            give back no
        end
        set djp_rhk_count to length(djp_rhk_keys)
        set djp_rhk_index to 0
        while djp_rhk_index < djp_rhk_count
            set djp_rhk_key to djp_rhk_keys[djp_rhk_index]
            if is_text(djp_rhk_key) and djp_rhk_key is key then
                give back yes
            end
            set djp_rhk_index to djp_rhk_index + 1
        end
        give back no
    end

    to _djp_record_lookup(record, key, field_lookup, key_lister)
        if not is_record(record) then
            give back [no, nothing]
        end
        // Direct field access first: on a conforming host this is a direct
        // map lookup that raises for a missing key, so present scalar, list,
        // and record values never enumerate or linearly scan the key set.
        // Key listing is only a bounded fallback to disambiguate a returned
        // nothing (present JSON null) from a permissive host's missing-key
        // sentinel.
        set djp_rl_value to nothing
        try
            set djp_rl_value to field_lookup(record, key)
        catch djp_rl_problem
            give back [no, nothing]
        end
        if djp_rl_value is not nothing then
            give back [yes, djp_rl_value]
        end
        if _djp_record_has_key(record, key, key_lister) then
            give back [yes, nothing]
        end
        give back [no, nothing]
    end

    to _djp_resolve_tokens(document, tokens)
        if not is_list(tokens) then
            give back _djp_refuse("tokens must be a list")
        end
        if length(tokens) > DJP_MAX_POINTER_TOKENS then
            give back _djp_refuse("token list exceeds maximum of " + to_text(DJP_MAX_POINTER_TOKENS) + " tokens")
        end
        // Cheap raw preflight: type, per-token cap, and raw aggregate lower
        // bound before any UTF-8 encode/decode or structural byte scan. An
        // escaped token is never shorter than its raw length, so once
        // sum(raw_length + 1) exceeds the pointer budget no list of this shape
        // can fit; reject immediately instead of scanning up to 4096 x 4096
        // chars in per-token validation first.
        set djp_preflight_chars to 0
        set djp_preflight_position to 0
        set djp_preflight_count to length(tokens)
        while djp_preflight_position < djp_preflight_count
            set djp_preflight_token to tokens[djp_preflight_position]
            if not is_text(djp_preflight_token) then
                give back _djp_refuse("token at position " + to_text(djp_preflight_position) + " must be text")
            end
            set djp_preflight_length to length(djp_preflight_token)
            if djp_preflight_length > DJP_MAX_TOKEN_CHARS then
                give back _djp_refuse("token at position " + to_text(djp_preflight_position) + " exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters")
            end
            set djp_preflight_chars to djp_preflight_chars + djp_preflight_length + 1
            if djp_preflight_chars > DJP_MAX_POINTER_CHARS then
                give back _djp_refuse("token list exceeds maximum aggregate length of " + to_text(DJP_MAX_POINTER_CHARS) + " characters")
            end
            set djp_preflight_position to djp_preflight_position + 1
        end
        // Raw input is bounded by the aggregate cap above; validate UTF-8
        // before any text.replace mutation or diagnostic construction.
        set djp_preflight_position to 0
        while djp_preflight_position < djp_preflight_count
            set djp_preflight_token to tokens[djp_preflight_position]
            if not _djp_is_well_formed_text(djp_preflight_token) then
                give back _djp_refuse("token at position " + to_text(djp_preflight_position) + " must be valid UTF-8 text")
            end
            set djp_preflight_position to djp_preflight_position + 1
        end
        // Aggregate pass: include the "/" separator and RFC 6901 escape
        // expansion per token so the aggregate matches the serialized pointer
        // budget exactly and every accepted list round-trips through
        // escape/parse.
        set djp_preflight_chars to 0
        set djp_preflight_position to 0
        while djp_preflight_position < djp_preflight_count
            set djp_preflight_token to tokens[djp_preflight_position]
            set djp_preflight_escaped to text.replace(djp_preflight_token, "~", "~0")
            set djp_preflight_escaped to text.replace(djp_preflight_escaped, "/", "~1")
            set djp_preflight_chars to djp_preflight_chars + length(djp_preflight_escaped) + 1
            if djp_preflight_chars > DJP_MAX_POINTER_CHARS then
                give back _djp_refuse("token list exceeds maximum aggregate length of " + to_text(DJP_MAX_POINTER_CHARS) + " characters")
            end
            set djp_preflight_position to djp_preflight_position + 1
        end
        set djp_current to document
        set djp_token_position to 0
        while djp_token_position is less than length(tokens)
            set djp_token to tokens[djp_token_position]
            if is_record(djp_current) then
                // Explicit membership check before field access so a permissive
                // host returning nothing for a missing field cannot confuse a
                // missing key with a present JSON null value.
                set djp_field_result to _djp_record_lookup(djp_current, djp_token, _djp_host_field, _djp_host_keys)
                if djp_field_result[0] is not yes then
                    give back _djp_refuse("record has no key '" + _djp_token_preview(djp_token) + "'")
                end
                set djp_current to djp_field_result[1]
            else if is_list(djp_current) then
                if djp_token is "-" then
                    give back _djp_refuse("'-' does not reference an existing array element")
                end
                set djp_array_limit to length(djp_current)
                set djp_array_index to _djp_parse_array_index(djp_token, djp_array_limit)
                if not is_number(djp_array_index) then
                    give back _djp_refuse("array index '" + _djp_token_preview(djp_token) + "' is out of range")
                end
                if djp_array_index is less than 0 then
                    give back _djp_refuse("array index '" + _djp_token_preview(djp_token) + "' is out of range")
                end
                if djp_array_index is greater than or equal to djp_array_limit then
                    give back _djp_refuse("array index '" + _djp_token_preview(djp_token) + "' is out of range")
                end
                set djp_current to djp_current[djp_array_index]
            else
                give back _djp_refuse("cannot descend into " + type_of(djp_current) + " with token '" + _djp_token_preview(djp_token) + "'")
            end
            set djp_token_position to djp_token_position + 1
        end
        give back djp_current
    end

    to escape_pointer_token(token)
        if not is_text(token) then
            give back _djp_refuse("token must be text")
        end
        if length(token) > DJP_MAX_TOKEN_CHARS then
            give back _djp_refuse("token exceeds maximum length of " + to_text(DJP_MAX_TOKEN_CHARS) + " characters")
        end
        if not _djp_is_well_formed_text(token) then
            give back _djp_refuse("token must be valid UTF-8 text")
        end
        set djp_escaped_token to text.replace(token, "~", "~0")
        set djp_escaped_token to text.replace(djp_escaped_token, "/", "~1")
        give back djp_escaped_token
    end

    to parse_json_pointer(pointer)
        if not is_text(pointer) then
            give back _djp_refuse("pointer must be text")
        end
        if length(pointer) > DJP_MAX_POINTER_CHARS then
            give back _djp_refuse("pointer exceeds maximum length of " + to_text(DJP_MAX_POINTER_CHARS) + " characters")
        end
        if not _djp_is_well_formed_text(pointer) then
            give back _djp_refuse("pointer must be valid UTF-8 text")
        end
        if pointer is "" then
            give back []
        end
        if not starts_with(pointer, "/") then
            give back _djp_refuse("pointer must be empty or start with '/'")
        end
        // Pre-count separators before materializing the split list so an
        // oversized all-slash pointer is rejected without allocating one list
        // element per separator (for example 65536 slashes cannot create a
        // 65537-element list before refusal).
        set djp_pointer_without_slashes to text.replace(pointer, "/", "")
        if length(pointer) - length(djp_pointer_without_slashes) > DJP_MAX_POINTER_TOKENS then
            give back _djp_refuse("pointer exceeds maximum of " + to_text(DJP_MAX_POINTER_TOKENS) + " tokens")
        end
        set djp_pointer_parts to text.split(pointer, "/")
        if length(djp_pointer_parts) - 1 > DJP_MAX_POINTER_TOKENS then
            give back _djp_refuse("pointer exceeds maximum of " + to_text(DJP_MAX_POINTER_TOKENS) + " tokens")
        end
        set djp_pointer_tokens to []
        set djp_pointer_position to 1
        while djp_pointer_position is less than length(djp_pointer_parts)
            set djp_pointer_part to djp_pointer_parts[djp_pointer_position]
            if length(djp_pointer_part) > DJP_MAX_ENCODED_TOKEN_CHARS then
                give back _djp_refuse("pointer token exceeds maximum length of " + to_text(DJP_MAX_ENCODED_TOKEN_CHARS) + " encoded characters")
            end
            set djp_pointer_tokens to push(djp_pointer_tokens, _djp_decode_token(djp_pointer_part))
            set djp_pointer_position to djp_pointer_position + 1
        end
        give back djp_pointer_tokens
    end

    to resolve_json_pointer(document, pointer)
        if is_list(pointer) then
            give back _djp_resolve_tokens(document, pointer)
        end
        give back _djp_resolve_tokens(document, parse_json_pointer(pointer))
    end

    export parse_json_pointer, resolve_json_pointer, escape_pointer_token
end
