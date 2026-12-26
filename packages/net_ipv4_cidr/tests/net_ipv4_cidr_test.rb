test "parse_ip parses ordinary dotted-decimal addresses"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip("192.168.1.10") to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("0.0.0.0") to be [0, 0, 0, 0]
    expect net_ipv4_cidr.parse_ip("255.255.255.255") to be [255, 255, 255, 255]
    expect net_ipv4_cidr.parse_ip("8.8.4.4") to be [8, 8, 4, 4]
    expect net_ipv4_cidr.parse_ip("1.22.100.255") to be [1, 22, 100, 255]
end

test "parse_ip trims whitespace and accepts cidr suffixes"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip(" 127.0.0.1 ") to be [127, 0, 0, 1]
    expect net_ipv4_cidr.parse_ip("10.20.30.40/12") to be [10, 20, 30, 40]
    expect net_ipv4_cidr.parse_ip("192.168.1.10/255.255.255.0") to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("203.0.113.7/32") to be [203, 0, 113, 7]
end

test "parse_ip accepts octet lists and unsigned integers"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip([10, 0, 0, 1]) to be [10, 0, 0, 1]
    expect net_ipv4_cidr.parse_ip(3232235786) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip(0) to be [0, 0, 0, 0]
    expect net_ipv4_cidr.parse_ip(4294967295) to be [255, 255, 255, 255]
end

test "parse_ip rejects malformed addresses"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip("") to be nothing
    expect net_ipv4_cidr.parse_ip("   ") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4.5") to be nothing
    expect net_ipv4_cidr.parse_ip("1..2.3") to be nothing
    expect net_ipv4_cidr.parse_ip(".1.2.3") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.") to be nothing
    expect net_ipv4_cidr.parse_ip("256.1.1.1") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.256") to be nothing
    expect net_ipv4_cidr.parse_ip("-1.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.a") to be nothing
    expect net_ipv4_cidr.parse_ip("01.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.04") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4\n") to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip("1.2\t.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("::1") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/33") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4//24") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/abc") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/024") to be nothing
end

test "parse_ip rejects invalid non-text values"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip(nothing) to be nothing
    expect net_ipv4_cidr.parse_ip(1.5) to be nothing
    expect net_ipv4_cidr.parse_ip(-1) to be nothing
    expect net_ipv4_cidr.parse_ip(4294967296) to be nothing
    expect net_ipv4_cidr.parse_ip([1, 2, 3]) to be nothing
    expect net_ipv4_cidr.parse_ip([1, 2, 3, 4, 5]) to be nothing
    expect net_ipv4_cidr.parse_ip([1, 2, 3, 256]) to be nothing
    expect net_ipv4_cidr.parse_ip([1, 2, 3, "4"]) to be nothing
    expect net_ipv4_cidr.parse_ip([1.5, 2, 3, 4]) to be nothing
end

test "parse_ip accepts cidr records and record forms"
    import net_ipv4_cidr
    set block to net_ipv4_cidr.parse_cidr("192.168.1.10/24")
    expect net_ipv4_cidr.parse_ip(block) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip({ip: [1, 2, 3, 4]}) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip({ip: "10.20.30.40/12"}) to be [10, 20, 30, 40]
    expect net_ipv4_cidr.parse_ip({octets: [5, 6, 7, 8]}) to be [5, 6, 7, 8]
    expect net_ipv4_cidr.parse_ip({address: "10.0.0.1"}) to be [10, 0, 0, 1]
    expect net_ipv4_cidr.parse_ip({network: "172.16.5.4/12"}) to be [172, 16, 5, 4]
    expect net_ipv4_cidr.parse_ip({network_u32: 167772161}) to be nothing
    expect net_ipv4_cidr.parse_ip({dir: "x"}) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: "bad"}) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: [1, 2, 3]}) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: "10.0.0.1/33"}) to be nothing
end

test "parse_ip validates an optional prefix without changing the address"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip("192.168.1.10", 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10", "24") to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10", 0) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10", 32) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10", 33) to be nothing
    expect net_ipv4_cidr.parse_ip("192.168.1.10", -1) to be nothing
    expect net_ipv4_cidr.parse_ip("192.168.1.10", "024") to be nothing
    expect net_ipv4_cidr.parse_ip("192.168.1.10", "x") to be nothing
end

test "parse_cidr builds a complete record for a host block"
    import net_ipv4_cidr
    set block to net_ipv4_cidr.parse_cidr("192.168.1.10/24")
    expect block.ip to be [192, 168, 1, 10]
    expect block.octets to be [192, 168, 1, 10]
    expect block.address to be "192.168.1.10"
    expect block.prefix to be 24
    expect block.prefix_len to be 24
    expect block.network to be "192.168.1.0"
    expect block.network_addr to be "192.168.1.0"
    expect block.network_octets to be [192, 168, 1, 0]
    expect block.network_u32 to be 3232235776
    expect block.broadcast to be "192.168.1.255"
    expect block.broadcast_addr to be "192.168.1.255"
    expect block.broadcast_octets to be [192, 168, 1, 255]
    expect block.broadcast_u32 to be 3232236031
    expect block.mask to be "255.255.255.0"
    expect block.netmask to be "255.255.255.0"
    expect block.mask_u32 to be 4294967040
    expect block.host_mask to be "0.0.0.255"
    expect block.host_mask_u32 to be 255
    expect block.size to be 256
    expect block.num_addresses to be 256
    expect block.canonical to be no
    expect block.cidr to be "192.168.1.0/24"
end

test "parse_cidr handles zero, slash-31, slash-32, and non-canonical hosts"
    import net_ipv4_cidr
    set all to net_ipv4_cidr.parse_cidr("0.0.0.0/0")
    expect all.network to be "0.0.0.0"
    expect all.broadcast to be "255.255.255.255"
    expect all.mask to be "0.0.0.0"
    expect all.host_mask to be "255.255.255.255"
    expect all.size to be 4294967296
    set pair to net_ipv4_cidr.parse_cidr("203.0.113.6/31")
    expect pair.network to be "203.0.113.6"
    expect pair.broadcast to be "203.0.113.7"
    expect pair.size to be 2
    set single to net_ipv4_cidr.parse_cidr("203.0.113.7/32")
    expect single.network to be "203.0.113.7"
    expect single.broadcast to be "203.0.113.7"
    expect single.size to be 1
    expect single.canonical to be yes
    set quad to net_ipv4_cidr.parse_cidr("192.0.2.5/30")
    expect quad.network to be "192.0.2.4"
    expect quad.broadcast to be "192.0.2.7"
    expect quad.size to be 4
    expect quad.canonical to be no
end

test "parse_cidr accepts bare addresses, optional prefixes, and alternate forms"
    import net_ipv4_cidr
    set bare to net_ipv4_cidr.parse_cidr("198.51.100.9")
    expect bare.prefix to be 32
    expect bare.network to be "198.51.100.9"
    set separate to net_ipv4_cidr.parse_cidr("192.168.1.77", 24)
    expect separate.prefix to be 24
    expect separate.network to be "192.168.1.0"
    set spaced to net_ipv4_cidr.parse_cidr(" 192.168.0.0 / 24 ")
    expect spaced.prefix to be 24
    expect spaced.network to be "192.168.0.0"
    set netmasked to net_ipv4_cidr.parse_cidr("192.168.1.10/255.255.255.0")
    expect netmasked.prefix to be 24
    expect netmasked.network to be "192.168.1.0"
    set hostmasked to net_ipv4_cidr.parse_cidr("192.168.1.10/0.0.0.255")
    expect hostmasked.prefix to be 24
    expect hostmasked.network to be "192.168.1.0"
    set wide_hostmask to net_ipv4_cidr.parse_cidr("192.168.1.10/0.0.1.255")
    expect wide_hostmask.prefix to be 23
    expect wide_hostmask.network to be "192.168.0.0"
    set full_mask to net_ipv4_cidr.parse_cidr("192.168.1.10/255.255.255.255")
    expect full_mask.prefix to be 32
    set zero_mask to net_ipv4_cidr.parse_cidr("192.168.1.10/0.0.0.0")
    expect zero_mask.prefix to be 0
