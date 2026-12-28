// net_email_validate - pure Redblue email address validation and normalization.
//
// Validation follows the RFC 5321 and RFC 5322 addr-spec rules for ASCII
// addresses. The local part is a dot-atom or a quoted-string; the domain is a
// DNS hostname of LDH labels. Addresses are limited to 254 octets, local parts
// to 64 octets, and domains to 253 octets.
//
// Contract:
//   * is_email is strict: it validates the exact addr-spec without trimming.
//   * normalize_email trims only surrounding ASCII spaces, validates strictly,
//     and lowercases the domain.
//   * split_email is a strict ASCII/control-free structural splitter that trims
//     only surrounding ASCII spaces; it rejects non-ASCII and control input.
//   * Component helpers validate their exact input and never trim padding.
//   * Every byte/ASCII gate uses a single byte-safe UTF-8 scan and fails closed
//     on malformed UTF-8 instead of throwing or slicing by mismatched lengths.
//
// Every local is prefixed so a nested helper cannot overwrite a caller's
// binding.

module net_email_validate
    constant NE_ATEXT to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!#$%&'*+-/=?^_`{|}~"

    // RFC 5321 path limits and RFC 1035 hostname limits. Named constants keep
    // the boundary checks in one place and make the hardening tests readable.
    constant NE_MAX_LOCAL_OCTETS to 64
    constant NE_MAX_DOMAIN_OCTETS to 253
    constant NE_MAX_LABEL_OCTETS to 63
    constant NE_MAX_ADDRESS_OCTETS to 254

    // Bound the raw text a caller can hand to the scanning helpers. A valid
    // address is at most 254 octets; this leaves ample room for ASCII padding
    // while preventing multi-megabyte inputs from being scanned repeatedly.
    constant NE_MAX_RAW_INPUT_CHARS to 65536

    to ne_ascii_bytes(ab_text)
        if not is_text(ab_text) then
            give back nothing
        end
        try
            set ab_bytes to bytes_from_text(ab_text)
        catch ab_problem
            give back nothing
        end
        set ab_byte_length to length(ab_bytes)
        // ASCII text has exactly one UTF-8 byte per character. Any multi-byte
        // scalar, malformed UTF-8 sequence, or length mismatch fails closed.
        if ab_byte_length is not length(ab_text) then
            give back nothing
        end
        set ab_index to 0
        while ab_index < ab_byte_length
            if ab_bytes[ab_index] >= 128 then
                give back nothing
            end
            set ab_index to ab_index + 1
        end
        give back ab_bytes
    end

    // Single-pass gate for the public APIs: encodes once, then walks the byte
    // array to reject non-ASCII, C0 controls, and DEL. Returns the byte array
    // so callers can scan indices without re-encoding the text per character.
    to ne_clean_ascii_bytes(cab_text)
        if not is_text(cab_text) then
            give back nothing
        end
        try
            set cab_bytes to bytes_from_text(cab_text)
        catch cab_problem
            give back nothing
        end
        set cab_byte_length to length(cab_bytes)
        if cab_byte_length is not length(cab_text) then
            give back nothing
        end
        set cab_index to 0
        while cab_index < cab_byte_length
            set cab_code to cab_bytes[cab_index]
            if cab_code >= 128 then
                give back nothing
            end
            if cab_code < 32 then
                give back nothing
            end
            if cab_code is 127 then
                give back nothing
            end
            set cab_index to cab_index + 1
        end
        give back cab_bytes
    end

    to ne_char_code(cc_character)
        try
            set cc_bytes to bytes_from_text(cc_character)
        catch cc_problem
            give back 256
        end
        if length(cc_bytes) is 1 then
            give back cc_bytes[0]
        end
        give back 256
    end

    to ne_is_ascii_text(iat_text)
        if ne_ascii_bytes(iat_text) is nothing then
            give back no
        end
        give back yes
    end

    to ne_has_control_text(hct_text)
        set hct_bytes to ne_ascii_bytes(hct_text)
        // Fail closed: non-text, non-ASCII, or malformed UTF-8 cannot be
        // treated as control-free by a control gate.
        if hct_bytes is nothing then
            give back yes
        end
        set hct_index to 0
        while hct_index < length(hct_bytes)
            set hct_code to hct_bytes[hct_index]
            if hct_code < 32 then
                give back yes
            end
            if hct_code is 127 then
                give back yes
            end
            set hct_index to hct_index + 1
        end
        give back no
    end

    // Index-based trim over already-encoded ASCII bytes. Returns the half-open
    // span of non-space bytes without slicing per character.
    to ne_trim_range_bytes(trb_bytes)
        set trb_length to length(trb_bytes)
        set trb_start to 0
        set trb_end to trb_length
        while trb_start < trb_end
            if trb_bytes[trb_start] is not 32 then
                break
            end
            set trb_start to trb_start + 1
        end
        while trb_end > trb_start
            if trb_bytes[trb_end - 1] is not 32 then
                break
            end
            set trb_end to trb_end - 1
        end
        give back {start: trb_start, stop: trb_end}
    end

    to ne_trim_ascii_space(ts_text)
        if not is_text(ts_text) then
            give back ""
        end
        set ts_bytes to ne_ascii_bytes(ts_text)
        if ts_bytes is nothing then
            give back ""
        end
        set ts_range to ne_trim_range_bytes(ts_bytes)
        if ts_range.stop is ts_range.start then
            give back ""
        end
        give back text.slice(ts_text, ts_range.start, ts_range.stop - ts_range.start)
    end

    to ne_find_separator_bytes(fsb_bytes, fsb_start, fsb_end)
        set fsb_in_quotes to no
        set fsb_escaped to no
        set fsb_at to nothing
        set fsb_index to fsb_start
        while fsb_index < fsb_end
            set fsb_code to fsb_bytes[fsb_index]
            if fsb_escaped then
                set fsb_escaped to no
            else if fsb_in_quotes is yes and fsb_code is 92 then
                set fsb_escaped to yes
            else if fsb_code is 34 then
                if fsb_in_quotes is yes then
                    set fsb_in_quotes to no
                else
                    set fsb_in_quotes to yes
                end
            else if fsb_in_quotes is no and fsb_code is 64 then
                set fsb_at to fsb_index
            end
            set fsb_index to fsb_index + 1
        end
        give back fsb_at
    end

    to ne_find_separator(fs_address)
        // Keep the scanner self-bounded even if a future caller forgets the
        // public raw-input guard. The accepted set is unchanged.
        if not is_text(fs_address) then
            give back nothing
        end
        if length(fs_address) > NE_MAX_RAW_INPUT_CHARS then
            give back nothing
        end
        set fs_bytes to ne_ascii_bytes(fs_address)
        if fs_bytes is nothing then
            give back nothing
        end
        give back ne_find_separator_bytes(fs_bytes, 0, length(fs_bytes))
    end

    to ne_split_core_span(scs_address, scs_bytes, scs_start, scs_end)
        // Input must already be non-empty, strictly ASCII, control-free, and
        // trimmed of ASCII spaces in the given span. This keeps slicing
        // indices byte-safe and avoids re-encoding the address.
        set scs_at to ne_find_separator_bytes(scs_bytes, scs_start, scs_end)
        if scs_at is nothing then
            give back nothing
        end
        set scs_local to text.slice(scs_address, scs_start, scs_at - scs_start)
        set scs_domain to text.slice(scs_address, scs_at + 1, scs_end - scs_at - 1)
        if length(scs_local) is 0 then
            give back nothing
        end
        if length(scs_domain) is 0 then
            give back nothing
        end
        give back {local: scs_local, domain: scs_domain}
    end

    to ne_split_core(sc_address)
        set sc_bytes to ne_ascii_bytes(sc_address)
        if sc_bytes is nothing then
            give back nothing
        end
        give back ne_split_core_span(sc_address, sc_bytes, 0, length(sc_bytes))
    end

    to split_email(se_address)
        if not is_text(se_address) then
            give back nothing
        end
        if length(se_address) > NE_MAX_RAW_INPUT_CHARS then
            give back nothing
        end
        set se_bytes to ne_clean_ascii_bytes(se_address)
        if se_bytes is nothing then
            give back nothing
        end
        set se_range to ne_trim_range_bytes(se_bytes)
        if se_range.stop is se_range.start then
            give back nothing
        end
        give back ne_split_core_span(se_address, se_bytes, se_range.start, se_range.stop)
    end

    to ne_is_atext_code(aec_code)
        if aec_code >= 48 and aec_code <= 57 then
            give back yes
        end
        if aec_code >= 65 and aec_code <= 90 then
            give back yes
        end
        if aec_code >= 97 and aec_code <= 122 then
            give back yes
        end
        if aec_code is 33 then
            give back yes
        end
        if aec_code is 35 or aec_code is 36 or aec_code is 37 then
            give back yes
        end
        if aec_code is 38 or aec_code is 39 or aec_code is 42 then
            give back yes
        end
        if aec_code is 43 or aec_code is 45 or aec_code is 47 then
            give back yes
        end
        if aec_code is 61 or aec_code is 63 or aec_code is 94 then
            give back yes
        end
        if aec_code is 95 or aec_code is 96 then
            give back yes
        end
        if aec_code is 123 or aec_code is 124 then
            give back yes
        end
        if aec_code is 125 or aec_code is 126 then
            give back yes
        end
        give back no
    end

    to ne_is_atext(aec_character)
        if text.index_of(NE_ATEXT, aec_character) is not nothing then
            give back yes
        end
        give back no
    end

    to ne_quoted_local_bytes_valid(qlb_bytes)
        set qlb_length to length(qlb_bytes)
        // RFC 5321 Quoted-string = DQUOTE *QcontentSMTP DQUOTE and RFC 5322
        // quoted-string permit an empty body, so `""` is a valid 2-octet local.
        if qlb_length < 2 or qlb_length > NE_MAX_LOCAL_OCTETS then
            give back no
        end
        if qlb_bytes[0] is not 34 then
            give back no
        end
        if qlb_bytes[qlb_length - 1] is not 34 then
            give back no
        end
        set qlb_index to 1
        while qlb_index < qlb_length - 1
            set qlb_code to qlb_bytes[qlb_index]
            if qlb_code < 32 then
                give back no
            end
            if qlb_code > 126 then
                give back no
            end
            if qlb_code is 92 then
                set qlb_index to qlb_index + 1
                if qlb_index >= qlb_length - 1 then
                    give back no
                end
                set qlb_escaped_code to qlb_bytes[qlb_index]
                if qlb_escaped_code < 32 or qlb_escaped_code > 126 then
                    give back no
                end
            else if qlb_code is 34 then
                give back no
            end
            set qlb_index to qlb_index + 1
        end
        give back yes
    end

    to ne_quoted_local_valid(qlv_local)
        if not is_text(qlv_local) then
            give back no
        end
        set qlv_length to length(qlv_local)
        if qlv_length < 2 or qlv_length > NE_MAX_LOCAL_OCTETS then
            give back no
        end
        set qlv_bytes to ne_ascii_bytes(qlv_local)
        if qlv_bytes is nothing then
            give back no
        end
        give back ne_quoted_local_bytes_valid(qlv_bytes)
    end

    to ne_dot_atom_bytes_valid(dav_bytes)
        set dav_length to length(dav_bytes)
        if dav_length is 0 or dav_length > NE_MAX_LOCAL_OCTETS then
            give back no
        end
        if dav_bytes[0] is 46 then
            give back no
        end
        if dav_bytes[dav_length - 1] is 46 then
            give back no
        end
        set dav_previous_dot to no
        set dav_index to 0
        while dav_index < dav_length
            set dav_code to dav_bytes[dav_index]
            if dav_code is 46 then
                if dav_previous_dot then
                    give back no
                end
                set dav_previous_dot to yes
            else
                if not ne_is_atext_code(dav_code) then
                    give back no
                end
                set dav_previous_dot to no
            end
            set dav_index to dav_index + 1
        end
        give back yes
    end

    to ne_dot_atom_valid(dav_local)
        if not is_text(dav_local) then
            give back no
        end
        set dav_length to length(dav_local)
        if dav_length is 0 or dav_length > NE_MAX_LOCAL_OCTETS then
            give back no
        end
        set dav_bytes to ne_ascii_bytes(dav_local)
        if dav_bytes is nothing then
            give back no
        end
        give back ne_dot_atom_bytes_valid(dav_bytes)
    end

    to local_part_valid(lpv_local)
        if not is_text(lpv_local) then
            give back no
        end
        if length(lpv_local) < 1 then
            give back no
        end
        if length(lpv_local) > NE_MAX_LOCAL_OCTETS then
            give back no
        end
        set lpv_bytes to ne_clean_ascii_bytes(lpv_local)
        if lpv_bytes is nothing then
            give back no
        end
        if lpv_bytes[0] is 34 then
            give back ne_quoted_local_bytes_valid(lpv_bytes)
        end
        give back ne_dot_atom_bytes_valid(lpv_bytes)
    end

    to ne_label_bytes_valid(lv_bytes)
        set lv_length to length(lv_bytes)
        if lv_length < 1 or lv_length > NE_MAX_LABEL_OCTETS then
            give back no
        end
        if lv_bytes[0] is 45 then
            give back no
        end
        if lv_bytes[lv_length - 1] is 45 then
            give back no
        end
        set lv_index to 0
        while lv_index < lv_length
            set lv_code to lv_bytes[lv_index]
            if lv_code >= 48 and lv_code <= 57 then
                set lv_index to lv_index + 1
            else if lv_code >= 65 and lv_code <= 90 then
                set lv_index to lv_index + 1
            else if lv_code >= 97 and lv_code <= 122 then
                set lv_index to lv_index + 1
            else if lv_code is 45 then
                set lv_index to lv_index + 1
            else
                give back no
            end
        end
        give back yes
    end

    to ne_label_valid(lv_label)
        if not is_text(lv_label) then
            give back no
        end
        set lv_length to length(lv_label)
        if lv_length < 1 or lv_length > NE_MAX_LABEL_OCTETS then
            give back no
        end
        set lv_bytes to ne_ascii_bytes(lv_label)
        if lv_bytes is nothing then
            give back no
        end
        give back ne_label_bytes_valid(lv_bytes)
    end

    to ne_domain_bytes_valid(dpv_bytes)
        set dpv_length to length(dpv_bytes)
        if dpv_length < 1 or dpv_length > NE_MAX_DOMAIN_OCTETS then
            give back no
        end
        if dpv_bytes[0] is 46 or dpv_bytes[dpv_length - 1] is 46 then
            give back no
        end
        set dpv_label_length to 0
        set dpv_last_code to 0
        set dpv_index to 0
        while dpv_index < dpv_length
            set dpv_code to dpv_bytes[dpv_index]
            if dpv_code is 46 then
                if dpv_label_length < 1 or dpv_label_length > NE_MAX_LABEL_OCTETS then
                    give back no
                end
                if dpv_last_code is 45 then
                    give back no
                end
                set dpv_label_length to 0
            else
                if dpv_label_length is 0 and dpv_code is 45 then
                    give back no
                end
                set dpv_ldh to no
                if dpv_code >= 48 and dpv_code <= 57 then
                    set dpv_ldh to yes
                else if dpv_code >= 65 and dpv_code <= 90 then
                    set dpv_ldh to yes
                else if dpv_code >= 97 and dpv_code <= 122 then
                    set dpv_ldh to yes
                else if dpv_code is 45 then
                    set dpv_ldh to yes
                end
                if not dpv_ldh then
                    give back no
                end
                set dpv_label_length to dpv_label_length + 1
                if dpv_label_length > NE_MAX_LABEL_OCTETS then
                    give back no
                end
                set dpv_last_code to dpv_code
            end
            set dpv_index to dpv_index + 1
        end
        if dpv_label_length < 1 or dpv_label_length > NE_MAX_LABEL_OCTETS then
            give back no
        end
        if dpv_last_code is 45 then
            give back no
        end
        give back yes
    end

    to domain_part_valid(dpv_domain)
        if not is_text(dpv_domain) then
            give back no
        end
        // Reject out-of-limit lengths before the ASCII scan so a pathological
        // caller cannot force an O(n) walk of a multi-megabyte domain that is
        // already invalid. The accepted set is unchanged.
        set dpv_length to length(dpv_domain)
        if dpv_length < 1 or dpv_length > NE_MAX_DOMAIN_OCTETS then
            give back no
        end
        set dpv_bytes to ne_clean_ascii_bytes(dpv_domain)
        if dpv_bytes is nothing then
            give back no
        end
        give back ne_domain_bytes_valid(dpv_bytes)
    end

    to is_email(ie_address)
        if not is_text(ie_address) then
            give back no
        end
        if length(ie_address) > NE_MAX_RAW_INPUT_CHARS then
            give back no
        end
        if length(ie_address) is 0 then
            give back no
        end
        if length(ie_address) > NE_MAX_ADDRESS_OCTETS then
            give back no
        end
        // Strict ASCII/control-free gate before any trimming or slicing.
        set ie_bytes to ne_clean_ascii_bytes(ie_address)
        if ie_bytes is nothing then
            give back no
        end
        // Strict addr-spec contract: no surrounding whitespace is accepted.
        set ie_parts to ne_split_core_span(ie_address, ie_bytes, 0, length(ie_bytes))
        if ie_parts is nothing then
            give back no
        end
        if not local_part_valid(ie_parts.local) then
            give back no
        end
        if not domain_part_valid(ie_parts.domain) then
            give back no
        end
        give back yes
    end

    to normalize_email(ne_address)
        if not is_text(ne_address) then
            give back nothing
        end
        if length(ne_address) > NE_MAX_RAW_INPUT_CHARS then
            give back nothing
        end
        set ne_bytes to ne_clean_ascii_bytes(ne_address)
        if ne_bytes is nothing then
            give back nothing
        end
        // Normalization is the only API that tolerates ASCII space padding.
        set ne_range to ne_trim_range_bytes(ne_bytes)
        if ne_range.stop is ne_range.start then
            give back nothing
        end
        set ne_trimmed to text.slice(ne_address, ne_range.start, ne_range.stop - ne_range.start)
        if length(ne_trimmed) > NE_MAX_ADDRESS_OCTETS then
            give back nothing
        end
        if not is_email(ne_trimmed) then
            give back nothing
        end
        set ne_parts to ne_split_core(ne_trimmed)
        if ne_parts is nothing then
            give back nothing
        end
        give back ne_parts.local + "@" + text.lowercase(ne_parts.domain)
    end

    export is_email, normalize_email, split_email, local_part_valid, domain_part_valid
end
