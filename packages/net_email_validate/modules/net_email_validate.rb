// net_email_validate - pure Redblue email address validation and normalization.
//
// Validation follows the RFC 5321 and RFC 5322 addr-spec rules for ASCII
// addresses. The local part is a dot-atom or a quoted-string; the domain is a
// DNS hostname of LDH labels. Addresses are limited to 254 octets, local parts
// to 64 octets, and domains to 253 octets.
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

    to ne_char_code(cc_character)
        set cc_bytes to bytes_from_text(cc_character)
        if length(cc_bytes) is 1 then
            give back cc_bytes[0]
        end
        give back 256
    end

    to ne_is_ascii_text(iat_text)
        set iat_index to 0
        while iat_index < length(iat_text)
            if ne_char_code(text.slice(iat_text, iat_index, 1)) >= 128 then
                give back no
            end
            set iat_index to iat_index + 1
        end
        give back yes
    end

    to ne_has_control_text(hct_text)
        set hct_index to 0
        while hct_index < length(hct_text)
            set hct_code to ne_char_code(text.slice(hct_text, hct_index, 1))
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

    to ne_find_separator(fs_address)
        // Keep the scanner self-bounded even if a future caller forgets the
        // public raw-input guard. The accepted set is unchanged.
        if length(fs_address) > NE_MAX_RAW_INPUT_CHARS then
            give back nothing
        end
        set fs_in_quotes to no
        set fs_escaped to no
        set fs_at to nothing
        set fs_index to 0
        while fs_index < length(fs_address)
            set fs_character to text.slice(fs_address, fs_index, 1)
            if fs_escaped then
                set fs_escaped to no
            else if fs_in_quotes is yes and fs_character is "\\" then
                set fs_escaped to yes
            else if fs_character is "\"" then
                if fs_in_quotes is yes then
                    set fs_in_quotes to no
                else
                    set fs_in_quotes to yes
                end
            else if fs_in_quotes is no and fs_character is "@" then
                set fs_at to fs_index
            end
            set fs_index to fs_index + 1
        end
        give back fs_at
    end

    to split_email(se_address)
        if not is_text(se_address) then
            give back nothing
        end
        if length(se_address) > NE_MAX_RAW_INPUT_CHARS then
            give back nothing
        end
        set se_text to text.trim(se_address)
        set se_at to ne_find_separator(se_text)
        if se_at is nothing then
            give back nothing
        end
        set se_local to text.slice(se_text, 0, se_at)
        set se_domain to text.slice(se_text, se_at + 1, length(se_text) - se_at - 1)
        if length(se_local) is 0 then
            give back nothing
        end
        if length(se_domain) is 0 then
            give back nothing
        end
        give back {local: se_local, domain: se_domain}
    end

    to ne_is_atext(aec_character)
        if text.index_of(NE_ATEXT, aec_character) is not nothing then
            give back yes
        end
        give back no
    end

    to ne_quoted_local_valid(qlv_local)
        set qlv_length to length(qlv_local)
        if qlv_length < 3 or qlv_length > NE_MAX_LOCAL_OCTETS then
            give back no
        end
        if text.slice(qlv_local, 0, 1) is not "\"" then
            give back no
        end
        if text.slice(qlv_local, qlv_length - 1, 1) is not "\"" then
            give back no
        end
        set qlv_index to 1
        while qlv_index < qlv_length - 1
            set qlv_character to text.slice(qlv_local, qlv_index, 1)
            set qlv_code to ne_char_code(qlv_character)
            if qlv_code < 32 then
                give back no
            end
            if qlv_code > 126 then
                give back no
            end
            if qlv_character is "\\" then
                set qlv_index to qlv_index + 1
                if qlv_index >= qlv_length - 1 then
                    give back no
                end
                set qlv_escaped_code to ne_char_code(text.slice(qlv_local, qlv_index, 1))
                if qlv_escaped_code < 32 or qlv_escaped_code > 126 then
                    give back no
                end
            else if qlv_character is "\"" then
                give back no
            end
            set qlv_index to qlv_index + 1
        end
        give back yes
    end

    to ne_dot_atom_valid(dav_local)
        set dav_length to length(dav_local)
        if dav_length is 0 or dav_length > NE_MAX_LOCAL_OCTETS then
            give back no
        end
        if starts_with(dav_local, ".") then
            give back no
        end
        if ends_with(dav_local, ".") then
            give back no
        end
        if contains(dav_local, "..") then
            give back no
        end
        set dav_index to 0
        while dav_index < length(dav_local)
            set dav_character to text.slice(dav_local, dav_index, 1)
            if dav_character is not "." then
                if not ne_is_atext(dav_character) then
                    give back no
                end
            end
            set dav_index to dav_index + 1
        end
        give back yes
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
        if not ne_is_ascii_text(lpv_local) then
            give back no
        end
        if starts_with(lpv_local, "\"") then
            give back ne_quoted_local_valid(lpv_local)
        end
        give back ne_dot_atom_valid(lpv_local)
    end

    to ne_label_valid(lv_label)
        set lv_length to length(lv_label)
        if lv_length < 1 or lv_length > NE_MAX_LABEL_OCTETS then
            give back no
        end
        if starts_with(lv_label, "-") then
            give back no
        end
        if ends_with(lv_label, "-") then
            give back no
        end
        set lv_index to 0
        while lv_index < lv_length
            set lv_code to ne_char_code(text.slice(lv_label, lv_index, 1))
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
        if not ne_is_ascii_text(dpv_domain) then
            give back no
        end
        if starts_with(dpv_domain, ".") then
            give back no
        end
        if ends_with(dpv_domain, ".") then
            give back no
        end
        if contains(dpv_domain, "..") then
            give back no
        end
        for each dpv_label in text.split(dpv_domain, ".")
            if not ne_label_valid(dpv_label) then
                give back no
            end
        end
        give back yes
    end

    to is_email(ie_address)
        if not is_text(ie_address) then
            give back no
        end
        if length(ie_address) > NE_MAX_RAW_INPUT_CHARS then
            give back no
        end
        if ne_has_control_text(ie_address) then
            give back no
        end
        if not ne_is_ascii_text(ie_address) then
            give back no
        end
        set ie_trimmed to text.trim(ie_address)
        if length(ie_trimmed) is 0 then
            give back no
        end
        if length(ie_trimmed) > NE_MAX_ADDRESS_OCTETS then
            give back no
        end
        if not ne_is_ascii_text(ie_trimmed) then
            give back no
        end
        set ie_parts to split_email(ie_trimmed)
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
        if not is_email(ne_address) then
            give back nothing
        end
        set ne_parts to split_email(ne_address)
        if ne_parts is nothing then
            give back nothing
        end
        give back ne_parts.local + "@" + text.lowercase(ne_parts.domain)
    end

    export is_email, normalize_email, split_email, local_part_valid, domain_part_valid
end