end

test "parse_cidr accepts records, lists, and integers"
    import net_ipv4_cidr
    set original to net_ipv4_cidr.parse_cidr("10.20.30.40/12")
    set rebuilt to net_ipv4_cidr.parse_cidr(original)
    expect rebuilt.network to be "10.16.0.0"
    expect rebuilt.broadcast to be "10.31.255.255"
    set list_form to net_ipv4_cidr.parse_cidr([[10, 0, 0, 0], 8])
    expect list_form.prefix to be 8
    expect list_form.network to be "10.0.0.0"
    set octets_only to net_ipv4_cidr.parse_cidr([192, 0, 2, 1])
    expect octets_only.prefix to be 32
    set integer_form to net_ipv4_cidr.parse_cidr(3232235786)
    expect integer_form.prefix to be 32
    expect integer_form.address to be "192.168.1.10"
    set embedded_cidr to net_ipv4_cidr.parse_cidr({ip: "10.20.30.40/12"})
    expect embedded_cidr.prefix to be 12
    expect embedded_cidr.network to be "10.16.0.0"
    set record_octets to net_ipv4_cidr.parse_cidr({octets: [192, 0, 2, 5]})
    expect record_octets.prefix to be 32
    set explicit_record to net_ipv4_cidr.parse_cidr({ip: "192.168.1.10", prefix: 24})
    expect explicit_record.network to be "192.168.1.0"
end

test "parse_cidr rejects malformed prefixes and addresses"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_cidr("") to be nothing
    expect net_ipv4_cidr.parse_cidr("   ") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/") to be nothing
    expect net_ipv4_cidr.parse_cidr("/24") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/33") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/-1") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/+24") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/024") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/00") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/24/25") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/abc") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/1.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/255.255.255.1") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/255.255.0.255") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.0/0.0.2.255") to be nothing
    expect net_ipv4_cidr.parse_cidr("999.1.1.1/24") to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1/24") to be nothing
    expect net_ipv4_cidr.parse_cidr("::1/128") to be nothing
    expect net_ipv4_cidr.parse_cidr("2001:db8::/32") to be nothing
    expect net_ipv4_cidr.parse_cidr(nothing) to be nothing
    expect net_ipv4_cidr.parse_cidr(1.5) to be nothing
    expect net_ipv4_cidr.parse_cidr(-1) to be nothing
    expect net_ipv4_cidr.parse_cidr(4294967296) to be nothing
    expect net_ipv4_cidr.parse_cidr([1, 2, 3]) to be nothing
    expect net_ipv4_cidr.parse_cidr([1, 2, 3, 4, 5]) to be nothing
    expect net_ipv4_cidr.parse_cidr([1, 2, 3, 256]) to be nothing
    expect net_ipv4_cidr.parse_cidr([[1, 2, 3, 4], 33]) to be nothing
    expect net_ipv4_cidr.parse_cidr([[1, 2, 3, 4], "x"]) to be nothing
    expect net_ipv4_cidr.parse_cidr([[1, 2, 3, 4], 8, 9]) to be nothing
end

test "parse_cidr rejects invalid explicit prefixes"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", 33) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", -1) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", 1.5) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", "024") to be nothing
    expect net_ipv4_cidr.parse_cidr("not-an-address", 24) to be nothing
end

test "network_addr and broadcast_addr compute block boundaries"
    import net_ipv4_cidr
    expect net_ipv4_cidr.network_addr("192.168.1.10/24") to be "192.168.1.0"
    expect net_ipv4_cidr.broadcast_addr("192.168.1.10/24") to be "192.168.1.255"
    expect net_ipv4_cidr.network_addr("10.20.30.40/12") to be "10.16.0.0"
    expect net_ipv4_cidr.broadcast_addr("10.20.30.40/12") to be "10.31.255.255"
    expect net_ipv4_cidr.network_addr("172.16.5.4/12") to be "172.16.0.0"
    expect net_ipv4_cidr.broadcast_addr("172.16.5.4/12") to be "172.31.255.255"
    expect net_ipv4_cidr.network_addr("192.0.2.5/30") to be "192.0.2.4"
    expect net_ipv4_cidr.broadcast_addr("192.0.2.5/30") to be "192.0.2.7"
    expect net_ipv4_cidr.network_addr("198.51.100.9/31") to be "198.51.100.8"
    expect net_ipv4_cidr.broadcast_addr("198.51.100.9/31") to be "198.51.100.9"
    expect net_ipv4_cidr.network_addr("203.0.113.7/32") to be "203.0.113.7"
    expect net_ipv4_cidr.broadcast_addr("203.0.113.7/32") to be "203.0.113.7"
    expect net_ipv4_cidr.network_addr("0.0.0.0/0") to be "0.0.0.0"
    expect net_ipv4_cidr.broadcast_addr("0.0.0.0/0") to be "255.255.255.255"
end

test "network_addr and broadcast_addr accept records and optional prefixes"
    import net_ipv4_cidr
    set block to net_ipv4_cidr.parse_cidr("192.168.1.10/24")
    expect net_ipv4_cidr.network_addr(block) to be "192.168.1.0"
    expect net_ipv4_cidr.broadcast_addr(block) to be "192.168.1.255"
    expect net_ipv4_cidr.network_addr("192.168.1.77", 24) to be "192.168.1.0"
    expect net_ipv4_cidr.broadcast_addr("192.168.1.77", 24) to be "192.168.1.255"
    expect net_ipv4_cidr.network_addr([10, 1, 2, 3], 8) to be "10.0.0.0"
    expect net_ipv4_cidr.broadcast_addr(3232235786, 24) to be "192.168.1.255"
end

test "network_addr and broadcast_addr reject invalid input"
    import net_ipv4_cidr
    expect net_ipv4_cidr.network_addr(nothing) to be nothing
    expect net_ipv4_cidr.broadcast_addr(nothing) to be nothing
    expect net_ipv4_cidr.network_addr("not-an-address") to be nothing
    expect net_ipv4_cidr.broadcast_addr("not-an-address") to be nothing
    expect net_ipv4_cidr.network_addr("1.2.3.4", 33) to be nothing
    expect net_ipv4_cidr.broadcast_addr("1.2.3.4", -1) to be nothing
    expect net_ipv4_cidr.network_addr("1.2.3.4/24/25") to be nothing
    expect net_ipv4_cidr.broadcast_addr("1.2.3.4/255.0.255.0") to be nothing
end

test "integer and octet boundary helpers agree with text helpers"
    import net_ipv4_cidr
    expect net_ipv4_cidr.network_addr_u32("192.168.1.10/24") to be 3232235776
    expect net_ipv4_cidr.broadcast_addr_u32("192.168.1.10/24") to be 3232236031
    expect net_ipv4_cidr.network_addr_octets("192.168.1.10/24") to be [192, 168, 1, 0]
    expect net_ipv4_cidr.broadcast_addr_octets("192.168.1.10/24") to be [192, 168, 1, 255]
    expect net_ipv4_cidr.network_addr_u32("10.20.30.40/12") to be 168820736
    expect net_ipv4_cidr.broadcast_addr_u32("10.20.30.40/12") to be 169869311
    expect net_ipv4_cidr.network_addr_octets("10.20.30.40/12") to be [10, 16, 0, 0]
    expect net_ipv4_cidr.broadcast_addr_octets("10.20.30.40/12") to be [10, 31, 255, 255]
    expect net_ipv4_cidr.network_addr_u32("bad") to be nothing
    expect net_ipv4_cidr.broadcast_addr_octets("bad") to be nothing
