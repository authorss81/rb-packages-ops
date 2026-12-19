// crypto_base_codec - pure Redblue RFC 4648 base codecs.
//
// Public functions:
//   encode_b64url / decode_b64url   URL-safe base64, unpadded by default
//   encode_b64 / decode_b64         standard base64
//   encode_b32 / decode_b32         standard base32
//   encode_b32hex / decode_b32hex   base32hex
//   encode_hex / decode_hex         lowercase hexadecimal
//   is_valid_hex and matching validators for the base codecs
//
// Encoders accept text (UTF-8 bytes) or a list of byte values from 0 to 255.
// Decoders accept padded and unpadded input where the RFC allows it. Invalid
// input raises a catchable runtime error.
//
// Decoders return bytes by default for a deterministic result type. Pass
// "text" to require UTF-8 text, or "auto" for the legacy content-dependent
// behavior (text when valid UTF-8, otherwise bytes). Strict canonical mode is
// available through the optional trailing argument (yes, "strict", "canonical",
// or {strict: yes}) or by adding "canonical"/"strict" to a comma-separated
// mode such as "bytes,canonical" or "text,strict". Strict mode requires the
// canonical padded/unpadded form of the codec and canonical letter case.
// Validators are validation-only and do not allocate decoded output; they
// accept the same optional strict flag.
//
// The alphabets, padding rules, and canonical test vectors follow RFC 4648.
// The encoder and decoder shapes are modeled on Go encoding/base64 and
// encoding/base32 (BSD-3-Clause), Python base64 (PSF-2.0), and the Rust
// base64 crate (MIT/Apache-2.0). The implementation is original pure Redblue.
module crypto_base_codec
    set _cbc_hex_digits to "0123456789abcdef"
    set _cbc_b64url_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
    set _cbc_b64_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    set _cbc_b32_alphabet to "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
    set _cbc_b32hex_alphabet to "0123456789ABCDEFGHIJKLMNOPQRSTUV"
    set _cbc_pow2_table to [1, 2, 4, 8, 16, 32, 64, 128, 256]
    // Anchored ASCII-only structural patterns back the fast validator path.
    // The explicit classes reject non-ASCII lookalikes and newlines, and the
    // padding tail class keeps '=' only at the end.
    set _cbc_pat_b64 to "\\A[A-Za-z0-9+/]*={0,}\\z"
    set _cbc_pat_b64url to "\\A[A-Za-z0-9_-]*={0,}\\z"
    set _cbc_pat_b32 to "\\A[A-Za-z2-7]*={0,}\\z"
    set _cbc_pat_b32_strict to "\\A[A-Z2-7]*={0,}\\z"
    set _cbc_pat_b32hex to "\\A[0-9A-Va-v]*={0,}\\z"
    set _cbc_pat_b32hex_strict to "\\A[0-9A-V]*={0,}\\z"
    set _cbc_pat_hex to "\\A[0-9A-Fa-f]*\\z"
    set _cbc_pat_hex_strict to "\\A[0-9a-f]*\\z"
    // Lazy lookup tables for fast chunked encoders.
    set _cbc_b64url_pairs to nothing
    set _cbc_b64_pairs to nothing
    set _cbc_b32_pairs to nothing
    set _cbc_b32hex_pairs to nothing
    set _cbc_hex_lower_pairs to nothing
    set _cbc_hex_upper_pairs to nothing
    // Lazy single-character tables for the map-based encoders.
    set _cbc_b64url_chars to nothing
    set _cbc_b64_chars to nothing
    set _cbc_b32_chars to nothing
    set _cbc_b32hex_chars to nothing

    set _cbc_b64_valid_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_b64url_valid_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_b32_valid_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_b32hex_valid_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_hex_valid_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_pad_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_lower_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1,
        1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_upper_hex_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_no_case_mask to [
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    ]
    set _cbc_default_max_encode_bytes to 1000000
    set _cbc_default_max_encoded_b64 to 1333336
    set _cbc_default_max_encoded_b32 to 1600000
    set _cbc_default_max_encoded_hex to 2000000
    set _cbc_default_max_encoded to 2000000
    set _cbc_default_max_decoded to 1000000
    set _cbc_default_chunk_size to 500000
    set _cbc_default_preflight_chunk_size to 4096
    set _cbc_default_max_option_length to 64
    set _cbc_default_max_option_depth to 8
    // Hard upper bounds keep configured limits within exact integer precision
    // and prevent absurd resource ceilings or recursion-depth exhaustion.
    set _cbc_max_safe_integer to 9007199254740991
    set _cbc_hard_max_encode_bytes to 100000000
    set _cbc_hard_max_encoded to 200000000
    set _cbc_hard_max_decoded to 100000000
    set _cbc_hard_max_chunk_size to 10000000
    set _cbc_hard_max_preflight_chunk_size to 1000000
    set _cbc_hard_max_option_length to 4096
    set _cbc_hard_max_option_depth to 32
    set _cbc_max_encode_bytes to _cbc_default_max_encode_bytes
    set _cbc_max_encoded_b64 to _cbc_default_max_encoded_b64
    set _cbc_max_encoded_b32 to _cbc_default_max_encoded_b32
    set _cbc_max_encoded_hex to _cbc_default_max_encoded_hex
    set _cbc_max_encoded to _cbc_default_max_encoded
    set _cbc_max_decoded to _cbc_default_max_decoded
    set _cbc_chunk_size to _cbc_default_chunk_size
    set _cbc_preflight_chunk_size to _cbc_default_preflight_chunk_size
    set _cbc_max_option_length to _cbc_default_max_option_length
    // Explicit scope stack keeps nested scoped-limit calls intact even though
    // Redblue module function locals are shared across call frames.
    set _cbc_limit_scope_stack to collections.deque([])
    set _cbc_max_option_depth to _cbc_default_max_option_depth
    to _cbc_fail(reason)
        // Keep the diagnostic in uncaught runtime logs through the assertion
        // path, then retain the language's own empty-list failure as a
        // fail-closed fallback if assertions are disabled by configuration.
        assert(no, "crypto_base_codec: " + reason)
        set cbc_fail_impossible to [][0]
        give back cbc_fail_impossible
    end
    to _cbc_is_positive_integer(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if value < 1 then
            give back no
        end
        if value > _cbc_max_safe_integer then
            give back no
        end
        give back yes
    end
    to _cbc_limit_key_ok(key)
        if key is "max_encode_bytes" then give back yes end
        if key is "max_encoded_b64" then give back yes end
        if key is "max_encoded_b32" then give back yes end
        if key is "max_encoded_hex" then give back yes end
        if key is "max_encoded" then give back yes end
        if key is "max_decoded" then give back yes end
        if key is "chunk_size" then give back yes end
        if key is "preflight_chunk_size" then give back yes end
        if key is "max_option_length" then give back yes end
        if key is "max_option_depth" then give back yes end
        give back no
    end
    to _cbc_limit_upper_bound(key)
        if key is "max_encode_bytes" then give back _cbc_hard_max_encode_bytes end
        if key is "max_encoded_b64" then give back _cbc_hard_max_encoded end
        if key is "max_encoded_b32" then give back _cbc_hard_max_encoded end
        if key is "max_encoded_hex" then give back _cbc_hard_max_encoded end
        if key is "max_encoded" then give back _cbc_hard_max_encoded end
        if key is "max_decoded" then give back _cbc_hard_max_decoded end
        if key is "chunk_size" then give back _cbc_hard_max_chunk_size end
        if key is "preflight_chunk_size" then give back _cbc_hard_max_preflight_chunk_size end
        if key is "max_option_length" then give back _cbc_hard_max_option_length end
        if key is "max_option_depth" then give back _cbc_hard_max_option_depth end
        give back 0
    end
    to _cbc_check_limits(options)
        if not is_record(options) then
            _cbc_fail("limits must be a record")
        end
        for each cbc_cl_key in keys(options)
            if not is_text(cbc_cl_key) then
                _cbc_fail("limit option names must be text")
            end
            if _cbc_limit_key_ok(cbc_cl_key) is no then
                _cbc_fail("unknown limit option")
            end
            set cbc_cl_value to collections.field(options, cbc_cl_key)
            if _cbc_is_positive_integer(cbc_cl_value) is no then
                _cbc_fail("limit option values must be positive whole numbers")
            end
            if cbc_cl_value > _cbc_limit_upper_bound(cbc_cl_key) then
                _cbc_fail("limit option values must be positive whole numbers within supported bounds")
            end
        end
    end
    to _cbc_effective_max_encoded(per_codec_limit)
        if _cbc_max_encoded < per_codec_limit then
            give back _cbc_max_encoded
        end
        give back per_codec_limit
    end
    to get_limits()
        give back {max_encode_bytes: _cbc_max_encode_bytes, max_encoded_b64: _cbc_max_encoded_b64, max_encoded_b32: _cbc_max_encoded_b32, max_encoded_hex: _cbc_max_encoded_hex, max_encoded: _cbc_max_encoded, max_decoded: _cbc_max_decoded, chunk_size: _cbc_chunk_size, preflight_chunk_size: _cbc_preflight_chunk_size, max_option_length: _cbc_max_option_length, max_option_depth: _cbc_max_option_depth}
    end
    to set_limits(options)
        _cbc_check_limits(options)
        // Normalize the complete next policy into locals first, then commit it
        // together. This makes validation failures side-effect free and makes
        // combined keys such as max_encoded_b64 plus max_encoded deterministic
        // regardless of record key iteration order.
        set cbc_sl_max_encode_bytes to _cbc_max_encode_bytes
        set cbc_sl_max_encoded_b64 to _cbc_max_encoded_b64
        set cbc_sl_max_encoded_b32 to _cbc_max_encoded_b32
        set cbc_sl_max_encoded_hex to _cbc_max_encoded_hex
        set cbc_sl_max_encoded to _cbc_max_encoded
        set cbc_sl_max_decoded to _cbc_max_decoded
        set cbc_sl_chunk_size to _cbc_chunk_size
        set cbc_sl_preflight_chunk_size to _cbc_preflight_chunk_size
        set cbc_sl_max_option_length to _cbc_max_option_length
        set cbc_sl_max_option_depth to _cbc_max_option_depth
        for each cbc_sl_key in keys(options)
            set cbc_sl_value to collections.field(options, cbc_sl_key)
            if cbc_sl_key is "max_encode_bytes" then
                set cbc_sl_max_encode_bytes to cbc_sl_value
            else if cbc_sl_key is "max_encoded_b64" then
                set cbc_sl_max_encoded_b64 to cbc_sl_value
            else if cbc_sl_key is "max_encoded_b32" then
                set cbc_sl_max_encoded_b32 to cbc_sl_value
            else if cbc_sl_key is "max_encoded_hex" then
                set cbc_sl_max_encoded_hex to cbc_sl_value
            else if cbc_sl_key is "max_encoded" then
                set cbc_sl_max_encoded to cbc_sl_value
            else if cbc_sl_key is "max_decoded" then
                set cbc_sl_max_decoded to cbc_sl_value
            else if cbc_sl_key is "chunk_size" then
                set cbc_sl_chunk_size to cbc_sl_value
            else if cbc_sl_key is "preflight_chunk_size" then
                set cbc_sl_preflight_chunk_size to cbc_sl_value
            else if cbc_sl_key is "max_option_length" then
                set cbc_sl_max_option_length to cbc_sl_value
            else if cbc_sl_key is "max_option_depth" then
                set cbc_sl_max_option_depth to cbc_sl_value
            end
        end
        set _cbc_max_encode_bytes to cbc_sl_max_encode_bytes
        set _cbc_max_encoded_b64 to cbc_sl_max_encoded_b64
        set _cbc_max_encoded_b32 to cbc_sl_max_encoded_b32
        set _cbc_max_encoded_hex to cbc_sl_max_encoded_hex
        set _cbc_max_encoded to cbc_sl_max_encoded
        set _cbc_max_decoded to cbc_sl_max_decoded
        set _cbc_chunk_size to cbc_sl_chunk_size
        set _cbc_preflight_chunk_size to cbc_sl_preflight_chunk_size
        set _cbc_max_option_length to cbc_sl_max_option_length
        set _cbc_max_option_depth to cbc_sl_max_option_depth
        give back get_limits()
    end
    to reset_limits()
        set _cbc_max_encode_bytes to _cbc_default_max_encode_bytes
        set _cbc_max_encoded_b64 to _cbc_default_max_encoded_b64
        set _cbc_max_encoded_b32 to _cbc_default_max_encoded_b32
        set _cbc_max_encoded_hex to _cbc_default_max_encoded_hex
        set _cbc_max_encoded to _cbc_default_max_encoded
        set _cbc_max_decoded to _cbc_default_max_decoded
        set _cbc_chunk_size to _cbc_default_chunk_size
        set _cbc_preflight_chunk_size to _cbc_default_preflight_chunk_size
        set _cbc_max_option_length to _cbc_default_max_option_length
        set _cbc_max_option_depth to _cbc_default_max_option_depth
        give back get_limits()
    end
    to with_limits(options, action)
        // Scoped process policy: apply the requested limits for the duration of
        // action and always restore the exact previous snapshot, including when
        // action raises. Nested scopes restore inner-to-outer deterministically
        // through an explicit stack. Validation happens in set_limits before any
        // state changes, so a bad options record leaves the policy untouched and
        // never pushes a stale snapshot.
        set cbc_wl_previous to get_limits()
        set cbc_wl_applied to set_limits(options)
        set _cbc_limit_scope_stack to collections.push_right(_cbc_limit_scope_stack, cbc_wl_previous)
        set cbc_wl_result to nothing
        try
            set cbc_wl_result to action()
        finally
            set cbc_wl_popped to collections.pop_right(_cbc_limit_scope_stack)
            set _cbc_limit_scope_stack to cbc_wl_popped.deque
            set cbc_wl_restored to set_limits(cbc_wl_popped.value)
        end
        give back cbc_wl_result
    end
    to scoped_limits(options, action)
        give back with_limits(options, action)
    end
    to _cbc_utf8_bytes_within(value, limit)
        set cbc_uw_chars to length(value)
        set cbc_uw_offset to 0
        set cbc_uw_total to 0
        while cbc_uw_offset < cbc_uw_chars
            set cbc_uw_take to _cbc_preflight_chunk_size
            if cbc_uw_offset + cbc_uw_take > cbc_uw_chars then
                set cbc_uw_take to cbc_uw_chars - cbc_uw_offset
            end
            set cbc_uw_piece to text.slice(value, cbc_uw_offset, cbc_uw_take)
            set cbc_uw_ok to yes
            try
                set cbc_uw_codes to bytes.from_text(cbc_uw_piece)
            catch cbc_uw_problem
                set cbc_uw_ok to no
            end
            if cbc_uw_ok is no then
                give back no
            end
            set cbc_uw_total to cbc_uw_total + length(cbc_uw_codes)
            if cbc_uw_total > limit then
                give back no
            end
            set cbc_uw_offset to cbc_uw_offset + cbc_uw_take
        end
        give back yes
    end
    to _cbc_fixed_utf8_within(value, limit)
        // Fixed-work UTF-8 byte budget check: scan every chunk without early
        // exit so content position does not change the work pattern.
        set cbc_fu_chars to length(value)
        set cbc_fu_offset to 0
        set cbc_fu_total to 0
        set cbc_fu_ok to yes
        while cbc_fu_offset < cbc_fu_chars
            set cbc_fu_take to _cbc_preflight_chunk_size
            if cbc_fu_offset + cbc_fu_take > cbc_fu_chars then
                set cbc_fu_take to cbc_fu_chars - cbc_fu_offset
            end
            set cbc_fu_piece to text.slice(value, cbc_fu_offset, cbc_fu_take)
            try
                set cbc_fu_codes to bytes.from_text(cbc_fu_piece)
                set cbc_fu_total to cbc_fu_total + length(cbc_fu_codes)
            catch cbc_fu_problem
                set cbc_fu_ok to no
            end
            set cbc_fu_offset to cbc_fu_offset + cbc_fu_take
        end
        if cbc_fu_total > limit then
            set cbc_fu_ok to no
        end
        give back cbc_fu_ok
    end
    to _cbc_check_utf8_bytes(value, limit, label)
        if _cbc_utf8_bytes_within(value, limit) is no then
            _cbc_fail(label + " must be at most " + to_text(limit) + " bytes")
        end
    end
    to _cbc_trim_ascii_spaces(value)
        set cbc_tas_start to 0
        set cbc_tas_end to length(value)
        while cbc_tas_start < cbc_tas_end
            if text.slice(value, cbc_tas_start, 1) is not " " then
                break
            end
            set cbc_tas_start to cbc_tas_start + 1
        end
        while cbc_tas_end > cbc_tas_start
            if text.slice(value, cbc_tas_end - 1, 1) is not " " then
                break
            end
            set cbc_tas_end to cbc_tas_end - 1
        end
        give back text.slice(value, cbc_tas_start, cbc_tas_end - cbc_tas_start)
    end
    to _cbc_pow2(exponent)
        give back _cbc_pow2_table[exponent]
    end
    to _cbc_flag_number(flag)
        // Convert a public option/configuration flag to an arithmetic mask.
        // This depends only on static codec policy, never on input content.
        if flag is yes then
            give back 1
        end
        give back 0
    end
    to _cbc_char_offset(codes, byte_index)
        // Decode diagnostics report character (Unicode scalar) offsets, not
        // raw UTF-8 byte offsets. Count leading bytes before byte_index so
        // multibyte characters keep ASCII and non-ASCII positions aligned.
        set cbc_co_count to 0
        set cbc_co_limit to byte_index
        if cbc_co_limit > length(codes) then
            set cbc_co_limit to length(codes)
        end
        set cbc_co_index to 0
        while cbc_co_index < cbc_co_limit
            set cbc_co_byte to codes[cbc_co_index]
            set cbc_co_cont to 0
            if cbc_co_byte >= 128 and cbc_co_byte <= 191 then
                set cbc_co_cont to 1
            end
            set cbc_co_count to cbc_co_count + 1 - cbc_co_cont
            set cbc_co_index to cbc_co_index + 1
        end
        // A continuation byte belongs to the character that started before it.
        if byte_index < length(codes) then
            set cbc_co_target to codes[byte_index]
            if cbc_co_target >= 128 and cbc_co_target <= 191 then
                set cbc_co_count to cbc_co_count - 1
            end
        end
        give back cbc_co_count
    end
    to _cbc_is_byte(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        if value is not math.floor(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end
    to _cbc_bytes(data, label)
        if is_text(data) then
            if length(data) > _cbc_max_encode_bytes then
                _cbc_fail(label + " must be at most " + to_text(_cbc_max_encode_bytes) + " bytes")
            end
            _cbc_check_utf8_bytes(data, _cbc_max_encode_bytes, label)
            set cbc_b_text to bytes.from_text(data)
            give back cbc_b_text
        end
        if not is_list(data) then
            _cbc_fail(label + " must be text or a list of byte values")
        end
        if length(data) > _cbc_max_encode_bytes then
            _cbc_fail(label + " must be at most " + to_text(_cbc_max_encode_bytes) + " bytes")
        end
        set cbc_b_copy to []
        set cbc_b_index to 0
        while cbc_b_index < length(data)
            if not _cbc_is_byte(data[cbc_b_index]) then
                _cbc_fail("byte at index " + to_text(cbc_b_index) + " must be a whole number from 0 to 255")
            end
            append("cbc_b_copy", data[cbc_b_index])
            set cbc_b_index to cbc_b_index + 1
        end
        give back cbc_b_copy
    end
    to _cbc_constant_compare(left, right)
        set cbc_cc_left_length to length(left)
        set cbc_cc_right_length to length(right)
        set cbc_cc_length_delta to cbc_cc_left_length - cbc_cc_right_length
        set cbc_cc_difference to cbc_cc_length_delta * cbc_cc_length_delta
        set cbc_cc_longest to cbc_cc_left_length
        if cbc_cc_right_length > cbc_cc_longest then
            set cbc_cc_longest to cbc_cc_right_length
        end
        set cbc_cc_index to 0
        while cbc_cc_index < cbc_cc_longest
            set cbc_cc_a to 0
            set cbc_cc_b to 0
            if cbc_cc_index < cbc_cc_left_length then
                set cbc_cc_a to left[cbc_cc_index]
            end
            if cbc_cc_index < cbc_cc_right_length then
                set cbc_cc_b to right[cbc_cc_index]
            end
            set cbc_cc_delta to cbc_cc_a - cbc_cc_b
            set cbc_cc_difference to cbc_cc_difference + cbc_cc_delta * cbc_cc_delta
            set cbc_cc_index to cbc_cc_index + 1
        end
        if cbc_cc_difference is 0 then
            give back yes
        end
        give back no
    end
    to constant_time_eq(first, second)
        set cbc_cte_first to _cbc_bytes(first, "comparison input")
        set cbc_cte_second to _cbc_bytes(second, "comparison input")
        give back _cbc_constant_compare(cbc_cte_first, cbc_cte_second)
    end
    to _cbc_text(value, label, max_encoded)
        if not is_text(value) then
            _cbc_fail(label + " must be text")
        end
        if length(value) > max_encoded then
            _cbc_fail(label + " must be at most " + to_text(max_encoded) + " characters")
        end
        _cbc_check_utf8_bytes(value, max_encoded, label)
        give back value
    end
    to _cbc_strict_flag(value)
        give back _cbc_strict_flag_depth(value, 0)
    end
    to _cbc_options_present(value)
        // An empty record means "no options supplied". Only a non-empty record
        // (or any scalar flag) is treated as an explicit strict option. This
        // keeps {} from colliding with a "strict" output mode.
        if value is nothing then
            give back no
        end
        if is_record(value) then
            if length(keys(value)) is 0 then
                give back no
            end
            give back yes
        end
        give back yes
    end
    to _cbc_strict_flag_depth(value, depth)
        // Module function locals are shared across call frames, so recursion
        // would let a child record overwrite the parent's in-flight seen/value
        // state and silently downgrade conflicting options. Parse iteratively
        // with explicit task/result stacks instead: every frame owns its own
        // record task, making conflicts deterministic and key-order independent.
        set cbc_sfd_stack to collections.deque([{kind: "visit", value: value, depth: depth}])
        set cbc_sfd_results to collections.deque()
        while length(cbc_sfd_stack) is greater than 0
            set cbc_sfd_popped to collections.pop_right(cbc_sfd_stack)
            set cbc_sfd_task to cbc_sfd_popped.value
            set cbc_sfd_stack to cbc_sfd_popped.deque
            if cbc_sfd_task.kind is "visit" then
                set cbc_sfd_value to cbc_sfd_task.value
                if cbc_sfd_value is nothing then
                    set cbc_sfd_results to collections.push_right(cbc_sfd_results, no)
                else if cbc_sfd_value is yes then
                    set cbc_sfd_results to collections.push_right(cbc_sfd_results, yes)
                else if cbc_sfd_value is no then
                    set cbc_sfd_results to collections.push_right(cbc_sfd_results, no)
                else if is_record(cbc_sfd_value) then
                    if cbc_sfd_task.depth >= _cbc_max_option_depth then
                        _cbc_fail("strict option record nesting exceeds " + to_text(_cbc_max_option_depth) + " levels")
                    end
                    set cbc_sfd_names to keys(cbc_sfd_value)
                    set cbc_sfd_stack to collections.push_right(cbc_sfd_stack, {kind: "record", names: cbc_sfd_names, count: length(cbc_sfd_names)})
                    set cbc_sfd_index to length(cbc_sfd_names) - 1
                    while cbc_sfd_index is greater than or equal to 0
                        set cbc_sfd_key to cbc_sfd_names[cbc_sfd_index]
                        if not is_text(cbc_sfd_key) then
                            _cbc_fail("strict option record keys must be text")
                        end
                        if cbc_sfd_key is not "strict" and cbc_sfd_key is not "canonical" then
                            _cbc_fail("unknown strict option")
                        end
                        set cbc_sfd_stack to collections.push_right(cbc_sfd_stack, {kind: "visit", value: collections.field(cbc_sfd_value, cbc_sfd_key), depth: cbc_sfd_task.depth + 1})
                        set cbc_sfd_index to cbc_sfd_index - 1
                    end
                else if not is_text(cbc_sfd_value) then
                    _cbc_fail("strict option must be yes, no, strict, or canonical")
                else if length(cbc_sfd_value) > _cbc_max_option_length then
                    _cbc_fail("strict option must be yes, no, strict, or canonical")
                else
                    set cbc_sfd_text to text.lowercase(_cbc_trim_ascii_spaces(cbc_sfd_value))
                    if cbc_sfd_text is "yes" or cbc_sfd_text is "true" or cbc_sfd_text is "on" or cbc_sfd_text is "strict" or cbc_sfd_text is "canonical" then
                        set cbc_sfd_results to collections.push_right(cbc_sfd_results, yes)
                    else if cbc_sfd_text is "no" or cbc_sfd_text is "false" or cbc_sfd_text is "off" or cbc_sfd_text is "lenient" or cbc_sfd_text is "auto" or cbc_sfd_text is "default" then
                        set cbc_sfd_results to collections.push_right(cbc_sfd_results, no)
                    else
                        _cbc_fail("unknown strict option")
                    end
                end
            else
                set cbc_sfd_collected to []
                set cbc_sfd_index to 0
                while cbc_sfd_index is less than cbc_sfd_task.count
                    set cbc_sfd_result_popped to collections.pop_right(cbc_sfd_results)
                    append("cbc_sfd_collected", cbc_sfd_result_popped.value)
                    set cbc_sfd_results to cbc_sfd_result_popped.deque
                    set cbc_sfd_index to cbc_sfd_index + 1
                end
                set cbc_sfd_seen_strict to no
                set cbc_sfd_strict to no
                set cbc_sfd_seen_canonical to no
                set cbc_sfd_canonical to no
                set cbc_sfd_index to 0
                while cbc_sfd_index is less than cbc_sfd_task.count
                    set cbc_sfd_key to cbc_sfd_task.names[cbc_sfd_task.count - 1 - cbc_sfd_index]
                    set cbc_sfd_child to cbc_sfd_collected[cbc_sfd_index]
                    if cbc_sfd_key is "strict" then
                        set cbc_sfd_seen_strict to yes
                        set cbc_sfd_strict to cbc_sfd_child
                    else
                        set cbc_sfd_seen_canonical to yes
                        set cbc_sfd_canonical to cbc_sfd_child
                    end
                    set cbc_sfd_index to cbc_sfd_index + 1
                end
                if cbc_sfd_seen_strict is yes and cbc_sfd_seen_canonical is yes then
                    if cbc_sfd_strict is not cbc_sfd_canonical then
                        _cbc_fail("conflicting strict and canonical options")
                    end
                    set cbc_sfd_results to collections.push_right(cbc_sfd_results, cbc_sfd_strict)
                else if cbc_sfd_seen_strict is yes then
                    set cbc_sfd_results to collections.push_right(cbc_sfd_results, cbc_sfd_strict)
                else if cbc_sfd_seen_canonical is yes then
                    set cbc_sfd_results to collections.push_right(cbc_sfd_results, cbc_sfd_canonical)
                else
                    set cbc_sfd_results to collections.push_right(cbc_sfd_results, no)
                end
            end
        end
        set cbc_sfd_final to collections.pop_right(cbc_sfd_results)
        give back cbc_sfd_final.value
    end
    to _cbc_mode(mode, options)
        set cbc_m_strict to _cbc_strict_flag(options)
        set cbc_m_options_present to _cbc_options_present(options)
        if mode is nothing then
            give back ["bytes", cbc_m_strict]
        end
        if not is_text(mode) then
            _cbc_fail("output mode must be text or bytes")
        end
        if length(mode) > _cbc_max_option_length then
            _cbc_fail("output mode must be text or bytes")
        end
        set cbc_m_text to text.lowercase(_cbc_trim_ascii_spaces(mode))
        if cbc_m_text is "" then
            _cbc_fail("output mode must be text or bytes")
        end
        set cbc_m_kind to ""
        set cbc_m_found_mode to no
        set cbc_m_seen_modifier to no
        set cbc_m_modifier to no
        for each cbc_m_token in text.split(cbc_m_text, ",")
            set cbc_m_part to _cbc_trim_ascii_spaces(cbc_m_token)
            if cbc_m_part is "" then
                _cbc_fail("output mode must be text or bytes")
            end
            if cbc_m_part is "strict" or cbc_m_part is "canonical" then
                if cbc_m_seen_modifier is yes then
                    _cbc_fail("conflicting strict options in output mode")
                end
                set cbc_m_seen_modifier to yes
                set cbc_m_modifier to yes
            else if cbc_m_part is "lenient" then
                if cbc_m_seen_modifier is yes then
                    _cbc_fail("conflicting strict options in output mode")
                end
                set cbc_m_seen_modifier to yes
                set cbc_m_modifier to no
            else if cbc_m_part is "bytes" or cbc_m_part is "byte" or cbc_m_part is "list" then
                if cbc_m_found_mode is yes then
                    _cbc_fail("output mode must be text or bytes")
                end
                set cbc_m_kind to "bytes"
                set cbc_m_found_mode to yes
            else if cbc_m_part is "text" or cbc_m_part is "string" then
                if cbc_m_found_mode is yes then
                    _cbc_fail("output mode must be text or bytes")
                end
                set cbc_m_kind to "text"
                set cbc_m_found_mode to yes
            else if cbc_m_part is "auto" then
                if cbc_m_found_mode is yes then
                    _cbc_fail("output mode must be text or bytes")
                end
                set cbc_m_kind to "auto"
                set cbc_m_found_mode to yes
            else
                _cbc_fail("output mode must be text or bytes")
            end
        end
        if cbc_m_found_mode is no then
            set cbc_m_kind to "bytes"
        end
        if cbc_m_seen_modifier is yes then
            if cbc_m_options_present is yes and cbc_m_modifier is not cbc_m_strict then
                _cbc_fail("conflicting strict and output mode options")
            end
            set cbc_m_strict to cbc_m_modifier
        end
        give back [cbc_m_kind, cbc_m_strict]
    end
    to _cbc_output(data, kind)
        if kind is "bytes" then
            give back data
        end
        if kind is "auto" then
            set cbc_o_text to ""
            set cbc_o_ok to yes
            try
                set cbc_o_text to bytes.text(data)
            catch cbc_o_problem
                set cbc_o_ok to no
            end
            if cbc_o_ok is yes then
                give back cbc_o_text
            end
            give back data
        end
        set cbc_o_text to ""
        set cbc_o_ok to yes
        try
            set cbc_o_text to bytes.text(data)
        catch cbc_o_problem
            set cbc_o_ok to no
        end
        if cbc_o_ok is no then
            _cbc_fail("decoded bytes are not valid UTF-8 text")
        end
        give back cbc_o_text
    end
    to _cbc_pad_flag(pad, default)
        if pad is nothing then
            give back default
        end
        if pad is yes or pad is no then
            give back pad
        end
        if not is_text(pad) then
            _cbc_fail("padding option must be yes, no, or a padding name")
        end
        if length(pad) > _cbc_max_option_length then
            _cbc_fail("padding option must be yes, no, or a padding name")
        end
        set cbc_pf_text to text.lowercase(_cbc_trim_ascii_spaces(pad))
        if cbc_pf_text is "yes" or cbc_pf_text is "true" or cbc_pf_text is "on" or cbc_pf_text is "pad" or cbc_pf_text is "padded" or cbc_pf_text is "standard" then
            give back yes
        end
        if cbc_pf_text is "no" or cbc_pf_text is "false" or cbc_pf_text is "off" or cbc_pf_text is "raw" or cbc_pf_text is "unpadded" or cbc_pf_text is "nopad" or cbc_pf_text is "none" or cbc_pf_text is "nopadding" or cbc_pf_text is "without" then
            give back no
        end
        _cbc_fail("unknown padding option")
    end
    to _cbc_hex_char(value)
        set cbc_hc_high to math.floor(value / 16)
        set cbc_hc_low to value % 16
        give back text.slice(_cbc_hex_digits, cbc_hc_high, 1) + text.slice(_cbc_hex_digits, cbc_hc_low, 1)
    end
    set _cbc_b64_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 62, -1, -1, -1, 63,
        52, 53, 54, 55, 56, 57, 58, 59, 60, 61, -1, -1, -1, -1, -1, -1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
        -1, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40,
        41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    set _cbc_b64url_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 62, -1, -1,
        52, 53, 54, 55, 56, 57, 58, 59, 60, 61, -1, -1, -1, -1, -1, -1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, 63,
        -1, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40,
        41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    set _cbc_b32_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
        -1, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14,
        15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    set _cbc_b32hex_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, -1, -1, -1, -1, -1, -1,
        -1, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
        25, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24,
        25, 26, 27, 28, 29, 30, 31, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    set _cbc_hex_table to [
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        0, 1, 2, 3, 4, 5, 6, 7, 8, 9, -1, -1, -1, -1, -1, -1,
        -1, 10, 11, 12, 13, 14, 15, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, 10, 11, 12, 13, 14, 15, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
        -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1,
    ]
    to _cbc_build_pair_table(alphabet, radix)
        set cbc_bpt_chars to []
        set cbc_bpt_i to 0
        while cbc_bpt_i < radix
            append("cbc_bpt_chars", text.slice(alphabet, cbc_bpt_i, 1))
            set cbc_bpt_i to cbc_bpt_i + 1
        end
        set cbc_bpt_table to []
        set cbc_bpt_hi to 0
        while cbc_bpt_hi < radix
            set cbc_bpt_lo to 0
            while cbc_bpt_lo < radix
                append("cbc_bpt_table", cbc_bpt_chars[cbc_bpt_hi] + cbc_bpt_chars[cbc_bpt_lo])
                set cbc_bpt_lo to cbc_bpt_lo + 1
            end
            set cbc_bpt_hi to cbc_bpt_hi + 1
        end
        give back cbc_bpt_table
    end
    to _cbc_build_hex_table(digits)
        set cbc_bht_table to []
        set cbc_bht_byte to 0
        while cbc_bht_byte < 256
            set cbc_bht_hi to math.floor(cbc_bht_byte / 16)
            set cbc_bht_lo to cbc_bht_byte % 16
            append("cbc_bht_table", text.slice(digits, cbc_bht_hi, 1) + text.slice(digits, cbc_bht_lo, 1))
            set cbc_bht_byte to cbc_bht_byte + 1
        end
        give back cbc_bht_table
    end
    to _cbc_pairs_b64url()
        if _cbc_b64url_pairs is nothing then
            set _cbc_b64url_pairs to _cbc_build_pair_table(_cbc_b64url_alphabet, 64)
        end
        give back _cbc_b64url_pairs
    end
    to _cbc_pairs_b64()
        if _cbc_b64_pairs is nothing then
            set _cbc_b64_pairs to _cbc_build_pair_table(_cbc_b64_alphabet, 64)
        end
        give back _cbc_b64_pairs
    end
    to _cbc_pairs_b32()
        if _cbc_b32_pairs is nothing then
            set _cbc_b32_pairs to _cbc_build_pair_table(_cbc_b32_alphabet, 32)
        end
        give back _cbc_b32_pairs
    end
    to _cbc_pairs_b32hex()
        if _cbc_b32hex_pairs is nothing then
            set _cbc_b32hex_pairs to _cbc_build_pair_table(_cbc_b32hex_alphabet, 32)
        end
        give back _cbc_b32hex_pairs
    end
    to _cbc_build_char_table(alphabet)
        set cbc_bct_table to []
        set cbc_bct_index to 0
        while cbc_bct_index < length(alphabet)
            append("cbc_bct_table", text.slice(alphabet, cbc_bct_index, 1))
            set cbc_bct_index to cbc_bct_index + 1
        end
        give back cbc_bct_table
    end
    to _cbc_chars_b64url()
        if _cbc_b64url_chars is nothing then
            set _cbc_b64url_chars to _cbc_build_char_table(_cbc_b64url_alphabet)
        end
        give back _cbc_b64url_chars
    end
    to _cbc_chars_b64()
        if _cbc_b64_chars is nothing then
            set _cbc_b64_chars to _cbc_build_char_table(_cbc_b64_alphabet)
        end
        give back _cbc_b64_chars
    end
    to _cbc_chars_b32()
        if _cbc_b32_chars is nothing then
            set _cbc_b32_chars to _cbc_build_char_table(_cbc_b32_alphabet)
        end
        give back _cbc_b32_chars
    end
    to _cbc_chars_b32hex()
        if _cbc_b32hex_chars is nothing then
            set _cbc_b32hex_chars to _cbc_build_char_table(_cbc_b32hex_alphabet)
        end
        give back _cbc_b32hex_chars
    end
    to _cbc_pairs_hex(upper)
        if upper is yes then
            if _cbc_hex_upper_pairs is nothing then
                set _cbc_hex_upper_pairs to _cbc_build_hex_table("0123456789ABCDEF")
            end
            give back _cbc_hex_upper_pairs
        end
        if _cbc_hex_lower_pairs is nothing then
            set _cbc_hex_lower_pairs to _cbc_build_hex_table(_cbc_hex_digits)
        end
        give back _cbc_hex_lower_pairs
    end
    to _cbc_bits_pattern(codec, strict)
        if codec is "b64url" then
            give back _cbc_pat_b64url
        end
        if codec is "b64" then
            give back _cbc_pat_b64
        end
        if codec is "b32" then
            if strict is yes then
                give back _cbc_pat_b32_strict
            end
            give back _cbc_pat_b32
        end
        if strict is yes then
            give back _cbc_pat_b32hex_strict
        end
        give back _cbc_pat_b32hex
    end
    to _cbc_regex_valid_bits(value, table, pattern, bits_per_symbol, symbols_per_group, default_pad, strict, max_encoded)
        if not is_text(value) then
            give back no
        end
        set cbc_rvb_chars to length(value)
        if cbc_rvb_chars > max_encoded then
            give back no
        end
        if regex.is_match(value, pattern) is no then
            give back no
        end
        set cbc_rvb_symbols to cbc_rvb_chars
        set cbc_rvb_pad to 0
        set cbc_rvb_eq to text.index_of(value, "=")
        if cbc_rvb_eq is not nothing then
            set cbc_rvb_symbols to cbc_rvb_eq
            set cbc_rvb_pad to cbc_rvb_chars - cbc_rvb_eq
        end
        set cbc_rvb_remainder to cbc_rvb_symbols % symbols_per_group
        set cbc_rvb_required to 0
        if cbc_rvb_remainder is not 0 then
            set cbc_rvb_required to symbols_per_group - cbc_rvb_remainder
        end
        if cbc_rvb_pad is not 0 and cbc_rvb_pad is not cbc_rvb_required then
            give back no
        end
        if cbc_rvb_pad is not 0 then
            if cbc_rvb_pad >= symbols_per_group then
                give back no
            end
            if (cbc_rvb_symbols + cbc_rvb_pad) % symbols_per_group is not 0 then
                give back no
            end
        end
        if strict is yes then
            if default_pad is yes then
                if cbc_rvb_pad is not cbc_rvb_required then
                    give back no
                end
            else
                if cbc_rvb_pad is not 0 then
                    give back no
                end
            end
        end
        set cbc_rvb_leftover to cbc_rvb_symbols * bits_per_symbol % 8
        if cbc_rvb_leftover >= bits_per_symbol then
            give back no
        end
        if math.floor(cbc_rvb_symbols * bits_per_symbol / 8) > _cbc_max_decoded then
            give back no
        end
        if cbc_rvb_leftover > 0 then
            if cbc_rvb_symbols is 0 then
                give back no
            end
            set cbc_rvb_last_code to bytes.from_text(text.slice(value, cbc_rvb_symbols - 1, 1))[0]
            if table[cbc_rvb_last_code] % _cbc_pow2(cbc_rvb_leftover) is not 0 then
                give back no
            end
        end
        give back yes
    end
    to _cbc_merge_chunks(chunks)
        set cbc_mc_parts to chunks
        while length(cbc_mc_parts) > 1
            set cbc_mc_next to []
            set cbc_mc_index to 0
            while cbc_mc_index + 1 < length(cbc_mc_parts)
                append("cbc_mc_next", chain(cbc_mc_parts[cbc_mc_index], cbc_mc_parts[cbc_mc_index + 1]))
                set cbc_mc_index to cbc_mc_index + 2
            end
            if cbc_mc_index < length(cbc_mc_parts) then
                append("cbc_mc_next", cbc_mc_parts[cbc_mc_index])
            end
            set cbc_mc_parts to cbc_mc_next
        end
        if length(cbc_mc_parts) is 0 then
            give back []
        end
        give back cbc_mc_parts[0]
    end
    to _cbc_decode_valid_bits(codes, value_text, table, bits_per_symbol)
        // Valid inputs use a pure native map/filter pipeline over enumerated
        // symbols. Keeping the closures stateless avoids re-copying captured
        // state and lets the runtime build the decoded list in linear time.
        set cbc_dv_raw to to_list(codes)
        set cbc_dv_pairs to enumerate(cbc_dv_raw)
        if bits_per_symbol is 6 then
            set cbc_dv_emits to filter(cbc_dv_pairs, to (cbc_dv_entry)
                if cbc_dv_entry[1] is 61 then
                    give back no
                end
                set cbc_dv_r to cbc_dv_entry[0] % 4
                give back cbc_dv_r is 1 or cbc_dv_r is 2 or cbc_dv_r is 3
            end)
            give back map(cbc_dv_emits, to (cbc_dv_entry)
                set cbc_dv_k to cbc_dv_entry[0]
                set cbc_dv_prev to table[cbc_dv_raw[cbc_dv_k - 1]]
                set cbc_dv_cur to table[cbc_dv_raw[cbc_dv_k]]
                set cbc_dv_r to cbc_dv_k % 4
                if cbc_dv_r is 1 then
                    give back cbc_dv_prev * 4 + math.floor(cbc_dv_cur / 16)
                end
                if cbc_dv_r is 2 then
                    give back (cbc_dv_prev % 16) * 16 + math.floor(cbc_dv_cur / 4)
                end
                give back (cbc_dv_prev % 4) * 64 + cbc_dv_cur
            end)
        end
        set cbc_dv_emits to filter(cbc_dv_pairs, to (cbc_dv_entry)
            if cbc_dv_entry[1] is 61 then
                give back no
            end
            set cbc_dv_r to cbc_dv_entry[0] % 8
            give back cbc_dv_r is 1 or cbc_dv_r is 3 or cbc_dv_r is 4 or cbc_dv_r is 6 or cbc_dv_r is 7
        end)
        give back map(cbc_dv_emits, to (cbc_dv_entry)
            set cbc_dv_k to cbc_dv_entry[0]
            set cbc_dv_cur to table[cbc_dv_raw[cbc_dv_k]]
            set cbc_dv_r to cbc_dv_k % 8
            if cbc_dv_r is 1 then
                set cbc_dv_prev to table[cbc_dv_raw[cbc_dv_k - 1]]
                give back cbc_dv_prev * 8 + math.floor(cbc_dv_cur / 4)
            end
            if cbc_dv_r is 3 then
                set cbc_dv_d1 to table[cbc_dv_raw[cbc_dv_k - 2]]
                set cbc_dv_d2 to table[cbc_dv_raw[cbc_dv_k - 1]]
                give back (cbc_dv_d1 % 4) * 64 + cbc_dv_d2 * 2 + math.floor(cbc_dv_cur / 16)
            end
            if cbc_dv_r is 4 then
                set cbc_dv_prev to table[cbc_dv_raw[cbc_dv_k - 1]]
                give back (cbc_dv_prev % 16) * 16 + math.floor(cbc_dv_cur / 2)
            end
            if cbc_dv_r is 6 then
                set cbc_dv_d4 to table[cbc_dv_raw[cbc_dv_k - 2]]
                set cbc_dv_d5 to table[cbc_dv_raw[cbc_dv_k - 1]]
                give back (cbc_dv_d4 % 2) * 128 + cbc_dv_d5 * 4 + math.floor(cbc_dv_cur / 8)
            end
            set cbc_dv_prev to table[cbc_dv_raw[cbc_dv_k - 1]]
            give back (cbc_dv_prev % 8) * 32 + cbc_dv_cur
        end)
    end
    to _cbc_encode_bits(data, alphabet, bits_per_symbol, symbols_per_group, pad, max_encoded, label)
        set cbc_eb_data to to_list(_cbc_bytes(data, "data"))
        set cbc_eb_total to length(cbc_eb_data)
        set cbc_eb_input_bits to cbc_eb_total * 8
        set cbc_eb_output_symbols to 0
        if cbc_eb_input_bits > 0 then
            set cbc_eb_output_symbols to math.floor((cbc_eb_input_bits + bits_per_symbol - 1) / bits_per_symbol)
        end
        if pad is yes and cbc_eb_output_symbols > 0 then
            set cbc_eb_pad_rem to cbc_eb_output_symbols % symbols_per_group
            if cbc_eb_pad_rem is not 0 then
                set cbc_eb_output_symbols to cbc_eb_output_symbols + symbols_per_group - cbc_eb_pad_rem
            end
        end
        if cbc_eb_output_symbols > max_encoded then
            _cbc_fail(label + " exceeds maximum encoded length of " + to_text(max_encoded) + " characters")
        end
        set cbc_eb_pow to _cbc_pow2_table
        set cbc_eb_radix to length(alphabet)
        set cbc_eb_buffer to 0
        set cbc_eb_bits to 0
        set cbc_eb_chars to _cbc_chars_b64()
        if bits_per_symbol is 6 then
            if alphabet is _cbc_b64url_alphabet then
                set cbc_eb_chars to _cbc_chars_b64url()
            end
        else if alphabet is _cbc_b32_alphabet then
            set cbc_eb_chars to _cbc_chars_b32()
        else
            set cbc_eb_chars to _cbc_chars_b32hex()
        end
        set cbc_eb_parts to map(cbc_eb_data, to (cbc_eb_byte)
            set cbc_eb_buffer to cbc_eb_buffer * 256 + cbc_eb_byte
            set cbc_eb_bits to cbc_eb_bits + 8
            set cbc_eb_piece to ""
            while cbc_eb_bits >= bits_per_symbol
                set cbc_eb_bits to cbc_eb_bits - bits_per_symbol
                set cbc_eb_divisor to cbc_eb_pow[cbc_eb_bits]
                set cbc_eb_symbol to math.floor(cbc_eb_buffer / cbc_eb_divisor) % cbc_eb_radix
                set cbc_eb_piece to cbc_eb_piece + cbc_eb_chars[cbc_eb_symbol]
                if cbc_eb_bits is 0 then
                    set cbc_eb_buffer to 0
                else
                    set cbc_eb_buffer to cbc_eb_buffer % cbc_eb_divisor
                end
            end
            give back cbc_eb_piece
        end)
        set cbc_eb_symbols to 0
        if cbc_eb_total > 0 then
            set cbc_eb_symbols to math.floor((cbc_eb_total * 8 + bits_per_symbol - 1) / bits_per_symbol)
        end
        if cbc_eb_bits > 0 then
            set cbc_eb_symbol to cbc_eb_buffer * cbc_eb_pow[bits_per_symbol - cbc_eb_bits] % cbc_eb_radix
            append("cbc_eb_parts", cbc_eb_chars[cbc_eb_symbol])
        end
        if pad is yes then
            while cbc_eb_symbols % symbols_per_group is not 0
                append("cbc_eb_parts", "=")
                set cbc_eb_symbols to cbc_eb_symbols + 1
            end
        end
        give back text.join(cbc_eb_parts, "")
    end
    to _cbc_decode_bits(value, table, bits_per_symbol, symbols_per_group, mode, options, label, default_pad, case_mode, max_encoded, codec)
        set cbc_db_mode to _cbc_mode(mode, options)
        set cbc_db_strict to cbc_db_mode[1]
        set cbc_db_text to _cbc_text(value, label, max_encoded)
        set cbc_db_codes to bytes.from_text(cbc_db_text)
        set cbc_db_total to length(cbc_db_codes)
        if cbc_db_total > max_encoded then
            _cbc_fail(label + " must be at most " + to_text(max_encoded) + " characters")
        end
        if _cbc_regex_valid_bits(cbc_db_text, table, _cbc_bits_pattern(codec, cbc_db_strict), bits_per_symbol, symbols_per_group, default_pad, cbc_db_strict, max_encoded) is yes then
            give back _cbc_output(_cbc_decode_valid_bits(cbc_db_codes, cbc_db_text, table, bits_per_symbol), cbc_db_mode[0])
        end
        set cbc_db_equals to -1
        set cbc_db_index to 0
        while cbc_db_index < cbc_db_total
            set cbc_db_chunk_end to cbc_db_index + _cbc_chunk_size
            if cbc_db_chunk_end > cbc_db_total then
                set cbc_db_chunk_end to cbc_db_total
            end
            while cbc_db_index < cbc_db_chunk_end
                if cbc_db_codes[cbc_db_index] is 61 then
                    set cbc_db_equals to cbc_db_index
                    break
                end
                set cbc_db_index to cbc_db_index + 1
            end
            if cbc_db_equals >= 0 then
                break
            end
        end
        set cbc_db_length to cbc_db_total
        set cbc_db_pad to 0
        if cbc_db_equals >= 0 then
            set cbc_db_length to cbc_db_equals
            set cbc_db_pad to cbc_db_total - cbc_db_equals
            set cbc_db_index to cbc_db_equals
            while cbc_db_index < cbc_db_total
                set cbc_db_chunk_end to cbc_db_index + _cbc_chunk_size
                if cbc_db_chunk_end > cbc_db_total then
                    set cbc_db_chunk_end to cbc_db_total
                end
                while cbc_db_index < cbc_db_chunk_end
                    if cbc_db_codes[cbc_db_index] is not 61 then
                        _cbc_fail(label + " padding must be at the end")
                    end
                    set cbc_db_index to cbc_db_index + 1
                end
            end
        end
        set cbc_db_remainder to cbc_db_length % symbols_per_group
        set cbc_db_required to 0
        if cbc_db_remainder is not 0 then
            set cbc_db_required to symbols_per_group - cbc_db_remainder
        end
        if cbc_db_pad is not 0 and cbc_db_pad is not cbc_db_required then
            _cbc_fail(label + " has incorrect padding")
        end
        if cbc_db_pad is not 0 then
            if cbc_db_pad >= symbols_per_group then
                _cbc_fail(label + " has incorrect padding")
            end
            if (cbc_db_length + cbc_db_pad) % symbols_per_group is not 0 then
                _cbc_fail(label + " has incorrect padding")
            end
        end
        if cbc_db_strict is yes then
            if default_pad is yes then
                if cbc_db_pad is not cbc_db_required then
                    _cbc_fail(label + " is not canonical padded input")
                end
            else
                if cbc_db_pad is not 0 then
                    _cbc_fail(label + " is not canonical unpadded input")
                end
            end
        end
        set cbc_db_leftover to cbc_db_length * bits_per_symbol % 8
        if cbc_db_leftover >= bits_per_symbol then
            _cbc_fail(label + " has an invalid length")
        end
        set cbc_db_output_length to math.floor(cbc_db_length * bits_per_symbol / 8)
        if cbc_db_output_length > _cbc_max_decoded then
            _cbc_fail(label + " decodes to more than " + to_text(_cbc_max_decoded) + " bytes")
        end
        set cbc_db_output to []
        set cbc_db_index to 0
        if bits_per_symbol is 6 then
            while cbc_db_index + 4 <= cbc_db_length
                set cbc_db_c0 to cbc_db_codes[cbc_db_index]
                set cbc_db_c1 to cbc_db_codes[cbc_db_index + 1]
                set cbc_db_c2 to cbc_db_codes[cbc_db_index + 2]
                set cbc_db_c3 to cbc_db_codes[cbc_db_index + 3]
                set cbc_db_d0 to table[cbc_db_c0]
                if cbc_db_d0 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index)))
                end
                set cbc_db_d1 to table[cbc_db_c1]
                if cbc_db_d1 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 1)))
                end
                set cbc_db_d2 to table[cbc_db_c2]
                if cbc_db_d2 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 2)))
                end
                set cbc_db_d3 to table[cbc_db_c3]
                if cbc_db_d3 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 3)))
                end
                set cbc_db_value to cbc_db_d0
                set cbc_db_value to cbc_db_value * 64 + cbc_db_d1
                set cbc_db_value to cbc_db_value * 64 + cbc_db_d2
                set cbc_db_value to cbc_db_value * 64 + cbc_db_d3
                append("cbc_db_output", math.floor(cbc_db_value / 65536))
                append("cbc_db_output", math.floor(cbc_db_value / 256) % 256)
                append("cbc_db_output", cbc_db_value % 256)
                set cbc_db_index to cbc_db_index + 4
            end
        else
            while cbc_db_index + 8 <= cbc_db_length
                set cbc_db_c0 to cbc_db_codes[cbc_db_index]
                set cbc_db_c1 to cbc_db_codes[cbc_db_index + 1]
                set cbc_db_c2 to cbc_db_codes[cbc_db_index + 2]
                set cbc_db_c3 to cbc_db_codes[cbc_db_index + 3]
                set cbc_db_c4 to cbc_db_codes[cbc_db_index + 4]
                set cbc_db_c5 to cbc_db_codes[cbc_db_index + 5]
                set cbc_db_c6 to cbc_db_codes[cbc_db_index + 6]
                set cbc_db_c7 to cbc_db_codes[cbc_db_index + 7]
                if cbc_db_strict is yes then
                    if (cbc_db_c0 >= 97 and cbc_db_c0 <= 122) or (cbc_db_c1 >= 97 and cbc_db_c1 <= 122) or (cbc_db_c2 >= 97 and cbc_db_c2 <= 122) or (cbc_db_c3 >= 97 and cbc_db_c3 <= 122) or (cbc_db_c4 >= 97 and cbc_db_c4 <= 122) or (cbc_db_c5 >= 97 and cbc_db_c5 <= 122) or (cbc_db_c6 >= 97 and cbc_db_c6 <= 122) or (cbc_db_c7 >= 97 and cbc_db_c7 <= 122) then
                        _cbc_fail(label + " must use canonical uppercase letters")
                    end
                end
                set cbc_db_d0 to table[cbc_db_c0]
                if cbc_db_d0 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index)))
                end
                set cbc_db_d1 to table[cbc_db_c1]
                if cbc_db_d1 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 1)))
                end
                set cbc_db_d2 to table[cbc_db_c2]
                if cbc_db_d2 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 2)))
                end
                set cbc_db_d3 to table[cbc_db_c3]
                if cbc_db_d3 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 3)))
                end
                set cbc_db_d4 to table[cbc_db_c4]
                if cbc_db_d4 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 4)))
                end
                set cbc_db_d5 to table[cbc_db_c5]
                if cbc_db_d5 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 5)))
                end
                set cbc_db_d6 to table[cbc_db_c6]
                if cbc_db_d6 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 6)))
                end
                set cbc_db_d7 to table[cbc_db_c7]
                if cbc_db_d7 < 0 then
                    _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index + 7)))
                end
                set cbc_db_value to cbc_db_d0
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d1
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d2
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d3
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d4
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d5
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d6
                set cbc_db_value to cbc_db_value * 32 + cbc_db_d7
                append("cbc_db_output", math.floor(cbc_db_value / 4294967296) % 256)
                append("cbc_db_output", math.floor(cbc_db_value / 16777216) % 256)
                append("cbc_db_output", math.floor(cbc_db_value / 65536) % 256)
                append("cbc_db_output", math.floor(cbc_db_value / 256) % 256)
                append("cbc_db_output", cbc_db_value % 256)
                set cbc_db_index to cbc_db_index + 8
            end
        end
        set cbc_db_buffer to 0
        set cbc_db_bits to 0
        while cbc_db_index < cbc_db_length
            set cbc_db_code to cbc_db_codes[cbc_db_index]
            if cbc_db_strict is yes then
                if case_mode is 1 and cbc_db_code >= 97 and cbc_db_code <= 122 then
                    _cbc_fail(label + " must use canonical uppercase letters")
                end
                if case_mode is 2 and cbc_db_code >= 65 and cbc_db_code <= 70 then
                    _cbc_fail(label + " must use canonical lowercase letters")
                end
            end
            set cbc_db_digit to table[cbc_db_code]
            if cbc_db_digit < 0 then
                _cbc_fail(label + " has an invalid character at position " + to_text(_cbc_char_offset(cbc_db_codes, cbc_db_index)))
            end
            set cbc_db_buffer to cbc_db_buffer * _cbc_pow2(bits_per_symbol) + cbc_db_digit
            set cbc_db_bits to cbc_db_bits + bits_per_symbol
            if cbc_db_bits >= 8 then
                set cbc_db_bits to cbc_db_bits - 8
                set cbc_db_divisor to _cbc_pow2(cbc_db_bits)
                set cbc_db_byte to math.floor(cbc_db_buffer / cbc_db_divisor) % 256
                append("cbc_db_output", cbc_db_byte)
                if cbc_db_bits is 0 then
                    set cbc_db_buffer to 0
                else
                    set cbc_db_buffer to cbc_db_buffer % cbc_db_divisor
                end
            end
            set cbc_db_index to cbc_db_index + 1
        end
        if cbc_db_bits > 0 and cbc_db_buffer is not 0 then
            _cbc_fail(label + " has non-zero trailing bits")
        end
        give back _cbc_output(cbc_db_output, cbc_db_mode[0])
    end
    to encode_hex(data, style)
        set cbc_eh_data to _cbc_bytes(data, "data")
        set cbc_eh_limit to _cbc_effective_max_encoded(_cbc_max_encoded_hex)
        if length(cbc_eh_data) * 2 > cbc_eh_limit then
            _cbc_fail("hex output exceeds maximum encoded length of " + to_text(cbc_eh_limit) + " characters")
        end
        set cbc_eh_upper to no
        if style is not nothing then
            if style is yes then
                set cbc_eh_upper to yes
            else if style is no then
                set cbc_eh_upper to no
            else if is_text(style) then
                if length(style) > _cbc_max_option_length then
                    _cbc_fail("hex style must be lower or upper")
                end
                set cbc_eh_style to text.lowercase(_cbc_trim_ascii_spaces(style))
                if cbc_eh_style is "upper" or cbc_eh_style is "uppercase" or cbc_eh_style is "yes" or cbc_eh_style is "true" or cbc_eh_style is "on" then
                    set cbc_eh_upper to yes
                else if cbc_eh_style is not "lower" and cbc_eh_style is not "lowercase" and cbc_eh_style is not "no" and cbc_eh_style is not "false" and cbc_eh_style is not "off" then
                    _cbc_fail("hex style must be lower or upper")
                end
            else
                _cbc_fail("hex style must be lower or upper")
            end
        end
        set cbc_eh_pairs to _cbc_pairs_hex(cbc_eh_upper)
        set cbc_eh_raw to to_list(cbc_eh_data)
        set cbc_eh_parts to map(cbc_eh_raw, to (cbc_eh_byte)
            give back cbc_eh_pairs[cbc_eh_byte]
        end)
        give back text.join(cbc_eh_parts, "")
    end
    to decode_hex(value, mode, options)
        set cbc_dh_mode to _cbc_mode(mode, options)
        set cbc_dh_strict to cbc_dh_mode[1]
        set cbc_dh_limit to _cbc_effective_max_encoded(_cbc_max_encoded_hex)
        set cbc_dh_text to _cbc_text(value, "hex text", cbc_dh_limit)
        if length(cbc_dh_text) % 2 is not 0 then
            _cbc_fail("hex text must have an even number of digits")
        end
        set cbc_dh_codes to bytes.from_text(cbc_dh_text)
        set cbc_dh_total to length(cbc_dh_codes)
        if cbc_dh_total > cbc_dh_limit then
            _cbc_fail("hex text must be at most " + to_text(cbc_dh_limit) + " characters")
        end
        if cbc_dh_total % 2 is not 0 then
            _cbc_fail("hex text has an invalid character")
        end
        if math.floor(cbc_dh_total / 2) > _cbc_max_decoded then
            _cbc_fail("hex text decodes to more than " + to_text(_cbc_max_decoded) + " bytes")
        end
        set cbc_dh_fast_pattern to _cbc_pat_hex
        if cbc_dh_strict is yes then
            set cbc_dh_fast_pattern to _cbc_pat_hex_strict
        end
        if regex.is_match(cbc_dh_text, cbc_dh_fast_pattern) is yes then
            set cbc_dh_fast_raw to to_list(cbc_dh_codes)
            set cbc_dh_fast_hi to -1
            set cbc_dh_fast_mapped to map(cbc_dh_fast_raw, to (cbc_dh_fast_code)
                if cbc_dh_fast_hi < 0 then
                    set cbc_dh_fast_hi to _cbc_hex_table[cbc_dh_fast_code]
                    give back -1
                end
                set cbc_dh_fast_value to cbc_dh_fast_hi * 16 + _cbc_hex_table[cbc_dh_fast_code]
                set cbc_dh_fast_hi to -1
                give back cbc_dh_fast_value
            end)
            set cbc_dh_fast_output to filter(cbc_dh_fast_mapped, to (cbc_dh_fast_item)
                give back cbc_dh_fast_item >= 0
            end)
            give back _cbc_output(cbc_dh_fast_output, cbc_dh_mode[0])
        end
        set cbc_dh_output to []
        set cbc_dh_index to 0
        while cbc_dh_index < cbc_dh_total
            set cbc_dh_raw_high to cbc_dh_codes[cbc_dh_index]
            set cbc_dh_raw_low to cbc_dh_codes[cbc_dh_index + 1]
            if cbc_dh_strict is yes then
                if (cbc_dh_raw_high >= 65 and cbc_dh_raw_high <= 70) or (cbc_dh_raw_low >= 65 and cbc_dh_raw_low <= 70) then
                    _cbc_fail("hex text must use canonical lowercase letters")
                end
            end
            set cbc_dh_high to _cbc_hex_table[cbc_dh_raw_high]
            set cbc_dh_low to _cbc_hex_table[cbc_dh_raw_low]
            if cbc_dh_high < 0 or cbc_dh_low < 0 then
                _cbc_fail("hex text has an invalid digit at position " + to_text(_cbc_char_offset(cbc_dh_codes, cbc_dh_index)))
            end
            append("cbc_dh_output", cbc_dh_high * 16 + cbc_dh_low)
            set cbc_dh_index to cbc_dh_index + 2
        end
        give back _cbc_output(cbc_dh_output, cbc_dh_mode[0])
    end
    to decode_hex_bytes(value, strict)
        give back decode_hex(value, "bytes", strict)
    end
    to _cbc_hex_pair_ok(high, low, strict)
        if strict is yes then
            if (high >= 65 and high <= 70) or (low >= 65 and low <= 70) then
                give back no
            end
        end
        if _cbc_hex_table[high] < 0 or _cbc_hex_table[low] < 0 then
            give back no
        end
        give back yes
    end
    to is_valid_hex(value, strict)
        set cbc_ivh_strict to _cbc_strict_flag(strict)
        set cbc_ivh_limit to _cbc_effective_max_encoded(_cbc_max_encoded_hex)
        if not is_text(value) then
            give back no
        end
        set cbc_ivh_chars to length(value)
        if cbc_ivh_chars > cbc_ivh_limit then
            give back no
        end
        if cbc_ivh_chars % 2 is not 0 then
            give back no
        end
        if math.floor(cbc_ivh_chars / 2) > _cbc_max_decoded then
            give back no
        end
        if cbc_ivh_strict is yes then
            give back regex.is_match(value, _cbc_pat_hex_strict)
        end
        give back regex.is_match(value, _cbc_pat_hex)
    end
    to encode_b64url(data, pad)
        give back _cbc_encode_bits(data, _cbc_b64url_alphabet, 6, 4, _cbc_pad_flag(pad, no), _cbc_effective_max_encoded(_cbc_max_encoded_b64), "base64url output")
    end
    to decode_b64url(value, mode, options)
        give back _cbc_decode_bits(value, _cbc_b64url_table, 6, 4, mode, options, "base64url text", no, 0, _cbc_effective_max_encoded(_cbc_max_encoded_b64), "b64url")
    end
    to encode_b64url_padded(data)
        give back _cbc_encode_bits(data, _cbc_b64url_alphabet, 6, 4, yes, _cbc_effective_max_encoded(_cbc_max_encoded_b64), "base64url output")
    end
    to decode_b64url_bytes(value, strict)
        give back _cbc_decode_bits(value, _cbc_b64url_table, 6, 4, "bytes", strict, "base64url text", no, 0, _cbc_effective_max_encoded(_cbc_max_encoded_b64), "b64url")
    end
    to encode_b64(data, pad)
        give back _cbc_encode_bits(data, _cbc_b64_alphabet, 6, 4, _cbc_pad_flag(pad, yes), _cbc_effective_max_encoded(_cbc_max_encoded_b64), "base64 output")
    end
    to encode_b64_padded(data)
        give back _cbc_encode_bits(data, _cbc_b64_alphabet, 6, 4, yes, _cbc_effective_max_encoded(_cbc_max_encoded_b64), "base64 output")
    end
    to decode_b64(value, mode, options)
        give back _cbc_decode_bits(value, _cbc_b64_table, 6, 4, mode, options, "base64 text", yes, 0, _cbc_effective_max_encoded(_cbc_max_encoded_b64), "b64")
    end
    to decode_b64_bytes(value, strict)
        give back _cbc_decode_bits(value, _cbc_b64_table, 6, 4, "bytes", strict, "base64 text", yes, 0, _cbc_effective_max_encoded(_cbc_max_encoded_b64), "b64")
    end
    to encode_b32(data, pad)
        give back _cbc_encode_bits(data, _cbc_b32_alphabet, 5, 8, _cbc_pad_flag(pad, yes), _cbc_effective_max_encoded(_cbc_max_encoded_b32), "base32 output")
    end
    to encode_b32_padded(data)
        give back _cbc_encode_bits(data, _cbc_b32_alphabet, 5, 8, yes, _cbc_effective_max_encoded(_cbc_max_encoded_b32), "base32 output")
    end
    to decode_b32(value, mode, options)
        give back _cbc_decode_bits(value, _cbc_b32_table, 5, 8, mode, options, "base32 text", yes, 1, _cbc_effective_max_encoded(_cbc_max_encoded_b32), "b32")
    end
    to decode_b32_bytes(value, strict)
        give back _cbc_decode_bits(value, _cbc_b32_table, 5, 8, "bytes", strict, "base32 text", yes, 1, _cbc_effective_max_encoded(_cbc_max_encoded_b32), "b32")
    end
    to encode_b32hex(data, pad)
        give back _cbc_encode_bits(data, _cbc_b32hex_alphabet, 5, 8, _cbc_pad_flag(pad, yes), _cbc_effective_max_encoded(_cbc_max_encoded_b32), "base32hex output")
    end
    to encode_b32hex_padded(data)
        give back _cbc_encode_bits(data, _cbc_b32hex_alphabet, 5, 8, yes, _cbc_effective_max_encoded(_cbc_max_encoded_b32), "base32hex output")
    end
    to decode_b32hex(value, mode, options)
        give back _cbc_decode_bits(value, _cbc_b32hex_table, 5, 8, mode, options, "base32hex text", yes, 1, _cbc_effective_max_encoded(_cbc_max_encoded_b32), "b32hex")
    end
    to decode_b32hex_bytes(value, strict)
        give back _cbc_decode_bits(value, _cbc_b32hex_table, 5, 8, "bytes", strict, "base32hex text", yes, 1, _cbc_effective_max_encoded(_cbc_max_encoded_b32), "b32hex")
    end
    to _cbc_validate_bits(value, table, bits_per_symbol, symbols_per_group, default_pad, case_mode, strict, max_encoded)
        if not is_text(value) then
            give back no
        end
        if length(value) > max_encoded then
            give back no
        end
        if _cbc_utf8_bytes_within(value, max_encoded) is no then
            give back no
        end
        set cbc_vb_chars to length(value)
        if math.floor(cbc_vb_chars * bits_per_symbol / 8) > _cbc_max_decoded then
            set cbc_vb_symbols to cbc_vb_chars
            set cbc_vb_pad_char to text.index_of(value, "=")
            if cbc_vb_pad_char is not nothing then
                set cbc_vb_symbols to cbc_vb_pad_char
            end
            if math.floor(cbc_vb_symbols * bits_per_symbol / 8) > _cbc_max_decoded then
                give back no
            end
            if cbc_vb_symbols * bits_per_symbol % 8 >= bits_per_symbol then
                give back no
            end
        end
        set cbc_vb_offset to 0
        set cbc_vb_total to 0
        set cbc_vb_length to 0
        set cbc_vb_pad to 0
        set cbc_vb_seen_pad to no
        set cbc_vb_last_digit to 0
        while cbc_vb_offset < cbc_vb_chars
            set cbc_vb_take to _cbc_chunk_size
            if cbc_vb_offset + cbc_vb_take > cbc_vb_chars then
                set cbc_vb_take to cbc_vb_chars - cbc_vb_offset
            end
            set cbc_vb_codes to bytes.from_text(text.slice(value, cbc_vb_offset, cbc_vb_take))
            set cbc_vb_offset to cbc_vb_offset + cbc_vb_take
            set cbc_vb_total to cbc_vb_total + length(cbc_vb_codes)
            if cbc_vb_total > max_encoded then
                give back no
            end
            set cbc_vb_index to 0
            while cbc_vb_index < length(cbc_vb_codes)
                set cbc_vb_code to cbc_vb_codes[cbc_vb_index]
                if cbc_vb_code is 61 then
                    set cbc_vb_seen_pad to yes
                    set cbc_vb_pad to cbc_vb_pad + 1
                else
                    if cbc_vb_seen_pad is yes then
                        give back no
                    end
                    if strict is yes then
                        if case_mode is 1 and cbc_vb_code >= 97 and cbc_vb_code <= 122 then
                            give back no
                        end
                        if case_mode is 2 and cbc_vb_code >= 65 and cbc_vb_code <= 70 then
                            give back no
                        end
                    end
                    set cbc_vb_digit to table[cbc_vb_code]
                    if cbc_vb_digit < 0 then
                        give back no
                    end
                    set cbc_vb_length to cbc_vb_length + 1
                    set cbc_vb_last_digit to cbc_vb_digit
                end
                set cbc_vb_index to cbc_vb_index + 1
            end
        end
        set cbc_vb_remainder to cbc_vb_length % symbols_per_group
        set cbc_vb_required to 0
        if cbc_vb_remainder is not 0 then
            set cbc_vb_required to symbols_per_group - cbc_vb_remainder
        end
        if cbc_vb_pad is not 0 and cbc_vb_pad is not cbc_vb_required then
            give back no
        end
        if cbc_vb_pad is not 0 then
            if cbc_vb_pad >= symbols_per_group then
                give back no
            end
            if (cbc_vb_length + cbc_vb_pad) % symbols_per_group is not 0 then
                give back no
            end
        end
        if strict is yes then
            if default_pad is yes then
                if cbc_vb_pad is not cbc_vb_required then
                    give back no
                end
            else
                if cbc_vb_pad is not 0 then
                    give back no
                end
            end
        end
        set cbc_vb_leftover to cbc_vb_length * bits_per_symbol % 8
        if cbc_vb_leftover >= bits_per_symbol then
            give back no
        end
        if math.floor(cbc_vb_length * bits_per_symbol / 8) > _cbc_max_decoded then
            give back no
        end
        if cbc_vb_leftover > 0 then
            if cbc_vb_last_digit % _cbc_pow2(cbc_vb_leftover) is not 0 then
                give back no
            end
        end
        give back yes
    end
    to _cbc_valid_bits(value, table, bits_per_symbol, symbols_per_group, default_pad, case_mode, strict, max_encoded)
        give back _cbc_validate_bits(value, table, bits_per_symbol, symbols_per_group, default_pad, case_mode, _cbc_strict_flag(strict), max_encoded)
    end
    to is_valid_b64url(value, strict)
        set cbc_ivbu_strict to _cbc_strict_flag(strict)
        give back _cbc_regex_valid_bits(value, _cbc_b64url_table, _cbc_pat_b64url, 6, 4, no, cbc_ivbu_strict, _cbc_effective_max_encoded(_cbc_max_encoded_b64))
    end
    to is_valid_b64(value, strict)
        set cbc_ivb_strict to _cbc_strict_flag(strict)
        give back _cbc_regex_valid_bits(value, _cbc_b64_table, _cbc_pat_b64, 6, 4, yes, cbc_ivb_strict, _cbc_effective_max_encoded(_cbc_max_encoded_b64))
    end
    to is_valid_b32(value, strict)
        set cbc_ivb3_strict to _cbc_strict_flag(strict)
        set cbc_ivb3_pattern to _cbc_pat_b32
        if cbc_ivb3_strict is yes then
            set cbc_ivb3_pattern to _cbc_pat_b32_strict
        end
        give back _cbc_regex_valid_bits(value, _cbc_b32_table, cbc_ivb3_pattern, 5, 8, yes, cbc_ivb3_strict, _cbc_effective_max_encoded(_cbc_max_encoded_b32))
    end
    to is_valid_b32hex(value, strict)
        set cbc_ivbh_strict to _cbc_strict_flag(strict)
        set cbc_ivbh_pattern to _cbc_pat_b32hex
        if cbc_ivbh_strict is yes then
            set cbc_ivbh_pattern to _cbc_pat_b32hex_strict
        end
        give back _cbc_regex_valid_bits(value, _cbc_b32hex_table, cbc_ivbh_pattern, 5, 8, yes, cbc_ivbh_strict, _cbc_effective_max_encoded(_cbc_max_encoded_b32))
    end
    to is_valid_base64url(value, strict)
        give back is_valid_b64url(value, strict)
    end
    to is_valid_base64(value, strict)
        give back is_valid_b64(value, strict)
    end
    to is_valid_base32(value, strict)
        give back is_valid_b32(value, strict)
    end
    to is_valid_base32hex(value, strict)
        give back is_valid_b32hex(value, strict)
    end
    to encode_base64url(data, pad)
        give back encode_b64url(data, pad)
    end
    to encode_base64url_padded(data)
        give back encode_b64url_padded(data)
    end
    to decode_base64url(value, mode, options)
        give back decode_b64url(value, mode, options)
    end
    to decode_base64url_bytes(value, strict)
        give back decode_b64url_bytes(value, strict)
    end
    to encode_base64(data, pad)
        give back encode_b64(data, pad)
    end
    to encode_base64_padded(data)
        give back encode_b64_padded(data)
    end
    to decode_base64(value, mode, options)
        give back decode_b64(value, mode, options)
    end
    to decode_base64_bytes(value, strict)
        give back decode_b64_bytes(value, strict)
    end
    to encode_base32(data, pad)
        give back encode_b32(data, pad)
    end
    to encode_base32_padded(data)
        give back encode_b32_padded(data)
    end
    to decode_base32(value, mode, options)
        give back decode_b32(value, mode, options)
    end
    to decode_base32_bytes(value, strict)
        give back decode_b32_bytes(value, strict)
    end
    to encode_base32hex(data, pad)
        give back encode_b32hex(data, pad)
    end
    to encode_base32hex_padded(data)
        give back encode_b32hex_padded(data)
    end
    to decode_base32hex(value, mode, options)
        give back decode_b32hex(value, mode, options)
    end
    to decode_base32hex_bytes(value, strict)
        give back decode_b32hex_bytes(value, strict)
    end
    to encode_b16(data, style)
        give back encode_hex(data, style)
    end
    to decode_b16(value, mode, options)
        give back decode_hex(value, mode, options)
    end
    to decode_b16_bytes(value, strict)
        give back decode_hex(value, "bytes", strict)
    end
    to is_valid_b16(value, strict)
        give back is_valid_hex(value, strict)
    end
    to encode_base16(data, style)
        give back encode_hex(data, style)
    end
    to decode_base16(value, mode, options)
        give back decode_hex(value, mode, options)
    end
    to decode_base16_bytes(value, strict)
        give back decode_hex(value, "bytes", strict)
    end
    to is_valid_base16(value, strict)
        give back is_valid_hex(value, strict)
    end
    to _cbc_constant_valid_bits(value, table, valid_mask, case_mask, bits_per_symbol, symbols_per_group, default_pad_num, strict_num, max_encoded)
        // Content-independent validation scan: every byte is accumulated with
        // table masks and arithmetic so validity does not branch on content.
        // Inputs are scanned in bounded chunks; no full byte list is built and
        // over-cap inputs are rejected before costly work can accumulate.
        if not is_text(value) then
            give back no
        end
        set cbc_cv_chars to length(value)
        if cbc_cv_chars > max_encoded then
            give back no
        end
        set cbc_cv_scan to 0
        set cbc_cv_bytes_total to 0
        set cbc_cv_bad to 0
        set cbc_cv_length to 0
        set cbc_cv_pad to 0
        set cbc_cv_seen_pad to 0
        set cbc_cv_last_digit to 0
        while cbc_cv_scan < cbc_cv_chars
            set cbc_cv_take to _cbc_preflight_chunk_size
            if cbc_cv_scan + cbc_cv_take > cbc_cv_chars then
                set cbc_cv_take to cbc_cv_chars - cbc_cv_scan
            end
            set cbc_cv_piece to text.slice(value, cbc_cv_scan, cbc_cv_take)
            set cbc_cv_codes to []
            set cbc_cv_text_ok to yes
            try
                set cbc_cv_codes to bytes.from_text(cbc_cv_piece)
            catch cbc_cv_text_problem of Runtime failure
                set cbc_cv_text_ok to no
            end
            if cbc_cv_text_ok is no then
                give back no
            end
            set cbc_cv_scan to cbc_cv_scan + cbc_cv_take
            set cbc_cv_total to length(cbc_cv_codes)
            set cbc_cv_bytes_total to cbc_cv_bytes_total + cbc_cv_total
            if cbc_cv_bytes_total > max_encoded then
                give back no
            end
            set cbc_cv_index to 0
            while cbc_cv_index < cbc_cv_total
                set cbc_cv_code to cbc_cv_codes[cbc_cv_index]
                set cbc_cv_padbit to _cbc_pad_mask[cbc_cv_code]
                set cbc_cv_validbit to valid_mask[cbc_cv_code]
                set cbc_cv_nonpad to 1 - cbc_cv_padbit
                set cbc_cv_sym to cbc_cv_nonpad * cbc_cv_validbit
                set cbc_cv_bad to cbc_cv_bad + cbc_cv_nonpad - cbc_cv_sym
                set cbc_cv_bad to cbc_cv_bad + cbc_cv_nonpad * cbc_cv_seen_pad
                set cbc_cv_bad to cbc_cv_bad + strict_num * case_mask[cbc_cv_code]
                set cbc_cv_digit to table[cbc_cv_code] + 1 - cbc_cv_validbit
                set cbc_cv_length to cbc_cv_length + cbc_cv_sym
                set cbc_cv_last_digit to cbc_cv_last_digit + cbc_cv_sym * (cbc_cv_digit - cbc_cv_last_digit)
                set cbc_cv_pad to cbc_cv_pad + cbc_cv_padbit
                set cbc_cv_seen_pad to cbc_cv_seen_pad + cbc_cv_padbit - cbc_cv_seen_pad * cbc_cv_padbit
                set cbc_cv_index to cbc_cv_index + 1
            end
        end
        set cbc_cv_remainder to cbc_cv_length % symbols_per_group
        set cbc_cv_required to (symbols_per_group - cbc_cv_remainder) % symbols_per_group
        set cbc_cv_bad to cbc_cv_bad + cbc_cv_seen_pad * math.abs(cbc_cv_pad - cbc_cv_required)
        set cbc_cv_bad to cbc_cv_bad + math.floor(cbc_cv_pad / symbols_per_group)
        set cbc_cv_bad to cbc_cv_bad + cbc_cv_seen_pad * ((cbc_cv_length + cbc_cv_pad) % symbols_per_group)
        set cbc_cv_pad_target to default_pad_num * cbc_cv_required
        set cbc_cv_bad to cbc_cv_bad + strict_num * math.abs(cbc_cv_pad - cbc_cv_pad_target)
        set cbc_cv_leftover to cbc_cv_length * bits_per_symbol % 8
        set cbc_cv_bad to cbc_cv_bad + math.floor(cbc_cv_leftover / bits_per_symbol)
        set cbc_cv_decoded to math.floor(cbc_cv_length * bits_per_symbol / 8)
        set cbc_cv_delta to cbc_cv_decoded - _cbc_max_decoded
        set cbc_cv_bad to cbc_cv_bad + (cbc_cv_delta + math.abs(cbc_cv_delta)) / 2
        set cbc_cv_bad to cbc_cv_bad + cbc_cv_last_digit % _cbc_pow2(cbc_cv_leftover)
        give back cbc_cv_bad is 0
    end
    to constant_time_is_valid_b64url(value, strict)
        give back _cbc_constant_valid_bits(value, _cbc_b64url_table, _cbc_b64url_valid_mask, _cbc_no_case_mask, 6, 4, 0, _cbc_flag_number(_cbc_strict_flag(strict)), _cbc_effective_max_encoded(_cbc_max_encoded_b64))
    end
    to constant_time_is_valid_b64(value, strict)
        give back _cbc_constant_valid_bits(value, _cbc_b64_table, _cbc_b64_valid_mask, _cbc_no_case_mask, 6, 4, 1, _cbc_flag_number(_cbc_strict_flag(strict)), _cbc_effective_max_encoded(_cbc_max_encoded_b64))
    end
    to constant_time_is_valid_b32(value, strict)
        give back _cbc_constant_valid_bits(value, _cbc_b32_table, _cbc_b32_valid_mask, _cbc_lower_mask, 5, 8, 1, _cbc_flag_number(_cbc_strict_flag(strict)), _cbc_effective_max_encoded(_cbc_max_encoded_b32))
    end
    to constant_time_is_valid_b32hex(value, strict)
        give back _cbc_constant_valid_bits(value, _cbc_b32hex_table, _cbc_b32hex_valid_mask, _cbc_lower_mask, 5, 8, 1, _cbc_flag_number(_cbc_strict_flag(strict)), _cbc_effective_max_encoded(_cbc_max_encoded_b32))
    end
    to _cbc_constant_valid_hex(value, strict_num, max_encoded)
        // Content-independent hex validator: bounded chunk conversion with
        // branchless mask accumulation and character-offset-free diagnostics.
        if not is_text(value) then
            give back no
        end
        set cbc_cvh_chars to length(value)
        if cbc_cvh_chars > max_encoded then
            give back no
        end
        set cbc_cvh_scan to 0
        set cbc_cvh_total to 0
        set cbc_cvh_bad to 0
        while cbc_cvh_scan < cbc_cvh_chars
            set cbc_cvh_take to _cbc_preflight_chunk_size
            if cbc_cvh_scan + cbc_cvh_take > cbc_cvh_chars then
                set cbc_cvh_take to cbc_cvh_chars - cbc_cvh_scan
            end
            set cbc_cvh_piece to text.slice(value, cbc_cvh_scan, cbc_cvh_take)
            set cbc_cvh_codes to []
            set cbc_cvh_text_ok to yes
            try
                set cbc_cvh_codes to bytes.from_text(cbc_cvh_piece)
            catch cbc_cvh_text_problem of Runtime failure
                set cbc_cvh_text_ok to no
            end
            if cbc_cvh_text_ok is no then
                give back no
            end
            set cbc_cvh_scan to cbc_cvh_scan + cbc_cvh_take
            set cbc_cvh_chunk_len to length(cbc_cvh_codes)
            set cbc_cvh_total to cbc_cvh_total + cbc_cvh_chunk_len
            if cbc_cvh_total > max_encoded then
                give back no
            end
            set cbc_cvh_index to 0
            while cbc_cvh_index < cbc_cvh_chunk_len
                set cbc_cvh_code to cbc_cvh_codes[cbc_cvh_index]
                set cbc_cvh_valid to _cbc_hex_valid_mask[cbc_cvh_code]
                set cbc_cvh_bad to cbc_cvh_bad + 1 - cbc_cvh_valid
                set cbc_cvh_bad to cbc_cvh_bad + strict_num * _cbc_upper_hex_mask[cbc_cvh_code]
                set cbc_cvh_index to cbc_cvh_index + 1
            end
        end
        set cbc_cvh_bad to cbc_cvh_bad + cbc_cvh_total % 2
        set cbc_cvh_decoded to math.floor(cbc_cvh_total / 2)
        set cbc_cvh_delta to cbc_cvh_decoded - _cbc_max_decoded
        set cbc_cvh_bad to cbc_cvh_bad + (cbc_cvh_delta + math.abs(cbc_cvh_delta)) / 2
        give back cbc_cvh_bad is 0
    end
    to constant_time_is_valid_hex(value, strict)
        give back _cbc_constant_valid_hex(value, _cbc_flag_number(_cbc_strict_flag(strict)), _cbc_effective_max_encoded(_cbc_max_encoded_hex))
    end
    to constant_time_is_valid_base64url(value, strict)
        give back constant_time_is_valid_b64url(value, strict)
    end
    to constant_time_is_valid_base64(value, strict)
        give back constant_time_is_valid_b64(value, strict)
    end
    to constant_time_is_valid_base32(value, strict)
        give back constant_time_is_valid_b32(value, strict)
    end
    to constant_time_is_valid_base32hex(value, strict)
        give back constant_time_is_valid_b32hex(value, strict)
    end
    to constant_time_is_valid_base16(value, strict)
        give back constant_time_is_valid_hex(value, strict)
    end
    to decode_hex_generic(value, mode, options)
        set cbc_dg_ok to yes
        set cbc_dg_result to nothing
        try
            set cbc_dg_result to decode_hex(value, mode, options)
        catch cbc_dg_problem
            set cbc_dg_ok to no
        end
        if cbc_dg_ok is no then
            _cbc_fail("invalid encoded input")
        end
        give back cbc_dg_result
    end
    to decode_b64_generic(value, mode, options)
        set cbc_dg_ok to yes
        set cbc_dg_result to nothing
        try
            set cbc_dg_result to decode_b64(value, mode, options)
        catch cbc_dg_problem
            set cbc_dg_ok to no
        end
        if cbc_dg_ok is no then
            _cbc_fail("invalid encoded input")
        end
        give back cbc_dg_result
    end
    to decode_b64url_generic(value, mode, options)
        set cbc_dg_ok to yes
        set cbc_dg_result to nothing
        try
            set cbc_dg_result to decode_b64url(value, mode, options)
        catch cbc_dg_problem
            set cbc_dg_ok to no
        end
        if cbc_dg_ok is no then
            _cbc_fail("invalid encoded input")
        end
        give back cbc_dg_result
    end
    to decode_b32_generic(value, mode, options)
        set cbc_dg_ok to yes
        set cbc_dg_result to nothing
        try
            set cbc_dg_result to decode_b32(value, mode, options)
        catch cbc_dg_problem
            set cbc_dg_ok to no
        end
        if cbc_dg_ok is no then
            _cbc_fail("invalid encoded input")
        end
        give back cbc_dg_result
    end
    to decode_b32hex_generic(value, mode, options)
        set cbc_dg_ok to yes
        set cbc_dg_result to nothing
        try
            set cbc_dg_result to decode_b32hex(value, mode, options)
        catch cbc_dg_problem
            set cbc_dg_ok to no
        end
        if cbc_dg_ok is no then
            _cbc_fail("invalid encoded input")
        end
        give back cbc_dg_result
    end
    export encode_hex, decode_hex, decode_hex_bytes, is_valid_hex
    export encode_b64url, decode_b64url, encode_b64url_padded, decode_b64url_bytes
    export encode_b64, encode_b64_padded, decode_b64, decode_b64_bytes
    export encode_b32, encode_b32_padded, decode_b32, decode_b32_bytes
    export encode_b32hex, encode_b32hex_padded, decode_b32hex, decode_b32hex_bytes
    export is_valid_b64url, is_valid_b64, is_valid_b32, is_valid_b32hex
    export is_valid_base64url, is_valid_base64, is_valid_base32, is_valid_base32hex
    export encode_base64url, encode_base64url_padded, decode_base64url, decode_base64url_bytes
    export encode_base64, encode_base64_padded, decode_base64, decode_base64_bytes
    export encode_base32, encode_base32_padded, decode_base32, decode_base32_bytes
    export encode_base32hex, encode_base32hex_padded, decode_base32hex, decode_base32hex_bytes
    export encode_b16, decode_b16, decode_b16_bytes, is_valid_b16
    export encode_base16, decode_base16, decode_base16_bytes, is_valid_base16
    export set_limits, reset_limits, get_limits, with_limits, scoped_limits
    export constant_time_eq
    export constant_time_is_valid_hex, constant_time_is_valid_b64url, constant_time_is_valid_b64
    export constant_time_is_valid_b32, constant_time_is_valid_b32hex
    export constant_time_is_valid_base16, constant_time_is_valid_base64url, constant_time_is_valid_base64
    export constant_time_is_valid_base32, constant_time_is_valid_base32hex
    export decode_hex_generic, decode_b64_generic, decode_b64url_generic
    export decode_b32_generic, decode_b32hex_generic
end
