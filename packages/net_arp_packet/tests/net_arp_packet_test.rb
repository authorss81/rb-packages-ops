// Tests for the net_arp_packet package: nominal Ethernet II and ARP/RARP
// frames, big-endian field boundaries, padding, truncation, and malformed
// address lengths.

test "parse_arp reads a classic IPv4 ARP request"
    import net_arp_packet
    set packet to [0, 1, 8, 0, 6, 4, 0, 1, 170, 187, 204, 221, 238, 255, 192, 168, 1, 10, 0, 0, 0, 0, 0, 0, 192, 168, 1, 1]
    set arp to net_arp_packet.parse_arp(packet)
    expect arp.hardware_type to be 1
    expect arp.protocol_type to be 2048
    expect arp.hardware_length to be 6
    expect arp.protocol_length to be 4
    expect arp.opcode to be 1
    expect arp.opcode_name to be "REQUEST"
    expect arp.sender_mac to be [170, 187, 204, 221, 238, 255]
    expect arp.sender_ip to be [192, 168, 1, 10]
    expect arp.sender_ip_text to be "192.168.1.10"
    expect arp.target_mac to be [0, 0, 0, 0, 0, 0]
    expect arp.target_ip to be [192, 168, 1, 1]
    expect arp.packet_length to be 28
    expect arp.padding_length to be 0
    expect arp.truncated to be no
end

test "build_arp and parse_arp round-trip a record"
    import net_arp_packet
    set source_mac to [0, 26, 43, 60, 77, 94]
    set source_ip to [10, 0, 0, 7]
    set target_mac to [255, 255, 255, 255, 255, 255]
    set target_ip to [10, 0, 0, 1]
    set wire to net_arp_packet.build_arp({opcode: 2, sender_mac: source_mac, sender_ip: source_ip, target_mac: target_mac, target_ip: target_ip})
    expect length(wire) to be 28
    expect wire[0] to be 0
    expect wire[1] to be 1
    expect wire[2] to be 8
    expect wire[3] to be 0
    expect wire[4] to be 6
    expect wire[5] to be 4
    expect wire[6] to be 0
    expect wire[7] to be 2
    set arp to net_arp_packet.parse_arp(wire)
    expect arp.opcode to be 2
    expect arp.sender_mac to be source_mac
    expect arp.sender_ip to be source_ip
    expect arp.target_mac to be target_mac
    expect arp.target_ip to be target_ip
end

test "build_arp accepts shorthand positional and text fields"
    import net_arp_packet
    set source_mac to [0, 1, 2, 3, 4, 5]
    set source_ip to [192, 168, 0, 2]
    set target_mac to [0, 0, 0, 0, 0, 0]
    set target_ip to [192, 168, 0, 1]
    set four to net_arp_packet.build_arp(source_mac, source_ip, target_mac, target_ip)
    set five to net_arp_packet.build_arp(1, source_mac, source_ip, target_mac, target_ip)
    expect four to be five
    set full to net_arp_packet.build_arp(1, 2048, 6, 4, 1, source_mac, source_ip, target_mac, target_ip)
    expect full to be four
    set text to net_arp_packet.build_arp({opcode: 1, sender_mac: "00:01:02:03:04:05", sender_ip: "192.168.0.2", target_mac: "00-00-00-00-00-00", target_ip: "192.168.0.1"})
    expect text to be four
end

test "parse_arp reads RARP opcodes and aliases"
    import net_arp_packet
    set wire to net_arp_packet.build_arp({opcode: 3, sha: [0, 1, 2, 3, 4, 5], spa: [10, 1, 2, 3], tha: [6, 7, 8, 9, 10, 11], tpa: [10, 1, 2, 4]})
    set arp to net_arp_packet.parse_arp(wire)
    expect arp.opcode to be 3
    expect arp.opcode_name to be "RARP_REQUEST"
    expect arp.is_rarp to be yes
    expect arp.is_request to be no
    expect arp.sha to be [0, 1, 2, 3, 4, 5]
    expect arp.spa to be [10, 1, 2, 3]
    expect arp.tha to be [6, 7, 8, 9, 10, 11]
    expect arp.tpa to be [10, 1, 2, 4]
end