end

test "contains recognizes addresses at block boundaries"
    import net_ipv4_cidr
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.0") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.1") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.254") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.255") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.0.255") to be no
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.2.0") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.0.0.0") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.255.255.255") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "11.0.0.0") to be no
    expect net_ipv4_cidr.contains("0.0.0.0/0", "0.0.0.0") to be yes
    expect net_ipv4_cidr.contains("0.0.0.0/0", "255.255.255.255") to be yes
    expect net_ipv4_cidr.contains("203.0.113.7/32", "203.0.113.7") to be yes
    expect net_ipv4_cidr.contains("203.0.113.7/32", "203.0.113.6") to be no
end

test "contains accepts records, octets, integers, and nested blocks"
    import net_ipv4_cidr
    set outer to net_ipv4_cidr.parse_cidr("10.0.0.0/8")
    expect net_ipv4_cidr.contains(outer, "10.1.2.3") to be yes
    expect net_ipv4_cidr.contains(outer, [10, 1, 2, 3]) to be yes
    expect net_ipv4_cidr.contains(outer, 167772161) to be yes
    expect net_ipv4_cidr.contains(outer, 184549376) to be no
    expect net_ipv4_cidr.contains(outer, "10.20.0.0/16") to be yes
    expect net_ipv4_cidr.contains(outer, net_ipv4_cidr.parse_cidr("10.20.0.0/16")) to be yes
    expect net_ipv4_cidr.contains(outer, "11.0.0.0/8") to be no
    expect net_ipv4_cidr.contains(outer, "10.0.0.0/7") to be no
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.1/32") to be yes
    expect net_ipv4_cidr.contains("192.168.1.0/24", "192.168.1.1/33") to be no
    expect net_ipv4_cidr.contains("192.168.1.10", "192.168.1.99", 24) to be yes
    expect net_ipv4_cidr.contains("192.168.1.10", "192.168.1.200", 24) to be yes
    expect net_ipv4_cidr.contains("192.168.1.10", "192.168.2.1", 24) to be no
end

test "contains accepts list-form cidr block queries"
    import net_ipv4_cidr
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 1, 0, 0], 16]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 8]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 0]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[11, 0, 0, 0], 8]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 7]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 33]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 256], 16]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0], 16]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], "x"]) to be no
    expect net_ipv4_cidr.contains([[10, 0, 0, 0], 8], [[10, 1, 0, 0], 16]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 1, 2, 3], 32]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [10, 1, 2, 3]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [11, 1, 2, 3]) to be no
end

test "contains treats malformed input as not contained"
    import net_ipv4_cidr
    expect net_ipv4_cidr.contains("not-a-cidr", "10.0.0.1") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/33", "10.0.0.1") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "not-an-address") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", nothing) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", 1.5) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", -1) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", 4294967296) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.0.0.1/33") to be no
    expect net_ipv4_cidr.contains(nothing, "10.0.0.1") to be no
end

test "format and integer conversion helpers round-trip"
    import net_ipv4_cidr
    expect net_ipv4_cidr.format_ip("192.168.1.10") to be "192.168.1.10"
    expect net_ipv4_cidr.format_ip([192, 168, 1, 10]) to be "192.168.1.10"
    expect net_ipv4_cidr.format_ip(3232235786) to be "192.168.1.10"
    expect net_ipv4_cidr.format_ip(0) to be "0.0.0.0"
    expect net_ipv4_cidr.format_ip(4294967295) to be "255.255.255.255"
    expect net_ipv4_cidr.ip_to_u32("192.168.1.10") to be 3232235786
    expect net_ipv4_cidr.ip_to_u32([10, 0, 0, 1]) to be 167772161
    expect net_ipv4_cidr.ip_to_u32(167772161) to be 167772161
    expect net_ipv4_cidr.u32_to_ip(0) to be "0.0.0.0"
    expect net_ipv4_cidr.u32_to_ip(1) to be "0.0.0.1"
    expect net_ipv4_cidr.u32_to_ip(3232235786) to be "192.168.1.10"
    expect net_ipv4_cidr.u32_to_ip(4294967295) to be "255.255.255.255"
    expect net_ipv4_cidr.format_ip(nothing) to be nothing
    expect net_ipv4_cidr.format_ip("bad") to be nothing
    expect net_ipv4_cidr.ip_to_u32([1, 2, 3]) to be nothing
    expect net_ipv4_cidr.ip_to_u32(4294967296) to be nothing
    expect net_ipv4_cidr.u32_to_ip(-1) to be nothing
    expect net_ipv4_cidr.u32_to_ip(1.5) to be nothing
    expect net_ipv4_cidr.u32_to_ip("10.0.0.1") to be nothing
end

test "prefix and mask helpers cover every prefix length"
    import net_ipv4_cidr
    expect net_ipv4_cidr.prefix_to_mask(0) to be "0.0.0.0"
    expect net_ipv4_cidr.prefix_to_mask(1) to be "128.0.0.0"
    expect net_ipv4_cidr.prefix_to_mask(8) to be "255.0.0.0"
    expect net_ipv4_cidr.prefix_to_mask(12) to be "255.240.0.0"
    expect net_ipv4_cidr.prefix_to_mask(16) to be "255.255.0.0"
    expect net_ipv4_cidr.prefix_to_mask(24) to be "255.255.255.0"
    expect net_ipv4_cidr.prefix_to_mask(30) to be "255.255.255.252"
    expect net_ipv4_cidr.prefix_to_mask(31) to be "255.255.255.254"
    expect net_ipv4_cidr.prefix_to_mask(32) to be "255.255.255.255"
    expect net_ipv4_cidr.mask_to_prefix("0.0.0.0") to be 0
    expect net_ipv4_cidr.mask_to_prefix("255.0.0.0") to be 8
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.0") to be 24
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.252") to be 30
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.254") to be 31
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.255") to be 32
    expect net_ipv4_cidr.mask_to_prefix("0.0.0.255") to be 24
    expect net_ipv4_cidr.mask_to_prefix("0.0.0.3") to be 30
    expect net_ipv4_cidr.prefix_to_mask(33) to be nothing
    expect net_ipv4_cidr.prefix_to_mask(-1) to be nothing
    expect net_ipv4_cidr.prefix_to_mask("024") to be nothing
    expect net_ipv4_cidr.prefix_to_mask(1.5) to be nothing
    expect net_ipv4_cidr.mask_to_prefix("255.0.255.0") to be nothing
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.1") to be nothing
    expect net_ipv4_cidr.mask_to_prefix("bad") to be nothing
    expect net_ipv4_cidr.mask_to_prefix(nothing) to be nothing
end

test "cidr_to_text and is_valid_cidr report canonical blocks"
    import net_ipv4_cidr
    expect net_ipv4_cidr.cidr_to_text("192.168.1.10/24") to be "192.168.1.0/24"
    expect net_ipv4_cidr.cidr_to_text("192.168.1.10", 24) to be "192.168.1.0/24"
    expect net_ipv4_cidr.cidr_to_text("198.51.100.9") to be "198.51.100.9/32"
    expect net_ipv4_cidr.cidr_to_text("0.0.0.0/0") to be "0.0.0.0/0"
    expect net_ipv4_cidr.cidr_to_text("bad") to be nothing
    expect net_ipv4_cidr.is_valid_cidr("192.168.1.0/24") to be yes
    expect net_ipv4_cidr.is_valid_cidr("192.168.1.0/33") to be no
    expect net_ipv4_cidr.is_valid_cidr("bad") to be no
    expect net_ipv4_cidr.is_valid_cidr("192.168.1.10", 24) to be yes
    expect net_ipv4_cidr.is_valid_cidr("192.168.1.10", 33) to be no
