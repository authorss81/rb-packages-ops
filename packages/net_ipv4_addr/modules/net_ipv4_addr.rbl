// net_ipv4_addr - pure Redblue IPv4 address parsing and conversion helpers.
//
// parse_ipv4 returns the four octets of a strict dotted-decimal address as a
// list. Only ASCII space (0x20) padding at the outer edges is accepted; tabs,
// newlines, other control characters, NBSP, BOM, and Unicode whitespace are
// rejected. Raw input is length-bounded before trimming or splitting.
// ipv4_to_u32 converts text, an octet list, or an unsigned 32-bit number to an
// integer. u32_to_ipv4 renders an unsigned 32-bit integer in dotted-decimal
// form. is_private_ipv4 reports whether an address is non-global/special-use:
// RFC 1918 private, loopback, link-local, 0.0.0.0/8, CGNAT 100.64.0.0/10,
// IETF protocol assignments 192.0.0.0/24, documentation 192.0.2.0/24,
// 6to4 relay 192.88.99.0/24, benchmarking 198.18.0.0/15, documentation
// 198.51.100.0/24 and 203.0.113.0/24, multicast 224.0.0.0/4, or reserved
// 240.0.0.0/4 (including broadcast). Malformed input returns nothing so
// callers cannot mistake an invalid value for a public address.
//
// Behavior is informed by Python's ipaddress module (PSF-2.0), Rust's
// std::net::Ipv4Addr parser (MIT/Apache-2.0), and Go's net.ParseIP
// (BSD-3-Clause). This is an original pure Redblue implementation with no
// FFI or upstream source code.

