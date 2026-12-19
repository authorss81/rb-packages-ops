module net_dns_packet
    to is_digit_byte(value)
        give back value >= 48 and value <= 57
    end

    to is_upper_byte(value)
        give back value >= 65 and value <= 90
    end

    to is_lower_byte(value)
        give back value >= 97 and value <= 122
    end

    to is_label_byte(value)
        if is_digit_byte(value) then
            give back yes
        end
        if is_upper_byte(value) then
            give back yes
        end
        if is_lower_byte(value) then
            give back yes
        end
        if value is 45 then
            give back yes
        end
        if value is 95 then
            give back yes
        end
        give back no
    end

    to label_is_valid(label)
        set raw to bytes_from_text(label)
        set count to length(raw)
        if count < 1 then
            give back no
        end
        if count > 63 then
            give back no
        end
        if label is "*" then
            give back yes
        end
        if raw[0] is 45 then
            give back no
        end
        if raw[count - 1] is 45 then
            give back no
        end
        set index to 0
        while index < count
            if not is_label_byte(raw[index]) then
                give back no
            end
            set index to index + 1
        end
        give back yes
    end

    to wire_length_of(domain)
        set labels to split(domain, ".")
        set total to 1
        for each label in labels
            set total to total + length(bytes_from_text(label)) + 1
        end
        give back total
    end

    to validate_domain(domain)
        if not is_text(domain) then
            give back no
        end
        if length(domain) is 0 then
            give back no
        end
        if domain is "." then
            give back yes
        end
        set body to domain
        if ends_with(body, ".") then
            set body to text.slice(body, 0, length(body) - 1)
        end
        if length(body) is 0 then
            give back no
        end
        if length(body) > 253 then
            give back no
        end
        if starts_with(body, ".") then
            give back no
        end
        if ends_with(body, ".") then
            give back no
        end
        if contains(body, "..") then
            give back no
        end
        set labels to split(body, ".")
        for each label in labels
            if not label_is_valid(label) then
                give back no
            end
        end
        if wire_length_of(body) > 255 then
            give back no
        end
        give back yes
    end

    to encode_qname(domain)
        if not validate_domain(domain) then
            give back []
        end
        if domain is "." then
            give back [0]
        end
        set body to domain
        if ends_with(body, ".") then
            set body to text.slice(body, 0, length(body) - 1)
        end
        set output to []
        set labels to split(body, ".")
        for each label in labels
            set raw to bytes_from_text(label)
            set output to push(output, length(raw))
            for each value in raw
                set output to push(output, value)
            end
        end
        give back push(output, 0)
    end

    to slice_bytes(wire, start, count)
        set slice_output to []
        set slice_index to 0
        while slice_index < count
            set slice_output to push(slice_output, wire[start + slice_index])
            set slice_index to slice_index + 1
        end
        give back slice_output
    end

    to decode_at(wire, start, visited)
        set dec_position to start
        set dec_labels to []
        set dec_next_offset to nothing
        set dec_ok to yes
        set dec_visited to visited
        set dec_done to no
        while dec_ok and not dec_done
            if dec_position < 0 or dec_position >= length(wire) then
                set dec_ok to no
            else
                if contains(dec_visited, dec_position) then
                    set dec_ok to no
                else
                    set dec_visited to push(dec_visited, dec_position)
                    set dec_marker to wire[dec_position]
                    if dec_marker is 0 then
                        if dec_next_offset is nothing then
                            set dec_next_offset to dec_position + 1
                        end
                        set dec_done to yes
                    else
                        if dec_marker >= 192 then
                            if dec_position + 1 >= length(wire) then
                                set dec_ok to no
                            else
                                set dec_target to (dec_marker - 192) * 256 + wire[dec_position + 1]
                                if dec_next_offset is nothing then
                                    set dec_next_offset to dec_position + 2
                                end
                                set dec_position to dec_target
                            end
                        else
                            if dec_marker > 63 then
                                set dec_ok to no
                            else
                                if dec_position + 1 + dec_marker > length(wire) then
                                    set dec_ok to no
                                else
                                    set dec_label to slice_bytes(wire, dec_position + 1, dec_marker)
                                    set dec_labels to push(dec_labels, dec_label)
                                    set dec_position to dec_position + 1 + dec_marker
                                end
                            end
                        end
                    end
                end
            end
        end
        if dec_ok and not (dec_next_offset is nothing) then
            give back {ok: yes, labels: dec_labels, next_offset: dec_next_offset}
        end
        give back {ok: no, labels: [], next_offset: start}
    end

    to decode_qname(wire, start)
        if not is_list(wire) then
            give back nothing
        end
        if start is nothing then
            set start to 0
        end
        if not is_number(start) then
            give back nothing
        end
        if not (floor(start) is start) then
            give back nothing
        end
        if start < 0 or start >= length(wire) then
            give back nothing
        end
        set result to decode_at(wire, start, [])
        if not result.ok then
            give back nothing
        end
        set parts to []
        for each label in result.labels
            set index to 0
            while index < length(label)
                set value to label[index]
                if value < 1 or value > 127 then
                    give back nothing
                end
                set index to index + 1
            end
            set parts to push(parts, bytes_text(label))
        end
        give back join(parts, ".")
    end

    to type_name_for(number)
        if number is 1 then
            give back "A"
        end
        if number is 2 then
            give back "NS"
        end
        if number is 3 then
            give back "MD"
        end
        if number is 4 then
            give back "MF"
        end
        if number is 5 then
            give back "CNAME"
        end
        if number is 6 then
            give back "SOA"
        end
        if number is 7 then
            give back "MB"
        end
        if number is 8 then
            give back "MG"
        end
        if number is 9 then
            give back "MR"
        end
        if number is 10 then
            give back "NULL"
        end
        if number is 11 then
            give back "WKS"
        end
        if number is 12 then
            give back "PTR"
        end
        if number is 13 then
            give back "HINFO"
        end
        if number is 14 then
            give back "MINFO"
        end
        if number is 15 then
            give back "MX"
        end
        if number is 16 then
            give back "TXT"
        end
        if number is 17 then
            give back "RP"
        end
        if number is 18 then
            give back "AFSDB"
        end
        if number is 19 then
            give back "X25"
        end
        if number is 20 then
            give back "ISDN"
        end
        if number is 21 then
            give back "RT"
        end
        if number is 22 then
            give back "NSAP"
        end
        if number is 23 then
            give back "NSAP-PTR"
        end
        if number is 24 then
            give back "SIG"
        end
        if number is 25 then
            give back "KEY"
        end
        if number is 26 then
            give back "PX"
        end
        if number is 27 then
            give back "GPOS"
        end
        if number is 28 then
            give back "AAAA"
        end
        if number is 29 then
            give back "LOC"
        end
        if number is 31 then
            give back "EID"
        end
        if number is 32 then
            give back "NIMLOC"
        end
        if number is 33 then
            give back "SRV"
        end
        if number is 34 then
            give back "ATMA"
        end
        if number is 35 then
            give back "NAPTR"
        end
        if number is 36 then
            give back "KX"
        end
        if number is 37 then
            give back "CERT"
        end
        if number is 38 then
            give back "A6"
        end
        if number is 39 then
            give back "DNAME"
        end
        if number is 40 then
            give back "SINK"
        end
        if number is 41 then
            give back "OPT"
        end
        if number is 42 then
            give back "APL"
        end
        if number is 43 then
            give back "DS"
        end
        if number is 44 then
            give back "SSHFP"
        end
        if number is 45 then
            give back "IPSECKEY"
        end
        if number is 46 then
            give back "RRSIG"
        end
        if number is 47 then
            give back "NSEC"
        end
        if number is 48 then
            give back "DNSKEY"
        end
        if number is 49 then
            give back "DHCID"
        end
        if number is 50 then
            give back "NSEC3"
        end
        if number is 51 then
            give back "NSEC3PARAM"
        end
        if number is 52 then
            give back "TLSA"
        end
        if number is 53 then
            give back "SMIMEA"
        end
        if number is 55 then
            give back "HIP"
        end
        if number is 56 then
            give back "NINFO"
        end
        if number is 57 then
            give back "RKEY"
        end
        if number is 58 then
            give back "TALINK"
        end
        if number is 59 then
            give back "CDS"
        end
        if number is 60 then
            give back "CDNSKEY"
        end
        if number is 61 then
            give back "OPENPGPKEY"
        end
        if number is 62 then
            give back "CSYNC"
        end
        if number is 63 then
            give back "ZONEMD"
        end
        if number is 64 then
            give back "SVCB"
        end
        if number is 65 then
            give back "HTTPS"
        end
        if number is 99 then
            give back "SPF"
        end
        if number is 100 then
            give back "UINFO"
        end
        if number is 101 then
            give back "UID"
        end
        if number is 102 then
            give back "GID"
        end
        if number is 103 then
            give back "UNSPEC"
        end
        if number is 104 then
            give back "NID"
        end
        if number is 105 then
            give back "L32"
        end
        if number is 106 then
            give back "L64"
        end
        if number is 107 then
            give back "LP"
        end
        if number is 108 then
            give back "EUI48"
        end
        if number is 109 then
            give back "EUI64"
        end
        if number is 249 then
            give back "TKEY"
        end
        if number is 250 then
            give back "TSIG"
        end
        if number is 251 then
            give back "IXFR"
        end
        if number is 252 then
            give back "AXFR"
        end
        if number is 255 then
            give back "ANY"
        end
        if number is 256 then
            give back "URI"
        end
        if number is 257 then
            give back "CAA"
        end
        if number is 32768 then
            give back "TA"
        end
        if number is 32769 then
            give back "DLV"
        end
        give back "TYPE" + to_text(number)
    end

    to type_name_for_text(name)
        set upper to uppercase(name)
        if upper is "A" then
            give back "A"
        end
        if upper is "NS" then
            give back "NS"
        end
        if upper is "CNAME" then
            give back "CNAME"
        end
        if upper is "SOA" then
            give back "SOA"
        end
        if upper is "PTR" then
            give back "PTR"
        end
        if upper is "MX" then
            give back "MX"
        end
        if upper is "TXT" then
            give back "TXT"
        end
        if upper is "AAAA" then
            give back "AAAA"
        end
        if upper is "SRV" then
            give back "SRV"
        end
        if upper is "NAPTR" then
            give back "NAPTR"
        end
        if upper is "OPT" then
            give back "OPT"
        end
        if upper is "DS" then
            give back "DS"
        end
        if upper is "RRSIG" then
            give back "RRSIG"
        end
        if upper is "NSEC" then
            give back "NSEC"
        end
        if upper is "DNSKEY" then
            give back "DNSKEY"
        end
        if upper is "SVCB" then
            give back "SVCB"
        end
        if upper is "HTTPS" then
            give back "HTTPS"
        end
        if upper is "CAA" then
            give back "CAA"
        end
        if upper is "ANY" then
            give back "ANY"
        end
        if upper is "AXFR" then
            give back "AXFR"
        end
        if upper is "IXFR" then
            give back "IXFR"
        end
        if starts_with(upper, "TYPE") then
            give back upper
        end
        give back ""
    end

    to record_type_name(record_type)
        if is_number(record_type) then
            if record_type < 0 or record_type > 65535 then
                give back ""
            end
            if not (floor(record_type) is record_type) then
                give back ""
            end
            give back type_name_for(record_type)
        end
        if is_text(record_type) then
            give back type_name_for_text(record_type)
        end
        give back ""
    end

    to field_of(record, name, fallback)
        if not is_record(record) then
            give back fallback
        end
        set lookup_names to keys(record)
        set lookup_values to values(record)
        set lookup_index to 0
        while lookup_index < length(lookup_names)
            if lookup_names[lookup_index] is name then
                give back lookup_values[lookup_index]
            end
            set lookup_index to lookup_index + 1
        end
        give back fallback
    end

    to field_any(record, names, fallback)
        set alias_index to 0
        while alias_index < length(names)
            set alias_value to field_of(record, names[alias_index], nothing)
            if not (alias_value is nothing) then
                give back alias_value
            end
            set alias_index to alias_index + 1
        end
        give back fallback
    end

    to flag_on(value)
        if value is 1 then
            give back yes
        end
        if value is yes then
            give back yes
        end
        give back no
    end

    to flags_from_record(record)
        set flags to 0
        if flag_on(field_of(record, "qr", 0)) then
            set flags to flags + 32768
        end
        set opcode to field_of(record, "opcode", 0)
        if is_number(opcode) then
            set flags to flags + (floor(opcode) % 16) * 2048
        end
        if flag_on(field_of(record, "aa", 0)) then
            set flags to flags + 1024
        end
        if flag_on(field_of(record, "tc", 0)) then
            set flags to flags + 512
        end
        if flag_on(field_of(record, "rd", 0)) then
            set flags to flags + 256
        end
        if flag_on(field_of(record, "ra", 0)) then
            set flags to flags + 128
        end
        set z to field_of(record, "z", 0)
        if is_number(z) then
            set flags to flags + (floor(z) % 8) * 16
        end
        set rcode to field_of(record, "rcode", 0)
        if is_number(rcode) then
            set flags to flags + floor(rcode) % 16
        end
        give back flags
    end

    to to_u16(value)
        if not is_number(value) then
            give back 0
        end
        if value < 0 or value > 65535 then
            give back 0
        end
        if not (floor(value) is value) then
            give back 0
        end
        give back value
    end

    to header_bytes(id, flags, qdcount, ancount, nscount, arcount)
        set output to []
        set words to [to_u16(id), to_u16(flags), to_u16(qdcount), to_u16(ancount), to_u16(nscount), to_u16(arcount)]
        for each word in words
            set output to push(output, floor(word / 256))
            set output to push(output, word % 256)
        end
        give back output
    end

    to build_header(id, flags, qdcount, ancount, nscount, arcount)
        if is_record(id) then
            set header to id
            set header_id to field_any(header, ["id", "transaction_id"], 0)
            set header_flags to field_of(header, "flags", nothing)
            if header_flags is nothing then
                set header_flags to flags_from_record(header)
            end
            if is_record(header_flags) then
                set header_flags to flags_from_record(header_flags)
            end
            set header_qd to field_any(header, ["qdcount", "qd", "questions"], 0)
            set header_an to field_any(header, ["ancount", "an", "answers"], 0)
            set header_ns to field_any(header, ["nscount", "ns", "authority"], 0)
            set header_ar to field_any(header, ["arcount", "ar", "additional"], 0)
            give back header_bytes(header_id, header_flags, header_qd, header_an, header_ns, header_ar)
        end
        if is_record(flags) then
            set flags to flags_from_record(flags)
        end
        give back header_bytes(id, flags, qdcount, ancount, nscount, arcount)
    end

    export encode_qname
    export decode_qname
    export build_header
    export record_type_name
    export validate_domain
end
