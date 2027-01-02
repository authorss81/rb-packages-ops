test "parses full and compressed IPv6 addresses"
    import net_ipv6_addr
    expect net_ipv6_addr.parse_ipv6("2001:0db8:85a3:0000:0000:8a2e:0370:7334") to be [8193, 3512, 34211, 0, 0, 35374, 880, 29492]
    expect net_ipv6_addr.parse_ipv6("2001:db8::1") to be [8193, 3512, 0, 0, 0, 0, 0, 1]
    expect net_ipv6_addr.parse_ipv6("::1") to be [0, 0, 0, 0, 0, 0, 0, 1]
    expect net_ipv6_addr.parse_ipv6("::") to be [0, 0, 0, 0, 0, 0, 0, 0]
    expect net_ipv6_addr.parse_ipv6("1:2:3:4:5:6:7::") to be [1, 2, 3, 4, 5, 6, 7, 0]
    expect net_ipv6_addr.parse_ipv6("::2:3:4:5:6:7:8") to be [0, 2, 3, 4, 5, 6, 7, 8]
end

test "parses uppercase, whitespace, and embedded IPv4 forms"
    import net_ipv6_addr
    expect net_ipv6_addr.parse_ipv6(" 2001:DB8::A ") to be [8193, 3512, 0, 0, 0, 0, 0, 10]
    expect net_ipv6_addr.parse_ipv6("::ffff:192.168.1.10") to be [0, 0, 0, 0, 0, 65535, 49320, 266]
    expect net_ipv6_addr.parse_ipv6("2001:db8::192.0.2.1") to be [8193, 3512, 0, 0, 0, 0, 49152, 513]
    expect net_ipv6_addr.parse_ipv6("1:2:3:4:5:6:192.0.2.1") to be [1, 2, 3, 4, 5, 6, 49152, 513]
end

test "parse rejects malformed and unsupported text"
    import net_ipv6_addr
    expect net_ipv6_addr.parse_ipv6("") to be nothing
    expect net_ipv6_addr.parse_ipv6("   ") to be nothing
    expect net_ipv6_addr.parse_ipv6(":") to be nothing
    expect net_ipv6_addr.parse_ipv6(":::") to be nothing
    expect net_ipv6_addr.parse_ipv6("1:::2") to be nothing
    expect net_ipv6_addr.parse_ipv6("1:2:3:4:5:6:7") to be nothing
    expect net_ipv6_addr.parse_ipv6("1:2:3:4:5:6:7:8:9") to be nothing
    expect net_ipv6_addr.parse_ipv6("1:2:3:4:5:6:7:8::") to be nothing
    expect net_ipv6_addr.parse_ipv6("::1::") to be nothing
    expect net_ipv6_addr.parse_ipv6("12345::") to be nothing
    expect net_ipv6_addr.parse_ipv6("gggg::") to be nothing
    expect net_ipv6_addr.parse_ipv6("1:2:3:4:5:6:7:g") to be nothing
    expect net_ipv6_addr.parse_ipv6("2001:db8::1/64") to be nothing
    expect net_ipv6_addr.parse_ipv6("fe80::1%eth0") to be nothing
    expect net_ipv6_addr.parse_ipv6("192.168.0.1") to be nothing
    expect net_ipv6_addr.parse_ipv6("::ffff:192.168.1.256") to be nothing
    expect net_ipv6_addr.parse_ipv6("::ffff:192.168.1") to be nothing
    expect net_ipv6_addr.parse_ipv6("::ffff:192.168.1.1.1") to be nothing
    expect net_ipv6_addr.parse_ipv6("::ffff:01.2.3.4") to be nothing
    expect net_ipv6_addr.parse_ipv6(42) to be nothing
    expect net_ipv6_addr.parse_ipv6(nothing) to be nothing
end

test "formats parsed groups as eight zero-padded hextets"
    import net_ipv6_addr
    expect net_ipv6_addr.format_ipv6("2001:db8::1") to be "2001:0db8:0000:0000:0000:0000:0000:0001"
    expect net_ipv6_addr.format_ipv6("::") to be "0000:0000:0000:0000:0000:0000:0000:0000"
    expect net_ipv6_addr.format_ipv6("::1") to be "0000:0000:0000:0000:0000:0000:0000:0001"
    expect net_ipv6_addr.format_ipv6([65152, 0, 0, 0, 0, 0, 0, 1]) to be "fe80:0000:0000:0000:0000:0000:0000:0001"
    expect net_ipv6_addr.format_ipv6(net_ipv6_addr.parse_ipv6("fe80::1")) to be "fe80:0000:0000:0000:0000:0000:0000:0001"
end

