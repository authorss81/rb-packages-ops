test "parse_ipv6 expands full, compressed, and case-insensitive addresses"
    import net_ipv6_cidr to N
    expect N.parse_ipv6("2001:0db8:85a3:0000:0000:8a2e:0370:7334") to be [8193, 3512, 34211, 0, 0, 35374, 880, 29492]
    expect N.parse_ipv6("2001:db8::1") to be [8193, 3512, 0, 0, 0, 0, 0, 1]
    expect N.parse_ipv6("2001:DB8::A") to be [8193, 3512, 0, 0, 0, 0, 0, 10]
    expect N.parse_ipv6("::") to be [0, 0, 0, 0, 0, 0, 0, 0]
    expect N.parse_ipv6("::1") to be [0, 0, 0, 0, 0, 0, 0, 1]
    expect N.parse_ipv6("1:2:3:4:5:6:7::") to be [1, 2, 3, 4, 5, 6, 7, 0]
    expect N.parse_ipv6("::2:3:4:5:6:7:8") to be [0, 2, 3, 4, 5, 6, 7, 8]
    expect N.parse_ipv6(" 2001:db8::1 ") to be [8193, 3512, 0, 0, 0, 0, 0, 1]
end
test "parse_ipv6 handles IPv4-mapped and embedded IPv4 forms"
    import net_ipv6_cidr to N
    expect N.parse_ipv6("::ffff:192.168.1.10") to be [0, 0, 0, 0, 0, 65535, 49320, 266]
    expect N.parse_ipv6("::ffff:c0a8:10a") to be [0, 0, 0, 0, 0, 65535, 49320, 266]
    expect N.parse_ipv6("::ffff:0.0.0.0") to be [0, 0, 0, 0, 0, 65535, 0, 0]
    expect N.parse_ipv6("2001:db8::192.0.2.1") to be [8193, 3512, 0, 0, 0, 0, 49152, 513]
    expect N.parse_ipv6("1:2:3:4:5:6:192.0.2.1") to be [1, 2, 3, 4, 5, 6, 49152, 513]
end
test "parse_ipv6 rejects malformed groups with typed errors"
    import net_ipv6_cidr to N
    set bad_addresses to ["1::2::3", "1:::2", ":::", "::1::", "1::2:3:4:5:6:7:8", "1:2:3:4:5:6:7:8::", "1:2:3:4:5:6:7", "1:2:3:4:5:6:7:8:9", "1:2:3:4:5:6:7:", ":1:2:3:4:5:6:7", "12345::", "gggg::", "1:2:3:4:5:6:7:g"]
    for each bad_address in bad_addresses
        set rejected to no
        try
            N.parse_ipv6(bad_address)
        catch error of Runtime failure
            set rejected to yes
        end
        expect rejected to be yes
    end
    set message to ""
    try
        N.parse_ipv6("1::2::3")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "net_ipv6_cidr: multiple_compression:") to be yes
    set message to ""
    try
        N.parse_ipv6("1:2:3:4:5:6:7:")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "net_ipv6_cidr: empty_group:") to be yes
    set message to ""
    try
        N.parse_ipv6("1:2:3:4:5:6:7")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "net_ipv6_cidr: group_count:") to be yes
end
test "parse_ipv6 rejects zone IDs, CIDR text, and invalid IPv4 tails"
    import net_ipv6_cidr to N
    set bad_addresses to ["", "   ", "fe80::1%eth0", "2001:db8::1%25eth0", "2001:db8::/64", "2001:db8::/129", "2001:db8::/abc", "2001:db8::/64/96", "192.168.0.1", "::ffff:192.168.1.256", "::ffff:192.168.1", "::ffff:192.168.1.1.1", "::ffff:01.2.3.4", "1.2.3.4::", "2001:db8::1\t2", "2001:db8 ::1"]
    for each bad_address in bad_addresses
        set rejected to no
        try
            N.parse_ipv6(bad_address)
        catch error of Runtime failure
            set rejected to yes
        end
        expect rejected to be yes
    end
    set message to ""
    try
        N.parse_ipv6("fe80::1%eth0")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "net_ipv6_cidr: zone_id:") to be yes
    set message to ""
    try
        N.parse_ipv6("2001:db8::/129")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "net_ipv6_cidr: invalid_prefix:") to be yes
    set message to ""
    try
        N.parse_ipv6("::ffff:192.168.1.256")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "net_ipv6_cidr: invalid_ipv4:") to be yes