test "build_ethernet and parse_ethernet round-trip an ARP frame"
    import net_arp_packet
    set destination to [255, 255, 255, 255, 255, 255]
    set source to [0, 26, 43, 60, 77, 94]
    set arp_wire to net_arp_packet.build_arp(1, [0, 26, 43, 60, 77, 94], [192, 168, 1, 10], [0, 0, 0, 0, 0, 0], [192, 168, 1, 1])
    set frame_wire to net_arp_packet.build_ethernet(destination, source, 2054, arp_wire)
    expect length(frame_wire) to be 42
    expect frame_wire[12] to be 8
    expect frame_wire[13] to be 6
    set frame to net_arp_packet.parse_ethernet(frame_wire)
    expect frame.destination_mac to be destination
    expect frame.src_mac to be source
    expect frame.ethertype to be 2054
    expect frame.ethertype_name to be "ARP"
    expect frame.is_arp to be yes
    expect frame.payload_length to be 28
    expect frame.padding_length to be 0
    expect frame.arp.opcode to be 1
    expect frame.arp.sender_ip to be [192, 168, 1, 10]
end

test "build_ethernet derives MACs and EtherType from an ARP record"
    import net_arp_packet
    set arp_record to {opcode: 1, sender_mac: [0, 1, 2, 3, 4, 5], sender_ip: [172, 16, 0, 2], target_mac: [255, 255, 255, 255, 255, 255], target_ip: [172, 16, 0, 1]}
    set frame_wire to net_arp_packet.build_ethernet({destination_mac: [255, 255, 255, 255, 255, 255], source_mac: [0, 1, 2, 3, 4, 5], payload: arp_record})
    set frame to net_arp_packet.parse_ethernet(frame_wire)
    expect frame.ethertype to be 2054
    expect frame.arp.sender_mac to be [0, 1, 2, 3, 4, 5]
    set auto_wire to net_arp_packet.build_ethernet(arp_record)
    set auto_frame to net_arp_packet.parse_ethernet(auto_wire)
    expect auto_frame.arp.target_ip to be [172, 16, 0, 1]
end

test "parse_ethernet separates Ethernet padding from the ARP packet"
    import net_arp_packet
    set arp_record to {opcode: 1, sender_mac: [0, 1, 2, 3, 4, 5], sender_ip: [192, 168, 1, 10], target_mac: [0, 0, 0, 0, 0, 0], target_ip: [192, 168, 1, 1]}
    set frame_wire to net_arp_packet.build_ethernet({destination_mac: [255, 255, 255, 255, 255, 255], source_mac: [0, 1, 2, 3, 4, 5], payload: arp_record, min_length: 60})
    expect length(frame_wire) to be 60
    set frame to net_arp_packet.parse_ethernet(frame_wire)
    expect frame.padding_length to be 18
    expect frame.has_padding to be yes
    expect length(frame.padding) to be 18
    expect frame.undersized to be no
    expect frame.arp.packet_length to be 28
    expect frame.arp.sender_ip to be [192, 168, 1, 10]
end

test "parse_arp accepts and reports trailing bytes"
    import net_arp_packet
    set wire to net_arp_packet.build_arp(1, [0, 1, 2, 3, 4, 5], [10, 0, 0, 2], [0, 0, 0, 0, 0, 0], [10, 0, 0, 1])
    set padded to push(wire, 0)
    set arp to net_arp_packet.parse_arp(padded)
    expect arp.padding_length to be 1
    expect arp.has_padding to be yes
    expect arp.padding to be [0]
end

test "parse_ethernet rejects frames shorter than the Ethernet header"
    import net_arp_packet
    set caught to no
    try
        set frame to net_arp_packet.parse_ethernet([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 8])
    catch error
        set caught to yes
    end
    expect caught to be yes
    set caught_empty to no
    try
        set empty to net_arp_packet.parse_ethernet([])
    catch empty_error
        set caught_empty to yes
    end
    expect caught_empty to be yes
end

test "parse_ethernet rejects truncated ARP payloads distinctly"
    import net_arp_packet
    set header to [255, 255, 255, 255, 255, 255, 0, 1, 2, 3, 4, 5, 8, 6]
    set caught_empty to no
    try
        set frame to net_arp_packet.parse_ethernet(header)
    catch empty_error
        set caught_empty to yes
    end
    expect caught_empty to be yes
    set short_payload to header
    set index to 0
    while index < 20
        set short_payload to push(short_payload, 0)
        set index to index + 1
    end
    set caught_short to no
    try
        set frame to net_arp_packet.parse_ethernet(short_payload)
    catch short_error
        set caught_short to yes
    end
    expect caught_short to be yes
