test "parses ordinary dotted-decimal addresses"
    import net_ipv4_addr
    expect net_ipv4_addr.parse_ipv4("192.168.1.10") to be [192, 168, 1, 10]
    expect net_ipv4_addr.parse_ipv4("0.0.0.0") to be [0, 0, 0, 0]
    expect net_ipv4_addr.parse_ipv4("255.255.255.255") to be [255, 255, 255, 255]
    expect net_ipv4_addr.parse_ipv4("8.8.4.4") to be [8, 8, 4, 4]
end

test "parse accepts only ASCII-space padding and boundary octets"
    import net_ipv4_addr
    expect net_ipv4_addr.parse_ipv4(" 127.0.0.1 ") to be [127, 0, 0, 1]
    expect net_ipv4_addr.parse_ipv4("  1.2.3.4  ") to be [1, 2, 3, 4]
    expect net_ipv4_addr.parse_ipv4("1.22.100.255") to be [1, 22, 100, 255]
end

test "parse rejects non-ASCII-space surrounding whitespace"
    import net_ipv4_addr
    expect net_ipv4_addr.parse_ipv4("\t1.2.3.4") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4\t") to be nothing
    expect net_ipv4_addr.parse_ipv4("\n1.2.3.4") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4\r") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4\r\n") to be nothing
    expect net_ipv4_addr.parse_ipv4("\r\n1.2.3.4\r\n") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4") to be nothing
    expect net_ipv4_addr.parse_ipv4(" 1.2.3.4 ") to be nothing
    expect net_ipv4_addr.parse_ipv4("﻿1.2.3.4﻿") to be nothing
    expect net_ipv4_addr.parse_ipv4("　1.2.3.4　") to be nothing
    expect net_ipv4_addr.parse_ipv4(" 1.2.3.4\t") to be nothing
    expect net_ipv4_addr.parse_ipv4("\n 1.2.3.4 ") to be nothing
end

