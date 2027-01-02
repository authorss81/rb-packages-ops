# net_http2_frame

Pure-Redblue RFC 9113 HTTP/2 binary frame codec:
- 9-byte frame header encoder/decoder (24-bit length, 8-bit type, 8-bit flags, 1-bit R + 31-bit stream ID)
- All 10 HTTP/2 frame types (`DATA`, `HEADERS`, `PRIORITY`, `RST_STREAM`, `SETTINGS`, `PUSH_PROMISE`, `PING`, `GOAWAY`, `WINDOW_UPDATE`, `CONTINUATION`)
- RFC 9113 structural validation (stream ID rules, `SETTINGS` ACK length, `WINDOW_UPDATE` non-zero increment, `PADDED` length checks)
- Streaming multi-frame decoder (`decode_stream_frames`) and connection preface checker
