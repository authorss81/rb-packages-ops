# net_mqtt_packet

Pure-Redblue MQTT v3.1.1 and v5 binary packet codec.

## Features

- Remaining Length variable-byte integer (1-4 bytes) encoding and decoding with malformed varint rejection
- Fixed header flags, packet types (`CONNECT`, `CONNACK`, `PUBLISH`, `PUBACK`, `PUBREC`, `PUBREL`, `PUBCOMP`, `SUBSCRIBE`, `SUBACK`, `UNSUBSCRIBE`, `UNSUBACK`, `PINGREQ`, `PINGRESP`, `DISCONNECT`)
- MQTT v5 properties codec (byte, u16, u32, varint, UTF-8 string, user property pairs)
- QoS 0, 1, and 2 publish and acknowledgement flows
- Topic filter validation (`+` and `#` wildcards) and topic matching
- Packet validation, summary formatting, and hex dump utilities