end

test "all prefix lengths produce consistent network arithmetic"
    import net_ipv4_cidr
    set prefix to 0
    while prefix <= 32
        set expected_size to 1
        set remaining to 32 - prefix
        while remaining > 0
            set expected_size to expected_size * 2
            set remaining to remaining - 1
        end
        set text to "10.20.30.40/" + to_text(prefix)
        set block to net_ipv4_cidr.parse_cidr(text)
        expect block.size to be expected_size
        expect block.prefix to be prefix
        expect net_ipv4_cidr.mask_to_prefix(block.mask) to be prefix
        expect net_ipv4_cidr.network_addr_u32(block) to be block.network_u32
        expect block.network_u32 <= block.broadcast_u32 to be yes
        expect block.broadcast_u32 - block.network_u32 + 1 to be expected_size
        expect net_ipv4_cidr.contains(block, block.network) to be yes
        expect net_ipv4_cidr.contains(block, block.broadcast) to be yes
        if block.network_u32 > 0 then
            expect net_ipv4_cidr.contains(block, block.network_u32 - 1) to be no
        end
        if block.broadcast_u32 < 4294967295 then
            expect net_ipv4_cidr.contains(block, block.broadcast_u32 + 1) to be no
        end
        set prefix to prefix + 1
    end
end

test "deterministic stress round-trips addresses and blocks"
    import net_ipv4_cidr
    set index to 0
    set state to 123456789
    while index < 400
        set state to (state * 48271) % 2147483647
        set value to (state * 2) % 4294967296
        set text to net_ipv4_cidr.u32_to_ip(value)
        expect net_ipv4_cidr.ip_to_u32(text) to be value
        expect net_ipv4_cidr.ip_to_u32(net_ipv4_cidr.parse_ip(text)) to be value
        set prefix to value % 33
        set block to net_ipv4_cidr.parse_cidr(text + "/" + to_text(prefix))
        expect block.prefix to be prefix
        expect net_ipv4_cidr.contains(block, value) to be yes
        expect block.network_u32 <= value to be yes
        expect value <= block.broadcast_u32 to be yes
        expect net_ipv4_cidr.network_addr(text + "/" + to_text(prefix)) to be block.network
        expect net_ipv4_cidr.broadcast_addr(text + "/" + to_text(prefix)) to be block.broadcast
        set index to index + 1
    end
end

test "stress membership across many generated ranges"
    import net_ipv4_cidr
    set ranges to ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16", "0.0.0.0/0", "203.0.113.0/24", "198.51.100.0/24"]
    for each range in ranges
        set block to net_ipv4_cidr.parse_cidr(range)
        expect net_ipv4_cidr.contains(block, block.network) to be yes
        expect net_ipv4_cidr.contains(block, block.broadcast) to be yes
        set step to 1
        while step <= 64
            set probe to block.network_u32 + step
            if probe <= block.broadcast_u32 then
                expect net_ipv4_cidr.contains(block, probe) to be yes
            end
            set step to step + 1
        end
        set outside_low to block.network_u32 - 1
        if outside_low >= 0 then
            expect net_ipv4_cidr.contains(block, outside_low) to be no
        end
        set outside_high to block.broadcast_u32 + 1
        if outside_high <= 4294967295 then
            expect net_ipv4_cidr.contains(block, outside_high) to be no
        end
    end
end

test "hardening: only ASCII surrounding whitespace is trimmed"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip(" \t\r\n1.2.3.4 \t\r\n") to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_cidr(" \t1.2.3.4 / 24 \r\n").cidr to be "1.2.3.0/24"
    expect net_ipv4_cidr.parse_cidr("1.2.3.4", "\t24\r\n").prefix to be 24
    expect net_ipv4_cidr.parse_ip("\u00a01.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4\u00a0") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4\u2028") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4\u3000") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/\u00a024") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4", "\u00a024") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4", "\u00a024") to be nothing
    expect net_ipv4_cidr.network_addr("\u00a01.2.3.4/24") to be nothing
    expect net_ipv4_cidr.is_valid_cidr("\u00a01.2.3.4/24") to be no
end

test "hardening: explicit prefix must agree with an embedded CIDR prefix"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip("192.168.1.10/24", 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10/255.255.255.0", 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10/0.0.0.255", 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10/24", "24") to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip("192.168.1.10/24", 25) to be nothing
    expect net_ipv4_cidr.parse_ip("192.168.1.10/24", 0) to be nothing
    expect net_ipv4_cidr.parse_ip("192.168.1.10/24", "255.255.255.0") to be [192, 168, 1, 10]
    set agreed to net_ipv4_cidr.parse_cidr("192.168.1.10/24", 24)
    expect agreed.prefix to be 24
    expect agreed.network to be "192.168.1.0"
    set masked to net_ipv4_cidr.parse_cidr("192.168.1.10/255.255.255.0", 24)
    expect masked.prefix to be 24
    expect masked.broadcast to be "192.168.1.255"
    expect net_ipv4_cidr.parse_cidr("192.168.1.10/24", 16) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10/24", -1) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10/24", 33) to be nothing
    expect net_ipv4_cidr.parse_cidr("192.168.1.10", 24).prefix to be 24
    expect net_ipv4_cidr.parse_cidr("192.168.1.10/24").prefix to be 24
    expect net_ipv4_cidr.cidr_to_text("192.168.1.10/24", 24) to be "192.168.1.0/24"
    expect net_ipv4_cidr.cidr_to_text("192.168.1.10/24", 8) to be nothing
end

test "hardening: record inputs honor explicit prefix agreement"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip({ip: "192.168.1.10/24"}, 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip({ip: "192.168.1.10/24"}, 16) to be nothing
    expect net_ipv4_cidr.parse_ip({address: "192.168.1.10/255.255.255.0"}, 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip({address: "192.168.1.10/255.255.255.0"}, 23) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: "192.168.1.10"}, 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip({ip: "192.168.1.10"}, 33) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: {ip: "192.168.1.10/24"}}, 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip({ip: {ip: "192.168.1.10/24"}}, 8) to be nothing
    expect net_ipv4_cidr.parse_ip({octets: [192, 168, 1, 10]}, 24) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip({ip: "192.168.1.10/24"}) to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_ip({}) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: "bad/24"}, 24) to be nothing
end