module net_ipv4_addr
    constant NIP_MAX_U32 to 4294967295
    // Longest valid dotted-decimal text is 15 chars; allow up to 16 ASCII
    // space padding characters around it and reject anything larger before
    // trim/split allocation.
    constant NIP_MAX_INPUT_LENGTH to 31

    to _nip_is_finite(value)
        if not is_number(value) then
            give back no
        end
        // Guard NaN identity and subtraction so runtimes that trap non-finite
        // arithmetic return no instead of raising out of the helper.
        try
            if value is not value then
                give back no
            end
            if value - value is not 0 then
                give back no
            end
        catch nip_finite_error
            give back no
        end
        give back yes
    end

    to _nip_is_whole(value)
        if not _nip_is_finite(value) then
            give back no
        end
        set nip_whole_floor to nothing
        try
            set nip_whole_floor to math.floor(value)
        catch nip_floor_error
            give back no
        end
        if not is_number(nip_whole_floor) then
            give back no
        end
        if nip_whole_floor is not value then
            give back no
        end
        give back yes
    end

    to octet_value(value)
        if not is_text(value) then
            give back nothing
        end
        set nip_octet_length to length(value)
        if nip_octet_length is 0 then
            give back nothing
        end
        if nip_octet_length > 3 then
            give back nothing
        end
        if nip_octet_length > 1 and text.slice(value, 0, 1) is "0" then
            give back nothing
        end
        set nip_octet_index to 0
        set nip_octet_number to 0
        while nip_octet_index < nip_octet_length
            set nip_octet_character to text.slice(value, nip_octet_index, 1)
            set nip_octet_digit to text.index_of("0123456789", nip_octet_character)
            if nip_octet_digit is nothing then
                give back nothing
            end
            set nip_octet_number to nip_octet_number * 10 + nip_octet_digit
            set nip_octet_index to nip_octet_index + 1
        end
        if nip_octet_number > 255 then
            give back nothing
        end
        give back nip_octet_number
    end

    to _nip_trim_ascii_spaces(value)
        set nip_trim_start to 0
        set nip_trim_end to length(value)
        while nip_trim_start < nip_trim_end
            if text.slice(value, nip_trim_start, 1) is not " " then
                break
            end
            set nip_trim_start to nip_trim_start + 1
        end
        while nip_trim_end > nip_trim_start
            if text.slice(value, nip_trim_end - 1, 1) is not " " then
                break
            end
            set nip_trim_end to nip_trim_end - 1
        end
        if nip_trim_start is 0 and nip_trim_end is length(value) then
            give back value
        end
        give back text.slice(value, nip_trim_start, nip_trim_end - nip_trim_start)
    end

    to parse_ipv4(value)
        if not is_text(value) then
            give back nothing
        end
        set nip_parse_length to length(value)
        if nip_parse_length is 0 or nip_parse_length > NIP_MAX_INPUT_LENGTH then
            give back nothing
        end
        set nip_parse_text to _nip_trim_ascii_spaces(value)
        if length(nip_parse_text) is 0 then
            give back nothing
        end
        set nip_parse_parts to split(nip_parse_text, ".")
        if length(nip_parse_parts) is not 4 then
            give back nothing
        end
        set nip_parse_octets to []
        for each nip_parse_part in nip_parse_parts
            set nip_parse_octet to octet_value(nip_parse_part)
            if nip_parse_octet is nothing then
                give back nothing
            end
            set nip_parse_octets to push(nip_parse_octets, nip_parse_octet)
        end
        give back nip_parse_octets
    end

    to ipv4_to_u32(value)
        if is_number(value) then
            if not _nip_is_whole(value) then
                give back nothing
            end
            set nip_convert_integer to math.floor(value)
            if nip_convert_integer < 0 or nip_convert_integer > NIP_MAX_U32 then
                give back nothing
            end
            give back nip_convert_integer + 0
        end
        set nip_convert_octets to value
        if is_text(value) then
            set nip_convert_octets to parse_ipv4(value)
        end
        if not is_list(nip_convert_octets) then
            give back nothing
        end
        if length(nip_convert_octets) is not 4 then
            give back nothing
        end
        set nip_convert_result to 0
        set nip_convert_index to 0
        while nip_convert_index < 4
            set nip_convert_octet to nip_convert_octets[nip_convert_index]
            if not _nip_is_whole(nip_convert_octet) then
                give back nothing
            end
            set nip_convert_integer to math.floor(nip_convert_octet)
            if nip_convert_integer < 0 or nip_convert_integer > 255 then
                give back nothing
            end
            set nip_convert_result to nip_convert_result * 256 + nip_convert_integer
            set nip_convert_index to nip_convert_index + 1
        end
        give back nip_convert_result
    end

    to u32_to_ipv4(value)
        if not _nip_is_whole(value) then
            give back nothing
        end
        set nip_format_value to math.floor(value)
        if nip_format_value < 0 or nip_format_value > NIP_MAX_U32 then
            give back nothing
        end
        set nip_format_parts to []
        set nip_format_parts to push(nip_format_parts, to_text(math.floor(nip_format_value / 16777216) % 256))
        set nip_format_parts to push(nip_format_parts, to_text(math.floor(nip_format_value / 65536) % 256))
        set nip_format_parts to push(nip_format_parts, to_text(math.floor(nip_format_value / 256) % 256))
        set nip_format_parts to push(nip_format_parts, to_text(nip_format_value % 256))
        give back join(nip_format_parts, ".")
    end

    to is_private_ipv4(value)
        set nip_private_value to ipv4_to_u32(value)
        if nip_private_value is nothing then
            give back nothing
        end
        set nip_private_first to math.floor(nip_private_value / 16777216) % 256
        set nip_private_second to math.floor(nip_private_value / 65536) % 256
        set nip_private_third to math.floor(nip_private_value / 256) % 256
        if nip_private_first is 0 then
            give back yes
        end
        if nip_private_first is 10 then
            give back yes
        end
        if nip_private_first is 100 and nip_private_second >= 64 and nip_private_second <= 127 then
            give back yes
        end
        if nip_private_first is 127 then
            give back yes
        end
        if nip_private_first is 169 and nip_private_second is 254 then
            give back yes
        end
        if nip_private_first is 172 and nip_private_second >= 16 and nip_private_second <= 31 then
            give back yes
        end
        if nip_private_first is 192 and nip_private_second is 168 then
            give back yes
        end
        if nip_private_first is 192 and nip_private_second is 0 and nip_private_third is 0 then
            give back yes
        end
        if nip_private_first is 192 and nip_private_second is 0 and nip_private_third is 2 then
            give back yes
        end
        if nip_private_first is 192 and nip_private_second is 88 and nip_private_third is 99 then
            give back yes
        end
        if nip_private_first is 198 and nip_private_second is 18 then
            give back yes
        end
        if nip_private_first is 198 and nip_private_second is 19 then
            give back yes
        end
        if nip_private_first is 198 and nip_private_second is 51 and nip_private_third is 100 then
            give back yes
        end
        if nip_private_first is 203 and nip_private_second is 0 and nip_private_third is 113 then
            give back yes
        end
        if nip_private_first >= 224 then
            give back yes
        end
        give back no
    end

    export parse_ipv4, ipv4_to_u32, u32_to_ipv4, is_private_ipv4
end
