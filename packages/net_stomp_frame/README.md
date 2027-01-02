# net_stomp_frame

Pure-Redblue STOMP 1.2 messaging protocol frame parser and builder:
- Full client & server frame builders (`CONNECT`, `STOMP`, `SEND`, `SUBSCRIBE`, `UNSUBSCRIBE`, `ACK`, `NACK`, `BEGIN`, `COMMIT`, `ABORT`, `DISCONNECT`, `CONNECTED`, `MESSAGE`, `RECEIPT`, `ERROR`)
- STOMP 1.2 header value escaping/unescaping (`\r`, `\n`, `\c`, `\\`) with invalid escape rejection
- First-header-wins duplicate header semantics per STOMP 1.2 §2.2
- Exact byte-stream parser (`parse_frame_bytes`, `parse_frames_stream`) with `content-length`, NUL terminator `0x00`, and heart-beat EOL skipping
- Heart-beat negotiation (`negotiate_heartbeat`)
