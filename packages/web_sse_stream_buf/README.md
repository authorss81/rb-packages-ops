# web_sse_stream_buf

Pure Redblue WHATWG Server-Sent Events (SSE) incremental chunked parser & serializer featuring:
- Incremental chunked line & CRLF/CR/LF state machine (`parser_create`, `parser_feed`, `parser_flush`, `parse_all`)
- Multi-line `data:`, `event:`, `id:` (persistent `Last-Event-ID`), `retry:` (ASCII-digit validated), and `: comment` handling
- Reconnect helpers (`parser_reconnect_headers`, `build_reconnect_request`, `backoff_next_delay`)
- Spec-compliant serializer (`serialize_event`, `serialize_comment`, `serialize_retry`, `serialize_batch`)
