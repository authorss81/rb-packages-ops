# web_json_rpc2

Pure-Redblue implementation of the JSON-RPC 2.0 specification:
- Request, notification, response, error, and batch parsing & validation
- Standard error codes (`-32700` to `-32603`, plus `-32000` to `-32099` server errors)
- Method registry, parameter schema validation, and request/batch dispatcher
- Outgoing/incoming request ID correlator with timeout tracking