end
test "parse_ipv6 rejects non-text values and exposes typed result helpers"
    import net_ipv6_cidr to N
    set rejected to no
    try
        N.parse_ipv6(nothing)
    catch error of Runtime failure
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        N.parse_ipv6(42)
    catch error of Runtime failure
        set rejected to yes
    end
    expect rejected to be yes
    expect N.try_parse_ipv6("bad") to be nothing
    expect N.try_parse_ipv6("::1") to be [0, 0, 0, 0, 0, 0, 0, 1]
    set good_result to N.parse_ipv6_result("::1")
    expect good_result.ok to be yes
    expect good_result.groups to be [0, 0, 0, 0, 0, 0, 0, 1]
    set bad_result to N.parse_ipv6_result("1::2::3")
    expect bad_result.ok to be no
    expect bad_result.kind to be "multiple_compression"
end
test "format_ipv6 emits lowercase compressed RFC 5952 text"
    import net_ipv6_cidr to N
    expect N.format_ipv6("2001:0db8:0000:0000:0000:0000:0000:0001") to be "2001:db8::1"
    expect N.format_ipv6("2001:DB8::A") to be "2001:db8::a"
    expect N.format_ipv6("::") to be "::"
    expect N.format_ipv6("0:0:0:0:0:0:0:0") to be "::"
    expect N.format_ipv6("::1") to be "::1"
    expect N.format_ipv6("1::") to be "1::"
    expect N.format_ipv6("2001:0:0:1:0:0:0:1") to be "2001:0:0:1::1"
    expect N.format_ipv6("1:0:0:2:0:0:3:4") to be "1::2:0:0:3:4"
    expect N.format_ipv6("1:2:3:4:5:6:0:8") to be "1:2:3:4:5:6:0:8"
    expect N.format_ipv6([8193, 3512, 0, 0, 0, 0, 0, 1]) to be "2001:db8::1"
    expect N.format_ipv6([65535, 65535, 65535, 65535, 65535, 65535, 65535, 65535]) to be "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"
end
test "format_ipv6 renders IPv4-mapped addresses with dotted quad"
    import net_ipv6_cidr to N
    expect N.format_ipv6("::ffff:192.168.1.10") to be "::ffff:192.168.1.10"
    expect N.format_ipv6("::FFFF:C0A8:010A") to be "::ffff:192.168.1.10"
    expect N.format_ipv6("::ffff:0:0") to be "::ffff:0.0.0.0"
    expect N.format_ipv6("::ffff:ffff:ffff") to be "::ffff:255.255.255.255"
    expect N.format_ipv6("2001:db8::192.0.2.1") to be "2001:db8::c000:201"
    expect N.format_ipv6_expanded("2001:db8::1") to be "2001:0db8:0000:0000:0000:0000:0000:0001"
    expect N.format_ipv6_expanded("::ffff:192.168.1.10") to be "0000:0000:0000:0000:0000:ffff:c0a8:010a"
end
test "format_ipv6 round-trips every supported text vector"
    import net_ipv6_cidr to N
    set vectors to ["::", "::1", "2001:db8::1", "fe80::1", "ff02::1", "2001:db8:85a3::8a2e:370:7334", "::ffff:192.168.1.10", "::ffff:0:0", "2001:db8::192.0.2.1", "1:2:3:4:5:6:7::", "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"]
    for each vector in vectors
        set parsed to N.parse_ipv6(vector)
        expect N.parse_ipv6(N.format_ipv6(parsed)) to be parsed
        expect N.format_ipv6(N.format_ipv6(parsed)) to be N.format_ipv6(parsed)
    end
