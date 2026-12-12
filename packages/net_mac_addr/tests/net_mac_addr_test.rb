// Tests for the net_mac_addr package.

test "parse_mac reads the common MAC-48 presentation forms"
    import net_mac_addr to M
    set expected to [0, 26, 43, 60, 77, 94]
    expect M.parse_mac("00:1a:2b:3c:4d:5e") to be expected
    expect M.parse_mac("00-1A-2B-3C-4D-5E") to be expected
    expect M.parse_mac("001a.2b3c.4d5e") to be expected
    expect M.parse_mac("001A2B3C4D5E") to be expected
    expect M.parse_mac("  00:1A:2B:3C:4D:5E  ") to be expected
end

test "parse_mac reads boundary and broadcast addresses"
    import net_mac_addr to M
    expect M.parse_mac("00:00:00:00:00:00") to be [0, 0, 0, 0, 0, 0]
    expect M.parse_mac("ff:ff:ff:ff:ff:ff") to be [255, 255, 255, 255, 255, 255]
    expect M.parse_mac("FF-FF-FF-FF-FF-FF") to be [255, 255, 255, 255, 255, 255]
    expect M.parse_mac("ffff.ffff.ffff") to be [255, 255, 255, 255, 255, 255]
    expect M.parse_mac("ffffffffffff") to be [255, 255, 255, 255, 255, 255]
    expect M.parse_mac("00:01:0f:10:7f:80") to be [0, 1, 15, 16, 127, 128]
end

test "parse_mac reads EUI-64 addresses"
    import net_mac_addr to M
    set expected to [0, 26, 43, 255, 254, 60, 77, 94]
    expect M.parse_mac("00:1a:2b:ff:fe:3c:4d:5e") to be expected
    expect M.parse_mac("00-1A-2B-FF-FE-3C-4D-5E") to be expected
    expect M.parse_mac("001a.2bff.fe3c.4d5e") to be expected
    expect M.parse_mac("001A2BFFFE3C4D5E") to be expected
    expect M.parse_mac("02:00:00:ff:fe:00:00:01") to be [2, 0, 0, 255, 254, 0, 0, 1]
end

test "parse_mac rejects malformed MAC-48 text"
    import net_mac_addr to M
    expect M.parse_mac("") to be nothing
    expect M.parse_mac("   ") to be nothing
    expect M.parse_mac("not-a-mac") to be nothing
    expect M.parse_mac("00:11:22:33:44") to be nothing
    expect M.parse_mac("00:11:22:33:44:55:66") to be nothing
    expect M.parse_mac("00:11:22:33:44:55:66:77:88") to be nothing
    expect M.parse_mac(":00:11:22:33:44:55") to be nothing
    expect M.parse_mac("00:11:22:33:44:55:") to be nothing
    expect M.parse_mac("00::11:22:33:44:55") to be nothing
    expect M.parse_mac("0:11:22:33:44:55") to be nothing
    expect M.parse_mac("000:11:22:33:44:55") to be nothing
    expect M.parse_mac("00:11:22:33:44:5g") to be nothing
    expect M.parse_mac("00:11:22:33:44:gg") to be nothing
    expect M.parse_mac("00 11 22 33 44 55") to be nothing
    expect M.parse_mac("00:11:22:33:44:55/48") to be nothing
    expect M.parse_mac("00:11:22:33:44:55.66") to be nothing
    expect M.parse_mac("00-11-22-33-44-55-66") to be nothing
    expect M.parse_mac("0x001122334455") to be nothing
    expect M.parse_mac("00112233445") to be nothing
    expect M.parse_mac("0011223344556") to be nothing
    expect M.parse_mac("00112233445566") to be nothing
    expect M.parse_mac("001122334455667788") to be nothing
    expect M.parse_mac("001a2b3c4d5e\n00") to be nothing
end

