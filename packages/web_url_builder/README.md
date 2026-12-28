# web_url_builder

Pure Redblue RFC 3986 URL toolkit featuring:
- `parse` & `format_url` (scheme, userinfo, IPv4/IPv6/hostname, port, path, query, fragment)
- `normalize` (scheme/host case, default port stripping, dot-segment removal, percent-encoding normalization)
- `resolve` (RFC 3986 Section 5.2 relative reference resolution)
- `query_parse`, `query_stringify`, `query_get`, `query_get_all`, `query_set`, `query_append`, `query_remove`
- `validate_host`, `validate_port`, `origin`, `same_origin`, `percent_encode`, `percent_decode`
