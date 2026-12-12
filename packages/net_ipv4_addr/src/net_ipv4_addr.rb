// net_ipv4_addr - pure Redblue IPv4 address parsing and conversion helpers.
//
// parse_ipv4 returns the four octets of a dotted-decimal address as a list.
// ipv4_to_u32 converts text, an octet list, or an unsigned number to a 32-bit
// integer. u32_to_ipv4 renders an unsigned 32-bit integer in dotted-decimal
// form. is_private_ipv4 reports whether an address is in a private,
// loopback, or link-local range.

module net_ipv4_addr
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

    to parse_ipv4(value)
        if not is_text(value) then
            give back nothing
        end
        set nip_parse_text to text.trim(value)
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
            if not (value is math.floor(value)) then
                give back nothing
            end
            if value < 0 or value > 4294967295 then
                give back nothing
            end
            give back value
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
            if not is_number(nip_convert_octet) then
                give back nothing
            end
            if not (nip_convert_octet is math.floor(nip_convert_octet)) then
                give back nothing
            end
            if nip_convert_octet < 0 or nip_convert_octet > 255 then
                give back nothing
            end
            set nip_convert_result to nip_convert_result * 256 + nip_convert_octet
            set nip_convert_index to nip_convert_index + 1
        end
        give back nip_convert_result
    end

    to u32_to_ipv4(value)
        if not is_number(value) then
            give back nothing
        end
        if not (value is math.floor(value)) then
            give back nothing
        end
        if value < 0 or value > 4294967295 then
            give back nothing
        end
        set nip_format_parts to []
        set nip_format_parts to push(nip_format_parts, to_text(math.floor(value / 16777216) % 256))
        set nip_format_parts to push(nip_format_parts, to_text(math.floor(value / 65536) % 256))
        set nip_format_parts to push(nip_format_parts, to_text(math.floor(value / 256) % 256))
        set nip_format_parts to push(nip_format_parts, to_text(value % 256))
        give back join(nip_format_parts, ".")
    end

    to is_private_ipv4(value)
        set nip_private_value to ipv4_to_u32(value)
        if nip_private_value is nothing then
            give back no
        end
        set nip_private_first to math.floor(nip_private_value / 16777216) % 256
        set nip_private_second to math.floor(nip_private_value / 65536) % 256
        if nip_private_first is 10 then
            give back yes
        end
        if nip_private_first is 172 and nip_private_second >= 16 and nip_private_second <= 31 then
            give back yes
        end
        if nip_private_first is 192 and nip_private_second is 168 then
            give back yes
        end
        if nip_private_first is 127 then
            give back yes
        end
        if nip_private_first is 169 and nip_private_second is 254 then
            give back yes
        end
        give back no
    end

    export parse_ipv4, ipv4_to_u32, u32_to_ipv4, is_private_ipv4
end