test "hardening: oversized text is rejected before scanning"
    import net_ipv4_cidr
    to ncid_test_repeat(unit, count)
        set ncid_tr_text to unit
        while length(ncid_tr_text) < count
            set ncid_tr_text to ncid_tr_text + ncid_tr_text
        end
        give back text.slice(ncid_tr_text, 0, count)
    end
    set long_digits to ncid_test_repeat("9", 300)
    set long_spaces to ncid_test_repeat(" ", 300)
    set padded to ncid_test_repeat(" ", 40) + "1.2.3.4/24"
    expect net_ipv4_cidr.parse_ip(long_digits) to be nothing
    expect net_ipv4_cidr.parse_cidr(long_digits + "/24") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4", long_digits) to be nothing
    expect net_ipv4_cidr.parse_cidr(long_spaces + "1.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip(long_spaces + "1.2.3.4") to be nothing
    expect net_ipv4_cidr.network_addr(long_digits + "/8") to be nothing
    expect net_ipv4_cidr.contains(long_digits + "/8", "1.2.3.4") to be no
    expect net_ipv4_cidr.parse_cidr(padded).cidr to be "1.2.3.0/24"
    expect net_ipv4_cidr.parse_cidr("255.255.255.255/255.255.255.255").prefix to be 32
end

test "hardening: malformed dotted-quad and prefix forms are rejected"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip("1.2.3.4.") to be nothing
    expect net_ipv4_cidr.parse_ip(".1.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4..") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3..4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4.5.6") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3. 4") to be nothing
    expect net_ipv4_cidr.parse_ip("1 .2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2 .3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("+1.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.+2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.+4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4e0") to be nothing
    expect net_ipv4_cidr.parse_ip("0x1.2.3.4") to be nothing
    expect net_ipv4_cidr.parse_ip("1,2,3,4") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4;") to be nothing
    expect net_ipv4_cidr.parse_ip("1.2.3.4/24 ") to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip("1.2.3.4 /24") to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/  ") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/2 4") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/+32") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/-0") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/032") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/32.0") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/255.255.255.256") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/255.255.255.00") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/0.0.0.0/24") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/24/") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/24\n").prefix to be 24
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/\t24").prefix to be 24
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/0.0.1.255").prefix to be 23
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/255.255.254.0").prefix to be 23
    expect net_ipv4_cidr.mask_to_prefix("0.0.1.255") to be 23
    expect net_ipv4_cidr.mask_to_prefix("255.255.254.0") to be 23
    expect net_ipv4_cidr.mask_to_prefix("0.255.255.255") to be 8
    expect net_ipv4_cidr.mask_to_prefix("255.255.0.255") to be nothing
    expect net_ipv4_cidr.mask_to_prefix("0.0.2.255") to be nothing
end

test "hardening: record and container inputs validate every field"
    import net_ipv4_cidr
    set text_prefix to net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", prefix: "24"})
    expect text_prefix.prefix to be 24
    expect text_prefix.network to be "1.2.3.0"
    set octet_record to net_ipv4_cidr.parse_cidr({ip: [1, 2, 3, 4], prefix: 24})
    expect octet_record.broadcast to be "1.2.3.255"
    set integer_record to net_ipv4_cidr.parse_cidr({ip: 16909060, prefix: 24})
    expect integer_record.address to be "1.2.3.4"
    set zero_record to net_ipv4_cidr.parse_cidr({octets: [1, 2, 3, 4], prefix: 0})
    expect zero_record.network to be "0.0.0.0"
    expect zero_record.broadcast to be "255.255.255.255"
    set embedded_record to net_ipv4_cidr.parse_cidr({address: "1.2.3.4/24", prefix: 24})
    expect embedded_record.prefix to be 24
    expect embedded_record.cidr to be "1.2.3.0/24"
    expect net_ipv4_cidr.parse_cidr({address: "1.2.3.4/24", prefix: 16}) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", prefix: nothing}).prefix to be 32
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", prefix: 33}) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", prefix: "x"}) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", prefix: 24, cidr: "garbage"}) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "bad", prefix: 24}) to be nothing
    expect net_ipv4_cidr.parse_cidr({prefix: 24}) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: [1, 2, 3, 4], prefix: [24]}) to be nothing
    expect net_ipv4_cidr.parse_cidr([192, 0, 2, 1]).prefix to be 32
    expect net_ipv4_cidr.parse_cidr([192, 0, 2]) to be nothing
    expect net_ipv4_cidr.parse_cidr([]) to be nothing
    expect net_ipv4_cidr.parse_cidr([1, 2, 3, 4, 5]) to be nothing
    expect net_ipv4_cidr.parse_cidr([[1, 2, 3, 4], 8, 9]) to be nothing
    expect net_ipv4_cidr.parse_cidr(0).network to be "0.0.0.0"
    expect net_ipv4_cidr.parse_cidr(4294967295).broadcast to be "255.255.255.255"
    expect net_ipv4_cidr.parse_cidr(4294967295).prefix to be 32
    expect net_ipv4_cidr.parse_ip({ip: {ip: "1.2.3.4"}}) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_cidr({ip: {ip: "1.2.3.4"}, prefix: 24}).network to be "1.2.3.0"
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", prefix: " 24 "}).prefix to be 24
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", prefix: "\u00a024"}) to be nothing
end

test "hardening: extreme addresses at every prefix stay consistent"
    import net_ipv4_cidr
    set prefix to 0
    while prefix <= 32
        set hosts to 1
        set remaining to 32 - prefix
        while remaining > 0
            set hosts to hosts * 2
            set remaining to remaining - 1
        end
        set low to net_ipv4_cidr.parse_cidr("0.0.0.0/" + to_text(prefix))
        expect low.network_u32 to be 0
        expect low.broadcast_u32 to be hosts - 1
        expect low.size to be hosts
        expect low.canonical to be yes
        expect net_ipv4_cidr.mask_to_prefix(low.mask) to be prefix
        expect net_ipv4_cidr.prefix_to_mask(prefix) to be low.mask
        set high to net_ipv4_cidr.parse_cidr("255.255.255.255/" + to_text(prefix))
        expect high.network_u32 to be 4294967296 - hosts
        expect high.broadcast_u32 to be 4294967295
        expect high.size to be hosts
        expect high.network_u32 + high.size - 1 to be high.broadcast_u32
        expect high.host_mask_u32 to be 4294967295 - high.mask_u32
        expect net_ipv4_cidr.mask_to_prefix(high.mask) to be prefix
        expect net_ipv4_cidr.prefix_to_mask(prefix) to be high.mask
        expect net_ipv4_cidr.contains(high, high.network) to be yes
        expect net_ipv4_cidr.contains(high, high.broadcast) to be yes
        if high.network_u32 > 0 then
            expect net_ipv4_cidr.contains(high, high.network_u32 - 1) to be no
        end
        if high.broadcast_u32 < 4294967295 then
            expect net_ipv4_cidr.contains(high, high.broadcast_u32 + 1) to be no
        end
        if prefix > 0 and prefix < 32 then
            expect net_ipv4_cidr.mask_to_prefix(high.host_mask) to be prefix
        end
        set prefix to prefix + 1
    end
    set high_half to net_ipv4_cidr.parse_cidr("128.0.0.0/1")
    expect high_half.network to be "128.0.0.0"
    expect high_half.broadcast to be "255.255.255.255"
    set low_half to net_ipv4_cidr.parse_cidr("127.255.255.255/1")
    expect low_half.network to be "0.0.0.0"
    expect low_half.broadcast to be "127.255.255.255"
    set loopback to net_ipv4_cidr.parse_cidr("127.255.255.255/8")
    expect loopback.network to be "127.0.0.0"
    expect loopback.broadcast to be "127.255.255.255"
    set link_local to net_ipv4_cidr.parse_cidr("169.254.255.255/16")
    expect link_local.network to be "169.254.0.0"
    expect link_local.broadcast to be "169.254.255.255"
    expect net_ipv4_cidr.mask_to_prefix(net_ipv4_cidr.parse_cidr("0.0.0.0/0").host_mask) to be 32
    expect net_ipv4_cidr.mask_to_prefix(net_ipv4_cidr.parse_cidr("0.0.0.0/32").host_mask) to be 0
end

