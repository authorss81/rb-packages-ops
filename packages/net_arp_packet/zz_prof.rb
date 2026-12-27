import net_arp_packet
set mac_s to [0, 1, 2, 3, 8, 0]
set mac_t to [6, 7, 8, 9, 10, 11]
set same_ip to [10, 0, 0, 2]
set canonical to net_arp_packet.build_arp({opcode: 1, sender_mac: mac_s, sender_ip: same_ip, target_mac: mac_t, target_ip: same_ip})
set zero_text to ""
set remaining to 65507
set piece to "\u0000"
while remaining > 0
    if remaining % 2 is 1 then
        set zero_text to zero_text + piece
    end
    set remaining to math.floor(remaining / 2)
    if remaining > 0 then
        set piece to piece + piece
    end
end
set zeros to bytes.from_text(zero_text)
set big to chain(canonical, zeros)
set padded_record to {
    opcode: 1,
    sender_mac: mac_s,
    sender_ip: same_ip,
    target_mac: mac_t,
    target_ip: same_ip,
    raw: big,
    bytes: big,
    packet_length: 65535,
    padding: zeros,
    padding_length: 65507
}
print net_arp_packet.checksum_valid(padded_record)
