# web_hmac_sha256_lite

Pure-Redblue cryptographic hashing and key derivation library:
- **SHA-256** (FIPS 180-4) implemented from scratch with 32-bit unsigned arithmetic
- **HMAC-SHA256** (RFC 2104 / RFC 4231) with arbitrary-length key normalization
- **HKDF-SHA256** (RFC 5869) `extract`, `expand`, and `derive`
- **Constant-time verification** (`constant_time_eq_bytes`, `constant_time_eq_hex`, `verify_hmac_hex`)
- Verified against official NIST FIPS 180-4, RFC 4231, and RFC 5869 test vectors
