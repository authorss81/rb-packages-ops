# data_varint_zigzag

LEB128, Protobuf ZigZag, and PrefixVarint codecs with stream framing in pure Redblue.

## Features

- **ULEB128**: `encode_uleb128`, `decode_uleb128`, `encoded_size_uleb128` for non-negative integers up to $2^{53}-1$.
- **SLEB128**: `encode_sleb128`, `decode_sleb128` with two's-complement sign extension.
- **Protobuf ZigZag**: `zigzag_encode`, `zigzag_decode`, `encode_zigzag_varint`, `decode_zigzag_varint`, `encoded_size_zigzag`.
- **PrefixVarint**: `encode_prefix_varint`, `decode_prefix_varint` (1–8 byte self-delimiting leading-ones length tag).
- **Stream & Batch Framing**: `encode_varint_stream`, `decode_varint_stream`, `encode_length_delimited`, `decode_length_delimited`, `encode_framed_batch`, `decode_framed_batch`.
- **Bounds & Integrity Checks**: Offset validation, truncated-stream detection, overlong/overflow protection, and `max_items` caps.
