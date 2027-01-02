# web_html_escaper

Pure-Redblue context-aware HTML5, attribute, JavaScript, CSS, and URL escaper + tag-balance HTML sanitizer:
- HTML5 text & attribute escaping (`escape_html`, `escape_attr`, `escape_unquoted_attr`)
- Named (`&amp;`, `&lt;`, `&copy;`, `&mdash;`, etc.) and numeric (`&#123;`, `&#x7B;`) HTML entity decoder
- Inline JS & CSS string literal escaping (`escape_js_string`, `escape_css_string`)
- Percent-encoding (`encode_uri_component`, `decode_uri_component`, `encode_query_params`)
- Protocol-safe `href`/`src` filter blocking obfuscated `javascript:`, `vbscript:`, and `data:` URIs
- Allowlist HTML sanitizer with tag-balancing and dangerous element stripping