test "hardening: every public helper rejects malformed values"
    import net_ipv4_cidr
    set bad_values to [nothing, "", "   ", "bad", "1.2.3", "1.2.3.256", "1.2.3.4/33", "::1", -1, 4294967296, 1.5, [1, 2, 3], [1, 2, 3, 256], {dir: "x"}]
    for each bad in bad_values
        expect net_ipv4_cidr.parse_ip(bad) to be nothing
        expect net_ipv4_cidr.parse_cidr(bad) to be nothing
        expect net_ipv4_cidr.network_addr(bad) to be nothing
        expect net_ipv4_cidr.broadcast_addr(bad) to be nothing
        expect net_ipv4_cidr.network_addr_u32(bad) to be nothing
        expect net_ipv4_cidr.broadcast_addr_u32(bad) to be nothing
        expect net_ipv4_cidr.network_addr_octets(bad) to be nothing
        expect net_ipv4_cidr.broadcast_addr_octets(bad) to be nothing
        expect net_ipv4_cidr.cidr_to_text(bad) to be nothing
        expect net_ipv4_cidr.format_ip(bad) to be nothing
        expect net_ipv4_cidr.ip_to_u32(bad) to be nothing
        expect net_ipv4_cidr.u32_to_ip(bad) to be nothing
        expect net_ipv4_cidr.prefix_to_mask(bad) to be nothing
        expect net_ipv4_cidr.mask_to_prefix(bad) to be nothing
        expect net_ipv4_cidr.is_valid_cidr(bad) to be no
        expect net_ipv4_cidr.contains(bad, "1.2.3.4") to be no
        expect net_ipv4_cidr.contains("10.0.0.0/8", bad) to be no
    end
end

test "hardening: containment handles universal, nested, and boundary blocks"
    import net_ipv4_cidr
    expect net_ipv4_cidr.contains("0.0.0.0/0", "0.0.0.0") to be yes
    expect net_ipv4_cidr.contains("0.0.0.0/0", "255.255.255.255") to be yes
    expect net_ipv4_cidr.contains("0.0.0.0/0", "0.0.0.0/0") to be yes
    expect net_ipv4_cidr.contains("0.0.0.0/0", "128.0.0.0/1") to be yes
    expect net_ipv4_cidr.contains("0.0.0.0/0", "10.0.0.0/8") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.0.0.0/8") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.0.0.0/9") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.128.0.0/9") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.0.0.0/7") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "9.255.255.255/32") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "11.0.0.0/32") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.255.255.255/32") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.255.255.255/31") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.1.0.0/16", 8) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.1.0.0/16", 16) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.1.0.0/16", 9) to be no
    expect net_ipv4_cidr.contains("10.0.0.0", "10.1.2.3", 8) to be yes
    expect net_ipv4_cidr.contains("10.1.2.3", "10.1.2.3", 32) to be yes
    expect net_ipv4_cidr.contains("10.1.2.3", "10.1.2.4", 32) to be no
    expect net_ipv4_cidr.contains([10, 0, 0, 0], [10, 0, 0, 0]) to be yes
    expect net_ipv4_cidr.contains([10, 0, 0, 0], [10, 0, 0, 1]) to be no
    expect net_ipv4_cidr.contains([10, 0, 0, 0], [10, 0, 0]) to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 8]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 9]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", [[10, 0, 0, 0], 32]) to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/32", [[10, 0, 0, 0], 31]) to be no
end

test "hardening stress: deterministic generated blocks keep every invariant"
    import net_ipv4_cidr
    set index to 0
    set state to 987654321
    while index < 800
        set state to (state * 48271) % 2147483647
        set value to (state * 4093 + index * 65537) % 4294967296
        set text to net_ipv4_cidr.u32_to_ip(value)
        expect net_ipv4_cidr.ip_to_u32(text) to be value
        expect net_ipv4_cidr.ip_to_u32(net_ipv4_cidr.parse_ip(text)) to be value
        expect net_ipv4_cidr.format_ip(value) to be text
        set prefix to value % 33
        set cidr_text to text + "/" + to_text(prefix)
        set block to net_ipv4_cidr.parse_cidr(cidr_text)
        expect block.prefix to be prefix
        expect block.cidr to be net_ipv4_cidr.cidr_to_text(cidr_text)
        expect net_ipv4_cidr.network_addr(cidr_text) to be block.network
        expect net_ipv4_cidr.broadcast_addr(cidr_text) to be block.broadcast
        expect net_ipv4_cidr.network_addr_u32(cidr_text) to be block.network_u32
        expect net_ipv4_cidr.broadcast_addr_octets(cidr_text) to be block.broadcast_octets
        expect net_ipv4_cidr.mask_to_prefix(block.mask) to be prefix
        expect net_ipv4_cidr.prefix_to_mask(prefix) to be block.mask
        expect block.host_mask_u32 + block.mask_u32 to be 4294967295
        expect block.network_u32 + block.size - 1 to be block.broadcast_u32
        expect net_ipv4_cidr.contains(block, value) to be yes
        expect net_ipv4_cidr.contains(block, text) to be yes
        expect block.network_u32 <= value to be yes
        expect value <= block.broadcast_u32 to be yes
        if block.network_u32 > 0 then
            expect net_ipv4_cidr.contains(block, block.network_u32 - 1) to be no
        end
        if block.broadcast_u32 < 4294967295 then
            expect net_ipv4_cidr.contains(block, block.broadcast_u32 + 1) to be no
        end
        set index to index + 1
    end
end

test "hardening stress: adversarial text never crashes public helpers"
    import net_ipv4_cidr
    set alphabet to "0123456789./+- abcXYZ:"
    set index to 0
    set state to 246813579
    while index < 400
        set state to (state * 48271) % 2147483647
        set target_length to state % 25
        set text to ""
        set position to 0
        while position < target_length
            set state to (state * 48271) % 2147483647
            set pick to state % length(alphabet)
            set text to text + text.slice(alphabet, pick, 1)
            set position to position + 1
        end
        set parsed_cidr to net_ipv4_cidr.parse_cidr(text)
        if not (parsed_cidr is nothing) then
            expect is_record(parsed_cidr) to be yes
            expect parsed_cidr.prefix >= 0 to be yes
            expect parsed_cidr.prefix <= 32 to be yes
        end
        set parsed_ip to net_ipv4_cidr.parse_ip(text)
        if not (parsed_ip is nothing) then
            expect is_list(parsed_ip) to be yes
            expect length(parsed_ip) to be 4
        end
        set formatted to net_ipv4_cidr.format_ip(text)
        if not (formatted is nothing) then
            expect is_text(formatted) to be yes
        end
        set as_integer to net_ipv4_cidr.ip_to_u32(text)
        if not (as_integer is nothing) then
            expect as_integer >= 0 to be yes
            expect as_integer <= 4294967295 to be yes
        end
        set coordinate to net_ipv4_cidr.network_addr(text)
        if not (coordinate is nothing) then
            expect is_text(coordinate) to be yes
        end
        set broadcast_address to net_ipv4_cidr.broadcast_addr(text)
        if not (broadcast_address is nothing) then
            expect is_text(broadcast_address) to be yes
        end
        set canonical_text to net_ipv4_cidr.cidr_to_text(text)
        if not (canonical_text is nothing) then
            expect is_text(canonical_text) to be yes
        end
        if not (as_integer is nothing) then
            expect net_ipv4_cidr.u32_to_ip(as_integer) to be net_ipv4_cidr.format_ip(text)
        end
        set mask_text to net_ipv4_cidr.prefix_to_mask(text)
        if not (mask_text is nothing) then
            expect is_text(mask_text) to be yes
        end
        set prefix_number to net_ipv4_cidr.mask_to_prefix(text)
        if not (prefix_number is nothing) then
            expect prefix_number >= 0 to be yes
            expect prefix_number <= 32 to be yes
        end
        set contained to net_ipv4_cidr.contains("10.0.0.0/8", text)
        expect contained is yes or contained is no to be yes
        set valid_cidr to net_ipv4_cidr.is_valid_cidr(text)
        expect valid_cidr is yes or valid_cidr is no to be yes
        set index to index + 1
    end
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.1.2.3") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "10.255.255.255") to be yes
    expect net_ipv4_cidr.contains("10.0.0.0/8", "11.0.0.1") to be no
    expect net_ipv4_cidr.contains("10.0.0.0/8", "garbage") to be no
    expect net_ipv4_cidr.is_valid_cidr("10.1.2.3/8") to be yes
    expect net_ipv4_cidr.is_valid_cidr("10.0.0.0/0") to be yes
    expect net_ipv4_cidr.is_valid_cidr("10.0.0.0/33") to be no
    expect net_ipv4_cidr.is_valid_cidr("garbage") to be no
