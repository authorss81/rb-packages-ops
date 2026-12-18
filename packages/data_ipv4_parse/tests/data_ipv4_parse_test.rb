test "ipv4_parse reads canonical dotted-quad text"
    import data_ipv4_parse to P
    expect P.ipv4_parse("192.168.1.1") to be [192, 168, 1, 1]
    expect P.ipv4_parse("0.0.0.0") to be [0, 0, 0, 0]
    expect P.ipv4_parse("255.255.255.255") to be [255, 255, 255, 255]
    expect P.ipv4_parse("8.8.4.4") to be [8, 8, 4, 4]
    expect P.ipv4_parse("1.22.100.255") to be [1, 22, 100, 255]
    expect P.ipv4_parse("0.1.0.1") to be [0, 1, 0, 1]
end

test "ipv4_format renders canonical dotted-quad text"
    import data_ipv4_parse to P
    expect P.ipv4_format([192, 168, 1, 1]) to be "192.168.1.1"
    expect P.ipv4_format([0, 0, 0, 0]) to be "0.0.0.0"
    expect P.ipv4_format([255, 255, 255, 255]) to be "255.255.255.255"
    expect P.ipv4_format([1, 22, 100, 255]) to be "1.22.100.255"
    expect P.ipv4_format("192.168.1.1") to be "192.168.1.1"
    expect P.ipv4_format(P.ipv4_parse("172.16.5.4")) to be "172.16.5.4"
end

test "ipv4_to_int converts text and lists to big-endian integers"
    import data_ipv4_parse to P
    expect P.ipv4_to_int("0.0.0.0") to be 0
    expect P.ipv4_to_int("0.0.0.1") to be 1
    expect P.ipv4_to_int("0.1.0.0") to be 65536
    expect P.ipv4_to_int("1.0.0.0") to be 16777216
    expect P.ipv4_to_int("192.168.1.1") to be 3232235777
    expect P.ipv4_to_int("255.255.255.255") to be 4294967295
    expect P.ipv4_to_int([192, 168, 1, 1]) to be 3232235777
    expect P.ipv4_to_int(P.ipv4_parse("172.16.5.4")) to be 2886731012
    expect P.ipv4_to_int(3232235777) to be 3232235777
end

test "ipv4_from_int renders unsigned 32-bit integers"
    import data_ipv4_parse to P
    expect P.ipv4_from_int(0) to be "0.0.0.0"
    expect P.ipv4_from_int(1) to be "0.0.0.1"
    expect P.ipv4_from_int(65536) to be "0.1.0.0"
    expect P.ipv4_from_int(16777216) to be "1.0.0.0"
    expect P.ipv4_from_int(3232235777) to be "192.168.1.1"
    expect P.ipv4_from_int(4294967295) to be "255.255.255.255"
end

test "192.168.1.1 round-trips through every conversion"
    import data_ipv4_parse to P
    set address to "192.168.1.1"
    set parsed to P.ipv4_parse(address)
    set number to P.ipv4_to_int(parsed)
    expect P.ipv4_format(parsed) to be address
    expect P.ipv4_to_int(address) to be number
    expect P.ipv4_from_int(number) to be address
    expect P.ipv4_format(P.ipv4_parse(P.ipv4_from_int(number))) to be address
    expect P.ipv4_to_int(P.ipv4_from_int(number)) to be number
end

test "round-trips boundary addresses and integers exactly"
    import data_ipv4_parse to P
    set addresses to ["0.0.0.0", "0.0.0.1", "0.0.0.255", "0.0.1.0", "0.1.0.0", "1.0.0.0", "127.0.0.1", "172.16.5.4", "192.168.1.1", "223.255.255.255", "224.0.0.1", "255.255.255.254", "255.255.255.255"]
    for each address in addresses
        set parsed to P.ipv4_parse(address)
        expect P.ipv4_format(parsed) to be address
        expect P.ipv4_from_int(P.ipv4_to_int(parsed)) to be address
        expect P.ipv4_to_int(P.ipv4_from_int(P.ipv4_to_int(address))) to be P.ipv4_to_int(address)
    end
    set integers to [0, 1, 255, 256, 65535, 65536, 16777215, 16777216, 3232235777, 4294967294, 4294967295]
    for each number in integers
        set rendered to P.ipv4_from_int(number)
        expect P.ipv4_to_int(rendered) to be number
        expect P.ipv4_to_int(P.ipv4_parse(rendered)) to be number
    end