test "parse rejects oversized and dot-heavy inputs before allocation"
    import net_ipv4_addr
    set dots to ""
    set spaces to ""
    set index to 0
    while index < 200
        set dots to dots + "."
        set spaces to spaces + " "
        set index to index + 1
    end
    expect net_ipv4_addr.parse_ipv4(dots) to be nothing
    expect net_ipv4_addr.parse_ipv4(spaces) to be nothing
    expect net_ipv4_addr.parse_ipv4(" " + spaces + "1.2.3.4" + spaces + " ") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4" + spaces) to be nothing
    expect net_ipv4_addr.ipv4_to_u32(dots) to be nothing
    expect net_ipv4_addr.ipv4_to_u32(spaces) to be nothing
    expect net_ipv4_addr.is_private_ipv4(dots) to be nothing
    expect net_ipv4_addr.is_private_ipv4(spaces) to be nothing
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
    expect net_ipv4_addr.parse_ipv4(".") to be nothing
    expect net_ipv4_addr.parse_ipv4("...") to be nothing
    expect net_ipv4_addr.parse_ipv4("....") to be nothing
    expect net_ipv4_addr.parse_ipv4("1..2.3") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2..3") to be nothing
    expect net_ipv4_addr.parse_ipv4(".1.2.3.") to be nothing
    expect net_ipv4_addr.parse_ipv4("..1.2.3") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3..") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3..4") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.4.") to be nothing
    expect net_ipv4_addr.parse_ipv4(" .1.2.3") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3. ") to be nothing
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
    expect net_ipv4_addr.is_private_ipv4("1.0.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("172.15.255.255") to be no
    expect net_ipv4_addr.is_private_ipv4("172.32.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("192.167.255.255") to be no
    expect net_ipv4_addr.is_private_ipv4("192.169.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("169.253.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("100.63.255.255") to be no
    expect net_ipv4_addr.is_private_ipv4("100.128.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("223.255.255.255") to be no
    expect net_ipv4_addr.is_private_ipv4("not-an-address") to be nothing
    expect net_ipv4_addr.is_private_ipv4(nothing) to be nothing
end

test "recognizes non-global special-use ranges"
    import net_ipv4_addr
    expect net_ipv4_addr.is_private_ipv4("0.0.0.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("0.255.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("100.64.0.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("100.100.100.200") to be yes
    expect net_ipv4_addr.is_private_ipv4("100.127.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("224.0.0.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("239.255.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("240.0.0.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("255.255.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4(0) to be yes
    expect net_ipv4_addr.is_private_ipv4(4294967295) to be yes
    expect net_ipv4_addr.is_private_ipv4("192.0.0.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("192.0.0.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("192.0.2.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("192.0.2.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("192.88.99.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("192.88.99.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("198.18.0.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("198.18.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("198.19.0.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("198.19.255.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("198.51.100.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("198.51.100.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("203.0.113.0") to be yes
    expect net_ipv4_addr.is_private_ipv4("203.0.113.255") to be yes
    expect net_ipv4_addr.is_private_ipv4("192.0.1.0") to be no
    expect net_ipv4_addr.is_private_ipv4("192.0.3.0") to be no
    expect net_ipv4_addr.is_private_ipv4("192.88.98.255") to be no
    expect net_ipv4_addr.is_private_ipv4("192.88.100.0") to be no
    expect net_ipv4_addr.is_private_ipv4("198.17.255.255") to be no
    expect net_ipv4_addr.is_private_ipv4("198.20.0.0") to be no
    expect net_ipv4_addr.is_private_ipv4("198.51.99.255") to be no
    expect net_ipv4_addr.is_private_ipv4("198.51.101.0") to be no
    expect net_ipv4_addr.is_private_ipv4("203.0.112.255") to be no
    expect net_ipv4_addr.is_private_ipv4("203.0.114.0") to be no
end

test "private check accepts lists and unsigned integers"
    import net_ipv4_addr
    expect net_ipv4_addr.is_private_ipv4([10, 1, 2, 3]) to be yes
    expect net_ipv4_addr.is_private_ipv4([8, 8, 8, 8]) to be no
    expect net_ipv4_addr.is_private_ipv4(3232235786) to be yes
    expect net_ipv4_addr.is_private_ipv4(134744072) to be no
end

test "private check returns nothing for malformed input"
    import net_ipv4_addr
    expect net_ipv4_addr.is_private_ipv4("") to be nothing
    expect net_ipv4_addr.is_private_ipv4("   ") to be nothing
    expect net_ipv4_addr.is_private_ipv4("not-an-address") to be nothing
    expect net_ipv4_addr.is_private_ipv4("1.2.3") to be nothing
    expect net_ipv4_addr.is_private_ipv4("1.2.3.256") to be nothing
    expect net_ipv4_addr.is_private_ipv4("01.2.3.4") to be nothing
    expect net_ipv4_addr.is_private_ipv4(nothing) to be nothing
    expect net_ipv4_addr.is_private_ipv4(yes) to be nothing
    expect net_ipv4_addr.is_private_ipv4(no) to be nothing
    expect net_ipv4_addr.is_private_ipv4(-1) to be nothing
    expect net_ipv4_addr.is_private_ipv4(4294967296) to be nothing
    expect net_ipv4_addr.is_private_ipv4([10, 1, 2]) to be nothing
    expect net_ipv4_addr.is_private_ipv4([10, 1, 2, 3, 4]) to be nothing
    expect net_ipv4_addr.is_private_ipv4([10, 1, 2, "3"]) to be nothing
    expect net_ipv4_addr.is_private_ipv4({a: 1}) to be nothing
end

test "parse enforces exact maximum length and rejects unicode octets"
    import net_ipv4_addr
    set max_padded to "        255.255.255.255        "
    expect length(max_padded) to be 31
    expect net_ipv4_addr.parse_ipv4(max_padded) to be [255, 255, 255, 255]
    expect net_ipv4_addr.is_private_ipv4(max_padded) to be yes
    expect net_ipv4_addr.parse_ipv4(" " + max_padded) to be nothing
    expect net_ipv4_addr.is_private_ipv4("1.２.3.4") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.２.3.4") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.３.4") to be nothing
    expect net_ipv4_addr.parse_ipv4("1.2.3.４") to be nothing
end

test "rejects maps and preserves list aliases"
    import net_ipv4_addr
    set record to {a: 1}
    expect net_ipv4_addr.parse_ipv4(record) to be nothing
    expect net_ipv4_addr.ipv4_to_u32(record) to be nothing
    expect net_ipv4_addr.is_private_ipv4(record) to be nothing
    set alias_octets to [10, 0, 0, 1]
    set second_alias to alias_octets
    expect net_ipv4_addr.ipv4_to_u32(alias_octets) to be 167772161
    expect net_ipv4_addr.is_private_ipv4(second_alias) to be yes
    expect alias_octets to be [10, 0, 0, 1]
    expect second_alias to be [10, 0, 0, 1]
end
