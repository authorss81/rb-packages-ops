test "parses ordinary dotted-decimal addresses"
    import net_ipv4_addr
    expect net_ipv4_addr.parse_ipv4("192.168.1.10") to be [192, 168, 1, 10]
    expect net_ipv4_addr.parse_ipv4("0.0.0.0") to be [0, 0, 0, 0]
    expect net_ipv4_addr.parse_ipv4("255.255.255.255") to be [255, 255, 255, 255]
    expect net_ipv4_addr.parse_ipv4("8.8.4.4") to be [8, 8, 4, 4]
end

test "parse accepts surrounding whitespace and boundary octets"
    import net_ipv4_addr
    expect net_ipv4_addr.parse_ipv4(" 127.0.0.1 ") to be [127, 0, 0, 1]
    expect net_ipv4_addr.parse_ipv4("1.22.100.255") to be [1, 22, 100, 255]
end

test "parse rejects malformed addresses"
    import net_ipv4_addr
    expect net_ipv4_addr.parse_ipv4("") to be nothing
    expect net_ipv4_addr.parse_ipv4("   ") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4.5") to be nothing
    expect net_ipv4_addr.parse_ipv4("1..2.3") to be nothing
    expect net_ipv4_addr.parse_ipv4(".1.2.3") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.") to be nothing
    expect net_ipv4_addr.parse_ipv4("256.1.1.1") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.256") to be nothing
    expect net_ipv4_addr.parse_ipv4("-1.2.3.4") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.a") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4/24") to be nothing
    expect net_ipv4_addr.parse_ipv4("01.2.3.4") to be nothing
    expect net_ipv4_addr.parse_ipv4(16909060) to be nothing
    expect net_ipv4_addr.parse_ipv4(nothing) to be nothing
end

test "converts addresses to unsigned 32-bit values"
    import net_ipv4_addr
    expect net_ipv4_addr.ipv4_to_u32("0.0.0.0") to be 0
    expect net_ipv4_addr.ipv4_to_u32("0.0.0.1") to be 1
    expect net_ipv4_addr.ipv4_to_u32("192.168.1.10") to be 3232235786
    expect net_ipv4_addr.ipv4_to_u32("255.255.255.255") to be 4294967295
    expect net_ipv4_addr.ipv4_to_u32([10, 0, 0, 1]) to be 167772161
    expect net_ipv4_addr.ipv4_to_u32(net_ipv4_addr.parse_ipv4("172.16.5.4")) to be 2886731012
end

test "conversion is idempotent for unsigned 32-bit values"
    import net_ipv4_addr
    expect net_ipv4_addr.ipv4_to_u32(0) to be 0
    expect net_ipv4_addr.ipv4_to_u32(4294967295) to be 4294967295
    expect net_ipv4_addr.ipv4_to_u32(3232235786) to be 3232235786
end

test "to-u32 rejects malformed addresses and lists"
    import net_ipv4_addr
    expect net_ipv4_addr.ipv4_to_u32("1.2.3") to be nothing
    expect net_ipv4_addr.ipv4_to_u32("300.1.1.1") to be nothing
    expect net_ipv4_addr.ipv4_to_u32([1, 2, 3]) to be nothing
    expect net_ipv4_addr.ipv4_to_u32([1, 2, 3, 4, 5]) to be nothing
    expect net_ipv4_addr.ipv4_to_u32([1, 2, 3, 256]) to be nothing
    expect net_ipv4_addr.ipv4_to_u32([1, 2, 3, "4"]) to be nothing
    expect net_ipv4_addr.ipv4_to_u32([1.5, 2, 3, 4]) to be nothing
    expect net_ipv4_addr.ipv4_to_u32(-1) to be nothing
    expect net_ipv4_addr.ipv4_to_u32(4294967296) to be nothing
    expect net_ipv4_addr.ipv4_to_u32(1.5) to be nothing
    expect net_ipv4_addr.ipv4_to_u32(nothing) to be nothing
end

test "formats unsigned 32-bit values as dotted-decimal addresses"
    import net_ipv4_addr
    expect net_ipv4_addr.u32_to_ipv4(0) to be "0.0.0.0"
    expect net_ipv4_addr.u32_to_ipv4(1) to be "0.0.0.1"
    expect net_ipv4_addr.u32_to_ipv4(167772161) to be "10.0.0.1"
    expect net_ipv4_addr.u32_to_ipv4(3232235786) to be "192.168.1.10"
    expect net_ipv4_addr.u32_to_ipv4(4294967295) to be "255.255.255.255"
end

test "u32-to-ipv4 rejects invalid values"
    import net_ipv4_addr
    expect net_ipv4_addr.u32_to_ipv4(-1) to be nothing
    expect net_ipv4_addr.u32_to_ipv4(4294967296) to be nothing
    expect net_ipv4_addr.u32_to_ipv4(1.5) to be nothing
    expect net_ipv4_addr.u32_to_ipv4("10.0.0.1") to be nothing
    expect net_ipv4_addr.u32_to_ipv4(nothing) to be nothing
end

test "round-trips addresses through unsigned 32-bit values"
    import net_ipv4_addr
    set addresses to ["0.0.0.0", "10.0.0.1", "127.0.0.1", "172.16.5.4", "192.168.1.10", "255.255.255.255"]
    for each address in addresses
        expect net_ipv4_addr.u32_to_ipv4(net_ipv4_addr.ipv4_to_u32(address)) to be address
    end
end

test "recognizes RFC 1918 private ranges"
    import net_ipv4_addr
    expect net_ipv4_addr.is_private_ipv4("10.0.0.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("10.255.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("172.16.0.1") to be yes
    expect net_ipv4_addr.is_private_ipv4("172.31.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("192.168.0.1") to be yes
    expect net_ipv4_addr.is_private_ipv4("192.168.255.255") to be yes
end

test "recognizes loopback and link-local ranges"
    import net_ipv4_addr
    expect net_ipv4_addr.is_private_ipv4("127.0.0.1") to be yes
    expect net_ipv4_addr.is_private_ipv4("127.255.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("169.254.1.1") to be yes
end

test "rejects public and out-of-range addresses"
    import net_ipv4_addr
    expect net_ipv4_addr.is_private_ipv4("8.8.8.8") to be no
    expect net_ipv4_addr.is_private_ipv4("1.1.1.1") to be no
    expect net_ipv4_addr.is_private_ipv4("172.15.255.255") to be no
    expect net_ipv4_addr.is_private_ipv4("172.32.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("192.167.255.255") to be no
    expect net_ipv4_addr.is_private_ipv4("192.169.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("169.253.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("not-an-address") to be no
    expect net_ipv4_addr.is_private_ipv4(nothing) to be no
end

test "private check accepts lists and unsigned integers"
    import net_ipv4_addr
    expect net_ipv4_addr.is_private_ipv4([10, 1, 2, 3]) to be yes
    expect net_ipv4_addr.is_private_ipv4([8, 8, 8, 8]) to be no
    expect net_ipv4_addr.is_private_ipv4(3232235786) to be yes
    expect net_ipv4_addr.is_private_ipv4(134744072) to be no
end