end

test "parse_arp rejects truncated packets and zero address lengths"
    import net_arp_packet
    set caught_header to no
    try
        set arp to net_arp_packet.parse_arp([0, 1, 8, 0, 6, 4, 0])
    catch header_error
        set caught_header to yes
    end
    expect caught_header to be yes
    set caught_fields to no
    try
        set arp to net_arp_packet.parse_arp([0, 1, 8, 0, 6, 4, 0, 1, 0, 1, 2, 3, 4, 5, 10, 0, 0, 1, 0, 0])
    catch fields_error
        set caught_fields to yes
    end
    expect caught_fields to be yes
    set caught_hlen to no
    try
        set arp to net_arp_packet.parse_arp([0, 1, 8, 0, 0, 4, 0, 1, 10, 0, 0, 1, 10, 0, 0, 2])
    catch hlen_error
        set caught_hlen to yes
    end
    expect caught_hlen to be yes
    set caught_plen to no
    try
        set arp to net_arp_packet.parse_arp([0, 1, 8, 0, 6, 0, 0, 1, 0, 1, 2, 3, 4, 5, 0, 0, 0, 0, 0, 0])
    catch plen_error
        set caught_plen to yes
    end
    expect caught_plen to be yes
end

test "build_arp rejects unsupported hardware and protocol lengths"
    import net_arp_packet
    set caught_hlen to no
    try
        set wire to net_arp_packet.build_arp({hardware_length: 8, protocol_length: 4, opcode: 1, sender_mac: [0, 0, 0, 0, 0, 0], sender_ip: [0, 0, 0, 1], target_mac: [0, 0, 0, 0, 0, 0], target_ip: [0, 0, 0, 2]})
    catch hlen_error
        set caught_hlen to yes
    end
    expect caught_hlen to be yes
    set caught_plen to no
    try
        set wire to net_arp_packet.build_arp({hardware_length: 6, protocol_length: 16, opcode: 1, sender_mac: [0, 0, 0, 0, 0, 0], sender_ip: [0, 0, 0, 1], target_mac: [0, 0, 0, 0, 0, 0], target_ip: [0, 0, 0, 2]})
    catch plen_error
        set caught_plen to yes
    end
    expect caught_plen to be yes
    set caught_mac to no
    try
        set wire to net_arp_packet.build_arp({opcode: 1, sender_mac: [0, 1, 2], sender_ip: [0, 0, 0, 1], target_mac: [0, 0, 0, 0, 0, 0], target_ip: [0, 0, 0, 2]})
    catch mac_error
        set caught_mac to yes
    end
    expect caught_mac to be yes
end

test "is_gratuitous_arp detects matching sender and target IPv4"
    import net_arp_packet
    set gratuitous to {opcode: 1, sender_mac: [0, 1, 2, 3, 4, 5], sender_ip: [192, 168, 1, 50], target_mac: [0, 0, 0, 0, 0, 0], target_ip: [192, 168, 1, 50]}
    expect net_arp_packet.is_gratuitous_arp(gratuitous) to be yes
    set normal to {opcode: 1, sender_mac: [0, 1, 2, 3, 4, 5], sender_ip: [192, 168, 1, 10], target_mac: [0, 0, 0, 0, 0, 0], target_ip: [192, 168, 1, 1]}
    expect net_arp_packet.is_gratuitous_arp(normal) to be no
    set wire to net_arp_packet.build_arp(gratuitous)
    expect net_arp_packet.is_gratuitous_arp(wire) to be yes
    set frame_wire to net_arp_packet.build_ethernet({destination_mac: [255, 255, 255, 255, 255, 255], source_mac: [0, 1, 2, 3, 4, 5], payload: gratuitous})
    expect net_arp_packet.is_gratuitous_arp(frame_wire) to be yes
    expect net_arp_packet.is_gratuitous_arp([192, 168, 1, 50], [192, 168, 1, 50]) to be yes
    expect net_arp_packet.is_gratuitous_arp("192.168.1.50", "192.168.1.50") to be yes
    expect net_arp_packet.is_gratuitous_arp(nothing) to be no
end