end
test "format_ipv6 rejects invalid text and invalid group lists"
    import net_ipv6_cidr to N
    set bad_values to ["not-an-address", "1::2::3", "fe80::1%eth0", [0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 65536], [0, 0, 0, 0, 0, 0, 0, 1.5], [0, 0, 0, 0, 0, 0, 0, "1"], nothing]
    for each bad_value in bad_values
        set rejected to no
        try
            N.format_ipv6(bad_value)
        catch error of Runtime failure
            set rejected to yes
        end
        expect rejected to be yes
    end
end
test "normalize returns canonical addresses and canonical CIDR blocks"
    import net_ipv6_cidr to N
    expect N.normalize("2001:0DB8:0:0:0:0:0:1") to be "2001:db8::1"
    expect N.normalize("::ffff:c0a8:10a") to be "::ffff:192.168.1.10"
    expect N.normalize([8193, 3512, 0, 0, 0, 0, 0, 1]) to be "2001:db8::1"
    expect N.normalize("2001:db8::1/64") to be "2001:db8::/64"
    expect N.normalize(" 2001:DB8:0:0:0:0:0:1 / 64 ") to be "2001:db8::/64"
    expect N.normalize([[8193, 3512, 0, 0, 0, 0, 0, 1], 64]) to be "2001:db8::/64"
    set block to N.parse_cidr6("2001:db8::1/64")
    expect N.normalize(block) to be "2001:db8::/64"
    expect N.normalize("2001:db8::1") to be "2001:db8::1"
end
test "parse_cidr6 builds canonical records for zero, host, and mid-size prefixes"
    import net_ipv6_cidr to N
    set all to N.parse_cidr6("::/0")
    expect all.prefix to be 0
    expect all.address to be "::"
    expect all.network to be "::"
    expect all.last to be "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"
    expect all.mask to be "::"
    expect all.host_mask to be "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"
    expect all.canonical to be yes
    expect all.cidr to be "::/0"
    expect all.size to be "340282366920938463463374607431768211456"
    set single to N.parse_cidr6("::1/128")
    expect single.prefix to be 128
    expect single.network to be "::1"
    expect single.last to be "::1"
    expect single.mask to be "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"
    expect single.host_mask to be "::"
    expect single.canonical to be yes
    expect single.size to be "1"
    expect N.parse_cidr6("::/127").size to be "2"
    expect N.parse_cidr6("::/126").size to be "4"
    expect N.parse_cidr6("::/64").size to be "18446744073709551616"
    set host to N.parse_cidr6("2001:db8::1/64")
    expect host.prefix to be 64
    expect host.address to be "2001:db8::1"
    expect host.network to be "2001:db8::"
    expect host.last to be "2001:db8::ffff:ffff:ffff:ffff"
    expect host.mask to be "ffff:ffff:ffff:ffff::"
    expect host.host_mask to be "::ffff:ffff:ffff:ffff"
    expect host.canonical to be no
    expect host.cidr to be "2001:db8::/64"
    set doc to N.parse_cidr6("2001:db8:85a3::8a2e:370:7334/48")
    expect doc.network to be "2001:db8:85a3::"
    expect doc.last to be "2001:db8:85a3:ffff:ffff:ffff:ffff:ffff"