end

test "hardening: parse_cidr record inputs honor explicit prefix agreement"
    import net_ipv4_cidr
    set text_record to net_ipv4_cidr.parse_cidr({ip: "192.168.1.10/24"}, 24)
    expect text_record.prefix to be 24
    expect text_record.network to be "192.168.1.0"
    expect text_record.broadcast to be "192.168.1.255"
    expect text_record.ip to be [192, 168, 1, 10]
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10/24"}, 16) to be nothing
    set masked to net_ipv4_cidr.parse_cidr({ip: "192.168.1.10/255.255.255.0"}, 24)
    expect masked.cidr to be "192.168.1.0/24"
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10/255.255.255.0"}, 23) to be nothing
    set hostmasked to net_ipv4_cidr.parse_cidr({address: "192.168.1.10/0.0.0.255"}, 24)
    expect hostmasked.network to be "192.168.1.0"
    expect hostmasked.broadcast to be "192.168.1.255"
    expect net_ipv4_cidr.parse_cidr({address: "192.168.1.10/0.0.0.255"}, 16) to be nothing
    set nested to net_ipv4_cidr.parse_cidr({ip: {ip: "10.20.30.40/12"}}, 12)
    expect nested.network to be "10.16.0.0"
    expect nested.broadcast to be "10.31.255.255"
    expect net_ipv4_cidr.parse_cidr({ip: {ip: "10.20.30.40/12"}}, 8) to be nothing
    set plain to net_ipv4_cidr.parse_cidr({ip: "192.168.1.10"}, 24)
    expect plain.network to be "192.168.1.0"
    set octets to net_ipv4_cidr.parse_cidr({octets: [192, 0, 2, 5]}, 30)
    expect octets.network to be "192.0.2.4"
    expect octets.broadcast to be "192.0.2.7"
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10/24"}, 33) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10/24"}, -1) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10/24"}, "x") to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10/33"}, 33) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "bad/24"}, 24) to be nothing
    expect net_ipv4_cidr.parse_cidr({dir: "x"}, 24) to be nothing
    expect net_ipv4_cidr.cidr_to_text({ip: "192.168.1.10/24"}, 24) to be "192.168.1.0/24"
    expect net_ipv4_cidr.cidr_to_text({ip: "192.168.1.10/24"}, 8) to be nothing
    expect net_ipv4_cidr.network_addr({ip: "10.20.30.40/12"}, 12) to be "10.16.0.0"
    expect net_ipv4_cidr.broadcast_addr({ip: "10.20.30.40/12"}, 12) to be "10.31.255.255"
    expect net_ipv4_cidr.network_addr({ip: "10.20.30.40/12"}, 16) to be nothing
    expect net_ipv4_cidr.is_valid_cidr({ip: "10.20.30.40/12"}, 12) to be yes
    expect net_ipv4_cidr.is_valid_cidr({ip: "10.20.30.40/12"}, 16) to be no
    expect net_ipv4_cidr.contains({ip: "10.0.0.0/8"}, "10.1.2.3", 8) to be yes
    expect net_ipv4_cidr.contains({ip: "10.0.0.0/8"}, "10.1.2.3", 16) to be no
end

test "hardening: record and list prefixes must agree with an explicit prefix"
    import net_ipv4_cidr
    set record_prefix to net_ipv4_cidr.parse_cidr({ip: "192.168.1.10", prefix: 24}, 24)
    expect record_prefix.prefix to be 24
    expect record_prefix.network to be "192.168.1.0"
    expect record_prefix.broadcast to be "192.168.1.255"
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10", prefix: 24}, 16) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10", prefix: "x"}, 24) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "192.168.1.10", prefix: 24}, 33) to be nothing
    set alias_record to net_ipv4_cidr.parse_cidr({ip: "10.20.30.40", prefix_len: 12}, "12")
    expect alias_record.network to be "10.16.0.0"
    expect net_ipv4_cidr.parse_cidr({ip: "10.20.30.40", prefix_len: 12}, 8) to be nothing
    set bits_record to net_ipv4_cidr.parse_cidr({address: "172.16.5.4", bits: 12}, 12)
    expect bits_record.broadcast to be "172.31.255.255"
    expect net_ipv4_cidr.parse_cidr({address: "172.16.5.4", bits: 12}, 16) to be nothing
    set nested to net_ipv4_cidr.parse_cidr({ip: {ip: "1.2.3.4", prefix: 24}}, 24)
    expect nested.network to be "1.2.3.0"
    expect net_ipv4_cidr.parse_cidr({ip: {ip: "1.2.3.4", prefix: 24}}, 16) to be nothing
    set list_block to net_ipv4_cidr.parse_cidr([[10, 0, 0, 0], 8], 8)
    expect list_block.network to be "10.0.0.0"
    expect list_block.broadcast to be "10.255.255.255"
    expect net_ipv4_cidr.parse_cidr([[10, 0, 0, 0], 8], 16) to be nothing
    expect net_ipv4_cidr.parse_cidr([[10, 0, 0, 0], 33], 8) to be nothing
    expect net_ipv4_cidr.parse_cidr([[10, 0, 0, 0], 8], 33) to be nothing
    set list_nested to net_ipv4_cidr.parse_cidr([[10, 20, 30, 40], 12], 12)
    expect list_nested.network to be "10.16.0.0"
    expect list_nested.broadcast to be "10.31.255.255"
    expect net_ipv4_cidr.parse_cidr([[10, 20, 30, 40], 12], 8) to be nothing
    set cidr_only to net_ipv4_cidr.parse_cidr({cidr: "192.0.2.5/30"})
    expect cidr_only.prefix to be 30
    expect cidr_only.network to be "192.0.2.4"
    expect net_ipv4_cidr.parse_cidr({cidr: "192.0.2.5/30"}, 30).broadcast to be "192.0.2.7"
    expect net_ipv4_cidr.parse_cidr({cidr: "192.0.2.5/30"}, 24) to be nothing
    expect net_ipv4_cidr.parse_ip({cidr: "192.0.2.5/30"}) to be [192, 0, 2, 5]
    expect net_ipv4_cidr.parse_ip({ip: "1.2.3.4", prefix: 24}, 24) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip({ip: "1.2.3.4", prefix: 24}, 16) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: {ip: "1.2.3.4", prefix: 24}}, 16) to be nothing
    expect net_ipv4_cidr.parse_ip({ip: "1.2.3.4", prefix: 24}) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip({ip: "1.2.3.4", prefix: "x"}, 24) to be nothing
    expect net_ipv4_cidr.network_addr({ip: "192.168.1.10", prefix: 24}, 24) to be "192.168.1.0"
    expect net_ipv4_cidr.network_addr({ip: "192.168.1.10", prefix: 24}, 16) to be nothing
    expect net_ipv4_cidr.cidr_to_text({cidr: "10.20.30.40/12"}, 12) to be "10.16.0.0/12"
    expect net_ipv4_cidr.cidr_to_text({cidr: "10.20.30.40/12"}, 8) to be nothing
    expect net_ipv4_cidr.contains({ip: "10.0.0.0", prefix: 8}, "10.1.2.3", 8) to be yes
    expect net_ipv4_cidr.contains({ip: "10.0.0.0", prefix: 8}, "10.1.2.3", 16) to be no