test "checksum_valid understands ARP frames and IPv4 headers"
    import net_arp_packet
    set arp_wire to net_arp_packet.build_arp(1, [0, 1, 2, 3, 4, 5], [10, 0, 0, 2], [0, 0, 0, 0, 0, 0], [10, 0, 0, 1])
    expect net_arp_packet.checksum_valid(arp_wire) to be yes
    set frame_wire to net_arp_packet.build_ethernet([255, 255, 255, 255, 255, 255], [0, 1, 2, 3, 4, 5], 2054, arp_wire)
    expect net_arp_packet.checksum_valid(frame_wire) to be yes
    set short_frame to [255, 255, 255, 255, 255, 255, 0, 1, 2, 3, 4, 5, 8, 6, 0, 1, 8, 0, 6, 4]
    expect net_arp_packet.checksum_valid(short_frame) to be no
    set ipv4_header to [69, 0, 0, 60, 28, 70, 64, 0, 64, 6, 177, 230, 172, 16, 10, 99, 172, 16, 10, 12]
    set ipv4_frame to net_arp_packet.build_ethernet([0, 1, 2, 3, 4, 5], [6, 7, 8, 9, 10, 11], 2048, ipv4_header)
    expect net_arp_packet.checksum_valid(ipv4_frame) to be yes
    set corrupt to [69, 0, 0, 60, 28, 70, 64, 0, 64, 6, 177, 231, 172, 16, 10, 99, 172, 16, 10, 12]
    set corrupt_frame to net_arp_packet.build_ethernet([0, 1, 2, 3, 4, 5], [6, 7, 8, 9, 10, 11], 2048, corrupt)
    expect net_arp_packet.checksum_valid(corrupt_frame) to be no
end

test "formatting helpers render canonical MAC and IPv4 text"
    import net_arp_packet
    expect net_arp_packet.mac_to_text([0, 26, 43, 60, 77, 94]) to be "00:1a:2b:3c:4d:5e"
    expect net_arp_packet.mac_to_text("00-1A-2B-3C-4D-5E") to be "00:1a:2b:3c:4d:5e"
    expect net_arp_packet.ipv4_to_text([192, 168, 1, 1]) to be "192.168.1.1"
    expect net_arp_packet.ipv4_to_text("10.0.0.7") to be "10.0.0.7"
end

test "parse_ethernet parses non-ARP Ethernet II payloads without an ARP record"
    import net_arp_packet
    set frame_wire to net_arp_packet.build_ethernet([0, 1, 2, 3, 4, 5], [6, 7, 8, 9, 10, 11], 2048, [69, 0, 0, 20])
    set frame to net_arp_packet.parse_ethernet(frame_wire)
    expect frame.ethertype to be 2048
    expect frame.ethertype_name to be "IPv4"
    expect frame.is_arp to be no
    expect frame.payload to be [69, 0, 0, 20]
    expect frame.arp is nothing to be yes
end

test "build_arp accepts Scapy-style field aliases"
    import net_arp_packet
    set wire to net_arp_packet.build_arp({hwtype: 1, ptype: 2048, op: 1, hwsrc: [0, 1, 2, 3, 4, 5], psrc: [10, 0, 0, 2], hwdst: [255, 255, 255, 255, 255, 255], pdst: [10, 0, 0, 1]})
    set arp to net_arp_packet.parse_arp(wire)
    expect arp.op to be 1
    expect arp.hwsrc to be [0, 1, 2, 3, 4, 5]
    expect arp.psrc to be [10, 0, 0, 2]
    expect arp.hwdst to be [255, 255, 255, 255, 255, 255]
    expect arp.pdst to be [10, 0, 0, 1]
    expect arp.sender to be [0, 1, 2, 3, 4, 5]
    expect arp.target to be [255, 255, 255, 255, 255, 255]
end

test "parse_arp accepts a complete Ethernet ARP frame"
    import net_arp_packet
    set arp_wire to net_arp_packet.build_arp(1, [0, 1, 2, 3, 4, 5], [10, 0, 0, 2], [0, 0, 0, 0, 0, 0], [10, 0, 0, 1])
    set frame_wire to net_arp_packet.build_ethernet([255, 255, 255, 255, 255, 255], [0, 1, 2, 3, 4, 5], 2054, arp_wire)
    set arp to net_arp_packet.parse_arp(frame_wire)
    expect arp.sender_ip to be [10, 0, 0, 2]
    expect arp.target_ip to be [10, 0, 0, 1]
end