end
test "parse_cidr6 accepts bare addresses, explicit prefixes, records, and lists"
    import net_ipv6_cidr to N
    set bare to N.parse_cidr6("2001:db8::7")
    expect bare.prefix to be 128
    expect bare.network to be "2001:db8::7"
    set explicit to N.parse_cidr6("2001:db8::1", 64)
    expect explicit.prefix to be 64
    expect explicit.network to be "2001:db8::"
    set textual to N.parse_cidr6("2001:db8::1", "48")
    expect textual.prefix to be 48
    set groups to [8193, 3512, 0, 0, 0, 0, 0, 1]
    set list_form to N.parse_cidr6([groups, 64])
    expect list_form.prefix to be 64
    expect list_form.cidr to be "2001:db8::/64"
    set bare_groups to N.parse_cidr6(groups)
    expect bare_groups.prefix to be 128
    set record_form to N.parse_cidr6({address: "2001:db8::1", prefix: 64})
    expect record_form.cidr to be "2001:db8::/64"
    set rebuilt to N.parse_cidr6(record_form)
    expect rebuilt.cidr to be "2001:db8::/64"
    set spaced to N.parse_cidr6(" 2001:db8::1 / 64 ")
    expect spaced.cidr to be "2001:db8::/64"
    set embedded to N.parse_cidr6({cidr: "2001:db8::1/48"})
    expect embedded.cidr to be "2001:db8::/48"
end
test "parse_cidr6 rejects malformed addresses and prefixes with typed errors"
    import net_ipv6_cidr to N
    set bad_cidrs to ["", "   ", "/64", "2001:db8::/", "2001:db8::/129", "2001:db8::/-1", "2001:db8::/+1", "2001:db8::/064", "2001:db8::/64/96", "2001:db8::/abc", "not-an-address/64", "1::2::3/64", "fe80::1%eth0/64"]
    for each bad_cidr in bad_cidrs
        set rejected to no
        try
            N.parse_cidr6(bad_cidr)
        catch error of Runtime failure
            set rejected to yes
        end
        expect rejected to be yes
    end
    expect N.try_parse_cidr6("2001:db8::/129") to be nothing
    set bad_result to N.parse_cidr6_result("2001:db8::/129")
    expect bad_result.ok to be no
    expect bad_result.kind to be "invalid_prefix"
    set message to ""
    try
        N.parse_cidr6("2001:db8::/129")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "net_ipv6_cidr: invalid_prefix:") to be yes
    set rejected to no
    try
        N.parse_cidr6("2001:db8::1", 129)
    catch error of Runtime failure
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        N.parse_cidr6(nothing)
    catch error of Runtime failure
        set rejected to yes
    end
    expect rejected to be yes
    set rejected to no
    try
        N.parse_cidr6(1.5)
    catch error of Runtime failure
        set rejected to yes
    end
    expect rejected to be yes
end
test "contains treats every address as inside the zero prefix"
    import net_ipv6_cidr to N
    set addresses to ["::", "::1", "2001:db8::1", "fe80::1", "ff02::1", "::ffff:192.168.1.10", "2001:db8::192.0.2.1", "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"]
    for each address in addresses
        expect N.contains("::/0", address) to be yes
        expect N.contains("::/0", N.parse_ipv6(address)) to be yes
    end
    expect N.contains("::/0", "bad") to be no
    expect N.contains("::/0", nothing) to be no
end
test "contains matches a host prefix only for the same address"
    import net_ipv6_cidr to N
    expect N.contains("2001:db8::1/128", "2001:db8::1") to be yes
    expect N.contains("2001:db8::1/128", "2001:0db8:0:0:0:0:0:1") to be yes
    expect N.contains("2001:db8::1/128", "::ffff:192.168.1.10") to be no
    expect N.contains("2001:db8::1/128", "2001:db8::2") to be no
    expect N.contains("::1/128", "::1") to be yes
    expect N.contains("::1/128", "::") to be no
    expect N.contains("::ffff:192.168.1.10/128", "::ffff:c0a8:10a") to be yes
    expect N.contains("::ffff:192.168.1.10/128", "::ffff:192.168.1.11") to be no
