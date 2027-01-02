# web_cache_vary

Pure-Redblue RFC 9111 HTTP `Cache-Control` + `Vary` secondary-key cache matcher and freshness engine:
- `Cache-Control` directive parser & formatter (`max-age`, `s-maxage`, `stale-while-revalidate`, `stale-if-error`, `no-cache`, `no-store`, `must-revalidate`, `proxy-revalidate`, `immutable`, `public`, `private`, `only-if-cached`, `max-stale`, `min-fresh`)
- `Vary` header parser, canonicalizer, wildcard `*` handling, and secondary-key matcher
- RFC 9111 §4.2.3 Age & Freshness lifetime calculator
- Vary-aware in-memory HTTP cache store with HIT / STALE_REVALIDATE / STALE_ERROR / MISS / BYPASS decisions