test "format rejects invalid lists and text"
    import net_ipv6_addr
    expect net_ipv6_addr.format_ipv6("not-an-address") to be nothing
    expect net_ipv6_addr.format_ipv6([0, 0, 0, 0, 0, 0, 0]) to be nothing
    expect net_ipv6_addr.format_ipv6([0, 0, 0, 0, 0, 0, 0, 65536]) to be nothing
    expect net_ipv6_addr.format_ipv6([0, 0, 0, 0, 0, 0, 0, 1.5]) to be nothing
    expect net_ipv6_addr.format_ipv6([0, 0, 0, 0, 0, 0, 0, "1"]) to be nothing
    expect net_ipv6_addr.format_ipv6(nothing) to be nothing
end

test "compresses the longest zero run with RFC 5952 rules"
    import net_ipv6_addr
    expect net_ipv6_addr.compress_ipv6("2001:0db8:0000:0000:0000:0000:0000:0001") to be "2001:db8::1"
    expect net_ipv6_addr.compress_ipv6("0000:0000:0000:0000:0000:0000:0000:0001") to be "::1"
    expect net_ipv6_addr.compress_ipv6("0000:0000:0000:0000:0000:0000:0000:0000") to be "::"
    expect net_ipv6_addr.compress_ipv6("2001:0:0:1:0:0:0:1") to be "2001:0:0:1::1"
    expect net_ipv6_addr.compress_ipv6("1:0:0:2:0:0:3:4") to be "1::2:0:0:3:4"
    expect net_ipv6_addr.compress_ipv6("1:2:3:4:5:6:0:8") to be "1:2:3:4:5:6:0:8"
    expect net_ipv6_addr.compress_ipv6("0000:0000:0000:0000:0000:ffff:c000:0280") to be "::ffff:c000:280"
    expect net_ipv6_addr.compress_ipv6([8193, 3512, 0, 0, 0, 0, 0, 1]) to be "2001:db8::1"
end

test "compression accepts canonical text and rejects invalid values"
    import net_ipv6_addr
    expect net_ipv6_addr.compress_ipv6("2001:db8:0:0:0:0:0:1") to be "2001:db8::1"
    expect net_ipv6_addr.compress_ipv6("1::") to be "1::"
    expect net_ipv6_addr.compress_ipv6("fe80::") to be "fe80::"
    expect net_ipv6_addr.compress_ipv6("bad::address::") to be nothing
    expect net_ipv6_addr.compress_ipv6([8193, 3512, 0, 0, 0, 0, 0]) to be nothing
    expect net_ipv6_addr.compress_ipv6(42) to be nothing
    expect net_ipv6_addr.compress_ipv6(nothing) to be nothing
end

test "round-trips addresses through parse and compression"
    import net_ipv6_addr
    set addresses to ["::", "::1", "2001:db8::1", "fe80::1", "ff02::1", "2001:db8:85a3::8a2e:370:7334", "::ffff:192.168.1.10"]
    for each address in addresses
        expect net_ipv6_addr.compress_ipv6(net_ipv6_addr.parse_ipv6(address)) to be net_ipv6_addr.compress_ipv6(address)
    end
end

test "recognizes the IPv6 loopback address"
    import net_ipv6_addr
    expect net_ipv6_addr.is_loopback("::1") to be yes
    expect net_ipv6_addr.is_loopback("0:0:0:0:0:0:0:1") to be yes
    expect net_ipv6_addr.is_loopback([0, 0, 0, 0, 0, 0, 0, 1]) to be yes
    expect net_ipv6_addr.is_loopback(net_ipv6_addr.parse_ipv6("::1")) to be yes
end

test "rejects non-loopback and invalid loopback inputs"
    import net_ipv6_addr
    expect net_ipv6_addr.is_loopback("::") to be no
    expect net_ipv6_addr.is_loopback("::2") to be no
    expect net_ipv6_addr.is_loopback("2001:db8::1") to be no
    expect net_ipv6_addr.is_loopback("not-an-address") to be no
    expect net_ipv6_addr.is_loopback(42) to be no
    expect net_ipv6_addr.is_loopback(nothing) to be no
end

test "recognizes fe80::/10 link-local addresses"
    import net_ipv6_addr
    expect net_ipv6_addr.is_link_local("fe80::1") to be yes
    expect net_ipv6_addr.is_link_local("fe80::") to be yes
    expect net_ipv6_addr.is_link_local("febf:ffff:ffff:ffff:ffff:ffff:ffff:ffff") to be yes
    expect net_ipv6_addr.is_link_local([65152, 0, 0, 0, 0, 0, 0, 1]) to be yes
    expect net_ipv6_addr.is_link_local(net_ipv6_addr.parse_ipv6("fe80::1")) to be yes
end

test "rejects non-link-local and invalid link-local inputs"
    import net_ipv6_addr
    expect net_ipv6_addr.is_link_local("fe7f::1") to be no
    expect net_ipv6_addr.is_link_local("fec0::1") to be no
    expect net_ipv6_addr.is_link_local("ff02::1") to be no
    expect net_ipv6_addr.is_link_local("2001:db8::1") to be no
    expect net_ipv6_addr.is_link_local("not-an-address") to be no
    expect net_ipv6_addr.is_link_local(42) to be no
    expect net_ipv6_addr.is_link_local(nothing) to be no
end