end
test "contains checks address block boundaries and nested blocks"
    import net_ipv6_cidr to N
    expect N.contains("2001:db8::/64", "2001:db8::") to be yes
    expect N.contains("2001:db8::/64", "2001:db8::1") to be yes
    expect N.contains("2001:db8::/64", "2001:db8::ffff:ffff:ffff:ffff") to be yes
    expect N.contains("2001:db8::/64", "2001:db8:0:1::") to be no
    expect N.contains("2001:db8::/64", "2001:db7:ffff:ffff:ffff:ffff:ffff:ffff") to be no
    expect N.contains("2001:db8::/32", "2001:db8:1::/48") to be yes
    expect N.contains("2001:db8::/32", "2001:db8::/32") to be yes
    expect N.contains("2001:db8::/32", "2001:db9::/32") to be no
    expect N.contains("2001:db8::/32", "2001:db8::/31") to be no
    set outer to N.parse_cidr6("2001:db8::/32")
    set inner to N.parse_cidr6("2001:db8:1::/48")
    expect N.contains(outer, inner) to be yes
    expect N.contains(outer, "2001:db8:1::/48") to be yes
    expect N.contains(outer, [[8193, 3512, 1, 0, 0, 0, 0, 0], 48]) to be yes
    expect N.contains(outer, [8193, 3512, 1, 0, 0, 0, 0, 0]) to be yes
    expect N.contains("2001:db8::1", "2001:db8::5", 64) to be yes
    expect N.contains("2001:db8::1", "2001:db8:0:1::5", 64) to be no
end
test "contains treats malformed membership queries as not contained"
    import net_ipv6_cidr to N
    expect N.contains("bad", "::1") to be no
    expect N.contains("::/129", "::1") to be no
    expect N.contains("::/0", "not-an-address") to be no
    expect N.contains("::/0", "1::2::3") to be no
    expect N.contains("::/0", "2001:db8::1/129") to be no
    expect N.contains("::/0", [1, 2, 3]) to be no
    expect N.contains(nothing, "::1") to be no
end
test "prefix_mask returns canonical network masks at key boundaries"
    import net_ipv6_cidr to N
    expect N.prefix_mask(0) to be "::"
    expect N.prefix_mask(1) to be "8000::"
    expect N.prefix_mask(4) to be "f000::"
    expect N.prefix_mask(16) to be "ffff::"
    expect N.prefix_mask(32) to be "ffff:ffff::"
    expect N.prefix_mask(48) to be "ffff:ffff:ffff::"
    expect N.prefix_mask(64) to be "ffff:ffff:ffff:ffff::"
    expect N.prefix_mask(96) to be "ffff:ffff:ffff:ffff:ffff:ffff::"
    expect N.prefix_mask(127) to be "ffff:ffff:ffff:ffff:ffff:ffff:ffff:fffe"
    expect N.prefix_mask(128) to be "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"
    expect N.prefix_mask("64") to be "ffff:ffff:ffff:ffff::"
    expect N.prefix_mask_groups(64) to be [65535, 65535, 65535, 65535, 0, 0, 0, 0]
    expect N.host_mask(0) to be "ffff:ffff:ffff:ffff:ffff:ffff:ffff:ffff"
    expect N.host_mask(64) to be "::ffff:ffff:ffff:ffff"
    expect N.host_mask(128) to be "::"
end
test "prefix_mask rejects every out-of-range or malformed prefix"
    import net_ipv6_cidr to N
    set bad_prefixes to [129, -1, 1.5, "129", "-1", "064", "abc", "", nothing]
    for each bad_prefix in bad_prefixes
        set rejected to no
        try
            N.prefix_mask(bad_prefix)
        catch error of Runtime failure
            set rejected to yes
        end
        expect rejected to be yes
    end
    set message to ""
    try
        N.prefix_mask(129)
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, "net_ipv6_cidr: invalid_prefix:") to be yes
end
test "every prefix length produces a consistent mask and network"
    import net_ipv6_cidr to N
    set prefix to 0
    while prefix <= 128
        set block to N.parse_cidr6("2001:db8:85a3:8d3:1319:8a2e:370:7334/" + to_text(prefix))
        expect block.prefix to be prefix
        expect N.prefix_mask(prefix) to be block.mask
        expect N.contains(block, block.network) to be yes
        expect N.contains(block, block.last) to be yes
        expect N.contains(block, block.address) to be yes
        if block.canonical then
            expect block.network to be block.address
        end
        set prefix to prefix + 1
    end