test "parse_mac rejects malformed dotted and separated forms"
    import net_mac_addr to M
    expect M.parse_mac("001a.2b3c") to be nothing
    expect M.parse_mac("001a.2b3c.4d5e.6f70.8090") to be nothing
    expect M.parse_mac("001a.2b3c.4d5") to be nothing
    expect M.parse_mac("001a.2b3c.4d5e.") to be nothing
    expect M.parse_mac(".001a.2b3c.4d5e") to be nothing
    expect M.parse_mac("001a..2b3c.4d5e") to be nothing
    expect M.parse_mac("001a.2b3c.4d5e.6f7g") to be nothing
    expect M.parse_mac("001a-2b3c-4d5e") to be nothing
    expect M.parse_mac("00:11-22:33:44:55") to be nothing
    expect M.parse_mac("00.11.22.33.44.55") to be nothing
end

test "parse_mac rejects non-text and non-ASCII input"
    import net_mac_addr to M
    expect M.parse_mac(42) to be nothing
    expect M.parse_mac(1.5) to be nothing
    expect M.parse_mac(nothing) to be nothing
    expect M.parse_mac([0, 1, 2, 3, 4, 5]) to be nothing
    expect M.parse_mac("００１１２２３３４４５５") to be nothing
    expect M.parse_mac("00:1a:2b:3c:4d:é0") to be nothing
end

test "format_colon and format_dash accept text and octet lists"
    import net_mac_addr to M
    set octets to [0, 26, 43, 60, 77, 94]
    expect M.format_colon(octets) to be "00:1a:2b:3c:4d:5e"
    expect M.format_colon("00:1A:2B:3C:4D:5E") to be "00:1a:2b:3c:4d:5e"
    expect M.format_colon("001A2B3C4D5E") to be "00:1a:2b:3c:4d:5e"
    expect M.format_dash(octets) to be "00-1a-2b-3c-4d-5e"
    expect M.format_dash("001a.2b3c.4d5e") to be "00-1a-2b-3c-4d-5e"
    expect M.format_colon([2, 0, 0, 255, 254, 0, 0, 1]) to be "02:00:00:ff:fe:00:00:01"
end

test "format_cisco and format_compact render canonical lowercase text"
    import net_mac_addr to M
    expect M.format_cisco("00:1A:2B:3C:4D:5E") to be "001a.2b3c.4d5e"
    expect M.format_cisco([0, 26, 43, 255, 254, 60, 77, 94]) to be "001a.2bff.fe3c.4d5e"
    expect M.format_compact("00:1A:2B:3C:4D:5E") to be "001a2b3c4d5e"
    expect M.format_compact([0, 26, 43, 255, 254, 60, 77, 94]) to be "001a2bfffe3c4d5e"
    expect M.format_compact("ff:ff:ff:ff:ff:ff") to be "ffffffffffff"
end

test "format helpers reject malformed text and lists"
    import net_mac_addr to M
    expect M.format_colon("") to be nothing
    expect M.format_colon("not-a-mac") to be nothing
    expect M.format_colon([]) to be nothing
    expect M.format_colon([0, 1, 2, 3, 4]) to be nothing
    expect M.format_colon([0, 1, 2, 3, 4, 5, 6]) to be nothing
    expect M.format_colon([0, 1, 2, 3, 4, 5, 6, 7, 8]) to be nothing
    expect M.format_colon([0, 1, 2, 3, 4, 256]) to be nothing
    expect M.format_colon([0, 1, 2, 3, 4, -1]) to be nothing
    expect M.format_colon([0, 1, 2, 3, 4, 1.5]) to be nothing
    expect M.format_colon([0, 1, 2, 3, 4, "5"]) to be nothing
    expect M.format_colon(nothing) to be nothing
    expect M.format_colon(42) to be nothing
    expect M.format_dash([0, 1, 2, 3, 4]) to be nothing
    expect M.format_cisco([0, 1, 2, 3, 4, 5, 6]) to be nothing
    expect M.format_compact([0, 1, 2, 3, 4, 256]) to be nothing
