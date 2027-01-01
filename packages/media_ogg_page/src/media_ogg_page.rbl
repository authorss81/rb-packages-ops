// media_ogg_page - pure Redblue codec for Ogg transport stream pages.
//
// The wire format follows RFC 3533 (The Ogg Encapsulation Format) and the
// behaviour of the reference libogg implementation (BSD-3-Clause), the Go
// github.com/giorgisio/goav/ogg bindings, and Python's struct-based page
// readers. A page is:
//
//   "OggS" | version(1) | header_type(1) | granule(8 LE) | serial(4 LE)
//         | sequence(4 LE) | checksum(4 LE) | segments(1) | lacing[N]
//         | body[sum(lacing)]
//
// The checksum is the Ogg CRC-32 (polynomial 0x04C11DB7, initial value 0,
// no reflection, no final XOR) over the complete page with the four checksum
// bytes replaced by zero. There are no host FFI shims and no dependencies.
module media_ogg_page
    // Bind every host module namespace explicitly in module lexical scope so
    // caller-scope bindings/functions with the same names cannot shadow
    // entropy, hashing, hex decoding, or procfs provenance lookups.
    import bytes to bytes
    import collections to collections
    import decimal to decimal
    import files to files
    import hash to hash
    import hex to hex
    import math to math
    import path to path
    import regex to regex
    import text to text
    import uuid to uuid
    constant OGG_CAPTURE_TEXT to "OggS"
    constant OGG_MIN_HEADER_SIZE to 27
    constant OGG_CHECKSUM_OFFSET to 22
    constant OGG_MAX_SEGMENTS to 255
    constant OGG_CRC_POLY to 79764919
    constant OGG_U32_MOD to 4294967296
    constant OGG_U32_TOP to 16777216
    constant OGG_CHECKSUM_END to 26
    constant OGG_MAX_INPUT_BYTES to 262144
    constant OGG_MAX_CRC_BYTES to 65307
    constant OGG_MAX_CRC_CHUNKS to 65536
    constant OGG_MAX_CRC_STREAM_BYTES to 1048576
    constant OGG_MAX_PENDING_BYTES to 65307
    // Over-cap text classification is fail-closed: only a tiny scalar prefix
    // may be inspected for malformed UTF-8 before returning too_large, so a
    // multi-megabyte input can never drive full-string regex temporaries.
    constant OGG_UTF8_CLASSIFY_PREFIX_SCALARS to 64
    // Bounded body-prefix sample retained for sealed body cursors. Full body
    // progress is authenticated by the incremental CRC accumulator instead of
    // retaining or re-copying every consumed byte on each fragmented step.
    constant OGG_MAX_PENDING_PREFIX_BYTES to 512
    // Minimum-size pages are 27 bytes, so a 1 MiB stream can carry at most
    // floor(1048576 / 27) = 38836 pages. Tightly cap distinct serials so
    // per-page state copies stay strictly constant-bounded: at most 64
    // serials * 38836 pages = 2,485,504 element updates in the absolute
    // worst case, and the 65th distinct BOS page is rejected immediately.
    constant OGG_MAX_STREAM_SERIALS to 64
    constant OGG_MAX_STREAM_PAGES to 38836
    constant OGG_SEAL_UUID_SAMPLES to 8
    // Per-process HMAC-SHA256 stream seal context. One immutable record holds
    // the procfs PID plus process start-time incarnation together with the
    // derived key context. Hosts without a usable procfs process-incarnation
    // probe fail closed before sealing, so inherited post-fork state can never
    // reuse parent keys. Derivation always completes into local values, and
    // concurrent first-use callers converge on identical deterministic key
    // bytes before publishing. States sealed by one process are deliberately
    // not portable to another.
    set _mop_stream_process_context to nothing
    constant OGG_SAFE_NUMBER_LIMIT to 9007199254740991
    constant OGG_MAX_DECIMAL_TEXT to 64

    set _mop_zero to decimal.from_text("0")
    set _mop_one to decimal.from_text("1")
    set _mop_256 to decimal.from_text("256")
    set _mop_255 to decimal.from_text("255")
    set _mop_seven to decimal.from_text("7")
    set _mop_safe to decimal.from_text("9007199254740991")
    set _mop_neg_safe to decimal.from_text("-9007199254740991")
    set _mop_two_63 to decimal.from_text("9223372036854775808")
    set _mop_two_64 to decimal.from_text("18446744073709551616")
    set _mop_min_s64 to decimal.from_text("-9223372036854775808")
    set _mop_max_s64 to decimal.from_text("9223372036854775807")
    set _mop_max_u32 to decimal.from_text("4294967295")
    set _mop_max_u64 to decimal.from_text("18446744073709551615")
    set _mop_ten to decimal.from_text("10")
    set _mop_dec_upper to decimal.from_text("100000000000000000000000000000000000000")
    set _mop_dec_lower to decimal.from_text("-100000000000000000000000000000000000000")
    // Private, lazily built canonical CRC slicing tables. The cache is never
    // returned to callers (helpers return deep copies), and all internal hot
    // paths read it directly so per-update table construction/validation is
    // paid at most once per process instead of once per byte.
    set _mop_crc_cache to nothing
    // UTF-8 byte-width scalar classes for byte-authoritative text accounting.
    // These let the bounded helpers measure encoded bytes with native regex
    // scans before any text.slice/bytes.from_text materialization, so a host
    // whose length(text) undercounts grapheme clusters or surrogate pairs
    // cannot bypass the configured byte budget.
    set _mop_utf8_2byte_pattern to "[" + bytes.text([194, 128]) + "-" + bytes.text([223, 191]) + "]"
    set _mop_utf8_3byte_pattern to "[" + bytes.text([224, 160, 128]) + "-" + bytes.text([237, 159, 191]) + bytes.text([238, 128, 128]) + "-" + bytes.text([239, 191, 191]) + "]"
    set _mop_utf8_4byte_pattern to "[" + bytes.text([240, 144, 128, 128]) + "-" + bytes.text([244, 143, 191, 191]) + "]"

    set _mop_fail to to (reason)
        // Bounded, unconditional fail-closed abort. Caller-controlled reason
        // text is truncated before concatenation, assert(no, ...) raises the
        // documented catchable Runtime error, and independent non-decimal
        // runtime failures cover hosts that disable assertions or return a
        // sentinel from a non-throwing decimal parser.
        set mop_fail_reason to ""
        if is_text(reason) then
            if length(reason) > 240 then
                set mop_fail_reason to text.slice(reason, 0, 240)
            else
                set mop_fail_reason to reason
            end
        else
            set mop_fail_reason to "invalid operation"
        end
        set mop_fail_message to "media_ogg_page: " + mop_fail_reason
        assert(no, mop_fail_message)
        // Assert-independent, bounded, terminating fail-closed errors. Each
        // primitive is an unconditional host failure on conforming hosts
        // (non-numeric conversion, missing record field, empty-list index,
        // and type-invalid operations); there is deliberately no busy loop or
        // unbounded retry here, so even assertion-disabled hosts terminate.
        set mop_fail_number to to_number(mop_fail_message)
        set mop_fail_field to collections.field({}, mop_fail_message)
        set mop_fail_empty to []
        set mop_fail_marker to mop_fail_empty[length(mop_fail_empty) + 1]
        set mop_fail_slice to text.slice(nothing, 0, 1)
        set mop_fail_floor to math.floor(nothing)
        give back mop_fail_marker
    end

    set _mop_safe_label to to (label, fallback)
        // Bound caller-supplied diagnostic labels before concatenation so a
        // huge label can never force unbounded message allocation.
        if not is_text(label) then
            give back fallback
        end
        if length(label) <= 64 then
            give back label
        end
        give back text.slice(label, 0, 64)
    end

    set _mop_error to to (code, message)
        give back {ok: no, valid: no, error_code: code, code: code, error: message, reason: message, message: message}
    end

    set _mop_is_whole to to (value)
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
        give back yes
    end

    set _mop_is_byte to to (value)
        if not _mop_is_whole(value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        give back yes
    end

    set _mop_text_cap_check to to (cap)
        if not _mop_is_whole(cap) or cap < 0 or cap > OGG_MAX_CRC_STREAM_BYTES then
            _mop_fail("UTF-8 byte cap must be a whole number between 0 and " + to_text(OGG_MAX_CRC_STREAM_BYTES))
        end
        give back math.floor(cap)
    end

    set _mop_text_scalar_cap_pattern to to (cap)
        // A native anchored scalar cap rejects oversized text before any
        // replacement allocation for small byte caps. Larger caps use the
        // bounded chunk-compression preflight below because a compiled regex
        // quantifier above the host size limit would itself be rejected.
        if cap <= 4096 then
            give back "^[\\s\\S]{0," + to_text(cap) + "}$"
        end
        give back nothing
    end

    set _mop_text_scalar_count_bounded to to (value, cap)
        // Exact scalar count when it is <= cap, otherwise -1. This preflight
        // runs for every cap and bounds replacement allocation even when host
        // length() undercounts grapheme clusters or surrogate pairs: large
        // caps first compress runs of up to 4096 scalars into one marker, so
        // the output length is ceil(scalars / 4096) and an oversized value is
        // rejected before the full one-byte-per-scalar x-map is materialized.
        if not is_text(value) then
            give back -1
        end
        if length(value) > cap then
            give back -1
        end
        // Slice a cap+1 prefix before any regex pass. On hosts whose length()
        // undercounts scalars, this still rejects oversized values after at
        // most cap+1 scalars of work instead of scanning the full input.
        set mop_tscb_prefix to nothing
        set mop_tscb_limit to math.floor(cap) + 1
        if length(value) < mop_tscb_limit then
            set mop_tscb_limit to length(value)
        end
        try
            set mop_tscb_prefix to text.slice(value, 0, mop_tscb_limit)
        catch mop_tscb_prefix_problem
            give back -1
        end
        if not is_text(mop_tscb_prefix) then
            give back -1
        end
        if length(mop_tscb_prefix) < 0 or length(mop_tscb_prefix) > cap then
            give back -1
        end
        set mop_tscb_pattern to _mop_text_scalar_cap_pattern(cap)
        if mop_tscb_pattern is not nothing then
            if not is_text(mop_tscb_pattern) then
                give back -1
            end
            if not regex.is_match(value, mop_tscb_pattern) then
                give back -1
            end
            set mop_tscb_map to regex.replace(value, "[\\s\\S]", "x")
            if not is_text(mop_tscb_map) then
                give back -1
            end
            set mop_tscb_scalars to length(mop_tscb_map)
            if mop_tscb_scalars < 0 or mop_tscb_scalars > cap then
                give back -1
            end
            give back mop_tscb_scalars
        end
        set mop_tscb_chunks to regex.replace(value, "[\\s\\S]{1,4096}", "x")
        if not is_text(mop_tscb_chunks) then
            give back -1
        end
        set mop_tscb_max_chunks to math.floor((cap + 4095) / 4096)
        if length(mop_tscb_chunks) < 0 or length(mop_tscb_chunks) > mop_tscb_max_chunks then
            give back -1
        end
        // Once the chunk count proves scalars <= max_chunks * 4096 <=
        // cap + 4095, this full x-map allocation is bounded by the caller's
        // configured cap rather than by the untrusted input size.
        set mop_tscb_map to regex.replace(value, "[\\s\\S]", "x")
        if not is_text(mop_tscb_map) then
            give back -1
        end
        set mop_tscb_scalars to length(mop_tscb_map)
        if mop_tscb_scalars < 0 or mop_tscb_scalars > cap then
            give back -1
        end
        give back mop_tscb_scalars
    end

    set _mop_text_has_only_valid_scalars to to (value)
        // Bounded scalar-class validity scan (no bytes.from_text conversion):
        // every valid Unicode scalar belongs to exactly one ASCII/2/3/4-byte
        // class, so any residue is malformed text. Runs only on cap-bounded
        // scalar counts or as a classification probe that allocates at most
        // the input-sized temporary string, never an encoded byte list.
        if not is_text(value) then
            give back no
        end
        try
            set mop_thov_rest to regex.replace(value, "[\\x00-\\x7F]", "")
            if not is_text(mop_thov_rest) then
                give back no
            end
            set mop_thov_rest to regex.replace(mop_thov_rest, _mop_utf8_2byte_pattern, "")
            if not is_text(mop_thov_rest) then
                give back no
            end
            set mop_thov_rest to regex.replace(mop_thov_rest, _mop_utf8_3byte_pattern, "")
            if not is_text(mop_thov_rest) then
                give back no
            end
            set mop_thov_rest to regex.replace(mop_thov_rest, _mop_utf8_4byte_pattern, "")
            if not is_text(mop_thov_rest) then
                give back no
            end
            if length(mop_thov_rest) is 0 then
                give back yes
            end
        catch mop_thov_problem
            give back no
        end
        give back no
    end

    set _mop_text_prefix_has_only_valid_scalars to to (value, budget)
        // Bounded classification probe for oversized text. Inspect at most
        // `budget` scalars (further capped by the module constant) so malformed
        // prefixes still report bad_encoding, while valid or beyond-prefix
        // malformed input fails closed as too_large without scanning the whole
        // untrusted value or allocating input-sized temporaries.
        if not is_text(value) then
            give back no
        end
        if not _mop_is_whole(budget) or budget < 1 then
            give back no
        end
        set mop_tpov_limit to math.floor(budget)
        if mop_tpov_limit > OGG_UTF8_CLASSIFY_PREFIX_SCALARS then
            set mop_tpov_limit to OGG_UTF8_CLASSIFY_PREFIX_SCALARS
        end
        set mop_tpov_probe to value
        try
            if length(value) > mop_tpov_limit then
                set mop_tpov_probe to text.slice(value, 0, mop_tpov_limit)
            end
        catch mop_tpov_problem
            give back no
        end
        if not is_text(mop_tpov_probe) then
            give back no
        end
        set mop_tpov_len to length(mop_tpov_probe)
        if mop_tpov_len < 0 or mop_tpov_len > mop_tpov_limit then
            give back no
        end
        if mop_tpov_len is 0 and length(value) > 0 then
            give back no
        end
        give back _mop_text_has_only_valid_scalars(mop_tpov_probe)
    end

    set _mop_text_utf8_byte_len_capped to to (value, cap)
        // Byte-authoritative UTF-8 length below `cap`, or -1 when valid text
        // exceeds the cap, or -2 when the text is malformed UTF-8. ASCII fast
        // paths stay allocation-bounded; non-ASCII counts use native scalar
        // regex classes and an ASCII x-map scalar count independent of host
        // length(text) counting units, and never materialize encoded bytes.
        if not is_text(value) then
            give back -2
        end
        if not _mop_is_whole(cap) or cap < 0 or cap > OGG_MAX_CRC_STREAM_BYTES then
            give back -2
        end
        set mop_tbl_cap to math.floor(cap)
        try
            if length(value) > mop_tbl_cap then
                // Host length units never exceed encoded UTF-8 bytes, so the
                // value is definitely over budget. Fail closed as too_large
                // without a full-string scan; only a fixed bounded prefix is
                // inspected so malformed text at the start keeps its unified
                // bad_encoding classification regardless of host counting.
                if _mop_text_prefix_has_only_valid_scalars(value, OGG_UTF8_CLASSIFY_PREFIX_SCALARS) is not yes then
                    give back -2
                end
                give back -1
            end
            if mop_tbl_cap <= 4096 then
                if regex.is_match(value, "^[\\x00-\\x7F]{0," + to_text(mop_tbl_cap) + "}$") then
                    set mop_tbl_ascii_bytes to bytes.from_text(value)
                    if not is_list(mop_tbl_ascii_bytes) then
                        give back -2
                    end
                    set mop_tbl_ascii_len to length(mop_tbl_ascii_bytes)
                    if mop_tbl_ascii_len < 0 or mop_tbl_ascii_len > mop_tbl_cap then
                        give back -1
                    end
                    give back mop_tbl_ascii_len
                end
            else
                if regex.is_match(value, "^[\\x00-\\x7F]*$") then
                    set mop_tbl_ascii_bytes to bytes.from_text(value)
                    if not is_list(mop_tbl_ascii_bytes) then
                        give back -2
                    end
                    set mop_tbl_ascii_len to length(mop_tbl_ascii_bytes)
                    if mop_tbl_ascii_len < 0 or mop_tbl_ascii_len > mop_tbl_cap then
                        give back -1
                    end
                    give back mop_tbl_ascii_len
                end
            end
            set mop_tbl_scalars to _mop_text_scalar_count_bounded(value, mop_tbl_cap)
            if mop_tbl_scalars < 0 then
                // The scalar preflight rejects oversized clusters before
                // materializing any byte list. Distinguish malformed text
                // from merely too many valid scalars with a bounded prefix
                // probe; anything beyond the prefix fails closed too_large.
                if _mop_text_prefix_has_only_valid_scalars(value, OGG_UTF8_CLASSIFY_PREFIX_SCALARS) is not yes then
                    give back -2
                end
                give back -1
            end
            if _mop_text_has_only_valid_scalars(value) is not yes then
                give back -2
            end
            set mop_tbl_no2 to regex.replace(value, _mop_utf8_2byte_pattern, "")
            set mop_tbl_no3 to regex.replace(value, _mop_utf8_3byte_pattern, "")
            set mop_tbl_no4 to regex.replace(value, _mop_utf8_4byte_pattern, "")
            if not is_text(mop_tbl_no2) or not is_text(mop_tbl_no3) or not is_text(mop_tbl_no4) then
                give back -2
            end
            set mop_tbl_no2_map to regex.replace(mop_tbl_no2, "[\\s\\S]", "x")
            set mop_tbl_no3_map to regex.replace(mop_tbl_no3, "[\\s\\S]", "x")
            set mop_tbl_no4_map to regex.replace(mop_tbl_no4, "[\\s\\S]", "x")
            if not is_text(mop_tbl_no2_map) or not is_text(mop_tbl_no3_map) or not is_text(mop_tbl_no4_map) then
                give back -2
            end
            set mop_tbl_n2 to mop_tbl_scalars - length(mop_tbl_no2_map)
            set mop_tbl_n3 to mop_tbl_scalars - length(mop_tbl_no3_map)
            set mop_tbl_n4 to mop_tbl_scalars - length(mop_tbl_no4_map)
            if mop_tbl_n2 < 0 or mop_tbl_n3 < 0 or mop_tbl_n4 < 0 then
                give back -2
            end
            set mop_tbl_bytes to mop_tbl_scalars + mop_tbl_n2 + 2 * mop_tbl_n3 + 3 * mop_tbl_n4
            if mop_tbl_bytes < 0 or mop_tbl_bytes > mop_tbl_cap then
                give back -1
            end
            give back mop_tbl_bytes
        catch mop_tbl_problem
            give back -2
        end
    end

    set _mop_text_utf8_len_capped to to (value, cap)
        if not is_text(value) then
            _mop_fail("text input must be text")
        end
        set mop_tuc_cap to _mop_text_cap_check(cap)
        // length(text) is only a fast lower-bound reject: every UTF-8 scalar
        // encodes to at least one byte. Exact accounting always comes from
        // the byte-authoritative regex primitive, never from length() alone,
        // and malformed text must still classify as -2 even over the cap.
        give back _mop_text_utf8_byte_len_capped(value, mop_tuc_cap)
    end

    set _mop_text_within_byte_cap to to (twc_value, twc_cap)
        set mop_twc_cap to _mop_text_cap_check(twc_cap)
        if not is_text(twc_value) then
            give back no
        end
        // Never accept from length() alone: its counting unit is not a
        // guaranteed one-to-one match for a Unicode scalar, and multi-codepoint
        // grapheme clusters (ZWJ emoji, combining marks) can exceed four UTF-8
        // bytes per counted unit. _mop_text_utf8_len_capped measures encoded
        // bytes with native scalar regex classes before any conversion, so a
        // rejected over-budget input never forces an unbounded allocation.
        if _mop_text_utf8_len_capped(twc_value, mop_twc_cap) >= 0 then
            give back yes
        end
        give back no
    end

    set _mop_bytes to to (value, label)
        set label to _mop_safe_label(label, "value")
        if is_text(value) then
            set mop_b_status to _mop_text_utf8_byte_len_capped(value, OGG_MAX_INPUT_BYTES)
            if mop_b_status < 0 then
                if mop_b_status is -2 then
                    _mop_fail(label + " must be valid UTF-8 text")
                end
                _mop_fail(label + " must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            try
                set mop_b_text to bytes.from_text(value)
            catch mop_b_problem_text
                _mop_fail(label + " must be valid UTF-8 text")
            end
            if length(mop_b_text) > OGG_MAX_INPUT_BYTES then
                _mop_fail(label + " must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            give back mop_b_text
        end
        if not is_list(value) then
            _mop_fail(label + " must be text or a list of byte values")
        end
        if length(value) > OGG_MAX_INPUT_BYTES then
            _mop_fail(label + " must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
        end
        set mop_b_index to 0
        set mop_b_copy to []
        try
            while mop_b_index < length(value)
                set mop_b_item to value[mop_b_index]
                if not is_number(mop_b_item) then
                    _mop_fail(label + " byte at index " + to_text(mop_b_index) + " must be a whole number from 0 to 255")
                end
                if mop_b_item < 0 or mop_b_item > 255 or mop_b_item % 1 is not 0 then
                    _mop_fail(label + " byte at index " + to_text(mop_b_index) + " must be a whole number from 0 to 255")
                end
                append("mop_b_copy", math.floor(mop_b_item))
                set mop_b_index to mop_b_index + 1
            end
        catch mop_b_problem
            _mop_fail(label + " byte at index " + to_text(mop_b_index) + " must be a whole number from 0 to 255")
        end
        give back mop_b_copy
    end

    set _mop_try_bytes to to (value)
        if is_text(value) then
            set mop_tb_status to _mop_text_utf8_byte_len_capped(value, OGG_MAX_INPUT_BYTES)
            if mop_tb_status < 0 then
                if mop_tb_status is -2 then
                    give back {ok: no, data: [], error_code: "bad_encoding", error: "Ogg page text must be valid UTF-8"}
                end
                give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes"}
            end
            try
                set mop_tb_text to bytes.from_text(value)
            catch mop_tb_problem_enc
                give back {ok: no, data: [], error_code: "bad_encoding", error: "Ogg page text must be valid UTF-8"}
            end
            if length(mop_tb_text) > OGG_MAX_INPUT_BYTES then
                give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes"}
            end
            give back {ok: yes, data: mop_tb_text, error_code: "", error: ""}
        end
        if not is_list(value) then
            give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page must be text or a list of byte values"}
        end
        if length(value) > OGG_MAX_INPUT_BYTES then
            give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes"}
        end
        set mop_tb_index to 0
        set mop_tb_copy to []
        try
            while mop_tb_index < length(value)
                set mop_tb_item to value[mop_tb_index]
                if not is_number(mop_tb_item) then
                    give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page byte at index " + to_text(mop_tb_index) + " must be a whole number from 0 to 255"}
                end
                if mop_tb_item < 0 or mop_tb_item > 255 or mop_tb_item % 1 is not 0 then
                    give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page byte at index " + to_text(mop_tb_index) + " must be a whole number from 0 to 255"}
                end
                append("mop_tb_copy", math.floor(mop_tb_item))
                set mop_tb_index to mop_tb_index + 1
            end
        catch mop_tb_problem
            give back {ok: no, data: [], error_code: "bad_type", error: "Ogg page byte at index " + to_text(mop_tb_index) + " must be a whole number from 0 to 255"}
        end
        give back {ok: yes, data: mop_tb_copy, error_code: "", error: ""}
    end

    set _mop_try_stream_bytes to to (value)
        if is_text(value) then
            set mop_tsb_status to _mop_text_utf8_byte_len_capped(value, OGG_MAX_CRC_STREAM_BYTES)
            if mop_tsb_status < 0 then
                if mop_tsb_status is -2 then
                    give back {ok: no, data: [], error_code: "bad_encoding", error: "Ogg stream text must be valid UTF-8"}
                end
                give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg stream must be at most " + to_text(OGG_MAX_CRC_STREAM_BYTES) + " bytes"}
            end
            try
                set mop_tsb_text to bytes.from_text(value)
            catch mop_tsb_problem_enc
                give back {ok: no, data: [], error_code: "bad_encoding", error: "Ogg stream text must be valid UTF-8"}
            end
            if length(mop_tsb_text) > OGG_MAX_CRC_STREAM_BYTES then
                give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg stream must be at most " + to_text(OGG_MAX_CRC_STREAM_BYTES) + " bytes"}
            end
            give back {ok: yes, data: mop_tsb_text, error_code: "", error: ""}
        end
        if not is_list(value) then
            give back {ok: no, data: [], error_code: "bad_type", error: "Ogg stream must be text or a list of byte values"}
        end
        if length(value) > OGG_MAX_CRC_STREAM_BYTES then
            // Length caps take precedence over element inspection across every
            // byte helper. Rejecting on the known length is O(1), so an
            // adversarial multi-million-element list is never scanned.
            give back {ok: no, data: [], error_code: "too_large", error: "media_ogg_page: Ogg stream must be at most " + to_text(OGG_MAX_CRC_STREAM_BYTES) + " bytes"}
        end
        set mop_tsb_index to 0
        set mop_tsb_len to length(value)
        set mop_tsb_copy to []
        try
            while mop_tsb_index < mop_tsb_len
                set mop_tsb_stop to mop_tsb_index + 65536
                if mop_tsb_stop > mop_tsb_len then
                    set mop_tsb_stop to mop_tsb_len
                end
                while mop_tsb_index < mop_tsb_stop
                    set mop_tsb_item to value[mop_tsb_index]
                    if not is_number(mop_tsb_item) then
                        give back {ok: no, data: [], error_code: "bad_type", error: "Ogg stream byte at index " + to_text(mop_tsb_index) + " must be a whole number from 0 to 255"}
                    end
                    if mop_tsb_item < 0 or mop_tsb_item > 255 or mop_tsb_item % 1 is not 0 then
                        give back {ok: no, data: [], error_code: "bad_type", error: "Ogg stream byte at index " + to_text(mop_tsb_index) + " must be a whole number from 0 to 255"}
                    end
                    append("mop_tsb_copy", math.floor(mop_tsb_item))
                    set mop_tsb_index to mop_tsb_index + 1
                end
            end
        catch mop_tsb_problem
            give back {ok: no, data: [], error_code: "bad_type", error: "Ogg stream byte at index " + to_text(mop_tsb_index) + " must be a whole number from 0 to 255"}
        end
        give back {ok: yes, data: mop_tsb_copy, error_code: "", error: ""}
    end

    set _mop_try_crc_bytes to to (value)
        if is_list(value) then
            if length(value) > OGG_MAX_CRC_BYTES then
                give back {ok: no, data: [], error_code: "too_large", error: "CRC input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)"}
            end
        else if is_text(value) then
            set mop_tcb_status to _mop_text_utf8_byte_len_capped(value, OGG_MAX_CRC_BYTES)
            if mop_tcb_status < 0 then
                if mop_tcb_status is -2 then
                    give back {ok: no, data: [], error_code: "bad_encoding", error: "Ogg page text must be valid UTF-8"}
                end
                give back {ok: no, data: [], error_code: "too_large", error: "CRC input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)"}
            end
        end
        set mop_tcb_conv to _mop_try_bytes(value)
        if mop_tcb_conv.ok is no then
            give back mop_tcb_conv
        end
        if length(mop_tcb_conv.data) > OGG_MAX_CRC_BYTES then
            give back {ok: no, data: [], error_code: "too_large", error: "CRC input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)"}
        end
        give back mop_tcb_conv
    end

    set _mop_slice_internal to to (data, start, stop)
        // Internal trusted fast path: callers have already validated or are
        // about to validate byte values, so avoid re-scanning every body byte.
        set mop_si_out to []
        set mop_si_index to math.floor(start)
        set mop_si_stop to math.floor(stop)
        while mop_si_index < mop_si_stop and mop_si_index < length(data)
            append("mop_si_out", data[mop_si_index])
            set mop_si_index to mop_si_index + 1
        end
        give back mop_si_out
    end

    set _mop_slice to to (data, start, stop)
        if not is_list(data) then
            _mop_fail("slice input must be a list")
        end
        if length(data) > OGG_MAX_CRC_STREAM_BYTES then
            _mop_fail("slice input must be at most " + to_text(OGG_MAX_CRC_STREAM_BYTES) + " bytes")
        end
        if not _mop_is_whole(start) or not _mop_is_whole(stop) then
            _mop_fail("slice bounds must be whole numbers")
        end
        if start < 0 or stop < start then
            _mop_fail("slice bounds are invalid")
        end
        if start > length(data) or stop > length(data) then
            _mop_fail("slice bounds must not exceed the input length")
        end
        set mop_s_out to []
        set mop_s_index to math.floor(start)
        set mop_s_stop to math.floor(stop)
        while mop_s_index < mop_s_stop
            set mop_s_item to data[mop_s_index]
            if not _mop_is_byte(mop_s_item) then
                _mop_fail("slice elements must be whole numbers from 0 to 255")
            end
            append("mop_s_out", mop_s_item)
            set mop_s_index to mop_s_index + 1
        end
        give back mop_s_out
    end

    set _mop_copy_list to to (values)
        if not is_list(values) then
            _mop_fail("copy input must be a list")
        end
        // Redblue list assignment performs an independent deep copy natively,
        // so this explicit boundary copy stays linear and cheap even for a
        // maximum-size pending body prefix.
        set mop_cl_out to values
        give back mop_cl_out
    end

    set _mop_capture_matches_at_core to to (data, offset)
        if length(data) - offset < 4 then
            give back no
        end
        if data[offset] is not 79 then
            give back no
        end
        if data[offset + 1] is not 103 then
            give back no
        end
        if data[offset + 2] is not 103 then
            give back no
        end
        if data[offset + 3] is not 83 then
            give back no
        end
        give back yes
    end

    set _mop_capture_matches_at to to (data, offset, trusted)
        // Ignore any caller-supplied trust flag and always validate offset and
        // byte values before indexing.
        if not is_list(data) then
            _mop_fail("capture input must be a list of byte values")
        end
        if not _mop_is_whole(offset) or offset < 0 then
            _mop_fail("capture offset must be a non-negative whole number")
        end
        set mop_cm_start to math.floor(offset)
        if length(data) - mop_cm_start < 4 then
            give back no
        end
        set mop_cm_index to 0
        while mop_cm_index < 4
            if not _mop_is_byte(data[mop_cm_start + mop_cm_index]) then
                _mop_fail("capture input bytes must be whole numbers from 0 to 255")
            end
            set mop_cm_index to mop_cm_index + 1
        end
        // Compare against immutable literals so no shared module list can be
        // mutated to make arbitrary bytes pass capture validation.
        if data[mop_cm_start] is not 79 then
            give back no
        end
        if data[mop_cm_start + 1] is not 103 then
            give back no
        end
        if data[mop_cm_start + 2] is not 103 then
            give back no
        end
        if data[mop_cm_start + 3] is not 83 then
            give back no
        end
        give back yes
    end

    set _mop_capture_matches to to (data)
        give back _mop_capture_matches_at(data, 0)
    end

    set _mop_u32le_core to to (data, offset)
        give back data[offset] + data[offset + 1] * 256 + data[offset + 2] * 65536 + data[offset + 3] * 16777216
    end

    set _mop_u32le to to (data, offset, trusted)
        // Private helper: ignore caller trust and always validate mutation
        // surfaces so forged offsets or malformed byte lists cannot bypass
        // bounds checks or read out of range.
        if not is_list(data) then
            _mop_fail("u32 input must be a list of byte values")
        end
        if not _mop_is_whole(offset) or offset < 0 or offset + 4 > length(data) then
            _mop_fail("u32 offset is out of range")
        end
        set mop_u32_pos to math.floor(offset)
        set mop_u32_index to 0
        while mop_u32_index < 4
            if not _mop_is_byte(data[mop_u32_pos + mop_u32_index]) then
                _mop_fail("u32 input bytes must be whole numbers from 0 to 255")
            end
            set mop_u32_index to mop_u32_index + 1
        end
        give back math.floor(data[mop_u32_pos]) + math.floor(data[mop_u32_pos + 1]) * 256 + math.floor(data[mop_u32_pos + 2]) * 65536 + math.floor(data[mop_u32_pos + 3]) * 16777216
    end

    set _mop_u64le to to (data, offset, trusted)
        // Ignore caller trust and always validate the byte list and bounds.
        if not is_list(data) then
            _mop_fail("u64 input must be a list of byte values")
        end
        if not _mop_is_whole(offset) or offset < 0 or offset + 8 > length(data) then
            _mop_fail("u64 offset is out of range")
        end
        set mop_u64_pos to math.floor(offset)
        set mop_u64_index_check to 0
        while mop_u64_index_check < 8
            if not _mop_is_byte(data[mop_u64_pos + mop_u64_index_check]) then
                _mop_fail("u64 input bytes must be whole numbers from 0 to 255")
            end
            set mop_u64_index_check to mop_u64_index_check + 1
        end
        set mop_u64_value to _mop_zero
        set mop_u64_place to _mop_one
        set mop_u64_index to 0
        while mop_u64_index < 8
            set mop_u64_value to mop_u64_value + decimal.from_number(data[mop_u64_pos + mop_u64_index]) * mop_u64_place
            set mop_u64_place to mop_u64_place * _mop_256
            set mop_u64_index to mop_u64_index + 1
        end
        if mop_u64_value <= _mop_safe then
            give back decimal.to_number(mop_u64_value)
        end
        give back mop_u64_value
    end

    set _mop_decimal_is_bounded to to (value)
        if type_of(value) is not "decimal" then
            give back no
        end
        // Enforce magnitude and fractional-scale bounds arithmetically before
        // any to_text() expansion so exponent bombs cannot allocate giant
        // strings or throw during conversion.
        try
            // Bound magnitude, integer coefficient digits, and fractional
            // scale arithmetically before any to_text() conversion. This keeps
            // a direct decimal with an oversized coefficient/scale from
            // forcing an unbounded string expansion.
            set mop_db_abs to value
            if mop_db_abs < _mop_zero then
                set mop_db_abs to -mop_db_abs
            end
            if value >= _mop_dec_upper or value <= _mop_dec_lower then
                give back no
            end
            set mop_db_limit to _mop_one
            set mop_db_digits to 0
            while mop_db_abs >= mop_db_limit and mop_db_digits <= OGG_MAX_DECIMAL_TEXT
                set mop_db_limit to mop_db_limit * _mop_ten
                set mop_db_digits to mop_db_digits + 1
            end
            if mop_db_abs >= mop_db_limit or mop_db_digits > OGG_MAX_DECIMAL_TEXT then
                give back no
            end
            set mop_db_frac to value % _mop_one
            set mop_db_steps to 0
            while mop_db_frac is not _mop_zero and mop_db_steps <= OGG_MAX_DECIMAL_TEXT
                set mop_db_frac to (mop_db_frac * _mop_ten) % _mop_one
                set mop_db_steps to mop_db_steps + 1
            end
            if mop_db_frac is not _mop_zero then
                give back no
            end
            if mop_db_digits + mop_db_steps > OGG_MAX_DECIMAL_TEXT then
                give back no
            end
        catch mop_db_problem
            give back no
        end
        // Boundedness is established arithmetically above without ever
        // formatting the decimal. Canonical decimals with only trailing
        // fractional zeros reduce to an integer value at or within the
        // digit/scale budget above; hosts that reject oversized scales or
        // coefficients during arithmetic already fall into the catch above
        // and fail closed, while no to_text() expansion is reachable here.
        give back yes
    end

    set _mop_decimal_is_finite to to (value)
        if type_of(value) is not "decimal" then
            give back no
        end
        if not _mop_decimal_is_bounded(value) then
            give back no
        end
        try
            if value is not value then
                give back no
            end
            set mop_df_diff to value - value
            if mop_df_diff is not _mop_zero then
                give back no
            end
            set mop_df_probe to value % _mop_one
            if mop_df_probe is not mop_df_probe then
                give back no
            end
        catch mop_df_problem
            give back no
        end
        give back yes
    end

    set _mop_decimal to to (value, label)
        set label to _mop_safe_label(label, "value")
        if type_of(value) is "decimal" then
            if not _mop_decimal_is_bounded(value) then
                _mop_fail(label + " numeric value must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters as a plain non-exponential decimal")
            end
            if not _mop_decimal_is_finite(value) then
                _mop_fail(label + " must be a finite whole number")
            end
            if value % _mop_one is not _mop_zero then
                _mop_fail(label + " must be a whole number")
            end
            give back value
        end
        if is_number(value) then
            if not _mop_is_whole(value) then
                _mop_fail(label + " must be a whole number")
            end
            if value > OGG_SAFE_NUMBER_LIMIT or value < -OGG_SAFE_NUMBER_LIMIT then
                _mop_fail(label + " exceeds the exact numeric range; pass a decimal or text value")
            end
            give back decimal.from_number(value)
        end
        if is_text(value) then
            // Enforce the raw UTF-8 byte cap and plain ASCII decimal syntax
            // with one bounded scalar regex before trim, substring probes, or
            // decimal parsing, then scan the bounded ASCII bytes directly.
            if length(value) > OGG_MAX_DECIMAL_TEXT then
                _mop_fail(label + " numeric text must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters")
            end
            if not regex.is_match(value, "^[\\x00-\\x7F]{0," + to_text(OGG_MAX_DECIMAL_TEXT) + "}$") then
                if _mop_text_utf8_byte_len_capped(value, OGG_MAX_DECIMAL_TEXT) < 0 then
                    _mop_fail(label + " numeric text must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters")
                end
                if text.contains(value, "e") or text.contains(value, "E") then
                    _mop_fail(label + " must be a plain whole number without an exponent")
                end
                _mop_fail(label + " must be a whole number")
            end
            set mop_d_bytes to bytes.from_text(value)
            if not is_list(mop_d_bytes) then
                _mop_fail(label + " must be a whole number")
            end
            set mop_d_blen to length(mop_d_bytes)
            if mop_d_blen > OGG_MAX_DECIMAL_TEXT then
                _mop_fail(label + " numeric text must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters")
            end
            if mop_d_blen is 0 then
                _mop_fail(label + " must not be empty")
            end
            // Validate ASCII whitespace, optional sign, and one or more
            // decimal digits directly on the bounded byte list.
            set mop_d_i to 0
            while mop_d_i < mop_d_blen
                set mop_d_b to mop_d_bytes[mop_d_i]
                if mop_d_b is 32 or (mop_d_b >= 9 and mop_d_b <= 13) then
                    set mop_d_i to mop_d_i + 1
                else
                    break
                end
            end
            if mop_d_i is mop_d_blen then
                _mop_fail(label + " must not be empty")
            end
            if mop_d_bytes[mop_d_i] is 43 or mop_d_bytes[mop_d_i] is 45 then
                set mop_d_i to mop_d_i + 1
            end
            set mop_d_digits to 0
            while mop_d_i < mop_d_blen
                set mop_d_b to mop_d_bytes[mop_d_i]
                if mop_d_b >= 48 and mop_d_b <= 57 then
                    set mop_d_digits to mop_d_digits + 1
                    set mop_d_i to mop_d_i + 1
                else
                    break
                end
            end
            while mop_d_i < mop_d_blen
                set mop_d_b to mop_d_bytes[mop_d_i]
                if mop_d_b is 32 or (mop_d_b >= 9 and mop_d_b <= 13) then
                    set mop_d_i to mop_d_i + 1
                else
                    break
                end
            end
            if mop_d_digits < 1 or mop_d_i is not mop_d_blen then
                if text.contains(value, "e") or text.contains(value, "E") then
                    _mop_fail(label + " must be a plain whole number without an exponent")
                end
                _mop_fail(label + " must be a whole number")
            end
            set mop_d_text to text.trim(value)
            if length(mop_d_text) is 0 then
                _mop_fail(label + " must not be empty")
            end
            if length(mop_d_text) > OGG_MAX_DECIMAL_TEXT then
                _mop_fail(label + " numeric text must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters")
            end
            set mop_d_parsed to _mop_zero
            try
                set mop_d_parsed to decimal.from_text(mop_d_text)
            catch mop_d_problem
                _mop_fail(label + " must be a whole number")
            end
            if not _mop_decimal_is_bounded(mop_d_parsed) then
                _mop_fail(label + " numeric value must be at most " + to_text(OGG_MAX_DECIMAL_TEXT) + " characters as a plain non-exponential decimal")
            end
            if not _mop_decimal_is_finite(mop_d_parsed) then
                _mop_fail(label + " must be a finite whole number")
            end
            if mop_d_parsed % _mop_one is not _mop_zero then
                _mop_fail(label + " must be a whole number")
            end
            give back mop_d_parsed
        end
        _mop_fail(label + " must be a whole number")
        give back _mop_zero
    end

    set _mop_uint_bytes to to (value, count, label)
        set label to _mop_safe_label(label, "value")
        set mop_ub_value to _mop_decimal(value, label)
        if not _mop_decimal_is_finite(mop_ub_value) then
            _mop_fail(label + " must be a finite whole number")
        end
        if mop_ub_value % _mop_one is not _mop_zero then
            _mop_fail(label + " must be a whole number")
        end
        if mop_ub_value < _mop_zero then
            _mop_fail(label + " must not be negative")
        end
        set mop_ub_max to _mop_max_u32
        if count is 8 then
            set mop_ub_max to _mop_max_u64
        end
        if mop_ub_value > mop_ub_max then
            _mop_fail(label + " does not fit in " + to_text(count) + " bytes")
        end
        set mop_ub_out to []
        set mop_ub_index to 0
        while mop_ub_index < count
            set mop_ub_out to push(mop_ub_out, decimal.to_number(mop_ub_value % _mop_256))
            set mop_ub_value to math.floor(mop_ub_value / _mop_256)
            set mop_ub_index to mop_ub_index + 1
        end
        give back mop_ub_out
    end

    set _mop_granule_bytes to to (value, unsigned_mode)
        set mop_gb_unsigned to _mop_yes_no(unsigned_mode, "unsigned_granule")
        set mop_gb_value to _mop_decimal(value, "granule_position")
        if not _mop_decimal_is_finite(mop_gb_value) then
            _mop_fail("granule_position must be a finite whole number")
        end
        if mop_gb_value % _mop_one is not _mop_zero then
            _mop_fail("granule_position must be a whole number")
        end
        if mop_gb_unsigned is yes then
            if mop_gb_value < _mop_zero or mop_gb_value > _mop_max_u64 then
                _mop_fail("unsigned granule_position must be between 0 and 18446744073709551615")
            end
        else
            if mop_gb_value < _mop_min_s64 or mop_gb_value > _mop_max_s64 then
                _mop_fail("granule_position must be between -9223372036854775808 and 9223372036854775807 unless unsigned_granule is yes")
            end
        end
        if mop_gb_value < _mop_zero then
            set mop_gb_value to mop_gb_value + _mop_two_64
        end
        set mop_gb_out to []
        set mop_gb_index to 0
        while mop_gb_index < 8
            append("mop_gb_out", decimal.to_number(mop_gb_value % _mop_256))
            set mop_gb_value to math.floor(mop_gb_value / _mop_256)
            set mop_gb_index to mop_gb_index + 1
        end
        give back mop_gb_out
    end

    set _mop_u64_signed to to (value)
        // Interpret an unsigned 64-bit bit pattern as two's-complement signed.
        // Private helper: require a confirmed finite whole-number input in
        // [0, 2^64-1] so arbitrary caller values cannot wrap silently.
        set mop_gs_value to _mop_decimal(value, "granule_position")
        if not _mop_decimal_is_finite(mop_gs_value) then
            _mop_fail("granule_position must be a finite whole number")
        end
        if mop_gs_value % _mop_one is not _mop_zero then
            _mop_fail("granule_position must be a whole number")
        end
        if mop_gs_value < _mop_zero or mop_gs_value > _mop_max_u64 then
            _mop_fail("granule_position must be an unsigned 64-bit whole number between 0 and 18446744073709551615")
        end
        if mop_gs_value >= _mop_two_63 then
            set mop_gs_value to mop_gs_value - _mop_two_64
        end
        if mop_gs_value >= _mop_neg_safe and mop_gs_value <= _mop_safe then
            give back decimal.to_number(mop_gs_value)
        end
        give back mop_gs_value
    end

    set _mop_zero_checksum to to (data)
        if not is_list(data) then
            _mop_fail("zero_checksum input must be a list of byte values")
        end
        if length(data) > OGG_MAX_CRC_BYTES then
            _mop_fail("zero_checksum input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)")
        end
        set mop_zc_out to []
        set mop_zc_index to 0
        while mop_zc_index < length(data)
            if not _mop_is_byte(data[mop_zc_index]) then
                _mop_fail("zero_checksum input bytes must be whole numbers from 0 to 255")
            end
            if mop_zc_index >= OGG_CHECKSUM_OFFSET and mop_zc_index < OGG_CHECKSUM_OFFSET + 4 then
                append("mop_zc_out", 0)
            else
                append("mop_zc_out", math.floor(data[mop_zc_index]))
            end
            set mop_zc_index to mop_zc_index + 1
        end
        give back mop_zc_out
    end

    set _mop_build_nibble_table to to ()
        // Build a fresh 16x16 nibble-XOR table (internal one-time builder).
        set mop_nt_table to []
        set mop_nt_left to 0
        while mop_nt_left < 16
            set mop_nt_right to 0
            while mop_nt_right < 16
                set mop_nt_value to 0
                set mop_nt_place to 1
                set mop_nt_a to mop_nt_left
                set mop_nt_b to mop_nt_right
                set mop_nt_bit to 0
                while mop_nt_bit < 4
                    if mop_nt_a % 2 is not mop_nt_b % 2 then
                        set mop_nt_value to mop_nt_value + mop_nt_place
                    end
                    set mop_nt_a to math.floor(mop_nt_a / 2)
                    set mop_nt_b to math.floor(mop_nt_b / 2)
                    set mop_nt_place to mop_nt_place * 2
                    set mop_nt_bit to mop_nt_bit + 1
                end
                append("mop_nt_table", mop_nt_value)
                set mop_nt_right to mop_nt_right + 1
            end
            set mop_nt_left to mop_nt_left + 1
        end
        give back mop_nt_table
    end

    set _mop_xor8_nib to to (nibble, left, right)
        set mop_xn_low to nibble[(left % 16) * 16 + (right % 16)]
        set mop_xn_high to nibble[math.floor(left / 16) * 16 + math.floor(right / 16)]
        give back mop_xn_low + mop_xn_high * 16
    end

    set _mop_xor8_calc to to (left, right)
        // Direct bitwise XOR avoids any lookup-table dependency.
        if not _mop_is_byte(left) or not _mop_is_byte(right) then
            _mop_fail("xor operands must be whole numbers from 0 to 255")
        end
        set mop_x8_a to math.floor(left)
        set mop_x8_b to math.floor(right)
        set mop_x8_result to 0
        set mop_x8_place to 1
        set mop_x8_bit to 0
        while mop_x8_bit < 8
            if mop_x8_a % 2 is not mop_x8_b % 2 then
                set mop_x8_result to mop_x8_result + mop_x8_place
            end
            set mop_x8_a to math.floor(mop_x8_a / 2)
            set mop_x8_b to math.floor(mop_x8_b / 2)
            set mop_x8_place to mop_x8_place * 2
            set mop_x8_bit to mop_x8_bit + 1
        end
        give back mop_x8_result
    end

    set _mop_xor32 to to (left, right)
        if not _mop_is_whole(left) or not _mop_is_whole(right) then
            _mop_fail("xor32 operands must be whole numbers")
        end
        if left < 0 or left > 4294967295 or right < 0 or right > 4294967295 then
            _mop_fail("xor32 operands must be 32-bit unsigned values")
        end
        set mop_x32_left to math.floor(left)
        set mop_x32_right to math.floor(right)
        set mop_x32_result to 0
        set mop_x32_place to 1
        set mop_x32_step to 0
        while mop_x32_step < 4
            set mop_x32_result to mop_x32_result + _mop_xor8_calc(mop_x32_left % 256, mop_x32_right % 256) * mop_x32_place
            set mop_x32_left to math.floor(mop_x32_left / 256)
            set mop_x32_right to math.floor(mop_x32_right / 256)
            set mop_x32_place to mop_x32_place * 256
            set mop_x32_step to mop_x32_step + 1
        end
        give back mop_x32_result
    end

    set _mop_crc_table_from_nibble to to (nibble)
        if not is_list(nibble) or length(nibble) is not 256 then
            _mop_fail("nibble table must contain exactly 256 entries")
        end
        set mop_ct_check to 0
        while mop_ct_check < 256
            if not _mop_is_byte(nibble[mop_ct_check]) or nibble[mop_ct_check] > 15 then
                _mop_fail("nibble table entries must be whole numbers from 0 to 15")
            end
            set mop_ct_check to mop_ct_check + 1
        end
        set mop_ct_table to []
        set mop_ct_entry to 0
        while mop_ct_entry < 256
            set mop_ct_value to mop_ct_entry * OGG_U32_TOP
            set mop_ct_bit to 0
            while mop_ct_bit < 8
                if mop_ct_value >= 2147483648 then
                    set mop_ct_shifted to (mop_ct_value * 2) % OGG_U32_MOD
                    set mop_ct_b0 to _mop_xor8_nib(nibble, mop_ct_shifted % 256, OGG_CRC_POLY % 256)
                    set mop_ct_b1 to _mop_xor8_nib(nibble, math.floor(mop_ct_shifted / 256) % 256, math.floor(OGG_CRC_POLY / 256) % 256)
                    set mop_ct_b2 to _mop_xor8_nib(nibble, math.floor(mop_ct_shifted / 65536) % 256, math.floor(OGG_CRC_POLY / 65536) % 256)
                    set mop_ct_b3 to _mop_xor8_nib(nibble, math.floor(mop_ct_shifted / OGG_U32_TOP) % 256, math.floor(OGG_CRC_POLY / OGG_U32_TOP) % 256)
                    set mop_ct_value to mop_ct_b0 + mop_ct_b1 * 256 + mop_ct_b2 * 65536 + mop_ct_b3 * OGG_U32_TOP
                else
                    set mop_ct_value to (mop_ct_value * 2) % OGG_U32_MOD
                end
                set mop_ct_bit to mop_ct_bit + 1
            end
            append("mop_ct_table", mop_ct_value)
            set mop_ct_entry to mop_ct_entry + 1
        end
        give back mop_ct_table
    end

    set _mop_crc_build_tables to to ()
        // Build the nibble table and byte-split CRC tables from scratch.
        set mop_ctb_nibble to _mop_build_nibble_table()
        set mop_ctb_full to _mop_crc_table_from_nibble(mop_ctb_nibble)
        set mop_ctb_layers to [mop_ctb_full]
        set mop_ctb_prev to mop_ctb_full
        set mop_ctb_layer to 1
        while mop_ctb_layer < 4
            set mop_ctb_next to []
            for each mop_ctb_pval in mop_ctb_prev
                set mop_ctb_p0 to mop_ctb_pval % 256
                set mop_ctb_p1 to math.floor(mop_ctb_pval / 256) % 256
                set mop_ctb_p2 to math.floor(mop_ctb_pval / 65536) % 256
                set mop_ctb_ptop to math.floor(mop_ctb_pval / OGG_U32_TOP) % 256
                set mop_ctb_base to mop_ctb_full[mop_ctb_ptop]
                set mop_ctb_e0 to mop_ctb_base % 256
                set mop_ctb_e1 to math.floor(mop_ctb_base / 256) % 256
                set mop_ctb_e2 to math.floor(mop_ctb_base / 65536) % 256
                set mop_ctb_e3 to math.floor(mop_ctb_base / OGG_U32_TOP) % 256
                set mop_ctb_n1 to _mop_xor8_nib(mop_ctb_nibble, mop_ctb_p0, mop_ctb_e1)
                set mop_ctb_n2 to _mop_xor8_nib(mop_ctb_nibble, mop_ctb_p1, mop_ctb_e2)
                set mop_ctb_n3 to _mop_xor8_nib(mop_ctb_nibble, mop_ctb_p2, mop_ctb_e3)
                append("mop_ctb_next", mop_ctb_e0 + mop_ctb_n1 * 256 + mop_ctb_n2 * 65536 + mop_ctb_n3 * OGG_U32_TOP)
            end
            append("mop_ctb_layers", mop_ctb_next)
            set mop_ctb_prev to mop_ctb_next
            set mop_ctb_layer to mop_ctb_layer + 1
        end
        set mop_ctb_l0 to []
        set mop_ctb_l1 to []
        set mop_ctb_l2 to []
        set mop_ctb_l3 to []
        set mop_ctb_m00 to []
        set mop_ctb_m01 to []
        set mop_ctb_m02 to []
        set mop_ctb_m03 to []
        set mop_ctb_m10 to []
        set mop_ctb_m11 to []
        set mop_ctb_m12 to []
        set mop_ctb_m13 to []
        set mop_ctb_m20 to []
        set mop_ctb_m21 to []
        set mop_ctb_m22 to []
        set mop_ctb_m23 to []
        set mop_ctb_m30 to []
        set mop_ctb_m31 to []
        set mop_ctb_m32 to []
        set mop_ctb_m33 to []
        set mop_ctb_x to 0
        while mop_ctb_x < 256
            set mop_ctb_e to mop_ctb_full[mop_ctb_x]
            append("mop_ctb_m00", mop_ctb_e % 256)
            append("mop_ctb_m01", math.floor(mop_ctb_e / 256) % 256)
            append("mop_ctb_m02", math.floor(mop_ctb_e / 65536) % 256)
            append("mop_ctb_m03", math.floor(mop_ctb_e / OGG_U32_TOP) % 256)
            set mop_ctb_e to mop_ctb_layers[1][mop_ctb_x]
            append("mop_ctb_m10", mop_ctb_e % 256)
            append("mop_ctb_m11", math.floor(mop_ctb_e / 256) % 256)
            append("mop_ctb_m12", math.floor(mop_ctb_e / 65536) % 256)
            append("mop_ctb_m13", math.floor(mop_ctb_e / OGG_U32_TOP) % 256)
            set mop_ctb_e to mop_ctb_layers[2][mop_ctb_x]
            append("mop_ctb_m20", mop_ctb_e % 256)
            append("mop_ctb_m21", math.floor(mop_ctb_e / 256) % 256)
            append("mop_ctb_m22", math.floor(mop_ctb_e / 65536) % 256)
            append("mop_ctb_m23", math.floor(mop_ctb_e / OGG_U32_TOP) % 256)
            set mop_ctb_e to mop_ctb_layers[3][mop_ctb_x]
            append("mop_ctb_m30", mop_ctb_e % 256)
            append("mop_ctb_m31", math.floor(mop_ctb_e / 256) % 256)
            append("mop_ctb_m32", math.floor(mop_ctb_e / 65536) % 256)
            append("mop_ctb_m33", math.floor(mop_ctb_e / OGG_U32_TOP) % 256)
            set mop_ctb_x to mop_ctb_x + 1
        end
        set mop_ctb_lo to []
        set mop_ctb_lo16 to []
        set mop_ctb_hi to []
        set mop_ctb_hi16 to []
        set mop_ctb_x to 0
        while mop_ctb_x < 256
            set mop_ctb_lob to mop_ctb_x % 16
            set mop_ctb_hib to math.floor(mop_ctb_x / 16)
            append("mop_ctb_lo", mop_ctb_lob)
            append("mop_ctb_lo16", mop_ctb_lob * 16)
            append("mop_ctb_hi", mop_ctb_hib)
            append("mop_ctb_hi16", mop_ctb_hib * 16)
            set mop_ctb_x to mop_ctb_x + 1
        end
        // Keep the t0..t3 compatibility views independent from m00..m03 so
        // mutating one field cannot silently poison the other table alias.
        set mop_ctb_t0 to _mop_copy_list(mop_ctb_m00)
        set mop_ctb_t1 to _mop_copy_list(mop_ctb_m01)
        set mop_ctb_t2 to _mop_copy_list(mop_ctb_m02)
        set mop_ctb_t3 to _mop_copy_list(mop_ctb_m03)
        give back {
            nibble: mop_ctb_nibble,
            table: mop_ctb_full,
            t0: mop_ctb_t0,
            t1: mop_ctb_t1,
            t2: mop_ctb_t2,
            t3: mop_ctb_t3,
            m00: mop_ctb_m00,
            m01: mop_ctb_m01,
            m02: mop_ctb_m02,
            m03: mop_ctb_m03,
            m10: mop_ctb_m10,
            m11: mop_ctb_m11,
            m12: mop_ctb_m12,
            m13: mop_ctb_m13,
            m20: mop_ctb_m20,
            m21: mop_ctb_m21,
            m22: mop_ctb_m22,
            m23: mop_ctb_m23,
            m30: mop_ctb_m30,
            m31: mop_ctb_m31,
            m32: mop_ctb_m32,
            m33: mop_ctb_m33,
            lo: mop_ctb_lo,
            lo16: mop_ctb_lo16,
            hi: mop_ctb_hi,
            hi16: mop_ctb_hi16
        }
    end


    set _mop_crc_clone_tables to to (tables)
        give back {
            nibble: _mop_copy_list(tables.nibble),
            table: _mop_copy_list(tables.table),
            t0: _mop_copy_list(tables.t0),
            t1: _mop_copy_list(tables.t1),
            t2: _mop_copy_list(tables.t2),
            t3: _mop_copy_list(tables.t3),
            m00: _mop_copy_list(tables.m00),
            m01: _mop_copy_list(tables.m01),
            m02: _mop_copy_list(tables.m02),
            m03: _mop_copy_list(tables.m03),
            m10: _mop_copy_list(tables.m10),
            m11: _mop_copy_list(tables.m11),
            m12: _mop_copy_list(tables.m12),
            m13: _mop_copy_list(tables.m13),
            m20: _mop_copy_list(tables.m20),
            m21: _mop_copy_list(tables.m21),
            m22: _mop_copy_list(tables.m22),
            m23: _mop_copy_list(tables.m23),
            m30: _mop_copy_list(tables.m30),
            m31: _mop_copy_list(tables.m31),
            m32: _mop_copy_list(tables.m32),
            m33: _mop_copy_list(tables.m33),
            lo: _mop_copy_list(tables.lo),
            lo16: _mop_copy_list(tables.lo16),
            hi: _mop_copy_list(tables.hi),
            hi16: _mop_copy_list(tables.hi16)
        }
    end

    set _mopi_crc_canonical to to ()
        // Private closure over the module cache. Variables and function-valued
        // variables are not importable properties, so callers cannot obtain
        // the live mutable cache record or any of its lists. Build the whole
        // table set locally and publish one complete immutable record only
        // after construction succeeds; a failed/interleaved build never
        // exposes partial tables or clears an already published cache.
        set mop_crc_cached to _mop_crc_cache
        if mop_crc_cached is nothing then
            set mop_crc_built to _mop_crc_build_tables()
            if _mop_crc_cache is nothing then
                set _mop_crc_cache to mop_crc_built
            end
            set mop_crc_cached to _mop_crc_cache
        end
        give back mop_crc_cached
    end

    set _mop_crc_canonical to to ()
        // Never hand out the live cache: every call returns a deep clone.
        give back _mop_crc_clone_tables(_mopi_crc_canonical())
    end

    set _mop_nibble_table to to ()
        // Return an independent copy so callers cannot poison the cache.
        give back _mop_copy_list(_mopi_crc_canonical().nibble)
    end

    set _mop_crc_table_ref to to ()
        // Return an independent copy of the canonical table.
        give back _mop_copy_list(_mopi_crc_canonical().table)
    end

    set _mop_crc_table to to ()
        // Return an independent freshly copied table.
        give back _mop_copy_list(_mop_crc_table_ref())
    end

    set _mop_crc_tables to to ()
        // Export an independent deep copy of the canonical table record.
        give back _mop_crc_clone_tables(_mopi_crc_canonical())
    end

    set _mop_crc_require_list to to (tables, name)
        _mop_crc_tables_check(tables)
        if not is_record(tables) then
            _mop_fail("CRC tables must be a record produced by the codec")
        end
        if not (name is in keys(tables)) then
            _mop_fail("CRC tables are missing required field " + name)
        end
        set mop_crl_value to collections.field(tables, name)
        if not is_list(mop_crl_value) or length(mop_crl_value) is not 256 then
            _mop_fail("CRC table field " + name + " must contain exactly 256 entries")
        end
        give back mop_crl_value
    end

    set _mop_crc_tables_check to to (tables)
        // Explicit content validation against the private canonical tables.
        // No caller-supplied record is trusted by identity or shallow equality.
        if not is_record(tables) then
            _mop_fail("CRC tables must be a record produced by the codec")
        end
        set mop_ctc_keys to keys(tables)
        set mop_ctc_expected to _mopi_crc_canonical()
        for each mop_ctc_name in ["nibble", "table", "t0", "t1", "t2", "t3", "m00", "m01", "m02", "m03", "m10", "m11", "m12", "m13", "m20", "m21", "m22", "m23", "m30", "m31", "m32", "m33", "lo", "lo16", "hi", "hi16"]
            if not (mop_ctc_name is in mop_ctc_keys) then
                _mop_fail("CRC tables are missing required field " + mop_ctc_name)
            end
            set mop_ctc_value to collections.field(tables, mop_ctc_name)
            if not is_list(mop_ctc_value) or length(mop_ctc_value) is not 256 then
                _mop_fail("CRC table field " + mop_ctc_name + " must contain exactly 256 entries")
            end
            set mop_ctc_expected_list to collections.field(mop_ctc_expected, mop_ctc_name)
            set mop_ctc_index to 0
            while mop_ctc_index < 256
                set mop_ctc_item to mop_ctc_value[mop_ctc_index]
                if not is_number(mop_ctc_item) or mop_ctc_item is not mop_ctc_expected_list[mop_ctc_index] then
                    _mop_fail("CRC table field " + mop_ctc_name + " entries are malformed or inconsistent")
                end
                set mop_ctc_index to mop_ctc_index + 1
            end
        end
        give back yes
    end

    set _mopi_crc_scan to to (crc, data, start, stop, tables, zero_from, zero_to)
        set mop_cr_nibble to tables.nibble
        set mop_cr_lo to tables.lo
        set mop_cr_lo16 to tables.lo16
        set mop_cr_hi to tables.hi
        set mop_cr_hi16 to tables.hi16
        set mop_cr_t0 to tables.m00
        set mop_cr_t1 to tables.m01
        set mop_cr_t2 to tables.m02
        set mop_cr_t3 to tables.m03
        set mop_cr_b0 to crc % 256
        set mop_cr_b1 to math.floor(crc / 256) % 256
        set mop_cr_b2 to math.floor(crc / 65536) % 256
        set mop_cr_b3 to math.floor(crc / OGG_U32_TOP) % 256
        set mop_cr_pos to start
        // Slicing-by-4: process full four-byte blocks without carrying state
        // bytes through four separate scalar update steps.
        while stop - mop_cr_pos >= 4
            if mop_cr_pos + 4 > zero_from and mop_cr_pos < zero_to then
                set mop_cr_x0 to 0
                if mop_cr_pos < zero_from or mop_cr_pos >= zero_to then
                    set mop_cr_x0 to data[mop_cr_pos]
                end
                set mop_cr_x1 to 0
                if mop_cr_pos + 1 < zero_from or mop_cr_pos + 1 >= zero_to then
                    set mop_cr_x1 to data[mop_cr_pos + 1]
                end
                set mop_cr_x2 to 0
                if mop_cr_pos + 2 < zero_from or mop_cr_pos + 2 >= zero_to then
                    set mop_cr_x2 to data[mop_cr_pos + 2]
                end
                set mop_cr_x3 to 0
                if mop_cr_pos + 3 < zero_from or mop_cr_pos + 3 >= zero_to then
                    set mop_cr_x3 to data[mop_cr_pos + 3]
                end
            else
                set mop_cr_x0 to data[mop_cr_pos]
                set mop_cr_x1 to data[mop_cr_pos + 1]
                set mop_cr_x2 to data[mop_cr_pos + 2]
                set mop_cr_x3 to data[mop_cr_pos + 3]
            end
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b3] + mop_cr_lo[mop_cr_x0]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b3] + mop_cr_hi[mop_cr_x0]]
            set mop_cr_i0 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b2] + mop_cr_lo[mop_cr_x1]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b2] + mop_cr_hi[mop_cr_x1]]
            set mop_cr_i1 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b1] + mop_cr_lo[mop_cr_x2]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b1] + mop_cr_hi[mop_cr_x2]]
            set mop_cr_i2 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b0] + mop_cr_lo[mop_cr_x3]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b0] + mop_cr_hi[mop_cr_x3]]
            set mop_cr_i3 to mop_cr_low + mop_cr_high * 16
            // T3[i0] ^ T2[i1] ^ T1[i2] ^ T0[i3] split per output byte.
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[tables.m30[mop_cr_i0]] + mop_cr_lo[tables.m20[mop_cr_i1]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[tables.m30[mop_cr_i0]] + mop_cr_hi[tables.m20[mop_cr_i1]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m10[mop_cr_i2]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m10[mop_cr_i2]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m00[mop_cr_i3]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m00[mop_cr_i3]]]
            set mop_cr_b0 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[tables.m31[mop_cr_i0]] + mop_cr_lo[tables.m21[mop_cr_i1]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[tables.m31[mop_cr_i0]] + mop_cr_hi[tables.m21[mop_cr_i1]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m11[mop_cr_i2]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m11[mop_cr_i2]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m01[mop_cr_i3]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m01[mop_cr_i3]]]
            set mop_cr_b1 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[tables.m32[mop_cr_i0]] + mop_cr_lo[tables.m22[mop_cr_i1]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[tables.m32[mop_cr_i0]] + mop_cr_hi[tables.m22[mop_cr_i1]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m12[mop_cr_i2]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m12[mop_cr_i2]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m02[mop_cr_i3]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m02[mop_cr_i3]]]
            set mop_cr_b2 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[tables.m33[mop_cr_i0]] + mop_cr_lo[tables.m23[mop_cr_i1]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[tables.m33[mop_cr_i0]] + mop_cr_hi[tables.m23[mop_cr_i1]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m13[mop_cr_i2]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m13[mop_cr_i2]]]
            set mop_cr_a to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_a] + mop_cr_lo[tables.m03[mop_cr_i3]]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_a] + mop_cr_hi[tables.m03[mop_cr_i3]]]
            set mop_cr_b3 to mop_cr_low + mop_cr_high * 16
            set mop_cr_pos to mop_cr_pos + 4
        end
        while mop_cr_pos < stop
            set mop_cr_byte to data[mop_cr_pos]
            if mop_cr_pos >= zero_from and mop_cr_pos < zero_to then
                set mop_cr_byte to 0
            end
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b3] + mop_cr_lo[mop_cr_byte]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b3] + mop_cr_hi[mop_cr_byte]]
            set mop_cr_idx to mop_cr_low + mop_cr_high * 16
            set mop_cr_t0v to mop_cr_t0[mop_cr_idx]
            set mop_cr_t1v to mop_cr_t1[mop_cr_idx]
            set mop_cr_t2v to mop_cr_t2[mop_cr_idx]
            set mop_cr_t3v to mop_cr_t3[mop_cr_idx]
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b0] + mop_cr_lo[mop_cr_t1v]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b0] + mop_cr_hi[mop_cr_t1v]]
            set mop_cr_nb1 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b1] + mop_cr_lo[mop_cr_t2v]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b1] + mop_cr_hi[mop_cr_t2v]]
            set mop_cr_nb2 to mop_cr_low + mop_cr_high * 16
            set mop_cr_low to mop_cr_nibble[mop_cr_lo16[mop_cr_b2] + mop_cr_lo[mop_cr_t3v]]
            set mop_cr_high to mop_cr_nibble[mop_cr_hi16[mop_cr_b2] + mop_cr_hi[mop_cr_t3v]]
            set mop_cr_nb3 to mop_cr_low + mop_cr_high * 16
            set mop_cr_b0 to mop_cr_t0v
            set mop_cr_b1 to mop_cr_nb1
            set mop_cr_b2 to mop_cr_nb2
            set mop_cr_b3 to mop_cr_nb3
            set mop_cr_pos to mop_cr_pos + 1
        end
        give back mop_cr_b0 + mop_cr_b1 * 256 + mop_cr_b2 * 65536 + mop_cr_b3 * OGG_U32_TOP
    end

    set _mop_crc_scan to to (crc, data, start, stop, tables, zero_from, zero_to)
        _mop_crc_tables_check(tables)
        give back _mopi_crc_scan(crc, data, start, stop, tables, zero_from, zero_to)
    end

    set _mop_crc_range to to (crc, data, start, stop, tables, zero_from, zero_to)
        if not _mop_is_whole(crc) or crc < 0 or crc > 4294967295 then
            _mop_fail("crc must be a 32-bit unsigned whole number")
        end
        if not is_list(data) then
            _mop_fail("CRC input must be a list of byte values")
        end
        if length(data) > OGG_MAX_CRC_BYTES then
            _mop_fail("CRC input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)")
        end
        set mop_cr_check to 0
        while mop_cr_check < length(data)
            if not _mop_is_byte(data[mop_cr_check]) then
                _mop_fail("CRC input byte at index " + to_text(mop_cr_check) + " must be a whole number from 0 to 255")
            end
            set mop_cr_check to mop_cr_check + 1
        end
        if not _mop_is_whole(start) or not _mop_is_whole(stop) then
            _mop_fail("CRC range bounds must be whole numbers")
        end
        if start < 0 or stop < start or stop > length(data) then
            _mop_fail("CRC range bounds are invalid")
        end
        if not _mop_is_whole(zero_from) or not _mop_is_whole(zero_to) then
            _mop_fail("CRC zero-range bounds must be whole numbers")
        end
        if zero_from is not -1 or zero_to is not -1 then
            if zero_from < 0 or zero_to < zero_from or zero_to > length(data) then
                _mop_fail("CRC zero-range bounds are invalid")
            end
        end
        _mop_crc_tables_check(tables)
        give back _mopi_crc_scan(math.floor(crc), data, math.floor(start), math.floor(stop), tables, math.floor(zero_from), math.floor(zero_to))
    end

    set _mop_crc_update to to (crc, data, tables)
        if not _mop_is_whole(crc) or crc < 0 or crc > 4294967295 then
            _mop_fail("crc must be a 32-bit unsigned whole number")
        end
        set mop_cu_conv_raw to _mop_try_crc_bytes(data)
        if mop_cu_conv_raw.ok is no then
            _mop_fail(mop_cu_conv_raw.error)
        end
        set mop_cu_conv to mop_cu_conv_raw.data
        set mop_cu_tables to tables
        if mop_cu_tables is nothing then
            set mop_cu_tables to _mopi_crc_canonical()
        else
            _mop_crc_tables_check(mop_cu_tables)
        end
        give back _mopi_crc_scan(math.floor(crc), mop_cu_conv, 0, length(mop_cu_conv), mop_cu_tables, -1, -1)
    end

    set _mop_is_complete_page_structure to to (data, trusted)
        // Ignore caller trust and validate the bounded byte list.
        if not is_list(data) then
            _mop_fail("page structure input must be a list of byte values")
        end
        if length(data) > OGG_MAX_CRC_BYTES then
            _mop_fail("page structure input must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes")
        end
        set mop_ic_data to _mop_copy_list(data)
        set mop_ic_check to 0
        while mop_ic_check < length(mop_ic_data)
            if not _mop_is_byte(mop_ic_data[mop_ic_check]) then
                _mop_fail("page structure input bytes must be whole numbers from 0 to 255")
            end
            set mop_ic_check to mop_ic_check + 1
        end
        if length(mop_ic_data) < OGG_MIN_HEADER_SIZE then
            give back no
        end
        if not _mop_capture_matches(mop_ic_data) then
            give back no
        end
        if mop_ic_data[4] is not 0 then
            give back no
        end
        if mop_ic_data[5] >= 8 then
            give back no
        end
        set mop_ic_segment_count to mop_ic_data[26]
        set mop_ic_table_end to OGG_MIN_HEADER_SIZE + mop_ic_segment_count
        if length(mop_ic_data) < mop_ic_table_end then
            give back no
        end
        set mop_ic_body_length to 0
        set mop_ic_index to OGG_MIN_HEADER_SIZE
        while mop_ic_index < mop_ic_table_end
            if not _mop_is_byte(mop_ic_data[mop_ic_index]) then
                give back no
            end
            set mop_ic_body_length to mop_ic_body_length + mop_ic_data[mop_ic_index]
            set mop_ic_index to mop_ic_index + 1
        end
        if length(mop_ic_data) is not mop_ic_table_end + mop_ic_body_length then
            give back no
        end
        give back yes
    end

    to compute_crc32(value, zero_checksum_field)
        set mop_cc_conv to _mop_try_crc_bytes(value)
        if mop_cc_conv.ok is no then
            _mop_fail(mop_cc_conv.error)
        end
        set mop_cc_data to mop_cc_conv.data
        set mop_cc_zero to no
        if zero_checksum_field is yes then
            set mop_cc_zero to yes
        else if zero_checksum_field is no then
            set mop_cc_zero to no
        else if zero_checksum_field is nothing then
            if _mop_is_complete_page_structure(mop_cc_data, yes) then
                set mop_cc_zero to yes
            end
        else
            _mop_fail("zero_checksum must be yes or no")
        end
        set mop_cc_tables to _mopi_crc_canonical()
        if mop_cc_zero is yes then
            give back _mopi_crc_scan(0, mop_cc_data, 0, length(mop_cc_data), mop_cc_tables, OGG_CHECKSUM_OFFSET, OGG_CHECKSUM_OFFSET + 4)
        end
        give back _mopi_crc_scan(0, mop_cc_data, 0, length(mop_cc_data), mop_cc_tables, -1, -1)
    end

    set _mopi_validate_crc_data_core to to (mop_vc_data, mop_vc_tables)
        set mop_vc_bytes_data to mop_vc_data
        set mop_vc_tbl to mop_vc_tables
        if mop_vc_bytes_data is not mop_vc_bytes_data then
            give back no
        end
        if length(mop_vc_bytes_data) < OGG_MIN_HEADER_SIZE then
            give back no
        end
        set mop_vc_offset to 0
        while mop_vc_offset < length(mop_vc_bytes_data)
            if length(mop_vc_bytes_data) - mop_vc_offset < OGG_MIN_HEADER_SIZE then
                give back no
            end
            if not _mop_capture_matches_at_core(mop_vc_bytes_data, mop_vc_offset) then
                give back no
            end
            if mop_vc_bytes_data[mop_vc_offset + 4] is not 0 then
                give back no
            end
            if mop_vc_bytes_data[mop_vc_offset + 5] >= 8 then
                give back no
            end
            set mop_vc_segment_count to mop_vc_bytes_data[mop_vc_offset + 26]
            set mop_vc_table_end to mop_vc_offset + OGG_MIN_HEADER_SIZE + mop_vc_segment_count
            if length(mop_vc_bytes_data) < mop_vc_table_end then
                give back no
            end
            set mop_vc_body_length to 0
            set mop_vc_index to mop_vc_offset + OGG_MIN_HEADER_SIZE
            while mop_vc_index < mop_vc_table_end
                if not _mop_is_byte(mop_vc_bytes_data[mop_vc_index]) then
                    give back no
                end
                set mop_vc_body_length to mop_vc_body_length + mop_vc_bytes_data[mop_vc_index]
                set mop_vc_index to mop_vc_index + 1
            end
            set mop_vc_total to mop_vc_table_end + mop_vc_body_length
            if length(mop_vc_bytes_data) < mop_vc_total then
                give back no
            end
            set mop_vc_stored to _mop_u32le_core(mop_vc_bytes_data, mop_vc_offset + OGG_CHECKSUM_OFFSET)
            // Build the CRC tables only once a structurally valid page has been
            // reached; malformed or truncated inputs never pay table cost.
            if mop_vc_tbl is nothing then
                set mop_vc_tbl to _mopi_crc_canonical()
            end
            set mop_vc_computed to _mopi_crc_scan(0, mop_vc_bytes_data, mop_vc_offset, mop_vc_total, mop_vc_tbl, mop_vc_offset + OGG_CHECKSUM_OFFSET, mop_vc_offset + OGG_CHECKSUM_OFFSET + 4)
            if mop_vc_stored is not mop_vc_computed then
                give back no
            end
            set mop_vc_offset to mop_vc_total
        end
        give back yes
    end

    set _mop_validate_crc_data_core to to (mop_vc_data, mop_vc_tables)
        if mop_vc_tables is not nothing then
            _mop_crc_tables_check(mop_vc_tables)
        end
        give back _mopi_validate_crc_data_core(mop_vc_data, mop_vc_tables)
    end

    set _mop_validate_crc_data to to (mop_vc_data, mop_vc_tables, mop_vc_trusted)
        // Ignore caller trust: always validate the byte buffer and any table.
        if not is_list(mop_vc_data) then
            _mop_fail("CRC input must be a list of byte values")
        end
        if length(mop_vc_data) > OGG_MAX_CRC_STREAM_BYTES then
            _mop_fail("CRC input must be at most " + to_text(OGG_MAX_CRC_STREAM_BYTES) + " bytes")
        end
        set mop_vc_checked to _mop_copy_list(mop_vc_data)
        set mop_vc_check to 0
        while mop_vc_check < length(mop_vc_checked)
            if not _mop_is_byte(mop_vc_checked[mop_vc_check]) then
                _mop_fail("CRC input bytes must be whole numbers from 0 to 255")
            end
            set mop_vc_check to mop_vc_check + 1
        end
        if mop_vc_tables is not nothing then
            _mop_crc_tables_check(mop_vc_tables)
        end
        give back _mopi_validate_crc_data_core(mop_vc_checked, mop_vc_tables)
    end

    set _mopi_validate_single_page_data to to (data, tables)
        if length(data) < OGG_MIN_HEADER_SIZE then
            give back no
        end
        if not _mop_capture_matches_at_core(data, 0) then
            give back no
        end
        if data[4] is not 0 or data[5] >= 8 then
            give back no
        end
        set mop_vs_count to data[26]
        set mop_vs_table_end to OGG_MIN_HEADER_SIZE + mop_vs_count
        if length(data) < mop_vs_table_end then
            give back no
        end
        set mop_vs_body_length to 0
        set mop_vs_index to OGG_MIN_HEADER_SIZE
        while mop_vs_index < mop_vs_table_end
            if not _mop_is_byte(data[mop_vs_index]) then
                give back no
            end
            set mop_vs_body_length to mop_vs_body_length + data[mop_vs_index]
            set mop_vs_index to mop_vs_index + 1
        end
        if length(data) is not mop_vs_table_end + mop_vs_body_length then
            give back no
        end
        set mop_vs_stored to _mop_u32le_core(data, OGG_CHECKSUM_OFFSET)
        set mop_vs_tbl to tables
        if mop_vs_tbl is nothing then
            set mop_vs_tbl to _mopi_crc_canonical()
        end
        set mop_vs_computed to _mopi_crc_scan(0, data, 0, length(data), mop_vs_tbl, OGG_CHECKSUM_OFFSET, OGG_CHECKSUM_OFFSET + 4)
        if mop_vs_stored is mop_vs_computed then
            give back yes
        end
        give back no
    end

    set _mop_validate_single_page_data to to (data, tables)
        if tables is not nothing then
            _mop_crc_tables_check(tables)
        end
        give back _mopi_validate_single_page_data(data, tables)
    end

    set _mop_stream_layout_at to to (data, start)
        set mop_sl_rem to length(data) - start
        if mop_sl_rem >= 4 then
            if not _mop_capture_matches_at(data, start, yes) then
                give back {ok: no, complete: no, target: 0}
            end
        end
        if mop_sl_rem < OGG_MIN_HEADER_SIZE then
            give back {ok: yes, complete: no, target: OGG_MIN_HEADER_SIZE}
        end
        set mop_sl_count to data[start + 26]
        if not _mop_is_byte(mop_sl_count) then
            give back {ok: no, complete: no, target: 0}
        end
        set mop_sl_header_size to OGG_MIN_HEADER_SIZE + mop_sl_count
        if mop_sl_rem < mop_sl_header_size then
            give back {ok: yes, complete: no, target: mop_sl_header_size}
        end
        set mop_sl_body_length to 0
        set mop_sl_index to 0
        while mop_sl_index < mop_sl_count
            set mop_sl_lace to data[start + OGG_MIN_HEADER_SIZE + mop_sl_index]
            if not _mop_is_byte(mop_sl_lace) then
                give back {ok: no, complete: no, target: 0}
            end
            set mop_sl_body_length to mop_sl_body_length + mop_sl_lace
            set mop_sl_index to mop_sl_index + 1
        end
        set mop_sl_total to mop_sl_header_size + mop_sl_body_length
        if mop_sl_rem < mop_sl_total then
            give back {ok: yes, complete: no, target: mop_sl_total}
        end
        give back {ok: yes, complete: yes, target: mop_sl_total}
    end

    to validate_crc(value, single_page)
        // Error contract: this validator returns no for well-typed byte
        // inputs that are oversized or structurally invalid. Input length caps
        // are checked before element inspection at every helper boundary, so
        // an oversized list (even one carrying a malformed element) returns no
        // in O(1) without scanning elements. Within the cap, malformed UTF-8
        // text and malformed byte elements (non-number, fractional, negative,
        // or >255) are caller input errors and raise Runtime with a
        // media_ogg_page diagnostic, matching compute_crc32 and the chunk and
        // stream validators. parse_page_header and parse_page instead return
        // structured bad_encoding/too_large records, and is_ogg_page is a
        // total detector that returns no for malformed or malformed-UTF-8
        // input without raising.
        set mop_vc_single to no
        if single_page is yes then
            set mop_vc_single to yes
        else if single_page is no or single_page is nothing then
            set mop_vc_single to no
        else
            _mop_fail("single_page must be yes or no")
        end
        set mop_vc_conv to _mop_try_crc_bytes(value)
        if mop_vc_conv.ok is no then
            if mop_vc_conv.error_code is "bad_type" or mop_vc_conv.error_code is "bad_encoding" then
                _mop_fail(mop_vc_conv.error)
            end
            give back no
        end
        set mop_vc_tables to nothing
        if mop_vc_single is yes then
            give back _mopi_validate_single_page_data(mop_vc_conv.data, mop_vc_tables)
        end
        give back _mopi_validate_crc_data_core(mop_vc_conv.data, mop_vc_tables)
    end

    to validate_single_page(value)
        give back validate_crc(value, yes)
    end

    set _mopi_text_utf8_valid_bounded to to (value)
        // Scalar-safe UTF-8 validity probe for a bounded chunk. Uses the
        // byte-authoritative classifier so malformed/over-budget values are
        // classified with bounded regex work and never materialize a full
        // bytes.from_text list. Returns yes for valid text (including valid
        // over-budget text), no for malformed or non-text input.
        if not is_text(value) then
            give back no
        end
        set mop_tuvb_status to _mop_text_utf8_byte_len_capped(value, OGG_MAX_CRC_STREAM_BYTES)
        if mop_tuvb_status is -2 then
            give back no
        end
        give back yes
    end

    set _mop_validate_crc_chunks_bytes to to (chunks, stop)
        // Byte-budget overflow within the chunk-cardinality cap is handled in
        // validate_crc_chunks's cheap length pass. Before returning no,
        // validate byte elements of bounded list chunks up to and including
        // the overflowing chunk so malformed input still surfaces as the
        // documented Runtime error. Lists above OGG_MAX_CRC_CHUNKS return no
        // from the cardinality length rule before this helper is called, even
        // if entries are malformed. A chunk larger than
        // the entire streaming cap is rejected by the length rule before any
        // element inspection, exactly like _mop_try_stream_bytes/_mop_try_bytes;
        // skipping it keeps total pre-validation work bounded (earlier chunks
        // fit in the stream budget and the failing chunk is at most one cap).
        set mop_vcb_index to 0
        set mop_vcb_limit to stop
        if mop_vcb_limit > length(chunks) then
            set mop_vcb_limit to length(chunks)
        end
        set mop_vcb_last to nothing
        while mop_vcb_index < mop_vcb_limit
            set mop_vcb_chunk to chunks[mop_vcb_index]
            if is_list(mop_vcb_chunk) then
                set mop_vcb_chunk_len to length(mop_vcb_chunk)
                if mop_vcb_chunk_len > OGG_MAX_CRC_STREAM_BYTES then
                    set mop_vcb_last to nothing
                else if mop_vcb_last is nothing or mop_vcb_chunk is not mop_vcb_last then
                    // Repeated identical page buffers are common in budget
                    // tests; validate each distinct value once.
                    set mop_vcb_byte_index to 0
                    while mop_vcb_byte_index < mop_vcb_chunk_len
                        set mop_vcb_block_end to mop_vcb_byte_index + 65536
                        if mop_vcb_block_end > mop_vcb_chunk_len then
                            set mop_vcb_block_end to mop_vcb_chunk_len
                        end
                        while mop_vcb_byte_index < mop_vcb_block_end
                            if not _mop_is_byte(mop_vcb_chunk[mop_vcb_byte_index]) then
                                _mop_fail("Ogg stream byte at index " + to_text(mop_vcb_byte_index) + " must be a whole number from 0 to 255")
                            end
                            set mop_vcb_byte_index to mop_vcb_byte_index + 1
                        end
                    end
                    set mop_vcb_last to mop_vcb_chunk
                end
            else if is_text(mop_vcb_chunk) then
                // Text chunks need the same up-to-overflow validation as list
                // chunks. Chunks larger than the whole stream budget are
                // skipped before inspection for O(1) oversized rejection;
                // bounded chunks are byte/UTF-8 validated and malformed text
                // surfaces the same Runtime diagnostic as list bytes.
                set mop_vcb_chunk_len to length(mop_vcb_chunk)
                if mop_vcb_chunk_len > OGG_MAX_CRC_STREAM_BYTES then
                    // Still classify malformed UTF-8 before the oversized
                    // early-out: valid over-budget text remains no, malformed
                    // text surfaces the documented Runtime diagnostic.
                    set mop_vcb_probe_len to _mop_text_utf8_len_capped(mop_vcb_chunk, OGG_MAX_CRC_STREAM_BYTES)
                    if mop_vcb_probe_len is -2 then
                        _mop_fail("Ogg stream text must be valid UTF-8")
                    end
                    set mop_vcb_last to nothing
                else if mop_vcb_last is nothing or mop_vcb_chunk is not mop_vcb_last then
                    set mop_vcb_text_len to _mop_text_utf8_len_capped(mop_vcb_chunk, OGG_MAX_CRC_STREAM_BYTES)
                    if mop_vcb_text_len is -2 then
                        // Byte-authoritative classifier reports malformed
                        // text without materializing encoded bytes; valid
                        // over-budget chunks stay classified as too_large
                        // (validate_crc_chunks returns no for them).
                        _mop_fail("Ogg stream text must be valid UTF-8")
                    end
                    set mop_vcb_last to mop_vcb_chunk
                end
            else
                set mop_vcb_last to nothing
            end
            set mop_vcb_index to mop_vcb_index + 1
        end
    end

    to validate_crc_chunks(chunks, single_page)
        if not is_list(chunks) then
            _mop_fail("chunks must be a list of page byte buffers")
        end
        set mop_vcc_single to no
        if single_page is yes then
            set mop_vcc_single to yes
        else if single_page is no or single_page is nothing then
            set mop_vcc_single to no
        else
            _mop_fail("single_page must be yes or no")
        end
        if length(chunks) is 0 then
            give back no
        end
        if length(chunks) > OGG_MAX_CRC_CHUNKS then
            // The chunk-cardinality cap is a length rule: reject over-cap
            // lists in O(1) before element inspection, even when entries are
            // malformed. Byte-budget overflow within the cap still validates
            // elements up to and including the overflowing chunk above.
            give back no
        end
        set mop_vcc_total to 0
        set mop_vcc_scanned to 0
        for each mop_vcc_chunk in chunks
            set mop_vcc_scanned to mop_vcc_scanned + 1
            if is_list(mop_vcc_chunk) then
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    _mop_validate_crc_chunks_bytes(chunks, mop_vcc_scanned)
                    give back no
                end
                set mop_vcc_total to mop_vcc_total + length(mop_vcc_chunk)
            else if is_text(mop_vcc_chunk) then
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    _mop_validate_crc_chunks_bytes(chunks, mop_vcc_scanned)
                    give back no
                end
                set mop_vcc_text_len to _mop_text_utf8_len_capped(mop_vcc_chunk, OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total)
                if mop_vcc_text_len < 0 then
                    _mop_validate_crc_chunks_bytes(chunks, mop_vcc_scanned)
                    give back no
                end
                set mop_vcc_total to mop_vcc_total + mop_vcc_text_len
            else
                _mop_fail("Ogg page must be text or a list of byte values")
            end
        end
        set mop_vcc_tables to nothing
        set mop_vcc_total to 0
        set mop_vcc_validated to 0
        set mop_vcc_buf to []
        set mop_vcc_need to 0
        set mop_vcc_pages to 0
        for each mop_vcc_chunk in chunks
            if is_list(mop_vcc_chunk) then
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    give back no
                end
            else if is_text(mop_vcc_chunk) then
                if length(mop_vcc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vcc_total then
                    give back no
                end
            end
            set mop_vcc_conv to _mop_try_stream_bytes(mop_vcc_chunk)
            if mop_vcc_conv.ok is no then
                if mop_vcc_conv.error_code is "bad_type" or mop_vcc_conv.error_code is "bad_encoding" then
                    _mop_fail(mop_vcc_conv.error)
                end
                give back no
            end
            set mop_vcc_total to mop_vcc_total + length(mop_vcc_conv.data)
            if mop_vcc_total > OGG_MAX_CRC_STREAM_BYTES then
                give back no
            end
            // Match validate_stream_chunks: zero-byte chunks are harmless
            // no-ops, but a list with no non-empty chunk still returns no.
            if length(mop_vcc_conv.data) > 0 then
                set mop_vcc_validated to mop_vcc_validated + 1
                set mop_vcc_data to mop_vcc_conv.data
                set mop_vcc_pos to 0
                set mop_vcc_done to no
                // Fast path for page-aligned chunks (the common case): validate
                // the whole chunk in one call rather than per page. If it is
                // not a clean sequence of complete pages, fall back to the
                // incremental assembler below.
                if length(mop_vcc_buf) is 0 and length(mop_vcc_data) > 0 then
                    if mop_vcc_tables is nothing then
                        set mop_vcc_tables to _mopi_crc_canonical()
                    end
                    set mop_vcc_fast to no
                    if mop_vcc_single is yes then
                        if _mopi_validate_single_page_data(mop_vcc_data, mop_vcc_tables) is yes then
                            set mop_vcc_fast to yes
                        end
                    else
                        if _mopi_validate_crc_data_core(mop_vcc_data, mop_vcc_tables) is yes then
                            set mop_vcc_fast to yes
                        end
                    end
                    if mop_vcc_fast is yes then
                        set mop_vcc_pages to mop_vcc_pages + 1
                        if mop_vcc_single is yes and mop_vcc_pages > 1 then
                            give back no
                        end
                        set mop_vcc_done to yes
                    end
                end
                while mop_vcc_done is no
                    if length(mop_vcc_buf) > 0 then
                        if mop_vcc_need > 0 and length(mop_vcc_buf) < mop_vcc_need then
                            set mop_vcc_take to mop_vcc_need - length(mop_vcc_buf)
                            if length(mop_vcc_data) - mop_vcc_pos < mop_vcc_take then
                                set mop_vcc_take to length(mop_vcc_data) - mop_vcc_pos
                            end
                            set mop_vcc_fill to 0
                            while mop_vcc_fill < mop_vcc_take
                                append("mop_vcc_buf", mop_vcc_data[mop_vcc_pos])
                                set mop_vcc_pos to mop_vcc_pos + 1
                                set mop_vcc_fill to mop_vcc_fill + 1
                            end
                            if length(mop_vcc_buf) < mop_vcc_need then
                                set mop_vcc_done to yes
                            end
                        else
                            set mop_vcc_layout to _mop_stream_layout_at(mop_vcc_buf, 0)
                            if mop_vcc_layout.ok is not yes then
                                give back no
                            end
                            if mop_vcc_layout.complete is no then
                                set mop_vcc_need to mop_vcc_layout.target
                            else
                                if mop_vcc_tables is nothing then
                                    set mop_vcc_tables to _mopi_crc_canonical()
                                end
                                if _mopi_validate_crc_data_core(mop_vcc_buf, mop_vcc_tables) is not yes then
                                    give back no
                                end
                                set mop_vcc_pages to mop_vcc_pages + 1
                                if mop_vcc_single is yes and mop_vcc_pages > 1 then
                                    give back no
                                end
                                if length(mop_vcc_buf) > mop_vcc_layout.target then
                                    set mop_vcc_buf to _mop_slice_internal(mop_vcc_buf, mop_vcc_layout.target, length(mop_vcc_buf))
                                else
                                    set mop_vcc_buf to []
                                end
                                set mop_vcc_need to 0
                            end
                        end
                    else if mop_vcc_pos >= length(mop_vcc_data) then
                        set mop_vcc_done to yes
                    else
                        set mop_vcc_layout to _mop_stream_layout_at(mop_vcc_data, mop_vcc_pos)
                        if mop_vcc_layout.ok is not yes then
                            give back no
                        end
                        if mop_vcc_layout.complete is no then
                            set mop_vcc_need to mop_vcc_layout.target
                            while mop_vcc_pos < length(mop_vcc_data)
                                append("mop_vcc_buf", mop_vcc_data[mop_vcc_pos])
                                set mop_vcc_pos to mop_vcc_pos + 1
                            end
                            if length(mop_vcc_buf) < mop_vcc_need then
                                set mop_vcc_done to yes
                            end
                        else
                            if mop_vcc_tables is nothing then
                                set mop_vcc_tables to _mopi_crc_canonical()
                            end
                            if mop_vcc_pos is 0 and mop_vcc_layout.target is length(mop_vcc_data) then
                                if _mopi_validate_crc_data_core(mop_vcc_data, mop_vcc_tables) is not yes then
                                    give back no
                                end
                            else
                                set mop_vcc_page to _mop_slice_internal(mop_vcc_data, mop_vcc_pos, mop_vcc_pos + mop_vcc_layout.target)
                                if _mopi_validate_crc_data_core(mop_vcc_page, mop_vcc_tables) is not yes then
                                    give back no
                                end
                            end
                            set mop_vcc_pages to mop_vcc_pages + 1
                            if mop_vcc_single is yes and mop_vcc_pages > 1 then
                                give back no
                            end
                            set mop_vcc_pos to mop_vcc_pos + mop_vcc_layout.target
                        end
                    end
                end
            end
        end
        if mop_vcc_validated is 0 then
            give back no
        end
        if length(mop_vcc_buf) > 0 then
            give back no
        end
        if mop_vcc_pages is 0 then
            give back no
        end
        give back yes
    end

    set _mop_lacing_analyze to to (segments)
        if not is_list(segments) then
            _mop_fail("segment table must be a list of lacing byte values")
        end
        if length(segments) > OGG_MAX_SEGMENTS then
            _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
        end
        set mop_ls_segments to []
        set mop_ls_copy_index to 0
        while mop_ls_copy_index < length(segments)
            if not _mop_is_byte(segments[mop_ls_copy_index]) then
                _mop_fail("lacing value at index " + to_text(mop_ls_copy_index) + " must be a whole number from 0 to 255")
            end
            append("mop_ls_segments", math.floor(segments[mop_ls_copy_index]))
            set mop_ls_copy_index to mop_ls_copy_index + 1
        end
        set mop_ls_body_length to 0
        set mop_ls_cont_indices to []
        set mop_ls_packet_count to 0
        set mop_ls_index to 0
        while mop_ls_index < length(mop_ls_segments)
            set mop_ls_byte to mop_ls_segments[mop_ls_index]
            set mop_ls_body_length to mop_ls_body_length + mop_ls_byte
            if mop_ls_byte is 255 then
                append("mop_ls_cont_indices", mop_ls_index)
            else
                set mop_ls_packet_count to mop_ls_packet_count + 1
            end
            set mop_ls_index to mop_ls_index + 1
        end
        // An empty lacing table contains no packet at all: nothing is
        // completed (packet_count stays 0) and no packet is left open, so
        // ends_packet is no rather than the "yes" used for a closed table.
        set mop_ls_ends_packet to no
        set mop_ls_last to nothing
        if length(mop_ls_segments) > 0 then
            set mop_ls_last to mop_ls_segments[length(mop_ls_segments) - 1]
            if mop_ls_last is not 255 then
                set mop_ls_ends_packet to yes
            end
        end
        set mop_ls_segments_out to []
        set mop_ls_lacing_out to []
        set mop_ls_out_index to 0
        while mop_ls_out_index < length(mop_ls_segments)
            append("mop_ls_segments_out", mop_ls_segments[mop_ls_out_index])
            append("mop_ls_lacing_out", mop_ls_segments[mop_ls_out_index])
            set mop_ls_out_index to mop_ls_out_index + 1
        end
        set mop_ls_has_continuation to no
        if length(mop_ls_cont_indices) > 0 then
            set mop_ls_has_continuation to yes
        end
        give back {
            ok: yes,
            count: length(mop_ls_segments),
            segment_count: length(mop_ls_segments),
            segments: mop_ls_segments_out,
            lacing: mop_ls_lacing_out,
            body_length: mop_ls_body_length,
            body_size: mop_ls_body_length,
            has_continuation: mop_ls_has_continuation,
            lacing_has_255: mop_ls_has_continuation,
            // Raw lacing tables have no page header: 255 lacing values are
            // reported through has_continuation/lacing_has_255, never as the
            // header continuation flag.
            continued: no,
            header_continued: no,
            cont_count: length(mop_ls_cont_indices),
            continued_segments: mop_ls_cont_indices,
            packet_count: mop_ls_packet_count,
            packets: mop_ls_packet_count,
            ends_packet: mop_ls_ends_packet,
            last: mop_ls_last
        }
    end

    set _mop_flag to to (header_type, place)
        if not _mop_is_whole(header_type) or header_type < 0 or header_type > 255 then
            _mop_fail("header_type must be a whole number from 0 to 255")
        end
        if not _mop_is_whole(place) or place < 1 or place > 128 then
            _mop_fail("flag mask must be a byte bit mask from 1 to 128")
        end
        set mop_f_place to math.floor(place)
        if mop_f_place is not 1 and mop_f_place is not 2 and mop_f_place is not 4 and mop_f_place is not 8 and mop_f_place is not 16 and mop_f_place is not 32 and mop_f_place is not 64 and mop_f_place is not 128 then
            _mop_fail("flag mask must be a power of two")
        end
        if math.floor(math.floor(header_type) / mop_f_place) % 2 is 1 then
            give back yes
        end
        give back no
    end

    set _mop_lacing_from_page to to (data, trusted)
        // Ignore caller trust: accept only bounded text or validated byte lists.
        set mop_lfp_data to data
        if is_text(mop_lfp_data) then
            set mop_lfp_data to _mop_bytes(mop_lfp_data, "page")
        else if is_list(mop_lfp_data) then
            if length(mop_lfp_data) > OGG_MAX_INPUT_BYTES then
                _mop_fail("page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            set mop_lfp_check to 0
            while mop_lfp_check < length(mop_lfp_data)
                if not _mop_is_byte(mop_lfp_data[mop_lfp_check]) then
                    _mop_fail("page byte at index " + to_text(mop_lfp_check) + " must be a whole number from 0 to 255")
                end
                set mop_lfp_check to mop_lfp_check + 1
            end
        else
            _mop_fail("page must be text or a list of byte values")
        end
        give back _mop_lacing_from_page_validated(mop_lfp_data)
    end

    set _mop_lacing_from_page_validated to to (mop_lfp_data)
        if length(mop_lfp_data) < OGG_MIN_HEADER_SIZE then
            give back nothing
        end
        if not _mop_capture_matches_at(mop_lfp_data, 0, yes) then
            give back nothing
        end
        if mop_lfp_data[4] is not 0 then
            give back nothing
        end
        if mop_lfp_data[5] >= 8 then
            give back nothing
        end
        set mop_lfp_count to mop_lfp_data[26]
        set mop_lfp_table_end to OGG_MIN_HEADER_SIZE + mop_lfp_count
        if length(mop_lfp_data) < mop_lfp_table_end then
            give back nothing
        end
        set mop_lfp_segments to _mop_slice_internal(mop_lfp_data, OGG_MIN_HEADER_SIZE, mop_lfp_table_end)
        set mop_lfp_info to _mop_lacing_analyze(mop_lfp_segments)
        set mop_lfp_page_size to mop_lfp_table_end + mop_lfp_info.body_length
        if length(mop_lfp_data) is not mop_lfp_page_size then
            give back nothing
        end
        set mop_lfp_tables to _mopi_crc_canonical()
        set mop_lfp_stored to _mop_u32le(mop_lfp_data, OGG_CHECKSUM_OFFSET, yes)
        set mop_lfp_computed to _mopi_crc_scan(0, mop_lfp_data, 0, mop_lfp_page_size, mop_lfp_tables, OGG_CHECKSUM_OFFSET, OGG_CHECKSUM_OFFSET + 4)
        if mop_lfp_stored is not mop_lfp_computed then
            give back nothing
        end
        set mop_lfp_info.from_page to yes
        set mop_lfp_info.version to mop_lfp_data[4]
        set mop_lfp_info.header_type to mop_lfp_data[5]
        set mop_lfp_info.header_flags to mop_lfp_data[5]
        set mop_lfp_info.flags to mop_lfp_data[5]
        set mop_lfp_continued to _mop_flag(mop_lfp_data[5], 1)
        set mop_lfp_bos to _mop_flag(mop_lfp_data[5], 2)
        set mop_lfp_eos to _mop_flag(mop_lfp_data[5], 4)
        set mop_lfp_info.continued to mop_lfp_continued
        set mop_lfp_info.continued_packet to mop_lfp_continued
        set mop_lfp_info.header_continued to mop_lfp_continued
        set mop_lfp_info.lacing_has_255 to mop_lfp_info.has_continuation
        set mop_lfp_info.bos to mop_lfp_bos
        set mop_lfp_info.beginning_of_stream to mop_lfp_bos
        set mop_lfp_info.eos to mop_lfp_eos
        set mop_lfp_info.end_of_stream to mop_lfp_eos
        set mop_lfp_info.serial to _mop_u32le(mop_lfp_data, 14, yes)
        set mop_lfp_info.serial_number to _mop_u32le(mop_lfp_data, 14, yes)
        set mop_lfp_info.stream_serial to _mop_u32le(mop_lfp_data, 14, yes)
        set mop_lfp_info.stream_serial_number to _mop_u32le(mop_lfp_data, 14, yes)
        set mop_lfp_info.sequence to _mop_u32le(mop_lfp_data, 18, yes)
        set mop_lfp_info.sequence_number to _mop_u32le(mop_lfp_data, 18, yes)
        set mop_lfp_info.page_sequence to _mop_u32le(mop_lfp_data, 18, yes)
        set mop_lfp_info.granule_position to _mop_u64_signed(_mop_u64le(mop_lfp_data, 6, yes))
        set mop_lfp_info.granule to _mop_u64_signed(_mop_u64le(mop_lfp_data, 6, yes))
        set mop_lfp_info.granulepos to _mop_u64_signed(_mop_u64le(mop_lfp_data, 6, yes))
        set mop_lfp_info.granule_position_unsigned to _mop_u64le(mop_lfp_data, 6, yes)
        set mop_lfp_info.granule_unsigned to _mop_u64le(mop_lfp_data, 6, yes)
        set mop_lfp_info.granulepos_unsigned to _mop_u64le(mop_lfp_data, 6, yes)
        give back mop_lfp_info
    end

    to is_ogg_page(value)
        // Total predicate: unlike validate_crc, every invalid input, including
        // malformed byte lists, oversized values, and non-text/non-list types,
        // returns no instead of raising. See validate_crc for the contract.
        if is_text(value) then
            try
                if not _mop_text_within_byte_cap(value, OGG_MAX_INPUT_BYTES) then
                    give back no
                end
                if length(value) < 4 then
                    give back no
                end
                if text.slice(value, 0, 4) is not OGG_CAPTURE_TEXT then
                    give back no
                end
            catch mop_iop_text_problem
                give back no
            end
        else if is_list(value) then
            if length(value) < 4 or length(value) > OGG_MAX_INPUT_BYTES then
                give back no
            end
            set mop_iop_index to 0
            while mop_iop_index < 4
                if not _mop_is_byte(value[mop_iop_index]) then
                    give back no
                end
                set mop_iop_index to mop_iop_index + 1
            end
            if value[0] is not 79 then
                give back no
            end
            if value[1] is not 103 then
                give back no
            end
            if value[2] is not 103 then
                give back no
            end
            if value[3] is not 83 then
                give back no
            end
        else
            give back no
        end
        // The capture prefix alone is not enough: require one complete,
        // structurally valid, CRC-valid Ogg page with no trailing bytes.
        set mop_iop_conv to _mop_try_bytes(value)
        if mop_iop_conv.ok is no then
            give back no
        end
        try
            if _mop_lacing_from_page_validated(mop_iop_conv.data) is nothing then
                give back no
            end
        catch mop_iop_check_problem
            give back no
        end
        give back yes
    end

    to lacing_segments(value, from_page)
        set mop_ls_mode to nothing
        if from_page is yes or from_page is "page" then
            set mop_ls_mode to yes
        else if from_page is no or from_page is "raw" or from_page is "table" then
            set mop_ls_mode to no
        else if from_page is nothing or from_page is "auto" then
            set mop_ls_mode to nothing
        else
            _mop_fail("from_page must be yes, no, or \"auto\"")
        end
        if is_list(value) then
            if length(value) > OGG_MAX_INPUT_BYTES then
                _mop_fail("segment table or page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            if length(value) > OGG_MAX_SEGMENTS then
                if mop_ls_mode is no then
                    _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
                end
                if mop_ls_mode is nothing and not _mop_capture_matches(value) then
                    _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
                end
            end
        else if is_text(value) then
            if length(value) > OGG_MAX_INPUT_BYTES then
                _mop_fail("segment table or page must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
            end
            if length(value) > OGG_MAX_SEGMENTS and mop_ls_mode is no then
                _mop_fail("segment table cannot contain more than " + to_text(OGG_MAX_SEGMENTS) + " lacing values")
            end
        end
        set mop_ls_data to _mop_bytes(value, "segment table or page")
        if mop_ls_mode is no then
            give back _mop_lacing_analyze(mop_ls_data)
        end
        set mop_ls_page_info to _mop_lacing_from_page_validated(mop_ls_data)
        if mop_ls_page_info is not nothing then
            give back mop_ls_page_info
        end
        if mop_ls_mode is yes then
            _mop_fail("input is not a complete valid Ogg page")
        end
        if _mop_capture_matches(mop_ls_data) then
            _mop_fail("OggS-prefixed input must be exactly one complete valid Ogg page; pass from_page: no to analyse it as a raw lacing table")
        end
        give back _mop_lacing_analyze(mop_ls_data)
    end

    to page_lacing(value)
        give back lacing_segments(value, yes)
    end

    set _mop_parse_error to to (code, message, version, header_type, segment_count, segments, body_length, expected_size, actual_size)
        set mop_pe_result to _mop_error(code, message)
        set mop_pe_result.version to version
        set mop_pe_result.header_type to header_type
        set mop_pe_result.segment_count to segment_count
        if is_list(segments) then
            set mop_pe_result.segments to _mop_copy_list(segments)
        else
            set mop_pe_result.segments to segments
        end
        set mop_pe_result.body_length to body_length
        set mop_pe_result.expected_size to expected_size
        set mop_pe_result.actual_size to actual_size
        give back mop_pe_result
    end

    set _mop_verify_wanted to to (value)
        if value is no then
            give back no
        end
        if value is yes or value is nothing then
            give back yes
        end
        give back nothing
    end

    set _mop_validate_parse_bytes to to (data, cap)
        if not is_list(data) then
            _mop_fail("parse input must be a list of byte values")
        end
        set mop_vp_limit to OGG_MAX_INPUT_BYTES
        if cap is not nothing then
            set mop_vp_limit to cap
        end
        if length(data) > mop_vp_limit then
            _mop_fail("parse input must be at most " + to_text(mop_vp_limit) + " bytes")
        end
        set mop_vp_index to 0
        while mop_vp_index < length(data)
            if not _mop_is_byte(data[mop_vp_index]) then
                _mop_fail("parse input byte at index " + to_text(mop_vp_index) + " must be a whole number from 0 to 255")
            end
            set mop_vp_index to mop_vp_index + 1
        end
        give back yes
    end

    set _mopi_parse_at_trusted to to (data, start, wants, tables)
        if wants is not yes and wants is not no then
            _mop_fail("verify_crc must be yes or no")
        end
        if not is_list(data) then
            _mop_fail("parse input must be a list of byte values")
        end
        if not _mop_is_whole(start) or start < 0 or start > length(data) then
            _mop_fail("parse offset must be a non-negative whole number within the input")
        end
        set mop_ph_start to math.floor(start)
        set mop_ph_available to length(data) - mop_ph_start
        if mop_ph_available < 4 then
            give back _mop_parse_error("truncated_header", "Ogg page capture pattern requires four bytes", nothing, nothing, nothing, nothing, nothing, 4, mop_ph_available)
        end
        if not _mop_capture_matches_at(data, mop_ph_start) then
            give back _mop_parse_error("bad_capture", "invalid Ogg capture pattern; expected OggS", nothing, nothing, nothing, nothing, nothing, 4, mop_ph_available)
        end
        if mop_ph_available < OGG_MIN_HEADER_SIZE then
            give back _mop_parse_error("truncated_header", "Ogg page header requires at least 27 bytes", nothing, nothing, nothing, nothing, nothing, OGG_MIN_HEADER_SIZE, mop_ph_available)
        end
        set mop_ph_version to data[mop_ph_start + 4]
        if mop_ph_version is not 0 then
            give back _mop_parse_error("bad_version", "unsupported Ogg stream structure version " + to_text(mop_ph_version), mop_ph_version, nothing, nothing, nothing, nothing, nothing, mop_ph_available)
        end
        set mop_ph_header_type to data[mop_ph_start + 5]
        if mop_ph_header_type >= 8 then
            give back _mop_parse_error("bad_header_type", "Ogg header type uses reserved flag bits: " + to_text(mop_ph_header_type), mop_ph_version, mop_ph_header_type, nothing, nothing, nothing, nothing, mop_ph_available)
        end
        set mop_ph_segment_count to data[mop_ph_start + 26]
        set mop_ph_header_size to OGG_MIN_HEADER_SIZE + mop_ph_segment_count
        if mop_ph_available < mop_ph_header_size then
            give back _mop_parse_error("truncated_segment_table", "Ogg segment table declares " + to_text(mop_ph_segment_count) + " values but the input ends early", mop_ph_version, mop_ph_header_type, mop_ph_segment_count, nothing, nothing, mop_ph_header_size, mop_ph_available)
        end
        set mop_ph_segments to _mop_slice_internal(data, mop_ph_start + OGG_MIN_HEADER_SIZE, mop_ph_start + mop_ph_header_size)
        set mop_ph_lacing to _mop_lacing_analyze(mop_ph_segments)
        set mop_ph_body_length to mop_ph_lacing.body_length
        set mop_ph_page_size to mop_ph_header_size + mop_ph_body_length
        if mop_ph_available < mop_ph_page_size then
            give back _mop_parse_error("truncated_body", "Ogg page declares " + to_text(mop_ph_body_length) + " body bytes from its lacing values but the input ends early", mop_ph_version, mop_ph_header_type, mop_ph_segment_count, mop_ph_segments, mop_ph_body_length, mop_ph_page_size, mop_ph_available)
        end
        set mop_ph_page_end to mop_ph_start + mop_ph_page_size
        set mop_ph_granule_unsigned to _mop_u64le(data, mop_ph_start + 6, yes)
        set mop_ph_granule to _mop_u64_signed(mop_ph_granule_unsigned)
        set mop_ph_serial to _mop_u32le(data, mop_ph_start + 14, yes)
        set mop_ph_sequence to _mop_u32le(data, mop_ph_start + 18, yes)
        set mop_ph_stored to _mop_u32le(data, mop_ph_start + OGG_CHECKSUM_OFFSET, yes)
        set mop_ph_computed to 0
        set mop_ph_crc_ok to no
        if wants is yes then
            set mop_ph_tables to tables
            if mop_ph_tables is nothing then
                set mop_ph_tables to _mopi_crc_canonical()
            end
            set mop_ph_computed to _mopi_crc_scan(0, data, mop_ph_start, mop_ph_page_end, mop_ph_tables, mop_ph_start + OGG_CHECKSUM_OFFSET, mop_ph_start + OGG_CHECKSUM_OFFSET + 4)
            if mop_ph_stored is mop_ph_computed then
                set mop_ph_crc_ok to yes
            end
        end
        set mop_ph_body to _mop_slice_internal(data, mop_ph_start + mop_ph_header_size, mop_ph_page_end)
        set mop_ph_continued to _mop_flag(mop_ph_header_type, 1)
        set mop_ph_bos to _mop_flag(mop_ph_header_type, 2)
        set mop_ph_eos to _mop_flag(mop_ph_header_type, 4)
        set mop_ph_segments_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_lacing_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_segment_table_view to _mop_copy_list(mop_ph_segments)
        set mop_ph_body_view to _mop_copy_list(mop_ph_body)
        set mop_ph_data_view to _mop_copy_list(mop_ph_body)
        set mop_ph_payload_view to _mop_copy_list(mop_ph_body)
        set mop_ph_magic_view to [79, 103, 103, 83]
        set mop_ph_result to {
            ok: yes,
            valid: yes,
            error_code: "",
            code: "",
            error: "",
            reason: "",
            message: "",
            capture: OGG_CAPTURE_TEXT,
            magic: mop_ph_magic_view,
            capture_pattern: OGG_CAPTURE_TEXT,
            version: mop_ph_version,
            stream_structure_version: mop_ph_version,
            header_type: mop_ph_header_type,
            header_flags: mop_ph_header_type,
            flags: mop_ph_header_type,
            continued: mop_ph_continued,
            continued_packet: mop_ph_continued,
            header_continued: mop_ph_continued,
            lacing_has_255: mop_ph_lacing.has_continuation,
            bos: mop_ph_bos,
            beginning_of_stream: mop_ph_bos,
            eos: mop_ph_eos,
            end_of_stream: mop_ph_eos,
            granule_position: mop_ph_granule,
            granule: mop_ph_granule,
            granulepos: mop_ph_granule,
            granule_position_unsigned: mop_ph_granule_unsigned,
            granule_unsigned: mop_ph_granule_unsigned,
            granulepos_unsigned: mop_ph_granule_unsigned,
            serial: mop_ph_serial,
            serial_number: mop_ph_serial,
            stream_serial: mop_ph_serial,
            stream_serial_number: mop_ph_serial,
            sequence: mop_ph_sequence,
            sequence_number: mop_ph_sequence,
            page_sequence: mop_ph_sequence,
            page_sequence_number: mop_ph_sequence,
            checksum: mop_ph_stored,
            crc: mop_ph_stored,
            stored_crc: mop_ph_stored,
            computed_crc: mop_ph_computed,
            crc_computed: mop_ph_computed,
            crc_ok: mop_ph_crc_ok,
            crc_verified: wants,
            segment_count: mop_ph_segment_count,
            page_segments: mop_ph_segment_count,
            segments: mop_ph_segments_view,
            lacing: mop_ph_lacing_view,
            segment_table: mop_ph_segment_table_view,
            body_length: mop_ph_body_length,
            body_size: mop_ph_body_length,
            body: mop_ph_body_view,
            data: mop_ph_data_view,
            payload: mop_ph_payload_view,
            header_size: mop_ph_header_size,
            body_offset: mop_ph_start + mop_ph_header_size,
            offset: mop_ph_start,
            start: mop_ph_start,
            next: mop_ph_page_end,
            end_offset: mop_ph_page_end,
            page_size: mop_ph_page_size,
            total_size: mop_ph_page_size,
            remaining_size: length(data) - mop_ph_page_end,
            has_continuation: mop_ph_lacing.has_continuation,
            continuation_count: mop_ph_lacing.cont_count,
            continued_segments: mop_ph_lacing.continued_segments,
            packet_count: mop_ph_lacing.packet_count,
            ends_packet: mop_ph_lacing.ends_packet
        }
        if wants is yes and mop_ph_crc_ok is no then
            set mop_ph_result.ok to no
            set mop_ph_result.valid to no
            set mop_ph_result.error_code to "bad_checksum"
            set mop_ph_result.code to "bad_checksum"
            set mop_ph_result.error to "Ogg page CRC mismatch: stored " + to_text(mop_ph_stored) + " but computed " + to_text(mop_ph_computed)
            set mop_ph_result.reason to mop_ph_result.error
            set mop_ph_result.message to mop_ph_result.error
        end
        give back mop_ph_result
    end

    set _mop_parse_at_trusted to to (data, start, wants, tables)
        if tables is not nothing then
            _mop_crc_tables_check(tables)
        end
        give back _mopi_parse_at_trusted(data, start, wants, tables)
    end

    set _mop_parse_at to to (data, start, wants, tables, trusted)
        // Private helper: never honor a caller-supplied trust flag. Always
        // validate the byte list with a bounded cap and validate any caller
        // supplied CRC table record before use.
        _mop_validate_parse_bytes(data, OGG_MAX_CRC_BYTES)
        if tables is not nothing then
            _mop_crc_tables_check(tables)
        end
        give back _mopi_parse_at_trusted(data, start, wants, tables)
    end


    to parse_page_header(value, verify_crc)
        set mop_ph_wants to _mop_verify_wanted(verify_crc)
        if mop_ph_wants is nothing then
            give back _mop_error("bad_verify", "verify_crc must be yes or no")
        end
        set mop_ph_conv to _mop_try_bytes(value)
        if mop_ph_conv.ok is no then
            give back _mop_error(mop_ph_conv.error_code, mop_ph_conv.error)
        end
        set mop_ph_header to _mopi_parse_at_trusted(mop_ph_conv.data, 0, mop_ph_wants, nothing)
        if mop_ph_header.ok is yes and mop_ph_header.next is not length(mop_ph_conv.data) then
            set mop_ph_trailing to _mop_parse_error("trailing_data", "Ogg page has trailing bytes; use parse_page with an offset to walk concatenated pages", mop_ph_header.version, mop_ph_header.header_type, mop_ph_header.segment_count, mop_ph_header.segments, mop_ph_header.body_length, mop_ph_header.page_size, length(mop_ph_conv.data))
            give back mop_ph_trailing
        end
        give back mop_ph_header
    end

    to parse_page(value, offset, verify_crc)
        set mop_pp_wants to _mop_verify_wanted(verify_crc)
        if mop_pp_wants is nothing then
            give back _mop_error("bad_verify", "verify_crc must be yes or no")
        end
        set mop_pp_conv to _mop_try_bytes(value)
        if mop_pp_conv.ok is no then
            give back _mop_error(mop_pp_conv.error_code, mop_pp_conv.error)
        end
        set mop_pp_start to 0
        set mop_pp_data to mop_pp_conv.data
        if offset is not nothing then
            if is_number(offset) then
                if not _mop_is_whole(offset) then
                    give back _mop_error("bad_offset", "offset must be a whole number")
                end
                if offset < 0 then
                    give back _mop_error("bad_offset", "offset must not be negative")
                end
                if offset > length(mop_pp_data) then
                    give back _mop_error("truncated_header", "offset is beyond the end of the input")
                end
                set mop_pp_start to math.floor(offset)
            else
                set mop_pp_offset_ok to yes
                set mop_pp_offset_value to _mop_zero
                try
                    set mop_pp_offset_value to _mop_decimal(offset, "offset")
                catch mop_pp_problem
                    set mop_pp_offset_ok to no
                end
                if mop_pp_offset_ok is no then
                    give back _mop_error("bad_offset", "offset must be a whole number")
                end
                if mop_pp_offset_value % _mop_one is not _mop_zero then
                    give back _mop_error("bad_offset", "offset must be a whole number")
                end
                if mop_pp_offset_value < _mop_zero then
                    give back _mop_error("bad_offset", "offset must not be negative")
                end
                if mop_pp_offset_value > _mop_decimal(length(mop_pp_data), "input length") then
                    give back _mop_error("truncated_header", "offset is beyond the end of the input")
                end
                set mop_pp_start to decimal.to_number(mop_pp_offset_value)
            end
        end
        give back _mopi_parse_at_trusted(mop_pp_data, mop_pp_start, mop_pp_wants, nothing)
    end

    set _mop_option to to (options, names, fallback)
        for each mop_o_name in names
            if mop_o_name is in keys(options) then
                set mop_o_value to collections.field(options, mop_o_name)
                if mop_o_value is not nothing then
                    give back mop_o_value
                end
            end
        end
        give back fallback
    end

    set _mop_alias_normalize to to (value, label)
        if label is "version" or label is "header_type" or label is "granule_position" or label is "serial" or label is "sequence" then
            give back _mop_decimal(value, label)
        end
        if label is "body" or label is "segments" then
            give back _mop_bytes(value, label)
        end
        give back value
    end

    set _mop_alias to to (options, names, label, fallback)
        set label to _mop_safe_label(label, "option")
        set mop_oa_found to no
        set mop_oa_value to fallback
        for each mop_oa_name in names
            if mop_oa_name is in keys(options) then
                set mop_oa_candidate to collections.field(options, mop_oa_name)
                if mop_oa_candidate is not nothing then
                    set mop_oa_candidate to _mop_alias_normalize(mop_oa_candidate, label)
                    if mop_oa_found is yes then
                        if mop_oa_candidate is not mop_oa_value then
                            _mop_fail("conflicting values supplied for " + label + " aliases")
                        end
                    else
                        set mop_oa_found to yes
                        set mop_oa_value to mop_oa_candidate
                    end
                end
            end
        end
        give back mop_oa_value
    end

    set _mop_yes_no to to (value, label)
        set label to _mop_safe_label(label, "option")
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _mop_fail(label + " must be yes or no")
        give back no
    end

    set _mop_derive_segments_trusted to to (body, end_packet)
        if not is_list(body) then
            _mop_fail("body must be a list of byte values")
        end
        if length(body) > OGG_MAX_INPUT_BYTES then
            _mop_fail("body must be at most " + to_text(OGG_MAX_INPUT_BYTES) + " bytes")
        end
        set mop_ds_body to _mop_copy_list(body)
        set mop_ds_check to 0
        while mop_ds_check < length(mop_ds_body)
            if not _mop_is_byte(mop_ds_body[mop_ds_check]) then
                _mop_fail("body byte at index " + to_text(mop_ds_check) + " must be a whole number from 0 to 255")
            end
            set mop_ds_check to mop_ds_check + 1
        end
        if end_packet is not yes and end_packet is not no then
            _mop_fail("end_packet must be yes or no")
        end
        if end_packet is no then
            if length(mop_ds_body) is 0 then
                _mop_fail("end_packet no requires a non-empty body that ends on a 255-byte lacing boundary")
            end
            if length(mop_ds_body) % 255 is not 0 then
                _mop_fail("end_packet no cannot be represented for a body that does not end on a 255-byte lacing boundary; pass an explicit continuation page or use end_packet yes")
            end
        end
        set mop_ds_segments to []
        set mop_ds_remaining to length(mop_ds_body)
        while mop_ds_remaining >= 255
            if length(mop_ds_segments) >= OGG_MAX_SEGMENTS then
                _mop_fail("segment count exceeds " + to_text(OGG_MAX_SEGMENTS))
            end
            append("mop_ds_segments", 255)
            set mop_ds_remaining to mop_ds_remaining - 255
        end
        if mop_ds_remaining > 0 then
            if length(mop_ds_segments) >= OGG_MAX_SEGMENTS then
                _mop_fail("segment count exceeds " + to_text(OGG_MAX_SEGMENTS))
            end
            append("mop_ds_segments", mop_ds_remaining)
        else if end_packet is yes then
            if length(mop_ds_segments) >= OGG_MAX_SEGMENTS then
                _mop_fail("end_packet yes cannot be represented at the 255-lace boundary; use end_packet no for an open continuation page or split the packet")
            end
            append("mop_ds_segments", 0)
        end
        give back mop_ds_segments
    end

    set _mop_derive_segments to to (body, end_packet, trusted)
        // Private helper: always validate the body; caller-supplied trust is
        // ignored so malformed or oversized bodies cannot bypass the cap.
        set mop_ds_checked to _mop_bytes(body, "body")
        give back _mop_derive_segments_trusted(mop_ds_checked, end_packet)
    end

    set _mop_splice_checksum to to (page, checksum)
        if not is_list(page) or length(page) < OGG_MIN_HEADER_SIZE then
            _mop_fail("checksum splice page must be a byte list with a complete header")
        end
        if length(page) > OGG_MAX_CRC_BYTES then
            _mop_fail("checksum splice page must be at most " + to_text(OGG_MAX_CRC_BYTES) + " bytes (one maximum Ogg page)")
        end
        set mop_sc_check to 0
        while mop_sc_check < length(page)
            if not _mop_is_byte(page[mop_sc_check]) then
                _mop_fail("checksum splice page byte at index " + to_text(mop_sc_check) + " must be a whole number from 0 to 255")
            end
            set mop_sc_check to mop_sc_check + 1
        end
        set mop_sc_crc to _mop_uint_bytes(checksum, 4, "checksum")
        set mop_sc_out to []
        set mop_sc_index to 0
        while mop_sc_index < OGG_CHECKSUM_OFFSET
            append("mop_sc_out", page[mop_sc_index])
            set mop_sc_index to mop_sc_index + 1
        end
        for each mop_sc_byte in mop_sc_crc
            append("mop_sc_out", mop_sc_byte)
        end
        set mop_sc_index to OGG_CHECKSUM_OFFSET + 4
        while mop_sc_index < length(page)
            append("mop_sc_out", page[mop_sc_index])
            set mop_sc_index to mop_sc_index + 1
        end
        give back mop_sc_out
    end

    set _mop_is_build_page_key to to (key)
        // Immutable whitelist: no module-scope list exists that callers could
        // mutate to widen the accepted build_page option set.
        if key is "version" then
            give back yes
        end
        if key is "stream_structure_version" then
            give back yes
        end
        if key is "allow_invalid_version" then
            give back yes
        end
        if key is "header_type" then
            give back yes
        end
        if key is "header_flags" then
            give back yes
        end
        if key is "flags" then
            give back yes
        end
        if key is "continued" then
            give back yes
        end
        if key is "continued_packet" then
            give back yes
        end
        if key is "bos" then
            give back yes
        end
        if key is "beginning_of_stream" then
            give back yes
        end
        if key is "eos" then
            give back yes
        end
        if key is "end_of_stream" then
            give back yes
        end
        if key is "body" then
            give back yes
        end
        if key is "data" then
            give back yes
        end
        if key is "payload" then
            give back yes
        end
        if key is "segments" then
            give back yes
        end
        if key is "lacing" then
            give back yes
        end
        if key is "segment_table" then
            give back yes
        end
        if key is "synthesize_body" then
            give back yes
        end
        if key is "end_packet" then
            give back yes
        end
        if key is "ends_packet" then
            give back yes
        end
        if key is "complete_packet" then
            give back yes
        end
        if key is "granule_position" then
            give back yes
        end
        if key is "granule" then
            give back yes
        end
        if key is "granulepos" then
            give back yes
        end
        if key is "unsigned_granule" then
            give back yes
        end
        if key is "granule_unsigned" then
            give back yes
        end
        if key is "granule_unsigned_mode" then
            give back yes
        end
        if key is "serial" then
            give back yes
        end
        if key is "serial_number" then
            give back yes
        end
        if key is "stream_serial" then
            give back yes
        end
        if key is "stream_serial_number" then
            give back yes
        end
        if key is "sequence" then
            give back yes
        end
        if key is "sequence_number" then
            give back yes
        end
        if key is "page_sequence" then
            give back yes
        end
        if key is "page_sequence_number" then
            give back yes
        end
        if key is "seq" then
            give back yes
        end
        give back no
    end

    to build_page(options)
        if not is_record(options) then
            _mop_fail("build_page options must be a record")
        end
        for each mop_bp_key in keys(options)
            if not _mop_is_build_page_key(mop_bp_key) then
                _mop_fail("unknown build_page option; see README for supported option names")
            end
        end
        set mop_bp_version to _mop_decimal(_mop_alias(options, ["version", "stream_structure_version"], "version", 0), "version")
        if mop_bp_version < _mop_zero or mop_bp_version > _mop_255 then
            _mop_fail("version must be between 0 and 255")
        end
        if mop_bp_version % _mop_one is not _mop_zero then
            _mop_fail("version must be a whole number")
        end
        set mop_bp_allow_invalid to _mop_yes_no(_mop_option(options, ["allow_invalid_version"], no), "allow_invalid_version")
        if mop_bp_version is not _mop_zero and mop_bp_allow_invalid is not yes then
            _mop_fail("version must be 0 unless allow_invalid_version is yes; nonzero versions produce fixture pages that the parser rejects as bad_version")
        end
        set mop_bp_header_type_value to _mop_alias(options, ["header_type", "header_flags", "flags"], "header_type", nothing)
        set mop_bp_continued_value to _mop_alias(options, ["continued", "continued_packet"], "continued", nothing)
        set mop_bp_bos_value to _mop_alias(options, ["bos", "beginning_of_stream"], "bos", nothing)
        set mop_bp_eos_value to _mop_alias(options, ["eos", "end_of_stream"], "eos", nothing)
        set mop_bp_header_type to 0
        if mop_bp_header_type_value is nothing then
            set mop_bp_continued to no
            if mop_bp_continued_value is not nothing then
                set mop_bp_continued to _mop_yes_no(mop_bp_continued_value, "continued")
            end
            set mop_bp_bos to no
            if mop_bp_bos_value is not nothing then
                set mop_bp_bos to _mop_yes_no(mop_bp_bos_value, "bos")
            end
            set mop_bp_eos to no
            if mop_bp_eos_value is not nothing then
                set mop_bp_eos to _mop_yes_no(mop_bp_eos_value, "eos")
            end
            if mop_bp_continued is yes then
                set mop_bp_header_type to mop_bp_header_type + 1
            end
            if mop_bp_bos is yes then
                set mop_bp_header_type to mop_bp_header_type + 2
            end
            if mop_bp_eos is yes then
                set mop_bp_header_type to mop_bp_header_type + 4
            end
        else
            set mop_bp_ht to _mop_decimal(mop_bp_header_type_value, "header_type")
            if mop_bp_ht < _mop_zero or mop_bp_ht > _mop_255 then
                _mop_fail("header_type must be between 0 and 7")
            end
            if mop_bp_ht % _mop_one is not _mop_zero then
                _mop_fail("header_type must be a whole number")
            end
            if mop_bp_ht > _mop_seven then
                _mop_fail("header_type uses reserved flag bits; it must be between 0 and 7")
            end
            set mop_bp_header_type to decimal.to_number(mop_bp_ht)
            if mop_bp_continued_value is not nothing then
                set mop_bp_continued to _mop_yes_no(mop_bp_continued_value, "continued")
                if _mop_flag(mop_bp_header_type, 1) is not mop_bp_continued then
                    _mop_fail("conflicting values supplied for header_type and continued flags")
                end
            end
            if mop_bp_bos_value is not nothing then
                set mop_bp_bos to _mop_yes_no(mop_bp_bos_value, "bos")
                if _mop_flag(mop_bp_header_type, 2) is not mop_bp_bos then
                    _mop_fail("conflicting values supplied for header_type and bos flags")
                end
            end
            if mop_bp_eos_value is not nothing then
                set mop_bp_eos to _mop_yes_no(mop_bp_eos_value, "eos")
                if _mop_flag(mop_bp_header_type, 4) is not mop_bp_eos then
                    _mop_fail("conflicting values supplied for header_type and eos flags")
                end
            end
        end
        set mop_bp_synthesize_body to _mop_yes_no(_mop_option(options, ["synthesize_body"], no), "synthesize_body")
        set mop_bp_body_value to _mop_alias(options, ["body", "data", "payload"], "body", nothing)
        set mop_bp_has_body to no
        set mop_bp_body to []
        if mop_bp_body_value is not nothing then
            set mop_bp_has_body to yes
            set mop_bp_body to _mop_bytes(mop_bp_body_value, "body")
        end
        set mop_bp_segments_value to _mop_alias(options, ["segments", "lacing", "segment_table"], "segments", nothing)
        set mop_bp_segments to []
        if mop_bp_segments_value is not nothing then
            set mop_bp_segments to _mop_bytes(mop_bp_segments_value, "segment table")
            if length(mop_bp_segments) > OGG_MAX_SEGMENTS then
                _mop_fail("segment count " + to_text(length(mop_bp_segments)) + " exceeds " + to_text(OGG_MAX_SEGMENTS))
            end
            set mop_bp_sum to 0
            for each mop_bp_lace in mop_bp_segments
                set mop_bp_sum to mop_bp_sum + mop_bp_lace
            end
            if mop_bp_has_body is yes then
                if length(mop_bp_body) is not mop_bp_sum then
                    _mop_fail("body length " + to_text(length(mop_bp_body)) + " does not match the lacing sum " + to_text(mop_bp_sum))
                end
            else
                if mop_bp_synthesize_body is not yes then
                    _mop_fail("segments requires an explicit body (pass body: [] for an empty body) unless synthesize_body is yes")
                end
                // Explicit opt-in: synthesize a zero-filled body of the
                // matching lacing sum when synthesize_body is yes.
                set mop_bp_index to 0
                while mop_bp_index < mop_bp_sum
                    append("mop_bp_body", 0)
                    set mop_bp_index to mop_bp_index + 1
                end
            end
            // Reject contradictory cross-field options: an explicit
            // end_packet flag must agree with whether the supplied lacing
            // table actually closes a packet (last value is not 255; an
            // empty table closes none, so its ends_packet is no).
            set mop_bp_ep_given to no
            for each mop_bp_ep_name in ["end_packet", "ends_packet", "complete_packet"]
                if mop_bp_ep_name is in keys(options) then
                    if collections.field(options, mop_bp_ep_name) is not nothing then
                        set mop_bp_ep_given to yes
                    end
                end
            end
            if mop_bp_ep_given is yes then
                set mop_bp_ep_requested to _mop_yes_no(_mop_alias(options, ["end_packet", "ends_packet", "complete_packet"], "end_packet", yes), "end_packet")
                set mop_bp_ep_derived to no
                if length(mop_bp_segments) > 0 then
                    if mop_bp_segments[length(mop_bp_segments) - 1] is not 255 then
                        set mop_bp_ep_derived to yes
                    end
                end
                if mop_bp_ep_requested is not mop_bp_ep_derived then
                    _mop_fail("conflicting values supplied for segments and end_packet")
                end
            end
        else
            set mop_bp_end_packet to _mop_yes_no(_mop_alias(options, ["end_packet", "ends_packet", "complete_packet"], "end_packet", yes), "end_packet")
            set mop_bp_segments to _mop_derive_segments_trusted(mop_bp_body, mop_bp_end_packet)
        end
        if length(mop_bp_segments) > OGG_MAX_SEGMENTS then
            _mop_fail("segment count " + to_text(length(mop_bp_segments)) + " exceeds " + to_text(OGG_MAX_SEGMENTS))
        end
        set mop_bp_unsigned_value to _mop_alias(options, ["unsigned_granule", "granule_unsigned", "granule_unsigned_mode"], "unsigned_granule", no)
        set mop_bp_unsigned to _mop_yes_no(mop_bp_unsigned_value, "unsigned_granule")
        set mop_bp_granule to _mop_granule_bytes(_mop_alias(options, ["granule_position", "granule", "granulepos"], "granule_position", 0), mop_bp_unsigned)
        set mop_bp_serial to _mop_uint_bytes(_mop_alias(options, ["serial", "serial_number", "stream_serial", "stream_serial_number"], "serial", 0), 4, "serial")
        set mop_bp_sequence to _mop_uint_bytes(_mop_alias(options, ["sequence", "sequence_number", "page_sequence", "page_sequence_number", "seq"], "sequence", 0), 4, "sequence")
        set mop_bp_page to []
        append("mop_bp_page", 79)
        append("mop_bp_page", 103)
        append("mop_bp_page", 103)
        append("mop_bp_page", 83)
        append("mop_bp_page", decimal.to_number(mop_bp_version))
        append("mop_bp_page", mop_bp_header_type)
        for each mop_bp_granule_byte in mop_bp_granule
            append("mop_bp_page", mop_bp_granule_byte)
        end
        for each mop_bp_serial_byte in mop_bp_serial
            append("mop_bp_page", mop_bp_serial_byte)
        end
        for each mop_bp_sequence_byte in mop_bp_sequence
            append("mop_bp_page", mop_bp_sequence_byte)
        end
        append("mop_bp_page", 0)
        append("mop_bp_page", 0)
        append("mop_bp_page", 0)
        append("mop_bp_page", 0)
        append("mop_bp_page", length(mop_bp_segments))
        for each mop_bp_segment in mop_bp_segments
            append("mop_bp_page", mop_bp_segment)
        end
        for each mop_bp_body_byte in mop_bp_body
            append("mop_bp_page", mop_bp_body_byte)
        end
        set mop_bp_tables to _mopi_crc_canonical()
        set mop_bp_checksum to _mopi_crc_scan(0, mop_bp_page, 0, length(mop_bp_page), mop_bp_tables, OGG_CHECKSUM_OFFSET, OGG_CHECKSUM_OFFSET + 4)
        give back _mop_splice_checksum(mop_bp_page, mop_bp_checksum)
    end

    set _mop_is_stream_option_key to to (key)
        // Immutable whitelist so misspelled stream options cannot silently
        // fall back to the default EOS requirement.
        if key is "require_eos" then
            give back yes
        end
        if key is "require_end_of_stream" then
            give back yes
        end
        if key is "strict_granule" then
            give back yes
        end
        if key is "strict_granule_positions" then
            give back yes
        end
        give back no
    end

    set _mop_stream_option_require_eos to to (options)
        if options is nothing then
            give back yes
        end
        if options is yes or options is no then
            give back options
        end
        if is_record(options) then
            for each mop_so_key in keys(options)
                if not _mop_is_stream_option_key(mop_so_key) then
                    _mop_fail("unknown stream option; supported options are require_eos, require_end_of_stream, strict_granule, and strict_granule_positions")
                end
            end
            set mop_so_value to _mop_alias(options, ["require_eos", "require_end_of_stream"], "require_eos", yes)
            give back _mop_yes_no(mop_so_value, "require_eos")
        end
        _mop_fail("stream options must be a record or yes/no")
        give back yes
    end

    set _mop_stream_option_strict_granule to to (options)
        // Opt-in: RFC 3533-compliant third-party streams may carry looser
        // granule positions, so strict sentinel/EOS rules default to off.
        if options is nothing or options is yes or options is no then
            give back no
        end
        if is_record(options) then
            set mop_sg_value to _mop_alias(options, ["strict_granule", "strict_granule_positions"], "strict_granule", no)
            give back _mop_yes_no(mop_sg_value, "strict_granule")
        end
        give back no
    end

    set _mop_is_strong_uuid to to (candidate)
        // Canonical RFC 4122 version-4 UUID syntax check, byte-bounded before
        // any conversion. Format validation is never treated as proof of
        // entropy by itself; the batch probe below additionally requires
        // distinct samples, variation in every raw byte position, and
        // aggregate byte diversity, and rejects deterministic/time-based
        // sequences before any seal key is derived.
        if not is_text(candidate) then
            give back no
        end
        if length(candidate) > 128 then
            give back no
        end
        set mop_su_status to _mop_text_utf8_byte_len_capped(candidate, 36)
        if mop_su_status is not 36 then
            give back no
        end
        set mop_su_bytes to nothing
        try
            set mop_su_bytes to bytes.from_text(candidate)
        catch mop_su_problem
            give back no
        end
        if not is_list(mop_su_bytes) then
            give back no
        end
        if length(mop_su_bytes) is not 36 then
            give back no
        end
        set mop_su_index to 0
        while mop_su_index < 36
            set mop_su_byte to mop_su_bytes[mop_su_index]
            if not _mop_is_byte(mop_su_byte) then
                give back no
            end
            if mop_su_index is 8 or mop_su_index is 13 or mop_su_index is 18 or mop_su_index is 23 then
                if mop_su_byte is not 45 then
                    give back no
                end
            else if mop_su_index is 14 then
                if mop_su_byte is not 52 then
                    give back no
                end
            else if mop_su_index is 19 then
                if mop_su_byte is not 56 and mop_su_byte is not 57 and mop_su_byte is not 97 and mop_su_byte is not 98 and mop_su_byte is not 65 and mop_su_byte is not 66 then
                    give back no
                end
            else if mop_su_byte < 48 or (mop_su_byte > 57 and mop_su_byte < 65) or (mop_su_byte > 70 and mop_su_byte < 97) or mop_su_byte > 102 then
                give back no
            end
            set mop_su_index to mop_su_index + 1
        end
        give back yes
    end

    set _mopi_uuid_hex_nibble to to (byte)
        if byte >= 48 and byte <= 57 then
            give back byte - 48
        end
        if byte >= 65 and byte <= 70 then
            give back byte - 55
        end
        if byte >= 97 and byte <= 102 then
            give back byte - 87
        end
        give back -1
    end

    set _mopi_stream_uuid_samples_valid to to (samples)
        // Validate a bounded batch of UUID samples for seal-key derivation.
        // Rejects malformed, repeated, version-confused (e.g. v1), fixed
        // template, and suffix-only counter sequences via canonical v4 form,
        // per-position raw-byte variation, and aggregate byte diversity.
        if not is_list(samples) then
            give back no
        end
        if length(samples) is not OGG_SEAL_UUID_SAMPLES then
            give back no
        end
        set mop_usv_seen to []
        set mop_usv_raw_samples to []
        for each mop_usv_sample in samples
            if _mop_is_strong_uuid(mop_usv_sample) is not yes then
                give back no
            end
            set mop_usv_lower to text.lowercase(mop_usv_sample)
            if mop_usv_lower is in mop_usv_seen then
                give back no
            end
            append("mop_usv_seen", mop_usv_lower)
            set mop_usv_text_bytes to nothing
            try
                set mop_usv_text_bytes to bytes.from_text(mop_usv_lower)
            catch mop_usv_problem
                give back no
            end
            if not is_list(mop_usv_text_bytes) then
                give back no
            end
            if length(mop_usv_text_bytes) is not 36 then
                give back no
            end
            set mop_usv_raw to []
            set mop_usv_index to 0
            while mop_usv_index < 36
                if mop_usv_index is 8 or mop_usv_index is 13 or mop_usv_index is 18 or mop_usv_index is 23 then
                    set mop_usv_index to mop_usv_index + 1
                else
                    set mop_usv_hi to _mopi_uuid_hex_nibble(mop_usv_text_bytes[mop_usv_index])
                    set mop_usv_lo to _mopi_uuid_hex_nibble(mop_usv_text_bytes[mop_usv_index + 1])
                    if mop_usv_hi < 0 or mop_usv_lo < 0 then
                        give back no
                    end
                    append("mop_usv_raw", mop_usv_hi * 16 + mop_usv_lo)
                    set mop_usv_index to mop_usv_index + 2
                end
            end
            if length(mop_usv_raw) is not 16 then
                give back no
            end
            append("mop_usv_raw_samples", mop_usv_raw)
        end
        set mop_usv_pos to 0
        while mop_usv_pos < 16
            set mop_usv_values to []
            for each mop_usv_raw in mop_usv_raw_samples
                set mop_usv_byte to mop_usv_raw[mop_usv_pos]
                if not (mop_usv_byte is in mop_usv_values) then
                    append("mop_usv_values", mop_usv_byte)
                end
            end
            if length(mop_usv_values) < 2 then
                give back no
            end
            set mop_usv_pos to mop_usv_pos + 1
        end
        set mop_usv_all to []
        for each mop_usv_raw in mop_usv_raw_samples
            for each mop_usv_byte in mop_usv_raw
                if not (mop_usv_byte is in mop_usv_all) then
                    append("mop_usv_all", mop_usv_byte)
                end
            end
        end
        if length(mop_usv_all) < 32 then
            give back no
        end
        give back yes
    end

    to stream_seal_uuid_samples_valid(samples)
        // Pure, non-secret entropy-probe validation surface used by tests and
        // diagnostics to prove deterministic/sequential/weak UUID sources are
        // rejected before any stream seal key is derived.
        give back _mopi_stream_uuid_samples_valid(samples)
    end

    set _mop_stream_parse_stat_identity to to (stat)
        // Pure parser for Linux /proc/<pid>/stat identity lines. The process
        // command (field 2) is parenthesized and may legally contain spaces and
        // ')' characters, so split at the FIRST space for the pid and the LAST
        // ')' for the end of comm, never the first ')'.
        if not is_text(stat) then
            give back nothing
        end
        set mop_sspi_space to text.index_of(stat, " ")
        set mop_sspi_close to text.last_index_of(stat, ")")
        if mop_sspi_space is nothing or mop_sspi_close is nothing then
            give back nothing
        end
        if mop_sspi_space <= 0 or mop_sspi_close <= mop_sspi_space then
            give back nothing
        end
        set mop_sspi_pid to text.slice(stat, 0, mop_sspi_space)
        if regex.is_match(mop_sspi_pid, "^[0-9]{1,20}$") is not yes then
            give back nothing
        end
        if mop_sspi_close + 1 >= length(stat) then
            give back nothing
        end
        if text.slice(stat, mop_sspi_close + 1, 1) is not " " then
            give back nothing
        end
        set mop_sspi_rest_start to mop_sspi_close + 2
        if mop_sspi_rest_start >= length(stat) then
            give back nothing
        end
        set mop_sspi_rest to text.slice(stat, mop_sspi_rest_start, length(stat) - mop_sspi_rest_start)
        set mop_sspi_fields to text.split(mop_sspi_rest, " ")
        if length(mop_sspi_fields) < 20 then
            give back nothing
        end
        set mop_sspi_start to mop_sspi_fields[19]
        if regex.is_match(mop_sspi_start, "^[0-9]{1,20}$") is not yes then
            give back nothing
        end
        give back mop_sspi_pid + ":" + mop_sspi_start
    end

    set _mop_stream_current_pid to to ()
        // Host process-incarnation probe: prefer the cheap /proc/self magic
        // symlink, then fall back to the validated /proc/self/stat identity
        // (which also carries the process start time). Hosts without a usable
        // procfs stat identity fail closed before any seal key is derived;
        // there is deliberately no portable or PID/status-only fallback.
        set mop_scp_raw to nothing
        try
            set mop_scp_raw to path.readlink("/proc/self")
        catch mop_scp_problem
            set mop_scp_raw to nothing
        end
        if mop_scp_raw is not nothing then
            set mop_scp_text to ""
            try
                set mop_scp_text to to_text(mop_scp_raw)
            catch mop_scp_text_problem
                set mop_scp_text to ""
            end
            if is_text(mop_scp_text) and regex.is_match(mop_scp_text, "^[0-9]{1,20}$") is yes then
                give back mop_scp_text
            end
        end
        set mop_scp_stat to nothing
        try
            set mop_scp_stat to files.read("/proc/self/stat")
        catch mop_scp_stat_problem
            set mop_scp_stat to nothing
        end
        if is_text(mop_scp_stat) then
            set mop_scp_parsed to _mop_stream_parse_stat_identity(mop_scp_stat)
            if mop_scp_parsed is not nothing then
                set mop_scp_colon to text.index_of(mop_scp_parsed, ":")
                if mop_scp_colon is not nothing and mop_scp_colon > 0 then
                    give back text.slice(mop_scp_parsed, 0, mop_scp_colon)
                end
            end
        end
        give back nothing
    end

    set _mopi_stream_seal_format_ok to to (value)
        // Byte-bounded canonical 64-character lowercase hex seal validation.
        // Enforce the UTF-8 byte cap before regex/byte conversion so oversized
        // attacker text never reaches slicing or per-character scanning.
        if not is_text(value) then
            give back no
        end
        if length(value) > 64 then
            give back no
        end
        if _mop_text_utf8_byte_len_capped(value, 64) is not 64 then
            give back no
        end
        set mop_sfo_bytes to nothing
        try
            set mop_sfo_bytes to bytes.from_text(value)
        catch mop_sfo_problem
            give back no
        end
        if not is_list(mop_sfo_bytes) then
            give back no
        end
        if length(mop_sfo_bytes) is not 64 then
            give back no
        end
        set mop_sfo_valid to yes
        set mop_sfo_index to 0
        while mop_sfo_index < 64
            set mop_sfo_byte to mop_sfo_bytes[mop_sfo_index]
            if not _mop_is_byte(mop_sfo_byte) then
                set mop_sfo_valid to no
            else if mop_sfo_byte < 48 or (mop_sfo_byte > 57 and mop_sfo_byte < 97) or mop_sfo_byte > 102 then
                set mop_sfo_valid to no
            end
            set mop_sfo_index to mop_sfo_index + 1
        end
        give back mop_sfo_valid
    end

    // Per-process secret material sampled once at module load from the host
    // CSPRNG. Stream seal keys are derived deterministically from this secret
    // and the current host process identity, so concurrent first-use callers
    // for one process compute identical context bytes rather than racing to
    // overwrite each other with incompatible random keys. A fork changes the
    // procfs PID/start-time identity and therefore derives a distinct key;
    // hosts without a usable procfs identity fail closed before sealing.
    set _mop_stream_module_secret to ""
    set mop_sms_samples to []
    set mop_sms_index to 0
    while mop_sms_index < OGG_SEAL_UUID_SAMPLES
        set mop_sms_sample to nothing
        try
            set mop_sms_sample to to_text(uuid.generate())
        catch mop_sms_problem
            set mop_sms_sample to nothing
        end
        append("mop_sms_samples", mop_sms_sample)
        set mop_sms_index to mop_sms_index + 1
    end
    if _mopi_stream_uuid_samples_valid(mop_sms_samples) is not yes then
        _mop_fail("host CSPRNG uuid.generate() is required for stream state seals and must return distinct diverse canonical version-4 UUIDs")
    end
    set mop_sms_accum to hash.sha256("media_ogg_page|stream-module-secret|v6")
    set mop_sms_index to 0
    while mop_sms_index < OGG_SEAL_UUID_SAMPLES
        set mop_sms_sample to text.lowercase(mop_sms_samples[mop_sms_index])
        set mop_sms_accum to hash.sha256(mop_sms_accum + "|u|" + to_text(mop_sms_index) + "|" + mop_sms_sample)
        set mop_sms_index to mop_sms_index + 1
    end
    if _mopi_stream_seal_format_ok(mop_sms_accum) is not yes then
        _mop_fail("stream state seal module secret derivation failed")
    end
    set _mop_stream_module_secret to mop_sms_accum

    set _mopi_stream_seal_cache_valid to to (cache, process_id)
        if not is_record(cache) then
            give back no
        end
        if not is_text(cache.secret) then
            give back no
        end
        if _mopi_stream_seal_format_ok(cache.secret) is not yes then
            give back no
        end
        if not is_text(cache.process) then
            give back no
        end
        if cache.process is not process_id then
            give back no
        end
        if not is_list(cache.ipad) then
            give back no
        end
        if length(cache.ipad) is not 64 then
            give back no
        end
        if not is_list(cache.opad) then
            give back no
        end
        if length(cache.opad) is not 64 then
            give back no
        end
        set mop_scv_index to 0
        while mop_scv_index < 64
            if not _mop_is_byte(cache.ipad[mop_scv_index]) or not _mop_is_byte(cache.opad[mop_scv_index]) then
                give back no
            end
            set mop_scv_index to mop_scv_index + 1
        end
        give back yes
    end

    set _mopi_stream_seal_context_for to to (process_id)
        // Derive a complete HMAC context into local values only. Nothing is
        // assigned to module state until the caller publishes one immutable
        // process context, so a failed or interleaved initialization can never
        // leave a partial key/ipad/opad set or clobber a valid existing one.
        // The derivation is deterministic for one (module secret, process
        // identity) pair so concurrent first-use derivations converge on the
        // same key bytes and cannot invalidate each other's seals.
        if not is_text(process_id) or length(process_id) is 0 then
            _mop_fail("stream process identity is unavailable")
        end
        if not is_text(_mop_stream_module_secret) or length(_mop_stream_module_secret) is not 64 then
            _mop_fail("stream state seal module secret is unavailable")
        end
        set mop_sssc_accum to hash.sha256("media_ogg_page|stream-seal|v5|" + _mop_stream_module_secret + "|" + process_id)
        set mop_sssc_secret to mop_sssc_accum
        if _mopi_stream_seal_format_ok(mop_sssc_secret) is not yes then
            _mop_fail("stream state seal key derivation failed")
        end
        set mop_sssc_key_bytes to nothing
        try
            set mop_sssc_key_bytes to hex.decode(mop_sssc_secret)
        catch mop_sssc_hex_problem
            set mop_sssc_key_bytes to nothing
        end
        if not is_list(mop_sssc_key_bytes) or length(mop_sssc_key_bytes) is not 32 then
            _mop_fail("stream state seal key derivation failed")
        end
        set mop_sssc_ipad to []
        set mop_sssc_opad to []
        set mop_sssc_index to 0
        while mop_sssc_index < 64
            set mop_sssc_key_byte to 0
            if mop_sssc_index < 32 then
                if not _mop_is_byte(mop_sssc_key_bytes[mop_sssc_index]) then
                    _mop_fail("stream state seal key derivation failed")
                end
                set mop_sssc_key_byte to math.floor(mop_sssc_key_bytes[mop_sssc_index])
            end
            append("mop_sssc_ipad", _mop_xor8_calc(mop_sssc_key_byte, 54))
            append("mop_sssc_opad", _mop_xor8_calc(mop_sssc_key_byte, 92))
            set mop_sssc_index to mop_sssc_index + 1
        end
        give back {secret: mop_sssc_secret, process: process_id, ipad: mop_sssc_ipad, opad: mop_sssc_opad}
    end

    set _mopi_stream_process_context to to ()
        // Establish and cache the procfs PID:start-time identity plus seal
        // context. Both the live PID and the parsed /proc/self/stat start time
        // are revalidated on every call, so a fork (changed PID/start time)
        // discards the inherited context before deriving a fresh deterministic
        // key for the child. Hosts without a readable procfs stat probe fail
        // closed: there is no inherited portable or status-only identity to
        // reuse across fork.
        set mop_spc_pid to _mop_stream_current_pid()
        if not is_text(mop_spc_pid) or length(mop_spc_pid) is 0 then
            _mop_fail("stream process identity is unavailable on this host: procfs PID and start-time probe required")
        end
        set mop_spc_stat to nothing
        try
            set mop_spc_stat to files.read("/proc/self/stat")
        catch mop_spc_stat_problem
            set mop_spc_stat to nothing
        end
        if not is_text(mop_spc_stat) then
            _mop_fail("stream process identity is unavailable on this host: /proc/self/stat is unreadable")
        end
        set mop_spc_parsed to _mop_stream_parse_stat_identity(mop_spc_stat)
        if mop_spc_parsed is nothing then
            _mop_fail("stream process identity is unavailable on this host: /proc/self/stat is malformed")
        end
        set mop_spc_prefix to mop_spc_pid + ":"
        if length(mop_spc_parsed) <= length(mop_spc_prefix) then
            _mop_fail("stream process identity is unavailable on this host: /proc/self/stat does not match the live PID")
        end
        if text.slice(mop_spc_parsed, 0, length(mop_spc_prefix)) is not mop_spc_prefix then
            _mop_fail("stream process identity is unavailable on this host: /proc/self/stat does not match the live PID")
        end
        set mop_spc_identity to mop_spc_parsed
        set mop_spc_source to "procfs"
        set mop_spc_cached to _mop_stream_process_context
        if is_record(mop_spc_cached) then
            if collections.field(mop_spc_cached, "pid") is mop_spc_pid and collections.field(mop_spc_cached, "identity") is mop_spc_identity and collections.field(mop_spc_cached, "source") is mop_spc_source then
                set mop_spc_cached_seal to collections.field(mop_spc_cached, "seal")
                if _mopi_stream_seal_cache_valid(mop_spc_cached_seal, mop_spc_identity) is yes then
                    give back mop_spc_cached
                end
            end
        end
        set mop_spc_seal to _mopi_stream_seal_context_for(mop_spc_identity)
        set mop_spc_context to {pid: mop_spc_pid, identity: mop_spc_identity, source: mop_spc_source, seal: mop_spc_seal}
        // Re-read after local derivation. If a concurrent caller for the same
        // process already published a valid context, return that winner
        // instead of overwriting it. Deterministic derivation guarantees both
        // callers computed identical seal bytes even if publication races.
        set mop_spc_current to _mop_stream_process_context
        if is_record(mop_spc_current) then
            if collections.field(mop_spc_current, "pid") is mop_spc_pid and collections.field(mop_spc_current, "identity") is mop_spc_identity and collections.field(mop_spc_current, "source") is mop_spc_source then
                set mop_spc_current_seal to collections.field(mop_spc_current, "seal")
                if _mopi_stream_seal_cache_valid(mop_spc_current_seal, mop_spc_identity) is yes then
                    give back mop_spc_current
                end
            end
        end
        set _mop_stream_process_context to mop_spc_context
        give back mop_spc_context
    end

    set _mop_stream_process_identity to to ()
        set mop_spi_context to _mopi_stream_process_context()
        give back mop_spi_context.identity
    end

    set _mop_stream_process_identity_source to to ()
        set mop_spc_context to _mopi_stream_process_context()
        if not is_text(mop_spc_context.identity) or length(mop_spc_context.identity) is 0 then
            _mop_fail("stream process identity is unavailable")
        end
        give back mop_spc_context.source
    end

    set _mopi_stream_seal_secret_context to to ()
        // Return the complete cached key context for the current process. The
        // record was published atomically by _mopi_stream_process_context.
        set mop_sssc_context to _mopi_stream_process_context()
        give back mop_sssc_context.seal
    end

    set _mopi_stream_hmac_sha256 to to (context, message)
        // RFC 2104 HMAC-SHA256 over the exact state material with the
        // process-local key. Returns the full 64-character lowercase hex tag.
        if not is_record(context) then
            _mop_fail("stream state seal HMAC context is invalid")
        end
        if not is_list(context.ipad) or not is_list(context.opad) then
            _mop_fail("stream state seal HMAC context is invalid")
        end
        if length(context.ipad) is not 64 or length(context.opad) is not 64 then
            _mop_fail("stream state seal HMAC context is invalid")
        end
        if not is_text(message) then
            _mop_fail("stream state seal HMAC message must be text")
        end
        set mop_hs_message_bytes to bytes.from_text(message)
        set mop_hs_inner_input to []
        set mop_hs_index to 0
        while mop_hs_index < 64
            if not _mop_is_byte(context.ipad[mop_hs_index]) then
                _mop_fail("stream state seal HMAC context is invalid")
            end
            append("mop_hs_inner_input", context.ipad[mop_hs_index])
            set mop_hs_index to mop_hs_index + 1
        end
        set mop_hs_index to 0
        while mop_hs_index < length(mop_hs_message_bytes)
            if not _mop_is_byte(mop_hs_message_bytes[mop_hs_index]) then
                _mop_fail("stream state seal HMAC message is invalid")
            end
            append("mop_hs_inner_input", mop_hs_message_bytes[mop_hs_index])
            set mop_hs_index to mop_hs_index + 1
        end
        set mop_hs_inner_hex to hash.sha256(mop_hs_inner_input)
        if not is_text(mop_hs_inner_hex) or length(mop_hs_inner_hex) is not 64 then
            _mop_fail("stream state seal HMAC inner digest failed")
        end
        set mop_hs_inner_bytes to nothing
        try
            set mop_hs_inner_bytes to hex.decode(mop_hs_inner_hex)
        catch mop_hs_inner_problem
            set mop_hs_inner_bytes to nothing
        end
        if not is_list(mop_hs_inner_bytes) or length(mop_hs_inner_bytes) is not 32 then
            _mop_fail("stream state seal HMAC inner digest failed")
        end
        set mop_hs_outer_input to []
        set mop_hs_index to 0
        while mop_hs_index < 64
            if not _mop_is_byte(context.opad[mop_hs_index]) then
                _mop_fail("stream state seal HMAC context is invalid")
            end
            append("mop_hs_outer_input", context.opad[mop_hs_index])
            set mop_hs_index to mop_hs_index + 1
        end
        set mop_hs_index to 0
        while mop_hs_index < 32
            if not _mop_is_byte(mop_hs_inner_bytes[mop_hs_index]) then
                _mop_fail("stream state seal HMAC inner digest failed")
            end
            append("mop_hs_outer_input", mop_hs_inner_bytes[mop_hs_index])
            set mop_hs_index to mop_hs_index + 1
        end
        set mop_hs_result to hash.sha256(mop_hs_outer_input)
        if _mopi_stream_seal_format_ok(mop_hs_result) is not yes then
            _mop_fail("stream state seal HMAC digest failed")
        end
        give back mop_hs_result
    end

    set _mopi_stream_seal_equal to to (left, right)
        // Byte-bounded, fixed-work comparison of full 64-character hex tags:
        // enforce the UTF-8 byte cap before conversion, convert each seal to
        // its raw byte array once, then scan all 64 bytes accumulating both
        // charset validity and differences without early exits or per-char
        // charset searches.
        if not is_text(left) or not is_text(right) then
            give back no
        end
        if length(left) > 64 or length(right) > 64 then
            give back no
        end
        if _mop_text_utf8_byte_len_capped(left, 64) is not 64 or _mop_text_utf8_byte_len_capped(right, 64) is not 64 then
            give back no
        end
        set mop_seq_left to nothing
        set mop_seq_right to nothing
        try
            set mop_seq_left to bytes.from_text(left)
            set mop_seq_right to bytes.from_text(right)
        catch mop_seq_problem
            give back no
        end
        if not is_list(mop_seq_left) or not is_list(mop_seq_right) then
            give back no
        end
        if length(mop_seq_left) is not 64 or length(mop_seq_right) is not 64 then
            give back no
        end
        set mop_seq_valid to yes
        set mop_seq_diff to 0
        set mop_seq_index to 0
        while mop_seq_index < 64
            set mop_seq_lb to mop_seq_left[mop_seq_index]
            set mop_seq_rb to mop_seq_right[mop_seq_index]
            if not _mop_is_byte(mop_seq_lb) or not _mop_is_byte(mop_seq_rb) then
                set mop_seq_valid to no
            else
                if mop_seq_lb < 48 or (mop_seq_lb > 57 and mop_seq_lb < 97) or mop_seq_lb > 102 then
                    set mop_seq_valid to no
                end
                if mop_seq_rb < 48 or (mop_seq_rb > 57 and mop_seq_rb < 97) or mop_seq_rb > 102 then
                    set mop_seq_valid to no
                end
            end
            set mop_seq_delta to mop_seq_lb - mop_seq_rb
            set mop_seq_diff to mop_seq_diff + mop_seq_delta * mop_seq_delta
            set mop_seq_index to mop_seq_index + 1
        end
        if mop_seq_valid is not yes then
            give back no
        end
        give back mop_seq_diff is 0
    end

    set _mopi_stream_seal_value to to (state)
        // Process-local keyed HMAC-SHA256 over the exact ordered serials and
        // entry state. State returned by the stream helpers carries this
        // full-width tag so a caller cannot splice fabricated entries or
        // recompute a seal from public source constants.
        set mop_ssv_serials to state.serials
        set mop_ssv_entries to state.last.entries
        set mop_ssv_bytes to 0
        if "bytes" is in keys(state) then
            set mop_ssv_bytes to math.floor(collections.field(state, "bytes"))
        end
        set mop_ssv_pages to 0
        if "pages" is in keys(state) then
            set mop_ssv_pages to math.floor(collections.field(state, "pages"))
        end
        set mop_ssv_material to "ogg-stream-state-v4|" + to_text(mop_ssv_bytes) + "|" + to_text(mop_ssv_pages) + "|" + to_text(length(mop_ssv_serials))
        set mop_ssv_i to 0
        while mop_ssv_i < length(mop_ssv_serials)
            set mop_ssv_serial to mop_ssv_serials[mop_ssv_i]
            set mop_ssv_entry to mop_ssv_entries[mop_ssv_i][1]
            set mop_ssv_material to mop_ssv_material + "|s:" + to_text(mop_ssv_serial) + ":n:" + to_text(mop_ssv_entry.next_seq)
            if mop_ssv_entry.open_packet is yes then
                set mop_ssv_material to mop_ssv_material + ":o1"
            else
                set mop_ssv_material to mop_ssv_material + ":o0"
            end
            if mop_ssv_entry.ended is yes then
                set mop_ssv_material to mop_ssv_material + ":e1"
            else
                set mop_ssv_material to mop_ssv_material + ":e0"
            end
            if mop_ssv_entry.last_granule is nothing then
                set mop_ssv_material to mop_ssv_material + ":g:none"
            else
                // Serialize the validated unsigned 64-bit granule through
                // fixed-width 8-byte hex. Never call to_text() on a caller
                // decimal here: a host decimal with a pathological internal
                // trailing-zero scale could expand without bound before the
                // unauthenticated provenance seal is checked.
                set mop_ssv_gbytes to _mop_granule_bytes(mop_ssv_entry.last_granule, yes)
                set mop_ssv_ghex to "0123456789abcdef"
                set mop_ssv_gtext to ""
                set mop_ssv_gindex to 0
                while mop_ssv_gindex < length(mop_ssv_gbytes)
                    set mop_ssv_gbyte to mop_ssv_gbytes[mop_ssv_gindex]
                    set mop_ssv_gtext to mop_ssv_gtext + text.slice(mop_ssv_ghex, math.floor(mop_ssv_gbyte / 16), 1) + text.slice(mop_ssv_ghex, mop_ssv_gbyte % 16, 1)
                    set mop_ssv_gindex to mop_ssv_gindex + 1
                end
                set mop_ssv_material to mop_ssv_material + ":gx:" + mop_ssv_gtext
            end
            set mop_ssv_i to mop_ssv_i + 1
        end
        set mop_ssv_context to _mopi_stream_seal_secret_context()
        set mop_ssv_tag to _mopi_stream_hmac_sha256(mop_ssv_context, mop_ssv_material)
        if _mopi_stream_seal_format_ok(mop_ssv_tag) is not yes then
            _mop_fail("stream state seal digest failed")
        end
        give back mop_ssv_tag
    end

    set _mop_stream_granule_unsigned to to (page)
        set mop_sgu_value to _mop_decimal(page.granule_position, "granule_position")
        if mop_sgu_value < _mop_zero then
            set mop_sgu_value to mop_sgu_value + _mop_two_64
        end
        give back mop_sgu_value
    end

    set _mopi_stream_byte_list_digest to to (values)
        if length(values) is 0 then
            give back "empty"
        end
        give back to_text(length(values)) + ":" + hash.sha256(values)
    end

    set _mopi_stream_bool_tag to to (value)
        if value is yes then
            give back "1"
        end
        if value is no then
            give back "0"
        end
        give back "x"
    end

    set _mopi_stream_pending_material to to (state, pending)
        // Canonical, unambiguous serialization of every authenticated pending
        // field, bound to the seal of the state that produced the cursor.
        set mop_spm_binding to "init"
        if "seal" is in keys(state) then
            set mop_spm_binding to "state:" + collections.field(state, "seal")
        end
        set mop_spm_material to "ogg-stream-pending-v1|" + mop_spm_binding
        set mop_spm_material to mop_spm_material + "|buf:" + _mopi_stream_byte_list_digest(collections.field(pending, "buf"))
        set mop_spm_material to mop_spm_material + "|need:" + to_text(collections.field(pending, "need"))
        set mop_spm_owned to "absent"
        if "owned" is in keys(pending) then
            set mop_spm_owned to _mopi_stream_bool_tag(collections.field(pending, "owned"))
        end
        set mop_spm_material to mop_spm_material + "|owned:" + mop_spm_owned
        if "mode" is in keys(pending) then
            set mop_spm_material to mop_spm_material + "|mode:" + collections.field(pending, "mode")
            set mop_spm_material to mop_spm_material + "|header:" + _mopi_stream_byte_list_digest(collections.field(pending, "header"))
            for each mop_spm_field in ["header_crc", "crc", "stored", "remaining", "total", "serial", "sequence", "packet_count"]
                set mop_spm_material to mop_spm_material + "|" + mop_spm_field + ":" + to_text(collections.field(pending, mop_spm_field))
            end
            set mop_spm_material to mop_spm_material + "|granule:" + collections.field(pending, "granule")
            set mop_spm_material to mop_spm_material + "|bos:" + _mopi_stream_bool_tag(collections.field(pending, "bos"))
            set mop_spm_material to mop_spm_material + "|eos:" + _mopi_stream_bool_tag(collections.field(pending, "eos"))
            set mop_spm_material to mop_spm_material + "|continued:" + _mopi_stream_bool_tag(collections.field(pending, "continued"))
            set mop_spm_material to mop_spm_material + "|has_segments:" + _mopi_stream_bool_tag(collections.field(pending, "has_segments"))
            set mop_spm_last to collections.field(pending, "last_segment")
            if mop_spm_last is nothing then
                set mop_spm_material to mop_spm_material + "|last:none"
            else
                set mop_spm_material to mop_spm_material + "|last:" + to_text(mop_spm_last)
            end
            set mop_spm_material to mop_spm_material + "|prefix:" + _mopi_stream_byte_list_digest(collections.field(pending, "body_prefix"))
            if "body_crc" is in keys(pending) then
                set mop_spm_material to mop_spm_material + "|body_crc:" + to_text(collections.field(pending, "body_crc"))
            else
                set mop_spm_material to mop_spm_material + "|body_crc:absent"
            end
        end
        give back mop_spm_material
    end

    set _mopi_stream_pending_seal_value to to (state, pending)
        set mop_sps_context to _mopi_stream_seal_secret_context()
        set mop_sps_tag to _mopi_stream_hmac_sha256(mop_sps_context, _mopi_stream_pending_material(state, pending))
        if _mopi_stream_seal_format_ok(mop_sps_tag) is not yes then
            _mop_fail("stream pending seal digest failed")
        end
        give back mop_sps_tag
    end

    set _mopi_stream_seal_pending to to (state, pending)
        set pending.seal to _mopi_stream_pending_seal_value(state, pending)
        give back pending
    end

    set _mopi_stream_budget_accepts to to (state, page_bytes)
        // Cumulative stream budget across incremental steps: every accepted
        // page consumes its full wire size and one page slot from the sealed
        // state accounting. Both limits are enforced before any page bytes
        // are committed, and missing legacy accounting fields default to zero
        // so tampered non-empty states still fail the provenance seal check.
        if not _mop_is_whole(page_bytes) or page_bytes < 0 or page_bytes > OGG_MAX_CRC_BYTES then
            give back no
        end
        set mop_sba_bytes to 0
        if "bytes" is in keys(state) then
            set mop_sba_bytes to collections.field(state, "bytes")
        end
        set mop_sba_pages to 0
        if "pages" is in keys(state) then
            set mop_sba_pages to collections.field(state, "pages")
        end
        if not _mop_is_whole(mop_sba_bytes) or mop_sba_bytes < 0 or mop_sba_bytes > OGG_MAX_CRC_STREAM_BYTES then
            give back no
        end
        if not _mop_is_whole(mop_sba_pages) or mop_sba_pages < 0 or mop_sba_pages > OGG_MAX_STREAM_PAGES then
            give back no
        end
        if math.floor(page_bytes) > OGG_MAX_CRC_STREAM_BYTES - math.floor(mop_sba_bytes) then
            give back no
        end
        if math.floor(mop_sba_pages) >= OGG_MAX_STREAM_PAGES then
            give back no
        end
        give back yes
    end

    set _mopi_stream_apply to to (page, state, strict_granule, seal_state)
        set mop_sa_strict to no
        if strict_granule is yes then
            set mop_sa_strict to yes
        end
        set mop_sa_page_size to page.total_size
        if _mopi_stream_budget_accepts(state, mop_sa_page_size) is not yes then
            give back {ok: no, state: state}
        end
        set mop_sa_bytes to 0
        if "bytes" is in keys(state) then
            set mop_sa_bytes to math.floor(collections.field(state, "bytes"))
        end
        set mop_sa_pages to 0
        if "pages" is in keys(state) then
            set mop_sa_pages to math.floor(collections.field(state, "pages"))
        end
        set mop_sa_serial to page.serial
        set mop_sa_prev to collections.get(state.last, mop_sa_serial).value
        set mop_sa_open to no
        if length(page.segments) > 0 then
            if page.segments[length(page.segments) - 1] is 255 then
                set mop_sa_open to yes
            end
        end
        if page.continued is yes and length(page.segments) is 0 then
            give back {ok: no, state: state}
        end
        if page.eos is yes and mop_sa_open is yes then
            give back {ok: no, state: state}
        end
        // Granule position semantics: -1 (unsigned 2^64-1) is the sentinel
        // for a page that completes no packet. RFC 3533 permits encoders to
        // carry granule positions more loosely, so the two strict rules below
        // are opt-in via strict_granule: yes and never reject a stream by
        // default merely because a third-party muxer wrote a real granule on a
        // packetless page or left the final granule unset on an EOS page.
        // Positions are always compared unsigned so signed two's-complement
        // values at/above 2^63 order correctly.
        set mop_sa_granule to _mop_stream_granule_unsigned(page)
        set mop_sa_sentinel to no
        if mop_sa_granule is _mop_max_u64 then
            set mop_sa_sentinel to yes
        end
        set mop_sa_packets to page.packet_count
        if mop_sa_packets is nothing then
            set mop_sa_packets to 0
        end
        if mop_sa_strict is yes then
            if mop_sa_packets is 0 then
                if mop_sa_sentinel is not yes then
                    give back {ok: no, state: state}
                end
            else
                if mop_sa_sentinel is yes then
                    give back {ok: no, state: state}
                end
            end
            if page.eos is yes and mop_sa_sentinel is yes then
                give back {ok: no, state: state}
            end
        end
        set mop_sa_last_granule to nothing
        if mop_sa_prev is not nothing then
            set mop_sa_last_granule to mop_sa_prev.last_granule
        end
        if mop_sa_sentinel is not yes then
            if mop_sa_last_granule is not nothing then
                if mop_sa_granule < mop_sa_last_granule then
                    give back {ok: no, state: state}
                end
            end
            set mop_sa_last_granule to mop_sa_granule
        end
        set mop_sa_next_seq to 0
        if page.sequence is 4294967295 then
            set mop_sa_next_seq to 0
        else
            set mop_sa_next_seq to page.sequence + 1
        end
        set mop_sa_serials to state.serials
        if mop_sa_prev is nothing then
            if page.bos is not yes then
                give back {ok: no, state: state}
            end
            if page.continued is yes then
                give back {ok: no, state: state}
            end
            if page.sequence is not 0 then
                give back {ok: no, state: state}
            end
            if length(mop_sa_serials) >= OGG_MAX_STREAM_SERIALS then
                give back {ok: no, state: state}
            end
            set mop_sa_serials to push(mop_sa_serials, mop_sa_serial)
        else
            if mop_sa_prev.ended is yes then
                give back {ok: no, state: state}
            end
            if page.bos is yes then
                give back {ok: no, state: state}
            end
            if page.sequence is not mop_sa_prev.next_seq then
                give back {ok: no, state: state}
            end
            if page.continued is not mop_sa_prev.open_packet then
                give back {ok: no, state: state}
            end
        end
        set mop_sa_entry to {next_seq: mop_sa_next_seq, open_packet: mop_sa_open, ended: page.eos, last_granule: mop_sa_last_granule}
        set mop_sa_new_state to {
            serials: mop_sa_serials,
            last: collections.put(state.last, mop_sa_serial, mop_sa_entry),
            bytes: mop_sa_bytes + math.floor(mop_sa_page_size),
            pages: mop_sa_pages + 1
        }
        if seal_state is yes then
            set mop_sa_new_state.seal to _mopi_stream_seal_value(mop_sa_new_state)
        end
        give back {ok: yes, state: mop_sa_new_state}
    end

    set _mopi_stream_state_check to to (state)
        if not is_record(state) then
            _mop_fail("stream state must be a record")
        end
        set mop_ssc_keys to keys(state)
        if not ("serials" is in mop_ssc_keys) or not ("last" is in mop_ssc_keys) then
            _mop_fail("stream state must contain serials and last fields")
        end
        set mop_ssc_bytes to 0
        if "bytes" is in mop_ssc_keys then
            set mop_ssc_bytes to collections.field(state, "bytes")
            if not _mop_is_whole(mop_ssc_bytes) or mop_ssc_bytes < 0 or mop_ssc_bytes > OGG_MAX_CRC_STREAM_BYTES then
                _mop_fail("stream state cumulative bytes must be a whole number within the stream budget")
            end
        end
        set mop_ssc_pages to 0
        if "pages" is in mop_ssc_keys then
            set mop_ssc_pages to collections.field(state, "pages")
            if not _mop_is_whole(mop_ssc_pages) or mop_ssc_pages < 0 or mop_ssc_pages > OGG_MAX_STREAM_PAGES then
                _mop_fail("stream state cumulative page count must be a whole number within the stream budget")
            end
        end
        set mop_ssc_serials to collections.field(state, "serials")
        if not is_list(mop_ssc_serials) then
            _mop_fail("stream state serials must be a list")
        end
        if length(mop_ssc_serials) > OGG_MAX_STREAM_SERIALS then
            _mop_fail("stream state serials exceed the stream budget")
        end
        for each mop_ssc_serial in mop_ssc_serials
            if not _mop_is_whole(mop_ssc_serial) or mop_ssc_serial < 0 or mop_ssc_serial > 4294967295 then
                _mop_fail("stream state serials must be 32-bit unsigned whole numbers")
            end
        end
        set mop_ssc_last to collections.field(state, "last")
        if not is_record(mop_ssc_last) then
            _mop_fail("stream state last must be a collections.defaultdict record")
        end
        set mop_ssc_last_keys to keys(mop_ssc_last)
        if not ("entries" is in mop_ssc_last_keys) or not ("factory" is in mop_ssc_last_keys) then
            _mop_fail("stream state last must be a collections.defaultdict record")
        end
        if collections.field(mop_ssc_last, "factory") is not nothing then
            _mop_fail("stream state last factory must be nothing")
        end
        set mop_ssc_entries to collections.field(mop_ssc_last, "entries")
        if not is_list(mop_ssc_entries) then
            _mop_fail("stream state last entries must be a list")
        end
        if length(mop_ssc_entries) > OGG_MAX_STREAM_SERIALS then
            _mop_fail("stream state last entries exceed the stream budget")
        end
        set mop_ssc_entry_keys to []
        for each mop_ssc_entry in mop_ssc_entries
            if not is_list(mop_ssc_entry) or length(mop_ssc_entry) is not 2 then
                _mop_fail("stream state last entries must be [serial, record] pairs")
            end
            set mop_ssc_key to mop_ssc_entry[0]
            if not _mop_is_whole(mop_ssc_key) or mop_ssc_key < 0 or mop_ssc_key > 4294967295 then
                _mop_fail("stream state last entry serial must be a 32-bit unsigned whole number")
            end
            append("mop_ssc_entry_keys", mop_ssc_key)
            set mop_ssc_val to mop_ssc_entry[1]
            if not is_record(mop_ssc_val) then
                _mop_fail("stream state last entry value must be a record")
            end
            set mop_ssc_vkeys to keys(mop_ssc_val)
            for each mop_ssc_field in ["next_seq", "open_packet", "ended", "last_granule"]
                if not (mop_ssc_field is in mop_ssc_vkeys) then
                    _mop_fail("stream state last entry is missing field " + mop_ssc_field)
                end
            end
            set mop_ssc_next_seq to collections.field(mop_ssc_val, "next_seq")
            if not _mop_is_whole(mop_ssc_next_seq) or mop_ssc_next_seq < 0 or mop_ssc_next_seq > 4294967295 then
                _mop_fail("stream state next_seq must be a 32-bit unsigned whole number")
            end
            set mop_ssc_open to collections.field(mop_ssc_val, "open_packet")
            set mop_ssc_ended to collections.field(mop_ssc_val, "ended")
            if (mop_ssc_open is not yes and mop_ssc_open is not no) or (mop_ssc_ended is not yes and mop_ssc_ended is not no) then
                _mop_fail("stream state flags must be yes or no")
            end
            set mop_ssc_granule to collections.field(mop_ssc_val, "last_granule")
            if mop_ssc_granule is not nothing then
                if type_of(mop_ssc_granule) is "decimal" then
                    if not _mop_decimal_is_finite(mop_ssc_granule) or mop_ssc_granule < _mop_zero or mop_ssc_granule > _mop_max_u64 or mop_ssc_granule % _mop_one is not _mop_zero then
                        _mop_fail("stream state last_granule must be an unsigned 64-bit whole number or nothing")
                    end
                else if is_number(mop_ssc_granule) then
                    if not _mop_is_whole(mop_ssc_granule) or mop_ssc_granule < 0 or mop_ssc_granule > OGG_SAFE_NUMBER_LIMIT then
                        _mop_fail("stream state last_granule must be an unsigned 64-bit whole number or nothing")
                    end
                else
                    _mop_fail("stream state last_granule must be an unsigned 64-bit whole number or nothing")
                end
            end
        end
        // serials and last.entries must be the exact same ordered bijection:
        // every serial needs one entry and no orphan entries may exist. The
        // canonical state produced by the helpers keeps both lists in
        // insertion order, so a single O(n) linear pass replaces the former
        // per-call O(n log n) sorting. Non-empty caller-supplied state must
        // also carry the private provenance seal bound to its contents.
        if length(mop_ssc_serials) is not length(mop_ssc_entries) then
            _mop_fail("stream state serials must match last entries")
        end
        set mop_ssc_index to 0
        while mop_ssc_index < length(mop_ssc_serials)
            if mop_ssc_serials[mop_ssc_index] is not mop_ssc_entry_keys[mop_ssc_index] then
                _mop_fail("stream state serials must match last entries")
            end
            set mop_ssc_index to mop_ssc_index + 1
        end
        set mop_ssc_has_seal to no
        if "seal" is in mop_ssc_keys then
            set mop_ssc_has_seal to yes
        end
        if length(mop_ssc_serials) is 0 then
            if mop_ssc_bytes is not 0 or mop_ssc_pages is not 0 then
                _mop_fail("empty stream state must have zero cumulative stream accounting")
            end
            if mop_ssc_has_seal is yes then
                set mop_ssc_seal to collections.field(state, "seal")
                if _mopi_stream_seal_format_ok(mop_ssc_seal) is not yes then
                    _mop_fail("stream state provenance seal does not match its contents")
                end
                if _mopi_stream_seal_equal(_mopi_stream_seal_value(state), mop_ssc_seal) is not yes then
                    _mop_fail("stream state provenance seal does not match its contents")
                end
            end
            give back yes
        end
        if mop_ssc_has_seal is not yes then
            _mop_fail("non-empty stream state must carry a valid provenance seal")
        end
        set mop_ssc_seal to collections.field(state, "seal")
        if _mopi_stream_seal_format_ok(mop_ssc_seal) is not yes then
            _mop_fail("stream state provenance seal does not match its contents")
        end
        if _mopi_stream_seal_equal(_mopi_stream_seal_value(state), mop_ssc_seal) is not yes then
            _mop_fail("stream state provenance seal does not match its contents")
        end
        give back yes
    end

    set _mop_stream_check_bytes to to (data, tables, state, require_eos, strict_granule)
        if tables is not nothing then
            _mop_crc_tables_check(tables)
        end
        _mopi_stream_state_check(state)
        if length(data) is 0 then
            give back {ok: no, state: state}
        end
        set mop_scb_pos to 0
        while mop_scb_pos < length(data)
            if length(data) - mop_scb_pos < OGG_MIN_HEADER_SIZE then
                give back {ok: no, state: state}
            end
            // Cheap structural screen before the CRC tables are built.
            if not _mop_capture_matches_at(data, mop_scb_pos, yes) then
                give back {ok: no, state: state}
            end
            if tables is nothing then
                set tables to _mopi_crc_canonical()
            end
            set mop_scb_page to _mopi_parse_at_trusted(data, mop_scb_pos, yes, tables)
            if mop_scb_page.ok is not yes then
                give back {ok: no, state: state}
            end
            set mop_scb_applied to _mopi_stream_apply(mop_scb_page, state, strict_granule, no)
            if mop_scb_applied.ok is not yes then
                give back {ok: no, state: state}
            end
            set state to mop_scb_applied.state
            set mop_scb_pos to mop_scb_page.next
        end
        if require_eos is yes then
            for each mop_scb_serial in state.serials
                set mop_scb_entry to collections.get(state.last, mop_scb_serial).value
                if mop_scb_entry.ended is not yes then
                    give back {ok: no, state: state}
                end
            end
        end
        give back {ok: yes, state: state}
    end

    set _mopi_stream_header_at to to (data, start, tables)
        // Parse and validate a complete Ogg header+lacing table at `start`.
        // Body bytes are streamed separately into the running CRC so a
        // fragmented maximum page never needs a growing body buffer.
        if not _mop_capture_matches_at(data, start, yes) then
            give back {ok: no}
        end
        if length(data) - start < OGG_MIN_HEADER_SIZE then
            give back {ok: no}
        end
        if not _mop_is_byte(data[start + 4]) then
            give back {ok: no}
        end
        if data[start + 4] is not 0 then
            give back {ok: no}
        end
        if not _mop_is_byte(data[start + 5]) then
            give back {ok: no}
        end
        if data[start + 5] >= 8 then
            give back {ok: no}
        end
        set mop_sha_count to data[start + 26]
        if not _mop_is_byte(mop_sha_count) then
            give back {ok: no}
        end
        set mop_sha_header_size to OGG_MIN_HEADER_SIZE + mop_sha_count
        if length(data) - start < mop_sha_header_size then
            give back {ok: no}
        end
        set mop_sha_body_length to 0
        set mop_sha_index to 0
        while mop_sha_index < mop_sha_count
            set mop_sha_lace to data[start + OGG_MIN_HEADER_SIZE + mop_sha_index]
            if not _mop_is_byte(mop_sha_lace) then
                give back {ok: no}
            end
            set mop_sha_body_length to mop_sha_body_length + mop_sha_lace
            set mop_sha_index to mop_sha_index + 1
        end
        set mop_sha_total to mop_sha_header_size + mop_sha_body_length
        if mop_sha_total > OGG_MAX_CRC_BYTES then
            give back {ok: no}
        end
        set mop_sha_tbl to tables
        if mop_sha_tbl is nothing then
            set mop_sha_tbl to _mopi_crc_canonical()
        end
        set mop_sha_stored to _mop_u32le(data, start + OGG_CHECKSUM_OFFSET, yes)
        set mop_sha_crc to _mopi_crc_scan(0, data, start, start + mop_sha_header_size, mop_sha_tbl, start + OGG_CHECKSUM_OFFSET, start + OGG_CHECKSUM_OFFSET + 4)
        set mop_sha_segments to _mop_slice_internal(data, start + OGG_MIN_HEADER_SIZE, start + mop_sha_header_size)
        set mop_sha_lacing to _mop_lacing_analyze(mop_sha_segments)
        set mop_sha_ht to data[start + 5]
        set mop_sha_granule_unsigned to _mop_u64le(data, start + 6, yes)
        set mop_sha_granule to _mop_u64_signed(mop_sha_granule_unsigned)
        set mop_sha_last_segment to nothing
        set mop_sha_has_segments to no
        if mop_sha_count > 0 then
            set mop_sha_last_segment to data[start + OGG_MIN_HEADER_SIZE + mop_sha_count - 1]
            set mop_sha_has_segments to yes
        end
        give back {
            ok: yes,
            total: mop_sha_total,
            header_size: mop_sha_header_size,
            stored: mop_sha_stored,
            crc: mop_sha_crc,
            remaining: mop_sha_total - mop_sha_header_size,
            serial: _mop_u32le(data, start + 14, yes),
            sequence: _mop_u32le(data, start + 18, yes),
            granule: to_text(mop_sha_granule),
            bos: _mop_flag(mop_sha_ht, 2),
            eos: _mop_flag(mop_sha_ht, 4),
            continued: _mop_flag(mop_sha_ht, 1),
            packet_count: mop_sha_lacing.packet_count,
            last_segment: mop_sha_last_segment,
            has_segments: mop_sha_has_segments
        }
    end

    set _mop_stream_header_at to to (data, start, tables)
        if tables is not nothing then
            _mop_crc_tables_check(tables)
        end
        give back _mopi_stream_header_at(data, start, tables)
    end

    set _mop_stream_check_chunk to to (data, tables, state, pending, strict_granule)
        // Validate every caller-supplied surface (chunk bytes, tables, state,
        // pending cursor, and strict flag) before doing any parsing or CRC.
        _mop_validate_parse_bytes(data, OGG_MAX_CRC_STREAM_BYTES)
        set mop_scc_strict to no
        if strict_granule is yes then
            set mop_scc_strict to yes
        else if strict_granule is not no and strict_granule is not nothing then
            _mop_fail("strict_granule must be yes or no")
        end
        set mop_scc_tables to tables
        if mop_scc_tables is not nothing then
            _mop_crc_tables_check(mop_scc_tables)
        end
        set mop_scc_tbl to mop_scc_tables
        if mop_scc_tbl is nothing then
            set mop_scc_tbl to _mopi_crc_canonical()
        end
        _mopi_stream_state_check(state)
        set mop_scc_buf to []
        set mop_scc_active to no
        set mop_scc_hbuf to []
        set mop_scc_crc to 0
        set mop_scc_body_crc to 0
        set mop_scc_stored to 0
        set mop_scc_remaining to 0
        set mop_scc_total to 0
        set mop_scc_serial to 0
        set mop_scc_sequence to 0
        set mop_scc_granule to "0"
        set mop_scc_bos to no
        set mop_scc_eos to no
        set mop_scc_continued to no
        set mop_scc_packet_count to 0
        set mop_scc_last_segment to nothing
        set mop_scc_has_segments to no
        set mop_scc_header to []
        set mop_scc_header_crc to 0
        set mop_scc_prefix to []
        if pending is nothing then
            set mop_scc_buf to []
        else if is_record(pending) then
            set mop_scc_pkeys to keys(pending)
            if not ("buf" is in mop_scc_pkeys) or not ("need" is in mop_scc_pkeys) then
                _mop_fail("stream pending record must contain buf and need fields")
            end
            if not ("seal" is in mop_scc_pkeys) then
                _mop_fail("stream pending record must carry a valid provenance seal")
            end
            set mop_scc_pseal to collections.field(pending, "seal")
            if _mopi_stream_seal_format_ok(mop_scc_pseal) is not yes then
                _mop_fail("stream pending provenance seal is invalid")
            end
            set mop_scc_pbuf to collections.field(pending, "buf")
            if not is_list(mop_scc_pbuf) then
                _mop_fail("stream pending buf must be a list of byte values")
            end
            _mop_validate_parse_bytes(mop_scc_pbuf, OGG_MAX_PENDING_BYTES)
            set mop_scc_pneed to collections.field(pending, "need")
            if not _mop_is_whole(mop_scc_pneed) or mop_scc_pneed < 0 or mop_scc_pneed > OGG_MAX_CRC_BYTES then
                _mop_fail("stream pending need must be a whole number within the maximum page size")
            end
            if "mode" is in mop_scc_pkeys then
                if collections.field(pending, "mode") is not "body" then
                    _mop_fail("stream pending mode is invalid")
                end
                if length(mop_scc_pbuf) > 0 then
                    _mop_fail("stream pending body cursor must not retain page bytes")
                end
                for each mop_scc_need_key in ["header", "header_crc", "crc", "stored", "remaining", "total", "serial", "sequence", "granule", "bos", "eos", "continued", "packet_count", "last_segment", "has_segments", "body_prefix"]
                    if not (mop_scc_need_key is in mop_scc_pkeys) then
                        _mop_fail("stream pending body cursor is missing field " + mop_scc_need_key)
                    end
                end
                set mop_scc_pcrc to collections.field(pending, "crc")
                if not _mop_is_whole(mop_scc_pcrc) or mop_scc_pcrc < 0 or mop_scc_pcrc > 4294967295 then
                    _mop_fail("stream pending crc must be a 32-bit unsigned whole number")
                end
                set mop_scc_pstored to collections.field(pending, "stored")
                if not _mop_is_whole(mop_scc_pstored) or mop_scc_pstored < 0 or mop_scc_pstored > 4294967295 then
                    _mop_fail("stream pending stored checksum must be a 32-bit unsigned whole number")
                end
                set mop_scc_pbodycrc to nothing
                if "body_crc" is in mop_scc_pkeys then
                    set mop_scc_pbodycrc to collections.field(pending, "body_crc")
                    if not _mop_is_whole(mop_scc_pbodycrc) or mop_scc_pbodycrc < 0 or mop_scc_pbodycrc > 4294967295 then
                        _mop_fail("stream pending body CRC must be a 32-bit unsigned whole number")
                    end
                end
                set mop_scc_prem to collections.field(pending, "remaining")
                if not _mop_is_whole(mop_scc_prem) or mop_scc_prem < 1 or mop_scc_prem > OGG_MAX_CRC_BYTES then
                    _mop_fail("stream pending remaining count must be a positive whole number within the maximum page size")
                end
                set mop_scc_ptotal to collections.field(pending, "total")
                if not _mop_is_whole(mop_scc_ptotal) or mop_scc_ptotal < mop_scc_prem or mop_scc_ptotal > OGG_MAX_CRC_BYTES then
                    _mop_fail("stream pending total size must be within the maximum page size")
                end
                if mop_scc_pneed is not 0 and mop_scc_pneed is not mop_scc_ptotal then
                    _mop_fail("stream pending need must match the total page size")
                end
                set mop_scc_pserial to collections.field(pending, "serial")
                if not _mop_is_whole(mop_scc_pserial) or mop_scc_pserial < 0 or mop_scc_pserial > 4294967295 then
                    _mop_fail("stream pending serial must be a 32-bit unsigned whole number")
                end
                set mop_scc_psequence to collections.field(pending, "sequence")
                if not _mop_is_whole(mop_scc_psequence) or mop_scc_psequence < 0 or mop_scc_psequence > 4294967295 then
                    _mop_fail("stream pending sequence must be a 32-bit unsigned whole number")
                end
                set mop_scc_pgranule to collections.field(pending, "granule")
                if not is_text(mop_scc_pgranule) then
                    _mop_fail("stream pending granule must be bounded decimal text")
                end
                if _mop_text_utf8_len_capped(mop_scc_pgranule, OGG_MAX_DECIMAL_TEXT) < 0 then
                    _mop_fail("stream pending granule must be bounded decimal text")
                end
                _mop_decimal(mop_scc_pgranule, "stream pending granule")
                set mop_scc_pbos to collections.field(pending, "bos")
                set mop_scc_peos to collections.field(pending, "eos")
                set mop_scc_pcontinued to collections.field(pending, "continued")
                if (mop_scc_pbos is not yes and mop_scc_pbos is not no) or (mop_scc_peos is not yes and mop_scc_peos is not no) or (mop_scc_pcontinued is not yes and mop_scc_pcontinued is not no) then
                    _mop_fail("stream pending flags must be yes or no")
                end
                set mop_scc_ppackets to collections.field(pending, "packet_count")
                if not _mop_is_whole(mop_scc_ppackets) or mop_scc_ppackets < 0 or mop_scc_ppackets > OGG_MAX_SEGMENTS then
                    _mop_fail("stream pending packet count must be within the segment table limit")
                end
                set mop_scc_phas_segments to collections.field(pending, "has_segments")
                if mop_scc_phas_segments is not yes and mop_scc_phas_segments is not no then
                    _mop_fail("stream pending has_segments must be yes or no")
                end
                set mop_scc_plast_segment to collections.field(pending, "last_segment")
                if mop_scc_phas_segments is yes then
                    if not _mop_is_byte(mop_scc_plast_segment) then
                        _mop_fail("stream pending last_segment must be a byte when segments exist")
                    end
                else
                    if mop_scc_plast_segment is not nothing then
                        _mop_fail("stream pending last_segment must be nothing for an empty segment table")
                    end
                end
                // Re-authenticate the body cursor against its validated header
                // bytes. Every derived field must match a fresh parse of those
                // bytes (OggS capture, version, segment table, and header CRC),
                // and the remaining body CRC still runs to completion before
                // any page state is applied.
                set mop_scc_pheader to collections.field(pending, "header")
                if not is_list(mop_scc_pheader) then
                    _mop_fail("stream pending header must be a list of byte values")
                end
                _mop_validate_parse_bytes(mop_scc_pheader, OGG_MIN_HEADER_SIZE + OGG_MAX_SEGMENTS)
                if length(mop_scc_pheader) < OGG_MIN_HEADER_SIZE then
                    _mop_fail("stream pending header must contain a complete page header")
                end
                set mop_scc_phdr to _mopi_stream_header_at(mop_scc_pheader, 0, mop_scc_tbl)
                if mop_scc_phdr.ok is not yes then
                    _mop_fail("stream pending header is invalid")
                end
                if length(mop_scc_pheader) is not mop_scc_phdr.header_size then
                    _mop_fail("stream pending header must contain exactly one complete page header")
                end
                set mop_scc_pheader_crc to collections.field(pending, "header_crc")
                if not _mop_is_whole(mop_scc_pheader_crc) or mop_scc_pheader_crc < 0 or mop_scc_pheader_crc > 4294967295 then
                    _mop_fail("stream pending header_crc must be a 32-bit unsigned whole number")
                end
                if mop_scc_pheader_crc is not mop_scc_phdr.crc then
                    _mop_fail("stream pending body cursor header crc must match the validated header")
                end
                if mop_scc_pstored is not mop_scc_phdr.stored then
                    _mop_fail("stream pending body cursor stored checksum must match the validated header")
                end
                if mop_scc_prem > mop_scc_phdr.remaining then
                    _mop_fail("stream pending body cursor remaining count must match the validated header")
                end
                if mop_scc_ptotal is not mop_scc_phdr.total then
                    _mop_fail("stream pending body cursor total size must match the validated header")
                end
                if mop_scc_pserial is not mop_scc_phdr.serial then
                    _mop_fail("stream pending body cursor serial must match the validated header")
                end
                if mop_scc_psequence is not mop_scc_phdr.sequence then
                    _mop_fail("stream pending body cursor sequence must match the validated header")
                end
                if mop_scc_pgranule is not mop_scc_phdr.granule then
                    _mop_fail("stream pending body cursor granule must match the validated header")
                end
                if mop_scc_pbos is not mop_scc_phdr.bos or mop_scc_peos is not mop_scc_phdr.eos or mop_scc_pcontinued is not mop_scc_phdr.continued then
                    _mop_fail("stream pending body cursor flags must match the validated header")
                end
                if mop_scc_ppackets is not mop_scc_phdr.packet_count then
                    _mop_fail("stream pending body cursor packet count must match the validated header")
                end
                if mop_scc_phas_segments is not mop_scc_phdr.has_segments then
                    _mop_fail("stream pending body cursor segment count must match the validated header")
                end
                if mop_scc_phas_segments is yes then
                    if mop_scc_plast_segment is not mop_scc_phdr.last_segment then
                        _mop_fail("stream pending body cursor fields must match the validated header")
                    end
                end
                if mop_scc_pneed is not 0 and mop_scc_pneed is not mop_scc_phdr.total then
                    _mop_fail("stream pending need must match the total page size")
                end
                set mop_scc_pprefix to collections.field(pending, "body_prefix")
                if not is_list(mop_scc_pprefix) then
                    _mop_fail("stream pending body_prefix must be a list of byte values")
                end
                if length(mop_scc_pprefix) > OGG_MAX_PENDING_BYTES then
                    _mop_fail("stream pending body_prefix must be at most " + to_text(OGG_MAX_PENDING_BYTES) + " bytes")
                end
                set mop_scc_prefix_index to 0
                while mop_scc_prefix_index < length(mop_scc_pprefix)
                    if not _mop_is_byte(mop_scc_pprefix[mop_scc_prefix_index]) then
                        _mop_fail("stream pending body_prefix byte at index " + to_text(mop_scc_prefix_index) + " must be a whole number from 0 to 255")
                    end
                    set mop_scc_prefix_index to mop_scc_prefix_index + 1
                end
                set mop_scc_expected_prefix_len to mop_scc_phdr.remaining - math.floor(mop_scc_prem)
                if mop_scc_expected_prefix_len < 0 then
                    _mop_fail("stream pending body_prefix length must match the consumed body count")
                end
                set mop_scc_expected_sample_len to mop_scc_expected_prefix_len
                if mop_scc_expected_sample_len > OGG_MAX_PENDING_PREFIX_BYTES then
                    set mop_scc_expected_sample_len to OGG_MAX_PENDING_PREFIX_BYTES
                end
                if length(mop_scc_pprefix) is not mop_scc_expected_sample_len then
                    _mop_fail("stream pending body_prefix length must match the consumed body count")
                end
                // body_prefix retains only the bounded leading sample. Full
                // body progress is carried by body_crc and authenticated by
                // the pending seal, so resuming small continuation chunks is
                // linear in total body bytes rather than quadratic in cursor
                // length. Caller-supplied crc state still cannot forge a
                // completed page because completion compares the incremental
                // CRC against the header-authenticated stored checksum.
                if math.floor(mop_scc_pcrc) is not mop_scc_phdr.crc then
                    _mop_fail("stream pending body cursor crc must match the validated header crc")
                end
                set mop_scc_expected_pseal to _mopi_stream_pending_seal_value(state, pending)
                if _mopi_stream_seal_equal(mop_scc_expected_pseal, mop_scc_pseal) is not yes then
                    _mop_fail("stream pending provenance seal does not match its contents")
                end
                if mop_scc_pbodycrc is nothing then
                    _mop_fail("stream pending body cursor is missing body_crc")
                end
                set mop_scc_prefix to _mop_copy_list(mop_scc_pprefix)
                set mop_scc_active to yes
                set mop_scc_crc to mop_scc_phdr.crc
                set mop_scc_body_crc to math.floor(mop_scc_pbodycrc)
                set mop_scc_stored to mop_scc_phdr.stored
                set mop_scc_remaining to math.floor(mop_scc_prem)
                set mop_scc_total to mop_scc_phdr.total
                set mop_scc_serial to mop_scc_phdr.serial
                set mop_scc_sequence to mop_scc_phdr.sequence
                set mop_scc_granule to mop_scc_phdr.granule
                set mop_scc_bos to mop_scc_phdr.bos
                set mop_scc_eos to mop_scc_phdr.eos
                set mop_scc_continued to mop_scc_phdr.continued
                set mop_scc_packet_count to mop_scc_phdr.packet_count
                set mop_scc_last_segment to mop_scc_phdr.last_segment
                set mop_scc_has_segments to mop_scc_phdr.has_segments
                set mop_scc_header to _mop_copy_list(mop_scc_pheader)
                set mop_scc_header_crc to math.floor(mop_scc_pheader_crc)
                set mop_scc_buf to []
            else
                // Sealed compact pending form: bounded bytes of a partial
                // page header. The seal authenticates the exact buffered
                // bytes and required length, so legacy unsealed forms fail.
                set mop_scc_expected_pseal to _mopi_stream_pending_seal_value(state, pending)
                if _mopi_stream_seal_equal(mop_scc_expected_pseal, mop_scc_pseal) is not yes then
                    _mop_fail("stream pending provenance seal does not match its contents")
                end
                set mop_scc_buf to _mop_copy_list(mop_scc_pbuf)
            end
        else if is_list(pending) then
            _mop_fail("unsealed legacy pending list is not accepted by the authenticated stream API")
        else
            _mop_fail("stream pending must be a sealed record or nothing")
        end
        set mop_scc_pos to 0
        set mop_scc_state to state
        set mop_scc_phase to 0
        set mop_scc_src to mop_scc_buf
        set mop_scc_srclen to length(mop_scc_src)
        while yes
            if mop_scc_phase is 0 and mop_scc_pos >= mop_scc_srclen then
                set mop_scc_phase to 1
                set mop_scc_src to data
                set mop_scc_srclen to length(data)
                set mop_scc_pos to 0
            end
            if mop_scc_phase is 1 and mop_scc_pos >= mop_scc_srclen then
                if mop_scc_active is not yes or mop_scc_remaining > 0 then
                    if mop_scc_active is yes then
                        set mop_scc_pending to {
                            buf: [],
                            need: mop_scc_total,
                            owned: yes,
                            mode: "body",
                            header: _mop_copy_list(mop_scc_header),
                            header_crc: mop_scc_header_crc,
                            crc: mop_scc_header_crc,
                            body_crc: mop_scc_body_crc,
                            body_prefix: _mop_copy_list(mop_scc_prefix),
                            stored: mop_scc_stored,
                            remaining: mop_scc_remaining,
                            total: mop_scc_total,
                            serial: mop_scc_serial,
                            sequence: mop_scc_sequence,
                            granule: mop_scc_granule,
                            bos: mop_scc_bos,
                            eos: mop_scc_eos,
                            continued: mop_scc_continued,
                            packet_count: mop_scc_packet_count,
                            last_segment: mop_scc_last_segment,
                            has_segments: mop_scc_has_segments
                        }
                        give back {
                            ok: yes,
                            state: mop_scc_state,
                            pending: _mopi_stream_seal_pending(mop_scc_state, mop_scc_pending)
                        }
                    end
                    if length(mop_scc_hbuf) > 0 then
                        set mop_scc_hneed to OGG_MIN_HEADER_SIZE
                        if length(mop_scc_hbuf) >= OGG_MIN_HEADER_SIZE then
                            set mop_scc_hneed to OGG_MIN_HEADER_SIZE + mop_scc_hbuf[26]
                        end
                        set mop_scc_pending to {buf: mop_scc_hbuf, need: mop_scc_hneed, owned: yes}
                        give back {ok: yes, state: mop_scc_state, pending: _mopi_stream_seal_pending(mop_scc_state, mop_scc_pending)}
                    end
                    set mop_scc_pending to {buf: [], need: 0}
                    give back {ok: yes, state: mop_scc_state, pending: _mopi_stream_seal_pending(mop_scc_state, mop_scc_pending)}
                end
            end
            if mop_scc_active is yes then
                set mop_scc_avail to mop_scc_srclen - mop_scc_pos
                set mop_scc_take to mop_scc_remaining
                if mop_scc_avail < mop_scc_take then
                    set mop_scc_take to mop_scc_avail
                end
                if mop_scc_take > 0 then
                    // Advance only the newly consumed bytes: the incremental
                    // body CRC and bounded leading-prefix sample keep every
                    // continuation step O(chunk), independent of chunk size.
                    set mop_scc_take_end to mop_scc_pos + mop_scc_take
                    set mop_scc_body_crc to _mopi_crc_scan(mop_scc_body_crc, mop_scc_src, mop_scc_pos, mop_scc_take_end, mop_scc_tbl, -1, -1)
                    if length(mop_scc_prefix) < OGG_MAX_PENDING_PREFIX_BYTES then
                        set mop_scc_sample_to to OGG_MAX_PENDING_PREFIX_BYTES - length(mop_scc_prefix)
                        if mop_scc_take < mop_scc_sample_to then
                            set mop_scc_sample_to to mop_scc_take
                        end
                        set mop_scc_fill to 0
                        while mop_scc_fill < mop_scc_sample_to
                            append("mop_scc_prefix", mop_scc_src[mop_scc_pos + mop_scc_fill])
                            set mop_scc_fill to mop_scc_fill + 1
                        end
                    end
                    set mop_scc_pos to mop_scc_pos + mop_scc_take
                    set mop_scc_remaining to mop_scc_remaining - mop_scc_take
                end
                if mop_scc_remaining is 0 then
                    if mop_scc_stored is not mop_scc_body_crc then
                        give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                    end
                    set mop_scc_segs to []
                    if mop_scc_has_segments is yes then
                        set mop_scc_segs to [mop_scc_last_segment]
                    end
                    set mop_scc_page to {
                        serial: mop_scc_serial,
                        sequence: mop_scc_sequence,
                        granule_position: mop_scc_granule,
                        bos: mop_scc_bos,
                        eos: mop_scc_eos,
                        continued: mop_scc_continued,
                        segments: mop_scc_segs,
                        packet_count: mop_scc_packet_count,
                        total_size: mop_scc_total
                    }
                    set mop_scc_applied to _mopi_stream_apply(mop_scc_page, mop_scc_state, mop_scc_strict, yes)
                    if mop_scc_applied.ok is not yes then
                        give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                    end
                    set mop_scc_state to mop_scc_applied.state
                    set mop_scc_active to no
                    set mop_scc_remaining to 0
                    set mop_scc_crc to 0
                    set mop_scc_body_crc to 0
                    set mop_scc_stored to 0
                    set mop_scc_total to 0
                    set mop_scc_hbuf to []
                    set mop_scc_header to []
                    set mop_scc_header_crc to 0
                    set mop_scc_prefix to []
                end
            else
                set mop_scc_avail to mop_scc_srclen - mop_scc_pos
                if length(mop_scc_hbuf) is 0 then
                    if mop_scc_avail >= 4 then
                        if not _mop_capture_matches_at(mop_scc_src, mop_scc_pos, yes) then
                            give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                        end
                    end
                    if mop_scc_avail < OGG_MIN_HEADER_SIZE then
                        set mop_scc_fill to 0
                        while mop_scc_fill < mop_scc_avail
                            append("mop_scc_hbuf", mop_scc_src[mop_scc_pos])
                            set mop_scc_pos to mop_scc_pos + 1
                            set mop_scc_fill to mop_scc_fill + 1
                        end
                    else
                        set mop_scc_hsize to OGG_MIN_HEADER_SIZE + mop_scc_src[mop_scc_pos + 26]
                        if mop_scc_avail < mop_scc_hsize then
                            set mop_scc_fill to 0
                            while mop_scc_fill < mop_scc_avail
                                append("mop_scc_hbuf", mop_scc_src[mop_scc_pos])
                                set mop_scc_pos to mop_scc_pos + 1
                                set mop_scc_fill to mop_scc_fill + 1
                            end
                        else
                            set mop_scc_hdr to _mopi_stream_header_at(mop_scc_src, mop_scc_pos, mop_scc_tbl)
                            if mop_scc_hdr.ok is not yes then
                                give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                            end
                            if _mopi_stream_budget_accepts(mop_scc_state, mop_scc_hdr.total) is not yes then
                                give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                            end
                            set mop_scc_header to _mop_slice_internal(mop_scc_src, mop_scc_pos, mop_scc_pos + mop_scc_hdr.header_size)
                            set mop_scc_header_crc to mop_scc_hdr.crc
                            set mop_scc_prefix to []
                            set mop_scc_pos to mop_scc_pos + mop_scc_hdr.header_size
                            set mop_scc_active to yes
                            set mop_scc_crc to mop_scc_hdr.crc
                            set mop_scc_body_crc to mop_scc_hdr.crc
                            set mop_scc_stored to mop_scc_hdr.stored
                            set mop_scc_remaining to mop_scc_hdr.remaining
                            set mop_scc_total to mop_scc_hdr.total
                            set mop_scc_serial to mop_scc_hdr.serial
                            set mop_scc_sequence to mop_scc_hdr.sequence
                            set mop_scc_granule to mop_scc_hdr.granule
                            set mop_scc_bos to mop_scc_hdr.bos
                            set mop_scc_eos to mop_scc_hdr.eos
                            set mop_scc_continued to mop_scc_hdr.continued
                            set mop_scc_packet_count to mop_scc_hdr.packet_count
                            set mop_scc_last_segment to mop_scc_hdr.last_segment
                            set mop_scc_has_segments to mop_scc_hdr.has_segments
                            set mop_scc_hbuf to []
                        end
                    end
                else
                    if length(mop_scc_hbuf) >= 4 then
                        if not _mop_capture_matches_at(mop_scc_hbuf, 0, yes) then
                            give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                        end
                    end
                    set mop_scc_hneed to OGG_MIN_HEADER_SIZE
                    if length(mop_scc_hbuf) >= OGG_MIN_HEADER_SIZE then
                        set mop_scc_hneed to OGG_MIN_HEADER_SIZE + mop_scc_hbuf[26]
                    end
                    if length(mop_scc_hbuf) < mop_scc_hneed and mop_scc_avail > 0 then
                        set mop_scc_needbytes to mop_scc_hneed - length(mop_scc_hbuf)
                        set mop_scc_take to mop_scc_avail
                        if mop_scc_needbytes < mop_scc_take then
                            set mop_scc_take to mop_scc_needbytes
                        end
                        set mop_scc_fill to 0
                        while mop_scc_fill < mop_scc_take
                            append("mop_scc_hbuf", mop_scc_src[mop_scc_pos])
                            set mop_scc_pos to mop_scc_pos + 1
                            set mop_scc_fill to mop_scc_fill + 1
                        end
                    end
                    if length(mop_scc_hbuf) >= OGG_MIN_HEADER_SIZE then
                        set mop_scc_hneed to OGG_MIN_HEADER_SIZE + mop_scc_hbuf[26]
                    end
                    if length(mop_scc_hbuf) >= mop_scc_hneed then
                        set mop_scc_hdr to _mopi_stream_header_at(mop_scc_hbuf, 0, mop_scc_tbl)
                        if mop_scc_hdr.ok is not yes then
                            give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                        end
                        if _mopi_stream_budget_accepts(mop_scc_state, mop_scc_hdr.total) is not yes then
                            give back {ok: no, state: mop_scc_state, pending: {buf: [], need: 0}}
                        end
                        set mop_scc_header to _mop_slice_internal(mop_scc_hbuf, 0, mop_scc_hdr.header_size)
                        set mop_scc_header_crc to mop_scc_hdr.crc
                        set mop_scc_prefix to []
                        set mop_scc_active to yes
                        set mop_scc_crc to mop_scc_hdr.crc
                        set mop_scc_body_crc to mop_scc_hdr.crc
                        set mop_scc_stored to mop_scc_hdr.stored
                        set mop_scc_remaining to mop_scc_hdr.remaining
                        set mop_scc_total to mop_scc_hdr.total
                        set mop_scc_serial to mop_scc_hdr.serial
                        set mop_scc_sequence to mop_scc_hdr.sequence
                        set mop_scc_granule to mop_scc_hdr.granule
                        set mop_scc_bos to mop_scc_hdr.bos
                        set mop_scc_eos to mop_scc_hdr.eos
                        set mop_scc_continued to mop_scc_hdr.continued
                        set mop_scc_packet_count to mop_scc_hdr.packet_count
                        set mop_scc_last_segment to mop_scc_hdr.last_segment
                        set mop_scc_has_segments to mop_scc_hdr.has_segments
                        set mop_scc_hbuf to []
                    end
                end
            end
        end
        set mop_scc_pending to {buf: [], need: 0}
        give back {ok: yes, state: mop_scc_state, pending: _mopi_stream_seal_pending(mop_scc_state, mop_scc_pending)}
    end

    to validate_stream_chunks(chunks, options)
        if not is_list(chunks) then
            _mop_fail("stream chunks must be a list of page byte buffers")
        end
        set mop_vsc_require_eos to _mop_stream_option_require_eos(options)
        set mop_vsc_strict to _mop_stream_option_strict_granule(options)
        if length(chunks) is 0 or length(chunks) > OGG_MAX_CRC_CHUNKS then
            // Empty and over-cardinality chunk lists return no before element
            // inspection in O(1), even if entries are malformed. Within the
            // cardinality cap, the cheap byte-budget pass below surfaces
            // malformed elements before byte-budget short-circuits.
            give back no
        end
        // Cheap budget pass mirroring validate_crc_chunks: surface malformed
        // chunk types or byte elements up to and including the first byte
        // overflow before any budget short-circuit can hide them.
        set mop_vsc_scan_total to 0
        set mop_vsc_scanned to 0
        for each mop_vsc_chunk in chunks
            set mop_vsc_scanned to mop_vsc_scanned + 1
            if is_list(mop_vsc_chunk) then
                if length(mop_vsc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vsc_scan_total then
                    _mop_validate_crc_chunks_bytes(chunks, mop_vsc_scanned)
                    give back no
                end
                set mop_vsc_scan_total to mop_vsc_scan_total + length(mop_vsc_chunk)
            else if is_text(mop_vsc_chunk) then
                if length(mop_vsc_chunk) > OGG_MAX_CRC_STREAM_BYTES - mop_vsc_scan_total then
                    _mop_validate_crc_chunks_bytes(chunks, mop_vsc_scanned)
                    give back no
                end
                set mop_vsc_scan_text to _mop_text_utf8_len_capped(mop_vsc_chunk, OGG_MAX_CRC_STREAM_BYTES - mop_vsc_scan_total)
                if mop_vsc_scan_text < 0 then
                    _mop_validate_crc_chunks_bytes(chunks, mop_vsc_scanned)
                    give back no
                end
                set mop_vsc_scan_total to mop_vsc_scan_total + mop_vsc_scan_text
            else
                _mop_fail("Ogg stream must be text or a list of byte values")
            end
        end
        set mop_vsc_tables to nothing
        set mop_vsc_state to {serials: [], last: collections.defaultdict(nothing), bytes: 0, pages: 0}
        // Keep the in-progress page bytes in this function's own local
        // variables. Passing a growing buffer back through helper calls on
        // every chunk copies it (Redblue list assignment copies), which makes
        // one-byte fragmentation of a maximum page quadratic. All stream
        // helpers remain module-private closures.
        set mop_vsc_buf to []
        set mop_vsc_need to 0
        set mop_vsc_total to 0
        for each mop_vsc_chunk in chunks
            set mop_vsc_conv to _mop_try_stream_bytes(mop_vsc_chunk)
            if mop_vsc_conv.ok is no then
                if mop_vsc_conv.error_code is "bad_type" or mop_vsc_conv.error_code is "bad_encoding" then
                    _mop_fail(mop_vsc_conv.error)
                end
                give back no
            end
            set mop_vsc_total to mop_vsc_total + length(mop_vsc_conv.data)
            if mop_vsc_total > OGG_MAX_CRC_STREAM_BYTES then
                give back no
            end
            set mop_vsc_data to mop_vsc_conv.data
            set mop_vsc_pos to 0
            set mop_vsc_done to no
            while mop_vsc_done is no
                if length(mop_vsc_buf) > 0 then
                    if mop_vsc_need > 0 and length(mop_vsc_buf) < mop_vsc_need then
                        set mop_vsc_take to mop_vsc_need - length(mop_vsc_buf)
                        if length(mop_vsc_data) - mop_vsc_pos < mop_vsc_take then
                            set mop_vsc_take to length(mop_vsc_data) - mop_vsc_pos
                        end
                        set mop_vsc_fill to 0
                        while mop_vsc_fill < mop_vsc_take
                            append("mop_vsc_buf", mop_vsc_data[mop_vsc_pos])
                            set mop_vsc_pos to mop_vsc_pos + 1
                            set mop_vsc_fill to mop_vsc_fill + 1
                        end
                        if length(mop_vsc_buf) < mop_vsc_need then
                            set mop_vsc_done to yes
                        end
                    else
                        set mop_vsc_layout to _mop_stream_layout_at(mop_vsc_buf, 0)
                        if mop_vsc_layout.ok is not yes then
                            give back no
                        end
                        if mop_vsc_layout.complete is no then
                            set mop_vsc_need to mop_vsc_layout.target
                        else
                            if mop_vsc_tables is nothing then
                                set mop_vsc_tables to _mopi_crc_canonical()
                            end
                            set mop_vsc_page to _mopi_parse_at_trusted(mop_vsc_buf, 0, yes, mop_vsc_tables)
                            if mop_vsc_page.ok is not yes then
                                give back no
                            end
                            set mop_vsc_applied to _mopi_stream_apply(mop_vsc_page, mop_vsc_state, mop_vsc_strict, no)
                            if mop_vsc_applied.ok is not yes then
                                give back no
                            end
                            set mop_vsc_state to mop_vsc_applied.state
                            if length(mop_vsc_buf) > mop_vsc_page.next then
                                set mop_vsc_buf to _mop_slice_internal(mop_vsc_buf, mop_vsc_page.next, length(mop_vsc_buf))
                            else
                                set mop_vsc_buf to []
                            end
                            set mop_vsc_need to 0
                        end
                    end
                else if mop_vsc_pos >= length(mop_vsc_data) then
                    set mop_vsc_done to yes
                else
                    set mop_vsc_layout to _mop_stream_layout_at(mop_vsc_data, mop_vsc_pos)
                    if mop_vsc_layout.ok is not yes then
                        give back no
                    end
                    if mop_vsc_layout.complete is no then
                        set mop_vsc_need to mop_vsc_layout.target
                        while mop_vsc_pos < length(mop_vsc_data)
                            append("mop_vsc_buf", mop_vsc_data[mop_vsc_pos])
                            set mop_vsc_pos to mop_vsc_pos + 1
                        end
                        if length(mop_vsc_buf) < mop_vsc_need then
                            set mop_vsc_done to yes
                        end
                    else
                        if mop_vsc_tables is nothing then
                            set mop_vsc_tables to _mopi_crc_canonical()
                        end
                        set mop_vsc_page to _mopi_parse_at_trusted(mop_vsc_data, mop_vsc_pos, yes, mop_vsc_tables)
                        if mop_vsc_page.ok is not yes then
                            give back no
                        end
                        set mop_vsc_applied to _mopi_stream_apply(mop_vsc_page, mop_vsc_state, mop_vsc_strict, no)
                        if mop_vsc_applied.ok is not yes then
                            give back no
                        end
                        set mop_vsc_state to mop_vsc_applied.state
                        set mop_vsc_pos to mop_vsc_page.next
                    end
                end
            end
        end
        if mop_vsc_total is 0 then
            give back no
        end
        if length(mop_vsc_buf) > 0 then
            give back no
        end
        if mop_vsc_require_eos is yes then
            for each mop_vsc_serial in mop_vsc_state.serials
                set mop_vsc_entry to collections.get(mop_vsc_state.last, mop_vsc_serial).value
                if mop_vsc_entry.ended is not yes then
                    give back no
                end
            end
        end
        give back yes
    end

    to validate_stream(value, options)
        set mop_vs_req_eos to _mop_stream_option_require_eos(options)
        set mop_vs_strict to _mop_stream_option_strict_granule(options)
        if is_text(value) then
            set mop_vs_conv to _mop_try_stream_bytes(value)
            if mop_vs_conv.ok is no then
                if mop_vs_conv.error_code is "bad_type" or mop_vs_conv.error_code is "bad_encoding" then
                    _mop_fail(mop_vs_conv.error)
                end
                give back no
            end
            set mop_vs_tables to nothing
            set mop_vs_state to {serials: [], last: collections.defaultdict(nothing), bytes: 0, pages: 0}
            set mop_vs_checked to _mop_stream_check_bytes(mop_vs_conv.data, mop_vs_tables, mop_vs_state, mop_vs_req_eos, mop_vs_strict)
            if mop_vs_checked.ok is yes then
                give back yes
            end
            give back no
        end
        if not is_list(value) then
            _mop_fail("stream must be text or a list of byte values or page buffers")
        end
        if length(value) is 0 then
            give back no
        end
        if is_list(value[0]) or is_text(value[0]) then
            give back validate_stream_chunks(value, options)
        end
        set mop_vs_conv to _mop_try_stream_bytes(value)
        if mop_vs_conv.ok is no then
            if mop_vs_conv.error_code is "bad_type" or mop_vs_conv.error_code is "bad_encoding" then
                _mop_fail(mop_vs_conv.error)
            end
            give back no
        end
        set mop_vs_tables to nothing
        set mop_vs_state to {serials: [], last: collections.defaultdict(nothing), bytes: 0, pages: 0}
        set mop_vs_checked to _mop_stream_check_bytes(mop_vs_conv.data, mop_vs_tables, mop_vs_state, mop_vs_req_eos, mop_vs_strict)
        if mop_vs_checked.ok is yes then
            give back yes
        end
        give back no
    end

    to validate_stream_invariants(value, options)
        give back validate_stream(value, options)
    end

    to validate_page_stream(value, options)
        give back validate_stream(value, options)
    end

    to stream_state_init()
        // Start a bounded incremental stream validation sequence. The state
        // returned by each step is authenticated with a process-local keyed
        // seal, so callers can only advance their own canonical state.
        give back {serials: [], last: collections.defaultdict(nothing), bytes: 0, pages: 0}
    end

    to stream_state_step(state, chunk, pending, options)
        // Public, bounded counterpart to the internal cursor engine. Accepts
        // one text or byte-buffer chunk and returns {ok, state, pending}.
        // Malformed argument shapes and malformed UTF-8 text raise Runtime;
        // valid over-budget chunks, malformed stream byte sequences, CRC
        // failures, and stream invariant violations return ok: no while
        // preserving state and pending.
        _mop_stream_option_require_eos(options)
        set mop_sss_strict to _mop_stream_option_strict_granule(options)
        if not is_record(state) then
            _mop_fail("stream state must be a record")
        end
        _mopi_stream_state_check(state)
        set mop_sss_conv to _mop_try_stream_bytes(chunk)
        if mop_sss_conv.ok is no then
            if mop_sss_conv.error_code is "bad_type" or mop_sss_conv.error_code is "bad_encoding" then
                _mop_fail(mop_sss_conv.error)
            end
            give back {ok: no, state: state, pending: pending}
        end
        set mop_sss_checked to _mop_stream_check_chunk(mop_sss_conv.data, nothing, state, pending, mop_sss_strict)
        if mop_sss_checked.ok is not yes then
            // Failed chunks must be side-effect free: discard any pages that
            // may have advanced internally before the bad page was reached.
            give back {ok: no, state: state, pending: pending}
        end
        give back {ok: yes, state: mop_sss_checked.state, pending: mop_sss_checked.pending}
    end

    to stream_state_finish(state, pending, options)
        // Finish a public incremental stream sequence: pending bytes must be
        // empty, at least one page must have been accepted, and by default
        // every tracked serial must have reached eos.
        set mop_ssf_req_eos to _mop_stream_option_require_eos(options)
        _mop_stream_option_strict_granule(options)
        if not is_record(state) then
            _mop_fail("stream state must be a record")
        end
        _mopi_stream_state_check(state)
        if pending is not nothing then
            if is_list(pending) then
                _mop_fail("unsealed legacy pending list is not accepted by the authenticated stream API")
            else if is_record(pending) then
                set mop_ssf_pkeys to keys(pending)
                if not ("buf" is in mop_ssf_pkeys) or not ("need" is in mop_ssf_pkeys) then
                    _mop_fail("stream pending record must contain buf and need fields")
                end
                if not ("seal" is in mop_ssf_pkeys) then
                    _mop_fail("stream pending record must carry a valid provenance seal")
                end
                set mop_ssf_pseal to collections.field(pending, "seal")
                if _mopi_stream_seal_format_ok(mop_ssf_pseal) is not yes then
                    _mop_fail("stream pending provenance seal is invalid")
                end
                set mop_ssf_pbuf to collections.field(pending, "buf")
                if not is_list(mop_ssf_pbuf) then
                    _mop_fail("stream pending buf must be a list of byte values")
                end
                _mop_validate_parse_bytes(mop_ssf_pbuf, OGG_MAX_PENDING_BYTES)
                set mop_ssf_pneed to collections.field(pending, "need")
                if not _mop_is_whole(mop_ssf_pneed) or mop_ssf_pneed < 0 or mop_ssf_pneed > OGG_MAX_CRC_BYTES then
                    _mop_fail("stream pending need must be a whole number within the maximum page size")
                end
                if "mode" is in mop_ssf_pkeys then
                    if collections.field(pending, "mode") is not "body" then
                        _mop_fail("stream pending mode is invalid")
                    end
                    // Body cursors carry additional sealed fields; verify the
                    // seal before reporting an unfinished cursor.
                    set mop_ssf_has_mode to yes
                else
                    set mop_ssf_has_mode to no
                end
                if mop_ssf_has_mode is no then
                    set mop_ssf_expected_pseal to _mopi_stream_pending_seal_value(state, pending)
                    if _mopi_stream_seal_equal(mop_ssf_expected_pseal, mop_ssf_pseal) is not yes then
                        _mop_fail("stream pending provenance seal does not match its contents")
                    end
                else
                    // Validate body cursor shape through the same sealed
                    // parser before deciding it is unfinished.
                    set mop_ssf_checked to _mop_stream_check_chunk([], nothing, state, pending, no)
                    if mop_ssf_checked.ok is not yes then
                        give back no
                    end
                    give back no
                end
                if length(mop_ssf_pbuf) > 0 or mop_ssf_pneed > 0 then
                    give back no
                end
            else
                _mop_fail("stream pending must be a sealed record or nothing")
            end
        end
        if length(state.serials) is 0 then
            give back no
        end
        if mop_ssf_req_eos is yes then
            for each mop_ssf_serial in state.serials
                set mop_ssf_entry to collections.get(state.last, mop_ssf_serial).value
                if mop_ssf_entry.ended is not yes then
                    give back no
                end
            end
        end
        give back yes
    end

    export is_ogg_page, compute_crc32, validate_crc, validate_crc_chunks, validate_single_page
    export validate_stream, validate_stream_chunks, validate_stream_invariants, validate_page_stream
    export stream_state_init, stream_state_step, stream_state_finish
    export stream_seal_uuid_samples_valid
    export lacing_segments, page_lacing
    export parse_page_header, parse_page, build_page
    // Only the documented public API is exported. Every internal helper is a
    // private closure/state variable and is intentionally unreachable through
    // the module namespace.
end