end
test "IPv4-mapped addresses normalize and compare consistently"
    import net_ipv6_cidr to N
    set forms to ["::ffff:192.168.1.10", "::FFFF:C0A8:010A", "0:0:0:0:0:ffff:c0a8:10a"]
    set expected to N.parse_ipv6("::ffff:192.168.1.10")
    for each form in forms
        expect N.parse_ipv6(form) to be expected
        expect N.format_ipv6(form) to be "::ffff:192.168.1.10"
        expect N.normalize(form) to be "::ffff:192.168.1.10"
    end
    expect N.contains("::ffff:0:0/96", "::ffff:192.168.1.10") to be yes
    expect N.contains("::ffff:0:0/96", "::ffff:255.255.255.255") to be yes
    expect N.contains("::ffff:0:0/96", "2001:db8::1") to be no
    set mapped to N.parse_cidr6("::ffff:192.168.1.10/128")
    expect mapped.address to be "::ffff:192.168.1.10"
    expect mapped.network to be "::ffff:192.168.1.10"
end
test "deterministic stress round-trips addresses and cidr blocks"
    import net_ipv6_cidr to N
    set index to 0
    set state to 123456789
    while index < 300
        set state to state * 48271 % 2147483647
        set groups to [state % 65536, math.floor(state / 7) % 65536, math.floor(state / 13) % 65536, math.floor(state / 17) % 65536, math.floor(state / 19) % 65536, math.floor(state / 23) % 65536, math.floor(state / 29) % 65536, math.floor(state / 31) % 65536]
        set text to N.format_ipv6(groups)
        expect N.parse_ipv6(text) to be groups
        expect N.format_ipv6(N.parse_ipv6(text)) to be text
        set prefix to state % 129
        set block to N.parse_cidr6(groups, prefix)
        expect block.prefix to be prefix
        expect N.contains(block, groups) to be yes
        expect N.contains(block, block.network) to be yes
        expect N.contains(block, block.last) to be yes
        expect N.parse_cidr6(block.cidr).cidr to be block.cidr
        set index to index + 1
    end
end
test "hextet lists validate ranges, types, and shallow nesting"
    import net_ipv6_cidr to N
    set groups to [0, 0, 0, 0, 0, 0, 0, 1]
    expect N.format_ipv6(groups) to be "::1"
    expect N.parse_cidr6(groups).cidr to be "::1/128"
    set bad_lists to [[0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0, 65536], [0, 0, 0, 0, 0, 0, 0, 1.5], [0, 0, 0, 0, 0, 0, 0, "1"], [1, 2, 3]]
    for each bad_list in bad_lists
        set rejected to no
        try
            N.format_ipv6(bad_list)
        catch error of Runtime failure
            set rejected to yes
        end
        expect rejected to be yes
    end
    set nested to N.parse_cidr6([[groups, 64], 96])
    expect nested.prefix to be 96
    expect nested.cidr to be "::/96"
    expect N.format_ipv6([[groups, 64], 96]) to be "::1"
    expect N.normalize({address: {address: "2001:db8::1"}}) to be "2001:db8::1"