end

test "ipv4_parse rejects the documented invalid forms"
    import data_ipv4_parse to P
    set invalid to ["192.168.01.1", "256.1.1.1", "1.2.3", "1.2.3.4.5", " 1.2.3.4", "1.2.3.4 ", "\t1.2.3.4", "1.2.3.4\n", "1.2.3.4\r\n"]
    for each candidate in invalid
        set caught to no
        try
            P.ipv4_parse(candidate)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
        expect P.ipv4_is_valid(candidate) to be no
    end
end

test "ipv4_parse rejects malformed octets and dot placement"
    import data_ipv4_parse to P
    set invalid to ["", ".1.2.3.4", "1..3.4", "1.2.3.", "1.2.3.4.", "1.2..3.4", "+1.2.3.4", "1.+2.3.4", "1.2.3.-4", "1.2.3.4a", "0x1.2.3.4", "1.2.3.04", "1.2.3.000", "01.2.3.4", "1.02.3.4", "1.2.003.4", "1.2.3.256", "300.1.1.1", "1.2.3.4/24", "1.2.3.*", "1.2.3.4 ", " 1.2.3.4", "1 .2.3.4", "1. 2.3.4", "1.2.3. 4", "１.2.3.4", "1.2.3.４"]
    for each candidate in invalid
        set caught to no
        try
            P.ipv4_parse(candidate)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "parse errors identify the failing one-based octet"
    import data_ipv4_parse to P
    set message to ""
    try
        P.ipv4_parse("192.168.01.1")
    catch error of Runtime
        set message to to_text(error.message)
    end
    expect text.contains(message, "octet 3") to be yes
    expect text.contains(message, "leading zeros") to be yes
    set message to ""
    try
        P.ipv4_parse("256.1.1.1")
    catch error of Runtime
        set message to to_text(error.message)
    end
    expect text.contains(message, "octet 1") to be yes
    expect text.contains(message, "0 to 255") to be yes
    set message to ""
    try
        P.ipv4_parse("1.2.300.4")
    catch error of Runtime
        set message to to_text(error.message)
    end
    expect text.contains(message, "octet 3") to be yes
    set message to ""
    try
        P.ipv4_parse("1.2.a.4")
    catch error of Runtime
        set message to to_text(error.message)
    end
    expect text.contains(message, "octet 3") to be yes
    expect text.contains(message, "decimal digits") to be yes
    set message to ""
    try
        P.ipv4_parse("1.2.3.4 ")
    catch error of Runtime
        set message to to_text(error.message)
    end
    expect text.contains(message, "octet 4") to be yes
    set message to ""
    try
        P.ipv4_parse("1.2.3")
    catch error of Runtime
        set message to to_text(error.message)
    end
    expect text.contains(message, "exactly four") to be yes
end

test "ipv4_is_valid accepts canonical text only"
    import data_ipv4_parse to P
    expect P.ipv4_is_valid("192.168.1.1") to be yes
    expect P.ipv4_is_valid("0.0.0.0") to be yes
    expect P.ipv4_is_valid("255.255.255.255") to be yes
    expect P.ipv4_is_valid("192.168.01.1") to be no
    expect P.ipv4_is_valid("256.1.1.1") to be no
    expect P.ipv4_is_valid("1.2.3") to be no
    expect P.ipv4_is_valid("1.2.3.4.5") to be no
    expect P.ipv4_is_valid(" 1.2.3.4 ") to be no
    expect P.ipv4_is_valid("") to be no
    expect P.ipv4_is_valid(42) to be no
    expect P.ipv4_is_valid(nothing) to be no
    expect P.ipv4_is_valid([1, 2, 3, 4]) to be no
end

test "ipv4_is_private classifies RFC 1918 loopback and link-local ranges"
    import data_ipv4_parse to P
    expect P.ipv4_is_private("10.0.0.1") to be yes
    expect P.ipv4_is_private("172.16.5.4") to be yes
    expect P.ipv4_is_private("192.168.0.1") to be yes
    expect P.ipv4_is_private("10.0.0.0") to be yes
    expect P.ipv4_is_private("10.255.255.255") to be yes
    expect P.ipv4_is_private("172.16.0.1") to be yes
    expect P.ipv4_is_private("172.31.255.255") to be yes
    expect P.ipv4_is_private("192.168.255.255") to be yes
    expect P.ipv4_is_private("127.0.0.1") to be yes
    expect P.ipv4_is_private("169.254.1.1") to be yes
    expect P.ipv4_is_private([10, 1, 2, 3]) to be yes
    expect P.ipv4_is_private(3232235777) to be yes
