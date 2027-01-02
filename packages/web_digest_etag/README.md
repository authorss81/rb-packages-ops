# web_digest_etag

Pure Redblue RFC 9110 ETag & Conditional Request engine featuring:
- Strong & weak ETag generation (`generate_strong_etag`, `generate_weak_etag`, `generate_stat_etag`)
- RFC 9110 `parse_etag`, `format_etag`, `parse_etag_list`, `strong_compare`, `weak_compare`
- RFC 9110 HTTP-date parser & formatter (`parse_http_date`, `format_http_date`)
- Full RFC 9110 Section 13.2.2 conditional request evaluator (`evaluate_preconditions` -> `200` / `304` / `412`)