end
test "deeply nested list and record wrappers fail with typed errors"
    import net_ipv6_cidr to N
    set base to [0, 0, 0, 0, 0, 0, 0, 1]
    set deep_list to base
    set index to 0
    while index < 1000
        set deep_list to [deep_list, 128]
        set index to index + 1
    end
    set list_result to N.parse_cidr6_result(deep_list)
    expect list_result.ok to be no
    expect list_result.kind to be "nesting_too_deep"
    expect N.try_parse_cidr6(deep_list) to be nothing
    expect N.contains(deep_list, "::1") to be no
    set list_format_rejected to no
    try
        N.format_ipv6(deep_list)
    catch error of Runtime failure
        set list_format_rejected to yes
    end
    expect list_format_rejected to be yes
    set deep_record to base
    set index to 0
    while index < 1000
        set deep_record to {address: deep_record}
        set index to index + 1
    end
    set record_result to N.parse_cidr6_result(deep_record)
    expect record_result.ok to be no
    expect record_result.kind to be "nesting_too_deep"
    expect N.try_parse_cidr6(deep_record) to be nothing
    set record_normalize_rejected to no
    try
        N.normalize(deep_record)
    catch error of Runtime failure
        set record_normalize_rejected to yes
    end
    expect record_normalize_rejected to be yes
    set shallow to base
    set index to 0
    while index < 8
        set shallow to [shallow, 128]
        set index to index + 1
    end
    expect N.format_ipv6(shallow) to be "::1"
end
test "overlong literals are rejected before whitespace scanning"
    import net_ipv6_cidr to N
    set long_digits to ""
    repeat 512 times
        set long_digits to long_digits + "0"
    end
    set address_result to N.parse_ipv6_result(long_digits)
    expect address_result.ok to be no
    expect address_result.kind to be "input_too_long"
    set cidr_result to N.parse_cidr6_result(long_digits + "/64")
    expect cidr_result.ok to be no
    expect cidr_result.kind to be "input_too_long"
    expect N.try_parse_ipv6(long_digits) to be nothing
    expect N.try_parse_cidr6(long_digits + "/64") to be nothing
    set spaced_result to N.parse_ipv6_result(" " + long_digits + " ")
    expect spaced_result.ok to be no
    expect spaced_result.kind to be "input_too_long"
    set valid to "2001:db8::1"
    expect N.parse_ipv6("   " + valid + "   ") to be N.parse_ipv6(valid)
end
test "invalid group errors cap and sanitize echoed fragments"
    import net_ipv6_cidr to N
    set esc to ""
    set result to N.parse_ipv6_result("1:2:3:4:5:6:7:" + esc + "[31m")
    expect result.ok to be no
    expect result.kind to be "invalid_group"
    expect contains(result.detail, esc) to be no
    expect length(result.detail) < 128 to be yes
    set long_hex to ""
    set index to 0
    while index < 40
        set long_hex to long_hex + "z"
        set index to index + 1
    end
    set capped to N.parse_ipv6_result("1:2:3:4:5:6:7:" + long_hex)
    expect capped.ok to be no
    expect capped.kind to be "invalid_group"
    expect length(capped.detail) < 128 to be yes
    expect contains(capped.detail, "...") to be yes
    set unicode_result to N.parse_ipv6_result("1:2:3:4:5:6:7:世界")
    expect unicode_result.ok to be no
    expect unicode_result.kind to be "invalid_group"
    expect contains(unicode_result.detail, "世界") to be no
    set message to ""
    try
        N.parse_ipv6("1:2:3:4:5:6:7:" + esc + "[31m")
    catch error of Runtime failure
        set message to failure.message
    end
    expect contains(message, esc) to be no
end
test "normalize distinguishes address records from CIDR records"
    import net_ipv6_cidr to N
    expect N.normalize({address: "2001:0DB8::1"}) to be "2001:db8::1"
    expect N.normalize({cidr: "2001:0DB8::1"}) to be "2001:db8::1"
    expect N.normalize({address: "2001:db8::1", prefix: 64}) to be "2001:db8::/64"
    expect N.normalize({cidr: "2001:db8::1/48"}) to be "2001:db8::/48"
    expect N.normalize({address: "2001:db8::1", cidr: "2001:db8::/48"}) to be "2001:db8::/48"
    expect N.normalize({groups: [0, 0, 0, 0, 0, 0, 0, 1]}) to be "::1"
end