end

test "recognizes multicast and unicast I/G bits"
    import net_mac_addr to M
    expect M.is_multicast("01:00:5e:00:00:01") to be yes
    expect M.is_multicast("33:33:00:00:00:01") to be yes
    expect M.is_multicast("ff:ff:ff:ff:ff:ff") to be yes
    expect M.is_multicast("00:11:22:33:44:55") to be no
    expect M.is_multicast("02:11:22:33:44:55") to be no
    expect M.is_unicast("00:11:22:33:44:55") to be yes
    expect M.is_unicast("02:11:22:33:44:55") to be yes
    expect M.is_unicast("01:00:5e:00:00:01") to be no
    expect M.is_unicast("ff:ff:ff:ff:ff:ff") to be no
    expect M.is_multicast("bad") to be no
    expect M.is_unicast("bad") to be no
    expect M.is_multicast(nothing) to be no
    expect M.is_unicast(42) to be no
end

test "recognizes broadcast addresses"
    import net_mac_addr to M
    expect M.is_broadcast("ff:ff:ff:ff:ff:ff") to be yes
    expect M.is_broadcast("FF-FF-FF-FF-FF-FF") to be yes
    expect M.is_broadcast("ffff.ffff.ffff") to be yes
    expect M.is_broadcast("ff:ff:ff:ff:ff:ff:ff:ff") to be yes
    expect M.is_broadcast("ff:ff:ff:ff:ff:fe") to be no
    expect M.is_broadcast("00:00:00:00:00:00") to be no
    expect M.is_broadcast("bad") to be no
    expect M.is_broadcast(nothing) to be no
end

test "recognizes locally and universally administered U/L bits"
    import net_mac_addr to M
    expect M.is_locally_administered("02:00:00:00:00:01") to be yes
    expect M.is_locally_administered("06:00:00:00:00:01") to be yes
    expect M.is_locally_administered("0a:00:00:00:00:01") to be yes
    expect M.is_locally_administered("00:11:22:33:44:55") to be no
    expect M.is_locally_administered("01:00:5e:00:00:01") to be no
    expect M.is_universally_administered("00:11:22:33:44:55") to be yes
    expect M.is_universally_administered("01:00:5e:00:00:01") to be yes
    expect M.is_universally_administered("02:00:00:00:00:01") to be no
    expect M.is_locally_administered("bad") to be no
    expect M.is_universally_administered(nothing) to be no
end

test "oui_prefix and oui_octets expose the first 24 bits"
    import net_mac_addr to M
    expect M.oui_prefix("00:1A:2B:3C:4D:5E") to be "00:1a:2b"
    expect M.oui_prefix("001a2b3c4d5e") to be "00:1a:2b"
    expect M.oui_prefix("00-1a-2b-ff-fe-3c-4d-5e") to be "00:1a:2b"
    expect M.oui_octets("00:1A:2B:3C:4D:5E") to be [0, 26, 43]
    expect M.oui_octets("00-1a-2b-ff-fe-3c-4d-5e") to be [0, 26, 43]
    expect M.oui_prefix("bad") to be nothing
    expect M.oui_prefix([]) to be nothing
    expect M.oui_octets(nothing) to be nothing
    expect M.oui_octets(42) to be nothing
end

test "converts MAC-48 to IEEE EUI-64 and back"
    import net_mac_addr to M
    set mac to [0, 26, 43, 60, 77, 94]
    set eui to [0, 26, 43, 255, 254, 60, 77, 94]
    expect M.eui64_from_mac("00:1a:2b:3c:4d:5e") to be eui
    expect M.eui64_from_mac(mac) to be eui
    expect M.mac_from_eui64(eui) to be mac
    expect M.mac_from_eui64("00:1a:2b:ff:fe:3c:4d:5e") to be mac
    expect M.mac_from_eui64(M.eui64_from_mac(mac)) to be mac
end

