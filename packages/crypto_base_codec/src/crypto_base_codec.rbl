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
    // Hard upper bounds match shipped defaults: callers may only tighten
    // limits, never raise them. This prevents memory/CPU DoS via escalated
    // limits (list-of-int decoding materializes intermediate lists).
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
    set _cbc_hard_max_encode_bytes to 1000000
    set _cbc_hard_max_encoded to 2000000
    set _cbc_hard_max_decoded to 1000000
    set _cbc_hard_max_chunk_size to 500000
    set _cbc_hard_max_preflight_chunk_size to 4096
    set _cbc_hard_max_option_length to 64
    set _cbc_hard_max_option_depth to 8
    // Internal effective minimums clamp caller-supplied micro chunk settings
    // without changing the caller-visible policy record. These bounds cap the
    // number of native calls, slices, and merge intermediates independent of
    // how small chunk_size/preflight_chunk_size are configured.
    set _cbc_min_effective_chunk_size to 4096
    set _cbc_min_effective_preflight_chunk_size to 1024
    set _cbc_decode_piece_chars to 4096
    // Strict option records are tiny by design. Cap key count and total
    // visited nodes before walking nested records so wide or deeply branching
    // records cannot force unbounded task-stack allocation or CPU work.
    set _cbc_max_option_keys to 64
    set _cbc_max_option_nodes to 256
    // Single source of truth for the fixed limit-policy schema. Every
    // validation, merge, completeness, and ceiling path iterates this list so
    // adding/removing a limit field cannot silently drift between schemas.
    set _cbc_limit_keys to ["max_encode_bytes", "max_encoded_b64", "max_encoded_b32", "max_encoded_hex", "max_encoded", "max_decoded", "chunk_size", "preflight_chunk_size", "max_option_length", "max_option_depth"]
    // Module policy is one immutable complete record, replaced atomically.
    // Explicit per-call policy contexts (the optional trailing policy argument
    // on every codec/validator plus limit_context/with_limit_context) are
    // resolved against this record as a ceiling and can never mutate it.
    set _cbc_module_policy to {max_encode_bytes: _cbc_default_max_encode_bytes, max_encoded_b64: _cbc_default_max_encoded_b64, max_encoded_b32: _cbc_default_max_encoded_b32, max_encoded_hex: _cbc_default_max_encoded_hex, max_encoded: _cbc_default_max_encoded, max_decoded: _cbc_default_max_decoded, chunk_size: _cbc_default_chunk_size, preflight_chunk_size: _cbc_default_preflight_chunk_size, max_option_length: _cbc_default_max_option_length, max_option_depth: _cbc_default_max_option_depth}
    // Legacy scoped compatibility frames are tokenized by id; explicit
    // contexts cannot mutate this stack and are bounded by its ceiling.
    set _cbc_limit_scope_stack to collections.deque([])
    set _cbc_scope_counter to 0
    set _cbc_scope_ceiling_active to no
    set _cbc_scope_ceiling_policy to {max_encode_bytes: _cbc_default_max_encode_bytes, max_encoded_b64: _cbc_default_max_encoded_b64, max_encoded_b32: _cbc_default_max_encoded_b32, max_encoded_hex: _cbc_default_max_encoded_hex, max_encoded: _cbc_default_max_encoded, max_decoded: _cbc_default_max_decoded, chunk_size: _cbc_default_chunk_size, preflight_chunk_size: _cbc_default_preflight_chunk_size, max_option_length: _cbc_default_max_option_length, max_option_depth: _cbc_default_max_option_depth}
    // Private lazy runtime table for mutating scope-stack helpers. The
    // closures are never namespace members, so callbacks cannot call push/pop
    // or forge/restore scope frames and bypass active policy ceilings.
    set _cbc_limit_runtime to nothing
    // Out-of-band structured record for the most recent package failure.
    set _cbc_last_failure to nothing
    // All public APIs dispatch through a module-private closure table.
    // No _cbc_* helper or table is a module member, so importers cannot
    // call internal validation/failure primitives or mutate codec caches.
    set _cbc_runtime to nothing
    to get_limits()
        if _cbc_runtime is not nothing then
            set cbc_gl_dispatch to _cbc_runtime.get_limits
            give back cbc_gl_dispatch()
        end
        to _cbc_fail_code(code, reason)
            // Deterministic always-on failure primitive: assert(no, ...) raises a
            // catchable Runtime failure even when assertions are enabled, and the
            // missing-field fallback is an independent unconditional failure if a
            // host compiles assertions out. Non-input categories keep a stable
            // machine suffix for callers, while generic decoder wrappers read the
            // out-of-band structured record recorded here instead of parsing prose
            // or trusting attacker-influenced message text.
            if code is "input" then
                set cbc_fc_message to "crypto_base_codec: " + reason
            else
                set cbc_fc_message to "crypto_base_codec: " + reason + " [cbc_code=" + code + "]"
            end
            set _cbc_last_failure to {message: cbc_fc_message, code: code, reason: reason}
            // Missing-field lookup is the runtime's exact-message catchable
            // failure primitive; assert below remains an independent fail-closed
            // fallback if a permissive host ever returns from the lookup.
            set cbc_fc_abort to collections.field({}, cbc_fc_message)
            assert(no, "crypto_base_codec: internal failure primitive returned normally")
            give back cbc_fc_abort
        end
        to _cbc_fail(reason)
            give back _cbc_fail_code("input", reason)
        end
        to _cbc_fail_config(reason)
            give back _cbc_fail_code("config", reason)
        end
        to _cbc_fail_limit(reason)
            give back _cbc_fail_code("limit", reason)
        end
        to _cbc_fail_state(reason)
            give back _cbc_fail_code("state", reason)
        end
        to _cbc_rethrow_raw(message)
            // Preserve unexpected runtime failures without rewriting them into a
            // caller-blame malformed-input diagnostic.
            assert(no, message)
            give back collections.field({}, message)
        end
        to _cbc_take_failure()
            // Out-of-band package failure lookup. The failure primitive stores
            // this structured record immediately before raising; wrappers clear
            // it before entering a protected call. No exception prose is parsed,
            // so attacker-controlled input text containing package-like markers
            // can never be misclassified as a package failure by itself.
            set cbc_tf_record to _cbc_last_failure
            set _cbc_last_failure to nothing
            if cbc_tf_record is nothing then
                give back nothing
            end
            if not is_record(cbc_tf_record) then
                give back nothing
            end
            give back cbc_tf_record
        end
        to _cbc_is_positive_integer(value)
            if not is_number(value) then
                give back no
            end
            if value is not value then
                give back no
            end
            // Bound before floor so NaN, infinities, and huge values never reach
            // host floor/arithmetic paths.
            if value < 1 then
                give back no
            end
            if value > _cbc_max_safe_integer then
                give back no
            end
            if value - value is not 0 then
                give back no
            end
            // Redblue exposes one numeric representation, so fractional values are
            // what remain distinguishable; whole-number literals normalize to int.
            if value is not math.floor(value) then
                give back no
            end
            give back yes
        end
        to _cbc_limit_upper_bound(key)
            if key is "max_encode_bytes" then give back _cbc_hard_max_encode_bytes end
            if key is "max_encoded_b64" then give back _cbc_default_max_encoded_b64 end
            if key is "max_encoded_b32" then give back _cbc_default_max_encoded_b32 end
            if key is "max_encoded_hex" then give back _cbc_default_max_encoded_hex end
            if key is "max_encoded" then give back _cbc_hard_max_encoded end
            if key is "max_decoded" then give back _cbc_hard_max_decoded end
            if key is "chunk_size" then give back _cbc_hard_max_chunk_size end
            if key is "preflight_chunk_size" then give back _cbc_hard_max_preflight_chunk_size end
            if key is "max_option_length" then give back _cbc_hard_max_option_length end
            if key is "max_option_depth" then give back _cbc_hard_max_option_depth end
            give back 0
        end
        to _cbc_record_has_key(value, key)
            // Presence probe that never materializes the whole key list. Missing
            // fields raise a Runtime failure; a present field (even one holding
            // nothing) returns normally.
            try
                set cbc_rhk_probe to collections.field(value, key)
                give back yes
            catch cbc_rhk_problem
                give back no
            end
        end
        to _cbc_check_limits(options)
            if not is_record(options) then
                _cbc_fail_config("limits must be a record")
            end
            // Probe the fixed known schema and compare exact shape without
            // materializing the whole key list, so a wide untrusted record cannot
            // allocate an unbounded key list before rejection.
            set cbc_cl_names to []
            set cbc_cl_values to []
            for each cbc_cl_key in _cbc_limit_keys
                if _cbc_record_has_key(options, cbc_cl_key) is yes then
                    set cbc_cl_value to collections.field(options, cbc_cl_key)
                    set cbc_cl_names to push(cbc_cl_names, cbc_cl_key)
                    set cbc_cl_values to push(cbc_cl_values, cbc_cl_value)
                end
            end
            set cbc_cl_exact to collections.namedtuple(cbc_cl_names, cbc_cl_values)
            if options is not cbc_cl_exact then
                _cbc_fail_config("unknown limit option or limit option record exceeds maximum of " + to_text(_cbc_max_option_keys) + " keys")
            end
            for each cbc_cl_key in cbc_cl_names
                set cbc_cl_value to collections.field(options, cbc_cl_key)
                if _cbc_is_positive_integer(cbc_cl_value) is no then
                    _cbc_fail_config("limit option values must be positive whole numbers")
                end
                if cbc_cl_value > _cbc_limit_upper_bound(cbc_cl_key) then
                    _cbc_fail_config("limit option values must be positive whole numbers within supported bounds")
                end
            end
        end
        to _cbc_policy_copy(policy)
            give back {max_encode_bytes: policy.max_encode_bytes, max_encoded_b64: policy.max_encoded_b64, max_encoded_b32: policy.max_encoded_b32, max_encoded_hex: policy.max_encoded_hex, max_encoded: policy.max_encoded, max_decoded: policy.max_decoded, chunk_size: policy.chunk_size, preflight_chunk_size: policy.preflight_chunk_size, max_option_length: policy.max_option_length, max_option_depth: policy.max_option_depth}
        end
        to _cbc_policy_defaults()
            give back {max_encode_bytes: _cbc_default_max_encode_bytes, max_encoded_b64: _cbc_default_max_encoded_b64, max_encoded_b32: _cbc_default_max_encoded_b32, max_encoded_hex: _cbc_default_max_encoded_hex, max_encoded: _cbc_default_max_encoded, max_decoded: _cbc_default_max_decoded, chunk_size: _cbc_default_chunk_size, preflight_chunk_size: _cbc_default_preflight_chunk_size, max_option_length: _cbc_default_max_option_length, max_option_depth: _cbc_default_max_option_depth}
        end
        to _cbc_policy_merge(base, options)
            // Validate first, then build a brand-new complete immutable policy
            // record. Validation failures leave both base and module policy
            // untouched. A scope may only tighten the captured base policy: any
            // option larger than the corresponding base value is rejected so
            // callbacks and set_limits can never widen a tightened scope.
            _cbc_check_limits(options)
            set cbc_pm_max_encode_bytes to base.max_encode_bytes
            set cbc_pm_max_encoded_b64 to base.max_encoded_b64
            set cbc_pm_max_encoded_b32 to base.max_encoded_b32
            set cbc_pm_max_encoded_hex to base.max_encoded_hex
            set cbc_pm_max_encoded to base.max_encoded
            set cbc_pm_max_decoded to base.max_decoded
            set cbc_pm_chunk_size to base.chunk_size
            set cbc_pm_preflight_chunk_size to base.preflight_chunk_size
            set cbc_pm_max_option_length to base.max_option_length
            set cbc_pm_max_option_depth to base.max_option_depth
            for each cbc_pm_key in _cbc_limit_keys
                if _cbc_record_has_key(options, cbc_pm_key) is yes then
                    set cbc_pm_value to math.floor(collections.field(options, cbc_pm_key))
                    set cbc_pm_base_value to collections.field(base, cbc_pm_key)
                    if cbc_pm_value > cbc_pm_base_value then
                        _cbc_fail_config("limit option values may not widen the active policy")
                    end
                    if cbc_pm_key is "max_encode_bytes" then
                        set cbc_pm_max_encode_bytes to cbc_pm_value
                    else if cbc_pm_key is "max_encoded_b64" then
                        set cbc_pm_max_encoded_b64 to cbc_pm_value
                    else if cbc_pm_key is "max_encoded_b32" then
                        set cbc_pm_max_encoded_b32 to cbc_pm_value
                    else if cbc_pm_key is "max_encoded_hex" then
                        set cbc_pm_max_encoded_hex to cbc_pm_value
                    else if cbc_pm_key is "max_encoded" then
                        set cbc_pm_max_encoded to cbc_pm_value
                    else if cbc_pm_key is "max_decoded" then
                        set cbc_pm_max_decoded to cbc_pm_value
                    else if cbc_pm_key is "chunk_size" then
                        set cbc_pm_chunk_size to cbc_pm_value
                    else if cbc_pm_key is "preflight_chunk_size" then
                        set cbc_pm_preflight_chunk_size to cbc_pm_value
                    else if cbc_pm_key is "max_option_length" then
                        set cbc_pm_max_option_length to cbc_pm_value
                    else if cbc_pm_key is "max_option_depth" then
                        set cbc_pm_max_option_depth to cbc_pm_value
                    end
                end
            end
            give back {max_encode_bytes: cbc_pm_max_encode_bytes, max_encoded_b64: cbc_pm_max_encoded_b64, max_encoded_b32: cbc_pm_max_encoded_b32, max_encoded_hex: cbc_pm_max_encoded_hex, max_encoded: cbc_pm_max_encoded, max_decoded: cbc_pm_max_decoded, chunk_size: cbc_pm_chunk_size, preflight_chunk_size: cbc_pm_preflight_chunk_size, max_option_length: cbc_pm_max_option_length, max_option_depth: cbc_pm_max_option_depth}
        end
        to _cbc_policy_require_complete(policy)
            // Check completeness by probing the fixed schema without touching
            // absent fields or materializing the full key list.
            set cbc_prc_count to 0
            for each cbc_prc_key in _cbc_limit_keys
                if _cbc_record_has_key(policy, cbc_prc_key) is yes then
                    set cbc_prc_count to cbc_prc_count + 1
                end
            end
            if cbc_prc_count is not length(_cbc_limit_keys) then
                _cbc_fail_config("limit context is incomplete")
            end
        end
        to _cbc_policy_check_within(policy, ceiling)
            // An explicit policy used as a scope or inside a tightened active
            // scope must fit inside its ceiling field by field. This prevents a
            // callback from reconstructing a wider context from defaults and
            // installing it for default calls or threading it into a codec.
            if policy.max_encode_bytes > ceiling.max_encode_bytes then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.max_encoded_b64 > ceiling.max_encoded_b64 then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.max_encoded_b32 > ceiling.max_encoded_b32 then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.max_encoded_hex > ceiling.max_encoded_hex then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.max_encoded > ceiling.max_encoded then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.max_decoded > ceiling.max_decoded then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.chunk_size > ceiling.chunk_size then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.preflight_chunk_size > ceiling.preflight_chunk_size then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.max_option_length > ceiling.max_option_length then
                _cbc_fail_config("limit context may not widen the active policy")
            end
            if policy.max_option_depth > ceiling.max_option_depth then
                _cbc_fail_config("limit context may not widen the active policy")
            end
        end
        to _cbc_policy_check_ceiling(policy)
            _cbc_policy_check_within(policy, _cbc_scope_ceiling_policy)
        end
        to _cbc_policy_resolve(policy)
            if policy is nothing then
                // Always hand callers an independent copy of the mutable
                // module-wide policy record. Callers may retain or mutate the
                // returned record without altering module state or another call.
                give back _cbc_policy_copy(_cbc_module_policy)
            end
            if not is_record(policy) then
                _cbc_fail_config("limit context must be a record")
            end
            // Validate complete explicit context shape and bounds, then enforce
            // the active module policy and any installed scope ceiling so
            // explicit calls cannot bypass top-level or scoped set_limits.
            _cbc_check_limits(policy)
            _cbc_policy_require_complete(policy)
            // Every explicit policy must fit inside the current module policy
            // (which reflects top-level set_limits and any active scope base or
            // tightened set_limits) and, inside a scope, the installed ceiling.
            _cbc_policy_check_within(policy, _cbc_module_policy)
            if _cbc_scope_ceiling_active is yes then
                _cbc_policy_check_ceiling(policy)
            end
            give back _cbc_policy_copy(policy)
        end
        to _cbc_effective_max_encoded(per_codec_limit, policy)
            set cbc_eme_policy to _cbc_policy_resolve(policy)
            if cbc_eme_policy.max_encoded < per_codec_limit then
                give back cbc_eme_policy.max_encoded
            end
            give back per_codec_limit
        end
        to _cbc_effective_chunk_size(policy)
            // Clamp only the internal granularity; get_limits() still exposes the
            // caller's configured value.
            set cbc_ecs_policy to _cbc_policy_resolve(policy)
            if cbc_ecs_policy.chunk_size < _cbc_min_effective_chunk_size then
                give back _cbc_min_effective_chunk_size
            end
            give back cbc_ecs_policy.chunk_size
        end
        to _cbc_effective_preflight_chunk_size(policy)
            set cbc_eps_policy to _cbc_policy_resolve(policy)
            if cbc_eps_policy.preflight_chunk_size < _cbc_min_effective_preflight_chunk_size then
                give back _cbc_min_effective_preflight_chunk_size
            end
            give back cbc_eps_policy.preflight_chunk_size
        end
        to cbc_get_limits_impl()
            give back _cbc_policy_copy(_cbc_module_policy)
        end
        to limit_context(options)
            // Explicit contexts always start from the shipped defaults. Options
            // may only tighten those defaults; later resolution enforces the
            // current module policy and active scope ceiling as upper bounds.
            if options is nothing then
                give back _cbc_policy_defaults()
            end
            give back _cbc_policy_merge(_cbc_policy_defaults(), options)
        end
        to _cbc_ensure_limit_runtime()
            // Define scope mutators as nested closures stored only in module
            // private state. No _cbc_push_scope/_cbc_pop_scope module function
            // exists, so module consumers and callbacks cannot invoke them.
            if _cbc_limit_runtime is not nothing then
                give back nothing
            end
            to cbc_push_scope_impl(base, policy, previous, ceiling)
                set _cbc_limit_scope_stack to collections.push_right(_cbc_limit_scope_stack, {base: _cbc_policy_copy(base), policy: _cbc_policy_copy(policy), previous: _cbc_policy_copy(previous), previous_ceiling: _cbc_scope_ceiling_active, previous_ceiling_policy: _cbc_policy_copy(_cbc_scope_ceiling_policy)})
                if ceiling is yes then
                    set _cbc_scope_ceiling_active to yes
                    set _cbc_scope_ceiling_policy to _cbc_policy_copy(policy)
                end
                give back nothing
            end
            to cbc_pop_scope_impl()
                // Legacy compatibility scopes are strictly LIFO in synchronous
                // Redblue execution. Pop only the top frame and restore the exact
                // snapshot captured before that scope; nested calls cannot overwrite
                // an outer caller's restoration state because no per-call local is
                // consulted after the callback returns.
                if length(_cbc_limit_scope_stack) is 0 then
                    _cbc_fail_state("limit scope stack underflow")
                end
                set cbc_ps_popped to collections.pop_right(_cbc_limit_scope_stack)
                set _cbc_limit_scope_stack to cbc_ps_popped.deque
                set cbc_ps_frame to cbc_ps_popped.value
                set _cbc_scope_ceiling_active to cbc_ps_frame.previous_ceiling
                set _cbc_scope_ceiling_policy to _cbc_policy_copy(cbc_ps_frame.previous_ceiling_policy)
                set _cbc_module_policy to _cbc_policy_copy(cbc_ps_frame.previous)
                give back _cbc_policy_copy(_cbc_module_policy)
            end
            set _cbc_limit_runtime to {push_scope: cbc_push_scope_impl, pop_scope: cbc_pop_scope_impl}
            give back nothing
        end
        to with_limit_context(options, action)
            // Safe scoped policy: builds an immutable context from defaults,
            // installs it as the active module policy for the callback so default
            // calls inside the callback are bounded by it, and restores the
            // previous module policy in finally. set_limits may only tighten the
            // active context and reset_limits restores the context itself.
            set cbc_wlc_context to limit_context(options)
            _cbc_policy_check_within(cbc_wlc_context, _cbc_module_policy)
            if _cbc_scope_ceiling_active is yes then
                _cbc_policy_check_ceiling(cbc_wlc_context)
            end
            set cbc_wlc_previous to _cbc_policy_copy(_cbc_module_policy)
            _cbc_ensure_limit_runtime()
            set cbc_wlc_push to _cbc_limit_runtime.push_scope
            set cbc_wlc_pop to _cbc_limit_runtime.pop_scope
            cbc_wlc_push(cbc_wlc_context, cbc_wlc_context, cbc_wlc_previous, yes)
            set _cbc_module_policy to _cbc_policy_copy(cbc_wlc_context)
            try
                give back action(_cbc_policy_copy(cbc_wlc_context))
            finally
                set cbc_wlc_restored to cbc_wlc_pop()
            end
        end
        to with_limit_policy(policy, action)
            // Explicit policy API: never fall back to mutable module-wide state.
            // Installs the validated explicit policy as the active module policy
            // for the callback and restores the previous snapshot in finally so
            // mutations cannot escape the callback.
            if policy is nothing then
                _cbc_fail_config("limit context must be a record")
            end
            set cbc_wlp_checked to _cbc_policy_resolve(policy)
            set cbc_wlp_previous to _cbc_policy_copy(_cbc_module_policy)
            _cbc_ensure_limit_runtime()
            set cbc_wlp_push to _cbc_limit_runtime.push_scope
            set cbc_wlp_pop to _cbc_limit_runtime.pop_scope
            cbc_wlp_push(cbc_wlp_checked, cbc_wlp_checked, cbc_wlp_previous, yes)
            set _cbc_module_policy to _cbc_policy_copy(cbc_wlp_checked)
            try
                give back action(_cbc_policy_copy(cbc_wlp_checked))
            finally
                set cbc_wlp_restored to cbc_wlp_pop()
            end
        end
        to set_limits(options)
            // Legacy mutable API: updates may only tighten the active policy.
            // Inside a callback scope the update is bounded by the scope base and
            // is discarded when the scope exits.
            set cbc_sl_next to _cbc_policy_merge(_cbc_module_policy, options)
            set _cbc_module_policy to cbc_sl_next
            // Tighten any active scope ceiling alongside the module policy so an
            // explicit complete policy equal to the pre-tightening scope limit
            // cannot bypass set_limits inside a scope.
            if _cbc_scope_ceiling_active is yes then
                set _cbc_scope_ceiling_policy to _cbc_policy_copy(cbc_sl_next)
            end
            give back _cbc_policy_copy(_cbc_module_policy)
        end
        to reset_limits()
            // Inside a callback scope reset restores the captured scope base, not
            // process defaults, so it cannot widen past a parent scope. At top
            // level it restores shipped defaults.
            if length(_cbc_limit_scope_stack) is 0 then
                set _cbc_module_policy to _cbc_policy_defaults()
                give back _cbc_policy_copy(_cbc_module_policy)
            end
            set cbc_rl_popped to collections.pop_right(_cbc_limit_scope_stack)
            set cbc_rl_frame to cbc_rl_popped.value
            set cbc_rl_stack to cbc_rl_popped.deque
            set _cbc_limit_scope_stack to collections.push_right(cbc_rl_stack, cbc_rl_frame)
            set _cbc_module_policy to _cbc_policy_copy(cbc_rl_frame.base)
            if _cbc_scope_ceiling_active is yes then
                set _cbc_scope_ceiling_policy to _cbc_policy_copy(cbc_rl_frame.base)
            end
            give back _cbc_policy_copy(_cbc_module_policy)
        end
        to with_limits(options, action)
            // Legacy compatibility scope over the process-wide immutable policy
            // snapshot. It may only tighten the active policy and its snapshot is
            // restored even if the callback raises. Callers needing isolation
            // should use with_limit_context or pass an explicit policy record.
            set cbc_wl_previous to _cbc_policy_copy(_cbc_module_policy)
            set cbc_wl_next to _cbc_policy_merge(cbc_wl_previous, options)
            _cbc_ensure_limit_runtime()
            set cbc_wl_push to _cbc_limit_runtime.push_scope
            set cbc_wl_pop to _cbc_limit_runtime.pop_scope
            cbc_wl_push(cbc_wl_next, cbc_wl_next, cbc_wl_previous, yes)
            set _cbc_module_policy to _cbc_policy_copy(cbc_wl_next)
            try
                // Never expose the live module policy record to user code. A
                // callback may mutate its argument record, so it receives a
                // private snapshot and cannot corrupt module state or the scope
                // restoration frame.
                give back action(_cbc_policy_copy(cbc_wl_next))
            finally
                set cbc_wl_restored to cbc_wl_pop()
            end
        end
        to scoped_limits(options, action)
            give back with_limits(options, action)
        end
        to _cbc_utf8_bytes_within(value, limit, policy)
            set cbc_lp__cbc_utf8_bytes_within to _cbc_policy_resolve(policy)
            // Distinguish malformed text conversion failures from byte-cap
            // overflow so callers can report invalid input instead of a misleading
            // resource-limit diagnostic.
            set cbc_uw_chars to length(value)
            set cbc_uw_offset to 0
            set cbc_uw_total to 0
            set cbc_uw_over to no
            while cbc_uw_offset < cbc_uw_chars
                set cbc_uw_take to _cbc_effective_preflight_chunk_size(cbc_lp__cbc_utf8_bytes_within)
                if cbc_uw_offset + cbc_uw_take > cbc_uw_chars then
                    set cbc_uw_take to cbc_uw_chars - cbc_uw_offset
                end
                // While inside the byte budget, clamp each conversion to a
                // quarter of the remaining budget so multibyte input cannot
                // force four times the configured allocation in one chunk.
                // Once over budget, keep scanning in bounded preflight chunks
                // without allocating more than that chunk, so a malformed
                // sequence later in over-cap text is still classified as
                // invalid UTF-8 rather than a resource-limit failure.
                if cbc_uw_over is no then
                    set cbc_uw_remaining to limit - cbc_uw_total
                    if cbc_uw_remaining <= 0 then
                        set cbc_uw_over to yes
                    else
                        set cbc_uw_budget_take to math.floor(cbc_uw_remaining / 4)
                        if cbc_uw_budget_take < 1 then
                            set cbc_uw_budget_take to 1
                        end
                        if cbc_uw_take > cbc_uw_budget_take then
                            set cbc_uw_take to cbc_uw_budget_take
                        end
                    end
                end
                set cbc_uw_piece to text.slice(value, cbc_uw_offset, cbc_uw_take)
                set cbc_uw_ok to yes
                try
                    set cbc_uw_codes to bytes.from_text(cbc_uw_piece)
                catch cbc_uw_problem
                    set cbc_uw_ok to no
                end
                if cbc_uw_ok is no then
                    give back "invalid"
                end
                set cbc_uw_total to cbc_uw_total + length(cbc_uw_codes)
                if cbc_uw_total > limit then
                    set cbc_uw_over to yes
                end
                set cbc_uw_offset to cbc_uw_offset + cbc_uw_take
            end
            if cbc_uw_over is yes then
                give back "too_large"
            end
            give back "ok"
        end
        to _cbc_utf8_failure_reason(status, limit, label)
            if status is "invalid" then
                give back label + " must be valid UTF-8 text"
            end
            give back label + " must be at most " + to_text(limit) + " bytes"
        end
        to _cbc_check_utf8_bytes(value, limit, label, policy)
            set cbc_lp__cbc_check_utf8_bytes to _cbc_policy_resolve(policy)
            set cbc_cu_status to _cbc_utf8_bytes_within(value, limit, cbc_lp__cbc_check_utf8_bytes)
            if cbc_cu_status is "ok" then
                give back nothing
            end
            if cbc_cu_status is "invalid" then
                _cbc_fail_code("input", _cbc_utf8_failure_reason(cbc_cu_status, limit, label))
            end
            _cbc_fail_limit(_cbc_utf8_failure_reason(cbc_cu_status, limit, label))
        end
        to _cbc_check_config_utf8_bytes(value, limit, label, policy)
            // Configuration strings are caller options, not encoded input or
            // resource usage. Malformed UTF-8 and byte-cap overflow in options
            // must surface as config-category failures through every wrapper.
            set cbc_lp__cbc_check_config_utf8_bytes to _cbc_policy_resolve(policy)
            set cbc_ccu_status to _cbc_utf8_bytes_within(value, limit, cbc_lp__cbc_check_config_utf8_bytes)
            if cbc_ccu_status is "ok" then
                give back nothing
            end
            _cbc_fail_config(_cbc_utf8_failure_reason(cbc_ccu_status, limit, label))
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
        to _cbc_ct_gt0(d)
            // Branchless > 0 indicator without epsilon arithmetic: for positive
            // finite d the ratio d/(|d|+1) lies strictly in (0, 1), for d = 0 it
            // is 0, and for negative d it lies in (-1, 0); math.ceil therefore
            // yields exactly 1, 0, 0 respectively.
            give back math.ceil(d / (math.abs(d) + 1))
        end
        to _cbc_ct_range(x, lo, hi)
            // Branchless inclusive range indicator over integer values. The
            // whole-number factor rejects fractions (including sub-epsilon ones)
            // without relying on an epsilon-scaled denominator.
            give back _cbc_ct_gt0(x - lo + 1) * _cbc_ct_gt0(hi - x + 1) * (1 - _cbc_ct_gt0(math.abs(x - math.floor(x))))
        end
        to _cbc_ct_eq(a, b)
            // Branchless integer equality indicator.
            give back 1 - _cbc_ct_gt0(math.abs(a - b))
        end
        to _cbc_ct_byte_mask(value)
            // Exact 1/0 mask for "whole number in 0..255" using branchless range
            // and whole-number arithmetic for all numeric byte candidates. Type
            // and non-finite shape guards are outside the constant-time secret
            // byte domain; valid byte values execute no value-dependent branch.
            if not is_number(value) then
                give back 0
            end
            if value is not value then
                give back 0
            end
            if value > _cbc_max_safe_integer or value < -_cbc_max_safe_integer then
                give back 0
            end
            give back _cbc_ct_range(value, 0, 255)
        end
        to _cbc_is_byte(value)
            if _cbc_ct_byte_mask(value) is 1 then
                give back yes
            end
            give back no
        end
        to _cbc_bytes(data, label, policy)
            set cbc_lp__cbc_bytes to _cbc_policy_resolve(policy)
            if is_text(data) then
                // Classify UTF-8 validity and the byte budget in one pass
                // before any character-count shortcut. Malformed text longer
                // than the cap must still report malformed input, never a
                // resource-limit failure; valid over-cap text reports the cap.
                _cbc_check_utf8_bytes(data, cbc_lp__cbc_bytes.max_encode_bytes, label, cbc_lp__cbc_bytes)
                set cbc_b_text to bytes.from_text(data)
                give back cbc_b_text
            end
            if not is_list(data) then
                _cbc_fail(label + " must be text or a list of byte values")
            end
            if length(data) > cbc_lp__cbc_bytes.max_encode_bytes then
                _cbc_fail_limit(label + " must be at most " + to_text(cbc_lp__cbc_bytes.max_encode_bytes) + " bytes")
            end
            set cbc_b_copy to []
            set cbc_b_index to 0
            while cbc_b_index < length(data)
                set cbc_b_value to data[cbc_b_index]
                if not _cbc_is_byte(cbc_b_value) then
                    _cbc_fail("byte at index " + to_text(cbc_b_index) + " must be a whole number from 0 to 255")
                end
                // Normalize accepted whole-number spellings (including -0.0)
                // to canonical integer byte values before handing them to
                // native encoders, so no host coercion or type differential can
                // observe the caller's numeric representation.
                set cbc_b_whole to math.floor(cbc_b_value) + 0
                append("cbc_b_copy", cbc_b_whole)
                set cbc_b_index to cbc_b_index + 1
            end
            give back cbc_b_copy
        end
        to _cbc_best_effort_compare(left, right)
            // Best-effort variable-length comparison used only by the explicitly
            // non-constant-time legacy helper. Security APIs must not call this.
            set cbc_cc_left_length to length(left)
            set cbc_cc_right_length to length(right)
            set cbc_cc_length_delta to cbc_cc_left_length - cbc_cc_right_length
            set cbc_cc_difference to math.abs(cbc_cc_length_delta)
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
                set cbc_cc_difference to cbc_cc_difference + math.abs(cbc_cc_delta)
                set cbc_cc_index to cbc_cc_index + 1
            end
            if cbc_cc_difference is 0 then
                give back yes
            end
            give back no
        end
        to _cbc_constant_bytes_compare(left, right)
            // Fixed-length byte comparison: caller guarantees equal-length valid
            // byte lists, so the loop count and every operation are independent of
            // byte values. No UTF-8 conversion, option parsing, copying, or early
            // content-dependent exits occur here.
            set cbc_ccb_length to length(left)
            set cbc_ccb_difference to 0
            set cbc_ccb_index to 0
            while cbc_ccb_index < cbc_ccb_length
                // Accepted whole-number byte spellings were validated above.
                // Normalize with pure arithmetic (+ 0 converts -0 to +0) and no
                // per-value branch so zero and non-zero bytes execute the same
                // instruction path.
                set cbc_ccb_left to math.floor(left[cbc_ccb_index]) + 0
                set cbc_ccb_right to math.floor(right[cbc_ccb_index]) + 0
                set cbc_ccb_delta to cbc_ccb_left - cbc_ccb_right
                set cbc_ccb_difference to cbc_ccb_difference + math.abs(cbc_ccb_delta)
                set cbc_ccb_index to cbc_ccb_index + 1
            end
            if cbc_ccb_difference is 0 then
                give back yes
            end
            give back no
        end
        to _cbc_validate_fixed_bytes(value, label)
            if not is_list(value) then
                _cbc_fail(label + " must be a list of byte values")
            end
            // Accumulate value-validity masks without per-byte value branches so
            // fixed-length comparison/validation paths stay timing-uniform for
            // equal-length valid byte lists.
            set cbc_vfb_bad to 0
            set cbc_vfb_index to 0
            while cbc_vfb_index < length(value)
                set cbc_vfb_element to value[cbc_vfb_index]
                set cbc_vfb_bad to cbc_vfb_bad + 1 - _cbc_ct_byte_mask(cbc_vfb_element)
                set cbc_vfb_index to cbc_vfb_index + 1
            end
            if cbc_vfb_bad is not 0 then
                _cbc_fail(label + " must be a list of byte values")
            end
        end
        to _cbc_validate_encoded_bytes(value, max_encoded)
            if not is_list(value) then
                _cbc_fail("encoded input must be a list of byte values")
            end
            if length(value) > max_encoded then
                _cbc_fail_limit("encoded input must be at most " + to_text(max_encoded) + " bytes")
            end
            _cbc_validate_fixed_bytes(value, "encoded input")
            give back yes
        end
        to _cbc_constant_time_bytes_eq_impl(first, second, resolved)
            // Canonical fixed-length byte-only comparison API. Inputs must be byte
            // lists of equal length; shape errors are outside the constant-time
            // contract, and no text/UTF-8 conversion or option parsing is done.
            // Enforce the effective byte cap before any full scan or comparison.
            if not is_list(first) then
                _cbc_fail("fixed comparison input must be a list of byte values")
            end
            if not is_list(second) then
                _cbc_fail("fixed comparison input must be a list of byte values")
            end
            set cbc_ccbe_cap to resolved.max_encode_bytes
            if resolved.max_decoded < cbc_ccbe_cap then
                set cbc_ccbe_cap to resolved.max_decoded
            end
            if length(first) > cbc_ccbe_cap then
                _cbc_fail_limit("fixed comparison input must be at most " + to_text(cbc_ccbe_cap) + " bytes")
            end
            if length(second) > cbc_ccbe_cap then
                _cbc_fail_limit("fixed comparison input must be at most " + to_text(cbc_ccbe_cap) + " bytes")
            end
            _cbc_validate_fixed_bytes(first, "fixed comparison input")
            _cbc_validate_fixed_bytes(second, "fixed comparison input")
            if length(first) is not length(second) then
                _cbc_fail("fixed comparison inputs must have equal length")
            end
            give back _cbc_constant_bytes_compare(first, second)
        end
        to constant_time_bytes_eq(first, second, policy)
            set cbc_ccbe_policy to _cbc_policy_resolve(policy)
            give back _cbc_constant_time_bytes_eq_impl(first, second, cbc_ccbe_policy)
        end
        to constant_time_eq_bytes(first, second, policy)
            give back constant_time_bytes_eq(first, second, policy)
        end
        to best_effort_eq(first, second, policy)
            set cbc_lp_best_effort_eq to _cbc_policy_resolve(policy)
            // Legacy compatibility comparison helper. This is explicitly
            // best-effort, not constant-time: it accepts mixed text/byte inputs and
            // performs UTF-8 conversion and validation whose cost and length are
            // observable. Use constant_time_bytes_eq for fixed-length byte secrets.
            set cbc_cte_first to _cbc_bytes(first, "comparison input", cbc_lp_best_effort_eq)
            set cbc_cte_second to _cbc_bytes(second, "comparison input", cbc_lp_best_effort_eq)
            give back _cbc_best_effort_compare(cbc_cte_first, cbc_cte_second)
        end
        to constant_time_eq(first, second, policy)
            // Fixed-length byte-only security API. Legacy mixed text/byte
            // comparisons remain available only under the explicit best_effort_eq
            // name. Shape errors fail closed outside the constant-time contract.
            set cbc_cte_policy to _cbc_policy_resolve(policy)
            give back _cbc_constant_time_bytes_eq_impl(first, second, cbc_cte_policy)
        end
        to _cbc_text(value, label, max_encoded, policy)
            set cbc_lp__cbc_text to _cbc_policy_resolve(policy)
            if not is_text(value) then
                _cbc_fail(label + " must be text")
            end
            if length(value) > max_encoded then
                // Preflight UTF-8 within the byte budget before reporting the
                // character cap so overlong malformed text takes the malformed
                // input path instead of being misclassified as a limit failure.
                set cbc_t_status to _cbc_utf8_bytes_within(value, max_encoded, cbc_lp__cbc_text)
                if cbc_t_status is "invalid" then
                    _cbc_fail(label + " must be valid UTF-8 text")
                end
                _cbc_fail_limit(label + " must be at most " + to_text(max_encoded) + " characters")
            end
            // Decoders validate UTF-8 and the ASCII alphabet together in bounded
            // chunks (failing on the first non-ASCII symbol) so valid multibyte
            // text over the byte budget is still classified as malformed input,
            // without materializing or scanning four times the configured budget.
            give back value
        end
        to _cbc_strict_flag(value, policy)
            set cbc_lp__cbc_strict_flag to _cbc_policy_resolve(policy)
            give back _cbc_strict_flag_depth(value, 0, cbc_lp__cbc_strict_flag)
        end
        to _cbc_options_present(value)
            // An empty record means "no options supplied". Strict option
            // records are validated by _cbc_strict_flag_depth before this check,
            // so only the known keys strict/canonical can be present here. Probe
            // them directly instead of materializing the full key list.
            if value is nothing then
                give back no
            end
            if is_record(value) then
                if _cbc_record_has_key(value, "strict") is yes or _cbc_record_has_key(value, "canonical") is yes then
                    give back yes
                end
                give back no
            end
            give back yes
        end
        to _cbc_bounded_option_keys(value, label)
            // Strict container boundary: probe the fixed strict/canonical schema
            // and reject unknown/wider records through exact comparison without
            // materializing the full key list, bounding allocation for wide records.
            if not is_record(value) then
                _cbc_fail_config(label + " must be a record")
            end
            set cbc_bok_names to []
            set cbc_bok_values to []
            if _cbc_record_has_key(value, "strict") is yes then
                set cbc_bok_names to push(cbc_bok_names, "strict")
                set cbc_bok_values to push(cbc_bok_values, collections.field(value, "strict"))
            end
            if _cbc_record_has_key(value, "canonical") is yes then
                set cbc_bok_names to push(cbc_bok_names, "canonical")
                set cbc_bok_values to push(cbc_bok_values, collections.field(value, "canonical"))
            end
            set cbc_bok_exact to collections.namedtuple(cbc_bok_names, cbc_bok_values)
            if value is not cbc_bok_exact then
                _cbc_fail_config("unknown strict option or strict option record exceeds maximum of " + to_text(_cbc_max_option_keys) + " keys")
            end
            give back cbc_bok_names
        end
        to _cbc_strict_flag_depth(value, depth, policy)
            set cbc_lp__cbc_strict_flag_depth to _cbc_policy_resolve(policy)
            // Module function locals are shared across call frames, so recursion
            // would let a child record overwrite the parent's in-flight seen/value
            // state and silently downgrade conflicting options. Parse iteratively
            // with explicit task/result stacks instead: every frame owns its own
            // record task, making conflicts deterministic and key-order independent.
            set cbc_sfd_stack to collections.deque([{kind: "visit", value: value, depth: depth}])
            set cbc_sfd_results to collections.deque()
            set cbc_sfd_nodes to 0
            while length(cbc_sfd_stack) is greater than 0
                set cbc_sfd_popped to collections.pop_right(cbc_sfd_stack)
                set cbc_sfd_task to cbc_sfd_popped.value
                set cbc_sfd_stack to cbc_sfd_popped.deque
                set cbc_sfd_nodes to cbc_sfd_nodes + 1
                if cbc_sfd_nodes > _cbc_max_option_nodes then
                    _cbc_fail_config("strict option record exceeds maximum of " + to_text(_cbc_max_option_nodes) + " nodes")
                end
                if cbc_sfd_task.kind is "visit" then
                    set cbc_sfd_value to cbc_sfd_task.value
                    if cbc_sfd_value is nothing then
                        set cbc_sfd_results to collections.push_right(cbc_sfd_results, no)
                    else if cbc_sfd_value is yes then
                        set cbc_sfd_results to collections.push_right(cbc_sfd_results, yes)
                    else if cbc_sfd_value is no then
                        set cbc_sfd_results to collections.push_right(cbc_sfd_results, no)
                    else if is_record(cbc_sfd_value) then
                        if cbc_sfd_task.depth >= cbc_lp__cbc_strict_flag_depth.max_option_depth then
                            _cbc_fail_config("strict option record nesting exceeds " + to_text(cbc_lp__cbc_strict_flag_depth.max_option_depth) + " levels")
                        end
                        set cbc_sfd_names to _cbc_bounded_option_keys(cbc_sfd_value, "strict option record")
                        set cbc_sfd_stack to collections.push_right(cbc_sfd_stack, {kind: "record", names: cbc_sfd_names, count: length(cbc_sfd_names)})
                        set cbc_sfd_index to length(cbc_sfd_names) - 1
                        while cbc_sfd_index is greater than or equal to 0
                            set cbc_sfd_key to cbc_sfd_names[cbc_sfd_index]
                            if not is_text(cbc_sfd_key) then
                                _cbc_fail_config("strict option record keys must be text")
                            end
                            if cbc_sfd_key is not "strict" and cbc_sfd_key is not "canonical" then
                                _cbc_fail_config("unknown strict option")
                            end
                            set cbc_sfd_stack to collections.push_right(cbc_sfd_stack, {kind: "visit", value: collections.field(cbc_sfd_value, cbc_sfd_key), depth: cbc_sfd_task.depth + 1})
                            set cbc_sfd_index to cbc_sfd_index - 1
                        end
                    else if not is_text(cbc_sfd_value) then
                        _cbc_fail_config("strict option must be yes, no, strict, or canonical")
                    else if length(cbc_sfd_value) > cbc_lp__cbc_strict_flag_depth.max_option_length then
                        _cbc_fail_config("strict option must be yes, no, strict, or canonical")
                    else
                        _cbc_check_config_utf8_bytes(cbc_sfd_value, cbc_lp__cbc_strict_flag_depth.max_option_length, "strict option", cbc_lp__cbc_strict_flag_depth)
                        set cbc_sfd_text to text.lowercase(_cbc_trim_ascii_spaces(cbc_sfd_value))
                        if cbc_sfd_text is "yes" or cbc_sfd_text is "true" or cbc_sfd_text is "on" or cbc_sfd_text is "strict" or cbc_sfd_text is "canonical" then
                            set cbc_sfd_results to collections.push_right(cbc_sfd_results, yes)
                        else if cbc_sfd_text is "no" or cbc_sfd_text is "false" or cbc_sfd_text is "off" or cbc_sfd_text is "lenient" or cbc_sfd_text is "auto" or cbc_sfd_text is "default" then
                            set cbc_sfd_results to collections.push_right(cbc_sfd_results, no)
                        else
                            _cbc_fail_config("unknown strict option")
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
                            _cbc_fail_config("conflicting strict and canonical options")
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
        to _cbc_mode(mode, options, policy)
            set cbc_lp__cbc_mode to _cbc_policy_resolve(policy)
            set cbc_m_strict to _cbc_strict_flag(options, cbc_lp__cbc_mode)
            set cbc_m_options_present to _cbc_options_present(options)
            if mode is nothing then
                give back ["bytes", cbc_m_strict]
            end
            if not is_text(mode) then
                _cbc_fail_config("output mode must be text or bytes")
            end
            if length(mode) > cbc_lp__cbc_mode.max_option_length then
                _cbc_fail_config("output mode must be text or bytes")
            end
            _cbc_check_config_utf8_bytes(mode, cbc_lp__cbc_mode.max_option_length, "output mode", cbc_lp__cbc_mode)
            set cbc_m_text to text.lowercase(_cbc_trim_ascii_spaces(mode))
            if cbc_m_text is "" then
                _cbc_fail_config("output mode must be text or bytes")
            end
            // Reject leading/trailing empty tokens before split so runtimes that
            // discard trailing empty segments cannot silently accept them.
            if text.slice(cbc_m_text, 0, 1) is "," or text.slice(cbc_m_text, length(cbc_m_text) - 1, 1) is "," then
                _cbc_fail_config("output mode must be text or bytes")
            end
            set cbc_m_kind to ""
            set cbc_m_found_mode to no
            set cbc_m_seen_modifier to no
            set cbc_m_modifier to no
            for each cbc_m_token in text.split(cbc_m_text, ",")
                set cbc_m_part to _cbc_trim_ascii_spaces(cbc_m_token)
                if cbc_m_part is "" then
                    _cbc_fail_config("output mode must be text or bytes")
                end
                if cbc_m_part is "strict" or cbc_m_part is "canonical" then
                    if cbc_m_seen_modifier is yes then
                        _cbc_fail_config("conflicting strict options in output mode")
                    end
                    set cbc_m_seen_modifier to yes
                    set cbc_m_modifier to yes
                else if cbc_m_part is "lenient" then
                    if cbc_m_seen_modifier is yes then
                        _cbc_fail_config("conflicting strict options in output mode")
                    end
                    set cbc_m_seen_modifier to yes
                    set cbc_m_modifier to no
                else if cbc_m_part is "bytes" or cbc_m_part is "byte" or cbc_m_part is "list" then
                    if cbc_m_found_mode is yes then
                        _cbc_fail_config("output mode must be text or bytes")
                    end
                    set cbc_m_kind to "bytes"
                    set cbc_m_found_mode to yes
                else if cbc_m_part is "text" or cbc_m_part is "string" then
                    if cbc_m_found_mode is yes then
                        _cbc_fail_config("output mode must be text or bytes")
                    end
                    set cbc_m_kind to "text"
                    set cbc_m_found_mode to yes
                else if cbc_m_part is "auto" then
                    if cbc_m_found_mode is yes then
                        _cbc_fail_config("output mode must be text or bytes")
                    end
                    set cbc_m_kind to "auto"
                    set cbc_m_found_mode to yes
                else
                    _cbc_fail_config("output mode must be text or bytes")
                end
            end
            if cbc_m_found_mode is no then
                set cbc_m_kind to "bytes"
            end
            if cbc_m_seen_modifier is yes then
                if cbc_m_options_present is yes and cbc_m_modifier is not cbc_m_strict then
                    _cbc_fail_config("conflicting strict and output mode options")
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
        to _cbc_pad_flag(pad, default, policy)
            set cbc_lp__cbc_pad_flag to _cbc_policy_resolve(policy)
            if pad is nothing then
                give back default
            end
            if pad is yes or pad is no then
                give back pad
            end
            if not is_text(pad) then
                _cbc_fail_config("padding option must be yes, no, or a padding name")
            end
            if length(pad) > cbc_lp__cbc_pad_flag.max_option_length then
                _cbc_fail_config("padding option must be yes, no, or a padding name")
            end
            _cbc_check_config_utf8_bytes(pad, cbc_lp__cbc_pad_flag.max_option_length, "padding option", cbc_lp__cbc_pad_flag)
            set cbc_pf_text to text.lowercase(_cbc_trim_ascii_spaces(pad))
            if cbc_pf_text is "yes" or cbc_pf_text is "true" or cbc_pf_text is "on" or cbc_pf_text is "pad" or cbc_pf_text is "padded" or cbc_pf_text is "standard" then
                give back yes
            end
            if cbc_pf_text is "no" or cbc_pf_text is "false" or cbc_pf_text is "off" or cbc_pf_text is "raw" or cbc_pf_text is "unpadded" or cbc_pf_text is "nopad" or cbc_pf_text is "none" or cbc_pf_text is "nopadding" or cbc_pf_text is "without" then
                give back no
            end
            _cbc_fail_config("unknown padding option")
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
        to _cbc_copy_table(values)
            // Defensive snapshot: cache tables are never handed out as live
            // mutable references, even inside the module.
            set cbc_ct_out to []
            set cbc_ct_i to 0
            while cbc_ct_i < length(values)
                append("cbc_ct_out", values[cbc_ct_i])
                set cbc_ct_i to cbc_ct_i + 1
            end
            give back cbc_ct_out
        end
        to _cbc_pairs_b64url()
            if _cbc_b64url_pairs is nothing then
                set _cbc_b64url_pairs to _cbc_build_pair_table(_cbc_b64url_alphabet, 64)
            end
            give back _cbc_copy_table(_cbc_b64url_pairs)
        end
        to _cbc_pairs_b64()
            if _cbc_b64_pairs is nothing then
                set _cbc_b64_pairs to _cbc_build_pair_table(_cbc_b64_alphabet, 64)
            end
            give back _cbc_copy_table(_cbc_b64_pairs)
        end
        to _cbc_pairs_b32()
            if _cbc_b32_pairs is nothing then
                set _cbc_b32_pairs to _cbc_build_pair_table(_cbc_b32_alphabet, 32)
            end
            give back _cbc_copy_table(_cbc_b32_pairs)
        end
        to _cbc_pairs_b32hex()
            if _cbc_b32hex_pairs is nothing then
                set _cbc_b32hex_pairs to _cbc_build_pair_table(_cbc_b32hex_alphabet, 32)
            end
            give back _cbc_copy_table(_cbc_b32hex_pairs)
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
            give back _cbc_copy_table(_cbc_b64url_chars)
        end
        to _cbc_chars_b64()
            if _cbc_b64_chars is nothing then
                set _cbc_b64_chars to _cbc_build_char_table(_cbc_b64_alphabet)
            end
            give back _cbc_copy_table(_cbc_b64_chars)
        end
        to _cbc_chars_b32()
            if _cbc_b32_chars is nothing then
                set _cbc_b32_chars to _cbc_build_char_table(_cbc_b32_alphabet)
            end
            give back _cbc_copy_table(_cbc_b32_chars)
        end
        to _cbc_chars_b32hex()
            if _cbc_b32hex_chars is nothing then
                set _cbc_b32hex_chars to _cbc_build_char_table(_cbc_b32hex_alphabet)
            end
            give back _cbc_copy_table(_cbc_b32hex_chars)
        end
        to _cbc_pairs_hex(upper)
            if upper is yes then
                if _cbc_hex_upper_pairs is nothing then
                    set _cbc_hex_upper_pairs to _cbc_build_hex_table("0123456789ABCDEF")
                end
                give back _cbc_copy_table(_cbc_hex_upper_pairs)
            end
            if _cbc_hex_lower_pairs is nothing then
                set _cbc_hex_lower_pairs to _cbc_build_hex_table(_cbc_hex_digits)
            end
            give back _cbc_copy_table(_cbc_hex_lower_pairs)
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
        to _cbc_regex_valid_bits(value, table, pattern, bits_per_symbol, symbols_per_group, default_pad, strict, max_encoded, policy)
            set cbc_lp__cbc_regex_valid_bits to _cbc_policy_resolve(policy)
            if not is_text(value) then
                give back no
            end
            set cbc_rvb_chars to length(value)
            if cbc_rvb_chars > max_encoded then
                give back no
            end
            set cbc_rvb_utf8 to _cbc_utf8_bytes_within(value, max_encoded, cbc_lp__cbc_regex_valid_bits)
            if cbc_rvb_utf8 is not "ok" then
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
            if math.floor(cbc_rvb_symbols * bits_per_symbol / 8) > cbc_lp__cbc_regex_valid_bits.max_decoded then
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
            // Bounded streaming merge: maintain a small stack of equal-sized
            // chunks and fold carries as they arrive. Peak auxiliary memory is
            // O(final decoded size) regardless of configured chunk granularity,
            // instead of materializing log2(n) full intermediate layers.
            set cbc_mc_values to collections.deque([])
            set cbc_mc_sizes to collections.deque([])
            set cbc_mc_index to 0
            while cbc_mc_index < length(chunks)
                set cbc_mc_carry to chunks[cbc_mc_index]
                set cbc_mc_carry_size to length(cbc_mc_carry)
                set cbc_mc_merging to yes
                while cbc_mc_merging is yes and length(cbc_mc_values) > 0
                    set cbc_mc_popped_size to collections.pop_right(cbc_mc_sizes)
                    if cbc_mc_popped_size.value is cbc_mc_carry_size then
                        set cbc_mc_sizes to cbc_mc_popped_size.deque
                        set cbc_mc_popped_value to collections.pop_right(cbc_mc_values)
                        set cbc_mc_values to cbc_mc_popped_value.deque
                        set cbc_mc_carry to chain(cbc_mc_popped_value.value, cbc_mc_carry)
                        set cbc_mc_carry_size to cbc_mc_carry_size * 2
                    else
                        // Put the unequal top back; deque push_right is O(1).
                        set cbc_mc_sizes to cbc_mc_popped_size.deque
                        set cbc_mc_sizes to collections.push_right(cbc_mc_sizes, cbc_mc_popped_size.value)
                        set cbc_mc_merging to no
                    end
                end
                set cbc_mc_values to collections.push_right(cbc_mc_values, cbc_mc_carry)
                set cbc_mc_sizes to collections.push_right(cbc_mc_sizes, cbc_mc_carry_size)
                set cbc_mc_index to cbc_mc_index + 1
            end
            if length(cbc_mc_values) is 0 then
                give back []
            end
            // Drain the deque from the top into a plain list, then concatenate
            // oldest to newest so original chunk order is preserved.
            set cbc_mc_reversed to []
            while length(cbc_mc_values) > 0
                set cbc_mc_popped_value to collections.pop_right(cbc_mc_values)
                set cbc_mc_values to cbc_mc_popped_value.deque
                append("cbc_mc_reversed", cbc_mc_popped_value.value)
            end
            set cbc_mc_result_index to length(cbc_mc_reversed) - 1
            set cbc_mc_result to cbc_mc_reversed[cbc_mc_result_index]
            set cbc_mc_result_index to cbc_mc_result_index - 1
            while cbc_mc_result_index >= 0
                set cbc_mc_result to chain(cbc_mc_result, cbc_mc_reversed[cbc_mc_result_index])
                set cbc_mc_result_index to cbc_mc_result_index - 1
            end
            give back cbc_mc_result
        end
        to _cbc_decode_valid_piece(chunk_text, table, bits_per_symbol)
            // Decode one bounded chunk with indexed reads only. Chunk boundaries
            // are group-aligned, so every call starts and ends at a byte boundary.
            set cbc_dvp_raw to bytes.from_text(chunk_text)
            set cbc_dvp_stop to length(chunk_text)
            set cbc_dvp_output to []
            set cbc_dvp_index to 0
            if bits_per_symbol is 6 then
                while cbc_dvp_index + 8 <= cbc_dvp_stop
                    set cbc_dvp_d0 to table[cbc_dvp_raw[cbc_dvp_index]]
                    set cbc_dvp_d1 to table[cbc_dvp_raw[cbc_dvp_index + 1]]
                    set cbc_dvp_d2 to table[cbc_dvp_raw[cbc_dvp_index + 2]]
                    set cbc_dvp_d3 to table[cbc_dvp_raw[cbc_dvp_index + 3]]
                    set cbc_dvp_d4 to table[cbc_dvp_raw[cbc_dvp_index + 4]]
                    set cbc_dvp_d5 to table[cbc_dvp_raw[cbc_dvp_index + 5]]
                    set cbc_dvp_d6 to table[cbc_dvp_raw[cbc_dvp_index + 6]]
                    set cbc_dvp_d7 to table[cbc_dvp_raw[cbc_dvp_index + 7]]
                    set cbc_dvp_value to cbc_dvp_d0
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d1
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d2
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d3
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 65536))
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 256) % 256)
                    append("cbc_dvp_output", cbc_dvp_value % 256)
                    set cbc_dvp_value to cbc_dvp_d4
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d5
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d6
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d7
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 65536))
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 256) % 256)
                    append("cbc_dvp_output", cbc_dvp_value % 256)
                    set cbc_dvp_index to cbc_dvp_index + 8
                end
                while cbc_dvp_index + 4 <= cbc_dvp_stop
                    set cbc_dvp_d0 to table[cbc_dvp_raw[cbc_dvp_index]]
                    set cbc_dvp_d1 to table[cbc_dvp_raw[cbc_dvp_index + 1]]
                    set cbc_dvp_d2 to table[cbc_dvp_raw[cbc_dvp_index + 2]]
                    set cbc_dvp_d3 to table[cbc_dvp_raw[cbc_dvp_index + 3]]
                    set cbc_dvp_value to cbc_dvp_d0
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d1
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d2
                    set cbc_dvp_value to cbc_dvp_value * 64 + cbc_dvp_d3
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 65536))
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 256) % 256)
                    append("cbc_dvp_output", cbc_dvp_value % 256)
                    set cbc_dvp_index to cbc_dvp_index + 4
                end
            else
                while cbc_dvp_index + 16 <= cbc_dvp_stop
                    set cbc_dvp_d0 to table[cbc_dvp_raw[cbc_dvp_index]]
                    set cbc_dvp_d1 to table[cbc_dvp_raw[cbc_dvp_index + 1]]
                    set cbc_dvp_d2 to table[cbc_dvp_raw[cbc_dvp_index + 2]]
                    set cbc_dvp_d3 to table[cbc_dvp_raw[cbc_dvp_index + 3]]
                    set cbc_dvp_d4 to table[cbc_dvp_raw[cbc_dvp_index + 4]]
                    set cbc_dvp_d5 to table[cbc_dvp_raw[cbc_dvp_index + 5]]
                    set cbc_dvp_d6 to table[cbc_dvp_raw[cbc_dvp_index + 6]]
                    set cbc_dvp_d7 to table[cbc_dvp_raw[cbc_dvp_index + 7]]
                    set cbc_dvp_value to cbc_dvp_d0
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d1
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d2
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d3
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d4
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d5
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d6
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d7
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 4294967296) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 16777216) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 65536) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 256) % 256)
                    append("cbc_dvp_output", cbc_dvp_value % 256)
                    set cbc_dvp_d0 to table[cbc_dvp_raw[cbc_dvp_index + 8]]
                    set cbc_dvp_d1 to table[cbc_dvp_raw[cbc_dvp_index + 9]]
                    set cbc_dvp_d2 to table[cbc_dvp_raw[cbc_dvp_index + 10]]
                    set cbc_dvp_d3 to table[cbc_dvp_raw[cbc_dvp_index + 11]]
                    set cbc_dvp_d4 to table[cbc_dvp_raw[cbc_dvp_index + 12]]
                    set cbc_dvp_d5 to table[cbc_dvp_raw[cbc_dvp_index + 13]]
                    set cbc_dvp_d6 to table[cbc_dvp_raw[cbc_dvp_index + 14]]
                    set cbc_dvp_d7 to table[cbc_dvp_raw[cbc_dvp_index + 15]]
                    set cbc_dvp_value to cbc_dvp_d0
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d1
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d2
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d3
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d4
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d5
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d6
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d7
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 4294967296) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 16777216) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 65536) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 256) % 256)
                    append("cbc_dvp_output", cbc_dvp_value % 256)
                    set cbc_dvp_index to cbc_dvp_index + 16
                end
                while cbc_dvp_index + 8 <= cbc_dvp_stop
                    set cbc_dvp_d0 to table[cbc_dvp_raw[cbc_dvp_index]]
                    set cbc_dvp_d1 to table[cbc_dvp_raw[cbc_dvp_index + 1]]
                    set cbc_dvp_d2 to table[cbc_dvp_raw[cbc_dvp_index + 2]]
                    set cbc_dvp_d3 to table[cbc_dvp_raw[cbc_dvp_index + 3]]
                    set cbc_dvp_d4 to table[cbc_dvp_raw[cbc_dvp_index + 4]]
                    set cbc_dvp_d5 to table[cbc_dvp_raw[cbc_dvp_index + 5]]
                    set cbc_dvp_d6 to table[cbc_dvp_raw[cbc_dvp_index + 6]]
                    set cbc_dvp_d7 to table[cbc_dvp_raw[cbc_dvp_index + 7]]
                    set cbc_dvp_value to cbc_dvp_d0
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d1
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d2
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d3
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d4
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d5
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d6
                    set cbc_dvp_value to cbc_dvp_value * 32 + cbc_dvp_d7
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 4294967296) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 16777216) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 65536) % 256)
                    append("cbc_dvp_output", math.floor(cbc_dvp_value / 256) % 256)
                    append("cbc_dvp_output", cbc_dvp_value % 256)
                    set cbc_dvp_index to cbc_dvp_index + 8
                end
            end
            set cbc_dvp_buffer to 0
            set cbc_dvp_bits to 0
            set cbc_dvp_radix to _cbc_pow2_table[bits_per_symbol]
            while cbc_dvp_index < cbc_dvp_stop
                set cbc_dvp_buffer to cbc_dvp_buffer * cbc_dvp_radix + table[cbc_dvp_raw[cbc_dvp_index]]
                set cbc_dvp_bits to cbc_dvp_bits + bits_per_symbol
                if cbc_dvp_bits >= 8 then
                    set cbc_dvp_bits to cbc_dvp_bits - 8
                    set cbc_dvp_divisor to _cbc_pow2_table[cbc_dvp_bits]
                    append("cbc_dvp_output", math.floor(cbc_dvp_buffer / cbc_dvp_divisor) % 256)
                    if cbc_dvp_bits is 0 then
                        set cbc_dvp_buffer to 0
                    else
                        set cbc_dvp_buffer to cbc_dvp_buffer % cbc_dvp_divisor
                    end
                end
                set cbc_dvp_index to cbc_dvp_index + 1
            end
            give back cbc_dvp_output
        end
        to _cbc_decode_valid_bits(value_text, table, bits_per_symbol)
            // Single-pass indexed decode into bounded output chunks. No pair
            // objects, filtered intermediates, or mapped result graphs are built.
            set cbc_dv_symbols to length(value_text)
            set cbc_dv_pad_at to text.index_of(value_text, "=")
            if cbc_dv_pad_at is not nothing then
                set cbc_dv_symbols to cbc_dv_pad_at
            end
            set cbc_dv_parts to []
            set cbc_dv_offset to 0
            while cbc_dv_offset < cbc_dv_symbols
                set cbc_dv_stop to cbc_dv_offset + _cbc_decode_piece_chars
                if cbc_dv_stop > cbc_dv_symbols then
                    set cbc_dv_stop to cbc_dv_symbols
                end
                append("cbc_dv_parts", _cbc_decode_valid_piece(text.slice(value_text, cbc_dv_offset, cbc_dv_stop - cbc_dv_offset), table, bits_per_symbol))
                set cbc_dv_offset to cbc_dv_stop
            end
            give back _cbc_merge_chunks(cbc_dv_parts)
        end
        to _cbc_encode_bits(data, alphabet, bits_per_symbol, symbols_per_group, pad, max_encoded, label, policy)
            set cbc_lp__cbc_encode_bits to _cbc_policy_resolve(policy)
            set cbc_eb_data to _cbc_bytes(data, "data", cbc_lp__cbc_encode_bits)
            set cbc_eb_total to length(cbc_eb_data)
            set cbc_eb_input_bits to cbc_eb_total * 8
            set cbc_eb_raw_symbols to 0
            if cbc_eb_input_bits > 0 then
                set cbc_eb_raw_symbols to math.floor((cbc_eb_input_bits + bits_per_symbol - 1) / bits_per_symbol)
            end
            set cbc_eb_output_symbols to cbc_eb_raw_symbols
            if pad is yes and cbc_eb_output_symbols > 0 then
                set cbc_eb_pad_rem to cbc_eb_output_symbols % symbols_per_group
                if cbc_eb_pad_rem is not 0 then
                    set cbc_eb_output_symbols to cbc_eb_output_symbols + symbols_per_group - cbc_eb_pad_rem
                end
            end
            if cbc_eb_output_symbols > max_encoded then
                _cbc_fail_limit(label + " exceeds maximum encoded length of " + to_text(max_encoded) + " characters")
            end
            if bits_per_symbol is 6 then
                // Native base64 encoding plus alphabet translation keeps large
                // payloads linear without per-byte interpreter loops.
                set cbc_eb_encoded to base64_encode(cbc_eb_data)
                if alphabet is _cbc_b64url_alphabet then
                    set cbc_eb_encoded to text.replace(cbc_eb_encoded, "+", "-")
                    set cbc_eb_encoded to text.replace(cbc_eb_encoded, "/", "_")
                end
                if pad is no then
                    set cbc_eb_encoded to text.replace(cbc_eb_encoded, "=", "")
                end
                give back cbc_eb_encoded
            end
            set cbc_eb_pow to _cbc_pow2_table
            set cbc_eb_chars to _cbc_chars_b32()
            set cbc_eb_pairs to _cbc_pairs_b32()
            if alphabet is not _cbc_b32_alphabet then
                set cbc_eb_chars to _cbc_chars_b32hex()
                set cbc_eb_pairs to _cbc_pairs_b32hex()
            end
            set cbc_eb_parts to []
            set cbc_eb_chunk to ""
            set cbc_eb_index to 0
            // Five bytes encode to exactly eight Base32 symbols (four 10-bit
            // pairs); process full groups directly and handle the short tail once.
            while cbc_eb_index + 5 <= cbc_eb_total
                set cbc_eb_b1 to cbc_eb_data[cbc_eb_index]
                set cbc_eb_b2 to cbc_eb_data[cbc_eb_index + 1]
                set cbc_eb_b3 to cbc_eb_data[cbc_eb_index + 2]
                set cbc_eb_b4 to cbc_eb_data[cbc_eb_index + 3]
                set cbc_eb_b5 to cbc_eb_data[cbc_eb_index + 4]
                set cbc_eb_value to cbc_eb_b1 * 4294967296 + cbc_eb_b2 * 16777216 + cbc_eb_b3 * 65536 + cbc_eb_b4 * 256 + cbc_eb_b5
                set cbc_eb_chunk to cbc_eb_chunk + cbc_eb_pairs[math.floor(cbc_eb_value / 1073741824)]
                set cbc_eb_chunk to cbc_eb_chunk + cbc_eb_pairs[math.floor(cbc_eb_value / 1048576) % 1024]
                set cbc_eb_chunk to cbc_eb_chunk + cbc_eb_pairs[math.floor(cbc_eb_value / 1024) % 1024]
                set cbc_eb_chunk to cbc_eb_chunk + cbc_eb_pairs[cbc_eb_value % 1024]
                if length(cbc_eb_chunk) >= 512 then
                    append("cbc_eb_parts", cbc_eb_chunk)
                    set cbc_eb_chunk to ""
                end
                set cbc_eb_index to cbc_eb_index + 5
            end
            set cbc_eb_buffer to 0
            set cbc_eb_bits to 0
            while cbc_eb_index < cbc_eb_total
                set cbc_eb_buffer to cbc_eb_buffer * 256 + cbc_eb_data[cbc_eb_index]
                set cbc_eb_bits to cbc_eb_bits + 8
                while cbc_eb_bits >= 5
                    set cbc_eb_bits to cbc_eb_bits - 5
                    set cbc_eb_divisor to cbc_eb_pow[cbc_eb_bits]
                    set cbc_eb_symbol to math.floor(cbc_eb_buffer / cbc_eb_divisor) % 32
                    set cbc_eb_chunk to cbc_eb_chunk + cbc_eb_chars[cbc_eb_symbol]
                    if cbc_eb_bits is 0 then
                        set cbc_eb_buffer to 0
                    else
                        set cbc_eb_buffer to cbc_eb_buffer % cbc_eb_divisor
                    end
                end
                set cbc_eb_index to cbc_eb_index + 1
            end
            if cbc_eb_bits > 0 then
                set cbc_eb_symbol to cbc_eb_buffer * cbc_eb_pow[5 - cbc_eb_bits] % 32
                set cbc_eb_chunk to cbc_eb_chunk + cbc_eb_chars[cbc_eb_symbol]
            end
            if pad is yes and cbc_eb_raw_symbols > 0 then
                set cbc_eb_pad_rem to cbc_eb_raw_symbols % symbols_per_group
                if cbc_eb_pad_rem is not 0 then
                    set cbc_eb_pads to symbols_per_group - cbc_eb_pad_rem
                    while cbc_eb_pads > 0
                        set cbc_eb_chunk to cbc_eb_chunk + "="
                        set cbc_eb_pads to cbc_eb_pads - 1
                    end
                end
            end
            if cbc_eb_chunk is not "" then
                append("cbc_eb_parts", cbc_eb_chunk)
            end
            give back text.join(cbc_eb_parts, "")
        end
        to _cbc_decode_bits(value, table, bits_per_symbol, symbols_per_group, mode, options, label, default_pad, case_mode, max_encoded, codec, policy)
            set cbc_lp__cbc_decode_bits to _cbc_policy_resolve(policy)
            set cbc_db_mode to _cbc_mode(mode, options, cbc_lp__cbc_decode_bits)
            set cbc_db_strict to cbc_db_mode[1]
            set cbc_db_text to _cbc_text(value, label, max_encoded, cbc_lp__cbc_decode_bits)
            // Preflight UTF-8 before any native regex call. Malformed text must
            // always take the package's catchable malformed-input path instead of
            // surfacing a host regex exception for an invalid byte sequence.
            set cbc_db_preflight to _cbc_utf8_bytes_within(cbc_db_text, max_encoded, cbc_lp__cbc_decode_bits)
            if cbc_db_preflight is "invalid" then
                _cbc_fail(label + " must be valid UTF-8 text")
            end
            if _cbc_regex_valid_bits(cbc_db_text, table, _cbc_bits_pattern(codec, cbc_db_strict), bits_per_symbol, symbols_per_group, default_pad, cbc_db_strict, max_encoded, cbc_lp__cbc_decode_bits) is yes then
                // Use the package's canonical decoder as the single source of
                // truth. Native/runtime decoders can differ on padding, case,
                // trailing-bit, or malformed-input handling and may leak host
                // diagnostics; validated inputs therefore decode through the same
                // bounded Redblue path as the fallback.
                give back _cbc_output(_cbc_decode_valid_bits(cbc_db_text, table, bits_per_symbol), cbc_db_mode[0])
            end
            set cbc_db_total to length(cbc_db_text)
            // Validate the ASCII alphabet, canonical case, and padding placement
            // before any byte-count parity/padding/decoded-length arithmetic. Any
            // invalid UTF-8/multibyte symbol is therefore classified as malformed
            // input, never as a resource-limit overflow. Structurally valid ASCII
            // takes the native regex fast classification so huge inputs stay cheap;
            // malformed inputs scan in bounded chunks so max-cap multibyte inputs
            // reject at the first symbol without materializing a full byte list.
            set cbc_db_equals to -1
            set cbc_db_lenient_pattern to _cbc_bits_pattern(codec, no)
            if cbc_db_preflight is "ok" and regex.is_match(cbc_db_text, cbc_db_lenient_pattern) is yes then
                if cbc_db_strict is yes then
                    if regex.is_match(cbc_db_text, _cbc_bits_pattern(codec, yes)) is no then
                        if case_mode is 1 then
                            _cbc_fail(label + " must use canonical uppercase letters")
                        end
                        if case_mode is 2 then
                            _cbc_fail(label + " must use canonical lowercase letters")
                        end
                    end
                end
                set cbc_db_equals_pos to text.index_of(cbc_db_text, "=")
                if cbc_db_equals_pos is not nothing then
                    set cbc_db_equals to cbc_db_equals_pos
                end
            else
                set cbc_db_scan_chunk to _cbc_effective_preflight_chunk_size(cbc_lp__cbc_decode_bits)
                set cbc_db_budget_chunk to math.floor(max_encoded / 4)
                if cbc_db_budget_chunk < 1 then
                    set cbc_db_budget_chunk to 1
                end
                if cbc_db_scan_chunk > cbc_db_budget_chunk then
                    set cbc_db_scan_chunk to cbc_db_budget_chunk
                end
                set cbc_db_scan_offset to 0
                set cbc_db_scan_seen_equals to no
                while cbc_db_scan_offset < cbc_db_total
                    set cbc_db_take to cbc_db_scan_chunk
                    if cbc_db_scan_offset + cbc_db_take > cbc_db_total then
                        set cbc_db_take to cbc_db_total - cbc_db_scan_offset
                    end
                    set cbc_db_piece to text.slice(cbc_db_text, cbc_db_scan_offset, cbc_db_take)
                    set cbc_db_scan_codes to []
                    set cbc_db_scan_utf8_ok to yes
                    try
                        set cbc_db_scan_codes to bytes.from_text(cbc_db_piece)
                    catch cbc_db_scan_utf8_problem
                        set cbc_db_scan_utf8_ok to no
                    end
                    if cbc_db_scan_utf8_ok is no then
                        _cbc_fail(label + " must be valid UTF-8 text")
                    end
                    set cbc_db_local to 0
                    while cbc_db_local < length(cbc_db_scan_codes)
                        set cbc_db_scan_code to cbc_db_scan_codes[cbc_db_local]
                        if cbc_db_scan_code is 61 then
                            if cbc_db_equals < 0 then
                                set cbc_db_equals to cbc_db_scan_offset + _cbc_char_offset(cbc_db_scan_codes, cbc_db_local)
                            end
                            set cbc_db_scan_seen_equals to yes
                        else
                            if cbc_db_scan_seen_equals is yes then
                                _cbc_fail(label + " padding must be at the end")
                            end
                            if cbc_db_strict is yes then
                                if case_mode is 1 and cbc_db_scan_code >= 97 and cbc_db_scan_code <= 122 then
                                    _cbc_fail(label + " must use canonical uppercase letters")
                                end
                                if case_mode is 2 and cbc_db_scan_code >= 65 and cbc_db_scan_code <= 70 then
                                    _cbc_fail(label + " must use canonical lowercase letters")
                                end
                            end
                            set cbc_db_scan_digit to table[cbc_db_scan_code]
                            if cbc_db_scan_digit < 0 then
                                _cbc_fail(label + " has an invalid character at position " + to_text(cbc_db_scan_offset + _cbc_char_offset(cbc_db_scan_codes, cbc_db_local)))
                            end
                        end
                        set cbc_db_local to cbc_db_local + 1
                    end
                    set cbc_db_scan_offset to cbc_db_scan_offset + cbc_db_take
                end
            end
            set cbc_db_length to cbc_db_total
            set cbc_db_pad to 0
            if cbc_db_equals >= 0 then
                set cbc_db_length to cbc_db_equals
                set cbc_db_pad to cbc_db_total - cbc_db_equals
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
            if cbc_db_output_length > cbc_lp__cbc_decode_bits.max_decoded then
                _cbc_fail_limit(label + " decodes to more than " + to_text(cbc_lp__cbc_decode_bits.max_decoded) + " bytes")
            end
            if cbc_db_leftover > 0 then
                set cbc_db_last_code to bytes.from_text(text.slice(cbc_db_text, cbc_db_length - 1, 1))[0]
                set cbc_db_last_digit to table[cbc_db_last_code]
                if cbc_db_last_digit % _cbc_pow2(cbc_db_leftover) is not 0 then
                    _cbc_fail(label + " has non-zero trailing bits")
                end
            end
            set cbc_db_output to _cbc_decode_valid_bits(cbc_db_text, table, bits_per_symbol)
            give back _cbc_output(cbc_db_output, cbc_db_mode[0])
        end
        to encode_hex(data, style, policy)
            set cbc_lp_encode_hex to _cbc_policy_resolve(policy)
            set cbc_eh_data to _cbc_bytes(data, "data", cbc_lp_encode_hex)
            set cbc_eh_limit to _cbc_effective_max_encoded(cbc_lp_encode_hex.max_encoded_hex, cbc_lp_encode_hex)
            if length(cbc_eh_data) * 2 > cbc_eh_limit then
                _cbc_fail_limit("hex output exceeds maximum encoded length of " + to_text(cbc_eh_limit) + " characters")
            end
            set cbc_eh_upper to no
            if style is not nothing then
                if style is yes then
                    set cbc_eh_upper to yes
                else if style is no then
                    set cbc_eh_upper to no
                else if is_text(style) then
                    if length(style) > cbc_lp_encode_hex.max_option_length then
                        _cbc_fail_config("hex style must be lower or upper")
                    end
                    _cbc_check_config_utf8_bytes(style, cbc_lp_encode_hex.max_option_length, "hex style", cbc_lp_encode_hex)
                    set cbc_eh_style to text.lowercase(_cbc_trim_ascii_spaces(style))
                    if cbc_eh_style is "upper" or cbc_eh_style is "uppercase" or cbc_eh_style is "yes" or cbc_eh_style is "true" or cbc_eh_style is "on" then
                        set cbc_eh_upper to yes
                    else if cbc_eh_style is not "lower" and cbc_eh_style is not "lowercase" and cbc_eh_style is not "no" and cbc_eh_style is not "false" and cbc_eh_style is not "off" then
                        _cbc_fail_config("hex style must be lower or upper")
                    end
                else
                    _cbc_fail_config("hex style must be lower or upper")
                end
            end
            set cbc_eh_encoded to hex_encode(cbc_eh_data)
            if cbc_eh_upper is yes then
                set cbc_eh_encoded to text.uppercase(cbc_eh_encoded)
            end
            give back cbc_eh_encoded
        end
        to decode_hex(value, mode, options, policy)
            set cbc_lp_decode_hex to _cbc_policy_resolve(policy)
            set cbc_dh_mode to _cbc_mode(mode, options, cbc_lp_decode_hex)
            set cbc_dh_strict to cbc_dh_mode[1]
            set cbc_dh_limit to _cbc_effective_max_encoded(cbc_lp_decode_hex.max_encoded_hex, cbc_lp_decode_hex)
            set cbc_dh_text to _cbc_text(value, "hex text", cbc_dh_limit, cbc_lp_decode_hex)
            set cbc_dh_chars to length(cbc_dh_text)
            set cbc_dh_fast_pattern to _cbc_pat_hex
            if cbc_dh_strict is yes then
                set cbc_dh_fast_pattern to _cbc_pat_hex_strict
            end
            // Byte-budget preflight before any regex scan. Malformed UTF-8 still
            // reports the dedicated UTF-8 diagnostic; valid non-ASCII input over
            // the byte budget skips the regex fast path and falls through to the
            // bounded chunk scanner, which classifies it as an invalid digit at
            // its character offset without scanning multiples of the budget.
            set cbc_dh_preflight to _cbc_utf8_bytes_within(cbc_dh_text, cbc_dh_limit, cbc_lp_decode_hex)
            if cbc_dh_preflight is "invalid" then
                _cbc_fail("hex text must be valid UTF-8 text")
            end
            set cbc_dh_total to length(cbc_dh_text)
            if cbc_dh_preflight is "ok" and regex.is_match(cbc_dh_text, cbc_dh_fast_pattern) is yes then
                // Valid ASCII hexadecimal still needs parity validation before
                // decoding; odd-length inputs are valid characters with a bad
                // length, never malformed characters.
                if cbc_dh_chars % 2 is not 0 then
                    _cbc_fail("hex text must have an even number of digits")
                end
                if math.floor(cbc_dh_chars / 2) > cbc_lp_decode_hex.max_decoded then
                    _cbc_fail_limit("hex text decodes to more than " + to_text(cbc_lp_decode_hex.max_decoded) + " bytes")
                end
                // Use the bounded package decoder as the single source of truth.
                // Native hex_decode may differ on case/canonical rules or leak
                // host diagnostics on rejection.
                set cbc_dh_fast_parts to []
                set cbc_dh_fast_chunk to _cbc_effective_chunk_size(cbc_lp_decode_hex)
                if cbc_dh_fast_chunk % 2 is not 0 then
                    set cbc_dh_fast_chunk to cbc_dh_fast_chunk - 1
                end
                if cbc_dh_fast_chunk < 2 then
                    set cbc_dh_fast_chunk to 2
                end
                set cbc_dh_fast_index to 0
                while cbc_dh_fast_index < cbc_dh_total
                    set cbc_dh_fast_end to cbc_dh_fast_index + cbc_dh_fast_chunk
                    if cbc_dh_fast_end > cbc_dh_total then
                        set cbc_dh_fast_end to cbc_dh_total
                    end
                    set cbc_dh_fast_text to text.slice(cbc_dh_text, cbc_dh_fast_index, cbc_dh_fast_end - cbc_dh_fast_index)
                    set cbc_dh_fast_codes to bytes.from_text(cbc_dh_fast_text)
                    set cbc_dh_fast_out to []
                    set cbc_dh_fast_i to 0
                    while cbc_dh_fast_i < length(cbc_dh_fast_codes)
                        set cbc_dh_fast_hi to _cbc_hex_table[cbc_dh_fast_codes[cbc_dh_fast_i]]
                        set cbc_dh_fast_lo to _cbc_hex_table[cbc_dh_fast_codes[cbc_dh_fast_i + 1]]
                        append("cbc_dh_fast_out", cbc_dh_fast_hi * 16 + cbc_dh_fast_lo)
                        set cbc_dh_fast_i to cbc_dh_fast_i + 2
                    end
                    append("cbc_dh_fast_parts", cbc_dh_fast_out)
                    set cbc_dh_fast_index to cbc_dh_fast_end
                end
                give back _cbc_output(_cbc_merge_chunks(cbc_dh_fast_parts), cbc_dh_mode[0])
            end
            // Chunkwise UTF-8/alphabet validation bounds conversions to the
            // configured budget and reports the first invalid character without
            // materializing a full byte list for max-cap multibyte inputs.
            set cbc_dh_scan_chunk to _cbc_effective_preflight_chunk_size(cbc_lp_decode_hex)
            set cbc_dh_budget_chunk to math.floor(cbc_dh_limit / 4)
            if cbc_dh_budget_chunk < 1 then
                set cbc_dh_budget_chunk to 1
            end
            if cbc_dh_scan_chunk > cbc_dh_budget_chunk then
                set cbc_dh_scan_chunk to cbc_dh_budget_chunk
            end
            set cbc_dh_scan_offset to 0
            while cbc_dh_scan_offset < cbc_dh_total
                set cbc_dh_take to cbc_dh_scan_chunk
                if cbc_dh_scan_offset + cbc_dh_take > cbc_dh_total then
                    set cbc_dh_take to cbc_dh_total - cbc_dh_scan_offset
                end
                set cbc_dh_piece to text.slice(cbc_dh_text, cbc_dh_scan_offset, cbc_dh_take)
                set cbc_dh_scan_codes to []
                set cbc_dh_scan_utf8_ok to yes
                try
                    set cbc_dh_scan_codes to bytes.from_text(cbc_dh_piece)
                catch cbc_dh_scan_utf8_problem
                    set cbc_dh_scan_utf8_ok to no
                end
                if cbc_dh_scan_utf8_ok is no then
                    _cbc_fail("hex text must be valid UTF-8 text")
                end
                set cbc_dh_local to 0
                while cbc_dh_local < length(cbc_dh_scan_codes)
                    set cbc_dh_scan_code to cbc_dh_scan_codes[cbc_dh_local]
                    if cbc_dh_strict is yes then
                        if cbc_dh_scan_code >= 65 and cbc_dh_scan_code <= 70 then
                            _cbc_fail("hex text must use canonical lowercase letters")
                        end
                    end
                    if _cbc_hex_table[cbc_dh_scan_code] < 0 then
                        set cbc_dh_report to cbc_dh_scan_offset + _cbc_char_offset(cbc_dh_scan_codes, cbc_dh_local)
                        _cbc_fail("hex text has an invalid digit at position " + to_text(cbc_dh_report))
                    end
                    set cbc_dh_local to cbc_dh_local + 1
                end
                set cbc_dh_scan_offset to cbc_dh_scan_offset + cbc_dh_take
            end
            if cbc_dh_total % 2 is not 0 then
                _cbc_fail("hex text must have an even number of digits")
            end
            if math.floor(cbc_dh_total / 2) > cbc_lp_decode_hex.max_decoded then
                _cbc_fail_limit("hex text decodes to more than " + to_text(cbc_lp_decode_hex.max_decoded) + " bytes")
            end
            set cbc_dh_output_parts to []
            set cbc_dh_decode_chunk to _cbc_effective_chunk_size(cbc_lp_decode_hex)
            if cbc_dh_decode_chunk % 2 is not 0 then
                set cbc_dh_decode_chunk to cbc_dh_decode_chunk - 1
            end
            if cbc_dh_decode_chunk < 2 then
                set cbc_dh_decode_chunk to 2
            end
            set cbc_dh_index to 0
            while cbc_dh_index < cbc_dh_total
                set cbc_dh_chunk_end to cbc_dh_index + cbc_dh_decode_chunk
                if cbc_dh_chunk_end > cbc_dh_total then
                    set cbc_dh_chunk_end to cbc_dh_total
                end
                set cbc_dh_chunk_text to text.slice(cbc_dh_text, cbc_dh_index, cbc_dh_chunk_end - cbc_dh_index)
                set cbc_dh_chunk_codes to bytes.from_text(cbc_dh_chunk_text)
                set cbc_dh_chunk_decoded to []
                set cbc_dh_chunk_i to 0
                while cbc_dh_chunk_i < length(cbc_dh_chunk_codes)
                    set cbc_dh_hi to _cbc_hex_table[cbc_dh_chunk_codes[cbc_dh_chunk_i]]
                    set cbc_dh_lo to _cbc_hex_table[cbc_dh_chunk_codes[cbc_dh_chunk_i + 1]]
                    append("cbc_dh_chunk_decoded", cbc_dh_hi * 16 + cbc_dh_lo)
                    set cbc_dh_chunk_i to cbc_dh_chunk_i + 2
                end
                append("cbc_dh_output_parts", cbc_dh_chunk_decoded)
                set cbc_dh_index to cbc_dh_chunk_end
            end
            give back _cbc_output(_cbc_merge_chunks(cbc_dh_output_parts), cbc_dh_mode[0])
        end
        to _cbc_strict_bytes_mode(strict, policy)
            set cbc_lp__cbc_strict_bytes_mode to _cbc_policy_resolve(policy)
            set cbc_sbm_strict to _cbc_strict_flag(strict, cbc_lp__cbc_strict_bytes_mode)
            if cbc_sbm_strict is yes then
                give back "bytes,strict"
            end
            give back "bytes"
        end
        to decode_hex_bytes(value, strict, policy)
            set cbc_lp_decode_hex_bytes to _cbc_policy_resolve(policy)
            set cbc_lp_decode_hex_bytes_mode to _cbc_strict_bytes_mode(strict, cbc_lp_decode_hex_bytes)
            give back decode_hex(value, cbc_lp_decode_hex_bytes_mode, nothing, cbc_lp_decode_hex_bytes)
        end
        to is_valid_hex(value, strict, policy)
            set cbc_lp_is_valid_hex to _cbc_policy_resolve(policy)
            set cbc_ivh_strict to _cbc_strict_flag(strict, cbc_lp_is_valid_hex)
            set cbc_ivh_limit to _cbc_effective_max_encoded(cbc_lp_is_valid_hex.max_encoded_hex, cbc_lp_is_valid_hex)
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
            if math.floor(cbc_ivh_chars / 2) > cbc_lp_is_valid_hex.max_decoded then
                give back no
            end
            set cbc_ivh_utf8 to _cbc_utf8_bytes_within(value, cbc_ivh_limit, cbc_lp_is_valid_hex)
            if cbc_ivh_utf8 is not "ok" then
                give back no
            end
            if cbc_ivh_strict is yes then
                give back regex.is_match(value, _cbc_pat_hex_strict)
            end
            give back regex.is_match(value, _cbc_pat_hex)
        end
        to encode_b64url(data, pad, policy)
            set cbc_lp_encode_b64url to _cbc_policy_resolve(policy)
            give back _cbc_encode_bits(data, _cbc_b64url_alphabet, 6, 4, _cbc_pad_flag(pad, no, cbc_lp_encode_b64url), _cbc_effective_max_encoded(cbc_lp_encode_b64url.max_encoded_b64, cbc_lp_encode_b64url), "base64url output", cbc_lp_encode_b64url)
        end
        to decode_b64url(value, mode, options, policy)
            set cbc_lp_decode_b64url to _cbc_policy_resolve(policy)
            give back _cbc_decode_bits(value, _cbc_b64url_table, 6, 4, mode, options, "base64url text", no, 0, _cbc_effective_max_encoded(cbc_lp_decode_b64url.max_encoded_b64, cbc_lp_decode_b64url), "b64url", cbc_lp_decode_b64url)
        end
        to encode_b64url_padded(data, policy)
            set cbc_lp_encode_b64url_padded to _cbc_policy_resolve(policy)
            give back _cbc_encode_bits(data, _cbc_b64url_alphabet, 6, 4, yes, _cbc_effective_max_encoded(cbc_lp_encode_b64url_padded.max_encoded_b64, cbc_lp_encode_b64url_padded), "base64url output", cbc_lp_encode_b64url_padded)
        end
        to decode_b64url_bytes(value, strict, policy)
            set cbc_lp_decode_b64url_bytes to _cbc_policy_resolve(policy)
            set cbc_lp_decode_b64url_bytes_mode to _cbc_strict_bytes_mode(strict, cbc_lp_decode_b64url_bytes)
            give back _cbc_decode_bits(value, _cbc_b64url_table, 6, 4, cbc_lp_decode_b64url_bytes_mode, nothing, "base64url text", no, 0, _cbc_effective_max_encoded(cbc_lp_decode_b64url_bytes.max_encoded_b64, cbc_lp_decode_b64url_bytes), "b64url", cbc_lp_decode_b64url_bytes)
        end
        to encode_b64(data, pad, policy)
            set cbc_lp_encode_b64 to _cbc_policy_resolve(policy)
            give back _cbc_encode_bits(data, _cbc_b64_alphabet, 6, 4, _cbc_pad_flag(pad, yes, cbc_lp_encode_b64), _cbc_effective_max_encoded(cbc_lp_encode_b64.max_encoded_b64, cbc_lp_encode_b64), "base64 output", cbc_lp_encode_b64)
        end
        to encode_b64_padded(data, policy)
            set cbc_lp_encode_b64_padded to _cbc_policy_resolve(policy)
            give back _cbc_encode_bits(data, _cbc_b64_alphabet, 6, 4, yes, _cbc_effective_max_encoded(cbc_lp_encode_b64_padded.max_encoded_b64, cbc_lp_encode_b64_padded), "base64 output", cbc_lp_encode_b64_padded)
        end
        to decode_b64(value, mode, options, policy)
            set cbc_lp_decode_b64 to _cbc_policy_resolve(policy)
            give back _cbc_decode_bits(value, _cbc_b64_table, 6, 4, mode, options, "base64 text", yes, 0, _cbc_effective_max_encoded(cbc_lp_decode_b64.max_encoded_b64, cbc_lp_decode_b64), "b64", cbc_lp_decode_b64)
        end
        to decode_b64_bytes(value, strict, policy)
            set cbc_lp_decode_b64_bytes to _cbc_policy_resolve(policy)
            set cbc_lp_decode_b64_bytes_mode to _cbc_strict_bytes_mode(strict, cbc_lp_decode_b64_bytes)
            give back _cbc_decode_bits(value, _cbc_b64_table, 6, 4, cbc_lp_decode_b64_bytes_mode, nothing, "base64 text", yes, 0, _cbc_effective_max_encoded(cbc_lp_decode_b64_bytes.max_encoded_b64, cbc_lp_decode_b64_bytes), "b64", cbc_lp_decode_b64_bytes)
        end
        to encode_b32(data, pad, policy)
            set cbc_lp_encode_b32 to _cbc_policy_resolve(policy)
            give back _cbc_encode_bits(data, _cbc_b32_alphabet, 5, 8, _cbc_pad_flag(pad, yes, cbc_lp_encode_b32), _cbc_effective_max_encoded(cbc_lp_encode_b32.max_encoded_b32, cbc_lp_encode_b32), "base32 output", cbc_lp_encode_b32)
        end
        to encode_b32_padded(data, policy)
            set cbc_lp_encode_b32_padded to _cbc_policy_resolve(policy)
            give back _cbc_encode_bits(data, _cbc_b32_alphabet, 5, 8, yes, _cbc_effective_max_encoded(cbc_lp_encode_b32_padded.max_encoded_b32, cbc_lp_encode_b32_padded), "base32 output", cbc_lp_encode_b32_padded)
        end
        to decode_b32(value, mode, options, policy)
            set cbc_lp_decode_b32 to _cbc_policy_resolve(policy)
            give back _cbc_decode_bits(value, _cbc_b32_table, 5, 8, mode, options, "base32 text", yes, 1, _cbc_effective_max_encoded(cbc_lp_decode_b32.max_encoded_b32, cbc_lp_decode_b32), "b32", cbc_lp_decode_b32)
        end
        to decode_b32_bytes(value, strict, policy)
            set cbc_lp_decode_b32_bytes to _cbc_policy_resolve(policy)
            set cbc_lp_decode_b32_bytes_mode to _cbc_strict_bytes_mode(strict, cbc_lp_decode_b32_bytes)
            give back _cbc_decode_bits(value, _cbc_b32_table, 5, 8, cbc_lp_decode_b32_bytes_mode, nothing, "base32 text", yes, 1, _cbc_effective_max_encoded(cbc_lp_decode_b32_bytes.max_encoded_b32, cbc_lp_decode_b32_bytes), "b32", cbc_lp_decode_b32_bytes)
        end
        to encode_b32hex(data, pad, policy)
            set cbc_lp_encode_b32hex to _cbc_policy_resolve(policy)
            give back _cbc_encode_bits(data, _cbc_b32hex_alphabet, 5, 8, _cbc_pad_flag(pad, yes, cbc_lp_encode_b32hex), _cbc_effective_max_encoded(cbc_lp_encode_b32hex.max_encoded_b32, cbc_lp_encode_b32hex), "base32hex output", cbc_lp_encode_b32hex)
        end
        to encode_b32hex_padded(data, policy)
            set cbc_lp_encode_b32hex_padded to _cbc_policy_resolve(policy)
            give back _cbc_encode_bits(data, _cbc_b32hex_alphabet, 5, 8, yes, _cbc_effective_max_encoded(cbc_lp_encode_b32hex_padded.max_encoded_b32, cbc_lp_encode_b32hex_padded), "base32hex output", cbc_lp_encode_b32hex_padded)
        end
        to decode_b32hex(value, mode, options, policy)
            set cbc_lp_decode_b32hex to _cbc_policy_resolve(policy)
            give back _cbc_decode_bits(value, _cbc_b32hex_table, 5, 8, mode, options, "base32hex text", yes, 1, _cbc_effective_max_encoded(cbc_lp_decode_b32hex.max_encoded_b32, cbc_lp_decode_b32hex), "b32hex", cbc_lp_decode_b32hex)
        end
        to decode_b32hex_bytes(value, strict, policy)
            set cbc_lp_decode_b32hex_bytes to _cbc_policy_resolve(policy)
            set cbc_lp_decode_b32hex_bytes_mode to _cbc_strict_bytes_mode(strict, cbc_lp_decode_b32hex_bytes)
            give back _cbc_decode_bits(value, _cbc_b32hex_table, 5, 8, cbc_lp_decode_b32hex_bytes_mode, nothing, "base32hex text", yes, 1, _cbc_effective_max_encoded(cbc_lp_decode_b32hex_bytes.max_encoded_b32, cbc_lp_decode_b32hex_bytes), "b32hex", cbc_lp_decode_b32hex_bytes)
        end
        to is_valid_b64url(value, strict, policy)
            set cbc_lp_is_valid_b64url to _cbc_policy_resolve(policy)
            set cbc_ivbu_strict to _cbc_strict_flag(strict, cbc_lp_is_valid_b64url)
            give back _cbc_regex_valid_bits(value, _cbc_b64url_table, _cbc_pat_b64url, 6, 4, no, cbc_ivbu_strict, _cbc_effective_max_encoded(cbc_lp_is_valid_b64url.max_encoded_b64, cbc_lp_is_valid_b64url), cbc_lp_is_valid_b64url)
        end
        to is_valid_b64(value, strict, policy)
            set cbc_lp_is_valid_b64 to _cbc_policy_resolve(policy)
            set cbc_ivb_strict to _cbc_strict_flag(strict, cbc_lp_is_valid_b64)
            give back _cbc_regex_valid_bits(value, _cbc_b64_table, _cbc_pat_b64, 6, 4, yes, cbc_ivb_strict, _cbc_effective_max_encoded(cbc_lp_is_valid_b64.max_encoded_b64, cbc_lp_is_valid_b64), cbc_lp_is_valid_b64)
        end
        to is_valid_b32(value, strict, policy)
            set cbc_lp_is_valid_b32 to _cbc_policy_resolve(policy)
            set cbc_ivb3_strict to _cbc_strict_flag(strict, cbc_lp_is_valid_b32)
            set cbc_ivb3_pattern to _cbc_pat_b32
            if cbc_ivb3_strict is yes then
                set cbc_ivb3_pattern to _cbc_pat_b32_strict
            end
            give back _cbc_regex_valid_bits(value, _cbc_b32_table, cbc_ivb3_pattern, 5, 8, yes, cbc_ivb3_strict, _cbc_effective_max_encoded(cbc_lp_is_valid_b32.max_encoded_b32, cbc_lp_is_valid_b32), cbc_lp_is_valid_b32)
        end
        to is_valid_b32hex(value, strict, policy)
            set cbc_lp_is_valid_b32hex to _cbc_policy_resolve(policy)
            set cbc_ivbh_strict to _cbc_strict_flag(strict, cbc_lp_is_valid_b32hex)
            set cbc_ivbh_pattern to _cbc_pat_b32hex
            if cbc_ivbh_strict is yes then
                set cbc_ivbh_pattern to _cbc_pat_b32hex_strict
            end
            give back _cbc_regex_valid_bits(value, _cbc_b32hex_table, cbc_ivbh_pattern, 5, 8, yes, cbc_ivbh_strict, _cbc_effective_max_encoded(cbc_lp_is_valid_b32hex.max_encoded_b32, cbc_lp_is_valid_b32hex), cbc_lp_is_valid_b32hex)
        end
        to is_valid_base64url(value, strict, policy)
            set cbc_lp_is_valid_base64url to _cbc_policy_resolve(policy)
            give back is_valid_b64url(value, strict, cbc_lp_is_valid_base64url)
        end
        to is_valid_base64(value, strict, policy)
            set cbc_lp_is_valid_base64 to _cbc_policy_resolve(policy)
            give back is_valid_b64(value, strict, cbc_lp_is_valid_base64)
        end
        to is_valid_base32(value, strict, policy)
            set cbc_lp_is_valid_base32 to _cbc_policy_resolve(policy)
            give back is_valid_b32(value, strict, cbc_lp_is_valid_base32)
        end
        to is_valid_base32hex(value, strict, policy)
            set cbc_lp_is_valid_base32hex to _cbc_policy_resolve(policy)
            give back is_valid_b32hex(value, strict, cbc_lp_is_valid_base32hex)
        end
        to encode_base64url(data, pad, policy)
            set cbc_lp_encode_base64url to _cbc_policy_resolve(policy)
            give back encode_b64url(data, pad, cbc_lp_encode_base64url)
        end
        to encode_base64url_padded(data, policy)
            set cbc_lp_encode_base64url_padded to _cbc_policy_resolve(policy)
            give back encode_b64url_padded(data, cbc_lp_encode_base64url_padded)
        end
        to decode_base64url(value, mode, options, policy)
            set cbc_lp_decode_base64url to _cbc_policy_resolve(policy)
            give back decode_b64url(value, mode, options, cbc_lp_decode_base64url)
        end
        to decode_base64url_bytes(value, strict, policy)
            set cbc_lp_decode_base64url_bytes to _cbc_policy_resolve(policy)
            give back decode_b64url_bytes(value, strict, cbc_lp_decode_base64url_bytes)
        end
        to encode_base64(data, pad, policy)
            set cbc_lp_encode_base64 to _cbc_policy_resolve(policy)
            give back encode_b64(data, pad, cbc_lp_encode_base64)
        end
        to encode_base64_padded(data, policy)
            set cbc_lp_encode_base64_padded to _cbc_policy_resolve(policy)
            give back encode_b64_padded(data, cbc_lp_encode_base64_padded)
        end
        to decode_base64(value, mode, options, policy)
            set cbc_lp_decode_base64 to _cbc_policy_resolve(policy)
            give back decode_b64(value, mode, options, cbc_lp_decode_base64)
        end
        to decode_base64_bytes(value, strict, policy)
            set cbc_lp_decode_base64_bytes to _cbc_policy_resolve(policy)
            give back decode_b64_bytes(value, strict, cbc_lp_decode_base64_bytes)
        end
        to encode_base32(data, pad, policy)
            set cbc_lp_encode_base32 to _cbc_policy_resolve(policy)
            give back encode_b32(data, pad, cbc_lp_encode_base32)
        end
        to encode_base32_padded(data, policy)
            set cbc_lp_encode_base32_padded to _cbc_policy_resolve(policy)
            give back encode_b32_padded(data, cbc_lp_encode_base32_padded)
        end
        to decode_base32(value, mode, options, policy)
            set cbc_lp_decode_base32 to _cbc_policy_resolve(policy)
            give back decode_b32(value, mode, options, cbc_lp_decode_base32)
        end
        to decode_base32_bytes(value, strict, policy)
            set cbc_lp_decode_base32_bytes to _cbc_policy_resolve(policy)
            give back decode_b32_bytes(value, strict, cbc_lp_decode_base32_bytes)
        end
        to encode_base32hex(data, pad, policy)
            set cbc_lp_encode_base32hex to _cbc_policy_resolve(policy)
            give back encode_b32hex(data, pad, cbc_lp_encode_base32hex)
        end
        to encode_base32hex_padded(data, policy)
            set cbc_lp_encode_base32hex_padded to _cbc_policy_resolve(policy)
            give back encode_b32hex_padded(data, cbc_lp_encode_base32hex_padded)
        end
        to decode_base32hex(value, mode, options, policy)
            set cbc_lp_decode_base32hex to _cbc_policy_resolve(policy)
            give back decode_b32hex(value, mode, options, cbc_lp_decode_base32hex)
        end
        to decode_base32hex_bytes(value, strict, policy)
            set cbc_lp_decode_base32hex_bytes to _cbc_policy_resolve(policy)
            give back decode_b32hex_bytes(value, strict, cbc_lp_decode_base32hex_bytes)
        end
        to encode_b16(data, style, policy)
            set cbc_lp_encode_b16 to _cbc_policy_resolve(policy)
            give back encode_hex(data, style, cbc_lp_encode_b16)
        end
        to decode_b16(value, mode, options, policy)
            set cbc_lp_decode_b16 to _cbc_policy_resolve(policy)
            give back decode_hex(value, mode, options, cbc_lp_decode_b16)
        end
        to decode_b16_bytes(value, strict, policy)
            set cbc_lp_decode_b16_bytes to _cbc_policy_resolve(policy)
            set cbc_lp_decode_b16_bytes_mode to _cbc_strict_bytes_mode(strict, cbc_lp_decode_b16_bytes)
            give back decode_hex(value, cbc_lp_decode_b16_bytes_mode, nothing, cbc_lp_decode_b16_bytes)
        end
        to is_valid_b16(value, strict, policy)
            set cbc_lp_is_valid_b16 to _cbc_policy_resolve(policy)
            give back is_valid_hex(value, strict, cbc_lp_is_valid_b16)
        end
        to encode_base16(data, style, policy)
            set cbc_lp_encode_base16 to _cbc_policy_resolve(policy)
            give back encode_hex(data, style, cbc_lp_encode_base16)
        end
        to decode_base16(value, mode, options, policy)
            set cbc_lp_decode_base16 to _cbc_policy_resolve(policy)
            give back decode_hex(value, mode, options, cbc_lp_decode_base16)
        end
        to decode_base16_bytes(value, strict, policy)
            set cbc_lp_decode_base16_bytes to _cbc_policy_resolve(policy)
            set cbc_lp_decode_base16_bytes_mode to _cbc_strict_bytes_mode(strict, cbc_lp_decode_base16_bytes)
            give back decode_hex(value, cbc_lp_decode_base16_bytes_mode, nothing, cbc_lp_decode_base16_bytes)
        end
        to is_valid_base16(value, strict, policy)
            set cbc_lp_is_valid_base16 to _cbc_policy_resolve(policy)
            give back is_valid_hex(value, strict, cbc_lp_is_valid_base16)
        end
        to _cbc_constant_valid_bits(value, table, valid_mask, case_mask, bits_per_symbol, symbols_per_group, default_pad_num, strict, max_encoded, policy)
            set cbc_lp__cbc_constant_valid_bits to _cbc_policy_resolve(policy)
            // Legacy best-effort validation scan (not constant-time) for
            // fixed-length valid ASCII inputs: every encoded byte is accumulated with table masks and
            // arithmetic so validity does not branch on content position. Inputs
            // are scanned in bounded chunks; no full byte list is built.
            // Conversion/cap failures are accumulated (no early loop return), but
            // this is NOT a general constant-time guarantee: length, UTF-8
            // composition/invalid-text conversion cost, and option parsing remain
            // observably content-dependent. Strict option parsing happens after
            // the scan so option-shape validation does not precede it.
            set cbc_cv_is_text to is_text(value)
            set cbc_cv_is_list to is_list(value)
            set cbc_cv_chars to 0
            if cbc_cv_is_text is yes or cbc_cv_is_list is yes then
                set cbc_cv_chars to length(value)
            end
            set cbc_cv_scan to 0
            set cbc_cv_scan_limit to cbc_cv_chars
            if cbc_cv_scan_limit > max_encoded then
                set cbc_cv_scan_limit to max_encoded
            end
            set cbc_cv_bytes_total to 0
            set cbc_cv_bad to 0
            if cbc_cv_is_text is no and cbc_cv_is_list is no then
                set cbc_cv_bad to 1
            end
            if cbc_cv_chars > max_encoded then
                set cbc_cv_bad to cbc_cv_bad + 1
            end
            set cbc_cv_length to 0
            set cbc_cv_pad to 0
            set cbc_cv_seen_pad to 0
            set cbc_cv_last_digit to 0
            set cbc_cv_case_bad to 0
            if cbc_cv_is_list is yes then
                // Byte buffers are already encoded ASCII bytes; validate each
                // element directly without UTF-8 conversion or text slicing.
                set cbc_cv_bytes_total to cbc_cv_scan_limit
                set cbc_cv_index to 0
                while cbc_cv_index < cbc_cv_scan_limit
                    set cbc_cv_code to value[cbc_cv_index]
                    if _cbc_is_byte(cbc_cv_code) is no then
                        set cbc_cv_bad to cbc_cv_bad + 1
                    else
                        set cbc_cv_code to math.floor(cbc_cv_code) + 0
                        set cbc_cv_padbit to _cbc_pad_mask[cbc_cv_code]
                        set cbc_cv_validbit to valid_mask[cbc_cv_code]
                        set cbc_cv_nonpad to 1 - cbc_cv_padbit
                        set cbc_cv_sym to cbc_cv_nonpad * cbc_cv_validbit
                        set cbc_cv_bad to cbc_cv_bad + cbc_cv_nonpad - cbc_cv_sym
                        set cbc_cv_bad to cbc_cv_bad + cbc_cv_nonpad * cbc_cv_seen_pad
                        set cbc_cv_case_bad to cbc_cv_case_bad + case_mask[cbc_cv_code]
                        set cbc_cv_digit to table[cbc_cv_code] + 1 - cbc_cv_validbit
                        set cbc_cv_length to cbc_cv_length + cbc_cv_sym
                        set cbc_cv_last_digit to cbc_cv_last_digit + cbc_cv_sym * (cbc_cv_digit - cbc_cv_last_digit)
                        set cbc_cv_pad to cbc_cv_pad + cbc_cv_padbit
                        set cbc_cv_seen_pad to cbc_cv_seen_pad + cbc_cv_padbit - cbc_cv_seen_pad * cbc_cv_padbit
                    end
                    set cbc_cv_index to cbc_cv_index + 1
                end
            end
            while cbc_cv_is_text is yes and cbc_cv_scan < cbc_cv_scan_limit
                set cbc_cv_remaining to max_encoded - cbc_cv_bytes_total
                if cbc_cv_remaining <= 0 then
                    set cbc_cv_bad to cbc_cv_bad + 1
                    break
                end
                set cbc_cv_take to _cbc_effective_preflight_chunk_size(cbc_lp__cbc_constant_valid_bits)
                if cbc_cv_scan + cbc_cv_take > cbc_cv_scan_limit then
                    set cbc_cv_take to cbc_cv_scan_limit - cbc_cv_scan
                end
                set cbc_cv_budget_take to math.floor(cbc_cv_remaining / 4)
                if cbc_cv_budget_take < 1 then
                    set cbc_cv_budget_take to 1
                end
                if cbc_cv_take > cbc_cv_budget_take then
                    set cbc_cv_take to cbc_cv_budget_take
                end
                set cbc_cv_piece to text.slice(value, cbc_cv_scan, cbc_cv_take)
                set cbc_cv_codes to []
                set cbc_cv_text_ok to yes
                try
                    set cbc_cv_codes to bytes.from_text(cbc_cv_piece)
                catch cbc_cv_text_problem
                    set cbc_cv_text_ok to no
                end
                set cbc_cv_scan to cbc_cv_scan + cbc_cv_take
                if cbc_cv_text_ok is no then
                    set cbc_cv_bad to cbc_cv_bad + 1
                end
                set cbc_cv_total to length(cbc_cv_codes)
                set cbc_cv_bytes_total to cbc_cv_bytes_total + cbc_cv_total
                if cbc_cv_bytes_total > max_encoded then
                    set cbc_cv_bad to cbc_cv_bad + 1
                    break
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
                    set cbc_cv_case_bad to cbc_cv_case_bad + case_mask[cbc_cv_code]
                    set cbc_cv_digit to table[cbc_cv_code] + 1 - cbc_cv_validbit
                    set cbc_cv_length to cbc_cv_length + cbc_cv_sym
                    set cbc_cv_last_digit to cbc_cv_last_digit + cbc_cv_sym * (cbc_cv_digit - cbc_cv_last_digit)
                    set cbc_cv_pad to cbc_cv_pad + cbc_cv_padbit
                    set cbc_cv_seen_pad to cbc_cv_seen_pad + cbc_cv_padbit - cbc_cv_seen_pad * cbc_cv_padbit
                    set cbc_cv_index to cbc_cv_index + 1
                end
            end
            set cbc_cv_strict_num to _cbc_flag_number(_cbc_strict_flag(strict, cbc_lp__cbc_constant_valid_bits))
            set cbc_cv_bad to cbc_cv_bad + cbc_cv_strict_num * cbc_cv_case_bad
            set cbc_cv_remainder to cbc_cv_length % symbols_per_group
            set cbc_cv_required to (symbols_per_group - cbc_cv_remainder) % symbols_per_group
            set cbc_cv_bad to cbc_cv_bad + cbc_cv_seen_pad * math.abs(cbc_cv_pad - cbc_cv_required)
            set cbc_cv_bad to cbc_cv_bad + math.floor(cbc_cv_pad / symbols_per_group)
            set cbc_cv_bad to cbc_cv_bad + cbc_cv_seen_pad * ((cbc_cv_length + cbc_cv_pad) % symbols_per_group)
            set cbc_cv_pad_target to default_pad_num * cbc_cv_required
            set cbc_cv_bad to cbc_cv_bad + cbc_cv_strict_num * math.abs(cbc_cv_pad - cbc_cv_pad_target)
            set cbc_cv_leftover to cbc_cv_length * bits_per_symbol % 8
            set cbc_cv_bad to cbc_cv_bad + math.floor(cbc_cv_leftover / bits_per_symbol)
            set cbc_cv_decoded to math.floor(cbc_cv_length * bits_per_symbol / 8)
            set cbc_cv_delta to cbc_cv_decoded - cbc_lp__cbc_constant_valid_bits.max_decoded
            set cbc_cv_bad to cbc_cv_bad + (cbc_cv_delta + math.abs(cbc_cv_delta)) / 2
            set cbc_cv_bad to cbc_cv_bad + cbc_cv_last_digit % _cbc_pow2(cbc_cv_leftover)
            give back cbc_cv_bad is 0
        end
        to best_effort_is_valid_b64url(value, strict, policy)
            set cbc_lp_constant_time_is_valid_b64url to _cbc_policy_resolve(policy)
            give back _cbc_constant_valid_bits(value, _cbc_b64url_table, _cbc_b64url_valid_mask, _cbc_no_case_mask, 6, 4, 0, strict, _cbc_effective_max_encoded(cbc_lp_constant_time_is_valid_b64url.max_encoded_b64, cbc_lp_constant_time_is_valid_b64url), cbc_lp_constant_time_is_valid_b64url)
        end
        to best_effort_is_valid_b64(value, strict, policy)
            set cbc_lp_constant_time_is_valid_b64 to _cbc_policy_resolve(policy)
            give back _cbc_constant_valid_bits(value, _cbc_b64_table, _cbc_b64_valid_mask, _cbc_no_case_mask, 6, 4, 1, strict, _cbc_effective_max_encoded(cbc_lp_constant_time_is_valid_b64.max_encoded_b64, cbc_lp_constant_time_is_valid_b64), cbc_lp_constant_time_is_valid_b64)
        end
        to best_effort_is_valid_b32(value, strict, policy)
            set cbc_lp_constant_time_is_valid_b32 to _cbc_policy_resolve(policy)
            give back _cbc_constant_valid_bits(value, _cbc_b32_table, _cbc_b32_valid_mask, _cbc_lower_mask, 5, 8, 1, strict, _cbc_effective_max_encoded(cbc_lp_constant_time_is_valid_b32.max_encoded_b32, cbc_lp_constant_time_is_valid_b32), cbc_lp_constant_time_is_valid_b32)
        end
        to best_effort_is_valid_b32hex(value, strict, policy)
            set cbc_lp_constant_time_is_valid_b32hex to _cbc_policy_resolve(policy)
            give back _cbc_constant_valid_bits(value, _cbc_b32hex_table, _cbc_b32hex_valid_mask, _cbc_lower_mask, 5, 8, 1, strict, _cbc_effective_max_encoded(cbc_lp_constant_time_is_valid_b32hex.max_encoded_b32, cbc_lp_constant_time_is_valid_b32hex), cbc_lp_constant_time_is_valid_b32hex)
        end
        to _cbc_constant_valid_hex(value, strict, max_encoded, policy)
            set cbc_lp__cbc_constant_valid_hex to _cbc_policy_resolve(policy)
            // Text fast path: bounded UTF-8 preflight followed by a native
            // anchored regex. This matches the byte/list path's result while
            // keeping max-cap validators bounded and responsive.
            if is_text(value) then
                set cbc_cvh_fast_strict to _cbc_strict_flag(strict, cbc_lp__cbc_constant_valid_hex)
                set cbc_cvh_fast_chars to length(value)
                if cbc_cvh_fast_chars > max_encoded then
                    give back no
                end
                if cbc_cvh_fast_chars % 2 is not 0 then
                    give back no
                end
                if math.floor(cbc_cvh_fast_chars / 2) > cbc_lp__cbc_constant_valid_hex.max_decoded then
                    give back no
                end
                if _cbc_utf8_bytes_within(value, max_encoded, cbc_lp__cbc_constant_valid_hex) is not "ok" then
                    give back no
                end
                if cbc_cvh_fast_strict is yes then
                    give back regex.is_match(value, _cbc_pat_hex_strict)
                end
                give back regex.is_match(value, _cbc_pat_hex)
            end
            // Legacy best-effort hex validator: bounded chunk conversion with
            // mask accumulation. Loop work is content-position-independent for
            // fixed-length valid ASCII inputs, but this is NOT a general
            // constant-time guarantee: length, UTF-8 conversion cost, and option
            // parsing leak and remain content-dependent. Conversion/cap failures
            // are accumulated (no early loop return). Strict option parsing
            // happens after the scan.
            set cbc_cvh_is_text to is_text(value)
            set cbc_cvh_is_list to is_list(value)
            set cbc_cvh_chars to 0
            if cbc_cvh_is_text is yes or cbc_cvh_is_list is yes then
                set cbc_cvh_chars to length(value)
            end
            set cbc_cvh_scan to 0
            set cbc_cvh_scan_limit to cbc_cvh_chars
            if cbc_cvh_scan_limit > max_encoded then
                set cbc_cvh_scan_limit to max_encoded
            end
            set cbc_cvh_total to 0
            set cbc_cvh_bad to 0
            if cbc_cvh_is_text is no and cbc_cvh_is_list is no then
                set cbc_cvh_bad to 1
            end
            if cbc_cvh_chars > max_encoded then
                set cbc_cvh_bad to cbc_cvh_bad + 1
            end
            set cbc_cvh_case_bad to 0
            if cbc_cvh_is_list is yes then
                // Byte buffers are already encoded ASCII bytes; validate each
                // element directly without UTF-8 conversion or text slicing.
                set cbc_cvh_total to cbc_cvh_scan_limit
                set cbc_cvh_index to 0
                while cbc_cvh_index < cbc_cvh_scan_limit
                    set cbc_cvh_code to value[cbc_cvh_index]
                    if _cbc_is_byte(cbc_cvh_code) is no then
                        set cbc_cvh_bad to cbc_cvh_bad + 1
                    else
                        set cbc_cvh_code to math.floor(cbc_cvh_code) + 0
                        set cbc_cvh_valid to _cbc_hex_valid_mask[cbc_cvh_code]
                        set cbc_cvh_bad to cbc_cvh_bad + 1 - cbc_cvh_valid
                        set cbc_cvh_case_bad to cbc_cvh_case_bad + _cbc_upper_hex_mask[cbc_cvh_code]
                    end
                    set cbc_cvh_index to cbc_cvh_index + 1
                end
            end
            while cbc_cvh_is_text is yes and cbc_cvh_scan < cbc_cvh_scan_limit
                set cbc_cvh_remaining to max_encoded - cbc_cvh_total
                if cbc_cvh_remaining <= 0 then
                    set cbc_cvh_bad to cbc_cvh_bad + 1
                    break
                end
                set cbc_cvh_take to _cbc_effective_preflight_chunk_size(cbc_lp__cbc_constant_valid_hex)
                if cbc_cvh_scan + cbc_cvh_take > cbc_cvh_scan_limit then
                    set cbc_cvh_take to cbc_cvh_scan_limit - cbc_cvh_scan
                end
                set cbc_cvh_budget_take to math.floor(cbc_cvh_remaining / 4)
                if cbc_cvh_budget_take < 1 then
                    set cbc_cvh_budget_take to 1
                end
                if cbc_cvh_take > cbc_cvh_budget_take then
                    set cbc_cvh_take to cbc_cvh_budget_take
                end
                set cbc_cvh_piece to text.slice(value, cbc_cvh_scan, cbc_cvh_take)
                set cbc_cvh_codes to []
                set cbc_cvh_text_ok to yes
                try
                    set cbc_cvh_codes to bytes.from_text(cbc_cvh_piece)
                catch cbc_cvh_text_problem
                    set cbc_cvh_text_ok to no
                end
                set cbc_cvh_scan to cbc_cvh_scan + cbc_cvh_take
                if cbc_cvh_text_ok is no then
                    set cbc_cvh_bad to cbc_cvh_bad + 1
                end
                set cbc_cvh_chunk_len to length(cbc_cvh_codes)
                set cbc_cvh_total to cbc_cvh_total + cbc_cvh_chunk_len
                if cbc_cvh_total > max_encoded then
                    set cbc_cvh_bad to cbc_cvh_bad + 1
                    break
                end
                set cbc_cvh_index to 0
                while cbc_cvh_index < cbc_cvh_chunk_len
                    set cbc_cvh_code to cbc_cvh_codes[cbc_cvh_index]
                    set cbc_cvh_valid to _cbc_hex_valid_mask[cbc_cvh_code]
                    set cbc_cvh_bad to cbc_cvh_bad + 1 - cbc_cvh_valid
                    set cbc_cvh_case_bad to cbc_cvh_case_bad + _cbc_upper_hex_mask[cbc_cvh_code]
                    set cbc_cvh_index to cbc_cvh_index + 1
                end
            end
            set cbc_cvh_strict_num to _cbc_flag_number(_cbc_strict_flag(strict, cbc_lp__cbc_constant_valid_hex))
            set cbc_cvh_bad to cbc_cvh_bad + cbc_cvh_strict_num * cbc_cvh_case_bad
            set cbc_cvh_bad to cbc_cvh_bad + cbc_cvh_total % 2
            set cbc_cvh_decoded to math.floor(cbc_cvh_total / 2)
            set cbc_cvh_delta to cbc_cvh_decoded - cbc_lp__cbc_constant_valid_hex.max_decoded
            set cbc_cvh_bad to cbc_cvh_bad + (cbc_cvh_delta + math.abs(cbc_cvh_delta)) / 2
            give back cbc_cvh_bad is 0
        end
        to best_effort_is_valid_hex(value, strict, policy)
            set cbc_lp_constant_time_is_valid_hex to _cbc_policy_resolve(policy)
            give back _cbc_constant_valid_hex(value, strict, _cbc_effective_max_encoded(cbc_lp_constant_time_is_valid_hex.max_encoded_hex, cbc_lp_constant_time_is_valid_hex), cbc_lp_constant_time_is_valid_hex)
        end
        to best_effort_is_valid_base64url(value, strict, policy)
            set cbc_lp_constant_time_is_valid_base64url to _cbc_policy_resolve(policy)
            give back best_effort_is_valid_b64url(value, strict, cbc_lp_constant_time_is_valid_base64url)
        end
        to best_effort_is_valid_base64(value, strict, policy)
            set cbc_lp_constant_time_is_valid_base64 to _cbc_policy_resolve(policy)
            give back best_effort_is_valid_b64(value, strict, cbc_lp_constant_time_is_valid_base64)
        end
        to best_effort_is_valid_base32(value, strict, policy)
            set cbc_lp_constant_time_is_valid_base32 to _cbc_policy_resolve(policy)
            give back best_effort_is_valid_b32(value, strict, cbc_lp_constant_time_is_valid_base32)
        end
        to best_effort_is_valid_base32hex(value, strict, policy)
            set cbc_lp_constant_time_is_valid_base32hex to _cbc_policy_resolve(policy)
            give back best_effort_is_valid_b32hex(value, strict, cbc_lp_constant_time_is_valid_base32hex)
        end
        to best_effort_is_valid_base16(value, strict, policy)
            set cbc_lp_constant_time_is_valid_base16 to _cbc_policy_resolve(policy)
            give back best_effort_is_valid_hex(value, strict, cbc_lp_constant_time_is_valid_base16)
        end
        // Fixed-length byte-only constant-time validator primitives. Inputs must
        // be lists of byte values representing the already-encoded ASCII bytes;
        // no text/UTF-8 conversion, slicing, or chunking occurs. Shape errors are
        // outside the constant-time contract and fail closed with package errors.
        // Strict option parsing happens before the scan, and the scan itself uses
        // table-mask accumulation with no content-dependent branches.
        to _cbc_constant_symbol_digit(code, kind)
            // Pure arithmetic symbol-to-digit mapping shared by the byte-only
            // constant-time validator. Shared with tests so '/' and '_' must map to
            // 63, not 1.
            if kind is "b64" or kind is "b64url" then
                set cbc_csd_m_upper to _cbc_ct_range(code, 65, 90)
                set cbc_csd_m_lower to _cbc_ct_range(code, 97, 122)
                set cbc_csd_m_digit to _cbc_ct_range(code, 48, 57)
                set cbc_csd_url to no
                if kind is "b64url" then
                    set cbc_csd_url to yes
                end
                set cbc_csd_url_num to 0
                if cbc_csd_url is yes then
                    set cbc_csd_url_num to 1
                end
                set cbc_csd_plus to (1 - cbc_csd_url_num) * _cbc_ct_eq(code, 43)
                set cbc_csd_slash to (1 - cbc_csd_url_num) * _cbc_ct_eq(code, 47)
                set cbc_csd_dash to cbc_csd_url_num * _cbc_ct_eq(code, 45)
                set cbc_csd_under to cbc_csd_url_num * _cbc_ct_eq(code, 95)
                give back cbc_csd_m_upper * (code - 65) + cbc_csd_m_lower * (code - 71) + cbc_csd_m_digit * (code + 4) + (cbc_csd_plus + cbc_csd_dash) * 62 + (cbc_csd_slash + cbc_csd_under) * 63
            end
            if kind is "b32" then
                set cbc_csd_b32_upper to _cbc_ct_range(code, 65, 90)
                set cbc_csd_b32_lower to _cbc_ct_range(code, 97, 122)
                set cbc_csd_b32_digit to _cbc_ct_range(code, 50, 55)
                give back cbc_csd_b32_upper * (code - 65) + cbc_csd_b32_lower * (code - 97) + cbc_csd_b32_digit * (code - 24)
            end
            // Remaining alphabet is Base32hex (0-9, A-V, a-v), not hexadecimal.
            set cbc_csd_b32hex_digit to _cbc_ct_range(code, 48, 57)
            set cbc_csd_b32hex_upper to _cbc_ct_range(code, 65, 86)
            set cbc_csd_b32hex_lower to _cbc_ct_range(code, 97, 118)
            give back cbc_csd_b32hex_digit * (code - 48) + cbc_csd_b32hex_upper * (code - 55) + cbc_csd_b32hex_lower * (code - 87)
        end
        to _cbc_constant_bytes_valid_bits(codes, kind, bits_per_symbol, symbols_per_group, default_pad_num, strict_num, max_encoded, max_decoded)
            if length(codes) > max_encoded then
                _cbc_fail_limit("encoded input must be at most " + to_text(max_encoded) + " bytes")
            end
            // Static per-alphabet selection flags, computed before the scan from
            // public configuration only. The per-byte scan below uses arithmetic
            // masks and fixed iteration with no secret-indexed lookups and no
            // data-dependent branches.
            set cbc_cbv_k_upper to 0
            set cbc_cbv_k_lower to 0
            set cbc_cbv_k_digit to 0
            set cbc_cbv_k_b32digit to 0
            set cbc_cbv_k_b32hex_upper to 0
            set cbc_cbv_k_b32hex_lower to 0
            set cbc_cbv_k_plus to 0
            set cbc_cbv_k_slash to 0
            set cbc_cbv_k_dash to 0
            set cbc_cbv_k_under to 0
            set cbc_cbv_k_digit_b64 to 0
            set cbc_cbv_k_digit_b32 to 0
            set cbc_cbv_k_digit_b32hex to 0
            set cbc_cbv_k_case_lower to 0
            if kind is "b64" then
                set cbc_cbv_k_upper to 1
                set cbc_cbv_k_lower to 1
                set cbc_cbv_k_digit to 1
                set cbc_cbv_k_plus to 1
                set cbc_cbv_k_slash to 1
                set cbc_cbv_k_digit_b64 to 1
            else if kind is "b64url" then
                set cbc_cbv_k_upper to 1
                set cbc_cbv_k_lower to 1
                set cbc_cbv_k_digit to 1
                set cbc_cbv_k_dash to 1
                set cbc_cbv_k_under to 1
                set cbc_cbv_k_digit_b64 to 1
            else if kind is "b32" then
                set cbc_cbv_k_upper to 1
                set cbc_cbv_k_lower to 1
                set cbc_cbv_k_b32digit to 1
                set cbc_cbv_k_digit_b32 to 1
                set cbc_cbv_k_case_lower to 1
            else if kind is "b32hex" then
                set cbc_cbv_k_digit to 1
                set cbc_cbv_k_b32hex_upper to 1
                set cbc_cbv_k_b32hex_lower to 1
                set cbc_cbv_k_digit_b32hex to 1
                set cbc_cbv_k_case_lower to 1
            end
            set cbc_cbv_length to 0
            set cbc_cbv_pad to 0
            set cbc_cbv_seen_pad to 0
            set cbc_cbv_last_digit to 0
            set cbc_cbv_case_bad to 0
            set cbc_cbv_bad to 0
            set cbc_cbv_index to 0
            while cbc_cbv_index < length(codes)
                set cbc_cbv_code to math.floor(codes[cbc_cbv_index]) + 0
                set cbc_cbv_m_digit to _cbc_ct_range(cbc_cbv_code, 48, 57)
                set cbc_cbv_m_upper to _cbc_ct_range(cbc_cbv_code, 65, 90)
                set cbc_cbv_m_lower to _cbc_ct_range(cbc_cbv_code, 97, 122)
                set cbc_cbv_m_b32digit to _cbc_ct_range(cbc_cbv_code, 50, 55)
                set cbc_cbv_m_b32hex_upper to _cbc_ct_range(cbc_cbv_code, 65, 86)
                set cbc_cbv_m_b32hex_lower to _cbc_ct_range(cbc_cbv_code, 97, 118)
                set cbc_cbv_m_pad to _cbc_ct_eq(cbc_cbv_code, 61)
                set cbc_cbv_m_plus to _cbc_ct_eq(cbc_cbv_code, 43)
                set cbc_cbv_m_slash to _cbc_ct_eq(cbc_cbv_code, 47)
                set cbc_cbv_m_dash to _cbc_ct_eq(cbc_cbv_code, 45)
                set cbc_cbv_m_under to _cbc_ct_eq(cbc_cbv_code, 95)
                set cbc_cbv_validbit to cbc_cbv_k_upper * cbc_cbv_m_upper + cbc_cbv_k_lower * cbc_cbv_m_lower + cbc_cbv_k_digit * cbc_cbv_m_digit + cbc_cbv_k_b32digit * cbc_cbv_m_b32digit + cbc_cbv_k_b32hex_upper * cbc_cbv_m_b32hex_upper + cbc_cbv_k_b32hex_lower * cbc_cbv_m_b32hex_lower + cbc_cbv_k_plus * cbc_cbv_m_plus + cbc_cbv_k_slash * cbc_cbv_m_slash + cbc_cbv_k_dash * cbc_cbv_m_dash + cbc_cbv_k_under * cbc_cbv_m_under
                set cbc_cbv_casebit to cbc_cbv_k_case_lower * cbc_cbv_m_lower
                set cbc_cbv_digit to _cbc_constant_symbol_digit(cbc_cbv_code, kind)
                set cbc_cbv_padbit to cbc_cbv_m_pad
                set cbc_cbv_nonpad to 1 - cbc_cbv_padbit
                set cbc_cbv_sym to cbc_cbv_nonpad * cbc_cbv_validbit
                set cbc_cbv_bad to cbc_cbv_bad + cbc_cbv_nonpad - cbc_cbv_sym
                set cbc_cbv_bad to cbc_cbv_bad + cbc_cbv_nonpad * cbc_cbv_seen_pad
                set cbc_cbv_case_bad to cbc_cbv_case_bad + cbc_cbv_casebit
                set cbc_cbv_length to cbc_cbv_length + cbc_cbv_sym
                set cbc_cbv_last_digit to cbc_cbv_last_digit + cbc_cbv_sym * (cbc_cbv_digit - cbc_cbv_last_digit)
                set cbc_cbv_pad to cbc_cbv_pad + cbc_cbv_padbit
                set cbc_cbv_seen_pad to cbc_cbv_seen_pad + cbc_cbv_padbit - cbc_cbv_seen_pad * cbc_cbv_padbit
                set cbc_cbv_index to cbc_cbv_index + 1
            end
            set cbc_cbv_bad to cbc_cbv_bad + strict_num * cbc_cbv_case_bad
            set cbc_cbv_remainder to cbc_cbv_length % symbols_per_group
            set cbc_cbv_required to (symbols_per_group - cbc_cbv_remainder) % symbols_per_group
            set cbc_cbv_bad to cbc_cbv_bad + cbc_cbv_seen_pad * math.abs(cbc_cbv_pad - cbc_cbv_required)
            set cbc_cbv_bad to cbc_cbv_bad + math.floor(cbc_cbv_pad / symbols_per_group)
            set cbc_cbv_bad to cbc_cbv_bad + cbc_cbv_seen_pad * ((cbc_cbv_length + cbc_cbv_pad) % symbols_per_group)
            set cbc_cbv_pad_target to default_pad_num * cbc_cbv_required
            set cbc_cbv_bad to cbc_cbv_bad + strict_num * math.abs(cbc_cbv_pad - cbc_cbv_pad_target)
            set cbc_cbv_leftover to cbc_cbv_length * bits_per_symbol % 8
            set cbc_cbv_bad to cbc_cbv_bad + math.floor(cbc_cbv_leftover / bits_per_symbol)
            set cbc_cbv_decoded to math.floor(cbc_cbv_length * bits_per_symbol / 8)
            set cbc_cbv_delta to cbc_cbv_decoded - max_decoded
            set cbc_cbv_bad to cbc_cbv_bad + (cbc_cbv_delta + math.abs(cbc_cbv_delta)) / 2
            set cbc_cbv_bad to cbc_cbv_bad + cbc_cbv_last_digit % _cbc_pow2(cbc_cbv_leftover)
            give back cbc_cbv_bad is 0
        end
        to _cbc_constant_bytes_valid_hex(codes, strict_num, max_encoded, max_decoded)
            if length(codes) > max_encoded then
                _cbc_fail_limit("encoded input must be at most " + to_text(max_encoded) + " bytes")
            end
            // Branchless arithmetic classification over the fixed input length;
            // no secret-indexed table lookup is performed.
            set cbc_cbh_bad to 0
            set cbc_cbh_case_bad to 0
            set cbc_cbh_index to 0
            while cbc_cbh_index < length(codes)
                set cbc_cbh_code to math.floor(codes[cbc_cbh_index]) + 0
                set cbc_cbh_valid to _cbc_ct_range(cbc_cbh_code, 48, 57) + _cbc_ct_range(cbc_cbh_code, 65, 70) + _cbc_ct_range(cbc_cbh_code, 97, 102)
                set cbc_cbh_upper to _cbc_ct_range(cbc_cbh_code, 65, 70)
                set cbc_cbh_bad to cbc_cbh_bad + 1 - cbc_cbh_valid
                set cbc_cbh_case_bad to cbc_cbh_case_bad + cbc_cbh_upper
                set cbc_cbh_index to cbc_cbh_index + 1
            end
            set cbc_cbh_bad to cbc_cbh_bad + strict_num * cbc_cbh_case_bad
            set cbc_cbh_bad to cbc_cbh_bad + length(codes) % 2
            set cbc_cbh_decoded to math.floor(length(codes) / 2)
            set cbc_cbh_delta to cbc_cbh_decoded - max_decoded
            set cbc_cbh_bad to cbc_cbh_bad + (cbc_cbh_delta + math.abs(cbc_cbh_delta)) / 2
            give back cbc_cbh_bad is 0
        end
        to constant_time_is_valid_b64url(value, strict, policy)
            set cbc_ccv_b64url to _cbc_policy_resolve(policy)
            set cbc_ccv_b64url_strict to _cbc_flag_number(_cbc_strict_flag(strict, cbc_ccv_b64url))
            set cbc_ccv_b64url_max to _cbc_effective_max_encoded(cbc_ccv_b64url.max_encoded_b64, cbc_ccv_b64url)
            _cbc_validate_encoded_bytes(value, cbc_ccv_b64url_max)
            give back _cbc_constant_bytes_valid_bits(value, "b64url", 6, 4, 0, cbc_ccv_b64url_strict, cbc_ccv_b64url_max, cbc_ccv_b64url.max_decoded)
        end
        to constant_time_is_valid_b64(value, strict, policy)
            set cbc_ccv_b64 to _cbc_policy_resolve(policy)
            set cbc_ccv_b64_strict to _cbc_flag_number(_cbc_strict_flag(strict, cbc_ccv_b64))
            set cbc_ccv_b64_max to _cbc_effective_max_encoded(cbc_ccv_b64.max_encoded_b64, cbc_ccv_b64)
            _cbc_validate_encoded_bytes(value, cbc_ccv_b64_max)
            give back _cbc_constant_bytes_valid_bits(value, "b64", 6, 4, 1, cbc_ccv_b64_strict, cbc_ccv_b64_max, cbc_ccv_b64.max_decoded)
        end
        to constant_time_is_valid_b32(value, strict, policy)
            set cbc_ccv_b32 to _cbc_policy_resolve(policy)
            set cbc_ccv_b32_strict to _cbc_flag_number(_cbc_strict_flag(strict, cbc_ccv_b32))
            set cbc_ccv_b32_max to _cbc_effective_max_encoded(cbc_ccv_b32.max_encoded_b32, cbc_ccv_b32)
            _cbc_validate_encoded_bytes(value, cbc_ccv_b32_max)
            give back _cbc_constant_bytes_valid_bits(value, "b32", 5, 8, 1, cbc_ccv_b32_strict, cbc_ccv_b32_max, cbc_ccv_b32.max_decoded)
        end
        to constant_time_is_valid_b32hex(value, strict, policy)
            set cbc_ccv_b32hex to _cbc_policy_resolve(policy)
            set cbc_ccv_b32hex_strict to _cbc_flag_number(_cbc_strict_flag(strict, cbc_ccv_b32hex))
            set cbc_ccv_b32hex_max to _cbc_effective_max_encoded(cbc_ccv_b32hex.max_encoded_b32, cbc_ccv_b32hex)
            _cbc_validate_encoded_bytes(value, cbc_ccv_b32hex_max)
            give back _cbc_constant_bytes_valid_bits(value, "b32hex", 5, 8, 1, cbc_ccv_b32hex_strict, cbc_ccv_b32hex_max, cbc_ccv_b32hex.max_decoded)
        end
        to constant_time_is_valid_hex(value, strict, policy)
            set cbc_ccv_hex to _cbc_policy_resolve(policy)
            set cbc_ccv_hex_strict to _cbc_flag_number(_cbc_strict_flag(strict, cbc_ccv_hex))
            set cbc_ccv_hex_max to _cbc_effective_max_encoded(cbc_ccv_hex.max_encoded_hex, cbc_ccv_hex)
            _cbc_validate_encoded_bytes(value, cbc_ccv_hex_max)
            give back _cbc_constant_bytes_valid_hex(value, cbc_ccv_hex_strict, cbc_ccv_hex_max, cbc_ccv_hex.max_decoded)
        end
        to constant_time_is_valid_base64url(value, strict, policy)
            set cbc_ccv_base64url to _cbc_policy_resolve(policy)
            give back constant_time_is_valid_b64url(value, strict, cbc_ccv_base64url)
        end
        to constant_time_is_valid_base64(value, strict, policy)
            set cbc_ccv_base64 to _cbc_policy_resolve(policy)
            give back constant_time_is_valid_b64(value, strict, cbc_ccv_base64)
        end
        to constant_time_is_valid_base32(value, strict, policy)
            set cbc_ccv_base32 to _cbc_policy_resolve(policy)
            give back constant_time_is_valid_b32(value, strict, cbc_ccv_base32)
        end
        to constant_time_is_valid_base32hex(value, strict, policy)
            set cbc_ccv_base32hex to _cbc_policy_resolve(policy)
            give back constant_time_is_valid_b32hex(value, strict, cbc_ccv_base32hex)
        end
        to constant_time_is_valid_base16(value, strict, policy)
            set cbc_ccv_base16 to _cbc_policy_resolve(policy)
            give back constant_time_is_valid_hex(value, strict, cbc_ccv_base16)
        end
        to _cbc_generic_error(message)
            // Classify only by the out-of-band record written by the package's
            // own failure primitive. Input failures are sanitized to the legacy
            // generic diagnostic; config/limit/state failures preserve their
            // exact reason; unexpected/foreign runtime failures are rethrown
            // unchanged rather than misclassified from attacker-controlled text.
            set cbc_ge_record to _cbc_take_failure()
            if cbc_ge_record is not nothing then
                if cbc_ge_record.code is "input" then
                    _cbc_fail("invalid encoded input")
                end
                if cbc_ge_record.code is "limit" then
                    _cbc_fail_limit(cbc_ge_record.reason)
                end
                if cbc_ge_record.code is "config" then
                    _cbc_fail_config(cbc_ge_record.reason)
                end
                if cbc_ge_record.code is "state" then
                    _cbc_fail_state(cbc_ge_record.reason)
                end
            end
            _cbc_rethrow_raw(message)
        end
        to decode_hex_generic(value, mode, options, policy)
            set cbc_lp_decode_hex_generic to _cbc_policy_resolve(policy)
            // Validate configuration before the input-error wrapper so invalid
            // mode/strict/limit options surface as configuration failures rather
            // than being indistinguishable from malformed encoded input.
            set cbc_dg_mode_check to _cbc_mode(mode, options, cbc_lp_decode_hex_generic)
            set cbc_dg_result to nothing
            set _cbc_last_failure to nothing
            try
                set cbc_dg_result to decode_hex(value, mode, options, cbc_lp_decode_hex_generic)
            catch error of Runtime failure
                _cbc_generic_error(failure.message)
            end
            give back cbc_dg_result
        end
        to decode_b64_generic(value, mode, options, policy)
            set cbc_lp_decode_b64_generic to _cbc_policy_resolve(policy)
            // Validate configuration before the input-error wrapper so invalid
            // mode/strict/limit options surface as configuration failures rather
            // than being indistinguishable from malformed encoded input.
            set cbc_dg_mode_check to _cbc_mode(mode, options, cbc_lp_decode_b64_generic)
            set cbc_dg_result to nothing
            set _cbc_last_failure to nothing
            try
                set cbc_dg_result to decode_b64(value, mode, options, cbc_lp_decode_b64_generic)
            catch error of Runtime failure
                _cbc_generic_error(failure.message)
            end
            give back cbc_dg_result
        end
        to decode_b64url_generic(value, mode, options, policy)
            set cbc_lp_decode_b64url_generic to _cbc_policy_resolve(policy)
            // Validate configuration before the input-error wrapper so invalid
            // mode/strict/limit options surface as configuration failures rather
            // than being indistinguishable from malformed encoded input.
            set cbc_dg_mode_check to _cbc_mode(mode, options, cbc_lp_decode_b64url_generic)
            set cbc_dg_result to nothing
            set _cbc_last_failure to nothing
            try
                set cbc_dg_result to decode_b64url(value, mode, options, cbc_lp_decode_b64url_generic)
            catch error of Runtime failure
                _cbc_generic_error(failure.message)
            end
            give back cbc_dg_result
        end
        to decode_b32_generic(value, mode, options, policy)
            set cbc_lp_decode_b32_generic to _cbc_policy_resolve(policy)
            // Validate configuration before the input-error wrapper so invalid
            // mode/strict/limit options surface as configuration failures rather
            // than being indistinguishable from malformed encoded input.
            set cbc_dg_mode_check to _cbc_mode(mode, options, cbc_lp_decode_b32_generic)
            set cbc_dg_result to nothing
            set _cbc_last_failure to nothing
            try
                set cbc_dg_result to decode_b32(value, mode, options, cbc_lp_decode_b32_generic)
            catch error of Runtime failure
                _cbc_generic_error(failure.message)
            end
            give back cbc_dg_result
        end
        to decode_b32hex_generic(value, mode, options, policy)
            set cbc_lp_decode_b32hex_generic to _cbc_policy_resolve(policy)
            // Validate configuration before the input-error wrapper so invalid
            // mode/strict/limit options surface as configuration failures rather
            // than being indistinguishable from malformed encoded input.
            set cbc_dg_mode_check to _cbc_mode(mode, options, cbc_lp_decode_b32hex_generic)
            set cbc_dg_result to nothing
            set _cbc_last_failure to nothing
            try
                set cbc_dg_result to decode_b32hex(value, mode, options, cbc_lp_decode_b32hex_generic)
            catch error of Runtime failure
                _cbc_generic_error(failure.message)
            end
            give back cbc_dg_result
        end
        set _cbc_runtime to {
            encode_hex: encode_hex,
            decode_hex: decode_hex,
            decode_hex_bytes: decode_hex_bytes,
            is_valid_hex: is_valid_hex,
            encode_b64url: encode_b64url,
            decode_b64url: decode_b64url,
            encode_b64url_padded: encode_b64url_padded,
            decode_b64url_bytes: decode_b64url_bytes,
            encode_b64: encode_b64,
            encode_b64_padded: encode_b64_padded,
            decode_b64: decode_b64,
            decode_b64_bytes: decode_b64_bytes,
            encode_b32: encode_b32,
            encode_b32_padded: encode_b32_padded,
            decode_b32: decode_b32,
            decode_b32_bytes: decode_b32_bytes,
            encode_b32hex: encode_b32hex,
            encode_b32hex_padded: encode_b32hex_padded,
            decode_b32hex: decode_b32hex,
            decode_b32hex_bytes: decode_b32hex_bytes,
            is_valid_b64url: is_valid_b64url,
            is_valid_b64: is_valid_b64,
            is_valid_b32: is_valid_b32,
            is_valid_b32hex: is_valid_b32hex,
            is_valid_base64url: is_valid_base64url,
            is_valid_base64: is_valid_base64,
            is_valid_base32: is_valid_base32,
            is_valid_base32hex: is_valid_base32hex,
            encode_base64url: encode_base64url,
            encode_base64url_padded: encode_base64url_padded,
            decode_base64url: decode_base64url,
            decode_base64url_bytes: decode_base64url_bytes,
            encode_base64: encode_base64,
            encode_base64_padded: encode_base64_padded,
            decode_base64: decode_base64,
            decode_base64_bytes: decode_base64_bytes,
            encode_base32: encode_base32,
            encode_base32_padded: encode_base32_padded,
            decode_base32: decode_base32,
            decode_base32_bytes: decode_base32_bytes,
            encode_base32hex: encode_base32hex,
            encode_base32hex_padded: encode_base32hex_padded,
            decode_base32hex: decode_base32hex,
            decode_base32hex_bytes: decode_base32hex_bytes,
            encode_b16: encode_b16,
            decode_b16: decode_b16,
            decode_b16_bytes: decode_b16_bytes,
            is_valid_b16: is_valid_b16,
            encode_base16: encode_base16,
            decode_base16: decode_base16,
            decode_base16_bytes: decode_base16_bytes,
            is_valid_base16: is_valid_base16,
            set_limits: set_limits,
            reset_limits: reset_limits,
            get_limits: cbc_get_limits_impl,
            with_limits: with_limits,
            scoped_limits: scoped_limits,
            limit_context: limit_context,
            with_limit_context: with_limit_context,
            with_limit_policy: with_limit_policy,
            constant_time_eq: constant_time_eq,
            best_effort_eq: best_effort_eq,
            constant_time_bytes_eq: constant_time_bytes_eq,
            constant_time_eq_bytes: constant_time_eq_bytes,
            constant_time_is_valid_hex: constant_time_is_valid_hex,
            constant_time_is_valid_b64url: constant_time_is_valid_b64url,
            constant_time_is_valid_b64: constant_time_is_valid_b64,
            constant_time_is_valid_b32: constant_time_is_valid_b32,
            constant_time_is_valid_b32hex: constant_time_is_valid_b32hex,
            constant_time_is_valid_base16: constant_time_is_valid_base16,
            constant_time_is_valid_base64url: constant_time_is_valid_base64url,
            constant_time_is_valid_base64: constant_time_is_valid_base64,
            constant_time_is_valid_base32: constant_time_is_valid_base32,
            constant_time_is_valid_base32hex: constant_time_is_valid_base32hex,
            best_effort_is_valid_hex: best_effort_is_valid_hex,
            best_effort_is_valid_b64url: best_effort_is_valid_b64url,
            best_effort_is_valid_b64: best_effort_is_valid_b64,
            best_effort_is_valid_b32: best_effort_is_valid_b32,
            best_effort_is_valid_b32hex: best_effort_is_valid_b32hex,
            best_effort_is_valid_base16: best_effort_is_valid_base16,
            best_effort_is_valid_base64url: best_effort_is_valid_base64url,
            best_effort_is_valid_base64: best_effort_is_valid_base64,
            best_effort_is_valid_base32: best_effort_is_valid_base32,
            best_effort_is_valid_base32hex: best_effort_is_valid_base32hex,
            decode_hex_generic: decode_hex_generic,
            decode_b64_generic: decode_b64_generic,
            decode_b64url_generic: decode_b64url_generic,
            decode_b32_generic: decode_b32_generic,
            decode_b32hex_generic: decode_b32hex_generic
        }
        set cbc_gl_dispatch to _cbc_runtime.get_limits
        give back cbc_gl_dispatch()
    end
    to encode_hex(data, style, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_hex
        give back cbc_wrap_dispatch(data, style, policy)
    end
    to decode_hex(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_hex
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_hex_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_hex_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_b64url(data, pad, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b64url
        give back cbc_wrap_dispatch(data, pad, policy)
    end
    to decode_b64url(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b64url
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to encode_b64url_padded(data, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b64url_padded
        give back cbc_wrap_dispatch(data, policy)
    end
    to decode_b64url_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b64url_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_b64(data, pad, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b64
        give back cbc_wrap_dispatch(data, pad, policy)
    end
    to encode_b64_padded(data, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b64_padded
        give back cbc_wrap_dispatch(data, policy)
    end
    to decode_b64(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b64
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_b64_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b64_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_b32(data, pad, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b32
        give back cbc_wrap_dispatch(data, pad, policy)
    end
    to encode_b32_padded(data, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b32_padded
        give back cbc_wrap_dispatch(data, policy)
    end
    to decode_b32(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b32
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_b32_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b32_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_b32hex(data, pad, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b32hex
        give back cbc_wrap_dispatch(data, pad, policy)
    end
    to encode_b32hex_padded(data, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b32hex_padded
        give back cbc_wrap_dispatch(data, policy)
    end
    to decode_b32hex(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b32hex
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_b32hex_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b32hex_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_b64url(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_b64url
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_b64(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_b64
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_b32(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_b32
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_b32hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_b32hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_base64url(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_base64url
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_base64(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_base64
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_base32(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_base32
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_base32hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_base32hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_base64url(data, pad, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base64url
        give back cbc_wrap_dispatch(data, pad, policy)
    end
    to encode_base64url_padded(data, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base64url_padded
        give back cbc_wrap_dispatch(data, policy)
    end
    to decode_base64url(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base64url
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_base64url_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base64url_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_base64(data, pad, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base64
        give back cbc_wrap_dispatch(data, pad, policy)
    end
    to encode_base64_padded(data, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base64_padded
        give back cbc_wrap_dispatch(data, policy)
    end
    to decode_base64(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base64
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_base64_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base64_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_base32(data, pad, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base32
        give back cbc_wrap_dispatch(data, pad, policy)
    end
    to encode_base32_padded(data, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base32_padded
        give back cbc_wrap_dispatch(data, policy)
    end
    to decode_base32(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base32
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_base32_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base32_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_base32hex(data, pad, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base32hex
        give back cbc_wrap_dispatch(data, pad, policy)
    end
    to encode_base32hex_padded(data, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base32hex_padded
        give back cbc_wrap_dispatch(data, policy)
    end
    to decode_base32hex(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base32hex
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_base32hex_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base32hex_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_b16(data, style, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_b16
        give back cbc_wrap_dispatch(data, style, policy)
    end
    to decode_b16(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b16
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_b16_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b16_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_b16(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_b16
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to encode_base16(data, style, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.encode_base16
        give back cbc_wrap_dispatch(data, style, policy)
    end
    to decode_base16(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base16
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_base16_bytes(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_base16_bytes
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to is_valid_base16(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.is_valid_base16
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to set_limits(options)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.set_limits
        give back cbc_wrap_dispatch(options)
    end
    to reset_limits()
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.reset_limits
        give back cbc_wrap_dispatch()
    end
    to with_limits(options, action)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.with_limits
        give back cbc_wrap_dispatch(options, action)
    end
    to scoped_limits(options, action)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.scoped_limits
        give back cbc_wrap_dispatch(options, action)
    end
    to limit_context(options)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.limit_context
        give back cbc_wrap_dispatch(options)
    end
    to with_limit_context(options, action)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.with_limit_context
        give back cbc_wrap_dispatch(options, action)
    end
    to with_limit_policy(policy, action)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.with_limit_policy
        give back cbc_wrap_dispatch(policy, action)
    end
    to constant_time_eq(first, second, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_eq
        give back cbc_wrap_dispatch(first, second, policy)
    end
    to best_effort_eq(first, second, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_eq
        give back cbc_wrap_dispatch(first, second, policy)
    end
    to constant_time_bytes_eq(first, second, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_bytes_eq
        give back cbc_wrap_dispatch(first, second, policy)
    end
    to constant_time_eq_bytes(first, second, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_eq_bytes
        give back cbc_wrap_dispatch(first, second, policy)
    end
    to constant_time_is_valid_hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_b64url(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_b64url
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_b64(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_b64
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_b32(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_b32
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_b32hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_b32hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_base16(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_base16
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_base64url(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_base64url
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_base64(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_base64
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_base32(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_base32
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to constant_time_is_valid_base32hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.constant_time_is_valid_base32hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_b64url(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_b64url
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_b64(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_b64
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_b32(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_b32
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_b32hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_b32hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_base16(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_base16
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_base64url(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_base64url
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_base64(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_base64
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_base32(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_base32
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to best_effort_is_valid_base32hex(value, strict, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.best_effort_is_valid_base32hex
        give back cbc_wrap_dispatch(value, strict, policy)
    end
    to decode_hex_generic(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_hex_generic
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_b64_generic(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b64_generic
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_b64url_generic(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b64url_generic
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_b32_generic(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b32_generic
        give back cbc_wrap_dispatch(value, mode, options, policy)
    end
    to decode_b32hex_generic(value, mode, options, policy)
        if _cbc_runtime is nothing then
            set cbc_wrap_bootstrap to get_limits()
        end
        set cbc_wrap_dispatch to _cbc_runtime.decode_b32hex_generic
        give back cbc_wrap_dispatch(value, mode, options, policy)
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
    export limit_context, with_limit_context, with_limit_policy
    export constant_time_eq
    export best_effort_eq, constant_time_bytes_eq, constant_time_eq_bytes
    export constant_time_is_valid_hex, constant_time_is_valid_b64url, constant_time_is_valid_b64
    export constant_time_is_valid_b32, constant_time_is_valid_b32hex
    export constant_time_is_valid_base16, constant_time_is_valid_base64url, constant_time_is_valid_base64
    export constant_time_is_valid_base32, constant_time_is_valid_base32hex
    export best_effort_is_valid_hex, best_effort_is_valid_b64url, best_effort_is_valid_b64
    export best_effort_is_valid_b32, best_effort_is_valid_b32hex
    export best_effort_is_valid_base16, best_effort_is_valid_base64url, best_effort_is_valid_base64
    export best_effort_is_valid_base32, best_effort_is_valid_base32hex
    export decode_hex_generic, decode_b64_generic, decode_b64url_generic
    export decode_b32_generic, decode_b32hex_generic
end