end

test "ipv4_is_private rejects public and invalid addresses"
    import data_ipv4_parse to P
    expect P.ipv4_is_private("8.8.8.8") to be no
    expect P.ipv4_is_private("1.1.1.1") to be no
    expect P.ipv4_is_private("172.15.255.255") to be no
    expect P.ipv4_is_private("172.32.0.0") to be no
    expect P.ipv4_is_private("192.167.255.255") to be no
    expect P.ipv4_is_private("192.169.0.0") to be no
    expect P.ipv4_is_private("169.253.0.0") to be no
    expect P.ipv4_is_private("224.0.0.1") to be no
    expect P.ipv4_is_private("255.255.255.255") to be no
    expect P.ipv4_is_private("not-an-address") to be no
    expect P.ipv4_is_private("192.168.01.1") to be no
    expect P.ipv4_is_private(nothing) to be no
end

test "additional classifiers identify special ranges"
    import data_ipv4_parse to P
    expect P.ipv4_is_loopback("127.0.0.1") to be yes
    expect P.ipv4_is_loopback("127.255.255.255") to be yes
    expect P.ipv4_is_loopback("10.0.0.1") to be no
    expect P.ipv4_is_link_local("169.254.0.0") to be yes
    expect P.ipv4_is_link_local("169.254.255.255") to be yes
    expect P.ipv4_is_link_local("169.253.0.0") to be no
    expect P.ipv4_is_multicast("224.0.0.0") to be yes
    expect P.ipv4_is_multicast("239.255.255.255") to be yes
    expect P.ipv4_is_multicast("223.255.255.255") to be no
    expect P.ipv4_is_multicast("240.0.0.0") to be no
    expect P.ipv4_is_broadcast("255.255.255.255") to be yes
    expect P.ipv4_is_broadcast("255.255.255.254") to be no
    expect P.ipv4_is_unspecified("0.0.0.0") to be yes
    expect P.ipv4_is_unspecified("0.0.0.1") to be no
end

test "ipv4_format rejects invalid lists and non-address values"
    import data_ipv4_parse to P
    set invalid to [[], [1, 2, 3], [1, 2, 3, 4, 5], [1, 2, 3, 256], [1, 2, 3, -1], [1, 2, 3, 1.5], [1, 2, 3, "4"], [1, 2, 3, nothing], [1, 2, 3, yes], "1.2.3", "192.168.01.1", " 1.2.3.4 ", 42, nothing]
    for each candidate in invalid
        set caught to no
        try
            P.ipv4_format(candidate)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "ipv4_to_int rejects invalid text lists and integers"
    import data_ipv4_parse to P
    set invalid to ["1.2.3", "256.1.1.1", "192.168.01.1", " 1.2.3.4 ", [], [1, 2, 3], [1, 2, 3, 256], [1, 2, 3, -1], [1, 2, 3, 1.5], [1, 2, 3, "4"], -1, 4294967296, 1.5, nothing, yes]
    for each candidate in invalid
        set caught to no
        try
            P.ipv4_to_int(candidate)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "ipv4_from_int rejects out-of-range and non-integer values"
    import data_ipv4_parse to P
    set invalid to [-1, 4294967296, 1.5, "1.2.3", "0", nothing, yes, [1, 2, 3, 4]]
    for each candidate in invalid
        set caught to no
        try
            P.ipv4_from_int(candidate)
        catch error of Runtime
            set caught to yes
        end
        expect caught to be yes
    end
end

test "decimal octet and integer values are accepted"
    import data_ipv4_parse to P
    set octets to [decimal.from_number(192), decimal.from_number(168), decimal.from_number(1), decimal.from_number(1)]
    expect P.ipv4_format(octets) to be "192.168.1.1"
    expect P.ipv4_to_int(octets) to be 3232235777
    expect P.ipv4_from_int(decimal.from_number(3232235777)) to be "192.168.1.1"
    expect P.ipv4_to_int(decimal.from_number(3232235777)) to be 3232235777
end