test "EUI-64 conversion rejects invalid input"
    import net_mac_addr to M
    expect M.eui64_from_mac("00:1a:2b:ff:fe:3c:4d:5e") to be nothing
    expect M.eui64_from_mac("bad") to be nothing
    expect M.eui64_from_mac(nothing) to be nothing
    expect M.mac_from_eui64("00:1a:2b:3c:4d:5e") to be nothing
    expect M.mac_from_eui64("00:1a:2b:00:00:3c:4d:5e") to be nothing
    expect M.mac_from_eui64("00:1a:2b:ff:fd:3c:4d:5e") to be nothing
    expect M.mac_from_eui64([0, 1, 2, 3, 4, 5, 6, 256]) to be nothing
    expect M.mac_from_eui64(nothing) to be nothing
end

test "converts to and from modified EUI-64 with the U/L bit flipped"
    import net_mac_addr to M
    expect M.eui64_from_mac_modified("00:1a:2b:3c:4d:5e") to be [2, 26, 43, 255, 254, 60, 77, 94]
    expect M.eui64_from_mac_modified("02:1a:2b:3c:4d:5e") to be [0, 26, 43, 255, 254, 60, 77, 94]
    expect M.mac_from_eui64_modified([2, 26, 43, 255, 254, 60, 77, 94]) to be [0, 26, 43, 60, 77, 94]
    expect M.mac_from_eui64_modified([0, 26, 43, 255, 254, 60, 77, 94]) to be [2, 26, 43, 60, 77, 94]
    expect M.mac_from_eui64_modified(M.eui64_from_mac_modified("00:1a:2b:3c:4d:5e")) to be [0, 26, 43, 60, 77, 94]
    expect M.eui64_from_mac_modified("bad") to be nothing
    expect M.mac_from_eui64_modified("00:1a:2b:ff:fd:3c:4d:5e") to be nothing
    expect M.mac_from_eui64_modified(nothing) to be nothing
end

test "formats round-trip through every presentation style"
    import net_mac_addr to M
    set addresses to ["00:00:00:00:00:00", "00:1a:2b:3c:4d:5e", "01:00:5e:00:00:01", "02:00:00:00:00:01", "ff:ff:ff:ff:ff:ff", "00:1a:2b:ff:fe:3c:4d:5e"]
    for each address in addresses
        set parsed to M.parse_mac(address)
        expect M.parse_mac(M.format_colon(parsed)) to be parsed
        expect M.parse_mac(M.format_dash(parsed)) to be parsed
        expect M.parse_mac(M.format_cisco(parsed)) to be parsed
        expect M.parse_mac(M.format_compact(parsed)) to be parsed
    end
end

test "every first-octet value preserves parity through formatting"
    import net_mac_addr to M
    set index to 0
    while index < 256
        set candidate to [index, 1, 2, 3, 4, 5]
        set rendered to M.format_colon(candidate)
        expect M.parse_mac(rendered) to be candidate
        if index % 2 is 1 then
            expect M.is_multicast(candidate) to be yes
            expect M.is_unicast(candidate) to be no
        else
            expect M.is_multicast(candidate) to be no
            expect M.is_unicast(candidate) to be yes
        end
        set index to index + 1
    end
end

test "boundary octets survive parse and format at every position"
    import net_mac_addr to M
    set low to [0, 1, 15, 16, 127, 128]
    set high to [255, 254, 128, 127, 16, 0]
    set eui to [0, 255, 1, 254, 2, 253, 3, 252]
    expect M.parse_mac(M.format_colon(low)) to be low
    expect M.parse_mac(M.format_dash(high)) to be high
    expect M.parse_mac(M.format_cisco(low)) to be low
    expect M.parse_mac(M.format_compact(high)) to be high
    expect M.parse_mac(M.format_colon(eui)) to be eui
    expect M.parse_mac(M.format_cisco(eui)) to be eui
    expect M.parse_mac(M.format_compact(eui)) to be eui
end
