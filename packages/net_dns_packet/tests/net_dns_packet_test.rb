test "encodes a normal domain name"
    import net_dns_packet
    expect net_dns_packet.encode_qname("example.com") to be [7, 101, 120, 97, 109, 112, 108, 101, 3, 99, 111, 109, 0]
    expect net_dns_packet.encode_qname("www.example.com") to be [3, 119, 119, 119, 7, 101, 120, 97, 109, 112, 108, 101, 3, 99, 111, 109, 0]
end

test "encodes root and fully qualified names"
    import net_dns_packet
    expect net_dns_packet.encode_qname("") to be []
    expect net_dns_packet.encode_qname(".") to be [0]
    expect net_dns_packet.encode_qname("example.com.") to be net_dns_packet.encode_qname("example.com")
end

test "rejects malformed names before encoding"
    import net_dns_packet
    expect net_dns_packet.encode_qname("bad..example") to be []
    expect net_dns_packet.encode_qname("-bad.example") to be []
    expect net_dns_packet.encode_qname("bad-.example") to be []
    expect net_dns_packet.encode_qname("bad label.example") to be []
    expect net_dns_packet.encode_qname("éxample.com") to be []
    expect net_dns_packet.encode_qname("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.com") to be []
end

test "decodes a normal wire name"
    import net_dns_packet
    expect net_dns_packet.decode_qname([7, 101, 120, 97, 109, 112, 108, 101, 3, 99, 111, 109, 0]) to be "example.com"
    expect net_dns_packet.decode_qname([0]) to be ""
    expect net_dns_packet.decode_qname(net_dns_packet.encode_qname("www.example.com")) to be "www.example.com"
end

test "decodes compression pointers"
    import net_dns_packet
    set wire to [3, 119, 119, 119, 7, 101, 120, 97, 109, 112, 108, 101, 3, 99, 111, 109, 0, 3, 119, 119, 119, 192, 4]
    expect net_dns_packet.decode_qname(wire) to be "www.example.com"
    expect net_dns_packet.decode_qname(wire, 17) to be "www.example.com"
end

test "rejects malformed wire names"
    import net_dns_packet
    expect net_dns_packet.decode_qname([]) to be nothing
    expect net_dns_packet.decode_qname([64]) to be nothing
    expect net_dns_packet.decode_qname([3, 119]) to be nothing
    expect net_dns_packet.decode_qname([192]) to be nothing
    expect net_dns_packet.decode_qname([192, 0]) to be nothing
    expect net_dns_packet.decode_qname([0], 5) to be nothing
    expect net_dns_packet.decode_qname("not a list") to be nothing
end

test "validates domain names"
    import net_dns_packet
    expect net_dns_packet.validate_domain("example.com") to be yes
    expect net_dns_packet.validate_domain("example.com.") to be yes
    expect net_dns_packet.validate_domain("_sip._tcp.example.com") to be yes
    expect net_dns_packet.validate_domain("*.example.com") to be yes
    expect net_dns_packet.validate_domain("localhost") to be yes
    expect net_dns_packet.validate_domain("a-b.example") to be yes
    expect net_dns_packet.validate_domain(".") to be yes
    expect net_dns_packet.validate_domain("") to be no
    expect net_dns_packet.validate_domain("bad..example") to be no
    expect net_dns_packet.validate_domain("-bad.example") to be no
    expect net_dns_packet.validate_domain("bad-.example") to be no
    expect net_dns_packet.validate_domain("bad label.example") to be no
    expect net_dns_packet.validate_domain("éxample.com") to be no
    expect net_dns_packet.validate_domain(42) to be no
end

test "enforces DNS label length limits"
    import net_dns_packet
    expect net_dns_packet.validate_domain("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.com") to be yes
    expect net_dns_packet.validate_domain("aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa.com") to be no
end

test "maps record types to their names"
    import net_dns_packet
    expect net_dns_packet.record_type_name(1) to be "A"
    expect net_dns_packet.record_type_name(2) to be "NS"
    expect net_dns_packet.record_type_name(5) to be "CNAME"
    expect net_dns_packet.record_type_name(6) to be "SOA"
    expect net_dns_packet.record_type_name(12) to be "PTR"
    expect net_dns_packet.record_type_name(15) to be "MX"
    expect net_dns_packet.record_type_name(16) to be "TXT"
    expect net_dns_packet.record_type_name(28) to be "AAAA"
    expect net_dns_packet.record_type_name(33) to be "SRV"
    expect net_dns_packet.record_type_name(41) to be "OPT"
    expect net_dns_packet.record_type_name(255) to be "ANY"
    expect net_dns_packet.record_type_name(257) to be "CAA"
end

test "handles unknown and invalid record types"
    import net_dns_packet
    expect net_dns_packet.record_type_name(65000) to be "TYPE65000"
    expect net_dns_packet.record_type_name("aaaa") to be "AAAA"
    expect net_dns_packet.record_type_name("TYPE1234") to be "TYPE1234"
    expect net_dns_packet.record_type_name("bogus") to be ""
    expect net_dns_packet.record_type_name(65536) to be ""
    expect net_dns_packet.record_type_name(-1) to be ""
    expect net_dns_packet.record_type_name(1.5) to be ""
    expect net_dns_packet.record_type_name(nothing) to be ""
end

test "builds a DNS header from numeric fields"
    import net_dns_packet
    expect net_dns_packet.build_header(4660, 33152, 1, 0, 0, 0) to be [18, 52, 129, 128, 0, 1, 0, 0, 0, 0, 0, 0]
    expect net_dns_packet.build_header(1, 0, 0, 0, 0, 0) to be [0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    expect net_dns_packet.build_header(65535, 65535, 65535, 65535, 65535, 65535) to be [255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 255]
end

test "builds a DNS header from a record"
    import net_dns_packet
    expect net_dns_packet.build_header({id: 4660, flags: 33152, qdcount: 1}) to be [18, 52, 129, 128, 0, 1, 0, 0, 0, 0, 0, 0]
    expect net_dns_packet.build_header({id: 1, qr: yes, aa: yes, rd: yes, ra: yes}) to be [0, 1, 133, 128, 0, 0, 0, 0, 0, 0, 0, 0]
    expect net_dns_packet.build_header({id: 7, flags: {qr: 1, rd: 1}, qd: 2, an: 3, ns: 4, ar: 5}) to be [0, 7, 129, 0, 0, 2, 0, 3, 0, 4, 0, 5]
end

test "clamps invalid header fields"
    import net_dns_packet
    expect net_dns_packet.build_header(1, 70000, 65536, -1, 2.5, nothing) to be [0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
end
