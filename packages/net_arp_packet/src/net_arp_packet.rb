// net_arp_packet - pure Redblue Ethernet II and ARP/RARP frame codec.
//
// Ethernet II headers are 14 bytes: a 6-byte destination MAC, a 6-byte source
// MAC, and a 16-bit big-endian EtherType. ARP packets (RFC 826) and RARP
// packets (RFC 903) begin with an 8-byte fixed header followed by the sender
// hardware address, sender protocol address, target hardware address, and
// target protocol address. The classic Ethernet/IPv4 form uses 6-byte MAC
// addresses and 4-byte IPv4 addresses, giving 28-byte ARP packets and
// 42-byte Ethernet frames before padding.
//
// All wire values are lists of byte numbers. Text input is accepted as UTF-8
// bytes. Builders return byte lists. Parsers reject a truncated Ethernet
// header separately from a truncated ARP payload, validate the address
// lengths declared by the ARP header, and expose any trailing Ethernet
// padding. The implementation is original pure Redblue informed by RFC 826,
// RFC 903, RFC 7042, Linux net/ipv4/arp.c, and the Scapy ARP/Ether layers.
module net_arp_packet
    constant NPA_ETH_HEADER_SIZE to 14
    constant NPA_ARP_HEADER_SIZE to 8
    constant NPA_ARP_IPV4_LENGTH to 28
    constant NPA_ETH_ARP_MIN_LENGTH to 42
    constant NPA_ETH_MIN_LENGTH to 60
    constant NPA_ETHERTYPE_IPV4 to 2048
    constant NPA_ETHERTYPE_ARP to 2054
    constant NPA_ETHERTYPE_RARP to 32821
    constant NPA_HTYPE_ETHERNET to 1
    constant NPA_MAX_ADDRESS_LENGTH to 64
    constant NPA_WHITESPACE to " \t\n\r"
    constant NPA_MAX_RAW_TEXT to 256
    constant NPA_MAX_TEXT to 64
    constant NPA_MAX_FRAME_LENGTH to 65535
    constant NPA_MAX_UNWRAP_DEPTH to 32
    constant NPA_MAX_RECORD_FIELDS to 128
    constant NPA_MAX_VALUE_DEPTH to 16

    to _npa_fail(reason)
        assert(no, "net_arp_packet: " + reason)
        give back nothing
    end

    to _npa_is_byte(value)
        if not _npa_whole(value) then
            give back no
        end
        if not (value >= 0) or not (value <= 255) then
            give back no
        end
        give back yes
    end

    to _npa_whole(value)
        if not is_number(value) then
            give back no
        end
        // Reject NaN and infinities explicitly before flooring: NaN fails
        // both bounds comparisons, while infinities fail the finite bound.
        if not (value >= -1.0e308) or not (value <= 1.0e308) then
            give back no
        end
        if not (value is math.floor(value)) then
            give back no
        end
        give back yes
    end

    to _npa_is_whitespace(character)
        if not is_text(character) then
            give back no
        end
        if length(character) is not 1 then
            give back no
        end
        if text.index_of(NPA_WHITESPACE, character) is nothing then
            give back no
        end
        give back yes
    end

    to _npa_trim_ascii(value)
        set npa_ta_start to 0
        set npa_ta_stop to length(value)
        while npa_ta_start < npa_ta_stop
            if not _npa_is_whitespace(text.slice(value, npa_ta_start, 1)) then
                break
            end
            set npa_ta_start to npa_ta_start + 1
        end
        while npa_ta_stop > npa_ta_start
            if not _npa_is_whitespace(text.slice(value, npa_ta_stop - 1, 1)) then
                break
            end
            set npa_ta_stop to npa_ta_stop - 1
        end
        give back text.slice(value, npa_ta_start, npa_ta_stop - npa_ta_start)
    end

    to _npa_bytes(value, label)
        if is_text(value) then
            if length(value) > NPA_MAX_FRAME_LENGTH then
                _npa_fail(label + " exceeds the maximum of " + to_text(NPA_MAX_FRAME_LENGTH) + " bytes")
            end
            set npa_b_text_bytes to bytes.from_text(value)
            // Character count is only a coarse bound; validate the actual
            // encoded destination byte length before accepting the text.
            if length(npa_b_text_bytes) > NPA_MAX_FRAME_LENGTH then
                _npa_fail(label + " exceeds the maximum of " + to_text(NPA_MAX_FRAME_LENGTH) + " bytes")
            end
            give back npa_b_text_bytes
        end
        if not is_list(value) then
            _npa_fail(label + " must be text or a list of byte values")
        end
        if length(value) > NPA_MAX_FRAME_LENGTH then
            _npa_fail(label + " exceeds the maximum of " + to_text(NPA_MAX_FRAME_LENGTH) + " bytes")
        end
        set npa_b_out to []
        set npa_b_index to 0
        while npa_b_index < length(value)
            set npa_b_item to value[npa_b_index]
            if not _npa_is_byte(npa_b_item) then
                _npa_fail(label + " byte at index " + to_text(npa_b_index) + " must be a whole number between 0 and 255")
            end
            set npa_b_out to push(npa_b_out, math.floor(npa_b_item))
            set npa_b_index to npa_b_index + 1
        end
        give back npa_b_out
    end

    to _npa_try_bytes(value, label)
        if is_text(value) then
            if length(value) > NPA_MAX_FRAME_LENGTH then
                give back nothing
            end
            set npa_tb_text_bytes to bytes.from_text(value)
            // Character count is only a coarse bound; validate the actual
            // encoded destination byte length before accepting the text.
            if length(npa_tb_text_bytes) > NPA_MAX_FRAME_LENGTH then
                give back nothing
            end
            give back npa_tb_text_bytes
        end
        if not is_list(value) then
            give back nothing
        end
        if length(value) > NPA_MAX_FRAME_LENGTH then
            give back nothing
        end
        set npa_tb_out to []
        set npa_tb_index to 0
        while npa_tb_index < length(value)
            set npa_tb_item to value[npa_tb_index]
            if not _npa_is_byte(npa_tb_item) then
                give back nothing
            end
            set npa_tb_out to push(npa_tb_out, math.floor(npa_tb_item))
            set npa_tb_index to npa_tb_index + 1
        end
        give back npa_tb_out
    end

    to _npa_slice(data, start, count)
        if not is_list(data) then
            _npa_fail("slice source must be a byte list")
        end
        if not _npa_whole(start) or not _npa_whole(count) then
            _npa_fail("slice bounds must be whole numbers")
        end
        if start < 0 or count < 0 then
            _npa_fail("slice bounds must not be negative")
        end
        if start + count > length(data) then
            _npa_fail("slice range exceeds the source length")
        end
        set npa_s_out to []
        if count <= 0 then
            give back npa_s_out
        end
        set npa_s_index to start
        set npa_s_stop to start + count
        while npa_s_index < npa_s_stop
            set npa_s_out to push(npa_s_out, data[npa_s_index])
            set npa_s_index to npa_s_index + 1
        end
        give back npa_s_out
    end

    to _npa_u16(data, offset, label)
        if offset < 0 or offset + 1 >= length(data) then
            _npa_fail(label + " is truncated at byte " + to_text(offset))
        end
        give back data[offset] * 256 + data[offset + 1]
    end

    to _npa_hex_value(character)
        if not is_text(character) then
            give back nothing
        end
        if length(character) is not 1 then
            give back nothing
        end
        set npa_hv_lower to text.index_of("0123456789abcdef", character)
        if npa_hv_lower is not nothing then
            give back npa_hv_lower
        end
        give back text.index_of("0123456789ABCDEF", character)
    end

    to _npa_hex_pair(pair)
        if not is_text(pair) then
            give back nothing
        end
        if length(pair) is not 2 then
            give back nothing
        end
        set npa_hp_high to _npa_hex_value(text.slice(pair, 0, 1))
        set npa_hp_low to _npa_hex_value(text.slice(pair, 1, 1))
        if npa_hp_high is nothing or npa_hp_low is nothing then
            give back nothing
        end
        give back npa_hp_high * 16 + npa_hp_low
    end

    to _npa_hex_text_bytes(hex)
        if not is_text(hex) then
            give back nothing
        end
        if length(hex) % 2 is not 0 then
            give back nothing
        end
        set npa_htb_out to []
        set npa_htb_index to 0
        while npa_htb_index < length(hex)
            set npa_htb_value to _npa_hex_pair(text.slice(hex, npa_htb_index, 2))
            if npa_htb_value is nothing then
                give back nothing
            end
            set npa_htb_out to push(npa_htb_out, npa_htb_value)
            set npa_htb_index to npa_htb_index + 2
        end
        give back npa_htb_out
    end

    to _npa_text_mac(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > NPA_MAX_RAW_TEXT then
            give back nothing
        end
        set npa_tm_text to _npa_trim_ascii(value)
        if length(npa_tm_text) is 0 then
            give back nothing
        end
        if length(npa_tm_text) > NPA_MAX_TEXT then
            give back nothing
        end
        set npa_tm_hex to ""
        if contains(npa_tm_text, ":") then
            if contains(npa_tm_text, "-") or contains(npa_tm_text, ".") then
                give back nothing
            end
            set npa_tm_parts to split(npa_tm_text, ":")
            if length(npa_tm_parts) is not 6 then
                give back nothing
            end
            for each npa_tm_part in npa_tm_parts
                if length(npa_tm_part) is not 2 then
                    give back nothing
                end
                if _npa_hex_pair(npa_tm_part) is nothing then
                    give back nothing
                end
                set npa_tm_hex to npa_tm_hex + npa_tm_part
            end
            give back _npa_hex_text_bytes(npa_tm_hex)
        end
        if contains(npa_tm_text, "-") then
            if contains(npa_tm_text, ":") or contains(npa_tm_text, ".") then
                give back nothing
            end
            set npa_tm_parts to split(npa_tm_text, "-")
            if length(npa_tm_parts) is not 6 then
                give back nothing
            end
            for each npa_tm_part in npa_tm_parts
                if length(npa_tm_part) is not 2 then
                    give back nothing
                end
                if _npa_hex_pair(npa_tm_part) is nothing then
                    give back nothing
                end
                set npa_tm_hex to npa_tm_hex + npa_tm_part
            end
            give back _npa_hex_text_bytes(npa_tm_hex)
        end
        if contains(npa_tm_text, ".") then
            if contains(npa_tm_text, ":") or contains(npa_tm_text, "-") then
                give back nothing
            end
            set npa_tm_parts to split(npa_tm_text, ".")
            if length(npa_tm_parts) is not 3 then
                give back nothing
            end
            for each npa_tm_part in npa_tm_parts
                if length(npa_tm_part) is not 4 then
                    give back nothing
                end
                if _npa_hex_pair(text.slice(npa_tm_part, 0, 2)) is nothing then
                    give back nothing
                end
                if _npa_hex_pair(text.slice(npa_tm_part, 2, 2)) is nothing then
                    give back nothing
                end
                set npa_tm_hex to npa_tm_hex + npa_tm_part
            end
            give back _npa_hex_text_bytes(npa_tm_hex)
        end
        if length(npa_tm_text) is not 12 then
            give back nothing
        end
        give back _npa_hex_text_bytes(npa_tm_text)
    end

    to _npa_parse_mac(value, label)
        if is_list(value) then
            if length(value) is not 6 then
                _npa_fail(label + " must contain exactly 6 octets")
            end
            set npa_pm_out to []
            set npa_pm_index to 0
            while npa_pm_index < length(value)
                if not _npa_is_byte(value[npa_pm_index]) then
                    _npa_fail(label + " octet at index " + to_text(npa_pm_index) + " must be between 0 and 255")
                end
                set npa_pm_out to push(npa_pm_out, math.floor(value[npa_pm_index]))
                set npa_pm_index to npa_pm_index + 1
            end
            give back npa_pm_out
        end
        if is_text(value) then
            set npa_pm_text to _npa_text_mac(value)
            if npa_pm_text is nothing then
                _npa_fail(label + " is not a valid 6-octet MAC address")
            end
            give back npa_pm_text
        end
        _npa_fail(label + " must be a MAC address list or text")
    end

    to _npa_ip_octet(part)
        if not is_text(part) then
            give back nothing
        end
        set npa_io_length to length(part)
        if npa_io_length < 1 or npa_io_length > 3 then
            give back nothing
        end
        // Reject leading zeros so octal-looking octets such as 010 cannot be
        // reinterpreted ambiguously by downstream inet_aton-style parsers.
        if npa_io_length > 1 and text.slice(part, 0, 1) is "0" then
            give back nothing
        end
        set npa_io_value to 0
        set npa_io_index to 0
        while npa_io_index < npa_io_length
            set npa_io_digit to text.index_of("0123456789", text.slice(part, npa_io_index, 1))
            if npa_io_digit is nothing then
                give back nothing
            end
            set npa_io_value to npa_io_value * 10 + npa_io_digit
            set npa_io_index to npa_io_index + 1
        end
        if npa_io_value > 255 then
            give back nothing
        end
        give back npa_io_value
    end

    to _npa_text_ip(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > NPA_MAX_RAW_TEXT then
            give back nothing
        end
        set npa_ti_text to _npa_trim_ascii(value)
        if length(npa_ti_text) is 0 then
            give back nothing
        end
        if length(npa_ti_text) > NPA_MAX_TEXT then
            give back nothing
        end
        set npa_ti_parts to split(npa_ti_text, ".")
        if length(npa_ti_parts) is not 4 then
            give back nothing
        end
        set npa_ti_out to []
        for each npa_ti_part in npa_ti_parts
            set npa_ti_octet to _npa_ip_octet(npa_ti_part)
            if npa_ti_octet is nothing then
                give back nothing
            end
            set npa_ti_out to push(npa_ti_out, npa_ti_octet)
        end
        give back npa_ti_out
    end

    to _npa_parse_ip(value, label)
        if is_list(value) then
            if length(value) is not 4 then
                _npa_fail(label + " must contain exactly 4 octets")
            end
            set npa_pi_out to []
            set npa_pi_index to 0
            while npa_pi_index < length(value)
                if not _npa_is_byte(value[npa_pi_index]) then
                    _npa_fail(label + " octet at index " + to_text(npa_pi_index) + " must be between 0 and 255")
                end
                set npa_pi_out to push(npa_pi_out, math.floor(value[npa_pi_index]))
                set npa_pi_index to npa_pi_index + 1
            end
            give back npa_pi_out
        end
        if is_text(value) then
            set npa_pi_text to _npa_text_ip(value)
            if npa_pi_text is nothing then
                _npa_fail(label + " is not a valid dotted-decimal IPv4 address")
            end
            give back npa_pi_text
        end
        _npa_fail(label + " must be an IPv4 address list or text")
    end

    to _npa_byte_hex(value)
        set npa_bh_high to math.floor(value / 16)
        set npa_bh_low to value % 16
        set npa_bh_digits to "0123456789abcdef"
        give back text.slice(npa_bh_digits, npa_bh_high, 1) + text.slice(npa_bh_digits, npa_bh_low, 1)
    end

    to _npa_mac_text(value)
        if not is_list(value) then
            give back nothing
        end
        set npa_mt_parts to []
        for each npa_mt_byte in value
            set npa_mt_parts to push(npa_mt_parts, _npa_byte_hex(npa_mt_byte))
        end
        give back join(npa_mt_parts, ":")
    end

    to _npa_ip_text(value)
        if not is_list(value) then
            give back nothing
        end
        set npa_it_parts to []
        for each npa_it_byte in value
            set npa_it_parts to push(npa_it_parts, to_text(npa_it_byte))
        end
        give back join(npa_it_parts, ".")
    end

    to _npa_record_within_cap(record)
        if not is_record(record) then
            give back no
        end
        give back length(keys(record)) <= NPA_MAX_RECORD_FIELDS
    end

    to _npa_field(record, name, fallback)
        if not _npa_record_within_cap(record) then
            give back fallback
        end
        set npa_f_names to keys(record)
        set npa_f_values to values(record)
        set npa_f_index to 0
        while npa_f_index < length(npa_f_names)
            if npa_f_names[npa_f_index] is name then
                give back npa_f_values[npa_f_index]
            end
            set npa_f_index to npa_f_index + 1
        end
        give back fallback
    end

    to _npa_has_field(record, name)
        if not _npa_record_within_cap(record) then
            give back no
        end
        set npa_hf_names to keys(record)
        set npa_hf_index to 0
        while npa_hf_index < length(npa_hf_names)
            if npa_hf_names[npa_hf_index] is name then
                give back yes
            end
            set npa_hf_index to npa_hf_index + 1
        end
        give back no
    end

    to _npa_same_value_depth(left, right, depth)
        if depth > NPA_MAX_VALUE_DEPTH then
            give back left is right
        end
        if is_record(left) or is_record(right) then
            if not is_record(left) or not is_record(right) then
                give back no
            end
            if not _npa_record_within_cap(left) or not _npa_record_within_cap(right) then
                give back no
            end
            set npa_svd_keys to keys(left)
            if length(npa_svd_keys) is not length(keys(right)) then
                give back no
            end
            set npa_svd_index to 0
            while npa_svd_index < length(npa_svd_keys)
                set npa_svd_key to npa_svd_keys[npa_svd_index]
                if not _npa_has_field(right, npa_svd_key) then
                    give back no
                end
                set npa_svd_left to _npa_field(left, npa_svd_key, nothing)
                set npa_svd_right to _npa_field(right, npa_svd_key, nothing)
                if not _npa_same_value_depth(npa_svd_left, npa_svd_right, depth + 1) then
                    give back no
                end
                set npa_svd_index to npa_svd_index + 1
            end
            give back yes
        end
        if is_list(left) or is_list(right) then
            if not is_list(left) or not is_list(right) then
                give back no
            end
            if length(left) is not length(right) then
                give back no
            end
            set npa_sv_index to 0
            while npa_sv_index < length(left)
                if not _npa_same_value_depth(left[npa_sv_index], right[npa_sv_index], depth + 1) then
                    give back no
                end
                set npa_sv_index to npa_sv_index + 1
            end
            give back yes
        end
        give back left is right
    end

    to _npa_same_value(left, right)
        give back _npa_same_value_depth(left, right, 0)
    end

    to _npa_field_any(record, names, fallback)
        if not _npa_record_within_cap(record) then
            give back fallback
        end
        set npa_fa_value to nothing
        set npa_fa_seen to no
        set npa_fa_index to 0
        while npa_fa_index < length(names)
            set npa_fa_candidate to _npa_field(record, names[npa_fa_index], nothing)
            if not (npa_fa_candidate is nothing) then
                if not npa_fa_seen then
                    set npa_fa_value to npa_fa_candidate
                    set npa_fa_seen to yes
                else
                    if not _npa_same_value(npa_fa_value, npa_fa_candidate) then
                        _npa_fail("conflicting values for aliased field " + names[npa_fa_index])
                    end
                end
            end
            set npa_fa_index to npa_fa_index + 1
        end
        if npa_fa_seen then
            give back npa_fa_value
        end
        give back fallback
    end

    to _npa_bc_names()
        give back ["bytes", "raw", "wire", "data", "payload"]
    end

    to _npa_has_any(record, names)
        set npa_ha_index to 0
        while npa_ha_index < length(names)
            if not (_npa_field(record, names[npa_ha_index], nothing) is nothing) then
                give back yes
            end
            set npa_ha_index to npa_ha_index + 1
        end
        give back no
    end

    to _npa_int_value(value, label, fallback)
        if value is nothing then
            give back fallback
        end
        if not _npa_whole(value) then
            _npa_fail(label + " must be a whole number")
        end
        if not (value >= 0) or not (value <= 65535) then
            _npa_fail(label + " must be between 0 and 65535")
        end
        give back math.floor(value)
    end

    to _npa_looks_mac(value)
        if is_list(value) then
            if length(value) is not 6 then
                give back no
            end
            set npa_lm_index to 0
            while npa_lm_index < 6
                if not _npa_is_byte(value[npa_lm_index]) then
                    give back no
                end
                set npa_lm_index to npa_lm_index + 1
            end
            give back yes
        end
        if is_text(value) then
            if _npa_text_mac(value) is nothing then
                give back no
            end
            give back yes
        end
        give back no
    end

    to _npa_looks_ip(value)
        if is_list(value) then
            if length(value) is not 4 then
                give back no
            end
            set npa_li_index to 0
            while npa_li_index < 4
                if not _npa_is_byte(value[npa_li_index]) then
                    give back no
                end
                set npa_li_index to npa_li_index + 1
            end
            give back yes
        end
        if is_text(value) then
            if _npa_text_ip(value) is nothing then
                give back no
            end
            give back yes
        end
        give back no
    end

    to _npa_sender_mac_names()
        give back ["sender_mac", "sender_mac_address", "sender_mac_addr", "sha", "sender_hardware", "sender_hardware_address", "sender_hw_addr", "sender_hw_address", "sender_hwaddr", "sender_hw", "hwsrc", "src_mac", "source_mac", "src_mac_addr", "source_hw", "eth_src"]
    end

    to _npa_sender_ip_names()
        give back ["sender_ip", "sender_ip_address", "sender_ipv4", "spa", "sender_protocol", "sender_protocol_address", "sender_proto", "sender_address", "psrc", "src_ip", "src_ipv4", "source_ip", "sender_pa"]
    end

    to _npa_target_mac_names()
        give back ["target_mac", "target_mac_address", "target_mac_addr", "tha", "target_hardware", "target_hardware_address", "target_hw_addr", "target_hw_address", "target_hwaddr", "target_hw", "hwdst", "dst_mac", "dst_mac_addr", "destination_mac", "destination_hw", "eth_dst", "receiver_mac"]
    end

    to _npa_target_ip_names()
        give back ["target_ip", "target_ip_address", "target_ipv4", "tpa", "target_protocol", "target_protocol_address", "target_proto", "target_address", "pdst", "dst_ip", "dst_ipv4", "destination_ip", "target_pa"]
    end

    to _npa_looks_arp_record(record)
        if not is_record(record) then
            give back no
        end
        // Require an ARP protocol-address (IP) field. Parsed Ethernet frame
        // records also expose sender_mac/destination_mac aliases but no IP
        // fields, so MACs alone must not classify a frame as an ARP record.
        if _npa_has_any(record, _npa_sender_ip_names()) then
            give back yes
        end
        if _npa_has_any(record, _npa_target_ip_names()) then
            give back yes
        end
        give back no
    end

    to _npa_opcode_name(value)
        if value is 1 then
            give back "REQUEST"
        end
        if value is 2 then
            give back "REPLY"
        end
        if value is 3 then
            give back "RARP_REQUEST"
        end
        if value is 4 then
            give back "RARP_REPLY"
        end
        give back "OPCODE_" + to_text(value)
    end

    to _npa_ethertype_name(value)
        if value is NPA_ETHERTYPE_IPV4 then
            give back "IPv4"
        end
        if value is NPA_ETHERTYPE_ARP then
            give back "ARP"
        end
        if value is NPA_ETHERTYPE_RARP then
            give back "RARP"
        end
        if value is 34525 then
            give back "IPv6"
        end
        give back "ETHERTYPE_" + to_text(value)
    end

    to _npa_list_equal(left, right)
        if not is_list(left) or not is_list(right) then
            give back no
        end
        if length(left) is not length(right) then
            give back no
        end
        set npa_le_index to 0
        while npa_le_index < length(left)
            if left[npa_le_index] is not right[npa_le_index] then
                give back no
            end
            set npa_le_index to npa_le_index + 1
        end
        give back yes
    end

    to _npa_all_zero_range(data, start)
        if not is_list(data) then
            give back no
        end
        if start < 0 or start > length(data) then
            give back no
        end
        set npa_azr_index to start
        while npa_azr_index < length(data)
            if data[npa_azr_index] is not 0 then
                give back no
            end
            set npa_azr_index to npa_azr_index + 1
        end
        give back yes
    end

    to _npa_checksum_sum(data)
        set npa_cs_sum to 0
        set npa_cs_index to 0
        while npa_cs_index + 1 < length(data)
            set npa_cs_sum to npa_cs_sum + data[npa_cs_index] * 256 + data[npa_cs_index + 1]
            set npa_cs_sum to (npa_cs_sum % 65536) + math.floor(npa_cs_sum / 65536)
            set npa_cs_index to npa_cs_index + 2
        end
        if npa_cs_index < length(data) then
            set npa_cs_sum to npa_cs_sum + data[npa_cs_index] * 256
        end
        while npa_cs_sum > 65535
            set npa_cs_sum to (npa_cs_sum % 65536) + math.floor(npa_cs_sum / 65536)
        end
        give back npa_cs_sum
    end

    to _npa_checksum(data)
        set npa_c_sum to _npa_checksum_sum(data)
        give back 65535 - npa_c_sum
    end

    to _npa_is_arp_structure(data)
        if not is_list(data) then
            give back no
        end
        if length(data) < NPA_ARP_HEADER_SIZE then
            give back no
        end
        set npa_as_hlen to data[4]
        set npa_as_plen to data[5]
        if not _npa_is_byte(npa_as_hlen) or not _npa_is_byte(npa_as_plen) then
            give back no
        end
        if npa_as_hlen < 1 or npa_as_plen < 1 then
            give back no
        end
        if npa_as_hlen > NPA_MAX_ADDRESS_LENGTH or npa_as_plen > NPA_MAX_ADDRESS_LENGTH then
            give back no
        end
        if length(data) < NPA_ARP_HEADER_SIZE + npa_as_hlen * 2 + npa_as_plen * 2 then
            give back no
        end
        give back yes
    end

    to _npa_ethertype_at(data, offset)
        if not is_list(data) then
            give back nothing
        end
        if offset < 0 or offset + 1 >= length(data) then
            give back nothing
        end
        if not _npa_is_byte(data[offset]) or not _npa_is_byte(data[offset + 1]) then
            give back nothing
        end
        give back data[offset] * 256 + data[offset + 1]
    end

    to _npa_has_non_arp_ethertype(data)
        // Bytes 12-13 are only an Ethernet EtherType when the value is at
        // least 0x0600; smaller values are 802.3 length fields or payload.
        set npa_hnae_ethertype to _npa_ethertype_at(data, 12)
        if npa_hnae_ethertype is nothing then
            give back no
        end
        if npa_hnae_ethertype < 1536 then
            give back no
        end
        if npa_hnae_ethertype is NPA_ETHERTYPE_ARP or npa_hnae_ethertype is NPA_ETHERTYPE_RARP then
            give back no
        end
        give back yes
    end

    to _npa_parse_arp_impl(value)
        set npa_pa_data to _npa_bytes(value, "ARP packet")
        set npa_pa_total to length(npa_pa_data)
        if npa_pa_total < NPA_ARP_HEADER_SIZE then
            _npa_fail("truncated ARP header: packet is " + to_text(npa_pa_total) + " bytes, need at least 8")
        end
        set npa_pa_htype to _npa_u16(npa_pa_data, 0, "ARP hardware type")
        set npa_pa_ptype to _npa_u16(npa_pa_data, 2, "ARP protocol type")
        set npa_pa_hlen to npa_pa_data[4]
        set npa_pa_plen to npa_pa_data[5]
        set npa_pa_opcode to _npa_u16(npa_pa_data, 6, "ARP opcode")
        if npa_pa_hlen < 1 then
            _npa_fail("invalid ARP hardware address length 0")
        end
        if npa_pa_plen < 1 then
            _npa_fail("invalid ARP protocol address length 0")
        end
        if npa_pa_hlen > NPA_MAX_ADDRESS_LENGTH then
            _npa_fail("unsupported ARP hardware address length " + to_text(npa_pa_hlen))
        end
        if npa_pa_plen > NPA_MAX_ADDRESS_LENGTH then
            _npa_fail("unsupported ARP protocol address length " + to_text(npa_pa_plen))
        end
        set npa_pa_required to NPA_ARP_HEADER_SIZE + npa_pa_hlen * 2 + npa_pa_plen * 2
        if npa_pa_total < npa_pa_required then
            _npa_fail("truncated ARP packet: address fields need " + to_text(npa_pa_required) + " bytes, got " + to_text(npa_pa_total))
        end
        set npa_pa_sender_mac to _npa_slice(npa_pa_data, 8, npa_pa_hlen)
        set npa_pa_sender_ip to _npa_slice(npa_pa_data, 8 + npa_pa_hlen, npa_pa_plen)
        set npa_pa_target_mac to _npa_slice(npa_pa_data, 8 + npa_pa_hlen + npa_pa_plen, npa_pa_hlen)
        set npa_pa_target_ip to _npa_slice(npa_pa_data, 8 + npa_pa_hlen * 2 + npa_pa_plen, npa_pa_plen)
        set npa_pa_padding_length to npa_pa_total - npa_pa_required
        set npa_pa_padding to _npa_slice(npa_pa_data, npa_pa_required, npa_pa_padding_length)
        set npa_pa_sender_ip_text to nothing
        set npa_pa_target_ip_text to nothing
        if npa_pa_plen is 4 then
            set npa_pa_sender_ip_text to _npa_ip_text(npa_pa_sender_ip)
            set npa_pa_target_ip_text to _npa_ip_text(npa_pa_target_ip)
        end
        set npa_pa_sender_mac_text to _npa_mac_text(npa_pa_sender_mac)
        set npa_pa_target_mac_text to _npa_mac_text(npa_pa_target_mac)
        set npa_pa_has_padding to no
        if npa_pa_padding_length > 0 then
            set npa_pa_has_padding to yes
        end
        give back {
            hardware_type: npa_pa_htype,
            htype: npa_pa_htype,
            hwtype: npa_pa_htype,
            hardware: npa_pa_htype,
            protocol_type: npa_pa_ptype,
            ptype: npa_pa_ptype,
            protocol: npa_pa_ptype,
            hardware_length: npa_pa_hlen,
            hlen: npa_pa_hlen,
            hwlen: npa_pa_hlen,
            hardware_len: npa_pa_hlen,
            protocol_length: npa_pa_plen,
            plen: npa_pa_plen,
            protocol_len: npa_pa_plen,
            opcode: npa_pa_opcode,
            oper: npa_pa_opcode,
            operation: npa_pa_opcode,
            op: npa_pa_opcode,
            opcode_name: _npa_opcode_name(npa_pa_opcode),
            is_request: npa_pa_opcode is 1,
            is_reply: npa_pa_opcode is 2,
            is_rarp: npa_pa_opcode is 3 or npa_pa_opcode is 4,
            sender_mac: npa_pa_sender_mac,
            sender_mac_address: npa_pa_sender_mac,
            sha: npa_pa_sender_mac,
            sender_hardware: npa_pa_sender_mac,
            sender_hardware_address: npa_pa_sender_mac,
            sender_hw_addr: npa_pa_sender_mac,
            sender_hw_address: npa_pa_sender_mac,
            sender_hw: npa_pa_sender_mac,
            hwsrc: npa_pa_sender_mac,
            sender: npa_pa_sender_mac,
            source: npa_pa_sender_mac,
            src_mac: npa_pa_sender_mac,
            source_mac: npa_pa_sender_mac,
            sender_mac_text: npa_pa_sender_mac_text,
            sender_ip: npa_pa_sender_ip,
            sender_ip_address: npa_pa_sender_ip,
            spa: npa_pa_sender_ip,
            sender_protocol: npa_pa_sender_ip,
            sender_protocol_address: npa_pa_sender_ip,
            sender_proto: npa_pa_sender_ip,
            sender_pa: npa_pa_sender_ip,
            psrc: npa_pa_sender_ip,
            src_ip: npa_pa_sender_ip,
            source_ip: npa_pa_sender_ip,
            sender_ip_text: npa_pa_sender_ip_text,
            target_mac: npa_pa_target_mac,
            target_mac_address: npa_pa_target_mac,
            tha: npa_pa_target_mac,
            target_hardware: npa_pa_target_mac,
            target_hardware_address: npa_pa_target_mac,
            target_hw_addr: npa_pa_target_mac,
            target_hw_address: npa_pa_target_mac,
            target_hw: npa_pa_target_mac,
            hwdst: npa_pa_target_mac,
            target: npa_pa_target_mac,
            destination: npa_pa_target_mac,
            dst_mac: npa_pa_target_mac,
            destination_mac: npa_pa_target_mac,
            receiver_mac: npa_pa_target_mac,
            target_mac_text: npa_pa_target_mac_text,
            target_ip: npa_pa_target_ip,
            target_ip_address: npa_pa_target_ip,
            tpa: npa_pa_target_ip,
            target_protocol: npa_pa_target_ip,
            target_protocol_address: npa_pa_target_ip,
            target_proto: npa_pa_target_ip,
            target_pa: npa_pa_target_ip,
            pdst: npa_pa_target_ip,
            dst_ip: npa_pa_target_ip,
            destination_ip: npa_pa_target_ip,
            target_ip_text: npa_pa_target_ip_text,
            packet_length: npa_pa_total,
            length: npa_pa_total,
            header_length: NPA_ARP_HEADER_SIZE,
            required_length: npa_pa_required,
            padding: npa_pa_padding,
            trailing: npa_pa_padding,
            padding_length: npa_pa_padding_length,
            has_padding: npa_pa_has_padding,
            truncated: no,
            valid: yes,
            checksum_valid: no,
            raw: npa_pa_data
        }
    end

    to _npa_is_ethernet_framed_arp(data)
        if not is_list(data) then
            give back no
        end
        if length(data) < NPA_ETH_HEADER_SIZE then
            give back no
        end
        set npa_ief_ethertype to _npa_ethertype_at(data, 12)
        if npa_ief_ethertype is nothing then
            give back no
        end
        set npa_ief_payload_length to length(data) - NPA_ETH_HEADER_SIZE
        if npa_ief_ethertype is NPA_ETHERTYPE_ARP or npa_ief_ethertype is NPA_ETHERTYPE_RARP then
            if npa_ief_payload_length < NPA_ARP_HEADER_SIZE then
                give back no
            end
            set npa_ief_payload to _npa_slice(data, NPA_ETH_HEADER_SIZE, npa_ief_payload_length)
            set npa_ief_caught to no
            try
                set npa_ief_parsed to _npa_parse_arp_impl(npa_ief_payload)
            catch npa_ief_error
                set npa_ief_caught to yes
            end
            if not npa_ief_caught then
                if is_record(npa_ief_parsed) then
                    if npa_ief_parsed.valid is yes and npa_ief_parsed.hardware_type is 1 and npa_ief_parsed.protocol_type is 2048 then
                        give back yes
                    end
                end
            end
            give back no
        end
        if npa_ief_ethertype is NPA_ETHERTYPE_IPV4 then
            if npa_ief_payload_length >= 20 then
                if math.floor(data[14] / 16) is 4 then
                    set npa_ief_ihl to data[14] % 16
                    if npa_ief_ihl >= 5 then
                        set npa_ief_header_len to npa_ief_ihl * 4
                        if npa_ief_header_len <= npa_ief_payload_length then
                            set npa_ief_total_len to data[16] * 256 + data[17]
                            if npa_ief_total_len >= npa_ief_header_len and npa_ief_total_len <= npa_ief_payload_length then
                                give back yes
                            end
                        end
                    end
                end
            end
            give back no
        end
        if npa_ief_ethertype is 34525 then
            if npa_ief_payload_length >= 40 then
                if math.floor(data[14] / 16) is 6 then
                    set npa_ief_v6_payload to data[18] * 256 + data[19]
                    if 40 + npa_ief_v6_payload <= npa_ief_payload_length then
                        give back yes
                    end
                end
            end
            give back no
        end
        give back no
    end

    to parse_arp(value)
        set npa_pa_direct to _npa_bytes(value, "ARP packet")
        if _npa_is_ethernet_framed_arp(npa_pa_direct) then
            _npa_fail("Ethernet-framed bytes must be parsed with parse_ethernet")
        end
        give back _npa_parse_arp_impl(npa_pa_direct)
    end

    to _npa_parse_address(value, width, label, is_mac)
        if width is 6 and is_mac then
            give back _npa_parse_mac(value, label)
        end
        if width is 4 and not is_mac then
            give back _npa_parse_ip(value, label)
        end
        set npa_pa_raw to _npa_bytes(value, label)
        if length(npa_pa_raw) is not width then
            _npa_fail(label + " must be exactly " + to_text(width) + " octets")
        end
        give back npa_pa_raw
    end

    to _npa_is_bare_arp_packet(data)
        // A bare ARP packet is accepted only when it is too short to be a
        // complete Ethernet + ARP frame, and only when bytes 12-13 do not
        // form a non-ARP Ethernet EtherType (short Ethernet frames always
        // keep their framing interpretation).
        if not _npa_is_arp_structure(data) then
            give back no
        end
        if length(data) >= NPA_ETH_HEADER_SIZE + NPA_ARP_IPV4_LENGTH then
            give back no
        end
        if _npa_has_non_arp_ethertype(data) then
            give back no
        end
        if data[0] is not 0 or data[1] is not NPA_HTYPE_ETHERNET then
            give back no
        end
        if data[2] is not math.floor(NPA_ETHERTYPE_IPV4 / 256) or data[3] is not NPA_ETHERTYPE_IPV4 % 256 then
            give back no
        end
        if data[4] is not 6 or data[5] is not 4 then
            give back no
        end
        set npa_bap_caught to no
        try
            set npa_bap_parsed to _npa_parse_arp_impl(data)
        catch npa_bap_error
            set npa_bap_caught to yes
        end
        if npa_bap_caught then
            give back no
        end
        if npa_bap_parsed is nothing then
            give back no
        end
        if not _npa_all_zero_range(data, npa_bap_parsed.required_length) then
            give back no
        end
        give back yes
    end

    to _npa_arp_meta_valid(record)
        if not is_record(record) then
            give back no
        end
        set npa_amv_caught to no
        try
            set npa_amv_ht to _npa_field_any(record, ["hardware_type", "htype", "hwtype", "hardware"], nothing)
            if not (npa_amv_ht is nothing) then
                set npa_amv_ht_num to _npa_int_value(npa_amv_ht, "hardware_type", NPA_HTYPE_ETHERNET)
            end
            set npa_amv_pt to _npa_field_any(record, ["protocol_type", "ptype", "protocol"], nothing)
            if not (npa_amv_pt is nothing) then
                set npa_amv_pt_num to _npa_int_value(npa_amv_pt, "protocol_type", NPA_ETHERTYPE_IPV4)
            end
            set npa_amv_hlen to _npa_field_any(record, ["hardware_length", "hlen", "hwlen", "hardware_len"], nothing)
            set npa_amv_hlen_num to 6
            if not (npa_amv_hlen is nothing) then
                set npa_amv_hlen_num to _npa_int_value(npa_amv_hlen, "hardware_length", 6)
            end
            if npa_amv_hlen_num < 1 or npa_amv_hlen_num > NPA_MAX_ADDRESS_LENGTH then
                _npa_fail("unsupported hardware address length " + to_text(npa_amv_hlen_num))
            end
            set npa_amv_plen to _npa_field_any(record, ["protocol_length", "plen", "protocol_len"], nothing)
            set npa_amv_plen_num to 4
            if not (npa_amv_plen is nothing) then
                set npa_amv_plen_num to _npa_int_value(npa_amv_plen, "protocol_length", 4)
            end
            if npa_amv_plen_num < 1 or npa_amv_plen_num > NPA_MAX_ADDRESS_LENGTH then
                _npa_fail("unsupported protocol address length " + to_text(npa_amv_plen_num))
            end
            set npa_amv_required to NPA_ARP_HEADER_SIZE + npa_amv_hlen_num * 2 + npa_amv_plen_num * 2
            // Declared address lengths must match every supplied address field's
            // actual width. This closes the former "parsed" marker trust path:
            // arbitrary raw/packet_length keys can no longer relax validation.
            set npa_amv_sha to _npa_field_any(record, _npa_sender_mac_names(), nothing)
            if not (npa_amv_sha is nothing) then
                set npa_amv_checked to _npa_parse_address(npa_amv_sha, npa_amv_hlen_num, "sender MAC", yes)
            end
            set npa_amv_spa to _npa_field_any(record, _npa_sender_ip_names(), nothing)
            if not (npa_amv_spa is nothing) then
                set npa_amv_checked to _npa_parse_address(npa_amv_spa, npa_amv_plen_num, "sender IP", no)
            end
            set npa_amv_tha to _npa_field_any(record, _npa_target_mac_names(), nothing)
            if not (npa_amv_tha is nothing) then
                set npa_amv_checked to _npa_parse_address(npa_amv_tha, npa_amv_hlen_num, "target MAC", yes)
            end
            set npa_amv_tpa to _npa_field_any(record, _npa_target_ip_names(), nothing)
            if not (npa_amv_tpa is nothing) then
                set npa_amv_checked to _npa_parse_address(npa_amv_tpa, npa_amv_plen_num, "target IP", no)
            end
            set npa_amv_req_field to _npa_field_any(record, ["required_length"], nothing)
            if not (npa_amv_req_field is nothing) then
                set npa_amv_req_num to _npa_int_value(npa_amv_req_field, "required_length", npa_amv_required)
                if npa_amv_req_num is not npa_amv_required then
                    _npa_fail("required_length does not match declared ARP address lengths")
                end
            end
            set npa_amv_pkt_field to _npa_field_any(record, ["packet_length"], nothing)
            if not (npa_amv_pkt_field is nothing) then
                set npa_amv_pkt_num to _npa_int_value(npa_amv_pkt_field, "packet_length", npa_amv_required)
                if npa_amv_pkt_num < npa_amv_required then
                    _npa_fail("packet_length is shorter than the declared ARP record")
                end
            end
            set npa_amv_op to _npa_field_any(record, ["opcode", "oper", "operation", "op"], nothing)
            if not (npa_amv_op is nothing) then
                set npa_amv_op_num to _npa_int_value(npa_amv_op, "opcode", 1)
            end
        catch npa_amv_error
            set npa_amv_caught to yes
        end
        if npa_amv_caught then
            give back no
        end
        give back yes
    end

    to _npa_drc_check(record, canonical, require_zero_padding)
        if not is_record(record) or not is_list(canonical) then
            give back no
        end
        set npa_drc_raw to nothing
        set npa_drc_names to _npa_bc_names()
        set npa_drc_index to 0
        while npa_drc_index < length(npa_drc_names)
            if _npa_has_field(record, npa_drc_names[npa_drc_index]) then
                set npa_drc_candidate to _npa_field(record, npa_drc_names[npa_drc_index], nothing)
                set npa_drc_decoded to _npa_try_bytes(npa_drc_candidate, "declared raw bytes")
                if npa_drc_decoded is nothing then
                    give back no
                end
                if npa_drc_raw is nothing then
                    set npa_drc_raw to npa_drc_decoded
                else
                    if not _npa_list_equal(npa_drc_raw, npa_drc_decoded) then
                        give back no
                    end
                end
            end
            set npa_drc_index to npa_drc_index + 1
        end
        if npa_drc_raw is nothing then
            give back yes
        end
        set npa_drc_required to length(canonical)
        if length(npa_drc_raw) < npa_drc_required then
            give back no
        end
        if not _npa_list_equal(_npa_slice(npa_drc_raw, 0, npa_drc_required), canonical) then
            give back no
        end
        set npa_drc_req to _npa_field(record, "required_length", nothing)
        if not (npa_drc_req is nothing) then
            if not _npa_whole(npa_drc_req) or npa_drc_req < 0 or npa_drc_req > 65535 then
                give back no
            end
            if math.floor(npa_drc_req) is not npa_drc_required then
                give back no
            end
        end
        set npa_drc_len to _npa_field(record, "length", nothing)
        if not (npa_drc_len is nothing) then
            if not _npa_whole(npa_drc_len) or npa_drc_len < 0 or npa_drc_len > 65535 then
                give back no
            end
            if math.floor(npa_drc_len) is not length(npa_drc_raw) then
                give back no
            end
        end
        set npa_drc_pkt to _npa_field(record, "packet_length", nothing)
        if not (npa_drc_pkt is nothing) then
            if not _npa_whole(npa_drc_pkt) or npa_drc_pkt < 0 or npa_drc_pkt > 65535 then
                give back no
            end
            if math.floor(npa_drc_pkt) is not length(npa_drc_raw) then
                give back no
            end
        else
            if length(npa_drc_raw) is not npa_drc_required then
                give back no
            end
        end
        set npa_drc_pad to _npa_field(record, "padding", nothing)
        if not (npa_drc_pad is nothing) then
            set npa_drc_pad_bytes to _npa_try_bytes(npa_drc_pad, "ARP padding")
            if npa_drc_pad_bytes is nothing then
                give back no
            end
            if length(npa_drc_pad_bytes) is not length(npa_drc_raw) - npa_drc_required then
                give back no
            end
            if not _npa_list_equal(npa_drc_pad_bytes, _npa_slice(npa_drc_raw, npa_drc_required, length(npa_drc_pad_bytes))) then
                give back no
            end
        else if length(npa_drc_raw) > npa_drc_required then
            give back no
        end
        if require_zero_padding then
            if not _npa_all_zero_range(npa_drc_raw, npa_drc_required) then
                give back no
            end
        end
        give back yes
    end

    to _npa_arp_record_valid(record)
        if not is_record(record) then
            give back no
        end
        if not _npa_looks_arp_record(record) then
            give back no
        end
        if not _npa_arp_meta_valid(record) then
            give back no
        end
        set npa_arv_caught to no
        try
            set npa_arv_sender_mac to _npa_field_any(record, _npa_sender_mac_names(), nothing)
            set npa_arv_sender_ip to _npa_field_any(record, _npa_sender_ip_names(), nothing)
            set npa_arv_target_mac to _npa_field_any(record, _npa_target_mac_names(), nothing)
            set npa_arv_target_ip to _npa_field_any(record, _npa_target_ip_names(), nothing)
            if npa_arv_sender_mac is nothing or npa_arv_sender_ip is nothing then
                _npa_fail("ARP record is missing sender address fields")
            end
            if npa_arv_target_mac is nothing or npa_arv_target_ip is nothing then
                _npa_fail("ARP record is missing target address fields")
            end
            // Address widths come from the declared ARP metadata (validated as
            // 6/4 by _npa_arp_meta_valid) rather than hard-coded parsers that
            // could silently ignore a mismatched declaration.
            set npa_arv_hlen to _npa_int_value(_npa_field_any(record, ["hardware_length", "hlen", "hwlen", "hardware_len"], nothing), "hardware_length", 6)
            set npa_arv_plen to _npa_int_value(_npa_field_any(record, ["protocol_length", "plen", "protocol_len"], nothing), "protocol_length", 4)
            set npa_arv_sender_mac_bytes to _npa_parse_address(npa_arv_sender_mac, npa_arv_hlen, "sender MAC", yes)
            set npa_arv_sender_ip_bytes to _npa_parse_address(npa_arv_sender_ip, npa_arv_plen, "sender IPv4", no)
            set npa_arv_target_mac_bytes to _npa_parse_address(npa_arv_target_mac, npa_arv_hlen, "target MAC", yes)
            set npa_arv_target_ip_bytes to _npa_parse_address(npa_arv_target_ip, npa_arv_plen, "target IPv4", no)
            if _npa_has_any(record, _npa_bc_names()) then
                set npa_arv_canonical to build_arp(record)
                if not _npa_drc_check(record, npa_arv_canonical, yes) then
                    _npa_fail("declared raw bytes do not match the ARP fields")
                end
            end
        catch npa_arv_error
            set npa_arv_caught to yes
        end
        if npa_arv_caught then
            give back no
        end
        give back yes
    end

    to _npa_ipv4_checksum_valid(data, allow_padding)
        if length(data) < 20 then
            give back no
        end
        if math.floor(data[0] / 16) is not 4 then
            give back no
        end
        set npa_icv_ihl to data[0] % 16
        if npa_icv_ihl < 5 then
            give back no
        end
        set npa_icv_header_length to npa_icv_ihl * 4
        if length(data) < npa_icv_header_length then
            give back no
        end
        set npa_icv_total_length to data[2] * 256 + data[3]
        if npa_icv_total_length < npa_icv_header_length then
            give back no
        end
        if npa_icv_total_length > length(data) then
            give back no
        end
        if npa_icv_total_length < length(data) then
            if not allow_padding then
                give back no
            end
            set npa_icv_pad_index to npa_icv_total_length
            while npa_icv_pad_index < length(data)
                if data[npa_icv_pad_index] is not 0 then
                    give back no
                end
                set npa_icv_pad_index to npa_icv_pad_index + 1
            end
        end
        if _npa_checksum(_npa_slice(data, 0, npa_icv_header_length)) is 0 then
            give back yes
        end
        give back no
    end

    to _npa_ipv6_packet_valid(data)
        if length(data) < 40 then
            give back no
        end
        if math.floor(data[0] / 16) is not 6 then
            give back no
        end
        set npa_i6_payload_length to data[4] * 256 + data[5]
        set npa_i6_total to 40 + npa_i6_payload_length
        if npa_i6_total > length(data) then
            give back no
        end
        // Bytes beyond the declared IPv6 payload length may only be zero
        // Ethernet padding, matching the strict trailing-byte model used for
        // IPv4 frames. Underclaimed payloads carrying garbage are rejected.
        set npa_i6_index to npa_i6_total
        while npa_i6_index < length(data)
            if data[npa_i6_index] is not 0 then
                give back no
            end
            set npa_i6_index to npa_i6_index + 1
        end
        give back yes
    end

    to build_arp(htype, ptype, hlen, plen, opcode, sender_mac, sender_ip, target_mac, target_ip)
        set npa_ba_spec to nothing
        if is_record(htype) then
            set npa_ba_spec to htype
        else if _npa_looks_mac(htype) and _npa_looks_ip(ptype) and _npa_looks_mac(hlen) and _npa_looks_ip(plen) then
            set npa_ba_opcode to _npa_int_value(opcode, "opcode", 1)
            set npa_ba_spec to {hardware_type: NPA_HTYPE_ETHERNET, protocol_type: NPA_ETHERTYPE_IPV4, hardware_length: 6, protocol_length: 4, opcode: npa_ba_opcode, sender_mac: htype, sender_ip: ptype, target_mac: hlen, target_ip: plen}
        else if is_number(htype) and _npa_looks_mac(ptype) and _npa_looks_ip(hlen) and _npa_looks_mac(plen) and _npa_looks_ip(opcode) then
            set npa_ba_spec to {hardware_type: NPA_HTYPE_ETHERNET, protocol_type: NPA_ETHERTYPE_IPV4, hardware_length: 6, protocol_length: 4, opcode: htype, sender_mac: ptype, sender_ip: hlen, target_mac: plen, target_ip: opcode}
        else
            set npa_ba_spec to {hardware_type: htype, protocol_type: ptype, hardware_length: hlen, protocol_length: plen, opcode: opcode, sender_mac: sender_mac, sender_ip: sender_ip, target_mac: target_mac, target_ip: target_ip}
        end
        set npa_ba_htype to _npa_int_value(_npa_field_any(npa_ba_spec, ["hardware_type", "htype", "hwtype", "hardware"], nothing), "hardware_type", NPA_HTYPE_ETHERNET)
        set npa_ba_ptype to _npa_int_value(_npa_field_any(npa_ba_spec, ["protocol_type", "ptype", "protocol"], nothing), "protocol_type", NPA_ETHERTYPE_IPV4)
        set npa_ba_hlen to _npa_int_value(_npa_field_any(npa_ba_spec, ["hardware_length", "hlen", "hwlen", "hardware_len"], nothing), "hardware_length", 6)
        set npa_ba_plen to _npa_int_value(_npa_field_any(npa_ba_spec, ["protocol_length", "plen", "protocol_len"], nothing), "protocol_length", 4)
        set npa_ba_opcode to _npa_int_value(_npa_field_any(npa_ba_spec, ["opcode", "oper", "operation", "op"], nothing), "opcode", 1)
        set npa_ba_parsed to no
        if is_record(htype) then
            if _npa_has_any(htype, ["raw", "required_length", "packet_length"]) then
                set npa_ba_parsed to yes
            end
        end
        if npa_ba_hlen < 1 or npa_ba_hlen > NPA_MAX_ADDRESS_LENGTH then
            _npa_fail("unsupported hardware address length " + to_text(npa_ba_hlen))
        end
        if npa_ba_plen < 1 or npa_ba_plen > NPA_MAX_ADDRESS_LENGTH then
            _npa_fail("unsupported protocol address length " + to_text(npa_ba_plen))
        end
        if npa_ba_hlen is not 6 and not npa_ba_parsed then
            _npa_fail("unsupported hardware address length " + to_text(npa_ba_hlen) + "; only 6-octet Ethernet MAC addresses are supported")
        end
        if npa_ba_plen is not 4 and not npa_ba_parsed then
            _npa_fail("unsupported protocol address length " + to_text(npa_ba_plen) + "; only 4-octet IPv4 addresses are supported")
        end
        set npa_ba_sha to _npa_parse_address(_npa_field_any(npa_ba_spec, _npa_sender_mac_names(), nothing), npa_ba_hlen, "sender MAC", yes)
        set npa_ba_spa to _npa_parse_address(_npa_field_any(npa_ba_spec, _npa_sender_ip_names(), nothing), npa_ba_plen, "sender IPv4", no)
        set npa_ba_tha to _npa_parse_address(_npa_field_any(npa_ba_spec, _npa_target_mac_names(), nothing), npa_ba_hlen, "target MAC", yes)
        set npa_ba_tpa to _npa_parse_address(_npa_field_any(npa_ba_spec, _npa_target_ip_names(), nothing), npa_ba_plen, "target IPv4", no)
        set npa_ba_out to []
        set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_htype / 256))
        set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_htype % 256))
        set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_ptype / 256))
        set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_ptype % 256))
        set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_hlen))
        set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_plen))
        set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_opcode / 256))
        set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_opcode % 256))
        for each npa_ba_value in npa_ba_sha
            set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_value))
        end
        for each npa_ba_value in npa_ba_spa
            set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_value))
        end
        for each npa_ba_value in npa_ba_tha
            set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_value))
        end
        for each npa_ba_value in npa_ba_tpa
            set npa_ba_out to push(npa_ba_out, math.floor(npa_ba_value))
        end
        if is_record(htype) then
            if _npa_has_any(htype, _npa_bc_names()) then
                if not _npa_drc_check(htype, npa_ba_out, no) then
                    _npa_fail("declared raw bytes do not match the ARP fields")
                end
            end
        end
        give back npa_ba_out
    end

    to _npa_payload_bytes(payload, label)
        if is_record(payload) then
            set npa_pb_raw to _npa_field_any(payload, ["bytes", "raw", "wire", "data"], nothing)
            if _npa_looks_arp_record(payload) then
                give back build_arp(payload)
            end
            if not (npa_pb_raw is nothing) then
                give back _npa_bytes(npa_pb_raw, label)
            end
            give back build_arp(payload)
        end
        give back _npa_bytes(payload, label)
    end

    to build_ethernet(dst, src, ethertype, payload)
        set npa_be_dst to nothing
        set npa_be_src to nothing
        set npa_be_ethertype to nothing
        set npa_be_payload to nothing
        set npa_be_padding to nothing
        set npa_be_min_length to nothing
        if is_record(dst) then
            set npa_be_record to dst
            set npa_be_dst to _npa_field_any(npa_be_record, ["destination", "dst", "destination_mac", "dst_mac", "dest", "dest_mac", "to", "receiver_mac"], nothing)
            set npa_be_src to _npa_field_any(npa_be_record, ["source", "src", "source_mac", "src_mac", "from", "sender_mac"], nothing)
            set npa_be_ethertype to _npa_field_any(npa_be_record, ["ethertype", "ether_type", "eth_type", "type", "protocol"], nothing)
            set npa_be_payload to _npa_field_any(npa_be_record, ["payload", "arp", "arp_packet", "data", "body", "packet"], nothing)
            set npa_be_padding to _npa_field_any(npa_be_record, ["padding", "pad_bytes", "trailing"], nothing)
            set npa_be_min_length to _npa_field_any(npa_be_record, ["min_length", "minimum_length", "pad_to", "frame_length"], nothing)
            set npa_be_pad_flag to _npa_field_any(npa_be_record, ["pad", "pad_frame"], nothing)
            if npa_be_min_length is nothing then
                if npa_be_pad_flag is yes then
                    set npa_be_min_length to NPA_ETH_MIN_LENGTH
                end
                if is_number(npa_be_pad_flag) then
                    set npa_be_min_length to npa_be_pad_flag
                end
            end
            if npa_be_payload is nothing then
                if _npa_looks_arp_record(npa_be_record) then
                    set npa_be_payload to npa_be_record
                end
            end
        else
            set npa_be_dst to dst
            set npa_be_src to src
            if is_number(ethertype) then
                set npa_be_ethertype to ethertype
                set npa_be_payload to payload
            else if ethertype is nothing then
                set npa_be_ethertype to NPA_ETHERTYPE_ARP
                set npa_be_payload to payload
            else
                set npa_be_ethertype to NPA_ETHERTYPE_ARP
                set npa_be_payload to ethertype
            end
        end
        if is_record(npa_be_payload) then
            if npa_be_dst is nothing then
                set npa_be_dst to _npa_field_any(npa_be_payload, _npa_target_mac_names(), nothing)
            end
            if npa_be_src is nothing then
                set npa_be_src to _npa_field_any(npa_be_payload, _npa_sender_mac_names(), nothing)
            end
        end
        if npa_be_ethertype is nothing then
            set npa_be_ethertype to NPA_ETHERTYPE_ARP
        end
        if npa_be_payload is nothing then
            set npa_be_payload to []
        end
        set npa_be_dst_bytes to _npa_parse_mac(npa_be_dst, "destination MAC")
        set npa_be_src_bytes to _npa_parse_mac(npa_be_src, "source MAC")
        set npa_be_ethertype_value to _npa_int_value(npa_be_ethertype, "ethertype", NPA_ETHERTYPE_ARP)
        set npa_be_payload_bytes_value to _npa_payload_bytes(npa_be_payload, "Ethernet payload")
        if npa_be_ethertype_value is NPA_ETHERTYPE_IPV4 then
            if length(npa_be_payload_bytes_value) < 20 then
                _npa_fail("IPv4 Ethernet payload must contain at least a 20-byte header")
            end
        else if npa_be_ethertype_value is 34525 then
            if length(npa_be_payload_bytes_value) < 40 then
                _npa_fail("IPv6 Ethernet payload must contain at least a 40-byte header")
            end
        else if npa_be_ethertype_value is NPA_ETHERTYPE_ARP or npa_be_ethertype_value is NPA_ETHERTYPE_RARP then
            if length(npa_be_payload_bytes_value) < NPA_ARP_HEADER_SIZE then
                _npa_fail("ARP/RARP Ethernet payload must contain at least the 8-byte fixed header")
            end
        end
        set npa_be_out to []
        for each npa_be_value in npa_be_dst_bytes
            set npa_be_out to push(npa_be_out, npa_be_value)
        end
        for each npa_be_value in npa_be_src_bytes
            set npa_be_out to push(npa_be_out, npa_be_value)
        end
        set npa_be_out to push(npa_be_out, math.floor(npa_be_ethertype_value / 256))
        set npa_be_out to push(npa_be_out, math.floor(npa_be_ethertype_value % 256))
        for each npa_be_value in npa_be_payload_bytes_value
            set npa_be_out to push(npa_be_out, math.floor(npa_be_value))
        end
        if length(npa_be_out) > NPA_MAX_FRAME_LENGTH then
            _npa_fail("Ethernet frame length exceeds the maximum of 65535 bytes")
        end
        if not (npa_be_padding is nothing) then
            if is_number(npa_be_padding) then
                if not _npa_whole(npa_be_padding) or npa_be_padding < 0 then
                    _npa_fail("Ethernet padding count must be a non-negative whole number")
                end
                if npa_be_padding > NPA_MAX_FRAME_LENGTH then
                    _npa_fail("Ethernet padding count exceeds the maximum frame length")
                end
                if length(npa_be_out) + npa_be_padding > NPA_MAX_FRAME_LENGTH then
                    _npa_fail("Ethernet frame length exceeds the maximum of 65535 bytes")
                end
                set npa_be_pad_index to 0
                while npa_be_pad_index < npa_be_padding
                    set npa_be_out to push(npa_be_out, 0)
                    set npa_be_pad_index to npa_be_pad_index + 1
                end
            else
                set npa_be_pad_bytes to _npa_bytes(npa_be_padding, "Ethernet padding")
                if length(npa_be_out) + length(npa_be_pad_bytes) > NPA_MAX_FRAME_LENGTH then
                    _npa_fail("Ethernet frame length exceeds the maximum of 65535 bytes")
                end
                for each npa_be_value in npa_be_pad_bytes
                    set npa_be_out to push(npa_be_out, npa_be_value)
                end
            end
        end
        if not (npa_be_min_length is nothing) then
            if not _npa_whole(npa_be_min_length) or npa_be_min_length < 0 then
                _npa_fail("minimum Ethernet frame length must be a non-negative whole number")
            end
            if npa_be_min_length > NPA_MAX_FRAME_LENGTH then
                _npa_fail("minimum Ethernet frame length exceeds the maximum of 65535 bytes")
            end
            while length(npa_be_out) < npa_be_min_length
                set npa_be_out to push(npa_be_out, 0)
            end
        end
        give back npa_be_out
    end

    to parse_ethernet(value)
        set npa_pe_data to _npa_bytes(value, "Ethernet frame")
        set npa_pe_total to length(npa_pe_data)
        if npa_pe_total < NPA_ETH_HEADER_SIZE then
            _npa_fail("truncated Ethernet header: frame is " + to_text(npa_pe_total) + " bytes, need at least 14")
        end
        set npa_pe_dst to _npa_slice(npa_pe_data, 0, 6)
        set npa_pe_src to _npa_slice(npa_pe_data, 6, 6)
        set npa_pe_ethertype to _npa_u16(npa_pe_data, 12, "Ethernet EtherType")
        set npa_pe_payload to _npa_slice(npa_pe_data, NPA_ETH_HEADER_SIZE, npa_pe_total - NPA_ETH_HEADER_SIZE)
        set npa_pe_payload_length to length(npa_pe_payload)
        set npa_pe_arp to nothing
        set npa_pe_is_arp to no
        set npa_pe_is_rarp to no
        if npa_pe_ethertype is NPA_ETHERTYPE_ARP then
            set npa_pe_is_arp to yes
        end
        if npa_pe_ethertype is NPA_ETHERTYPE_RARP then
            set npa_pe_is_rarp to yes
        end
        if npa_pe_is_arp or npa_pe_is_rarp then
            set npa_pe_arp_parsed to _npa_parse_arp_impl(npa_pe_payload)
            set npa_pe_arp_required to _npa_field(npa_pe_arp_parsed, "required_length", NPA_ARP_IPV4_LENGTH)
            if npa_pe_arp_required < npa_pe_payload_length then
                set npa_pe_arp to _npa_parse_arp_impl(_npa_slice(npa_pe_payload, 0, npa_pe_arp_required))
            else
                set npa_pe_arp to npa_pe_arp_parsed
            end
        end
        set npa_pe_padding_length to 0
        set npa_pe_padding to []
        if not (npa_pe_arp is nothing) then
            set npa_pe_arp_length to _npa_field(npa_pe_arp, "required_length", NPA_ARP_IPV4_LENGTH)
            set npa_pe_padding_length to npa_pe_payload_length - npa_pe_arp_length
            if npa_pe_padding_length > 0 then
                set npa_pe_padding to _npa_slice(npa_pe_payload, npa_pe_arp_length, npa_pe_padding_length)
            end
        end
        set npa_pe_has_padding to no
        if npa_pe_padding_length > 0 then
            set npa_pe_has_padding to yes
        end
        set npa_pe_undersized to no
        if npa_pe_total < NPA_ETH_MIN_LENGTH then
            set npa_pe_undersized to yes
        end
        give back {
            destination: npa_pe_dst,
            dst: npa_pe_dst,
            destination_mac: npa_pe_dst,
            dst_mac: npa_pe_dst,
            dest: npa_pe_dst,
            dest_mac: npa_pe_dst,
            destination_mac_text: _npa_mac_text(npa_pe_dst),
            dst_mac_text: _npa_mac_text(npa_pe_dst),
            source: npa_pe_src,
            src: npa_pe_src,
            source_mac: npa_pe_src,
            src_mac: npa_pe_src,
            sender_mac: npa_pe_src,
            source_mac_text: _npa_mac_text(npa_pe_src),
            src_mac_text: _npa_mac_text(npa_pe_src),
            ethertype: npa_pe_ethertype,
            ether_type: npa_pe_ethertype,
            eth_type: npa_pe_ethertype,
            type: npa_pe_ethertype,
            ethertype_name: _npa_ethertype_name(npa_pe_ethertype),
            type_name: _npa_ethertype_name(npa_pe_ethertype),
            payload: npa_pe_payload,
            data: npa_pe_payload,
            body: npa_pe_payload,
            payload_length: npa_pe_payload_length,
            arp: npa_pe_arp,
            arp_packet: npa_pe_arp,
            decoded_payload: npa_pe_arp,
            is_arp: npa_pe_is_arp,
            is_rarp: npa_pe_is_rarp,
            header_length: NPA_ETH_HEADER_SIZE,
            frame_length: npa_pe_total,
            length: npa_pe_total,
            padding: npa_pe_padding,
            trailing: npa_pe_padding,
            padding_length: npa_pe_padding_length,
            has_padding: npa_pe_has_padding,
            undersized: npa_pe_undersized,
            truncated: no,
            valid: yes,
            raw: npa_pe_data
        }
    end

    to _npa_is_eth_rec(record)
        if not is_record(record) then
            give back no
        end
        if not _npa_has_any(record, ["destination", "dst", "destination_mac", "dst_mac", "dest", "dest_mac"]) then
            give back no
        end
        if not _npa_has_any(record, ["source", "src", "source_mac", "src_mac"]) then
            give back no
        end
        if not _npa_has_any(record, ["ethertype", "ether_type", "eth_type"]) then
            give back no
        end
        give back yes
    end

    to _npa_bytes_to_arp(data)
        set npa_bta_size to length(data)
        if npa_bta_size >= NPA_ETH_ARP_MIN_LENGTH then
            set npa_bta_caught to no
            try
                set npa_bta_frame to parse_ethernet(data)
            catch npa_bta_frame_error
                set npa_bta_caught to yes
            end
            if npa_bta_caught then
                give back nothing
            end
            if is_record(npa_bta_frame.arp) then
                if not _npa_all_zero_range(npa_bta_frame.padding, 0) then
                    give back nothing
                end
                give back npa_bta_frame.arp
            end
            give back nothing
        end
        if npa_bta_size >= NPA_ETH_HEADER_SIZE then
            set npa_bta_ethertype to _npa_ethertype_at(data, 12)
            if npa_bta_ethertype is NPA_ETHERTYPE_ARP or npa_bta_ethertype is NPA_ETHERTYPE_RARP then
                set npa_bta_caught to no
                try
                    set npa_bta_short_frame to parse_ethernet(data)
                catch npa_bta_short_error
                    set npa_bta_caught to yes
                end
                if not npa_bta_caught then
                    if is_record(npa_bta_short_frame.arp) then
                        if not _npa_all_zero_range(npa_bta_short_frame.padding, 0) then
                            give back nothing
                        end
                        give back npa_bta_short_frame.arp
                    end
                end
            else if npa_bta_ethertype is NPA_ETHERTYPE_IPV4 or npa_bta_ethertype is 34525 then
                give back nothing
            end
        end
        if not _npa_is_bare_arp_packet(data) then
            give back nothing
        end
        set npa_bta_bare_caught to no
        try
            set npa_bta_bare to _npa_parse_arp_impl(data)
        catch npa_bta_bare_error
            set npa_bta_bare_caught to yes
        end
        if npa_bta_bare_caught then
            give back nothing
        end
        give back npa_bta_bare
    end

    to _npa_eth_alias_values_ok(record)
        if not is_record(record) then
            give back no
        end
        set npa_eav_arp to _npa_field_any(record, ["arp", "arp_packet", "decoded_arp", "decoded_payload"], nothing)
        set npa_eav_payload to _npa_field_any(record, ["payload", "data", "body"], nothing)
        if npa_eav_arp is nothing or npa_eav_payload is nothing then
            give back yes
        end
        if is_record(npa_eav_arp) or is_record(npa_eav_payload) then
            if not is_record(npa_eav_arp) or not is_record(npa_eav_payload) then
                if is_record(npa_eav_arp) then
                    if not _npa_arp_record_valid(npa_eav_arp) then
                        give back no
                    end
                    set npa_eav_pbytes to _npa_try_bytes(npa_eav_payload, "Ethernet payload")
                    if npa_eav_pbytes is nothing then
                        give back no
                    end
                    set npa_eav_caught to no
                    try
                        set npa_eav_canonical to build_arp(npa_eav_arp)
                    catch npa_eav_error
                        set npa_eav_caught to yes
                    end
                    if npa_eav_caught then
                        give back no
                    end
                    if length(npa_eav_pbytes) < length(npa_eav_canonical) then
                        give back no
                    end
                    if not _npa_list_equal(_npa_slice(npa_eav_pbytes, 0, length(npa_eav_canonical)), npa_eav_canonical) then
                        give back no
                    end
                    if not _npa_all_zero_range(npa_eav_pbytes, length(npa_eav_canonical)) then
                        give back no
                    end
                    give back yes
                end
                give back no
            end
            if not _npa_same_value(npa_eav_arp, npa_eav_payload) then
                give back no
            end
        end
        give back yes
    end

    to _npa_resolve_arp(value)
        if not is_record(value) then
            if not is_list(value) and not is_text(value) then
                give back nothing
            end
            set npa_ra_data to _npa_try_bytes(value, "ARP value")
            if npa_ra_data is nothing then
                give back nothing
            end
            give back _npa_bytes_to_arp(npa_ra_data)
        end
        set npa_ra_current to value
        set npa_ra_depth to 0
        set npa_ra_nested_names to ["arp", "arp_packet", "decoded_arp", "decoded_payload", "payload", "body"]
        while npa_ra_depth <= NPA_MAX_UNWRAP_DEPTH
            if _npa_looks_arp_record(npa_ra_current) then
                give back npa_ra_current
            end
            if _npa_is_eth_rec(npa_ra_current) then
                if not _npa_eth_alias_values_ok(npa_ra_current) then
                    give back nothing
                end
                set npa_ra_nested to _npa_field_any(npa_ra_current, ["arp", "arp_packet", "decoded_arp", "decoded_payload"], nothing)
                if npa_ra_nested is nothing then
                    set npa_ra_nested to _npa_field_any(npa_ra_current, ["payload", "data", "body"], nothing)
                    if not is_record(npa_ra_nested) then
                        set npa_ra_nested to nothing
                    end
                end
            else
                set npa_ra_nested to _npa_field_any(npa_ra_current, npa_ra_nested_names, nothing)
            end
            if is_record(npa_ra_nested) then
                if npa_ra_depth >= NPA_MAX_UNWRAP_DEPTH then
                    give back nothing
                end
                set npa_ra_current to npa_ra_nested
                set npa_ra_depth to npa_ra_depth + 1
            else
                set npa_ra_raw to _npa_field_any(npa_ra_current, ["raw", "wire", "bytes", "data"], nothing)
                if not (npa_ra_raw is nothing) then
                    if is_list(npa_ra_raw) or is_text(npa_ra_raw) then
                        set npa_ra_data to _npa_try_bytes(npa_ra_raw, "ARP value")
                        if not (npa_ra_data is nothing) then
                            give back _npa_bytes_to_arp(npa_ra_data)
                        end
                    end
                end
                give back nothing
            end
        end
        give back nothing
    end

    to _npa_arp_gratuitous_valid(record)
        if not is_record(record) then
            give back no
        end
        if not _npa_arp_record_valid(record) then
            give back no
        end
        set npa_agv_opcode to _npa_field_any(record, ["opcode", "oper", "operation", "op"], nothing)
        set npa_agv_opcode_num to 1
        if not (npa_agv_opcode is nothing) then
            if not is_number(npa_agv_opcode) then
                give back no
            end
            if not _npa_whole(npa_agv_opcode) then
                give back no
            end
            if npa_agv_opcode < 0 or npa_agv_opcode > 65535 then
                give back no
            end
            set npa_agv_opcode_num to math.floor(npa_agv_opcode)
        end
        if npa_agv_opcode_num is not 1 and npa_agv_opcode_num is not 2 then
            give back no
        end
        give back yes
    end

    to _npa_gr_impl(value, target_ip)
        if not (target_ip is nothing) then
            set npa_g2_sender to nothing
            if _npa_looks_ip(value) then
                set npa_g2_sender to value
            else
                set npa_g2_arp to _npa_resolve_arp(value)
                if not (npa_g2_arp is nothing) then
                    if not _npa_arp_gratuitous_valid(npa_g2_arp) then
                        give back no
                    end
                    set npa_g2_sender to _npa_field_any(npa_g2_arp, _npa_sender_ip_names(), nothing)
                end
            end
            set npa_g2_target to target_ip
            if is_record(target_ip) then
                set npa_g2_target to _npa_field_any(target_ip, _npa_target_ip_names(), nothing)
            end
            if npa_g2_sender is nothing or npa_g2_target is nothing then
                give back no
            end
            if is_text(npa_g2_sender) then
                set npa_g2_sender to _npa_text_ip(npa_g2_sender)
            end
            if is_text(npa_g2_target) then
                set npa_g2_target to _npa_text_ip(npa_g2_target)
            end
            if not is_list(npa_g2_sender) or not is_list(npa_g2_target) then
                give back no
            end
            if not _npa_looks_ip(npa_g2_sender) or not _npa_looks_ip(npa_g2_target) then
                give back no
            end
            give back _npa_list_equal(npa_g2_sender, npa_g2_target)
        end
        set npa_g_arp to _npa_resolve_arp(value)
        if npa_g_arp is nothing then
            give back no
        end
        if not _npa_arp_gratuitous_valid(npa_g_arp) then
            give back no
        end
        set npa_g_sender to _npa_field_any(npa_g_arp, _npa_sender_ip_names(), nothing)
        set npa_g_target_value to _npa_field_any(npa_g_arp, _npa_target_ip_names(), nothing)
        if is_text(npa_g_sender) then
            set npa_g_sender to _npa_text_ip(npa_g_sender)
        end
        if is_text(npa_g_target_value) then
            set npa_g_target_value to _npa_text_ip(npa_g_target_value)
        end
        if not is_list(npa_g_sender) or not is_list(npa_g_target_value) then
            give back no
        end
        if not _npa_looks_ip(npa_g_sender) or not _npa_looks_ip(npa_g_target_value) then
            give back no
        end
        give back _npa_list_equal(npa_g_sender, npa_g_target_value)
    end

    to is_gratuitous_arp(value, target_ip)
        set npa_wg_out to no
        set npa_wg_caught to no
        try
            set npa_wg_out to _npa_gr_impl(value, target_ip)
        catch npa_wg_error
            set npa_wg_caught to yes
        end
        if npa_wg_caught then
            give back no
        end
        give back npa_wg_out
    end

    to _npa_eth_raw_ok(record, raw_data)
        if not is_list(raw_data) then
            give back no
        end
        if not _npa_eth_alias_values_ok(record) then
            give back no
        end
        if length(raw_data) < NPA_ETH_HEADER_SIZE then
            give back no
        end
        set npa_erc_dst to _npa_field_any(record, ["destination", "dst", "destination_mac", "dst_mac", "dest", "dest_mac"], nothing)
        set npa_erc_src to _npa_field_any(record, ["source", "src", "source_mac", "src_mac"], nothing)
        set npa_erc_type to _npa_field_any(record, ["ethertype", "ether_type", "eth_type"], nothing)
        if npa_erc_dst is nothing or npa_erc_src is nothing or npa_erc_type is nothing then
            give back no
        end
        set npa_erc_dst_bytes to _npa_try_bytes(npa_erc_dst, "destination MAC")
        set npa_erc_src_bytes to _npa_try_bytes(npa_erc_src, "source MAC")
        if npa_erc_dst_bytes is nothing or npa_erc_src_bytes is nothing then
            give back no
        end
        if length(npa_erc_dst_bytes) is not 6 or length(npa_erc_src_bytes) is not 6 then
            give back no
        end
        if not _npa_whole(npa_erc_type) or npa_erc_type < 0 or npa_erc_type > 65535 then
            give back no
        end
        set npa_erc_payload to _npa_field_any(record, ["payload", "data", "body"], nothing)
        if npa_erc_payload is nothing then
            give back no
        end
        set npa_erc_payload_bytes to _npa_try_bytes(npa_erc_payload, "Ethernet payload")
        if npa_erc_payload_bytes is nothing then
            give back no
        end
        if length(raw_data) is not NPA_ETH_HEADER_SIZE + length(npa_erc_payload_bytes) then
            give back no
        end
        if not _npa_list_equal(_npa_slice(raw_data, 0, 6), npa_erc_dst_bytes) then
            give back no
        end
        if not _npa_list_equal(_npa_slice(raw_data, 6, 6), npa_erc_src_bytes) then
            give back no
        end
        if not _npa_list_equal(_npa_slice(raw_data, 12, 2), [math.floor(npa_erc_type / 256), math.floor(npa_erc_type % 256)]) then
            give back no
        end
        if not _npa_list_equal(_npa_slice(raw_data, NPA_ETH_HEADER_SIZE, length(npa_erc_payload_bytes)), npa_erc_payload_bytes) then
            give back no
        end
        set npa_erc_frame_len to _npa_field(record, "frame_length", nothing)
        if not (npa_erc_frame_len is nothing) then
            if not _npa_whole(npa_erc_frame_len) or npa_erc_frame_len is not length(raw_data) then
                give back no
            end
        end
        set npa_erc_len to _npa_field(record, "length", nothing)
        if not (npa_erc_len is nothing) then
            if not _npa_whole(npa_erc_len) or npa_erc_len is not length(raw_data) then
                give back no
            end
        end
        give back yes
    end

    to _npa_alias_ok(record)
        if not is_record(record) then
            give back no
        end
        set npa_agc_checked to _npa_field_any(record, _npa_sender_mac_names(), nothing)
        set npa_agc_checked to _npa_field_any(record, _npa_sender_ip_names(), nothing)
        set npa_agc_checked to _npa_field_any(record, _npa_target_mac_names(), nothing)
        set npa_agc_checked to _npa_field_any(record, _npa_target_ip_names(), nothing)
        set npa_agc_checked to _npa_field_any(record, ["hardware_type", "htype", "hwtype", "hardware"], nothing)
        set npa_agc_checked to _npa_field_any(record, ["protocol_type", "ptype", "protocol"], nothing)
        set npa_agc_checked to _npa_field_any(record, ["hardware_length", "hlen", "hwlen", "hardware_len"], nothing)
        set npa_agc_checked to _npa_field_any(record, ["protocol_length", "plen", "protocol_len"], nothing)
        set npa_agc_checked to _npa_field_any(record, ["opcode", "oper", "operation", "op"], nothing)
        give back yes
    end

    to _npa_rec_bytes(record_bytes, is_ethernet)
        if is_list(record_bytes) or is_text(record_bytes) then
            // Always return a validated defensive copy rather than aliasing
            // the caller's mutable list.
            give back _npa_try_bytes(record_bytes, "checksum data")
        end
        give back nothing
    end

    to _npa_arp_checksum_valid(payload)
        if not is_list(payload) then
            give back no
        end
        if length(payload) < NPA_ARP_HEADER_SIZE then
            give back no
        end
        set npa_acv_caught to no
        try
            set npa_acv_parsed to _npa_parse_arp_impl(payload)
        catch npa_acv_error
            set npa_acv_caught to yes
        end
        if npa_acv_caught then
            give back no
        end
        if not is_record(npa_acv_parsed) then
            give back no
        end
        if npa_acv_parsed.valid is not yes then
            give back no
        end
        if npa_acv_parsed.required_length > length(payload) then
            give back no
        end
        if not _npa_all_zero_range(payload, npa_acv_parsed.required_length) then
            give back no
        end
        give back yes
    end

    to _npa_cv_impl(value, expected)
        if is_record(value) then
            set npa_cv_is_arp_fields to _npa_looks_arp_record(value)
            if not _npa_alias_ok(value) then
                give back no
            end
            set npa_cv_is_ethernet to _npa_is_eth_rec(value)
            if npa_cv_is_ethernet then
                // Ethernet frame records keep frame-level byte aliases (raw,
                // wire, bytes) separate from payload aliases (payload, data,
                // body); payload agreement is enforced by _npa_eth_raw_ok.
                set npa_cv_names to ["bytes", "raw", "wire"]
            else
                set npa_cv_names to _npa_bc_names()
            end
            set npa_cv_found to no
            set npa_cv_record_bytes to nothing
            set npa_cv_index to 0
            while npa_cv_index < length(npa_cv_names)
                if _npa_has_field(value, npa_cv_names[npa_cv_index]) then
                    set npa_cv_found to yes
                    set npa_cv_candidate to _npa_field(value, npa_cv_names[npa_cv_index], nothing)
                    if npa_cv_candidate is nothing then
                        give back no
                    end
                    set npa_cv_decoded to _npa_try_bytes(npa_cv_candidate, "checksum data")
                    if npa_cv_decoded is nothing then
                        give back no
                    end
                    if npa_cv_record_bytes is nothing then
                        set npa_cv_record_bytes to npa_cv_decoded
                    else
                        if not _npa_list_equal(npa_cv_record_bytes, npa_cv_decoded) then
                            give back no
                        end
                    end
                end
                set npa_cv_index to npa_cv_index + 1
            end
            if npa_cv_is_arp_fields then
                if not (expected is nothing) then
                    give back no
                end
                if not _npa_arp_record_valid(value) then
                    give back no
                end
                if npa_cv_record_bytes is nothing then
                    set npa_cv_record_bytes to build_arp(value)
                end
            end
            if npa_cv_found then
                if npa_cv_record_bytes is nothing then
                    give back no
                end
                if npa_cv_is_ethernet then
                    if not _npa_eth_raw_ok(value, npa_cv_record_bytes) then
                        give back no
                    end
                end
            else
                if npa_cv_is_arp_fields then
                    if not (expected is nothing) then
                        give back no
                    end
                    if _npa_arp_record_valid(value) then
                        give back yes
                    end
                end
                give back no
            end
            set npa_cv_data to _npa_rec_bytes(npa_cv_record_bytes, npa_cv_is_ethernet)
            if npa_cv_data is nothing then
                give back no
            end
        else
            if not is_list(value) and not is_text(value) then
                give back no
            end
            set npa_cv_data to _npa_try_bytes(value, "checksum data")
            if npa_cv_data is nothing then
                give back no
            end
        end
        if not (expected is nothing) then
            if not is_number(expected) then
                give back no
            end
            if not _npa_whole(expected) then
                give back no
            end
            if expected < 0 or expected > 65535 then
                give back no
            end
            if length(npa_cv_data) >= 2 then
                if _npa_checksum(npa_cv_data) is expected then
                    give back yes
                end
            end
            if length(npa_cv_data) >= 2 then
                set npa_cv_stored to npa_cv_data[length(npa_cv_data) - 2] * 256 + npa_cv_data[length(npa_cv_data) - 1]
                if npa_cv_stored is expected then
                    set npa_cv_without to _npa_slice(npa_cv_data, 0, length(npa_cv_data) - 2)
                    if length(npa_cv_without) >= 1 then
                        if _npa_checksum(npa_cv_without) is npa_cv_stored then
                            give back yes
                        end
                    end
                end
            end
            give back no
        end
        if length(npa_cv_data) >= NPA_ETH_HEADER_SIZE then
            set npa_cv_ethertype to npa_cv_data[12] * 256 + npa_cv_data[13]
            if npa_cv_ethertype is NPA_ETHERTYPE_ARP or npa_cv_ethertype is NPA_ETHERTYPE_RARP then
                set npa_cv_payload to _npa_slice(npa_cv_data, NPA_ETH_HEADER_SIZE, length(npa_cv_data) - NPA_ETH_HEADER_SIZE)
                if _npa_arp_checksum_valid(npa_cv_payload) then
                    give back yes
                end
                // A short bare ARP packet whose sender MAC ends in 08:06 can
                // collide with the ARP EtherType; fall back to strict bare ARP
                // parsing only when the bytes are too short for a full frame.
                if length(npa_cv_data) < NPA_ETH_ARP_MIN_LENGTH then
                    if _npa_is_bare_arp_packet(npa_cv_data) then
                        give back yes
                    end
                end
                give back no
            end
            if npa_cv_ethertype is NPA_ETHERTYPE_IPV4 then
                give back _npa_ipv4_checksum_valid(_npa_slice(npa_cv_data, NPA_ETH_HEADER_SIZE, length(npa_cv_data) - NPA_ETH_HEADER_SIZE), yes)
            end
            if npa_cv_ethertype is 34525 then
                give back _npa_ipv6_packet_valid(_npa_slice(npa_cv_data, NPA_ETH_HEADER_SIZE, length(npa_cv_data) - NPA_ETH_HEADER_SIZE))
            end
            if length(npa_cv_data) >= NPA_ETH_ARP_MIN_LENGTH then
                if npa_cv_ethertype >= 1536 then
                    // A complete Ethernet-sized frame carrying an unrecognized
                    // non-ARP/IPv4/IPv6 EtherType must never be reinterpreted as
                    // a bare IPv4 header or a generic checksum operand.
                    give back no
                end
            end
            if length(npa_cv_data) >= 20 then
                if math.floor(npa_cv_data[0] / 16) is 4 then
                    // Bare IPv4 packets must exactly match their declared total
                    // length; trailing bytes are not accepted as checksum-valid.
                    give back _npa_ipv4_checksum_valid(npa_cv_data, no)
                end
            end
            if length(npa_cv_data) >= 40 then
                if math.floor(npa_cv_data[0] / 16) is 6 then
                    // Bare IPv6 bytes are never accepted; IPv6 must be carried
                    // by a complete Ethernet frame with EtherType 0x86DD.
                    give back no
                end
            end
            if length(npa_cv_data) >= NPA_ETH_ARP_MIN_LENGTH then
                // A complete Ethernet-sized frame with an unrecognized or
                // non-ARP EtherType must never be reinterpreted as bare ARP.
                give back no
            end
        end
        if _npa_is_bare_arp_packet(npa_cv_data) then
            give back yes
        end
        if length(npa_cv_data) >= 14 then
            give back no
        end
        if length(npa_cv_data) < 3 then
            give back no
        end
        if _npa_checksum(npa_cv_data) is 0 then
            give back yes
        end
        give back no
    end

    to checksum_valid(value, expected)
        set npa_wcv_out to no
        set npa_wcv_caught to no
        try
            set npa_wcv_out to _npa_cv_impl(value, expected)
        catch npa_wcv_error
            set npa_wcv_caught to yes
        end
        if npa_wcv_caught then
            give back no
        end
        give back npa_wcv_out
    end

    to mac_to_text(value)
        give back _npa_mac_text(_npa_parse_mac(value, "MAC"))
    end

    to ipv4_to_text(value)
        give back _npa_ip_text(_npa_parse_ip(value, "IPv4"))
    end

    export parse_ethernet, parse_arp, build_arp, build_ethernet, is_gratuitous_arp, checksum_valid
    export mac_to_text, ipv4_to_text
end
