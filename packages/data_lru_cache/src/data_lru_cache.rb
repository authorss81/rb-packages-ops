// data_lru_cache - bounded deterministic LRU cache with hardened handles and
// explicit validation. Keys are immutable scalars only: finite safe numbers
// within +/-9007199254740991, text (at most LRU_MAX_KEY_BYTES UTF-8 bytes,
// compared verbatim without Unicode normalization), yes/no, and nothing.
// Lists and records are refused as keys. Values are recursively copied on
// write and read, bounded by depth, total node count, and total UTF-8 bytes,
// with structural node/key/entry overhead charged to global byte budgets, so
// callers never alias cached state and oversized values fail atomically.
import collections
module data_lru_cache

    // Module-private closure table. All helpers, constants, and mutable
    // registry state are nested inside new_cache and stored here only, so no
    // internal function, token store, or counter mutation seam is reachable
    // through the import namespace. Callers can only reach the documented API.
    set lru_runtime to nothing

    to _lru_ambient_record_keys(value)
        if not is_record(value) then
            give back nothing
        end
        set lru_ark_names to nothing
        try
            import data_lru_cache_records to lru_record_bridge
            set lru_ark_names to lru_record_bridge.record_keys(value)
        catch error of Runtime lru_ark_problem
            give back nothing
        end
        give back lru_ark_names
    end

    // Public RFC 2104 HMAC-SHA256 utility used to audit the keyed-handle
    // construction. It operates on caller-provided inputs only and never touches
    // per-cache capability secrets.
    to _hmac_xor_byte(left, right)
        set hxb_left to left
        set hxb_right to right
        set hxb_out to 0
        set hxb_place to 1
        set hxb_index to 0
        while hxb_index < 8
            if hxb_left % 2 is not hxb_right % 2 then
                set hxb_out to hxb_out + hxb_place
            end
            set hxb_left to math.floor(hxb_left / 2)
            set hxb_right to math.floor(hxb_right / 2)
            set hxb_place to hxb_place * 2
            set hxb_index to hxb_index + 1
        end
        give back hxb_out
    end

    to _hmac_fail(reason)
        set hf_abort to collections.field({}, "data_lru_cache: " + reason)
        give back text.slice(nothing, 0, 1)
    end

    to hmac_sha256(key, message)
        if not is_text(key) or not is_text(message) then
            _hmac_fail("HMAC inputs must be text")
        end
        set hm_key to nothing
        try
            set hm_key to bytes.from_text(key)
        catch problem
            _hmac_fail("HMAC key could not be encoded")
        end
        if not is_list(hm_key) then
            _hmac_fail("HMAC key could not be encoded")
        end
        if length(hm_key) > 64 then
            set hm_key_digest to hash_sha256(hm_key)
            if not is_text(hm_key_digest) or length(hm_key_digest) is not 64 then
                _hmac_fail("HMAC key normalization failed")
            end
            set hm_key to hex.decode(hm_key_digest)
            if not is_list(hm_key) or length(hm_key) is not 32 then
                _hmac_fail("HMAC key normalization failed")
            end
        end
        set hm_ipad to []
        set hm_opad to []
        set hm_index to 0
        while hm_index < 64
            set hm_byte to 0
            if hm_index < length(hm_key) then
                set hm_byte to math.floor(hm_key[hm_index]) + 0
            end
            append("hm_ipad", _hmac_xor_byte(hm_byte, 54))
            append("hm_opad", _hmac_xor_byte(hm_byte, 92))
            set hm_index to hm_index + 1
        end
        set hm_message to nothing
        try
            set hm_message to bytes.from_text(message)
        catch problem
            _hmac_fail("HMAC message could not be encoded")
        end
        if not is_list(hm_message) then
            _hmac_fail("HMAC message could not be encoded")
        end
        set hm_msg_index to 0
        while hm_msg_index < length(hm_message)
            append("hm_ipad", math.floor(hm_message[hm_msg_index]) + 0)
            set hm_msg_index to hm_msg_index + 1
        end
        set hm_inner to hash_sha256(hm_ipad)
        if not is_text(hm_inner) or length(hm_inner) is not 64 then
            _hmac_fail("HMAC inner digest failed")
        end
        set hm_inner_bytes to hex.decode(hm_inner)
        if not is_list(hm_inner_bytes) or length(hm_inner_bytes) is not 32 then
            _hmac_fail("HMAC inner digest failed")
        end
        set hm_outer_index to 0
        while hm_outer_index < 32
            append("hm_opad", math.floor(hm_inner_bytes[hm_outer_index]) + 0)
            set hm_outer_index to hm_outer_index + 1
        end
        set hm_result to hash_sha256(hm_opad)
        if not is_text(hm_result) or length(hm_result) is not 64 then
            _hmac_fail("HMAC digest failed")
        end
        give back hm_result
    end

    to new_cache(capacity)
        if lru_runtime is nothing then
        constant LRU_MAX_CAPACITY to 4096
        constant LRU_MAX_CACHES to 256
        constant LRU_MAX_GLOBAL_ENTRIES to 1024
        constant LRU_MAX_GLOBAL_BYTES to 2097152
        constant LRU_MAX_KEY_BYTES to 1024
        constant LRU_MAX_VALUE_DEPTH to 128
        constant LRU_MAX_VALUE_NODES to 4096
        constant LRU_MAX_VALUE_BYTES to 65536
        // Maximum structural overhead (node, record-key, and container slots)
        // permitted for one value. Shared by clone, measure, and handle shape
        // validation so all three enforce the same budget model.
        constant LRU_MAX_VALUE_STRUCTURAL_BYTES to 163840
        constant LRU_MAX_SAFE_ID to 9007199254740991
        // Keep authenticated counters and the mutation epoch well below the
        // IEEE-754 exact integer boundary (2^53 - 1) so increments and published
        // handle snapshots never lose precision or wrap into invalid handles.
        constant LRU_MAX_COUNTER to 9007199254730000
        constant LRU_STRUCTURAL_NODE_BYTES to 24
        constant LRU_STRUCTURAL_KEY_BYTES to 16
        constant LRU_STRUCTURAL_ENTRY_BYTES to 16
        constant LRU_HANDLE_FIELDS to ["id", "checksum", "capacity", "hits", "misses", "evictions", "has_eviction", "last_evicted_key", "last_evicted_value", "last_key", "last_value", "last_hit"]

        set _lru_stores to collections.defaultdict(nothing)
        set _lru_next_id to 1

        to _lru_record_keys(value)
            if not is_record(value) then
                _lru_fail("record keys require a record")
            end
            set lru_rk_names to _lru_ambient_record_keys(value)
            if not is_list(lru_rk_names) then
                _lru_fail("record fields could not be inspected")
            end
            for each lru_rk_name in lru_rk_names
                if not is_text(lru_rk_name) then
                    _lru_fail("record fields could not be inspected")
                end
            end
            give back lru_rk_names
        end


        // Dedicated verified record constructor. The ambient runtime may reject
        // or mis-handle unusual, reserved, empty, or Unicode field names; the
        // exact key list must round-trip before the record is accepted.
        to _lru_fail(reason)
            // Assert-independent fail-closed path: missing record-field lookup is
            // an unconditional runtime failure even when assertions are disabled.
            set lru_message to "data_lru_cache: failure"
            if is_text(reason) then
                if contains(reason, "data_lru_cache:") then
                    set lru_message to reason
                else
                    set lru_message to "data_lru_cache: " + reason
                end
            end
            set lru_abort_field to collections.field({}, lru_message)
            give back text.slice(nothing, 0, 1)
        end

        to _lru_make_record(names, values)
            if not is_list(names) or not is_list(values) then
                _lru_fail("value record fields must be lists")
            end
            if length(names) is not length(values) then
                _lru_fail("value record fields and values must have equal length")
            end
            for each lru_mr_name in names
                if not is_text(lru_mr_name) then
                    _lru_fail("value record key must be text")
                end
            end
            set lru_mr_record to nothing
            try
                set lru_mr_record to collections.namedtuple(names, values)
            catch error of Runtime problem
                _lru_fail("value record keys are not supported by this runtime")
            end
            if not is_record(lru_mr_record) then
                _lru_fail("value record could not be reconstructed safely")
            end
            set lru_mr_seen_values to nothing
            try
                set lru_mr_seen_values to values(lru_mr_record)
            catch error of Runtime problem
                _lru_fail("value record could not be reconstructed safely")
            end
            if not is_list(lru_mr_seen_values) or length(lru_mr_seen_values) is not length(names) then
                _lru_fail("value record could not be reconstructed safely")
            end
            set lru_mr_idx to 0
            while lru_mr_idx < length(names)
                set lru_mr_probe to nothing
                try
                    set lru_mr_probe to collections.field(lru_mr_record, names[lru_mr_idx])
                catch error of Runtime problem
                    _lru_fail("value record could not be reconstructed safely")
                end
                if lru_mr_probe is not values[lru_mr_idx] or lru_mr_seen_values[lru_mr_idx] is not values[lru_mr_idx] then
                    _lru_fail("value record could not be reconstructed safely")
                end
                set lru_mr_idx to lru_mr_idx + 1
            end
            give back lru_mr_record
        end

        to _lru_is_finite_number(value)
            if not is_number(value) then
                give back no
            end
            set lru_fin_finite_ok to no
            try
                if value is value then
                    if value - value is 0 then
                        set lru_fin_finite_ok to yes
                    end
                end
            catch problem
                give back no
            end
            give back lru_fin_finite_ok
        end

        to _lru_is_whole_in_range(value, minimum, maximum)
            if not _lru_is_finite_number(value) then
                give back no
            end
            if value < minimum or value > maximum then
                give back no
            end
            set lru_wir_whole_ok to no
            try
                if value % 1 is 0 then
                    set lru_wir_whole_ok to yes
                end
            catch problem
                give back no
            end
            give back lru_wir_whole_ok
        end

        to _lru_valid_capacity(capacity)
            give back _lru_is_whole_in_range(capacity, 1, LRU_MAX_CAPACITY)
        end

        to _lru_text_byte_length(value, limit, label)
            if not is_text(value) then
                _lru_fail(label + " must be text")
            end
            // UTF-8 never uses fewer bytes than code points, so reject obviously
            // over-limit text before conversion.
            if length(value) > limit then
                _lru_fail(label + " exceeds " + to_text(limit) + " UTF-8 bytes")
            end
            set lru_tbl_encoded to nothing
            try
                set lru_tbl_encoded to bytes.from_text(value)
            catch problem
                _lru_fail(label + " could not be encoded as UTF-8")
            end
            if not is_list(lru_tbl_encoded) then
                _lru_fail(label + " could not be encoded as UTF-8")
            end
            set lru_tbl_byte_count to length(lru_tbl_encoded)
            if not _lru_is_finite_number(lru_tbl_byte_count) or lru_tbl_byte_count < 0 or lru_tbl_byte_count % 1 is not 0 then
                _lru_fail(label + " could not be encoded as UTF-8")
            end
            if lru_tbl_byte_count > limit then
                _lru_fail(label + " exceeds " + to_text(limit) + " UTF-8 bytes")
            end
            give back lru_tbl_byte_count
        end

        to _lru_normalize_key(key)
            set lru_nk_kind to type_of(key)
            if lru_nk_kind is "text" then
                _lru_text_byte_length(key, LRU_MAX_KEY_BYTES, "key text")
                give back key
            end
            if lru_nk_kind is "number" then
                if not _lru_is_finite_number(key) then
                    _lru_fail("key number must be finite")
                end
                if key > LRU_MAX_SAFE_ID or key < 0 - LRU_MAX_SAFE_ID then
                    _lru_fail("key number must be within +/-" + to_text(LRU_MAX_SAFE_ID))
                end
                // Canonicalize negative zero and numeric representation.
                give back key + 0
            end
            if lru_nk_kind is "yes/no" or lru_nk_kind is "nothing" then
                give back key
            end
            _lru_fail("key must be a finite number, text, boolean, or nothing")
            give back nothing
        end

        to _lru_key_schema_ok(key)
            if key is nothing then
                give back yes
            end
            set lru_kso_kind to type_of(key)
            if lru_kso_kind is "text" then
                if length(key) > LRU_MAX_KEY_BYTES then
                    give back no
                end
                set lru_kso_encoded to nothing
                try
                    set lru_kso_encoded to bytes.from_text(key)
                catch problem
                    give back no
                end
                if not is_list(lru_kso_encoded) then
                    give back no
                end
                if length(lru_kso_encoded) > LRU_MAX_KEY_BYTES then
                    give back no
                end
                give back yes
            end
            if lru_kso_kind is "number" then
                if not _lru_is_finite_number(key) then
                    give back no
                end
                if key > LRU_MAX_SAFE_ID or key < 0 - LRU_MAX_SAFE_ID then
                    give back no
                end
                give back yes
            end
            if lru_kso_kind is "yes/no" then
                give back yes
            end
            give back no
        end

        to _lru_number_text(value)
            if not _lru_is_finite_number(value) then
                _lru_fail("value number is not finite")
            end
            if value is 0 then
                give back "0"
            end
            give back to_text(value)
        end

        // Returns both the detached clone and the UTF-8 payload byte count so
        // global storage accounting uses the exact validated value size.
        to _lru_clone_measured(value)
            set lru_cl_work to collections.deque([["visit", value, 0]])
            set lru_cl_results to collections.deque([])
            set lru_cl_node_count to 0
            set lru_cl_byte_count to 0
            set lru_cl_structural_bytes to 0
            while length(lru_cl_work) > 0
                set lru_cl_popped to collections.pop_right(lru_cl_work)
                set lru_cl_work to lru_cl_popped.deque
                set lru_cl_task to lru_cl_popped.value
                set lru_cl_kind to lru_cl_task[0]
                if lru_cl_kind is "visit" then
                    set lru_cl_item to lru_cl_task[1]
                    set lru_cl_depth to lru_cl_task[2]
                    if lru_cl_depth > LRU_MAX_VALUE_DEPTH then
                        _lru_fail("value nesting exceeds " + to_text(LRU_MAX_VALUE_DEPTH))
                    end
                    set lru_cl_node_count to lru_cl_node_count + 1
                    if lru_cl_node_count > LRU_MAX_VALUE_NODES then
                        _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_NODES) + " nodes")
                    end
                    set lru_cl_structural_bytes to lru_cl_structural_bytes + LRU_STRUCTURAL_NODE_BYTES
                    if lru_cl_structural_bytes > LRU_MAX_VALUE_STRUCTURAL_BYTES then
                        _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_STRUCTURAL_BYTES) + " structural bytes")
                    end
                    if is_list(lru_cl_item) then
                        set lru_cl_count to length(lru_cl_item)
                        if lru_cl_count > LRU_MAX_VALUE_NODES - lru_cl_node_count then
                            _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_NODES) + " nodes")
                        end
                        set lru_cl_work to collections.push_right(lru_cl_work, ["build_list", lru_cl_count])
                        set lru_cl_idx to lru_cl_count - 1
                        while lru_cl_idx >= 0
                            set lru_cl_work to collections.push_right(lru_cl_work, ["visit", lru_cl_item[lru_cl_idx], lru_cl_depth + 1])
                            set lru_cl_idx to lru_cl_idx - 1
                        end
                    else if is_record(lru_cl_item) then
                        set lru_cl_names to _lru_record_keys(lru_cl_item)
                        set lru_cl_count to length(lru_cl_names)
                        if lru_cl_count > LRU_MAX_VALUE_NODES - lru_cl_node_count then
                            _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_NODES) + " nodes")
                        end
                        set lru_cl_work to collections.push_right(lru_cl_work, ["build_record", lru_cl_names, lru_cl_count])
                        set lru_cl_idx to lru_cl_count - 1
                        while lru_cl_idx >= 0
                            set lru_cl_name to lru_cl_names[lru_cl_idx]
                            if not is_text(lru_cl_name) then
                                _lru_fail("value record key must be text")
                            end
                            set lru_cl_key_bytes to _lru_text_byte_length(lru_cl_name, LRU_MAX_VALUE_BYTES, "value record key")
                            if lru_cl_key_bytes > LRU_MAX_VALUE_BYTES - lru_cl_byte_count then
                                _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_BYTES) + " UTF-8 bytes")
                            end
                            set lru_cl_byte_count to lru_cl_byte_count + lru_cl_key_bytes
                            set lru_cl_structural_bytes to lru_cl_structural_bytes + LRU_STRUCTURAL_KEY_BYTES
                            if lru_cl_structural_bytes > LRU_MAX_VALUE_STRUCTURAL_BYTES then
                                _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_STRUCTURAL_BYTES) + " structural bytes")
                            end
                            set lru_cl_field_value to collections.field(lru_cl_item, lru_cl_name)
                            set lru_cl_work to collections.push_right(lru_cl_work, ["visit", lru_cl_field_value, lru_cl_depth + 1])
                            set lru_cl_idx to lru_cl_idx - 1
                        end
                    else if is_text(lru_cl_item) then
                        set lru_cl_item_bytes to _lru_text_byte_length(lru_cl_item, LRU_MAX_VALUE_BYTES, "value text")
                        if lru_cl_item_bytes > LRU_MAX_VALUE_BYTES - lru_cl_byte_count then
                            _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_BYTES) + " UTF-8 bytes")
                        end
                        set lru_cl_byte_count to lru_cl_byte_count + lru_cl_item_bytes
                        set lru_cl_results to collections.push_right(lru_cl_results, lru_cl_item)
                    else if lru_cl_item is nothing then
                        set lru_cl_results to collections.push_right(lru_cl_results, nothing)
                    else if type_of(lru_cl_item) is "yes/no" then
                        set lru_cl_results to collections.push_right(lru_cl_results, lru_cl_item)
                    else if is_number(lru_cl_item) then
                        if not _lru_is_finite_number(lru_cl_item) then
                            _lru_fail("value numbers must be finite")
                        end
                        set lru_cl_results to collections.push_right(lru_cl_results, lru_cl_item + 0)
                    else
                        _lru_fail("value contains an unsupported type")
                    end
                else if lru_cl_kind is "build_list" then
                    set lru_cl_count to lru_cl_task[1]
                    set lru_cl_values to []
                    set lru_cl_idx to 0
                    while lru_cl_idx < lru_cl_count
                        set lru_cl_popped_value to collections.pop_right(lru_cl_results)
                        set lru_cl_results to lru_cl_popped_value.deque
                        append("lru_cl_values", lru_cl_popped_value.value)
                        set lru_cl_idx to lru_cl_idx + 1
                    end
                    set lru_cl_values to reverse(lru_cl_values)
                    set lru_cl_results to collections.push_right(lru_cl_results, lru_cl_values)
                else if lru_cl_kind is "build_record" then
                    set lru_cl_names to lru_cl_task[1]
                    set lru_cl_count to lru_cl_task[2]
                    set lru_cl_values to []
                    set lru_cl_idx to 0
                    while lru_cl_idx < lru_cl_count
                        set lru_cl_popped_value to collections.pop_right(lru_cl_results)
                        set lru_cl_results to lru_cl_popped_value.deque
                        append("lru_cl_values", lru_cl_popped_value.value)
                        set lru_cl_idx to lru_cl_idx + 1
                    end
                    set lru_cl_values to reverse(lru_cl_values)
                    set lru_cl_record to _lru_make_record(lru_cl_names, lru_cl_values)
                    set lru_cl_results to collections.push_right(lru_cl_results, lru_cl_record)
                else
                    _lru_fail("internal clone task was invalid")
                end
            end
            set lru_cl_final to collections.pop_right(lru_cl_results)
            give back {value: lru_cl_final.value, bytes: lru_cl_byte_count + lru_cl_structural_bytes}
        end

        // Iterative clone with explicit depth, node, and UTF-8 byte budgets.
        // Redblue module functions cannot recurse, so this uses an explicit stack.
        // Records are recursively rebuilt rather than trusted to assignment.
        to _lru_clone(value)
            give back _lru_clone_measured(value).value
        end

        to _lru_next_counter(value, label)
            if not _lru_is_whole_in_range(value, 0, LRU_MAX_COUNTER) then
                _lru_fail("cache " + label + " is out of range")
            end
            if value >= LRU_MAX_COUNTER then
                _lru_fail("cache " + label + " limit reached")
            end
            set lru_nctr_next to value + 1
            if not _lru_is_whole_in_range(lru_nctr_next, 0, LRU_MAX_COUNTER) then
                _lru_fail("cache " + label + " limit reached")
            end
            give back lru_nctr_next
        end

        // Non-throwing bounded UTF-8 byte count used by untrusted handle metadata
        // shape validation. Returns -1 when the value is not valid bounded text.
        to _lru_text_bytes_bounded(value, limit)
            if not is_text(value) then
                give back -1
            end
            if limit < 0 or length(value) > limit then
                give back -1
            end
            set lru_tbb_encoded to nothing
            try
                set lru_tbb_encoded to bytes.from_text(value)
            catch problem
                give back -1
            end
            if not is_list(lru_tbb_encoded) then
                give back -1
            end
            set lru_tbb_len to length(lru_tbb_encoded)
            if not _lru_is_finite_number(lru_tbb_len) or lru_tbb_len < 0 or lru_tbb_len > limit or lru_tbb_len % 1 is not 0 then
                give back -1
            end
            give back lru_tbb_len
        end

        // Non-throwing bounded structural validation for untrusted advisory
        // handle metadata values. It delegates to the same measure traversal and
        // shared budget model used for stored values, without building a clone.
        to _lru_value_shape_ok(value)
            try
                set lru_vso_bytes to _lru_measure_value_bytes(value)
                if not _lru_is_whole_in_range(lru_vso_bytes, 0, LRU_MAX_GLOBAL_BYTES) then
                    give back no
                end
            catch problem
                give back no
            end
            give back yes
        end

        // Measure the full payload + structural byte cost of a validated value
        // without allocating a clone. Mirrors _lru_clone_measured accounting and
        // enforces the same depth, node, payload-byte, and structural-byte budgets.
        to _lru_measure_value_bytes(value)
            set lru_mvb_work to collections.deque([["visit", value, 0]])
            set lru_mvb_node_count to 0
            set lru_mvb_byte_count to 0
            set lru_mvb_structural_bytes to 0
            while length(lru_mvb_work) > 0
                set lru_mvb_popped to collections.pop_right(lru_mvb_work)
                set lru_mvb_work to lru_mvb_popped.deque
                set lru_mvb_task to lru_mvb_popped.value
                set lru_mvb_item to lru_mvb_task[1]
                set lru_mvb_depth to lru_mvb_task[2]
                if lru_mvb_depth > LRU_MAX_VALUE_DEPTH then
                    _lru_fail("value nesting exceeds " + to_text(LRU_MAX_VALUE_DEPTH))
                end
                set lru_mvb_node_count to lru_mvb_node_count + 1
                if lru_mvb_node_count > LRU_MAX_VALUE_NODES then
                    _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_NODES) + " nodes")
                end
                set lru_mvb_structural_bytes to lru_mvb_structural_bytes + LRU_STRUCTURAL_NODE_BYTES
                if lru_mvb_structural_bytes > LRU_MAX_VALUE_STRUCTURAL_BYTES then
                    _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_STRUCTURAL_BYTES) + " structural bytes")
                end
                if is_list(lru_mvb_item) then
                    set lru_mvb_count to length(lru_mvb_item)
                    if lru_mvb_count > LRU_MAX_VALUE_NODES - lru_mvb_node_count then
                        _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_NODES) + " nodes")
                    end
                    set lru_mvb_idx to lru_mvb_count - 1
                    while lru_mvb_idx >= 0
                        set lru_mvb_work to collections.push_right(lru_mvb_work, ["visit", lru_mvb_item[lru_mvb_idx], lru_mvb_depth + 1])
                        set lru_mvb_idx to lru_mvb_idx - 1
                    end
                else if is_record(lru_mvb_item) then
                    set lru_mvb_names to _lru_record_keys(lru_mvb_item)
                    set lru_mvb_count to length(lru_mvb_names)
                    if lru_mvb_count > LRU_MAX_VALUE_NODES - lru_mvb_node_count then
                        _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_NODES) + " nodes")
                    end
                    set lru_mvb_idx to lru_mvb_count - 1
                    while lru_mvb_idx >= 0
                        set lru_mvb_name to lru_mvb_names[lru_mvb_idx]
                        if not is_text(lru_mvb_name) then
                            _lru_fail("value record key must be text")
                        end
                        set lru_mvb_name_bytes to _lru_text_byte_length(lru_mvb_name, LRU_MAX_VALUE_BYTES, "value record key")
                        if lru_mvb_name_bytes > LRU_MAX_VALUE_BYTES - lru_mvb_byte_count then
                            _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_BYTES) + " UTF-8 bytes")
                        end
                        set lru_mvb_byte_count to lru_mvb_byte_count + lru_mvb_name_bytes
                        set lru_mvb_structural_bytes to lru_mvb_structural_bytes + LRU_STRUCTURAL_KEY_BYTES
                        if lru_mvb_structural_bytes > LRU_MAX_VALUE_STRUCTURAL_BYTES then
                            _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_STRUCTURAL_BYTES) + " structural bytes")
                        end
                        set lru_mvb_work to collections.push_right(lru_mvb_work, ["visit", collections.field(lru_mvb_item, lru_mvb_name), lru_mvb_depth + 1])
                        set lru_mvb_idx to lru_mvb_idx - 1
                    end
                else if is_text(lru_mvb_item) then
                    set lru_mvb_item_bytes to _lru_text_byte_length(lru_mvb_item, LRU_MAX_VALUE_BYTES, "value text")
                    if lru_mvb_item_bytes > LRU_MAX_VALUE_BYTES - lru_mvb_byte_count then
                        _lru_fail("value exceeds " + to_text(LRU_MAX_VALUE_BYTES) + " UTF-8 bytes")
                    end
                    set lru_mvb_byte_count to lru_mvb_byte_count + lru_mvb_item_bytes
                else if lru_mvb_item is nothing or type_of(lru_mvb_item) is "yes/no" then
                    set lru_mvb_byte_count to lru_mvb_byte_count
                else if is_number(lru_mvb_item) then
                    if not _lru_is_finite_number(lru_mvb_item) then
                        _lru_fail("value numbers must be finite")
                    end
                else
                    _lru_fail("value contains an unsupported type")
                end
            end
            give back lru_mvb_byte_count + lru_mvb_structural_bytes
        end

        // Validate canonical UUID v4 textual form. This is a format check plus
        // sample-uniqueness check, paired with host entropy for capability tokens.
        to _lru_uuid_is_strong(candidate)
            if not is_text(candidate) then
                give back no
            end
            if length(candidate) is not 36 then
                give back no
            end
            if text.slice(candidate, 8, 1) is not "-" then
                give back no
            end
            if text.slice(candidate, 13, 1) is not "-" then
                give back no
            end
            if text.slice(candidate, 18, 1) is not "-" then
                give back no
            end
            if text.slice(candidate, 23, 1) is not "-" then
                give back no
            end
            set lru_us_hex to "0123456789abcdefABCDEF"
            set lru_us_index to 0
            while lru_us_index < 36
                if lru_us_index is not 8 and lru_us_index is not 13 and lru_us_index is not 18 and lru_us_index is not 23 then
                    set lru_us_char to text.slice(candidate, lru_us_index, 1)
                    if text.index_of(lru_us_hex, lru_us_char) is nothing then
                        give back no
                    end
                end
                set lru_us_index to lru_us_index + 1
            end
            if text.slice(candidate, 14, 1) is not "4" then
                give back no
            end
            set lru_us_variant to text.slice(candidate, 19, 1)
            if lru_us_variant is not "8" and lru_us_variant is not "9" and lru_us_variant is not "a" and lru_us_variant is not "b" and lru_us_variant is not "A" and lru_us_variant is not "B" then
                give back no
            end
            give back yes
        end

        // Derive a per-cache 256-bit secret from fresh host CSPRNG UUIDv4 samples.
        // Failure to obtain strong, distinct samples fails closed before any cache
        // id or registry slot is consumed.
        to _lru_derive_token(cache_id, capacity)
            set lru_dt_accum to hash_sha256("lru-token-v2|" + to_text(cache_id) + "|" + to_text(capacity))
            set lru_dt_seen to []
            set lru_dt_index to 0
            while lru_dt_index < 4
                set lru_dt_sample to nothing
                try
                    set lru_dt_sample to uuid_generate()
                catch problem
                    _lru_fail("host CSPRNG uuid_generate() is required for cache capability tokens")
                end
                if not is_text(lru_dt_sample) or _lru_uuid_is_strong(lru_dt_sample) is no then
                    _lru_fail("host CSPRNG uuid_generate() returned a weak sample")
                end
                if lru_dt_sample is in lru_dt_seen then
                    _lru_fail("host CSPRNG uuid_generate() repeated a sample")
                end
                append("lru_dt_seen", lru_dt_sample)
                set lru_dt_accum to hash_sha256(lru_dt_accum + "|u|" + to_text(lru_dt_index) + "|" + lru_dt_sample)
                set lru_dt_index to lru_dt_index + 1
            end
            set lru_dt_clock to ""
            try
                set lru_dt_now to time.now()
                if is_record(lru_dt_now) then
                    set lru_dt_clock to to_text(lru_dt_now.seconds) + ":" + to_text(lru_dt_now.nanoseconds)
                end
            catch problem
                set lru_dt_clock to ""
            end
            give back hash_sha256(lru_dt_accum + "|clock|" + lru_dt_clock)
        end

        // The checksum authenticates immutable capability identity and the
        // monotonic mutation epoch under the per-cache secret key. Visible
        // metadata fields are an unauthenticated issuance snapshot and are
        // validated structurally by _lru_core_lookup after authentication.
        to _lru_handle_checksum(cache_id, capacity, epoch, token)
            if not is_text(token) or length(token) is not 64 then
                _lru_fail("cache token is invalid")
            end
            if not _lru_is_whole_in_range(cache_id, 1, LRU_MAX_SAFE_ID) then
                _lru_fail("cache id is invalid")
            end
            if not _lru_valid_capacity(capacity) then
                _lru_fail("cache capacity is invalid")
            end
            if not _lru_is_whole_in_range(epoch, 0, LRU_MAX_COUNTER) then
                _lru_fail("cache epoch is invalid")
            end
            set lru_hc_payload to "lru-cache-v4|id=" + _lru_number_text(cache_id)
            set lru_hc_payload to lru_hc_payload + "|capacity=" + _lru_number_text(capacity)
            set lru_hc_payload to lru_hc_payload + "|epoch=" + _lru_number_text(epoch)
            give back hmac_sha256(token, lru_hc_payload)
        end

        to _lru_constant_time_equal(left, right)
            if not is_text(left) or not is_text(right) then
                give back no
            end
            set lru_cte_left_bytes to nothing
            set lru_cte_right_bytes to nothing
            try
                set lru_cte_left_bytes to bytes.from_text(left)
                set lru_cte_right_bytes to bytes.from_text(right)
            catch problem
                give back no
            end
            if not is_list(lru_cte_left_bytes) or not is_list(lru_cte_right_bytes) then
                give back no
            end
            set lru_cte_left_length to length(lru_cte_left_bytes)
            set lru_cte_right_length to length(lru_cte_right_bytes)
            set lru_cte_delta to lru_cte_left_length - lru_cte_right_length
            set lru_cte_difference to lru_cte_delta * lru_cte_delta
            set lru_cte_longest to lru_cte_left_length
            if lru_cte_right_length > lru_cte_longest then
                set lru_cte_longest to lru_cte_right_length
            end
            set lru_cte_idx to 0
            while lru_cte_idx < lru_cte_longest
                set lru_cte_left_byte to 0
                set lru_cte_right_byte to 0
                if lru_cte_idx < lru_cte_left_length then
                    set lru_cte_left_byte to lru_cte_left_bytes[lru_cte_idx]
                end
                if lru_cte_idx < lru_cte_right_length then
                    set lru_cte_right_byte to lru_cte_right_bytes[lru_cte_idx]
                end
                set lru_cte_byte_delta to lru_cte_left_byte - lru_cte_right_byte
                set lru_cte_difference to lru_cte_difference + lru_cte_byte_delta * lru_cte_byte_delta
                set lru_cte_idx to lru_cte_idx + 1
            end
            give back lru_cte_difference is 0
        end

        to _lru_map_find(entries, key)
            set lru_mf_found to collections.get(entries, key)
            if lru_mf_found.value is nothing then
                give back nothing
            end
            give back lru_mf_found.value
        end

        to _lru_map_without(entries, key)
            set lru_mw_kept to collections.defaultdict(nothing)
            for each pair in entries.entries
                if pair[0] is not key then
                    set lru_mw_kept to collections.put(lru_mw_kept, pair[0], pair[1])
                end
            end
            give back lru_mw_kept
        end

        to _lru_order_without(order, key)
            set lru_ow_kept to []
            for each item in order
                if item is not key then
                    append("lru_ow_kept", item)
                end
            end
            give back lru_ow_kept
        end

        to _lru_handle(state)
            set lru_h_handle to {
                id: state.id,
                checksum: "",
                capacity: state.capacity,
                hits: state.hits,
                misses: state.misses,
                evictions: state.evictions,
                has_eviction: state.has_eviction,
                last_evicted_key: _lru_clone(state.last_evicted_key),
                last_evicted_value: _lru_clone(state.last_evicted_value),
                last_key: _lru_clone(state.last_key),
                last_value: _lru_clone(state.last_value),
                last_hit: state.last_hit
            }
            set lru_h_handle.checksum to _lru_handle_checksum(state.id, state.capacity, state.epoch, state.token)
            give back lru_h_handle
        end

        to _lru_core_lookup(cache)
            if not is_record(cache) then
                _lru_fail("invalid or forged cache handle")
            end
            set lru_l_seen_values to nothing
            try
                set lru_l_seen_values to values(cache)
            catch problem
                _lru_fail("invalid or forged cache handle")
            end
            if not is_list(lru_l_seen_values) or length(lru_l_seen_values) is not length(LRU_HANDLE_FIELDS) then
                _lru_fail("invalid or forged cache handle")
            end
            set lru_l_probe_id to nothing
            set lru_l_probe_checksum to nothing
            set lru_l_probe_capacity to nothing
            set lru_l_probe_hits to nothing
            set lru_l_probe_misses to nothing
            set lru_l_probe_evictions to nothing
            set lru_l_probe_has_eviction to nothing
            set lru_l_probe_last_evicted_key to nothing
            set lru_l_probe_last_evicted_value to nothing
            set lru_l_probe_last_key to nothing
            set lru_l_probe_last_value to nothing
            set lru_l_probe_last_hit to nothing
            try
                set lru_l_probe_id to cache.id
                set lru_l_probe_checksum to cache.checksum
                set lru_l_probe_capacity to cache.capacity
                set lru_l_probe_hits to cache.hits
                set lru_l_probe_misses to cache.misses
                set lru_l_probe_evictions to cache.evictions
                set lru_l_probe_has_eviction to cache.has_eviction
                set lru_l_probe_last_evicted_key to cache.last_evicted_key
                set lru_l_probe_last_evicted_value to cache.last_evicted_value
                set lru_l_probe_last_key to cache.last_key
                set lru_l_probe_last_value to cache.last_value
                set lru_l_probe_last_hit to cache.last_hit
            catch problem
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_is_whole_in_range(lru_l_probe_id, 1, LRU_MAX_SAFE_ID) then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_is_whole_in_range(lru_l_probe_capacity, 1, LRU_MAX_CAPACITY) then
                _lru_fail("invalid or forged cache handle")
            end
            if not is_text(lru_l_probe_checksum) then
                _lru_fail("invalid or forged cache handle")
            end
            set lru_l_checksum_length to 0
            try
                set lru_l_checksum_length to length(lru_l_probe_checksum)
            catch problem
                _lru_fail("invalid or forged cache handle")
            end
            if lru_l_checksum_length is not 64 then
                _lru_fail("invalid or forged cache handle")
            end
            set lru_l_slot to collections.get(_lru_stores, lru_l_probe_id)
            set lru_l_state to lru_l_slot.value
            if not is_record(lru_l_state) then
                _lru_fail("invalid or forged cache handle")
            end
            set lru_l_token to nothing
            set lru_l_state_id to nothing
            set lru_l_state_epoch to nothing
            set lru_l_state_capacity to nothing
            try
                set lru_l_token to lru_l_state.token
                set lru_l_state_id to lru_l_state.id
                set lru_l_state_epoch to lru_l_state.epoch
                set lru_l_state_capacity to lru_l_state.capacity
            catch problem
                _lru_fail("invalid or forged cache handle")
            end
            if not is_text(lru_l_token) or length(lru_l_token) is not 64 then
                _lru_fail("invalid or forged cache handle")
            end
            if not is_number(lru_l_state_id) or lru_l_state_id is not lru_l_probe_id then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_valid_capacity(lru_l_state_capacity) or lru_l_state_capacity is not lru_l_probe_capacity then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_is_whole_in_range(lru_l_state_epoch, 0, LRU_MAX_COUNTER) then
                _lru_fail("invalid or forged cache handle")
            end
            // Authenticate the immutable identity and mutation epoch under the
            // per-cache secret key immediately after cheap scalar checks, before
            // inspecting any untrusted advisory metadata values.
            set lru_l_expected to nothing
            try
                set lru_l_expected to _lru_handle_checksum(lru_l_state_id, lru_l_state_capacity, lru_l_state_epoch, lru_l_token)
            catch problem
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_constant_time_equal(lru_l_probe_checksum, lru_l_expected) then
                _lru_fail("invalid or forged cache handle")
            end
            // Only authenticated handles reach bounded advisory metadata shape
            // validation; all work on unauthenticated fields stays scalar.
            if not _lru_is_whole_in_range(lru_l_probe_hits, 0, LRU_MAX_COUNTER) then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_is_whole_in_range(lru_l_probe_misses, 0, LRU_MAX_COUNTER) then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_is_whole_in_range(lru_l_probe_evictions, 0, LRU_MAX_COUNTER) then
                _lru_fail("invalid or forged cache handle")
            end
            if type_of(lru_l_probe_has_eviction) is not "yes/no" then
                _lru_fail("invalid or forged cache handle")
            end
            if type_of(lru_l_probe_last_hit) is not "yes/no" then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_key_schema_ok(lru_l_probe_last_evicted_key) then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_key_schema_ok(lru_l_probe_last_key) then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_value_shape_ok(lru_l_probe_last_evicted_value) then
                _lru_fail("invalid or forged cache handle")
            end
            if not _lru_value_shape_ok(lru_l_probe_last_value) then
                _lru_fail("invalid or forged cache handle")
            end
            give back lru_l_state
        end

        to _lru_key_bytes(key)
            if is_text(key) then
                give back _lru_text_byte_length(key, LRU_MAX_KEY_BYTES, "key text")
            end
            give back 16
        end

        to _lru_metadata_key_bytes(key)
            if key is nothing then
                give back 0
            end
            give back _lru_key_bytes(key) + LRU_STRUCTURAL_KEY_BYTES
        end

        to _lru_metadata_value_bytes(value)
            if value is nothing then
                give back 0
            end
            give back _lru_measure_value_bytes(value)
        end

        // Charge retained observation metadata exactly once. Evicted metadata is
        // always retained outside entries; live last_key/last_value are charged
        // only when they no longer reference an entry (for example, a miss key),
        // and duplicate references to the same evicted observation are not billed
        // twice.
        to _lru_state_metadata_bytes(last_evicted_key, last_evicted_value, last_key, last_value, entries)
            set lru_smb_total to 0
            set lru_smb_total to lru_smb_total + _lru_metadata_key_bytes(last_evicted_key)
            set lru_smb_total to lru_smb_total + _lru_metadata_value_bytes(last_evicted_value)
            if last_key is not nothing then
                set lru_smb_in_entries to no
                if is_record(entries) then
                    if _lru_map_find(entries, last_key) is not nothing then
                        set lru_smb_in_entries to yes
                    end
                end
                if lru_smb_in_entries is no then
                    if last_evicted_key is nothing or last_key is not last_evicted_key then
                        set lru_smb_total to lru_smb_total + _lru_metadata_key_bytes(last_key)
                        set lru_smb_total to lru_smb_total + _lru_metadata_value_bytes(last_value)
                    end
                end
            else if last_value is not nothing then
                set lru_smb_total to lru_smb_total + _lru_metadata_value_bytes(last_value)
            end
            if not _lru_is_whole_in_range(lru_smb_total, 0, LRU_MAX_GLOBAL_BYTES) then
                _lru_fail("cache metadata budget is inconsistent")
            end
            give back lru_smb_total
        end

        to _lru_entry_bytes_from_state(state)
            if not _lru_is_whole_in_range(state.meta_bytes, 0, LRU_MAX_GLOBAL_BYTES) then
                _lru_fail("cache index is inconsistent")
            end
            if not _lru_is_whole_in_range(state.bytes, 0, LRU_MAX_GLOBAL_BYTES) then
                _lru_fail("cache index is inconsistent")
            end
            if state.meta_bytes > state.bytes then
                _lru_fail("cache index is inconsistent")
            end
            give back state.bytes - state.meta_bytes
        end

        // Check aggregate live entries and payload bytes across every registered
        // cache before mutating the registry. `exclude_id` names the cache being
        // replaced so its old state is not double-charged against its next state.
        to _lru_check_global_budget(exclude_id, next)
            set lru_cgb_entries to length(next.order)
            if not _lru_is_whole_in_range(next.bytes, 0, LRU_MAX_SAFE_ID) then
                _lru_fail("cache accounting is inconsistent")
            end
            if not _lru_is_whole_in_range(next.meta_bytes, 0, LRU_MAX_SAFE_ID) or next.meta_bytes > next.bytes then
                _lru_fail("cache accounting is inconsistent")
            end
            set lru_cgb_bytes to next.bytes
            for each pair in _lru_stores.entries
                if pair[0] is not exclude_id then
                    set lru_cgb_entries to lru_cgb_entries + length(pair[1].order)
                    if not _lru_is_whole_in_range(pair[1].bytes, 0, LRU_MAX_SAFE_ID) then
                        _lru_fail("cache accounting is inconsistent")
                    end
                    set lru_cgb_bytes to lru_cgb_bytes + pair[1].bytes
                end
            end
            if lru_cgb_entries > LRU_MAX_GLOBAL_ENTRIES then
                _lru_fail("global entry budget exceeded (max " + to_text(LRU_MAX_GLOBAL_ENTRIES) + ")")
            end
            if lru_cgb_bytes > LRU_MAX_GLOBAL_BYTES then
                _lru_fail("global byte budget exceeded (max " + to_text(LRU_MAX_GLOBAL_BYTES) + ")")
            end
        end

        // Compare-and-commit: verify the registry still holds the exact revision
        // and epoch observed by _lru_core_lookup before publishing the next
        // state. Redblue executes module calls single-threaded, and this guard
        // additionally turns any reentrant or host-interleaved stale commit into
        // a fail-closed error instead of a lost update.
        to _lru_commit(current, next)
            if not is_record(next) then
                _lru_fail("cache state is invalid")
            end
            if current is nothing then
                if not _lru_is_whole_in_range(next.revision, 0, 0) then
                    _lru_fail("cache state revision is inconsistent")
                end
                if collections.get(_lru_stores, next.id).value is not nothing then
                    _lru_fail("cache state changed during operation; retry")
                end
            else
                set lru_cm_stored to collections.get(_lru_stores, current.id).value
                if not is_record(lru_cm_stored) then
                    _lru_fail("cache state changed during operation; retry")
                end
                set lru_cm_same to no
                try
                    if lru_cm_stored.id is current.id then
                        if lru_cm_stored.revision is current.revision then
                            if lru_cm_stored.epoch is current.epoch then
                                set lru_cm_same to yes
                            end
                        end
                    end
                catch problem
                    set lru_cm_same to no
                end
                if lru_cm_same is no then
                    _lru_fail("cache state changed during operation; retry")
                end
                if not _lru_is_whole_in_range(current.revision, 0, LRU_MAX_COUNTER) then
                    _lru_fail("cache state revision is inconsistent")
                end
                if not _lru_is_whole_in_range(next.revision, current.revision + 1, LRU_MAX_COUNTER) then
                    _lru_fail("cache state revision is inconsistent")
                end
                if next.id is not current.id or next.epoch < current.epoch then
                    _lru_fail("cache state revision is inconsistent")
                end
            end
            _lru_check_global_budget(next.id, next)
            set _lru_stores to collections.put(_lru_stores, next.id, next)
            give back next
        end

        to _lru_evict_state(current)
            if length(current.order) is 0 then
                give back current
            end
            set lru_es_victim_key to current.order[0]
            set lru_es_victim to _lru_map_find(current.entries, lru_es_victim_key)
            if lru_es_victim is nothing then
                _lru_fail("cache index is inconsistent")
            end
            set lru_es_victim_bytes to lru_es_victim.bytes
            if not _lru_is_whole_in_range(lru_es_victim_bytes, 0, LRU_MAX_GLOBAL_BYTES) then
                _lru_fail("cache index is inconsistent")
            end
            set lru_es_entry_bytes to _lru_entry_bytes_from_state(current)
            if lru_es_victim_bytes > lru_es_entry_bytes then
                _lru_fail("cache index is inconsistent")
            end
            set lru_es_next_epoch to _lru_next_counter(current.epoch, "mutation counter")
            set lru_es_next_evictions to _lru_next_counter(current.evictions, "eviction counter")
            set lru_es_next_entries to _lru_map_without(current.entries, lru_es_victim_key)
            set lru_es_next_order to _lru_order_without(current.order, lru_es_victim_key)
            set lru_es_next_meta to _lru_state_metadata_bytes(lru_es_victim_key, lru_es_victim.value, current.last_key, current.last_value, lru_es_next_entries)
            set lru_es_next_bytes to lru_es_entry_bytes - lru_es_victim_bytes + lru_es_next_meta
            set lru_es_next_revision to _lru_next_counter(current.revision, "mutation revision")
            give back {
                id: current.id,
                token: current.token,
                checksum: current.checksum,
                revision: lru_es_next_revision,
                epoch: lru_es_next_epoch,
                bytes: lru_es_next_bytes,
                meta_bytes: lru_es_next_meta,
                capacity: current.capacity,
                entries: lru_es_next_entries,
                order: lru_es_next_order,
                hits: current.hits,
                misses: current.misses,
                evictions: lru_es_next_evictions,
                has_eviction: yes,
                last_evicted_key: lru_es_victim_key,
                last_evicted_value: lru_es_victim.value,
                last_key: current.last_key,
                last_value: current.last_value,
                last_hit: current.last_hit
            }
        end

        to _lru_impl_new_cache(capacity)
            if not _lru_valid_capacity(capacity) then
                _lru_fail("capacity must be a whole number from 1 to " + to_text(LRU_MAX_CAPACITY))
            end
            if length(_lru_stores.entries) >= LRU_MAX_CACHES then
                _lru_fail("cache registry is full; delete unused caches first")
            end
            if _lru_next_id > LRU_MAX_SAFE_ID then
                _lru_fail("cache id space is exhausted")
            end
            set lru_nc_cache_id to _lru_next_id
            set lru_nc_token to _lru_derive_token(lru_nc_cache_id, capacity)
            set lru_nc_checksum to _lru_handle_checksum(lru_nc_cache_id, capacity, 0, lru_nc_token)
            set lru_nc_state to {
                id: lru_nc_cache_id,
                token: lru_nc_token,
                checksum: lru_nc_checksum,
                revision: 0,
                epoch: 0,
                bytes: 0,
                meta_bytes: 0,
                capacity: capacity,
                entries: collections.defaultdict(nothing),
                order: [],
                hits: 0,
                misses: 0,
                evictions: 0,
                has_eviction: no,
                last_evicted_key: nothing,
                last_evicted_value: nothing,
                last_key: nothing,
                last_value: nothing,
                last_hit: no
            }
            // Build the complete authenticated handle before consuming the id and
            // committing the registry entry so failures leave no partial state.
            set lru_nc_handle to _lru_handle(lru_nc_state)
            _lru_commit(nothing, lru_nc_state)
            set _lru_next_id to lru_nc_cache_id + 1
            give back lru_nc_handle
        end

        to _lru_impl_get(cache, key)
            set lru_g_current to _lru_core_lookup(cache)
            set key to _lru_normalize_key(key)
            set lru_g_found to _lru_map_find(lru_g_current.entries, key)
            if lru_g_found is nothing then
                set lru_g_next_misses to _lru_next_counter(lru_g_current.misses, "miss counter")
                set lru_g_entry_bytes to _lru_entry_bytes_from_state(lru_g_current)
                set lru_g_miss_meta to _lru_state_metadata_bytes(lru_g_current.last_evicted_key, lru_g_current.last_evicted_value, key, nothing, lru_g_current.entries)
                set lru_g_miss_revision to _lru_next_counter(lru_g_current.revision, "mutation revision")
                set lru_g_next to {
                    id: lru_g_current.id,
                    token: lru_g_current.token,
                    checksum: lru_g_current.checksum,
                    revision: lru_g_miss_revision,
                    epoch: lru_g_current.epoch,
                    bytes: lru_g_entry_bytes + lru_g_miss_meta,
                    meta_bytes: lru_g_miss_meta,
                    capacity: lru_g_current.capacity,
                    entries: lru_g_current.entries,
                    order: lru_g_current.order,
                    hits: lru_g_current.hits,
                    misses: lru_g_next_misses,
                    evictions: lru_g_current.evictions,
                    has_eviction: lru_g_current.has_eviction,
                    last_evicted_key: lru_g_current.last_evicted_key,
                    last_evicted_value: lru_g_current.last_evicted_value,
                    last_key: key,
                    last_value: nothing,
                    last_hit: no
                }
                _lru_commit(lru_g_current, lru_g_next)
                give back nothing
            end
            set lru_g_next_hits to _lru_next_counter(lru_g_current.hits, "hit counter")
            // One detached result clone is enough; internal state keeps the
            // already-detached stored value reference.
            set lru_g_result to _lru_clone(lru_g_found.value)
            set lru_g_next_order to _lru_order_without(lru_g_current.order, key)
            append("lru_g_next_order", key)
            set lru_g_entry_bytes to _lru_entry_bytes_from_state(lru_g_current)
            set lru_g_hit_meta to _lru_state_metadata_bytes(lru_g_current.last_evicted_key, lru_g_current.last_evicted_value, key, lru_g_found.value, lru_g_current.entries)
            set lru_g_hit_revision to _lru_next_counter(lru_g_current.revision, "mutation revision")
            set lru_g_next to {
                id: lru_g_current.id,
                token: lru_g_current.token,
                checksum: lru_g_current.checksum,
                revision: lru_g_hit_revision,
                epoch: lru_g_current.epoch,
                bytes: lru_g_entry_bytes + lru_g_hit_meta,
                meta_bytes: lru_g_hit_meta,
                capacity: lru_g_current.capacity,
                entries: lru_g_current.entries,
                order: lru_g_next_order,
                hits: lru_g_next_hits,
                misses: lru_g_current.misses,
                evictions: lru_g_current.evictions,
                has_eviction: lru_g_current.has_eviction,
                last_evicted_key: lru_g_current.last_evicted_key,
                last_evicted_value: lru_g_current.last_evicted_value,
                last_key: key,
                last_value: lru_g_found.value,
                last_hit: yes
            }
            // Produce the detached return value before the registry commit so no
            // clone/allocation failure can occur after state has changed.
            _lru_commit(lru_g_current, lru_g_next)
            give back lru_g_result
        end

        to _lru_impl_put(cache, key, value)
            set lru_p_current to _lru_core_lookup(cache)
            set key to _lru_normalize_key(key)
            set lru_p_key_bytes to _lru_key_bytes(key)
            set lru_p_cloned to _lru_clone_measured(value)
            set lru_p_stored_value to lru_p_cloned.value
            set lru_p_entry_bytes to lru_p_key_bytes + lru_p_cloned.bytes + LRU_STRUCTURAL_ENTRY_BYTES
            set lru_p_old_entry to _lru_map_find(lru_p_current.entries, key)
            set lru_p_old_bytes to 0
            set lru_p_current_entry_bytes to _lru_entry_bytes_from_state(lru_p_current)
            if lru_p_old_entry is not nothing then
                set lru_p_old_bytes to lru_p_old_entry.bytes
                if not _lru_is_whole_in_range(lru_p_old_bytes, 0, LRU_MAX_GLOBAL_BYTES) or lru_p_old_bytes > lru_p_current_entry_bytes then
                    _lru_fail("cache index is inconsistent")
                end
            end
            set lru_p_next_order to _lru_order_without(lru_p_current.order, key)
            append("lru_p_next_order", key)
            set lru_p_next_epoch to _lru_next_counter(lru_p_current.epoch, "mutation counter")
            set lru_p_next_entries to collections.put(lru_p_current.entries, key, {key: key, value: lru_p_stored_value, bytes: lru_p_entry_bytes})
            set lru_p_next_meta to _lru_state_metadata_bytes(lru_p_current.last_evicted_key, lru_p_current.last_evicted_value, key, lru_p_stored_value, lru_p_next_entries)
            set lru_p_next_revision to _lru_next_counter(lru_p_current.revision, "mutation revision")
            set lru_p_next to {
                id: lru_p_current.id,
                token: lru_p_current.token,
                checksum: lru_p_current.checksum,
                revision: lru_p_next_revision,
                epoch: lru_p_next_epoch,
                bytes: lru_p_current_entry_bytes - lru_p_old_bytes + lru_p_entry_bytes + lru_p_next_meta,
                meta_bytes: lru_p_next_meta,
                capacity: lru_p_current.capacity,
                entries: lru_p_next_entries,
                order: lru_p_next_order,
                hits: lru_p_current.hits,
                misses: lru_p_current.misses,
                evictions: lru_p_current.evictions,
                has_eviction: lru_p_current.has_eviction,
                last_evicted_key: lru_p_current.last_evicted_key,
                last_evicted_value: lru_p_current.last_evicted_value,
                last_key: key,
                last_value: lru_p_stored_value,
                last_hit: lru_p_current.last_hit
            }
            while length(lru_p_next.order) > lru_p_current.capacity
                set lru_p_next to _lru_evict_state(lru_p_next)
            end
            // Build and authenticate the returned handle before the single
            // registry commit, then budget-check and commit atomically.
            set lru_p_handle to _lru_handle(lru_p_next)
            _lru_commit(lru_p_current, lru_p_next)
            give back lru_p_handle
        end

        to _lru_impl_evict(cache)
            set lru_e_current to _lru_core_lookup(cache)
            if length(lru_e_current.order) is 0 then
                give back _lru_handle(lru_e_current)
            end
            set lru_e_next to _lru_evict_state(lru_e_current)
            set lru_e_handle to _lru_handle(lru_e_next)
            _lru_commit(lru_e_current, lru_e_next)
            give back lru_e_handle
        end

        to _lru_impl_size(cache)
            give back length(_lru_core_lookup(cache).order)
        end

        to _lru_impl_peek(cache, key)
            set lru_pk_current to _lru_core_lookup(cache)
            set key to _lru_normalize_key(key)
            set lru_pk_found to _lru_map_find(lru_pk_current.entries, key)
            if lru_pk_found is nothing then
                give back nothing
            end
            give back _lru_clone(lru_pk_found.value)
        end

        to _lru_impl_contains_key(cache, key)
            set lru_ck_current to _lru_core_lookup(cache)
            set key to _lru_normalize_key(key)
            give back _lru_map_find(lru_ck_current.entries, key) is not nothing
        end

        to _lru_impl_clear(cache)
            set lru_clr_current to _lru_core_lookup(cache)
            set lru_clr_next_epoch to _lru_next_counter(lru_clr_current.epoch, "mutation counter")
            set lru_clr_next_revision to _lru_next_counter(lru_clr_current.revision, "mutation revision")
            set lru_clr_next to {
                id: lru_clr_current.id,
                token: lru_clr_current.token,
                checksum: lru_clr_current.checksum,
                revision: lru_clr_next_revision,
                epoch: lru_clr_next_epoch,
                bytes: 0,
                meta_bytes: 0,
                capacity: lru_clr_current.capacity,
                entries: collections.defaultdict(nothing),
                order: [],
                hits: 0,
                misses: 0,
                evictions: 0,
                has_eviction: no,
                last_evicted_key: nothing,
                last_evicted_value: nothing,
                last_key: nothing,
                last_value: nothing,
                last_hit: no
            }
            set lru_clr_handle to _lru_handle(lru_clr_next)
            _lru_commit(lru_clr_current, lru_clr_next)
            give back lru_clr_handle
        end

        to _lru_impl_stats(cache)
            set lru_st_current to _lru_core_lookup(cache)
            give back {
                capacity: lru_st_current.capacity,
                size: length(lru_st_current.order),
                hits: lru_st_current.hits,
                misses: lru_st_current.misses,
                evictions: lru_st_current.evictions,
                has_eviction: lru_st_current.has_eviction,
                last_evicted_key: _lru_clone(lru_st_current.last_evicted_key),
                last_evicted_value: _lru_clone(lru_st_current.last_evicted_value),
                last_key: _lru_clone(lru_st_current.last_key),
                last_value: _lru_clone(lru_st_current.last_value),
                last_hit: lru_st_current.last_hit
            }
        end

        to _lru_impl_capacity(cache)
            give back _lru_core_lookup(cache).capacity
        end

        to _lru_impl_delete_cache(cache)
            set lru_dc_current to _lru_core_lookup(cache)
            set lru_dc_kept to collections.defaultdict(nothing)
            for each pair in _lru_stores.entries
                if pair[0] is not lru_dc_current.id then
                    set lru_dc_kept to collections.put(lru_dc_kept, pair[0], pair[1])
                end
            end
            set _lru_stores to lru_dc_kept
            give back yes
        end

        to _lru_impl_cache_keys(cache)
            set lru_k_current to _lru_core_lookup(cache)
            set lru_k_names to []
            for each lru_k_entry in lru_k_current.order
                append("lru_k_names", lru_k_entry)
            end
            give back lru_k_names
        end

        to _lru_impl_keys(cache)
            give back _lru_impl_cache_keys(cache)
        end
            set lru_runtime to {
            new_cache: _lru_impl_new_cache,
            get: _lru_impl_get,
            put: _lru_impl_put,
            evict: _lru_impl_evict,
            size: _lru_impl_size,
            peek: _lru_impl_peek,
            contains_key: _lru_impl_contains_key,
            keys: _lru_impl_keys,
            cache_keys: _lru_impl_cache_keys,
            clear: _lru_impl_clear,
            stats: _lru_impl_stats,
            capacity: _lru_impl_capacity,
            delete_cache: _lru_impl_delete_cache
            }
        end
        set lru_dispatch to lru_runtime.new_cache
        give back lru_dispatch(capacity)
    end

    to get(cache, key)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.get
        give back lru_dispatch(cache, key)
    end

    to put(cache, key, value)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.put
        give back lru_dispatch(cache, key, value)
    end

    to evict(cache)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.evict
        give back lru_dispatch(cache)
    end

    to size(cache)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.size
        give back lru_dispatch(cache)
    end

    to peek(cache, key)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.peek
        give back lru_dispatch(cache, key)
    end

    to contains_key(cache, key)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.contains_key
        give back lru_dispatch(cache, key)
    end

    to keys(cache)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.keys
        give back lru_dispatch(cache)
    end

    to cache_keys(cache)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.cache_keys
        give back lru_dispatch(cache)
    end

    to clear(cache)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.clear
        give back lru_dispatch(cache)
    end

    to stats(cache)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.stats
        give back lru_dispatch(cache)
    end

    to capacity(cache)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.capacity
        give back lru_dispatch(cache)
    end

    to delete_cache(cache)
        if lru_runtime is nothing then
            try
                set lru_boot_init to new_cache(nothing)
            catch error of Runtime lru_boot_problem
                set lru_boot_init to nothing
            end
        end
        set lru_dispatch to lru_runtime.delete_cache
        give back lru_dispatch(cache)
    end

    // Internal record-key enumeration goes through the isolated helper module,
    // so exporting this cache-keys function cannot shadow the ambient builtin.
    export new_cache, get, put, evict, size, peek, contains_key, keys, cache_keys, clear, stats, capacity, delete_cache, hmac_sha256
end