end

test "hardening: list block forms honor explicit and embedded prefixes"
    import net_ipv4_cidr
    set plain_list to net_ipv4_cidr.parse_cidr([10, 0, 0, 0])
    expect plain_list.prefix to be 32
    expect plain_list.cidr to be "10.0.0.0/32"
    set list_prefix to net_ipv4_cidr.parse_cidr([10, 20, 30, 40], 12)
    expect list_prefix.network to be "10.16.0.0"
    expect list_prefix.broadcast to be "10.31.255.255"
    set text_list to net_ipv4_cidr.parse_cidr(["1.2.3.4/24", 24])
    expect text_list.prefix to be 24
    expect text_list.network to be "1.2.3.0"
    expect net_ipv4_cidr.parse_cidr(["1.2.3.4/24", 16]) to be nothing
    set mask_list to net_ipv4_cidr.parse_cidr(["1.2.3.4/255.255.255.0", 24])
    expect mask_list.prefix to be 24
    expect mask_list.broadcast to be "1.2.3.255"
    set hostmask_list to net_ipv4_cidr.parse_cidr(["1.2.3.4/0.0.0.255", 24])
    expect hostmask_list.network to be "1.2.3.0"
    set plain_text_list to net_ipv4_cidr.parse_cidr(["1.2.3.4", 24])
    expect plain_text_list.network to be "1.2.3.0"
    set record_list to net_ipv4_cidr.parse_cidr([{ip: "1.2.3.4", prefix: 24}, 24])
    expect record_list.prefix to be 24
    expect record_list.broadcast to be "1.2.3.255"
    expect net_ipv4_cidr.parse_cidr([{ip: "1.2.3.4", prefix: 24}, 16]) to be nothing
    expect net_ipv4_cidr.parse_cidr(["bad", 24]) to be nothing
    expect net_ipv4_cidr.parse_cidr(["1.2.3.4/24", 24, 9]) to be nothing
    expect net_ipv4_cidr.parse_cidr(["1.2.3.4/33", 24]) to be nothing
end

test "hardening: records carrying both ip and cidr text agree"
    import net_ipv4_cidr
    set record to net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", cidr: "1.2.3.0/24"})
    expect record.prefix to be 24
    expect record.network to be "1.2.3.0"
    expect record.broadcast to be "1.2.3.255"
    set agreed to net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", cidr: "1.2.3.0/24"}, 24)
    expect agreed.cidr to be "1.2.3.0/24"
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", cidr: "1.2.3.0/24"}, 16) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", cidr: "1.2.3.0/24"}, 33) to be nothing
    set prefix_text_record to net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", cidr: "24"})
    expect prefix_text_record.prefix to be 24
    set prefix_number_record to net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", cidr: 30})
    expect prefix_number_record.broadcast to be "1.2.3.7"
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", cidr: "garbage"}) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4", cidr: "garbage"}, 24) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4/16", cidr: "1.2.3.0/24"}) to be nothing
    expect net_ipv4_cidr.parse_cidr({ip: "1.2.3.4/24", cidr: "1.2.3.0/24"}).cidr to be "1.2.3.0/24"
    expect net_ipv4_cidr.parse_ip({ip: "1.2.3.4", cidr: "1.2.3.0/24"}) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.network_addr({ip: "1.2.3.4", cidr: "1.2.3.0/24"}) to be "1.2.3.0"
    expect net_ipv4_cidr.cidr_to_text({ip: "1.2.3.4", cidr: "1.2.3.0/24"}) to be "1.2.3.0/24"
end

test "hardening: parse_ip accepts list-form blocks with prefix agreement"
    import net_ipv4_cidr
    expect net_ipv4_cidr.parse_ip([[1, 2, 3, 4], 24]) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip([[1, 2, 3, 4], 24], 24) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip([[1, 2, 3, 4], 8], 8) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip(["1.2.3.4/24", 24]) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip(["1.2.3.4", 24]) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip(["1.2.3.4/255.255.255.0", 24]) to be [1, 2, 3, 4]
    expect net_ipv4_cidr.parse_ip([[1, 2, 3, 4], 24], 16) to be nothing
    expect net_ipv4_cidr.parse_ip(["1.2.3.4/24", 24], 16) to be nothing
    expect net_ipv4_cidr.parse_ip([[1, 2, 3], 24]) to be nothing
    expect net_ipv4_cidr.parse_ip([[1, 2, 3, 256], 24]) to be nothing
    expect net_ipv4_cidr.parse_ip([[1, 2, 3, 4], 33]) to be nothing
    expect net_ipv4_cidr.parse_ip([[1, 2, 3, 4], "x"]) to be nothing
    expect net_ipv4_cidr.parse_ip([[], 24]) to be nothing
end

test "hardening: prefix spellings and boundary text are strict"
    import net_ipv4_cidr
    expect net_ipv4_cidr.prefix_to_mask("0") to be "0.0.0.0"
    expect net_ipv4_cidr.prefix_to_mask(" 0 ") to be "0.0.0.0"
    expect net_ipv4_cidr.prefix_to_mask("\t32\r\n") to be "255.255.255.255"
    expect net_ipv4_cidr.prefix_to_mask("") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("   ") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("00") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("01") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("033") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("+24") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("-0") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("24.0") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("2 4") to be nothing
    expect net_ipv4_cidr.prefix_to_mask("\u00a024") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/\t0\r\n").prefix to be 0
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/ 24 ").prefix to be 24
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/  ") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/00") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/01") to be nothing
    expect net_ipv4_cidr.parse_cidr("1.2.3.4/\u00a024") to be nothing
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.252") to be 30
    expect net_ipv4_cidr.mask_to_prefix("0.0.0.3") to be 30
    expect net_ipv4_cidr.mask_to_prefix("255.255.255.253") to be nothing
    expect net_ipv4_cidr.mask_to_prefix("0.0.0.254") to be nothing
end

test "hardening stress: generated list and record forms stay consistent"
    import net_ipv4_cidr
    set index to 0
    set state to 135791357
    while index < 200
        set state to (state * 48271) % 2147483647
        set value to (state * 104729 + index * 8191) % 4294967296
        set text to net_ipv4_cidr.u32_to_ip(value)
        set prefix to value % 33
        set block to net_ipv4_cidr.parse_cidr(text + "/" + to_text(prefix))
        set list_block to net_ipv4_cidr.parse_cidr([block.ip, prefix])
        expect list_block.cidr to be block.cidr
        expect list_block.network_u32 to be block.network_u32
        expect list_block.broadcast_u32 to be block.broadcast_u32
        set network_list to net_ipv4_cidr.parse_cidr([block.network_octets, prefix])
        expect network_list.cidr to be block.cidr
        expect net_ipv4_cidr.parse_ip([block.ip, prefix]) to be block.ip
        expect net_ipv4_cidr.parse_ip([block.ip, prefix], prefix) to be block.ip
        if prefix is not 0 then
            set wrong_prefix to prefix - 1
            expect net_ipv4_cidr.parse_ip([block.ip, prefix], wrong_prefix) to be nothing
        end
        set record_block to net_ipv4_cidr.parse_cidr({ip: text, cidr: block.cidr})
        expect record_block.cidr to be block.cidr
        expect record_block.network_u32 to be block.network_u32
        expect net_ipv4_cidr.parse_cidr({ip: text, cidr: block.cidr}, prefix).cidr to be block.cidr
        expect net_ipv4_cidr.contains(list_block, text) to be yes
        set index to index + 1
    end
end

