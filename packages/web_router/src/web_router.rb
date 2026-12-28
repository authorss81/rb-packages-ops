// web_router - a pure Redblue HTTP route matcher.
//
// Routes are registered with new_router and add_route. A route pattern is a
// slash separated path whose segments may be static text, named parameters
// (:id), optional trailing parameters (:id?) or a trailing catch-all (*path).
// match_route returns a result record describing the winning route, the
// captured parameters, the status (200, 404 or 405) and the allowed methods.
//
// The implementation is deliberately value oriented: a router is an ordinary
// record created by new_router, and add_route returns the updated router. A
// small module level registry keeps the latest router value for each router id
// so that callers that ignore the returned record still observe later updates.
// Long-lived processes can prune that registry with release_router (or its
// forget_router alias); a released handle then behaves as a stable snapshot.
//
// Semantics are modeled on the well-tested Express/path-to-regexp router
// (MIT), Go net/http ServeMux and chi (MIT), and the route matching described
// by RFC 9110 (HTTP Semantics). The implementation is original pure Redblue
// and performs no host calls.
module web_router
    constant WR_NUL to bytes.text([0])
    constant WR_REPLACEMENT to bytes.text([239, 191, 189])
    constant WR_KNOWN_METHODS to ["GET", "HEAD", "POST", "PUT", "DELETE", "CONNECT", "OPTIONS", "TRACE", "PATCH", "PROPFIND", "PROPPATCH", "MKCOL", "COPY", "MOVE", "LOCK", "UNLOCK", "PURGE"]
    constant WR_INDEX_BUCKETS to 65536
    constant WR_DEEP_COPY_MAX_NODES to 100000
    constant WR_DEEP_COPY_MAX_DEPTH to 64
    constant WR_DEFAULT_MAX_PATTERN_LENGTH to 262144
    constant WR_DEFAULT_MAX_PATH_LENGTH to 262144
    constant WR_DEFAULT_MAX_SEGMENTS to 1024
    constant WR_DEFAULT_MAX_PARAMS to 256
    constant WR_DEFAULT_MAX_ROUTES to 4096
    constant WR_DEFAULT_MAX_TOTAL_SEGMENTS to 65536
    constant WR_DEFAULT_MAX_METHODS to 256
    constant WR_DEFAULT_MAX_METHOD_LENGTH to 262144
    constant WR_MAX_PATTERN_LENGTH to 1048576
    constant WR_MAX_PATH_LENGTH to 1048576
    constant WR_MAX_SEGMENTS to 16384
    constant WR_MAX_PARAMS to 4096
    constant WR_MAX_ROUTES to 65536
    constant WR_MAX_TOTAL_SEGMENTS to 1048576
    constant WR_MAX_METHODS to 4096
    constant WR_MAX_METHOD_LENGTH to 1048576
    constant WR_MAX_ACTIVE_ROUTERS to 4096
    constant WR_MAX_RELEASED_SNAPSHOTS to 4160
    constant WR_MAX_DERIVED_PER_ORIGIN to 2048
    constant WR_MAX_DERIVED_SNAPSHOTS to 4096
    constant WR_MATCH_MAX_TRIE_NODES to 65536
    constant WR_MATCH_MAX_CANDIDATES to 65536
    constant WR_MATCH_MAX_SEGMENT_STEPS to 65536
    constant WR_MAX_DECODE_PASSES to 64
    constant WR_MAX_CAPABILITY_BYTES to 128
    constant WR_DEEP_COPY_MAX_SCALAR_BYTES to 65536
    constant WR_DEEP_COPY_MAX_TOTAL_SCALAR_BYTES to 1048576
    constant WR_ROUTE_VERIFY_FINGERPRINT_MAX to 128

    set _wr_states to {buckets: [[], [], [], [], [], [], [], []], count: 0, max_buckets: WR_INDEX_BUCKETS, jump: 512}
    set _wr_id_states to {buckets: [[], [], [], [], [], [], [], []], count: 0, max_buckets: WR_INDEX_BUCKETS, jump: 512}
    set _wr_snapshots to {buckets: [[], [], [], [], [], [], [], []], count: 0, max_buckets: WR_INDEX_BUCKETS, jump: 512}
    set _wr_snapshot_roots to []
    set _wr_snapshot_roots_head to 0
    set _wr_snapshot_derived_queues to []
    set _wr_snapshot_derived_count to 0
    set _wr_released_ids to []
    set _wr_next_id to 1
    set _wr_next_order to 1
    set _wr_next_serial to 1
    // uuid.generate() is the runtime's CSPRNG-backed v4 UUID source. Four
    // independent UUIDs are stretched through SHA-256 and kept in this module
    // private variable; internal helpers are not exported.
    set _wr_secret to hash.sha256("web_router:capability:v2:" + uuid.generate() + ":" + uuid.generate() + ":" + uuid.generate() + ":" + uuid.generate())
    set _wr_secret_probe to hex.decode(_wr_secret)
    set _wr_hash_seed_a to _wr_secret_probe[0] * 16777216 + _wr_secret_probe[1] * 65536 + _wr_secret_probe[2] * 256 + _wr_secret_probe[3]
    set _wr_hash_seed_b to _wr_secret_probe[8] * 16777216 + _wr_secret_probe[9] * 65536 + _wr_secret_probe[10] * 256 + _wr_secret_probe[11]
    set _wr_hmac_ipad to nothing
    set _wr_hmac_opad to nothing

    to _wr_fail(reason)
        assert(no, "web_router: " + reason)
        give back nothing
    end

    to _wr_xor_byte(first, second)
        set wr_xb_a to first
        set wr_xb_b to second
        set wr_xb_result to 0
        set wr_xb_bit to 1
        while wr_xb_bit <= 128
            set wr_xb_abit to wr_xb_a % 2
            set wr_xb_bbit to wr_xb_b % 2
            if wr_xb_abit is not wr_xb_bbit then
                set wr_xb_result to wr_xb_result + wr_xb_bit
            end
            set wr_xb_a to math.floor(wr_xb_a / 2)
            set wr_xb_b to math.floor(wr_xb_b / 2)
            set wr_xb_bit to wr_xb_bit * 2
        end
        give back wr_xb_result
    end

    to _wr_hmac_sha256(key_text, message_text)
        // The module capability key is fixed for the process lifetime, so its
        // padded key blocks are computed once and reused by every mint or
        // verify operation instead of running 128 per-bit XOR loops per call.
        if key_text is _wr_secret and _wr_hmac_ipad is not nothing then
            set wr_hm_ipad to _wr_hmac_ipad
            set wr_hm_opad to _wr_hmac_opad
        else
            set wr_hm_key to bytes.from_text(key_text)
            if length(wr_hm_key) > 64 then
                set wr_hm_key to hex.decode(hash.sha256(key_text))
            end
            set wr_hm_ipad to []
            set wr_hm_opad to []
            set wr_hm_index to 0
            while wr_hm_index < 64
                set wr_hm_key_byte to 0
                if wr_hm_index < length(wr_hm_key) then
                    set wr_hm_key_byte to wr_hm_key[wr_hm_index]
                end
                set wr_hm_ipad to push(wr_hm_ipad, _wr_xor_byte(wr_hm_key_byte, 54))
                set wr_hm_opad to push(wr_hm_opad, _wr_xor_byte(wr_hm_key_byte, 92))
                set wr_hm_index to wr_hm_index + 1
            end
            if key_text is _wr_secret then
                set _wr_hmac_ipad to wr_hm_ipad
                set _wr_hmac_opad to wr_hm_opad
            end
        end
        set wr_hm_inner_bytes to []
        for each wr_hm_byte in wr_hm_ipad
            set wr_hm_inner_bytes to push(wr_hm_inner_bytes, wr_hm_byte)
        end
        for each wr_hm_byte in bytes.from_text(message_text)
            set wr_hm_inner_bytes to push(wr_hm_inner_bytes, wr_hm_byte)
        end
        set wr_hm_inner_hex to hash.sha256(wr_hm_inner_bytes)
        set wr_hm_outer_bytes to []
        for each wr_hm_byte in wr_hm_opad
            set wr_hm_outer_bytes to push(wr_hm_outer_bytes, wr_hm_byte)
        end
        for each wr_hm_byte in hex.decode(wr_hm_inner_hex)
            set wr_hm_outer_bytes to push(wr_hm_outer_bytes, wr_hm_byte)
        end
        give back hash.sha256(wr_hm_outer_bytes)
    end

    to _wr_constant_time_equal(first, second)
        if not is_text(first) or not is_text(second) then
            give back no
        end
        // Capability MACs are fixed-length SHA-256 hex digests. Validate the
        // expected fixed length before conversion and then compare every byte
        // without a data-dependent branch or early return.
        if length(first) is not 64 or length(second) is not 64 then
            give back no
        end
        set wr_cte_a to bytes.from_text(first)
        set wr_cte_b to bytes.from_text(second)
        if length(wr_cte_a) is not 64 or length(wr_cte_b) is not 64 then
            give back no
        end
        set wr_cte_diff to 0
        set wr_cte_index to 0
        while wr_cte_index < 64
            set wr_cte_delta to wr_cte_a[wr_cte_index] - wr_cte_b[wr_cte_index]
            set wr_cte_diff to wr_cte_diff + wr_cte_delta * wr_cte_delta
            set wr_cte_index to wr_cte_index + 1
        end
        give back wr_cte_diff is 0
    end

    to _wr_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end

    to _wr_is_positive_integer(value)
        if not _wr_is_finite_number(value) then
            give back no
        end
        if value < 1 then
            give back no
        end
        set wr_ipi_floor to 0
        try
            set wr_ipi_floor to math.floor(value)
        catch wr_ipi_problem
            give back no
        end
        if wr_ipi_floor is not value then
            give back no
        end
        give back yes
    end

    to _wr_limit_maximum(key)
        if key is "max_pattern_length" then
            give back WR_MAX_PATTERN_LENGTH
        end
        if key is "max_path_length" then
            give back WR_MAX_PATH_LENGTH
        end
        if key is "max_segments" then
            give back WR_MAX_SEGMENTS
        end
        if key is "max_params" then
            give back WR_MAX_PARAMS
        end
        if key is "max_routes" then
            give back WR_MAX_ROUTES
        end
        if key is "max_total_segments" then
            give back WR_MAX_TOTAL_SEGMENTS
        end
        if key is "max_methods" then
            give back WR_MAX_METHODS
        end
        if key is "max_method_length" then
            give back WR_MAX_METHOD_LENGTH
        end
        give back 0
    end

    to _wr_limit_value(options, key, fallback, maximum)
        set wr_lv_value to _wr_option(options, key, fallback)
        if not _wr_is_finite_number(wr_lv_value) then
            _wr_fail(key + " must be a positive finite integer limit")
        end
        if wr_lv_value < 1 or wr_lv_value > maximum then
            _wr_fail(key + " must be between 1 and " + to_text(maximum))
        end
        if not _wr_is_positive_integer(wr_lv_value) then
            _wr_fail(key + " must be a positive integer limit")
        end
        give back math.floor(wr_lv_value)
    end

    to _wr_limit_alias_value(options, key, aliases, fallback, maximum)
        if is_record(options) and key is in keys(options) then
            give back _wr_limit_value(options, key, fallback, maximum)
        end
        if is_record(options) then
            for each wr_lav_alias in aliases
                if wr_lav_alias is in keys(options) then
                    set wr_lav_value to collections.field(options, wr_lav_alias)
                    if not _wr_is_finite_number(wr_lav_value) then
                        _wr_fail(key + " must be a positive finite integer limit")
                    end
                    if wr_lav_value < 1 or wr_lav_value > maximum then
                        _wr_fail(key + " must be between 1 and " + to_text(maximum))
                    end
                    if not _wr_is_positive_integer(wr_lav_value) then
                        _wr_fail(key + " must be a positive integer limit")
                    end
                    give back math.floor(wr_lav_value)
                end
            end
        end
        give back _wr_limit_value(options, key, fallback, maximum)
    end

    to _wr_control_sequence_length(byte_list, index)
        set wr_csl_total to length(byte_list)
        set wr_csl_first to byte_list[index]
        if wr_csl_first >= 194 and wr_csl_first <= 223 then
            if index + 1 < wr_csl_total then
                set wr_csl_second to byte_list[index + 1]
                if wr_csl_first is 194 then
                    if wr_csl_second >= 128 and wr_csl_second <= 159 then
                        give back 2
                    end
                    if wr_csl_second is 173 then
                        give back 2
                    end
                else if wr_csl_first is 205 then
                    if wr_csl_second is 143 then
                        give back 2
                    end
                else if wr_csl_first is 216 then
                    if wr_csl_second >= 128 and wr_csl_second <= 133 then
                        give back 2
                    end
                    if wr_csl_second is 156 then
                        give back 2
                    end
                else if wr_csl_first is 219 then
                    if wr_csl_second is 157 then
                        give back 2
                    end
                else if wr_csl_first is 220 then
                    if wr_csl_second is 143 then
                        give back 2
                    end
                end
            end
            give back 0
        end
        if wr_csl_first >= 224 and wr_csl_first <= 239 then
            if index + 2 < wr_csl_total then
                set wr_csl_second to byte_list[index + 1]
                set wr_csl_third to byte_list[index + 2]
                if wr_csl_first is 224 then
                    if wr_csl_second is 162 then
                        if wr_csl_third is 144 or wr_csl_third is 145 then
                            give back 3
                        end
                    end
                    if wr_csl_second is 163 and wr_csl_third is 162 then
                        give back 3
                    end
                else if wr_csl_first is 225 then
                    if wr_csl_second is 160 then
                        if wr_csl_third >= 139 and wr_csl_third <= 143 then
                            give back 3
                        end
                    end
                else if wr_csl_first is 226 then
                    if wr_csl_second is 128 then
                        if wr_csl_third >= 139 and wr_csl_third <= 143 then
                            give back 3
                        end
                        if wr_csl_third >= 168 and wr_csl_third <= 174 then
                            give back 3
                        end
                    end
                    if wr_csl_second is 129 then
                        if wr_csl_third >= 160 and wr_csl_third <= 175 then
                            give back 3
                        end
                    end
                else if wr_csl_first is 239 then
                    if wr_csl_second is 184 then
                        if wr_csl_third >= 128 and wr_csl_third <= 143 then
                            give back 3
                        end
                    end
                    if wr_csl_second is 187 and wr_csl_third is 191 then
                        give back 3
                    end
                    if wr_csl_second is 191 then
                        if wr_csl_third >= 185 and wr_csl_third <= 187 then
                            give back 3
                        end
                    end
                end
            end
            give back 0
        end
        if wr_csl_first >= 240 and wr_csl_first <= 244 then
            if index + 3 < wr_csl_total then
                set wr_csl_second to byte_list[index + 1]
                set wr_csl_third to byte_list[index + 2]
                set wr_csl_fourth to byte_list[index + 3]
                if wr_csl_first is 240 then
                    if wr_csl_second is 145 then
                        if wr_csl_third is 130 and wr_csl_fourth is 189 then
                            give back 4
                        end
                        if wr_csl_third is 131 and wr_csl_fourth is 141 then
                            give back 4
                        end
                    end
                    if wr_csl_second is 147 and wr_csl_third is 144 then
                        if wr_csl_fourth >= 176 and wr_csl_fourth <= 191 then
                            give back 4
                        end
                    end
                    if wr_csl_second is 147 and wr_csl_third is 145 then
                        if wr_csl_fourth >= 128 and wr_csl_fourth <= 159 then
                            give back 4
                        end
                    end
                    if wr_csl_second is 155 and wr_csl_third is 178 then
                        if wr_csl_fourth >= 160 and wr_csl_fourth <= 163 then
                            give back 4
                        end
                    end
                    if wr_csl_second is 157 and wr_csl_third is 133 then
                        if wr_csl_fourth >= 179 and wr_csl_fourth <= 186 then
                            give back 4
                        end
                    end
                else if wr_csl_first is 243 then
                    if wr_csl_second is 160 then
                        if wr_csl_third is 128 or wr_csl_third is 129 then
                            if wr_csl_fourth >= 128 and wr_csl_fourth <= 191 then
                                give back 4
                            end
                        end
                        if wr_csl_third is 132 or wr_csl_third is 133 or wr_csl_third is 134 then
                            if wr_csl_fourth >= 128 and wr_csl_fourth <= 191 then
                                give back 4
                            end
                        end
                        if wr_csl_third is 135 then
                            if wr_csl_fourth >= 128 and wr_csl_fourth <= 175 then
                                give back 4
                            end
                        end
                    end
                end
            end
            give back 0
        end
        give back 0
    end

    to _wr_has_control_byte(value)
        set wr_hcb_bytes to bytes.from_text(value)
        set wr_hcb_total to length(wr_hcb_bytes)
        set wr_hcb_index to 0
        while wr_hcb_index < wr_hcb_total
            set wr_hcb_byte to wr_hcb_bytes[wr_hcb_index]
            if wr_hcb_byte < 32 then
                give back yes
            end
            if wr_hcb_byte is 127 then
                give back yes
            end
            if wr_hcb_byte >= 194 then
                if _wr_control_sequence_length(wr_hcb_bytes, wr_hcb_index) > 0 then
                    give back yes
                end
            end
            set wr_hcb_index to wr_hcb_index + 1
        end
        give back no
    end

    to _wr_require_text(value, label)
        if not is_text(value) then
            _wr_fail(label + " must be text")
        end
        if text.contains(value, WR_NUL) then
            _wr_fail(label + " must not contain a NUL character")
        end
        if _wr_has_unicode_space(value) then
            _wr_fail(label + " must not contain Unicode whitespace")
        end
        if _wr_has_control_byte(value) then
            _wr_fail(label + " must not contain control or Unicode format characters")
        end
        give back value
    end

    to _wr_has_raw_space_or_backslash(value)
        set wr_hrsb_bytes to bytes.from_text(value)
        set wr_hrsb_index to 0
        while wr_hrsb_index < length(wr_hrsb_bytes)
            set wr_hrsb_byte to wr_hrsb_bytes[wr_hrsb_index]
            if wr_hrsb_byte is 32 or wr_hrsb_byte is 92 then
                give back yes
            end
            set wr_hrsb_index to wr_hrsb_index + 1
        end
        give back no
    end

    to _wr_trim_ascii_sp(value)
        set wr_tas_bytes to bytes.from_text(value)
        set wr_tas_total to length(wr_tas_bytes)
        set wr_tas_start to 0
        while wr_tas_start < wr_tas_total
            if wr_tas_bytes[wr_tas_start] is not 32 then
                break
            end
            set wr_tas_start to wr_tas_start + 1
        end
        set wr_tas_end to wr_tas_total
        while wr_tas_end > wr_tas_start
            if wr_tas_bytes[wr_tas_end - 1] is not 32 then
                break
            end
            set wr_tas_end to wr_tas_end - 1
        end
        if wr_tas_start is 0 and wr_tas_end is wr_tas_total then
            give back value
        end
        set wr_tas_output to []
        set wr_tas_index to wr_tas_start
        while wr_tas_index < wr_tas_end
            append("wr_tas_output", wr_tas_bytes[wr_tas_index])
            set wr_tas_index to wr_tas_index + 1
        end
        give back bytes.text(wr_tas_output)
    end

    to _wr_unicode_space_sequence_length(byte_list, index)
        set wr_uss_total to length(byte_list)
        set wr_uss_first to byte_list[index]
        if wr_uss_first is 194 then
            if index + 1 < wr_uss_total then
                if byte_list[index + 1] is 160 or byte_list[index + 1] is 133 then
                    give back 2
                end
            end
            give back 0
        end
        if wr_uss_first is 225 then
            if index + 2 < wr_uss_total then
                if byte_list[index + 1] is 154 and byte_list[index + 2] is 128 then
                    give back 3
                end
            end
            give back 0
        end
        if wr_uss_first is 226 then
            if index + 2 < wr_uss_total then
                set wr_uss_second to byte_list[index + 1]
                set wr_uss_third to byte_list[index + 2]
                if wr_uss_second is 128 then
                    if wr_uss_third >= 128 and wr_uss_third <= 138 then
                        give back 3
                    end
                    if wr_uss_third is 168 or wr_uss_third is 169 then
                        give back 3
                    end
                    if wr_uss_third is 175 then
                        give back 3
                    end
                end
                if wr_uss_second is 129 then
                    if wr_uss_third is 159 then
                        give back 3
                    end
                end
            end
            give back 0
        end
        if wr_uss_first is 227 then
            if index + 2 < wr_uss_total then
                if byte_list[index + 1] is 128 and byte_list[index + 2] is 128 then
                    give back 3
                end
            end
            give back 0
        end
        give back 0
    end

    to _wr_has_unicode_space(value)
        set wr_hus_bytes to bytes.from_text(value)
        set wr_hus_total to length(wr_hus_bytes)
        set wr_hus_index to 0
        while wr_hus_index < wr_hus_total
            if wr_hus_bytes[wr_hus_index] >= 194 then
                if _wr_unicode_space_sequence_length(wr_hus_bytes, wr_hus_index) > 0 then
                    give back yes
                end
            end
            set wr_hus_index to wr_hus_index + 1
        end
        give back no
    end

    to _wr_map_empty()
        give back {buckets: [[], [], [], [], [], [], [], []], count: 0, max_buckets: WR_INDEX_BUCKETS, jump: 0}
    end

    to _wr_map_empty_index()
        give back {buckets: [[], [], [], [], [], [], [], []], count: 0, max_buckets: WR_INDEX_BUCKETS, jump: 0}
    end

    to _wr_hash_key(key, bucket_count)
        set wr_hk_text to key
        if not is_text(key) then
            set wr_hk_text to to_text(key)
        end
        // Keyed dual-polynomial hash. The runtime-random secret seed prevents
        // adversarial buckets from being precomputed offline while keeping
        // every lookup free of host calls or allocation.
        set wr_hk_hash_a to _wr_hash_seed_a
        set wr_hk_hash_b to _wr_hash_seed_b
        for each wr_hk_byte in bytes.from_text(wr_hk_text)
            set wr_hk_hash_a to (wr_hk_hash_a * 131 + wr_hk_byte + 1) % 2147483647
            set wr_hk_hash_b to (wr_hk_hash_b * 257 + wr_hk_byte + 17) % 2147483647
        end
        set wr_hk_mixed to (wr_hk_hash_a * 65537 + wr_hk_hash_b) % 2147483647
        give back wr_hk_mixed % bucket_count
    end

    to _wr_vec_set(values, target, replacement)
        set wr_vs_out to []
        set wr_vs_index to 0
        while wr_vs_index < length(values)
            if wr_vs_index is target then
                set wr_vs_out to push(wr_vs_out, replacement)
            else
                set wr_vs_out to push(wr_vs_out, values[wr_vs_index])
            end
            set wr_vs_index to wr_vs_index + 1
        end
        give back wr_vs_out
    end

    to _wr_map_get(map, key)
        set wr_mg_index to _wr_hash_key(key, length(map.buckets))
        set wr_mg_bucket to map.buckets[wr_mg_index]
        for each wr_mg_entry in wr_mg_bucket
            if wr_mg_entry[0] is key then
                give back wr_mg_entry[1]
            end
        end
        give back nothing
    end

    to _wr_map_insert_new(map, key, value)
        set wr_min_index to _wr_hash_key(key, length(map.buckets))
        set wr_min_bucket to map.buckets[wr_min_index]
        set wr_min_bucket to push(wr_min_bucket, [key, value])
        set wr_min_buckets to _wr_vec_set(map.buckets, wr_min_index, wr_min_bucket)
        give back {buckets: wr_min_buckets, count: map.count + 1, max_buckets: map.max_buckets, jump: map.jump}
    end

    to _wr_map_grow(map)
        set wr_mgr_buckets to []
        set wr_mgr_count to length(map.buckets) * 2
        if map.jump > wr_mgr_count then
            set wr_mgr_count to map.jump
        end
        if wr_mgr_count > map.max_buckets then
            set wr_mgr_count to map.max_buckets
        end
        set wr_mgr_index to 0
        while wr_mgr_index < wr_mgr_count
            set wr_mgr_buckets to push(wr_mgr_buckets, [])
            set wr_mgr_index to wr_mgr_index + 1
        end
        set wr_mgr_map to {buckets: wr_mgr_buckets, count: 0, max_buckets: map.max_buckets, jump: map.jump}
        set wr_mgr_bucket_index to 0
        while wr_mgr_bucket_index < length(map.buckets)
            for each wr_mgr_entry in map.buckets[wr_mgr_bucket_index]
                set wr_mgr_map to _wr_map_insert_new(wr_mgr_map, wr_mgr_entry[0], wr_mgr_entry[1])
            end
            set wr_mgr_bucket_index to wr_mgr_bucket_index + 1
        end
        give back wr_mgr_map
    end

    to _wr_map_put(map, key, value)
        set wr_mp_index to _wr_hash_key(key, length(map.buckets))
        set wr_mp_bucket to map.buckets[wr_mp_index]
        set wr_mp_found to no
        set wr_mp_entry_index to 0
        while wr_mp_entry_index < length(wr_mp_bucket)
            if wr_mp_bucket[wr_mp_entry_index][0] is key then
                set wr_mp_found to yes
                break
            end
            set wr_mp_entry_index to wr_mp_entry_index + 1
        end
        if wr_mp_found then
            set wr_mp_replacement to []
            set wr_mp_entry_index to 0
            while wr_mp_entry_index < length(wr_mp_bucket)
                if wr_mp_bucket[wr_mp_entry_index][0] is key then
                    set wr_mp_replacement to push(wr_mp_replacement, [key, value])
                else
                    set wr_mp_replacement to push(wr_mp_replacement, wr_mp_bucket[wr_mp_entry_index])
                end
                set wr_mp_entry_index to wr_mp_entry_index + 1
            end
            set wr_mp_buckets to _wr_vec_set(map.buckets, wr_mp_index, wr_mp_replacement)
            give back {buckets: wr_mp_buckets, count: map.count, max_buckets: map.max_buckets, jump: map.jump}
        end
        set wr_mp_load to 4
        if map.jump > 0 then
            set wr_mp_load to 16
        end
        if map.count + 1 > length(map.buckets) * wr_mp_load then
            if length(map.buckets) < map.max_buckets then
                give back _wr_map_put(_wr_map_grow(map), key, value)
            end
            if map.max_buckets >= WR_INDEX_BUCKETS and map.count + 1 > map.max_buckets * 4 then
                _wr_fail("internal index exceeded its bounded bucket capacity")
            end
        end
        give back _wr_map_insert_new(map, key, value)
    end

    to _wr_map_without(map, key)
        set wr_mw_index to _wr_hash_key(key, length(map.buckets))
        set wr_mw_bucket to map.buckets[wr_mw_index]
        set wr_mw_found to no
        set wr_mw_replacement to []
        for each wr_mw_entry in wr_mw_bucket
            if wr_mw_entry[0] is key then
                set wr_mw_found to yes
            else
                set wr_mw_replacement to push(wr_mw_replacement, wr_mw_entry)
            end
        end
        if wr_mw_found is no then
            give back map
        end
        set wr_mw_buckets to _wr_vec_set(map.buckets, wr_mw_index, wr_mw_replacement)
        give back {buckets: wr_mw_buckets, count: map.count - 1, max_buckets: map.max_buckets, jump: map.jump}
    end

    to _wr_map_without_keys(map, keys)
        if length(keys) is 0 then
            give back map
        end
        set wr_mwk_remove to _wr_map_empty()
        for each wr_mwk_key in keys
            set wr_mwk_remove to _wr_map_put(wr_mwk_remove, wr_mwk_key, yes)
        end
        set wr_mwk_buckets to []
        set wr_mwk_removed to 0
        set wr_mwk_bucket_index to 0
        while wr_mwk_bucket_index < length(map.buckets)
            set wr_mwk_bucket to []
            for each wr_mwk_entry in map.buckets[wr_mwk_bucket_index]
                if _wr_map_get(wr_mwk_remove, wr_mwk_entry[0]) is nothing then
                    set wr_mwk_bucket to push(wr_mwk_bucket, wr_mwk_entry)
                else
                    set wr_mwk_removed to wr_mwk_removed + 1
                end
            end
            set wr_mwk_buckets to push(wr_mwk_buckets, wr_mwk_bucket)
            set wr_mwk_bucket_index to wr_mwk_bucket_index + 1
        end
        if wr_mwk_removed is 0 then
            give back map
        end
        give back {buckets: wr_mwk_buckets, count: map.count - wr_mwk_removed, max_buckets: map.max_buckets, jump: map.jump}
    end

    to _wr_id_state(id)
        give back _wr_map_get(_wr_id_states, id)
    end

    to _wr_put_id_state(state)
        set _wr_id_states to _wr_map_put(_wr_id_states, state.id, state)
        give back _wr_id_states
    end

    to _wr_reusable_id_state()
        if length(_wr_released_ids) is 0 then
            give back nothing
        end
        set wr_ris_id to _wr_released_ids[length(_wr_released_ids) - 1]
        set wr_ris_state to _wr_map_get(_wr_id_states, wr_ris_id)
        if wr_ris_state is nothing then
            give back nothing
        end
        if wr_ris_state.released then
            give back wr_ris_state
        end
        give back nothing
    end

    to _wr_mint_capability(id, generation)
        set wr_mc_serial to _wr_next_serial
        set _wr_next_serial to _wr_next_serial + 1
        set wr_mc_payload to "wr2|" + to_text(id) + "|" + to_text(generation) + "|" + to_text(wr_mc_serial)
        give back wr_mc_payload + "|" + _wr_hmac_sha256(_wr_secret, wr_mc_payload)
    end

    to _wr_fail_router()
        _wr_fail("unknown or fabricated router handle")
        give back no
    end

    to _wr_is_decimal_text(value)
        if not is_text(value) or value is "" then
            give back no
        end
        set wr_idt_bytes to bytes.from_text(value)
        if length(wr_idt_bytes) > 15 then
            give back no
        end
        if length(wr_idt_bytes) > 1 then
            if wr_idt_bytes[0] is 48 then
                give back no
            end
        end
        set wr_idt_index to 0
        while wr_idt_index < length(wr_idt_bytes)
            if wr_idt_bytes[wr_idt_index] < 48 or wr_idt_bytes[wr_idt_index] > 57 then
                give back no
            end
            set wr_idt_index to wr_idt_index + 1
        end
        give back yes
    end

    to _wr_router_keys_valid(router)
        if not is_record(router) then
            _wr_fail("a router must be a record created by new_router")
        end
        if not ("capability" is in keys(router)) or not ("id" is in keys(router)) or not ("generation" is in keys(router)) or not ("routes" is in keys(router)) then
            _wr_fail_router()
        end
        if not is_text(router.capability) or not _wr_is_positive_integer(router.id) or not _wr_is_positive_integer(router.generation) then
            _wr_fail_router()
        end
        if length(router.capability) > WR_MAX_CAPABILITY_BYTES or length(bytes.from_text(router.capability)) > WR_MAX_CAPABILITY_BYTES then
            _wr_fail("malformed router capability token")
        end
        if not is_list(router.routes) then
            _wr_fail("a router must contain a routes list")
        end
        if not ("case_sensitive" is in keys(router)) or not ("decode_separators" is in keys(router)) then
            _wr_fail("a router handle is missing its configuration")
        end
        if not (router.case_sensitive is yes or router.case_sensitive is no) then
            _wr_fail("a router handle has an invalid case_sensitive flag")
        end
        if not (router.decode_separators is yes or router.decode_separators is no) then
            _wr_fail("a router handle has an invalid decode_separators flag")
        end
        for each wr_rkv_key in ["max_pattern_length", "max_path_length", "max_segments", "max_params", "max_routes", "max_total_segments", "max_methods", "max_method_length"]
            if not (wr_rkv_key is in keys(router)) then
                _wr_fail("a router handle is missing its resource limits")
            end
            set wr_rkv_limit to collections.field(router, wr_rkv_key)
            set wr_rkv_maximum to _wr_limit_maximum(wr_rkv_key)
            if wr_rkv_maximum < 1 or not _wr_is_positive_integer(wr_rkv_limit) or wr_rkv_limit > wr_rkv_maximum then
                _wr_fail("a router handle has an invalid resource limit")
            end
        end
        give back yes
    end

    to _wr_verify_capability(router)
        if not is_text(router.capability) then
            _wr_fail_router()
        end
        if length(router.capability) > WR_MAX_CAPABILITY_BYTES or length(bytes.from_text(router.capability)) > WR_MAX_CAPABILITY_BYTES then
            _wr_fail("malformed router capability token")
        end
        set wr_vc_parts to text.split(router.capability, "|")
        if length(wr_vc_parts) is not 5 then
            _wr_fail_router()
        end
        if wr_vc_parts[0] is not "wr2" then
            _wr_fail_router()
        end
        if not _wr_is_decimal_text(wr_vc_parts[1]) or not _wr_is_decimal_text(wr_vc_parts[2]) or not _wr_is_decimal_text(wr_vc_parts[3]) then
            _wr_fail("malformed router capability token")
        end
        set wr_vc_payload to wr_vc_parts[0] + "|" + wr_vc_parts[1] + "|" + wr_vc_parts[2] + "|" + wr_vc_parts[3]
        if not _wr_constant_time_equal(_wr_hmac_sha256(_wr_secret, wr_vc_payload), wr_vc_parts[4]) then
            _wr_fail_router()
        end
        set wr_vc_id to to_number(wr_vc_parts[1])
        set wr_vc_generation to to_number(wr_vc_parts[2])
        set wr_vc_serial to to_number(wr_vc_parts[3])
        if not is_number(wr_vc_id) or not is_number(wr_vc_generation) or not is_number(wr_vc_serial) then
            _wr_fail_router()
        end
        if wr_vc_id < 1 or wr_vc_generation < 1 or wr_vc_serial < 1 then
            _wr_fail_router()
        end
        if math.floor(wr_vc_id) is not wr_vc_id or math.floor(wr_vc_generation) is not wr_vc_generation or math.floor(wr_vc_serial) is not wr_vc_serial then
            _wr_fail_router()
        end
        if not is_number(router.id) or not is_number(router.generation) then
            _wr_fail_router()
        end
        if router.id is not wr_vc_id or router.generation is not wr_vc_generation then
            _wr_fail_router()
        end
        give back yes
    end

    to _wr_deep_copy(value)
        if not is_list(value) and not is_record(value) then
            if is_number(value) and not _wr_is_finite_number(value) then
                _wr_fail("route handler or name must not contain non-finite numbers")
            end
            if is_text(value) then
                if length(bytes.from_text(value)) > WR_DEEP_COPY_MAX_SCALAR_BYTES then
                    _wr_fail("route handler or name is too deeply nested or too large")
                end
            end
            give back value
        end
        // Iterative post-order copy avoids recursion-depth and shared-local
        // hazards while bounding total nodes and container nesting.
        set wr_dc_tasks to [{kind: "visit", value: value, depth: 0}]
        set wr_dc_results to []
        set wr_dc_remaining to WR_DEEP_COPY_MAX_NODES - 1
        set wr_dc_scalar_remaining to WR_DEEP_COPY_MAX_TOTAL_SCALAR_BYTES
        while length(wr_dc_tasks) > 0
            set wr_dc_last to length(wr_dc_tasks) - 1
            set wr_dc_task to wr_dc_tasks[wr_dc_last]
            set wr_dc_tasks to take(wr_dc_tasks, wr_dc_last)
            if wr_dc_task.kind is "visit" then
                if wr_dc_task.depth > WR_DEEP_COPY_MAX_DEPTH then
                    _wr_fail("route handler or name is too deeply nested or too large")
                end
                if is_text(wr_dc_task.value) then
                    set wr_dc_text_bytes to length(bytes.from_text(wr_dc_task.value))
                    if wr_dc_text_bytes > WR_DEEP_COPY_MAX_SCALAR_BYTES or wr_dc_text_bytes > wr_dc_scalar_remaining then
                        _wr_fail("route handler or name is too deeply nested or too large")
                    end
                    set wr_dc_scalar_remaining to wr_dc_scalar_remaining - wr_dc_text_bytes
                end
                if is_list(wr_dc_task.value) then
                    set wr_dc_count to length(wr_dc_task.value)
                    if wr_dc_count > wr_dc_remaining or wr_dc_count > WR_DEEP_COPY_MAX_NODES then
                        _wr_fail("route handler or name is too deeply nested or too large")
                    end
                    set wr_dc_remaining to wr_dc_remaining - wr_dc_count
                    set wr_dc_tasks to push(wr_dc_tasks, {kind: "build_list", count: wr_dc_count})
                    set wr_dc_index to wr_dc_count - 1
                    while wr_dc_index >= 0
                        set wr_dc_tasks to push(wr_dc_tasks, {kind: "visit", value: wr_dc_task.value[wr_dc_index], depth: wr_dc_task.depth + 1})
                        set wr_dc_index to wr_dc_index - 1
                    end
                else if is_record(wr_dc_task.value) then
                    set wr_dc_keys to keys(wr_dc_task.value)
                    set wr_dc_count to length(wr_dc_keys)
                    if wr_dc_count > wr_dc_remaining or wr_dc_count > WR_DEEP_COPY_MAX_NODES then
                        _wr_fail("route handler or name is too deeply nested or too large")
                    end
                    for each wr_dc_key in wr_dc_keys
                        if is_text(wr_dc_key) then
                            set wr_dc_key_bytes to length(bytes.from_text(wr_dc_key))
                            if wr_dc_key_bytes > WR_DEEP_COPY_MAX_SCALAR_BYTES or wr_dc_key_bytes > wr_dc_scalar_remaining then
                                _wr_fail("route handler or name is too deeply nested or too large")
                            end
                            set wr_dc_scalar_remaining to wr_dc_scalar_remaining - wr_dc_key_bytes
                        end
                    end
                    set wr_dc_remaining to wr_dc_remaining - wr_dc_count
                    set wr_dc_tasks to push(wr_dc_tasks, {kind: "build_record", keys: wr_dc_keys, count: wr_dc_count})
                    set wr_dc_index to wr_dc_count - 1
                    while wr_dc_index >= 0
                        set wr_dc_tasks to push(wr_dc_tasks, {kind: "visit", value: collections.field(wr_dc_task.value, wr_dc_keys[wr_dc_index]), depth: wr_dc_task.depth + 1})
                        set wr_dc_index to wr_dc_index - 1
                    end
                else
                    if is_number(wr_dc_task.value) and not _wr_is_finite_number(wr_dc_task.value) then
                        _wr_fail("route handler or name must not contain non-finite numbers")
                    end
                    set wr_dc_results to push(wr_dc_results, wr_dc_task.value)
                end
            else if wr_dc_task.kind is "build_list" then
                set wr_dc_count to wr_dc_task.count
                set wr_dc_base to length(wr_dc_results) - wr_dc_count
                set wr_dc_out to []
                set wr_dc_index to 0
                while wr_dc_index < wr_dc_count
                    set wr_dc_out to push(wr_dc_out, wr_dc_results[wr_dc_base + wr_dc_index])
                    set wr_dc_index to wr_dc_index + 1
                end
                if wr_dc_base is 0 then
                    set wr_dc_results to []
                else
                    set wr_dc_results to take(wr_dc_results, wr_dc_base)
                end
                set wr_dc_results to push(wr_dc_results, wr_dc_out)
            else
                set wr_dc_count to wr_dc_task.count
                set wr_dc_base to length(wr_dc_results) - wr_dc_count
                set wr_dc_values to []
                set wr_dc_index to 0
                while wr_dc_index < wr_dc_count
                    set wr_dc_values to push(wr_dc_values, wr_dc_results[wr_dc_base + wr_dc_index])
                    set wr_dc_index to wr_dc_index + 1
                end
                if wr_dc_base is 0 then
                    set wr_dc_results to []
                else
                    set wr_dc_results to take(wr_dc_results, wr_dc_base)
                end
                set wr_dc_copy to nothing
                try
                    set wr_dc_copy to collections.namedtuple(wr_dc_task.keys, wr_dc_values)
                catch wr_dc_problem
                    _wr_fail("route handler or name is too deeply nested or too large")
                end
                if not is_record(wr_dc_copy) then
                    _wr_fail("route handler or name is too deeply nested or too large")
                end
                set wr_dc_results to push(wr_dc_results, wr_dc_copy)
            end
        end
        give back wr_dc_results[length(wr_dc_results) - 1]
    end

    to _wr_copy_route(route)
        set wr_cpr_methods to []
        for each wr_cpr_method in route.methods
            set wr_cpr_methods to push(wr_cpr_methods, wr_cpr_method)
        end
        set wr_cpr_segments to []
        for each wr_cpr_segment in route.segments
            set wr_cpr_segments to push(wr_cpr_segments, {
                kind: wr_cpr_segment.kind,
                name: wr_cpr_segment.name,
                value: wr_cpr_segment.value,
                key: wr_cpr_segment.key
            })
        end
        set wr_cpr_names to []
        for each wr_cpr_name in route.param_names
            set wr_cpr_names to push(wr_cpr_names, wr_cpr_name)
        end
        give back {
            methods: wr_cpr_methods,
            pattern: route.pattern,
            segments: wr_cpr_segments,
            param_names: wr_cpr_names,
            static_count: route.static_count,
            param_count: route.param_count,
            has_wildcard: route.has_wildcard,
            // Route payloads are deep-copied once when registered. Exported
            // views only duplicate route metadata and share the validated
            // payload values; Redblue's copy-on-write assignment semantics keep
            // every handle isolated without re-copying handlers per mutation.
            handler: route.handler,
            name: route.name,
            order: route.order
        }
    end

    to _wr_route_fingerprint(route)
        if not is_record(route) then
            give back nothing
        end
        for each wr_rf_field in ["methods", "pattern", "segments", "param_names", "static_count", "param_count", "has_wildcard", "handler", "name", "order"]
            if not (wr_rf_field is in keys(route)) then
                give back nothing
            end
        end
        if length(keys(route)) is not 10 then
            give back nothing
        end
        // Fixed-field, type-tagged JSON serialization of the complete route
        // (including the full handler and name) feeds a collision-resistant
        // digest. Unlike to_text, JSON distinguishes text/numbers/booleans/nil
        // and lists/records, and it traverses the entire nested payload in
        // native code. The route-list root below binds this digest chain with
        // the process secret, so no sampled/bounded traversal can be bypassed.
        set wr_rf_payload to {
            methods: route.methods,
            pattern: route.pattern,
            segments: route.segments,
            param_names: route.param_names,
            static_count: route.static_count,
            param_count: route.param_count,
            has_wildcard: route.has_wildcard,
            handler: route.handler,
            name: route.name,
            order: route.order
        }
        give back hash.sha256(json.stringify(wr_rf_payload))
    end

    to _wr_empty_routes_fingerprint()
        give back _wr_hmac_sha256(_wr_secret, "web_router:routes:v2:empty")
    end

    to _wr_extend_routes_fingerprint(previous, route)
        if not is_text(previous) then
            give back nothing
        end
        set wr_erf_route to _wr_route_fingerprint(route)
        if wr_erf_route is nothing then
            give back nothing
        end
        give back _wr_hmac_sha256(_wr_secret, "web_router:routes:v2:" + previous + "|" + wr_erf_route)
    end

    to _wr_routes_fingerprint(routes)
        if not is_list(routes) then
            give back nothing
        end
        set wr_rfs_fingerprint to _wr_empty_routes_fingerprint()
        for each wr_rfs_route in routes
            set wr_rfs_fingerprint to _wr_extend_routes_fingerprint(wr_rfs_fingerprint, wr_rfs_route)
            if wr_rfs_fingerprint is nothing then
                give back nothing
            end
        end
        give back wr_rfs_fingerprint
    end

    to _wr_public_router(state)
        // State snapshots keep a prebuilt exported route list updated in O(1)
        // per route addition; returning it avoids re-copying every existing
        // route/handler on each mutation or release.
        give back {
            id: state.id,
            generation: state.generation,
            capability: state.capability,
            routes_fingerprint: state.routes_fingerprint,
            routes: state.public_routes,
            route_count: length(state.public_routes),
            case_sensitive: state.case_sensitive,
            decode_separators: state.decode_separators,
            max_pattern_length: state.max_pattern_length,
            max_path_length: state.max_path_length,
            max_segments: state.max_segments,
            max_params: state.max_params,
            max_routes: state.max_routes,
            max_total_segments: state.max_total_segments,
            total_segments: state.total_segments,
            max_methods: state.max_methods,
            max_method_length: state.max_method_length
        }
    end

    to _wr_config_matches(state, router)
        if state.case_sensitive is not router.case_sensitive then
            give back no
        end
        if state.decode_separators is not router.decode_separators then
            give back no
        end
        for each wr_cm_key in ["max_pattern_length", "max_path_length", "max_segments", "max_params", "max_routes", "max_total_segments", "max_methods", "max_method_length"]
            if collections.field(state, wr_cm_key) is not collections.field(router, wr_cm_key) then
                give back no
            end
        end
        give back yes
    end

    to _wr_snapshot_state(capability)
        give back _wr_map_get(_wr_snapshots, capability)
    end

    to _wr_snapshot_compact_queue(queue, head)
        set wr_scq_out to []
        set wr_scq_index to head
        while wr_scq_index < length(queue)
            set wr_scq_out to push(wr_scq_out, queue[wr_scq_index])
            set wr_scq_index to wr_scq_index + 1
        end
        give back {items: wr_scq_out, head: 0}
    end

    to _wr_snapshot_take_derived(queue, head)
        if head >= length(queue) then
            give back {capability: nothing, items: [], head: 0}
        end
        set wr_std_capability to queue[head]
        set wr_std_head to head + 1
        if wr_std_head >= 512 and wr_std_head * 2 >= length(queue) then
            set wr_std_compacted to _wr_snapshot_compact_queue(queue, wr_std_head)
            give back {capability: wr_std_capability, items: wr_std_compacted.items, head: wr_std_compacted.head}
        end
        give back {capability: wr_std_capability, items: queue, head: wr_std_head}
    end

    to _wr_snapshot_take_root(queue, head)
        if head >= length(queue) then
            give back {capability: nothing, items: [], head: 0}
        end
        set wr_str_capability to queue[head]
        set wr_str_head to head + 1
        if wr_str_head >= 512 and wr_str_head * 2 >= length(queue) then
            set wr_str_compacted to _wr_snapshot_compact_queue(queue, wr_str_head)
            give back {capability: wr_str_capability, items: wr_str_compacted.items, head: wr_str_compacted.head}
        end
        give back {capability: wr_str_capability, items: queue, head: wr_str_head}
    end

    to _wr_snapshot_origin_of(state)
        if "snapshot_origin" is in keys(state) then
            give back state.snapshot_origin
        end
        give back state.capability
    end

    to _wr_snapshot_purge_origin(queues, snapshots, origin, derived_count)
        // Root eviction must also retire every derived snapshot that belongs
        // to that root origin, otherwise those map entries and queue slots
        // leak until the global derived-snapshot limit is permanently consumed.
        set wr_spo_queues to []
        set wr_spo_keys to []
        for each wr_spo_queue in queues
            if wr_spo_queue.origin is origin then
                set wr_spo_index to wr_spo_queue.head
                while wr_spo_index < length(wr_spo_queue.items)
                    set wr_spo_capability to wr_spo_queue.items[wr_spo_index]
                    if _wr_map_get(snapshots, wr_spo_capability) is not nothing then
                        set wr_spo_keys to push(wr_spo_keys, wr_spo_capability)
                    end
                    set wr_spo_index to wr_spo_index + 1
                end
            else
                set wr_spo_queues to push(wr_spo_queues, wr_spo_queue)
            end
        end
        set wr_spo_snapshots to _wr_map_without_keys(snapshots, wr_spo_keys)
        give back {queues: wr_spo_queues, snapshots: wr_spo_snapshots, count: derived_count - length(wr_spo_keys)}
    end

    to _wr_store_snapshot(state, root)
        // Released capabilities are stable snapshots in bounded registries.
        // Original roots and derived snapshots are accounted separately so a
        // released handle cannot evict other handles simply by mutating
        // repeatedly. Every change is staged locally and committed only after
        // all validation succeeds.
        if _wr_map_get(_wr_snapshots, state.capability) is not nothing then
            give back state
        end
        set wr_ss_state to state
        if root is yes then
            set wr_ss_state.snapshot_origin to state.capability
        end
        set wr_ss_snapshots to _wr_snapshots
        set wr_ss_derived_queues to _wr_snapshot_derived_queues
        set wr_ss_derived_count to _wr_snapshot_derived_count
        set wr_ss_roots to _wr_snapshot_roots
        set wr_ss_roots_head to _wr_snapshot_roots_head
        if root is yes then
            set wr_ss_root_count to length(wr_ss_roots) - wr_ss_roots_head
            if wr_ss_root_count >= WR_MAX_RELEASED_SNAPSHOTS then
                set wr_ss_root_take to _wr_snapshot_take_root(wr_ss_roots, wr_ss_roots_head)
                set wr_ss_victim to wr_ss_root_take.capability
                set wr_ss_roots to wr_ss_root_take.items
                set wr_ss_roots_head to wr_ss_root_take.head
                if wr_ss_victim is nothing then
                    _wr_fail("released snapshot registry is inconsistent")
                end
                set wr_ss_snapshots to _wr_map_without(wr_ss_snapshots, wr_ss_victim)
                set wr_ss_purged to _wr_snapshot_purge_origin(wr_ss_derived_queues, wr_ss_snapshots, wr_ss_victim, wr_ss_derived_count)
                set wr_ss_derived_queues to wr_ss_purged.queues
                set wr_ss_snapshots to wr_ss_purged.snapshots
                set wr_ss_derived_count to wr_ss_purged.count
            end
            set wr_ss_snapshots to _wr_map_put(wr_ss_snapshots, wr_ss_state.capability, wr_ss_state)
            set wr_ss_roots to push(wr_ss_roots, wr_ss_state.capability)
        else
            set wr_ss_origin to _wr_snapshot_origin_of(wr_ss_state)
            set wr_ss_found_origin to no
            set wr_ss_items to []
            set wr_ss_qhead to 0
            set wr_ss_queues_next to []
            for each wr_ss_queue in wr_ss_derived_queues
                if wr_ss_found_origin is no and wr_ss_queue.origin is wr_ss_origin then
                    set wr_ss_found_origin to yes
                    set wr_ss_items to wr_ss_queue.items
                    set wr_ss_qhead to wr_ss_queue.head
                else
                    set wr_ss_queues_next to push(wr_ss_queues_next, wr_ss_queue)
                end
            end
            if length(wr_ss_items) - wr_ss_qhead >= WR_MAX_DERIVED_PER_ORIGIN then
                set wr_ss_take to _wr_snapshot_take_derived(wr_ss_items, wr_ss_qhead)
                set wr_ss_victim to wr_ss_take.capability
                set wr_ss_items to wr_ss_take.items
                set wr_ss_qhead to wr_ss_take.head
                if wr_ss_victim is nothing then
                    _wr_fail("released derived snapshot registry is inconsistent")
                end
                set wr_ss_snapshots to _wr_map_without(wr_ss_snapshots, wr_ss_victim)
                set wr_ss_derived_count to wr_ss_derived_count - 1
            end
            if wr_ss_derived_count >= WR_MAX_DERIVED_SNAPSHOTS then
                _wr_fail("released derived snapshot registry limit reached")
            end
            set wr_ss_snapshots to _wr_map_put(wr_ss_snapshots, wr_ss_state.capability, wr_ss_state)
            set wr_ss_items to push(wr_ss_items, wr_ss_state.capability)
            set wr_ss_queues_next to push(wr_ss_queues_next, {origin: wr_ss_origin, items: wr_ss_items, head: wr_ss_qhead})
            set wr_ss_derived_queues to wr_ss_queues_next
            set wr_ss_derived_count to wr_ss_derived_count + 1
        end
        set _wr_snapshots to wr_ss_snapshots
        set _wr_snapshot_derived_queues to wr_ss_derived_queues
        set _wr_snapshot_derived_count to wr_ss_derived_count
        set _wr_snapshot_roots to wr_ss_roots
        set _wr_snapshot_roots_head to wr_ss_roots_head
        give back wr_ss_state
    end

    to _wr_resolve_router(router)
        _wr_router_keys_valid(router)
        set wr_rr_state to _wr_map_get(_wr_states, router.capability)
        if wr_rr_state is not nothing then
            if wr_rr_state.id is not router.id or wr_rr_state.generation is not router.generation then
                _wr_fail_router()
            end
            if not _wr_config_matches(wr_rr_state, router) then
                _wr_fail("a router handle configuration was modified")
            end
            give back {live: yes, state: wr_rr_state}
        end
        _wr_verify_capability(router)
        set wr_rr_snapshot to _wr_snapshot_state(router.capability)
        if wr_rr_snapshot is nothing then
            _wr_fail_router()
        end
        if wr_rr_snapshot.id is not router.id or wr_rr_snapshot.generation is not router.generation then
            _wr_fail_router()
        end
        if not _wr_config_matches(wr_rr_snapshot, router) then
            _wr_fail("a router handle configuration was modified")
        end
        if not ("routes_fingerprint" is in keys(router)) or not is_text(router.routes_fingerprint) then
            _wr_fail("a router handle routes were modified")
        end
        if length(router.routes_fingerprint) > WR_ROUTE_VERIFY_FINGERPRINT_MAX or length(bytes.from_text(router.routes_fingerprint)) > WR_ROUTE_VERIFY_FINGERPRINT_MAX then
            _wr_fail("a router handle routes were modified")
        end
        if router.routes_fingerprint is not wr_rr_snapshot.routes_fingerprint then
            _wr_fail("a router handle routes were modified")
        end
        // Recompute the secret-keyed canonical MAC over every exposed route and
        // handler value. Sampling or shallow checks can be bypassed by mutating
        // an unsampled route or a deep/large payload while keeping the public
        // fingerprint string unchanged; the canonical MAC covers all bytes.
        set wr_rr_handle_fingerprint to _wr_routes_fingerprint(router.routes)
        if wr_rr_handle_fingerprint is nothing then
            _wr_fail("a router handle routes were modified")
        end
        if wr_rr_handle_fingerprint is not wr_rr_snapshot.routes_fingerprint then
            _wr_fail("a router handle routes were modified")
        end
        give back {live: no, state: wr_rr_snapshot}
    end

    to _wr_store_state(state)
        set _wr_states to _wr_map_put(_wr_states, state.capability, state)
        give back state
    end

    to _wr_remove_state(state)
        set _wr_states to _wr_map_without(_wr_states, state.capability)
        give back state
    end

    to release_router(router)
        set wr_rr_resolved to _wr_resolve_router(router)
        if wr_rr_resolved.live is yes then
            set wr_rr_state to wr_rr_resolved.state
            // Persist the snapshot before detaching the live state so a failed
            // snapshot insertion leaves the live router fully usable.
            _wr_store_snapshot(wr_rr_state, yes)
            _wr_remove_state(wr_rr_state)
            set wr_rr_id_state to _wr_id_state(wr_rr_state.id)
            if wr_rr_id_state is not nothing then
                if wr_rr_state.generation is wr_rr_id_state.generation then
                    if wr_rr_id_state.released is no then
                        set _wr_released_ids to push(_wr_released_ids, wr_rr_state.id)
                    end
                    set _wr_id_states to _wr_put_id_state({id: wr_rr_id_state.id, generation: wr_rr_id_state.generation, released: yes})
                end
            end
            give back _wr_public_router(wr_rr_state)
        end
        _wr_store_snapshot(wr_rr_resolved.state, no)
        give back _wr_public_router(wr_rr_resolved.state)
    end

    to forget_router(router)
        give back release_router(router)
    end

    to _wr_option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end

    to _wr_yes_no(value, label)
        if value is yes or value is no then
            give back value
        end
        if value is 1 then
            give back yes
        end
        if value is 0 then
            give back no
        end
        if is_text(value) then
            set wr_yn_word to lowercase(trim(value))
            if wr_yn_word is "yes" or wr_yn_word is "true" or wr_yn_word is "1" or wr_yn_word is "on" then
                give back yes
            end
            if wr_yn_word is "no" or wr_yn_word is "false" or wr_yn_word is "0" or wr_yn_word is "off" then
                give back no
            end
        end
        _wr_fail(label + " must be a yes/no value")
        give back no
    end

    to _wr_name_start_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte is 95 then
            give back yes
        end
        give back no
    end

    to _wr_name_part_byte(byte)
        if _wr_name_start_byte(byte) then
            give back yes
        end
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte is 45 then
            give back yes
        end
        give back no
    end

    to _wr_valid_param_name(name)
        if not is_text(name) then
            give back no
        end
        set wr_vpn_bytes to bytes.from_text(name)
        set wr_vpn_total to length(wr_vpn_bytes)
        if wr_vpn_total is 0 then
            give back no
        end
        if not _wr_name_start_byte(wr_vpn_bytes[0]) then
            give back no
        end
        set wr_vpn_index to 1
        while wr_vpn_index < wr_vpn_total
            if not _wr_name_part_byte(wr_vpn_bytes[wr_vpn_index]) then
                give back no
            end
            set wr_vpn_index to wr_vpn_index + 1
        end
        give back yes
    end

    to _wr_method_token_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        if byte is 33 or byte is 35 or byte is 36 or byte is 37 or byte is 38 or byte is 39 or byte is 42 or byte is 43 or byte is 45 or byte is 46 or byte is 94 or byte is 95 or byte is 96 or byte is 124 or byte is 126 then
            give back yes
        end
        give back no
    end

    to _wr_is_method_token(value)
        if not is_text(value) then
            give back no
        end
        set wr_imt_text to value
        if wr_imt_text is "" then
            give back no
        end
        set wr_imt_bytes to bytes.from_text(wr_imt_text)
        set wr_imt_index to 0
        while wr_imt_index < length(wr_imt_bytes)
            if not _wr_method_token_byte(wr_imt_bytes[wr_imt_index]) then
                give back no
            end
            set wr_imt_index to wr_imt_index + 1
        end
        give back yes
    end

    to _wr_normalize_method(method, max_length)
        if not is_text(method) then
            _wr_fail("a route method must be text")
        end
        if length(method) > max_length or length(bytes.from_text(method)) > max_length then
            _wr_fail("a method exceeds the configured length limit")
        end
        set wr_nm_text to _wr_require_text(method, "a route method")
        if wr_nm_text is "" then
            _wr_fail("a route method must not be empty")
        end
        set wr_nm_bytes to bytes.from_text(wr_nm_text)
        set wr_nm_total to length(wr_nm_bytes)
        set wr_nm_index to 0
        while wr_nm_index < wr_nm_total
            if not _wr_method_token_byte(wr_nm_bytes[wr_nm_index]) then
                _wr_fail("a route method may only contain RFC 9110 token characters")
            end
            set wr_nm_index to wr_nm_index + 1
        end
        set wr_nm_upper to uppercase(wr_nm_text)
        if wr_nm_upper is "*" then
            give back "*"
        end
        give back wr_nm_upper
    end

    to _wr_normalize_methods(method, max_methods, max_length)
        set wr_nms_result to []
        if is_text(method) then
            if length(method) > max_length or length(bytes.from_text(method)) > max_length then
                _wr_fail("a method exceeds the configured length limit")
            end
            set wr_nms_result to push(wr_nms_result, _wr_normalize_method(_wr_trim_ascii_sp(method), max_length))
        else if is_list(method) then
            if length(method) is 0 then
                _wr_fail("a route needs at least one method")
            end
            if length(method) > max_methods then
                _wr_fail("a route exceeds the configured method count limit")
            end
            for each wr_nms_item in method
                if not is_text(wr_nms_item) then
                    _wr_fail("a route method must be text or a list of methods")
                end
                if length(wr_nms_item) > max_length or length(bytes.from_text(wr_nms_item)) > max_length then
                    _wr_fail("a method exceeds the configured length limit")
                end
                set wr_nms_result to push(wr_nms_result, _wr_normalize_method(_wr_trim_ascii_sp(wr_nms_item), max_length))
            end
        else
            _wr_fail("a route method must be text or a list of methods")
        end
        set wr_nms_unique to []
        set wr_nms_wildcard to no
        set wr_nms_seen to collections.defaultdict(no)
        for each wr_nms_name in wr_nms_result
            if wr_nms_name is "*" then
                set wr_nms_wildcard to yes
            else if collections.get(wr_nms_seen, wr_nms_name).value is not yes then
                set wr_nms_seen to collections.put(wr_nms_seen, wr_nms_name, yes)
                set wr_nms_unique to push(wr_nms_unique, wr_nms_name)
            end
        end
        if wr_nms_wildcard then
            give back ["*"]
        end
        if length(wr_nms_unique) is 0 then
            _wr_fail("a route needs at least one method")
        end
        give back wr_nms_unique
    end

    to _wr_parse_pattern(pattern, case_sensitive, max_pattern_length, max_segments, max_params)
        if not is_text(pattern) then
            _wr_fail("a route pattern must be text")
        end
        if length(pattern) > max_pattern_length or length(bytes.from_text(pattern)) > max_pattern_length then
            _wr_fail("a route pattern exceeds the configured length limit")
        end
        set wr_pp_text to _wr_require_text(pattern, "a route pattern")
        set wr_pp_text to _wr_trim_ascii_sp(wr_pp_text)
        if length(wr_pp_text) > max_pattern_length or length(bytes.from_text(wr_pp_text)) > max_pattern_length then
            _wr_fail("a route pattern exceeds the configured length limit")
        end
        if wr_pp_text is "" then
            set wr_pp_text to "/"
        end
        if not starts_with(wr_pp_text, "/") then
            set wr_pp_text to "/" + wr_pp_text
        end
        if length(wr_pp_text) > max_pattern_length or length(bytes.from_text(wr_pp_text)) > max_pattern_length then
            _wr_fail("a route pattern exceeds the configured length limit")
        end
        if text.contains(wr_pp_text, "#") then
            _wr_fail("a route pattern must not contain '#'")
        end
        if _wr_has_raw_space_or_backslash(wr_pp_text) then
            _wr_fail("a route pattern must not contain raw spaces or backslashes")
        end

        set wr_pp_parts to []
        for each wr_pp_part in text.split(wr_pp_text, "/")
            if wr_pp_part is not "" then
                set wr_pp_parts to push(wr_pp_parts, wr_pp_part)
                if length(wr_pp_parts) > max_segments then
                    _wr_fail("a route pattern exceeds the configured segment limit")
                end
            end
        end

        set wr_pp_segments to []
        set wr_pp_names to []
        set wr_pp_names_seen to collections.defaultdict(no)
        set wr_pp_static to 0
        set wr_pp_params to 0
        set wr_pp_wildcard to no
        set wr_pp_index to 0
        while wr_pp_index < length(wr_pp_parts)
            set wr_pp_part to wr_pp_parts[wr_pp_index]
            set wr_pp_is_last to wr_pp_index is length(wr_pp_parts) - 1
            if _wr_has_dot_segment(wr_pp_part) then
                _wr_fail("a route pattern must not contain dot segments")
            end
            if starts_with(wr_pp_part, ":") then
                set wr_pp_name to text.slice(wr_pp_part, 1, length(wr_pp_part) - 1)
                set wr_pp_optional to no
                if ends_with(wr_pp_name, "?") then
                    set wr_pp_optional to yes
                    set wr_pp_name to text.slice(wr_pp_name, 0, length(wr_pp_name) - 1)
                end
                if not _wr_valid_param_name(wr_pp_name) then
                    _wr_fail("invalid parameter name '" + wr_pp_name + "' in pattern '" + wr_pp_text + "'")
                end
                if collections.get(wr_pp_names_seen, wr_pp_name).value is yes then
                    _wr_fail("duplicate parameter name '" + wr_pp_name + "' in pattern '" + wr_pp_text + "'")
                end
                if wr_pp_optional and not wr_pp_is_last then
                    _wr_fail("an optional parameter must be the final pattern segment")
                end
                set wr_pp_names_seen to collections.put(wr_pp_names_seen, wr_pp_name, yes)
                set wr_pp_names to push(wr_pp_names, wr_pp_name)
                set wr_pp_params to wr_pp_params + 1
                if wr_pp_optional then
                    set wr_pp_segments to push(wr_pp_segments, {kind: "optional", name: wr_pp_name, value: "", key: ""})
                else
                    set wr_pp_segments to push(wr_pp_segments, {kind: "param", name: wr_pp_name, value: "", key: ""})
                end
            else if starts_with(wr_pp_part, "*") then
                if not wr_pp_is_last then
                    _wr_fail("a catch-all parameter must be the final pattern segment")
                end
                if wr_pp_wildcard then
                    _wr_fail("a route pattern may contain only one catch-all parameter")
                end
                set wr_pp_star_name to text.slice(wr_pp_part, 1, length(wr_pp_part) - 1)
                set wr_pp_star_bytes to bytes.from_text(wr_pp_star_name)
                set wr_pp_star_index to 0
                while wr_pp_star_index < length(wr_pp_star_bytes)
                    if wr_pp_star_bytes[wr_pp_star_index] is not 42 then
                        break
                    end
                    set wr_pp_star_index to wr_pp_star_index + 1
                end
                set wr_pp_name to text.slice(wr_pp_star_name, wr_pp_star_index, length(wr_pp_star_name) - wr_pp_star_index)
                if wr_pp_name is "" then
                    set wr_pp_name to "wildcard"
                end
                if not _wr_valid_param_name(wr_pp_name) then
                    _wr_fail("invalid catch-all name '" + wr_pp_name + "' in pattern '" + wr_pp_text + "'")
                end
                if collections.get(wr_pp_names_seen, wr_pp_name).value is yes then
                    _wr_fail("duplicate parameter name '" + wr_pp_name + "' in pattern '" + wr_pp_text + "'")
                end
                set wr_pp_names_seen to collections.put(wr_pp_names_seen, wr_pp_name, yes)
                set wr_pp_wildcard to yes
                set wr_pp_names to push(wr_pp_names, wr_pp_name)
                set wr_pp_params to wr_pp_params + 1
                set wr_pp_segments to push(wr_pp_segments, {kind: "wildcard", name: wr_pp_name, value: "", key: ""})
            else
                if text.contains(wr_pp_part, "?") then
                    _wr_fail("a static route segment must not contain '?'")
                end
                set wr_pp_static to wr_pp_static + 1
                set wr_pp_key to _wr_canonical_static_key(wr_pp_part, case_sensitive)
                set wr_pp_segments to push(wr_pp_segments, {kind: "static", name: "", value: wr_pp_part, key: wr_pp_key})
            end
            set wr_pp_index to wr_pp_index + 1
        end

        if length(wr_pp_segments) > max_segments then
            _wr_fail("a route pattern exceeds the configured segment limit")
        end
        if wr_pp_params > max_params then
            _wr_fail("a route pattern exceeds the configured parameter limit")
        end
        give back {
            pattern: wr_pp_text,
            segments: wr_pp_segments,
            param_names: wr_pp_names,
            static_count: wr_pp_static,
            param_count: wr_pp_params,
            has_wildcard: wr_pp_wildcard
        }
    end

    to _wr_hex_byte(byte)
        if byte >= 48 and byte <= 57 then
            give back byte - 48
        end
        if byte >= 65 and byte <= 70 then
            give back byte - 55
        end
        if byte >= 97 and byte <= 102 then
            give back byte - 87
        end
        give back nothing
    end

    to _wr_percent_escape_byte_at(byte_list, index)
        if index < 0 or index + 2 >= length(byte_list) then
            give back nothing
        end
        if byte_list[index] is not 37 then
            give back nothing
        end
        set wr_peba_high to _wr_hex_byte(byte_list[index + 1])
        set wr_peba_low to _wr_hex_byte(byte_list[index + 2])
        if wr_peba_high is nothing or wr_peba_low is nothing then
            give back nothing
        end
        give back wr_peba_high * 16 + wr_peba_low
    end

    to _wr_percent_is_continuation(byte)
        if byte is nothing then
            give back no
        end
        give back byte >= 128 and byte <= 191
    end

    to _wr_reject_invalid_percent_utf8(byte_list)
        // Every percent-encoded octet >= 0x80 must belong to a complete,
        // well-formed UTF-8 sequence made only of consecutive percent escapes.
        // Incomplete, overlong, surrogate, out-of-range and isolated
        // continuation octets all fail closed before any decoder can interpret
        // them differently. Malformed escape syntax (e.g. %ZZ or %) remains a
        // literal character and is handled by the caller's literal pass-through.
        set wr_ripu_total to length(byte_list)
        set wr_ripu_index to 0
        while wr_ripu_index < wr_ripu_total
            if byte_list[wr_ripu_index] is not 37 then
                set wr_ripu_index to wr_ripu_index + 1
            else
                set wr_ripu_lead to _wr_percent_escape_byte_at(byte_list, wr_ripu_index)
                if wr_ripu_lead is nothing then
                    set wr_ripu_index to wr_ripu_index + 1
                else if wr_ripu_lead < 128 then
                    set wr_ripu_index to wr_ripu_index + 3
                else
                    set wr_ripu_need to _wr_utf8_sequence_length(wr_ripu_lead)
                    if wr_ripu_need is nothing then
                        _wr_fail("invalid percent-encoded UTF-8 sequence")
                    end
                    if wr_ripu_need < 2 then
                        _wr_fail("invalid percent-encoded UTF-8 sequence")
                    end
                    if wr_ripu_index + wr_ripu_need * 3 > wr_ripu_total then
                        _wr_fail("invalid percent-encoded UTF-8 sequence")
                    end
                    set wr_ripu_candidate to []
                    set wr_ripu_cursor to wr_ripu_index
                    set wr_ripu_k to 0
                    while wr_ripu_k < wr_ripu_need
                        set wr_ripu_byte to _wr_percent_escape_byte_at(byte_list, wr_ripu_cursor)
                        if wr_ripu_byte is nothing then
                            _wr_fail("invalid percent-encoded UTF-8 sequence")
                        end
                        append("wr_ripu_candidate", wr_ripu_byte)
                        set wr_ripu_cursor to wr_ripu_cursor + 3
                        set wr_ripu_k to wr_ripu_k + 1
                    end
                    set wr_ripu_b1 to wr_ripu_candidate[1]
                    if wr_ripu_need is 2 then
                        if wr_ripu_b1 < 128 or wr_ripu_b1 > 191 then
                            _wr_fail("invalid percent-encoded UTF-8 sequence")
                        end
                    else if wr_ripu_need is 3 then
                        set wr_ripu_b2 to wr_ripu_candidate[2]
                        if wr_ripu_b1 < 128 or wr_ripu_b1 > 191 or wr_ripu_b2 < 128 or wr_ripu_b2 > 191 then
                            _wr_fail("invalid percent-encoded UTF-8 sequence")
                        end
                        if wr_ripu_lead is 224 and wr_ripu_b1 < 160 then
                            _wr_fail("invalid percent-encoded UTF-8 sequence")
                        end
                        if wr_ripu_lead is 237 and wr_ripu_b1 > 159 then
                            _wr_fail("invalid percent-encoded UTF-8 sequence")
                        end
                    else
                        set wr_ripu_b2 to wr_ripu_candidate[2]
                        set wr_ripu_b3 to wr_ripu_candidate[3]
                        if wr_ripu_b1 < 128 or wr_ripu_b1 > 191 or wr_ripu_b2 < 128 or wr_ripu_b2 > 191 or wr_ripu_b3 < 128 or wr_ripu_b3 > 191 then
                            _wr_fail("invalid percent-encoded UTF-8 sequence")
                        end
                        if wr_ripu_lead is 240 and wr_ripu_b1 < 144 then
                            _wr_fail("invalid percent-encoded UTF-8 sequence")
                        end
                        if wr_ripu_lead is 244 and wr_ripu_b1 > 143 then
                            _wr_fail("invalid percent-encoded UTF-8 sequence")
                        end
                    end
                    set wr_ripu_index to wr_ripu_cursor
                end
            end
        end
        give back yes
    end

    to _wr_bytes_to_text_or_nothing(byte_list)
        try
            give back bytes.text(byte_list)
        catch wr_bytes_problem
            give back nothing
        end
    end

    to _wr_utf8_sequence_length(byte)
        if byte < 128 then
            give back 1
        end
        if byte >= 194 and byte <= 223 then
            give back 2
        end
        if byte >= 224 and byte <= 239 then
            give back 3
        end
        if byte >= 240 and byte <= 244 then
            give back 4
        end
        give back nothing
    end

    to _wr_percent_decode_safe(value, preserve_separators)
        if text.index_of(value, "%") is nothing then
            give back value
        end
        set wr_pds_bytes to bytes.from_text(value)
        _wr_reject_invalid_percent_utf8(wr_pds_bytes)
        set wr_pds_total to length(wr_pds_bytes)
        set wr_pds_tokens to []
        set wr_pds_index to 0
        while wr_pds_index < wr_pds_total
            set wr_pds_byte to wr_pds_bytes[wr_pds_index]
            if wr_pds_byte is not 37 then
                append("wr_pds_tokens", {esc: no, byte: wr_pds_byte, high: 0, low: 0})
                set wr_pds_index to wr_pds_index + 1
            else
                set wr_pds_high to nothing
                set wr_pds_low to nothing
                if wr_pds_index + 2 < wr_pds_total then
                    set wr_pds_high to _wr_hex_byte(wr_pds_bytes[wr_pds_index + 1])
                    set wr_pds_low to _wr_hex_byte(wr_pds_bytes[wr_pds_index + 2])
                end
                if wr_pds_high is not nothing and wr_pds_low is not nothing then
                    append("wr_pds_tokens", {esc: yes, byte: wr_pds_high * 16 + wr_pds_low, high: wr_pds_bytes[wr_pds_index + 1], low: wr_pds_bytes[wr_pds_index + 2]})
                    set wr_pds_index to wr_pds_index + 3
                else
                    append("wr_pds_tokens", {esc: no, byte: 37, high: 0, low: 0})
                    set wr_pds_index to wr_pds_index + 1
                end
            end
        end

        set wr_pds_output to []
        set wr_pds_token_count to length(wr_pds_tokens)
        set wr_pds_index to 0
        while wr_pds_index < wr_pds_token_count
            set wr_pds_token to wr_pds_tokens[wr_pds_index]
            if wr_pds_token.esc is no then
                append("wr_pds_output", wr_pds_token.byte)
                set wr_pds_index to wr_pds_index + 1
            else
                set wr_pds_run_end to wr_pds_index
                while wr_pds_run_end < wr_pds_token_count
                    if wr_pds_tokens[wr_pds_run_end].esc is no then
                        break
                    end
                    set wr_pds_run_end to wr_pds_run_end + 1
                end
                set wr_pds_cursor to wr_pds_index
                while wr_pds_cursor < wr_pds_run_end
                    set wr_pds_token to wr_pds_tokens[wr_pds_cursor]
                    if preserve_separators is yes and wr_pds_token.byte is 47 then
                        append("wr_pds_output", 37)
                        append("wr_pds_output", 50)
                        append("wr_pds_output", 70)
                        set wr_pds_cursor to wr_pds_cursor + 1
                    else if preserve_separators is yes and wr_pds_token.byte is 92 then
                        append("wr_pds_output", 37)
                        append("wr_pds_output", 53)
                        append("wr_pds_output", 67)
                        set wr_pds_cursor to wr_pds_cursor + 1
                    else
                        set wr_pds_lead to wr_pds_token.byte
                        set wr_pds_need to _wr_utf8_sequence_length(wr_pds_lead)
                        set wr_pds_decoded to nothing
                        if wr_pds_need is not nothing then
                            if wr_pds_cursor + wr_pds_need <= wr_pds_run_end then
                                set wr_pds_candidate to []
                                set wr_pds_candidate_index to wr_pds_cursor
                                while wr_pds_candidate_index < wr_pds_cursor + wr_pds_need
                                    append("wr_pds_candidate", wr_pds_tokens[wr_pds_candidate_index].byte)
                                    set wr_pds_candidate_index to wr_pds_candidate_index + 1
                                end
                                set wr_pds_decoded to _wr_bytes_to_text_or_nothing(wr_pds_candidate)
                            end
                        end
                        if wr_pds_decoded is nothing then
                            append("wr_pds_output", 37)
                            append("wr_pds_output", wr_pds_token.high)
                            append("wr_pds_output", wr_pds_token.low)
                            set wr_pds_cursor to wr_pds_cursor + 1
                        else
                            if _wr_has_control_byte(wr_pds_decoded) or _wr_has_unicode_space(wr_pds_decoded) then
                                _wr_fail("percent-encoded control characters or Unicode whitespace are not allowed")
                            end
                            for each wr_pds_decoded_byte in bytes.from_text(wr_pds_decoded)
                                append("wr_pds_output", wr_pds_decoded_byte)
                            end
                            set wr_pds_cursor to wr_pds_cursor + wr_pds_need
                        end
                    end
                end
                set wr_pds_index to wr_pds_run_end
            end
        end
        give back bytes.text(wr_pds_output)
    end

    to _wr_sanitize_controls(value)
        set wr_sc_bytes to bytes.from_text(value)
        set wr_sc_total to length(wr_sc_bytes)
        set wr_sc_output to []
        set wr_sc_changed to no
        set wr_sc_index to 0
        while wr_sc_index < wr_sc_total
            set wr_sc_byte to wr_sc_bytes[wr_sc_index]
            if wr_sc_byte < 32 or wr_sc_byte is 127 then
                for each wr_sc_replacement_byte in bytes.from_text(WR_REPLACEMENT)
                    append("wr_sc_output", wr_sc_replacement_byte)
                end
                set wr_sc_changed to yes
                set wr_sc_index to wr_sc_index + 1
            else
                set wr_sc_sequence to 0
                if wr_sc_byte >= 194 then
                    set wr_sc_sequence to _wr_control_sequence_length(wr_sc_bytes, wr_sc_index)
                end
                if wr_sc_sequence > 0 then
                    for each wr_sc_replacement_byte in bytes.from_text(WR_REPLACEMENT)
                        append("wr_sc_output", wr_sc_replacement_byte)
                    end
                    set wr_sc_changed to yes
                    set wr_sc_index to wr_sc_index + wr_sc_sequence
                else
                    append("wr_sc_output", wr_sc_byte)
                    set wr_sc_index to wr_sc_index + 1
                end
            end
        end
        if wr_sc_changed is no then
            give back value
        end
        give back bytes.text(wr_sc_output)
    end

    to _wr_percent_decode(value)
        give back _wr_sanitize_controls(_wr_percent_decode_safe(value, no))
    end

    to _wr_percent_decode_capture(value, decode_separators)
        if decode_separators is yes then
            give back _wr_sanitize_controls(_wr_percent_decode_safe(value, no))
        end
        give back _wr_sanitize_controls(_wr_percent_decode_safe(value, yes))
    end

    to _wr_static_key_units(value, case_sensitive)
        // Decode the complete segment once, sanitize it as one text value, and
        // canonicalize case on that single value. Lowercasing decoded and
        // literal runs separately changes Unicode context-sensitive mappings
        // (for example Greek final sigma) and splits canonically equivalent
        // combining sequences.
        set wr_sku_decoded to _wr_percent_decode_safe(value, no)
        set wr_sku_clean to _wr_sanitize_controls(wr_sku_decoded)
        set wr_sku_text to wr_sku_clean
        if case_sensitive is no then
            set wr_sku_text to lowercase(wr_sku_clean)
        end
        set wr_sku_units to []
        for each wr_sku_byte in bytes.from_text(wr_sku_text)
            if wr_sku_byte is 47 then
                set wr_sku_units to push(wr_sku_units, 256)
            else if wr_sku_byte is 92 then
                set wr_sku_units to push(wr_sku_units, 257)
            else
                set wr_sku_units to push(wr_sku_units, wr_sku_byte)
            end
        end
        give back wr_sku_units
    end

    to _wr_canonical_static_key(value, case_sensitive)
        set wr_csk_units to _wr_static_key_units(value, case_sensitive)
        set wr_csk_parts to []
        for each wr_csk_unit in wr_csk_units
            set wr_csk_parts to push(wr_csk_parts, to_text(wr_csk_unit))
        end
        give back text.join(wr_csk_parts, ",")
    end

    to _wr_traversal_percent_bytes(source)
        set wr_tpb_has_percent to no
        set wr_tpb_scan to 0
        while wr_tpb_scan < length(source)
            if source[wr_tpb_scan] is 37 then
                set wr_tpb_has_percent to yes
                break
            end
            set wr_tpb_scan to wr_tpb_scan + 1
        end
        if wr_tpb_has_percent is no then
            give back source
        end
        set wr_tpb_out to []
        set wr_tpb_total to length(source)
        set wr_tpb_index to 0
        while wr_tpb_index < wr_tpb_total
            set wr_tpb_byte to source[wr_tpb_index]
            if wr_tpb_byte is 37 and wr_tpb_index + 2 < wr_tpb_total then
                set wr_tpb_high to _wr_hex_byte(source[wr_tpb_index + 1])
                set wr_tpb_low to _wr_hex_byte(source[wr_tpb_index + 2])
                if wr_tpb_high is not nothing and wr_tpb_low is not nothing then
                    set wr_tpb_out to push(wr_tpb_out, wr_tpb_high * 16 + wr_tpb_low)
                    set wr_tpb_index to wr_tpb_index + 3
                else
                    set wr_tpb_out to push(wr_tpb_out, 37)
                    set wr_tpb_index to wr_tpb_index + 1
                end
            else
                set wr_tpb_out to push(wr_tpb_out, wr_tpb_byte)
                set wr_tpb_index to wr_tpb_index + 1
            end
        end
        give back wr_tpb_out
    end

    to _wr_traversal_canonical_once(source)
        set wr_tco_decoded to _wr_traversal_percent_bytes(source)
        set wr_tco_changed to no
        if wr_tco_decoded is not source then
            set wr_tco_changed to yes
        end
        set wr_tco_out to []
        set wr_tco_total to length(wr_tco_decoded)
        set wr_tco_index to 0
        while wr_tco_index < wr_tco_total
            set wr_tco_b0 to wr_tco_decoded[wr_tco_index]
            if wr_tco_b0 < 128 then
                set wr_tco_out to push(wr_tco_out, wr_tco_b0)
                set wr_tco_index to wr_tco_index + 1
            else
                set wr_tco_matched to no
                set wr_tco_consume to 1
                set wr_tco_rep to nothing

                if wr_tco_b0 is 192 or wr_tco_b0 is 193 then
                    if wr_tco_index + 1 < wr_tco_total then
                        set wr_tco_b1 to wr_tco_decoded[wr_tco_index + 1]
                        if wr_tco_b1 >= 128 and wr_tco_b1 <= 191 then
                            set wr_tco_rep to [(wr_tco_b0 - 192) * 64 + (wr_tco_b1 - 128)]
                            set wr_tco_consume to 2
                            set wr_tco_matched to yes
                        end
                    end
                end

                if wr_tco_matched is no and wr_tco_b0 is 224 then
                    if wr_tco_index + 2 < wr_tco_total then
                        set wr_tco_b1 to wr_tco_decoded[wr_tco_index + 1]
                        set wr_tco_b2 to wr_tco_decoded[wr_tco_index + 2]
                        if wr_tco_b1 >= 128 and wr_tco_b1 <= 159 and wr_tco_b2 >= 128 and wr_tco_b2 <= 191 then
                            set wr_tco_value to (wr_tco_b1 - 128) * 64 + (wr_tco_b2 - 128)
                            if wr_tco_value <= 127 then
                                set wr_tco_rep to [wr_tco_value]
                                set wr_tco_consume to 3
                                set wr_tco_matched to yes
                            end
                        end
                    end
                end

                if wr_tco_matched is no and wr_tco_b0 is 240 then
                    if wr_tco_index + 3 < wr_tco_total then
                        set wr_tco_b1 to wr_tco_decoded[wr_tco_index + 1]
                        set wr_tco_b2 to wr_tco_decoded[wr_tco_index + 2]
                        set wr_tco_b3 to wr_tco_decoded[wr_tco_index + 3]
                        if wr_tco_b1 >= 128 and wr_tco_b1 <= 143 and wr_tco_b2 >= 128 and wr_tco_b2 <= 191 and wr_tco_b3 >= 128 and wr_tco_b3 <= 191 then
                            set wr_tco_value to (wr_tco_b1 - 128) * 4096 + (wr_tco_b2 - 128) * 64 + (wr_tco_b3 - 128)
                            if wr_tco_value <= 127 then
                                set wr_tco_rep to [wr_tco_value]
                                set wr_tco_consume to 4
                                set wr_tco_matched to yes
                            end
                        end
                    end
                end

                // Lead-byte indexed compatibility dispatch for fullwidth and
                // NFKC-compatible dot, slash, backslash and matrix delimiters.
                if wr_tco_matched is no then
                    if wr_tco_b0 is 239 and wr_tco_index + 2 < wr_tco_total then
                        set wr_tco_b1 to wr_tco_decoded[wr_tco_index + 1]
                        set wr_tco_b2 to wr_tco_decoded[wr_tco_index + 2]
                        if wr_tco_b1 is 188 then
                            if wr_tco_b2 is 133 or wr_tco_b2 is 142 or wr_tco_b2 is 143 or wr_tco_b2 is 155 or wr_tco_b2 is 188 then
                                set wr_tco_matched to yes
                                set wr_tco_consume to 3
                                if wr_tco_b2 is 133 then
                                    set wr_tco_rep to [37]
                                else if wr_tco_b2 is 142 then
                                    set wr_tco_rep to [46]
                                else if wr_tco_b2 is 143 then
                                    set wr_tco_rep to [47]
                                else if wr_tco_b2 is 155 then
                                    set wr_tco_rep to [59]
                                else
                                    set wr_tco_rep to [92]
                                end
                            end
                        else if wr_tco_b1 is 185 then
                            if wr_tco_b2 is 146 or wr_tco_b2 is 148 or wr_tco_b2 is 168 or wr_tco_b2 is 170 then
                                set wr_tco_matched to yes
                                set wr_tco_consume to 3
                                if wr_tco_b2 is 170 then
                                    set wr_tco_rep to [37]
                                else if wr_tco_b2 is 146 then
                                    set wr_tco_rep to [46]
                                else if wr_tco_b2 is 148 then
                                    set wr_tco_rep to [59]
                                else
                                    set wr_tco_rep to [92]
                                end
                            end
                        else if wr_tco_b1 is 189 and wr_tco_b2 is 161 then
                            set wr_tco_matched to yes
                            set wr_tco_consume to 3
                            set wr_tco_rep to [46]
                        end
                    else if wr_tco_b0 is 227 and wr_tco_index + 2 < wr_tco_total then
                        if wr_tco_decoded[wr_tco_index + 1] is 128 and wr_tco_decoded[wr_tco_index + 2] is 130 then
                            set wr_tco_matched to yes
                            set wr_tco_consume to 3
                            set wr_tco_rep to [46]
                        end
                    else if wr_tco_b0 is 226 and wr_tco_index + 2 < wr_tco_total then
                        set wr_tco_b1 to wr_tco_decoded[wr_tco_index + 1]
                        set wr_tco_b2 to wr_tco_decoded[wr_tco_index + 2]
                        if wr_tco_b1 is 128 then
                            if wr_tco_b2 is 164 or wr_tco_b2 is 165 or wr_tco_b2 is 166 or wr_tco_b2 is 167 then
                                set wr_tco_matched to yes
                                set wr_tco_consume to 3
                                if wr_tco_b2 is 165 then
                                    set wr_tco_rep to [46, 46]
                                else if wr_tco_b2 is 166 then
                                    set wr_tco_rep to [46, 46, 46]
                                else
                                    set wr_tco_rep to [46]
                                end
                            end
                        else if wr_tco_b1 is 136 and wr_tco_b2 is 149 then
                            set wr_tco_matched to yes
                            set wr_tco_consume to 3
                            set wr_tco_rep to [47]
                        else if wr_tco_b1 is 129 and wr_tco_b2 is 132 then
                            set wr_tco_matched to yes
                            set wr_tco_consume to 3
                            set wr_tco_rep to [47]
                        else if wr_tco_b1 is 167 then
                            if wr_tco_b2 is 184 then
                                set wr_tco_matched to yes
                                set wr_tco_consume to 3
                                set wr_tco_rep to [47]
                            else if wr_tco_b2 is 181 then
                                set wr_tco_matched to yes
                                set wr_tco_consume to 3
                                set wr_tco_rep to [92]
                            end
                        end
                    else if wr_tco_b0 is 205 and wr_tco_index + 1 < wr_tco_total then
                        if wr_tco_decoded[wr_tco_index + 1] is 190 then
                            set wr_tco_matched to yes
                            set wr_tco_consume to 2
                            set wr_tco_rep to [59]
                        end
                    end
                end

                if wr_tco_matched then
                    for each wr_tco_replacement_byte in wr_tco_rep
                        set wr_tco_out to push(wr_tco_out, wr_tco_replacement_byte)
                    end
                    set wr_tco_index to wr_tco_index + wr_tco_consume
                    set wr_tco_changed to yes
                else
                    set wr_tco_out to push(wr_tco_out, wr_tco_b0)
                    set wr_tco_index to wr_tco_index + 1
                end
            end
        end
        if wr_tco_changed is no then
            give back source
        end
        give back wr_tco_out
    end

    to _wr_has_dot_segment_bytes(byte_list)
        set wr_hdsb_total to length(byte_list)
        set wr_hdsb_segment_length to 0
        set wr_hdsb_first to -1
        set wr_hdsb_second to -1
        set wr_hdsb_semicolon to no
        set wr_hdsb_index to 0
        while wr_hdsb_index <= wr_hdsb_total
            set wr_hdsb_split to no
            if wr_hdsb_index is wr_hdsb_total then
                set wr_hdsb_split to yes
            else
                set wr_hdsb_byte to byte_list[wr_hdsb_index]
                if wr_hdsb_byte is 47 or wr_hdsb_byte is 92 then
                    set wr_hdsb_split to yes
                end
            end
            if wr_hdsb_split then
                if wr_hdsb_segment_length is 1 and wr_hdsb_first is 46 then
                    give back yes
                end
                if wr_hdsb_segment_length is 2 and wr_hdsb_first is 46 and wr_hdsb_second is 46 then
                    give back yes
                end
                set wr_hdsb_segment_length to 0
                set wr_hdsb_first to -1
                set wr_hdsb_second to -1
                set wr_hdsb_semicolon to no
            else
                if wr_hdsb_byte is 59 then
                    set wr_hdsb_semicolon to yes
                else if wr_hdsb_semicolon is no then
                    if wr_hdsb_segment_length is 0 then
                        set wr_hdsb_first to wr_hdsb_byte
                    else if wr_hdsb_segment_length is 1 then
                        set wr_hdsb_second to wr_hdsb_byte
                    end
                    set wr_hdsb_segment_length to wr_hdsb_segment_length + 1
                end
            end
            set wr_hdsb_index to wr_hdsb_index + 1
        end
        give back no
    end

    to _wr_has_dot_segment(value)
        set wr_hds_bytes to bytes.from_text(value)
        set wr_hds_budget to length(wr_hds_bytes) * 8 + 64
        set wr_hds_pass to 0
        while wr_hds_pass < WR_MAX_DECODE_PASSES
            set wr_hds_cost to length(wr_hds_bytes) + 1
            if wr_hds_budget < wr_hds_cost then
                give back yes
            end
            set wr_hds_budget to wr_hds_budget - wr_hds_cost
            set wr_hds_canonical to _wr_traversal_canonical_once(wr_hds_bytes)
            if _wr_has_dot_segment_bytes(wr_hds_canonical) then
                give back yes
            end
            if wr_hds_canonical is wr_hds_bytes then
                give back no
            end
            set wr_hds_bytes to wr_hds_canonical
            set wr_hds_pass to wr_hds_pass + 1
        end
        give back yes
    end

    to _wr_path_only(path, max_path_length)
        if not is_text(path) then
            _wr_fail("a request path must be text")
        end
        if length(path) > max_path_length or length(bytes.from_text(path)) > max_path_length then
            _wr_fail("a request path exceeds the configured length limit")
        end
        if text.contains(path, WR_NUL) then
            _wr_fail("a request path must not contain a NUL character")
        end
        if _wr_has_control_byte(path) and not _wr_has_unicode_space(path) then
            _wr_fail("a request path must not contain control or Unicode format characters")
        end
        set wr_po_text to path
        set wr_po_cut to nothing
        set wr_po_question to text.index_of(wr_po_text, "?")
        if wr_po_question is not nothing then
            set wr_po_cut to wr_po_question
        end
        set wr_po_hash to text.index_of(wr_po_text, "#")
        if wr_po_hash is not nothing then
            if wr_po_cut is nothing then
                set wr_po_cut to wr_po_hash
            else if wr_po_hash < wr_po_cut then
                set wr_po_cut to wr_po_hash
            end
        end
        if wr_po_cut is not nothing then
            set wr_po_text to text.slice(wr_po_text, 0, wr_po_cut)
        end
        set wr_po_text to _wr_require_text(wr_po_text, "a request path")
        if length(wr_po_text) > max_path_length or length(bytes.from_text(wr_po_text)) > max_path_length then
            _wr_fail("a request path exceeds the configured length limit")
        end
        if _wr_has_raw_space_or_backslash(wr_po_text) then
            _wr_fail("a request path must not contain raw spaces or backslashes")
        end
        if not starts_with(wr_po_text, "/") then
            _wr_fail("a request path must be origin-form starting with '/'")
        end
        if text.contains(wr_po_text, "//") then
            _wr_fail("a request path must not contain repeated slashes")
        end
        if length(wr_po_text) > 1 and ends_with(wr_po_text, "/") then
            _wr_fail("a request path must not contain a trailing slash")
        end
        give back wr_po_text
    end

    to _wr_canonical_path(segments)
        if length(segments) is 0 then
            give back "/"
        end
        give back "/" + text.join(segments, "/")
    end

    to _wr_looks_like_path(value)
        if not is_text(value) then
            give back no
        end
        if _wr_is_method_token(value) then
            give back no
        end
        if value is "" then
            give back yes
        end
        if starts_with(value, "/") then
            give back yes
        end
        if text.contains(value, "/") or text.contains(value, "?") or text.contains(value, "#") then
            give back yes
        end
        give back no
    end

    to _wr_is_known_method(value)
        if not _wr_is_method_token(value) then
            give back no
        end
        give back uppercase(_wr_trim_ascii_sp(value)) is in WR_KNOWN_METHODS
    end

    to _wr_first_static_key(route)
        if length(route.segments) is 0 then
            give back nothing
        end
        set wr_fsk_first to route.segments[0]
        if wr_fsk_first.kind is not "static" then
            give back nothing
        end
        give back wr_fsk_first.key
    end

    to _wr_better(score, static_count, param_count, has_wildcard, order, best_score, best_static, best_param, best_wildcard, best_order, has_best)
        if has_best is no then
            give back yes
        end
        if score > best_score then
            give back yes
        end
        if score < best_score then
            give back no
        end
        if static_count > best_static then
            give back yes
        end
        if static_count < best_static then
            give back no
        end
        if param_count < best_param then
            give back yes
        end
        if param_count > best_param then
            give back no
        end
        if has_wildcard is no and best_wildcard is yes then
            give back yes
        end
        if has_wildcard is yes and best_wildcard is no then
            give back no
        end
        if order < best_order then
            give back yes
        end
        give back no
    end

    to _wr_build_params(names, captures)
        set wr_bp_values to []
        for each wr_bp_capture in captures
            set wr_bp_values to push(wr_bp_values, wr_bp_capture[1])
        end
        give back collections.namedtuple(names, wr_bp_values)
    end

    to _wr_match_segments(route, request_raw, request_keys, request_captures)
        set wr_ms_pattern to route.segments
        set wr_ms_pattern_count to length(wr_ms_pattern)
        set wr_ms_request_count to length(request_raw)
        set wr_ms_has_wildcard to no
        set wr_ms_has_optional to no
        if wr_ms_pattern_count > 0 then
            set wr_ms_last to wr_ms_pattern[wr_ms_pattern_count - 1]
            if wr_ms_last.kind is "wildcard" then
                set wr_ms_has_wildcard to yes
            else if wr_ms_last.kind is "optional" then
                set wr_ms_has_optional to yes
            end
        end

        set wr_ms_required to wr_ms_pattern_count
        if wr_ms_has_wildcard or wr_ms_has_optional then
            set wr_ms_required to wr_ms_pattern_count - 1
        end

        if wr_ms_has_wildcard then
            if wr_ms_request_count < wr_ms_required then
                give back {matched: no}
            end
        else if wr_ms_has_optional then
            if wr_ms_request_count < wr_ms_required or wr_ms_request_count > wr_ms_required + 1 then
                give back {matched: no}
            end
        else
            if wr_ms_request_count is not wr_ms_pattern_count then
                give back {matched: no}
            end
        end

        set wr_ms_captures to []
        set wr_ms_raw_captures to []
        set wr_ms_score to 0
        set wr_ms_static to 0
        set wr_ms_index to 0
        while wr_ms_index < wr_ms_required
            set wr_ms_part to wr_ms_pattern[wr_ms_index]
            if wr_ms_part.kind is "static" then
                if wr_ms_part.key is not request_keys[wr_ms_index] then
                    give back {matched: no}
                end
                set wr_ms_score to wr_ms_score + 4
                set wr_ms_static to wr_ms_static + 1
            else
                set wr_ms_captures to push(wr_ms_captures, [wr_ms_part.name, request_captures[wr_ms_index]])
                set wr_ms_raw_captures to push(wr_ms_raw_captures, [wr_ms_part.name, request_raw[wr_ms_index]])
                set wr_ms_score to wr_ms_score + 2
            end
            set wr_ms_index to wr_ms_index + 1
        end

        if wr_ms_has_wildcard then
            set wr_ms_wildcard to wr_ms_pattern[wr_ms_pattern_count - 1]
            set wr_ms_rest_decoded to []
            set wr_ms_rest_raw to []
            set wr_ms_rest_index to wr_ms_required
            while wr_ms_rest_index < wr_ms_request_count
                set wr_ms_rest_capture to request_captures[wr_ms_rest_index]
                if text.contains(wr_ms_rest_capture, "/") or text.contains(wr_ms_rest_capture, bytes.text([92])) then
                    give back {matched: no}
                end
                set wr_ms_rest_decoded to push(wr_ms_rest_decoded, wr_ms_rest_capture)
                set wr_ms_rest_raw to push(wr_ms_rest_raw, request_raw[wr_ms_rest_index])
                set wr_ms_rest_index to wr_ms_rest_index + 1
            end
            set wr_ms_captures to push(wr_ms_captures, [wr_ms_wildcard.name, text.join(wr_ms_rest_decoded, "/")])
            set wr_ms_raw_captures to push(wr_ms_raw_captures, [wr_ms_wildcard.name, text.join(wr_ms_rest_raw, "/")])
            if length(wr_ms_rest_decoded) > 0 then
                set wr_ms_score to wr_ms_score + 1
            end
        else if wr_ms_has_optional then
            set wr_ms_optional to wr_ms_pattern[wr_ms_pattern_count - 1]
            if wr_ms_request_count is wr_ms_required + 1 then
                set wr_ms_captures to push(wr_ms_captures, [wr_ms_optional.name, request_captures[wr_ms_required]])
                set wr_ms_raw_captures to push(wr_ms_raw_captures, [wr_ms_optional.name, request_raw[wr_ms_required]])
                set wr_ms_score to wr_ms_score + 2
            else
                set wr_ms_captures to push(wr_ms_captures, [wr_ms_optional.name, nothing])
                set wr_ms_raw_captures to push(wr_ms_raw_captures, [wr_ms_optional.name, nothing])
            end
        end

        give back {
            matched: yes,
            captures: wr_ms_captures,
            raw_captures: wr_ms_raw_captures,
            score: wr_ms_score,
            static_count: wr_ms_static
        }
    end

    to _wr_route_method(route, method)
        if "*" is in route.methods then
            give back method
        end
        if method is in route.methods then
            give back method
        end
        if method is "HEAD" and "GET" is in route.methods then
            give back "GET"
        end
        give back nothing
    end

    to _wr_route_view(route)
        // Matching exposes a shallow route view. Handlers/names are immutable
        // values from the router's perspective, so traversing (and duplicating)
        // potentially 100000-node handlers on every request is unnecessary and
        // would turn route matching into a per-request CPU/memory amplifier.
        set wr_rv_methods to []
        for each wr_rv_method in route.methods
            set wr_rv_methods to push(wr_rv_methods, wr_rv_method)
        end
        set wr_rv_segments to []
        for each wr_rv_segment in route.segments
            set wr_rv_segments to push(wr_rv_segments, {
                kind: wr_rv_segment.kind,
                name: wr_rv_segment.name,
                value: wr_rv_segment.value,
                key: wr_rv_segment.key
            })
        end
        set wr_rv_names to []
        for each wr_rv_name in route.param_names
            set wr_rv_names to push(wr_rv_names, wr_rv_name)
        end
        give back {
            methods: wr_rv_methods,
            pattern: route.pattern,
            segments: wr_rv_segments,
            param_names: wr_rv_names,
            static_count: route.static_count,
            param_count: route.param_count,
            has_wildcard: route.has_wildcard,
            handler: route.handler,
            name: route.name,
            order: route.order
        }
    end

    to _wr_trie_copy_node(node)
        give back {
            routes: node.routes,
            wildcard_routes: node.wildcard_routes,
            optional_routes: node.optional_routes,
            static_children: node.static_children,
            param_child: node.param_child
        }
    end

    to _wr_new_trie_node()
        give back {
            routes: [],
            wildcard_routes: [],
            optional_routes: [],
            static_children: _wr_map_empty_index(),
            param_child: nothing
        }
    end

    to _wr_trie_add_route(root, route)
        set wr_tar_segments to route.segments
        set wr_tar_count to length(wr_tar_segments)
        if wr_tar_count is 0 then
            set wr_tar_root to _wr_trie_copy_node(root)
            set wr_tar_root.routes to push(root.routes, route)
            give back wr_tar_root
        end
        set wr_tar_last to wr_tar_segments[wr_tar_count - 1]
        set wr_tar_store_length to wr_tar_count
        if wr_tar_last.kind is "wildcard" or wr_tar_last.kind is "optional" then
            set wr_tar_store_length to wr_tar_count - 1
        end
        set wr_tar_nodes to [root]
        set wr_tar_edges to []
        set wr_tar_index to 0
        while wr_tar_index < wr_tar_store_length
            set wr_tar_parent_node to wr_tar_nodes[length(wr_tar_nodes) - 1]
            set wr_tar_segment to wr_tar_segments[wr_tar_index]
            set wr_tar_child_node to nothing
            if wr_tar_segment.kind is "static" then
                set wr_tar_child_node to _wr_map_get(wr_tar_parent_node.static_children, wr_tar_segment.key)
                if wr_tar_child_node is nothing then
                    set wr_tar_child_node to _wr_new_trie_node()
                end
                set wr_tar_edges to push(wr_tar_edges, {kind: "static", key: wr_tar_segment.key})
            else
                set wr_tar_child_node to wr_tar_parent_node.param_child
                if wr_tar_child_node is nothing then
                    set wr_tar_child_node to _wr_new_trie_node()
                end
                set wr_tar_edges to push(wr_tar_edges, {kind: "param", key: ""})
            end
            set wr_tar_nodes to push(wr_tar_nodes, wr_tar_child_node)
            set wr_tar_index to wr_tar_index + 1
        end
        set wr_tar_leaf to wr_tar_nodes[length(wr_tar_nodes) - 1]
        set wr_tar_new_leaf to _wr_trie_copy_node(wr_tar_leaf)
        if wr_tar_last.kind is "wildcard" then
            set wr_tar_new_leaf.wildcard_routes to push(wr_tar_leaf.wildcard_routes, route)
        else if wr_tar_last.kind is "optional" then
            set wr_tar_new_leaf.optional_routes to push(wr_tar_leaf.optional_routes, route)
        else
            set wr_tar_new_leaf.routes to push(wr_tar_leaf.routes, route)
        end
        set wr_tar_child to wr_tar_new_leaf
        set wr_tar_index to length(wr_tar_edges) - 1
        while wr_tar_index >= 0
            set wr_tar_edge to wr_tar_edges[wr_tar_index]
            set wr_tar_parent_node to wr_tar_nodes[wr_tar_index]
            set wr_tar_new_parent to _wr_trie_copy_node(wr_tar_parent_node)
            if wr_tar_edge.kind is "static" then
                set wr_tar_new_parent.static_children to _wr_map_put(wr_tar_parent_node.static_children, wr_tar_edge.key, wr_tar_child)
            else
                set wr_tar_new_parent.param_child to wr_tar_child
            end
            set wr_tar_child to wr_tar_new_parent
            set wr_tar_index to wr_tar_index - 1
        end
        give back wr_tar_child
    end

    to _wr_index_route(state, route)
        if "route_trie" is in keys(state) and is_record(state.route_trie) then
            set state.route_trie to _wr_trie_add_route(state.route_trie, route)
        end
        give back state
    end

    to _wr_collect_matching_routes(root, request_keys)
        set wr_cmr_needed to length(request_keys)
        set wr_cmr_candidates to []
        set wr_cmr_frontier to [root]
        set wr_cmr_depth to 0
        set wr_cmr_nodes to 0
        while length(wr_cmr_frontier) > 0
            set wr_cmr_next to []
            for each wr_cmr_node in wr_cmr_frontier
                set wr_cmr_nodes to wr_cmr_nodes + 1
                if wr_cmr_nodes > WR_MATCH_MAX_TRIE_NODES then
                    _wr_fail("request matching exceeds the configured trie node budget")
                end
                for each wr_cmr_wildcard in wr_cmr_node.wildcard_routes
                    set wr_cmr_candidates to push(wr_cmr_candidates, wr_cmr_wildcard)
                    if length(wr_cmr_candidates) > WR_MATCH_MAX_CANDIDATES then
                        _wr_fail("request matching exceeds the configured candidate budget")
                    end
                end
                if wr_cmr_depth is wr_cmr_needed then
                    for each wr_cmr_exact in wr_cmr_node.routes
                        set wr_cmr_candidates to push(wr_cmr_candidates, wr_cmr_exact)
                        if length(wr_cmr_candidates) > WR_MATCH_MAX_CANDIDATES then
                            _wr_fail("request matching exceeds the configured candidate budget")
                        end
                    end
                end
                if wr_cmr_depth is wr_cmr_needed or wr_cmr_depth + 1 is wr_cmr_needed then
                    for each wr_cmr_optional in wr_cmr_node.optional_routes
                        set wr_cmr_candidates to push(wr_cmr_candidates, wr_cmr_optional)
                        if length(wr_cmr_candidates) > WR_MATCH_MAX_CANDIDATES then
                            _wr_fail("request matching exceeds the configured candidate budget")
                        end
                    end
                end
                if wr_cmr_depth < wr_cmr_needed then
                    if wr_cmr_node.param_child is not nothing then
                        set wr_cmr_next to push(wr_cmr_next, wr_cmr_node.param_child)
                    end
                    set wr_cmr_static_child to _wr_map_get(wr_cmr_node.static_children, request_keys[wr_cmr_depth])
                    if wr_cmr_static_child is not nothing then
                        set wr_cmr_next to push(wr_cmr_next, wr_cmr_static_child)
                    end
                end
            end
            set wr_cmr_frontier to wr_cmr_next
            set wr_cmr_depth to wr_cmr_depth + 1
        end
        give back wr_cmr_candidates
    end

    to _wr_derive_state(state, routes, capability, total_segments, route_trie, public_routes, routes_fingerprint)
        set wr_ds_origin to capability
        if "snapshot_origin" is in keys(state) then
            set wr_ds_origin to state.snapshot_origin
        end
        give back {
            id: state.id,
            generation: state.generation,
            capability: capability,
            snapshot_origin: wr_ds_origin,
            routes_fingerprint: routes_fingerprint,
            routes: routes,
            public_routes: public_routes,
            route_count: length(routes),
            case_sensitive: state.case_sensitive,
            decode_separators: state.decode_separators,
            max_pattern_length: state.max_pattern_length,
            max_path_length: state.max_path_length,
            max_segments: state.max_segments,
            max_params: state.max_params,
            max_routes: state.max_routes,
            max_total_segments: state.max_total_segments,
            total_segments: total_segments,
            max_methods: state.max_methods,
            max_method_length: state.max_method_length,
            route_trie: route_trie
        }
    end

    to _wr_clone_state(state)
        set wr_cs_routes to []
        set wr_cs_public_routes to []
        for each wr_cs_route in state.routes
            set wr_cs_route_copy to _wr_copy_route(wr_cs_route)
            set wr_cs_routes to push(wr_cs_routes, wr_cs_route_copy)
            set wr_cs_public_routes to push(wr_cs_public_routes, _wr_copy_route(wr_cs_route_copy))
        end
        set wr_cs_origin to _wr_snapshot_origin_of(state)
        set wr_cs_clone to {
            id: state.id,
            generation: state.generation,
            capability: state.capability,
            snapshot_origin: wr_cs_origin,
            routes_fingerprint: state.routes_fingerprint,
            routes: wr_cs_routes,
            public_routes: wr_cs_public_routes,
            route_count: length(wr_cs_routes),
            case_sensitive: state.case_sensitive,
            decode_separators: state.decode_separators,
            max_pattern_length: state.max_pattern_length,
            max_path_length: state.max_path_length,
            max_segments: state.max_segments,
            max_params: state.max_params,
            max_routes: state.max_routes,
            max_total_segments: state.max_total_segments,
            total_segments: state.total_segments,
            max_methods: state.max_methods,
            max_method_length: state.max_method_length,
            route_trie: _wr_new_trie_node()
        }
        for each wr_cs_route in wr_cs_routes
            set wr_cs_clone to _wr_index_route(wr_cs_clone, wr_cs_route)
        end
        give back wr_cs_clone
    end

    to new_router(options)
        set wr_new_options to options
        if wr_new_options is nothing then
            set wr_new_options to {}
        end
        if not is_record(wr_new_options) then
            _wr_fail("new_router options must be a record")
        end
        if _wr_states.count >= WR_MAX_ACTIVE_ROUTERS then
            _wr_fail("router registry limit reached; release routers before creating more")
        end
        set wr_new_case_sensitive to _wr_yes_no(_wr_option(wr_new_options, "case_sensitive", yes), "case_sensitive")
        set wr_new_decode_separators to _wr_yes_no(_wr_option(wr_new_options, "decode_separators", no), "decode_separators")
        set wr_new_max_pattern_length to _wr_limit_value(wr_new_options, "max_pattern_length", WR_DEFAULT_MAX_PATTERN_LENGTH, WR_MAX_PATTERN_LENGTH)
        set wr_new_max_path_length to _wr_limit_value(wr_new_options, "max_path_length", WR_DEFAULT_MAX_PATH_LENGTH, WR_MAX_PATH_LENGTH)
        set wr_new_max_segments to _wr_limit_value(wr_new_options, "max_segments", WR_DEFAULT_MAX_SEGMENTS, WR_MAX_SEGMENTS)
        set wr_new_max_params to _wr_limit_value(wr_new_options, "max_params", WR_DEFAULT_MAX_PARAMS, WR_MAX_PARAMS)
        set wr_new_max_routes to _wr_limit_value(wr_new_options, "max_routes", WR_DEFAULT_MAX_ROUTES, WR_MAX_ROUTES)
        set wr_new_max_total_segments to _wr_limit_alias_value(wr_new_options, "max_total_segments", ["max_index_nodes", "max_total_nodes", "max_segments_total"], WR_DEFAULT_MAX_TOTAL_SEGMENTS, WR_MAX_TOTAL_SEGMENTS)
        set wr_new_max_methods to _wr_limit_value(wr_new_options, "max_methods", WR_DEFAULT_MAX_METHODS, WR_MAX_METHODS)
        set wr_new_max_method_length to _wr_limit_value(wr_new_options, "max_method_length", WR_DEFAULT_MAX_METHOD_LENGTH, WR_MAX_METHOD_LENGTH)
        set wr_new_reusable to _wr_reusable_id_state()
        if wr_new_reusable is nothing then
            set wr_new_id to _wr_next_id
            set wr_new_generation to 1
            set _wr_next_id to _wr_next_id + 1
            set _wr_id_states to _wr_put_id_state({id: wr_new_id, generation: wr_new_generation, released: no})
        else
            set wr_new_id to wr_new_reusable.id
            set wr_new_generation to wr_new_reusable.generation + 1
            set _wr_released_ids to take(_wr_released_ids, length(_wr_released_ids) - 1)
            set _wr_id_states to _wr_put_id_state({id: wr_new_id, generation: wr_new_generation, released: no})
        end
        set wr_new_capability to _wr_mint_capability(wr_new_id, wr_new_generation)
        set wr_new_router to {
            id: wr_new_id,
            generation: wr_new_generation,
            capability: wr_new_capability,
            snapshot_origin: wr_new_capability,
            routes_fingerprint: _wr_empty_routes_fingerprint(),
            routes: [],
            public_routes: [],
            route_count: 0,
            case_sensitive: wr_new_case_sensitive,
            decode_separators: wr_new_decode_separators,
            max_pattern_length: wr_new_max_pattern_length,
            max_path_length: wr_new_max_path_length,
            max_segments: wr_new_max_segments,
            max_params: wr_new_max_params,
            max_routes: wr_new_max_routes,
            max_total_segments: wr_new_max_total_segments,
            total_segments: 0,
            max_methods: wr_new_max_methods,
            max_method_length: wr_new_max_method_length,
            route_trie: _wr_new_trie_node()
        }
        _wr_store_state(wr_new_router)
        give back _wr_public_router(wr_new_router)
    end

    to add_route(router, method, pattern, handler, name)
        set wr_ar_method to method
        set wr_ar_pattern to pattern
        set wr_ar_handler to handler
        set wr_ar_name to name
        if is_record(method) and pattern is nothing then
            set wr_ar_spec to method
            if not ("method" is in keys(wr_ar_spec)) then
                _wr_fail("a route record needs a method")
            end
            if "path" is in keys(wr_ar_spec) then
                set wr_ar_pattern to wr_ar_spec.path
            else if "pattern" is in keys(wr_ar_spec) then
                set wr_ar_pattern to wr_ar_spec.pattern
            else
                _wr_fail("a route record needs a path")
            end
            if not ("handler" is in keys(wr_ar_spec)) then
                _wr_fail("a route needs a handler")
            end
            set wr_ar_method to wr_ar_spec.method
            set wr_ar_handler to wr_ar_spec.handler
            if "name" is in keys(wr_ar_spec) then
                set wr_ar_name to wr_ar_spec.name
            else
                set wr_ar_name to nothing
            end
        else if wr_ar_handler is nothing and is_text(wr_ar_method) and _wr_looks_like_path(wr_ar_method) then
            if wr_ar_pattern is nothing then
                _wr_fail("a short-form route needs a handler")
            end
            set wr_ar_handler to wr_ar_pattern
            set wr_ar_pattern to wr_ar_method
            set wr_ar_method to "GET"
        end
        if wr_ar_handler is nothing then
            _wr_fail("a route needs a non-nil handler")
        end

        set wr_ar_resolved to _wr_resolve_router(router)
        set wr_ar_state to wr_ar_resolved.state
        if length(wr_ar_state.routes) >= wr_ar_state.max_routes then
            _wr_fail("a router exceeds the configured route limit")
        end
        set wr_ar_methods to _wr_normalize_methods(wr_ar_method, wr_ar_state.max_methods, wr_ar_state.max_method_length)
        set wr_ar_parsed to _wr_parse_pattern(wr_ar_pattern, wr_ar_state.case_sensitive, wr_ar_state.max_pattern_length, wr_ar_state.max_segments, wr_ar_state.max_params)
        set wr_ar_segment_count to length(wr_ar_parsed.segments)
        if wr_ar_state.total_segments + wr_ar_segment_count > wr_ar_state.max_total_segments then
            _wr_fail("a router exceeds the configured aggregate segment limit")
        end
        set wr_ar_route to {
            methods: wr_ar_methods,
            pattern: wr_ar_parsed.pattern,
            segments: wr_ar_parsed.segments,
            param_names: wr_ar_parsed.param_names,
            static_count: wr_ar_parsed.static_count,
            param_count: wr_ar_parsed.param_count,
            has_wildcard: wr_ar_parsed.has_wildcard,
            handler: _wr_deep_copy(wr_ar_handler),
            name: _wr_deep_copy(wr_ar_name),
            order: _wr_next_order
        }
        set wr_ar_public_route to _wr_copy_route(wr_ar_route)
        // Index into a fresh persistent route trie first. Nothing on the live
        // or snapshot state is mutated until the candidate state has been
        // stored successfully, so any indexing/map failure rolls back cleanly.
        set wr_ar_trie to _wr_new_trie_node()
        if "route_trie" is in keys(wr_ar_state) and is_record(wr_ar_state.route_trie) then
            set wr_ar_trie to _wr_trie_add_route(wr_ar_state.route_trie, wr_ar_route)
        end
        set wr_ar_capability to wr_ar_state.capability
        if wr_ar_resolved.live is no then
            set wr_ar_capability to _wr_mint_capability(wr_ar_state.id, wr_ar_state.generation)
        end
        set wr_ar_public_routes to push(wr_ar_state.public_routes, wr_ar_public_route)
        set wr_ar_fingerprint to _wr_extend_routes_fingerprint(wr_ar_state.routes_fingerprint, wr_ar_route)
        if wr_ar_fingerprint is nothing then
            _wr_fail("route handler or name must not contain non-finite numbers")
        end
        set wr_ar_candidate to _wr_derive_state(wr_ar_state, push(wr_ar_state.routes, wr_ar_route), wr_ar_capability, wr_ar_state.total_segments + wr_ar_segment_count, wr_ar_trie, wr_ar_public_routes, wr_ar_fingerprint)
        if wr_ar_resolved.live is yes then
            _wr_store_state(wr_ar_candidate)
        else
            _wr_store_snapshot(wr_ar_candidate, no)
        end
        set _wr_next_order to _wr_next_order + 1
        give back _wr_public_router(wr_ar_candidate)
    end

    to _wr_split_segments_limited(path, max_length, max_segments)
        if not is_text(path) then
            _wr_fail("a path must be text")
        end
        if length(path) > max_length or length(bytes.from_text(path)) > max_length then
            _wr_fail("a path exceeds the configured length limit")
        end
        set wr_ss_text to _wr_require_text(path, "a path")
        if _wr_has_raw_space_or_backslash(wr_ss_text) then
            _wr_fail("a path must not contain raw spaces or backslashes")
        end
        if not starts_with(wr_ss_text, "/") then
            _wr_fail("a path must be origin-form starting with '/'")
        end
        if text.contains(wr_ss_text, "//") then
            _wr_fail("a path must not contain repeated slashes")
        end
        if length(wr_ss_text) > 1 and ends_with(wr_ss_text, "/") then
            _wr_fail("a path must not contain a trailing slash")
        end
        set wr_ss_segments to []
        if wr_ss_text is "/" then
            give back wr_ss_segments
        end
        for each wr_ss_part in text.split(wr_ss_text, "/")
            if wr_ss_part is not "" then
                if _wr_has_dot_segment(wr_ss_part) then
                    _wr_fail("a path must not contain dot segments")
                end
                if length(wr_ss_segments) >= max_segments then
                    _wr_fail("a path exceeds the configured segment limit")
                end
                set wr_ss_segments to push(wr_ss_segments, wr_ss_part)
            end
        end
        give back wr_ss_segments
    end

    to split_segments(path)
        give back _wr_split_segments_limited(path, WR_DEFAULT_MAX_PATH_LENGTH, WR_DEFAULT_MAX_SEGMENTS)
    end

    to match_route(router, method, path)
        if path is nothing then
            if is_text(method) then
                if _wr_is_method_token(method) then
                    _wr_fail("a request path is required for method '" + method + "'")
                end
                set path to method
                set method to "GET"
            end
        end
        if method is nothing then
            set method to "GET"
        end
        set wr_mr_resolved to _wr_resolve_router(router)
        set wr_mr_state to wr_mr_resolved.state
        set wr_mr_method to _wr_normalize_method(method, wr_mr_state.max_method_length)
        set wr_mr_raw_path to _wr_path_only(path, wr_mr_state.max_path_length)
        set wr_mr_segments to _wr_split_segments_limited(wr_mr_raw_path, wr_mr_state.max_path_length, wr_mr_state.max_segments)
        set wr_mr_path to _wr_canonical_path(wr_mr_segments)
        set wr_mr_case_sensitive to wr_mr_state.case_sensitive
        set wr_mr_decode_separators to wr_mr_state.decode_separators

        set wr_mr_request_keys to []
        set wr_mr_request_captures to []
        for each wr_mr_request_segment in wr_mr_segments
            set wr_mr_segment_capture to _wr_percent_decode_capture(wr_mr_request_segment, wr_mr_decode_separators)
            set wr_mr_request_captures to push(wr_mr_request_captures, wr_mr_segment_capture)
            set wr_mr_segment_key to _wr_canonical_static_key(wr_mr_request_segment, wr_mr_case_sensitive)
            set wr_mr_request_keys to push(wr_mr_request_keys, wr_mr_segment_key)
        end

        set wr_mr_candidates to []
        if "route_trie" is in keys(wr_mr_state) and is_record(wr_mr_state.route_trie) then
            set wr_mr_candidates to _wr_collect_matching_routes(wr_mr_state.route_trie, wr_mr_request_keys)
        else
            set wr_mr_candidates to wr_mr_state.routes
        end
        set wr_mr_total to length(wr_mr_candidates)
        if wr_mr_total > WR_MATCH_MAX_CANDIDATES then
            _wr_fail("request matching exceeds the configured candidate budget")
        end

        set wr_mr_allowed_list to []
        set wr_mr_allowed_seen to collections.defaultdict(no)
        set wr_mr_allowed_wildcard to no
        set wr_mr_best_found to no
        set wr_mr_best_route to nothing
        set wr_mr_best_match to nothing
        set wr_mr_best_method to nothing
        set wr_mr_best_score to 0
        set wr_mr_best_static to 0
        set wr_mr_best_param to 0
        set wr_mr_best_wildcard to no
        set wr_mr_best_order to 0
        set wr_mr_best_priority to 0
        set wr_mr_best_head_fallback to no

        set wr_mr_any_found to no
        set wr_mr_any_score to 0
        set wr_mr_any_static to 0
        set wr_mr_any_param to 0
        set wr_mr_any_wildcard to no
        set wr_mr_any_order to 0

        set wr_mr_segment_steps_left to WR_MATCH_MAX_SEGMENT_STEPS
        set wr_mr_candidate_index to 0
        while wr_mr_candidate_index < wr_mr_total
            set wr_mr_route to wr_mr_candidates[wr_mr_candidate_index]
            set wr_mr_trial_cost to length(wr_mr_route.segments) + length(wr_mr_segments) + 1
            if wr_mr_segment_steps_left < wr_mr_trial_cost then
                _wr_fail("request matching exceeds the configured segment work budget")
            end
            set wr_mr_segment_steps_left to wr_mr_segment_steps_left - wr_mr_trial_cost
            set wr_mr_trial to _wr_match_segments(wr_mr_route, wr_mr_segments, wr_mr_request_keys, wr_mr_request_captures)
            if wr_mr_trial.matched is yes then
                if wr_mr_allowed_wildcard is no then
                    if "*" is in wr_mr_route.methods then
                        set wr_mr_allowed_wildcard to yes
                    else
                        for each wr_mr_allowed_method in wr_mr_route.methods
                            if collections.get(wr_mr_allowed_seen, wr_mr_allowed_method).value is not yes then
                                set wr_mr_allowed_seen to collections.put(wr_mr_allowed_seen, wr_mr_allowed_method, yes)
                                set wr_mr_allowed_list to push(wr_mr_allowed_list, wr_mr_allowed_method)
                            end
                            if wr_mr_allowed_method is "GET" then
                                if collections.get(wr_mr_allowed_seen, "HEAD").value is not yes then
                                    set wr_mr_allowed_seen to collections.put(wr_mr_allowed_seen, "HEAD", yes)
                                    set wr_mr_allowed_list to push(wr_mr_allowed_list, "HEAD")
                                end
                            end
                        end
                    end
                end
                if _wr_better(wr_mr_trial.score, wr_mr_trial.static_count, wr_mr_route.param_count, wr_mr_route.has_wildcard, wr_mr_route.order, wr_mr_any_score, wr_mr_any_static, wr_mr_any_param, wr_mr_any_wildcard, wr_mr_any_order, wr_mr_any_found) then
                    set wr_mr_any_found to yes
                    set wr_mr_any_score to wr_mr_trial.score
                    set wr_mr_any_static to wr_mr_trial.static_count
                    set wr_mr_any_param to wr_mr_route.param_count
                    set wr_mr_any_wildcard to wr_mr_route.has_wildcard
                    set wr_mr_any_order to wr_mr_route.order
                end
                set wr_mr_used to _wr_route_method(wr_mr_route, wr_mr_method)
                if wr_mr_used is not nothing then
                    set wr_mr_priority to 3
                    if "*" is in wr_mr_route.methods then
                        set wr_mr_priority to 1
                    else if wr_mr_used is "GET" and wr_mr_method is "HEAD" then
                        set wr_mr_priority to 2
                    end
                    set wr_mr_take to no
                    if wr_mr_best_found is no then
                        set wr_mr_take to yes
                    else if wr_mr_priority > wr_mr_best_priority then
                        set wr_mr_take to yes
                    else if wr_mr_priority is wr_mr_best_priority then
                        if _wr_better(wr_mr_trial.score, wr_mr_trial.static_count, wr_mr_route.param_count, wr_mr_route.has_wildcard, wr_mr_route.order, wr_mr_best_score, wr_mr_best_static, wr_mr_best_param, wr_mr_best_wildcard, wr_mr_best_order, wr_mr_best_found) then
                            set wr_mr_take to yes
                        end
                    end
                    if wr_mr_take then
                        set wr_mr_best_found to yes
                        set wr_mr_best_route to wr_mr_route
                        set wr_mr_best_match to wr_mr_trial
                        set wr_mr_best_method to wr_mr_used
                        set wr_mr_best_score to wr_mr_trial.score
                        set wr_mr_best_static to wr_mr_trial.static_count
                        set wr_mr_best_param to wr_mr_route.param_count
                        set wr_mr_best_wildcard to wr_mr_route.has_wildcard
                        set wr_mr_best_order to wr_mr_route.order
                        set wr_mr_best_priority to wr_mr_priority
                        if wr_mr_used is "GET" and wr_mr_method is "HEAD" then
                            set wr_mr_best_head_fallback to yes
                        else
                            set wr_mr_best_head_fallback to no
                        end
                    end
                end
            end
            set wr_mr_candidate_index to wr_mr_candidate_index + 1
        end

        set wr_mr_allowed_sorted to []
        if wr_mr_allowed_wildcard is yes then
            set wr_mr_allowed_sorted to ["*"]
        else if length(wr_mr_allowed_list) > 0 then
            set wr_mr_allowed_sorted to sort(wr_mr_allowed_list)
        end

        if wr_mr_best_found then
            set wr_mr_params to _wr_build_params(wr_mr_best_route.param_names, wr_mr_best_match.captures)
            set wr_mr_raw_params to _wr_build_params(wr_mr_best_route.param_names, wr_mr_best_match.raw_captures)
            set wr_mr_route_view to _wr_route_view(wr_mr_best_route)
            give back {
                matched: yes,
                status: 200,
                method_allowed: yes,
                path: wr_mr_path,
                raw_path: wr_mr_raw_path,
                method: wr_mr_method,
                route_method: wr_mr_best_method,
                head_fallback: wr_mr_best_head_fallback,
                route: wr_mr_route_view,
                handler: wr_mr_best_route.handler,
                params: wr_mr_params,
                raw_params: wr_mr_raw_params,
                allowed_methods: wr_mr_allowed_sorted
            }
        end

        if wr_mr_any_found then
            give back {
                matched: no,
                status: 405,
                method_allowed: no,
                path: wr_mr_path,
                raw_path: wr_mr_raw_path,
                method: wr_mr_method,
                route_method: nothing,
                head_fallback: no,
                route: nothing,
                handler: nothing,
                params: collections.namedtuple([], []),
                raw_params: collections.namedtuple([], []),
                allowed_methods: wr_mr_allowed_sorted
            }
        end

        give back {
            matched: no,
            status: 404,
            method_allowed: no,
            path: wr_mr_path,
            raw_path: wr_mr_raw_path,
            method: wr_mr_method,
            route_method: nothing,
            head_fallback: no,
            route: nothing,
            handler: nothing,
            params: collections.namedtuple([], []),
            raw_params: collections.namedtuple([], []),
            allowed_methods: wr_mr_allowed_sorted
        }
    end

    to method_allowed(router, first, second)
        set wr_ma_method to nothing
        set wr_ma_path to nothing
        if second is nothing then
            if _wr_is_known_method(first) then
                set wr_ma_method to first
                set wr_ma_path to "/"
            else if is_text(first) and (_wr_looks_like_path(first) or first is "") then
                if _wr_is_method_token(first) then
                    _wr_fail("ambiguous one-argument method_allowed call; pass method and path explicitly")
                end
                set wr_ma_path to first
                set wr_ma_method to "GET"
            else
                _wr_fail("ambiguous one-argument method_allowed call; pass method and path explicitly")
            end
        else
            set wr_ma_method to first
            set wr_ma_path to second
        end
        set wr_ma_result to match_route(router, wr_ma_method, wr_ma_path)
        give back wr_ma_result.method_allowed
    end

    to allowed_methods(router, path)
        set wr_am_result to match_route(router, "GET", path)
        give back wr_am_result.allowed_methods
    end

    to route_count(router)
        set wr_rc_resolved to _wr_resolve_router(router)
        give back length(wr_rc_resolved.state.routes)
    end

    to clear_routes(router)
        set wr_cr_resolved to _wr_resolve_router(router)
        set wr_cr_state to wr_cr_resolved.state
        set wr_cr_capability to wr_cr_state.capability
        if wr_cr_resolved.live is no then
            set wr_cr_capability to _wr_mint_capability(wr_cr_state.id, wr_cr_state.generation)
        end
        set wr_cr_candidate to _wr_derive_state(wr_cr_state, [], wr_cr_capability, 0, _wr_new_trie_node(), [], _wr_empty_routes_fingerprint())
        if wr_cr_resolved.live is yes then
            _wr_store_state(wr_cr_candidate)
        else
            _wr_store_snapshot(wr_cr_candidate, no)
        end
        give back _wr_public_router(wr_cr_candidate)
    end

    export new_router, add_route, match_route, method_allowed, allowed_methods, route_count, clear_routes, release_router, forget_router, split_segments
end
