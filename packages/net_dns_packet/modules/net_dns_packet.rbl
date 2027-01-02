import hash
import uuid to uuid

module net_dns_packet
    constant DNS_MAX_WIRE_BYTES to 65535
    constant DNS_MAX_NAME_COUNT to 1024
    constant DNS_MAX_DECODE_WORK to 65536
    constant DNS_MAX_EXPANDED_BYTES to 65536
    constant DNS_MAX_POINTER_HOPS to 128
    constant DNS_MAX_ECH_NESTING_DEPTH to 8
    constant DNS_MAX_ECH_NODES to 1024
    constant DNS_MAX_ECH_WORK to 8192
    constant DNS_MAX_BOUNDARY_COUNT to 4096
    constant DNS_OFFSET_TRIE_SHIFTS to [4096, 256, 16, 1]
    constant DNS_DECODE_CACHE_CAPACITY to 16
    constant DNS_DECODE_CACHE_MAX_WIRE_BYTES to 8192
    constant DNS_DECODE_CACHE_MAX_BOUNDARIES to 2048
    constant DNS_DECODE_CACHE_MAX_BYTES to 1048576
    constant DNS_DECODE_CACHE_CONTEXT_OVERHEAD to 512
    constant DNS_DECODE_CACHE_SEAL_OVERHEAD to 256
    constant DNS_DECODE_CACHE_WIRE_BYTE_COST to 8
    constant DNS_DECODE_CACHE_TRIE_NODE_COST to 64
    constant DNS_DECODE_CACHE_TRIE_SLOT_COST to 8
    constant DNS_DECODE_STATS_MAX to 1000000000000000

    constant _NDP_BYTE_XOR8 to to (left, right)
        set bx_left to floor(left)
        set bx_right to floor(right)
        set bx_result to 0
        set bx_place to 1
        set bx_step to 0
        while bx_step < 8
            set bx_lb to bx_left % 2
            set bx_rb to bx_right % 2
            if not (bx_lb is bx_rb) then
                set bx_result to bx_result + bx_place
            end
            set bx_left to floor(bx_left / 2)
            set bx_right to floor(bx_right / 2)
            set bx_place to bx_place * 2
            set bx_step to bx_step + 1
        end
        give back bx_result
    end

    // Standard RFC 2104 / FIPS 198-1 HMAC-SHA256 over byte lists using the
    // runtime's native SHA-256 primitive. The key is normalized per HMAC.
    constant _NDP_HMAC_SHA256_HEX to to (key_bytes, message_bytes)
        if not is_list(key_bytes) or not is_list(message_bytes) then
            give back nothing
        end
        set hk_key to []
        for each key_byte in key_bytes
            append("hk_key", floor(key_byte))
        end
        if length(hk_key) > 64 then
            set hk_key to hex.decode(hash.sha256(hk_key))
        end
        while length(hk_key) < 64
            append("hk_key", 0)
        end
        set hk_inner to []
        set hk_outer to []
        set hk_index to 0
        while hk_index < 64
            set hk_byte to hk_key[hk_index]
            append("hk_inner", _NDP_BYTE_XOR8(hk_byte, 54))
            append("hk_outer", _NDP_BYTE_XOR8(hk_byte, 92))
            set hk_index to hk_index + 1
        end
        for each message_byte in message_bytes
            append("hk_inner", floor(message_byte))
        end
        set hk_inner_digest to hex.decode(hash.sha256(hk_inner))
        for each digest_byte in hk_inner_digest
            append("hk_outer", digest_byte)
        end
        give back hash.sha256(hk_outer)
    end

    constant _NDP_IS_STRONG_UUID_V4 to to (candidate)
        if not is_text(candidate) then
            give back no
        end
        if length(candidate) is not 36 then
            give back no
        end
        if text.slice(candidate, 8, 1) is not "-" or text.slice(candidate, 13, 1) is not "-" then
            give back no
        end
        if text.slice(candidate, 18, 1) is not "-" or text.slice(candidate, 23, 1) is not "-" then
            give back no
        end
        set uuid_hex to "0123456789abcdef"
        set uuid_index to 0
        while uuid_index < 36
            if uuid_index is not 8 and uuid_index is not 13 and uuid_index is not 18 and uuid_index is not 23 then
                set uuid_char to text.slice(candidate, uuid_index, 1)
                if text.index_of(uuid_hex, uuid_char) is nothing then
                    give back no
                end
            end
            set uuid_index to uuid_index + 1
        end
        if text.slice(candidate, 14, 1) is not "4" then
            give back no
        end
        set uuid_variant to text.slice(candidate, 19, 1)
        if uuid_variant is not "8" and uuid_variant is not "9" and uuid_variant is not "a" and uuid_variant is not "b" then
            give back no
        end
        give back yes
    end

    // Statistical sanity checks on a bounded series of v4 UUID samples. This
    // detects formatting stubs, constant generators, and prefix-only counters,
    // but pure Redblue has no branchless or direct OS CSPRNG primitive to prove
    // cryptographic unpredictability; that residual limitation is recorded in
    // docs/ledger/net_dns_packet.md as [BLOCKED_BY_CORE].
    constant _NDP_UUID_SERIES_HAS_ENTROPY_SIGNAL to to (samples)
        if not is_list(samples) or length(samples) < 16 then
            give back no
        end
        set uhs_check_index to 0
        while uhs_check_index < 36
            if uhs_check_index is not 8 and uhs_check_index is not 13 and uhs_check_index is not 18 and uhs_check_index is not 23 and uhs_check_index is not 14 and uhs_check_index is not 19 then
                set uhs_seen_chars to []
                for each uhs_sample in samples
                    if not is_text(uhs_sample) or length(uhs_sample) is not 36 then
                        give back no
                    end
                    set uhs_char to text.slice(uhs_sample, uhs_check_index, 1)
                    set uhs_known to no
                    for each uhs_seen in uhs_seen_chars
                        if uhs_seen is uhs_char then
                            set uhs_known to yes
                        end
                    end
                    if not uhs_known then
                        set uhs_seen_chars to push(uhs_seen_chars, uhs_char)
                    end
                end
                if length(uhs_seen_chars) < 3 then
                    give back no
                end
            end
            set uhs_check_index to uhs_check_index + 1
        end
        set uhs_all_chars to []
        for each uhs_sample in samples
            set uhs_char_index to 0
            while uhs_char_index < 36
                if uhs_char_index is not 8 and uhs_char_index is not 13 and uhs_char_index is not 18 and uhs_char_index is not 23 then
                    set uhs_char to text.slice(uhs_sample, uhs_char_index, 1)
                    set uhs_known to no
                    for each uhs_seen in uhs_all_chars
                        if uhs_seen is uhs_char then
                            set uhs_known to yes
                        end
                    end
                    if not uhs_known then
                        set uhs_all_chars to push(uhs_all_chars, uhs_char)
                    end
                end
                set uhs_char_index to uhs_char_index + 1
            end
        end
        if length(uhs_all_chars) < 14 then
            give back no
        end
        give back yes
    end

    constant _NDP_SEAL_SELFTEST_KEY to [11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11, 11]
    constant _NDP_SEAL_SELFTEST_MSG to bytes_from_text("Hi There")

    // Explicit host OS CSPRNG collection: uuid.generate() is the runtime's
    // getrandom(2)/dev/urandom-backed version-4 UUID primitive. Require 16
    // distinct canonical v4 UUID samples (bounded retry), reject obvious
    // deterministic/prefix-only series through per-position variation and
    // alphabet-coverage checks, and mix all samples with domain separation into
    // a 32-byte process-private HMAC key. Proving unpredictability requires a
    // core CSPRNG primitive; see docs/ledger/net_dns_packet.md [BLOCKED_BY_CORE].
    constant _NDP_CONTEXT_SEAL_KEY_FACTORY to to ()
        // Self-check the HMAC construction against RFC 4231 test case 1 before
        // deriving or accepting any process key.
        if not (_NDP_HMAC_SHA256_HEX(_NDP_SEAL_SELFTEST_KEY, _NDP_SEAL_SELFTEST_MSG) is "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7") then
            assert(no, "net_dns_packet: HMAC-SHA256 self-check failed")
        end
        set seal_seen to []
        set seal_attempt to 0
        while length(seal_seen) < 16 and seal_attempt < 256
            set seal_sample to nothing
            try
                set seal_sample to uuid.generate()
            catch problem
                set seal_sample to nothing
            end
            if _NDP_IS_STRONG_UUID_V4(seal_sample) then
                set seal_duplicate to no
                if seal_sample is in seal_seen then
                    set seal_duplicate to yes
                end
                if not seal_duplicate then
                    append("seal_seen", seal_sample)
                end
            end
            set seal_attempt to seal_attempt + 1
        end
        if length(seal_seen) < 16 then
            assert(no, "net_dns_packet: host CSPRNG uuid.generate() unavailable, weak, deterministic, or repeating")
        end
        if not _NDP_UUID_SERIES_HAS_ENTROPY_SIGNAL(seal_seen) then
            assert(no, "net_dns_packet: host CSPRNG uuid.generate() unavailable, weak, deterministic, or repeating")
        end
        set seal_material to "net_dns_packet|context-seal|hmac-sha256|v2|csprng"
        set seal_index to 0
        while seal_index < length(seal_seen)
            set seal_material to seal_material + "|u" + to_text(seal_index + 1) + "|" + seal_seen[seal_index]
            set seal_index to seal_index + 1
        end
        give back hex.decode(hash.sha256(seal_material))
    end
    constant _NDP_CONTEXT_SEAL_KEY_BYTES to _NDP_CONTEXT_SEAL_KEY_FACTORY()

    to stats_saturating_add(current, delta)
        if not is_finite_number(current) or current < 0 then
            set current to 0
        end
        if not is_finite_number(delta) or delta <= 0 then
            give back current
        end
        if delta >= DNS_DECODE_STATS_MAX - current then
            give back DNS_DECODE_STATS_MAX
        end
        give back current + delta
    end

    // Explicit bounded LRU cache for sealed decode contexts. Keys are compact
    // deterministic SHA-256 digests over canonical wire bytes plus shaping
    // flags, so cache keys never retain whole caller wire lists. The store is
    // process-private, capped at DNS_DECODE_CACHE_CAPACITY entries, and
    // exposes narrow stats/maintenance hooks for validation tests.
    constant _NDP_DECODE_CACHE_FACTORY to to ()
        set ndp_cache_entries to []
        set ndp_cache_hits to 0
        set ndp_cache_misses to 0
        set ndp_cache_evictions to 0
        set ndp_cache_rejections to 0
        set ndp_budget_work_units to 0
        set ndp_budget_work_limit_hits to 0
        set ndp_budget_boundary_limit_hits to 0
        set ndp_budget_expanded_limit_hits to 0
        set ndp_budget_pointer_limit_hits to 0
        set ndp_budget_name_count_limit_hits to 0
        to ndp_cache_trie_accounting(root)
            if root is nothing then
                give back {ok: yes, nodes: 0, slots: 0}
            end
            set acct_stack to [root]
            set acct_index to 0
            set acct_nodes to 0
            set acct_slots to 0
            while acct_index < length(acct_stack)
                set acct_node to acct_stack[acct_index]
                set acct_index to acct_index + 1
                set acct_nodes to acct_nodes + 1
                if acct_nodes > DNS_MAX_BOUNDARY_COUNT * 4 + 1 then
                    give back {ok: no, nodes: acct_nodes, slots: acct_slots}
                end
                if not is_record(acct_node) then
                    give back {ok: no, nodes: acct_nodes, slots: acct_slots}
                end
                if not record_has_field(acct_node, "children") or not is_list(acct_node.children) then
                    give back {ok: no, nodes: acct_nodes, slots: acct_slots}
                end
                set acct_children to acct_node.children
                if length(acct_children) is 16 then
                    set acct_slots to acct_slots + 16
                    set acct_slot to 0
                    while acct_slot < 16
                        set acct_child to acct_children[acct_slot]
                        if acct_child is not nothing then
                            set acct_stack to push(acct_stack, acct_child)
                        end
                        set acct_slot to acct_slot + 1
                    end
                else
                    if not (length(acct_children) is 0) then
                        give back {ok: no, nodes: acct_nodes, slots: acct_slots}
                    end
                end
            end
            give back {ok: yes, nodes: acct_nodes, slots: acct_slots}
        end
        to ndp_cache_entry_account(value)
            if not is_record(value) then
                give back {ok: no, bytes: DNS_DECODE_CACHE_MAX_BYTES + 1, nodes: 0, slots: 0, wire_bytes: 0, boundaries: 0}
            end
            if not is_list(value.wire) or not is_record(value.boundaries) then
                give back {ok: no, bytes: DNS_DECODE_CACHE_MAX_BYTES + 1, nodes: 0, slots: 0, wire_bytes: 0, boundaries: 0}
            end
            if not record_has_field(value.boundaries, "root") or not record_has_field(value.boundaries, "count") then
                give back {ok: no, bytes: DNS_DECODE_CACHE_MAX_BYTES + 1, nodes: 0, slots: 0, wire_bytes: 0, boundaries: 0}
            end
            if not is_finite_number(value.boundaries.count) then
                give back {ok: no, bytes: DNS_DECODE_CACHE_MAX_BYTES + 1, nodes: 0, slots: 0, wire_bytes: 0, boundaries: 0}
            end
            if not (floor(value.boundaries.count) is value.boundaries.count) then
                give back {ok: no, bytes: DNS_DECODE_CACHE_MAX_BYTES + 1, nodes: 0, slots: 0, wire_bytes: 0, boundaries: 0}
            end
            if value.boundaries.count < 0 then
                give back {ok: no, bytes: DNS_DECODE_CACHE_MAX_BYTES + 1, nodes: 0, slots: 0, wire_bytes: 0, boundaries: 0}
            end
            set acct_trie to ndp_cache_trie_accounting(value.boundaries.root)
            if not acct_trie.ok then
                give back {ok: no, bytes: DNS_DECODE_CACHE_MAX_BYTES + 1, nodes: acct_trie.nodes, slots: acct_trie.slots, wire_bytes: length(value.wire), boundaries: floor(value.boundaries.count)}
            end
            set acct_wire_bytes to length(value.wire)
            // Charge actual retained structure: wire list slots, every
            // reachable persistent trie node record, every 16-slot child
            // table entry, plus context/seal/key record overhead.
            set acct_bytes to DNS_DECODE_CACHE_CONTEXT_OVERHEAD + DNS_DECODE_CACHE_SEAL_OVERHEAD + acct_wire_bytes * DNS_DECODE_CACHE_WIRE_BYTE_COST + acct_trie.nodes * DNS_DECODE_CACHE_TRIE_NODE_COST + acct_trie.slots * DNS_DECODE_CACHE_TRIE_SLOT_COST
            if acct_bytes > DNS_DECODE_CACHE_MAX_BYTES then
                give back {ok: no, bytes: DNS_DECODE_CACHE_MAX_BYTES + 1, nodes: acct_trie.nodes, slots: acct_trie.slots, wire_bytes: acct_wire_bytes, boundaries: floor(value.boundaries.count)}
            end
            give back {ok: yes, bytes: acct_bytes, nodes: acct_trie.nodes, slots: acct_trie.slots, wire_bytes: acct_wire_bytes, boundaries: floor(value.boundaries.count)}
        end
        to ndp_cache_entry_bytes(value)
            set ecb_account to ndp_cache_entry_account(value)
            give back ecb_account.bytes
        end
        to ndp_cache_entry_eligible(value)
            if not is_record(value) then
                give back no
            end
            if not is_list(value.wire) or not is_record(value.boundaries) then
                give back no
            end
            if length(value.wire) > DNS_DECODE_CACHE_MAX_WIRE_BYTES then
                give back no
            end
            if not is_finite_number(value.boundaries.count) then
                give back no
            end
            if not (floor(value.boundaries.count) is value.boundaries.count) then
                give back no
            end
            if value.boundaries.count < 0 or value.boundaries.count > DNS_DECODE_CACHE_MAX_BOUNDARIES then
                give back no
            end
            set elig_account to ndp_cache_entry_account(value)
            if not elig_account.ok then
                give back no
            end
            // Fail closed on forged or unsealed contexts: require full context
            // validation (canonical wire, strict/sealed flags, deep boundary
            // trie validation, and the private seal digest), plus fresh full
            // decode budgets so cached hits cannot inherit exhausted state.
            if not context_is_valid(value) then
                give back no
            end
            if not (value.work is DNS_MAX_DECODE_WORK) or not (value.expanded is DNS_MAX_EXPANDED_BYTES) then
                give back no
            end
            if not record_has_field(value, "boundary_seal") or not is_text(value.boundary_seal) then
                give back no
            end
            give back yes
        end
        to ndp_cache_key_matches_wire(key, wire)
            if not is_text(key) or not is_list(wire) then
                give back no
            end
            if length(wire) > DNS_DECODE_CACHE_MAX_WIRE_BYTES then
                give back no
            end
            set wire_suffix to to_text(length(wire)) + "|" + hash.sha256(wire)
            give back ends_with(key, wire_suffix)
        end
        to ndp_cache_bound_key(base_key, value)
            if not is_text(base_key) or not is_record(value) then
                give back nothing
            end
            if not record_has_field(value, "boundary_seal") or not is_text(value.boundary_seal) then
                give back nothing
            end
            give back base_key + "|" + value.boundary_seal
        end
        to ndp_cache_total_bytes()
            set total to 0
            set total_index to 0
            while total_index < length(ndp_cache_entries)
                set total to total + ndp_cache_entries[total_index].bytes
                set total_index to total_index + 1
            end
            give back total
        end
        to ndp_cache_get(key)
            if not is_text(key) then
                set ndp_cache_misses to stats_saturating_add(ndp_cache_misses, 1)
                give back {hit: no, value: nothing}
            end
            set ndp_found_index to -1
            set ndp_index to 0
            while ndp_index < length(ndp_cache_entries)
                if ndp_cache_entries[ndp_index].base_key is key then
                    set ndp_found_index to ndp_index
                end
                set ndp_index to ndp_index + 1
            end
            if ndp_found_index < 0 then
                set ndp_cache_misses to stats_saturating_add(ndp_cache_misses, 1)
                give back {hit: no, value: nothing}
            end
            set ndp_found_entry to ndp_cache_entries[ndp_found_index]
            set ndp_found_value to ndp_found_entry.value
            set ndp_found_valid to no
            // No fast path: every cache hit revalidates canonical wire,
            // strict/sealed flags, fresh budgets, the complete persistent
            // boundary trie, and the recomputed HMAC seal, then binds the
            // request key to the cached wire digest and seal.
            if is_record(ndp_found_entry) and is_text(ndp_found_entry.base_key) and is_text(ndp_found_entry.key) then
                if is_record(ndp_found_value) then
                    if is_list(ndp_found_value.wire) and is_record(ndp_found_value.boundaries) then
                        if length(ndp_found_value.wire) <= DNS_DECODE_CACHE_MAX_WIRE_BYTES and is_finite_number(ndp_found_value.boundaries.count) and (floor(ndp_found_value.boundaries.count) is ndp_found_value.boundaries.count) and ndp_found_value.boundaries.count >= 0 and ndp_found_value.boundaries.count <= DNS_DECODE_CACHE_MAX_BOUNDARIES then
                            // Full sealed-context validation on every hit: canonical
                            // wire, strict/sealed flags, full persistent trie shape
                            // and leaf bounds/count, fresh budgets, and recomputed
                            // HMAC seal. No synthetic-account or shallow fast path.
                            if context_is_valid(ndp_found_value) then
                                if ndp_found_value.work is DNS_MAX_DECODE_WORK and ndp_found_value.expanded is DNS_MAX_EXPANDED_BYTES then
                                    if record_has_field(ndp_found_entry, "boundary_seal") and is_text(ndp_found_entry.boundary_seal) and record_has_field(ndp_found_value, "boundary_seal") and is_text(ndp_found_value.boundary_seal) and constant_time_text_equal(ndp_found_entry.boundary_seal, ndp_found_value.boundary_seal) then
                                        if ndp_found_entry.boundary_count is ndp_found_value.boundaries.count and ndp_found_entry.min_offset is ndp_found_value.min_offset then
                                            if ndp_cache_key_matches_wire(key, ndp_found_value.wire) then
                                                set ndp_expected_key to ndp_cache_bound_key(key, ndp_found_value)
                                                if not (ndp_expected_key is nothing) and ndp_found_entry.key is ndp_expected_key then
                                                    set ndp_found_valid to yes
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
            if not ndp_found_valid then
                // Drop any corrupted or forged cache entry rather than serving it.
                set ndp_rebuilt to []
                set ndp_index to 0
                while ndp_index < length(ndp_cache_entries)
                    if not (ndp_index is ndp_found_index) then
                        set ndp_rebuilt to push(ndp_rebuilt, ndp_cache_entries[ndp_index])
                    end
                    set ndp_index to ndp_index + 1
                end
                set ndp_cache_entries to ndp_rebuilt
                set ndp_cache_rejections to stats_saturating_add(ndp_cache_rejections, 1)
                set ndp_cache_misses to stats_saturating_add(ndp_cache_misses, 1)
                give back {hit: no, value: nothing}
            end
            set ndp_reordered to [ndp_found_entry]
            set ndp_index to 0
            while ndp_index < length(ndp_cache_entries)
                if not (ndp_index is ndp_found_index) then
                    set ndp_reordered to push(ndp_reordered, ndp_cache_entries[ndp_index])
                end
                set ndp_index to ndp_index + 1
            end
            set ndp_cache_entries to ndp_reordered
            set ndp_cache_hits to stats_saturating_add(ndp_cache_hits, 1)
            give back {hit: yes, value: ndp_found_entry.value}
        end
        to ndp_cache_put(key, value)
            if not is_text(key) then
                set ndp_cache_rejections to stats_saturating_add(ndp_cache_rejections, 1)
                give back value
            end
            if not ndp_cache_entry_eligible(value) then
                set ndp_cache_rejections to stats_saturating_add(ndp_cache_rejections, 1)
                give back value
            end
            if not ndp_cache_key_matches_wire(key, value.wire) then
                set ndp_cache_rejections to stats_saturating_add(ndp_cache_rejections, 1)
                give back value
            end
            set ndp_full_key to ndp_cache_bound_key(key, value)
            if ndp_full_key is nothing then
                set ndp_cache_rejections to stats_saturating_add(ndp_cache_rejections, 1)
                give back value
            end
            set ndp_entry_account to ndp_cache_entry_account(value)
            set ndp_entry_bytes to ndp_entry_account.bytes
            set ndp_rebuilt to [{
                key: ndp_full_key,
                base_key: key,
                value: value,
                bytes: ndp_entry_bytes,
                nodes: ndp_entry_account.nodes,
                slots: ndp_entry_account.slots,
                wire_bytes: ndp_entry_account.wire_bytes,
                boundaries: ndp_entry_account.boundaries,
                validated: yes,
                boundary_seal: value.boundary_seal,
                boundary_count: value.boundaries.count,
                min_offset: value.min_offset
            }]
            set ndp_index to 0
            while ndp_index < length(ndp_cache_entries)
                if not (ndp_cache_entries[ndp_index].base_key is key) and not (ndp_cache_entries[ndp_index].key is ndp_full_key) then
                    set ndp_rebuilt to push(ndp_rebuilt, ndp_cache_entries[ndp_index])
                end
                set ndp_index to ndp_index + 1
            end
            set ndp_cache_entries to ndp_rebuilt
            while length(ndp_cache_entries) > DNS_DECODE_CACHE_CAPACITY
                set ndp_trimmed to []
                set ndp_index to 0
                while ndp_index < length(ndp_cache_entries) - 1
                    set ndp_trimmed to push(ndp_trimmed, ndp_cache_entries[ndp_index])
                    set ndp_index to ndp_index + 1
                end
                set ndp_cache_entries to ndp_trimmed
                set ndp_cache_evictions to stats_saturating_add(ndp_cache_evictions, 1)
            end
            while length(ndp_cache_entries) > 1 and ndp_cache_total_bytes() > DNS_DECODE_CACHE_MAX_BYTES
                set ndp_trimmed to []
                set ndp_index to 0
                while ndp_index < length(ndp_cache_entries) - 1
                    set ndp_trimmed to push(ndp_trimmed, ndp_cache_entries[ndp_index])
                    set ndp_index to ndp_index + 1
                end
                set ndp_cache_entries to ndp_trimmed
                set ndp_cache_evictions to stats_saturating_add(ndp_cache_evictions, 1)
            end
            give back value
        end
        to ndp_cache_clear()
            set ndp_cache_entries to []
            set ndp_cache_hits to 0
            set ndp_cache_misses to 0
            set ndp_cache_evictions to 0
            set ndp_cache_rejections to 0
            set ndp_budget_work_units to 0
            set ndp_budget_work_limit_hits to 0
            set ndp_budget_boundary_limit_hits to 0
            set ndp_budget_expanded_limit_hits to 0
            set ndp_budget_pointer_limit_hits to 0
            set ndp_budget_name_count_limit_hits to 0
            give back yes
        end
        to ndp_cache_note_work(units)
            if is_finite_number(units) and units > 0 then
                set ndp_budget_work_units to stats_saturating_add(ndp_budget_work_units, units)
            end
            give back yes
        end
        to ndp_cache_note_limit(kind)
            if kind is "work" then
                set ndp_budget_work_limit_hits to stats_saturating_add(ndp_budget_work_limit_hits, 1)
            else if kind is "boundary" then
                set ndp_budget_boundary_limit_hits to stats_saturating_add(ndp_budget_boundary_limit_hits, 1)
            else if kind is "expanded" then
                set ndp_budget_expanded_limit_hits to stats_saturating_add(ndp_budget_expanded_limit_hits, 1)
            else if kind is "pointer" then
                set ndp_budget_pointer_limit_hits to stats_saturating_add(ndp_budget_pointer_limit_hits, 1)
            else if kind is "name_count" then
                set ndp_budget_name_count_limit_hits to stats_saturating_add(ndp_budget_name_count_limit_hits, 1)
            end
            give back yes
        end
        to ndp_cache_retained_totals()
            set rt_nodes to 0
            set rt_slots to 0
            set rt_wire to 0
            set rt_boundaries to 0
            set rt_index to 0
            while rt_index < length(ndp_cache_entries)
                set rt_entry to ndp_cache_entries[rt_index]
                set rt_nodes to rt_nodes + rt_entry.nodes
                set rt_slots to rt_slots + rt_entry.slots
                set rt_wire to rt_wire + rt_entry.wire_bytes
                set rt_boundaries to rt_boundaries + rt_entry.boundaries
                set rt_index to rt_index + 1
            end
            give back {nodes: rt_nodes, slots: rt_slots, wire_bytes: rt_wire, boundaries: rt_boundaries}
        end
        to ndp_cache_stats()
            set scaled_totals to ndp_cache_retained_totals()
            give back {
                hits: ndp_cache_hits,
                misses: ndp_cache_misses,
                evictions: ndp_cache_evictions,
                rejections: ndp_cache_rejections,
                size: length(ndp_cache_entries),
                bytes: ndp_cache_total_bytes(),
                wire_bytes: scaled_totals.wire_bytes,
                trie_nodes: scaled_totals.nodes,
                trie_slots: scaled_totals.slots,
                boundaries: scaled_totals.boundaries,
                work_units: ndp_budget_work_units,
                work_limit_hits: ndp_budget_work_limit_hits,
                boundary_limit_hits: ndp_budget_boundary_limit_hits,
                expanded_limit_hits: ndp_budget_expanded_limit_hits,
                pointer_limit_hits: ndp_budget_pointer_limit_hits,
                name_count_limit_hits: ndp_budget_name_count_limit_hits,
                capacity: DNS_DECODE_CACHE_CAPACITY,
                max_bytes: DNS_DECODE_CACHE_MAX_BYTES,
                max_wire_bytes: DNS_DECODE_CACHE_MAX_WIRE_BYTES,
                max_boundaries: DNS_DECODE_CACHE_MAX_BOUNDARIES
            }
        end
        give back {
            get: ndp_cache_get,
            put: ndp_cache_put,
            clear: ndp_cache_clear,
            stats: ndp_cache_stats,
            note_work: ndp_cache_note_work,
            note_limit: ndp_cache_note_limit
        }
    end
    constant _NDP_DECODE_CACHE to _NDP_DECODE_CACHE_FACTORY()

    to decode_cache_stats()
        set stats_fn to _NDP_DECODE_CACHE.stats
        give back stats_fn()
    end

    to clear_decode_cache()
        set clear_fn to _NDP_DECODE_CACHE.clear
        give back clear_fn()
    end

    to note_decode_work(units)
        set note_work_fn to _NDP_DECODE_CACHE.note_work
        set ignored_note_work to note_work_fn(units)
        give back yes
    end

    to note_decode_budget_limit(kind)
        set note_limit_fn to _NDP_DECODE_CACHE.note_limit
        set ignored_note_limit to note_limit_fn(kind)
        give back yes
    end

    to is_digit_byte(value)
        give back value >= 48 and value <= 57
    end

    to is_upper_byte(value)
        give back value >= 65 and value <= 90
    end

    to is_lower_byte(value)
        give back value >= 97 and value <= 122
    end

    to is_label_byte(value)
        if not is_finite_number(value) then
            give back no
        end
        if not (floor(value) is value) then
            give back no
        end
        if value < 0 or value > 255 then
            give back no
        end
        set normalized_value to floor(value)
        if is_digit_byte(normalized_value) then
            give back yes
        end
        if is_upper_byte(normalized_value) then
            give back yes
        end
        if is_lower_byte(normalized_value) then
            give back yes
        end
        if normalized_value is 45 then
            give back yes
        end
        if normalized_value is 95 then
            give back yes
        end
        give back no
    end

    to is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        try
            if not (value is value) then
                give back no
            end
            if not (value - value is 0) then
                give back no
            end
        catch problem
            give back no
        end
        give back yes
    end

    // Raw DNS wire labels may contain any octet (RFC 1035); LDH restrictions
    // belong only to hostname/text validation and encoding.
    to wire_label_bytes_are_valid(raw)
        if not is_list(raw) then
            give back no
        end
        set label_byte_count to length(raw)
        if label_byte_count < 1 then
            give back no
        end
        if label_byte_count > 63 then
            give back no
        end
        set index to 0
        while index < label_byte_count
            if not wire_byte_is_valid(raw[index]) then
                give back no
            end
            set index to index + 1
        end
        give back yes
    end

    to hostname_label_bytes_are_valid(raw)
        if not is_list(raw) then
            give back no
        end
        set label_byte_count to length(raw)
        if label_byte_count < 1 then
            give back no
        end
        if label_byte_count > 63 then
            give back no
        end
        set index to 0
        while index < label_byte_count
            if not wire_byte_is_valid(raw[index]) then
                give back no
            end
            if not (floor(raw[index]) is raw[index]) then
                give back no
            end
            set index to index + 1
        end
        if label_byte_count is 1 and floor(raw[0]) is 42 then
            give back yes
        end
        if floor(raw[0]) is 45 then
            give back no
        end
        if floor(raw[label_byte_count - 1]) is 45 then
            give back no
        end
        set index to 0
        while index < label_byte_count
            if not is_label_byte(raw[index]) then
                give back no
            end
            set index to index + 1
        end
        give back yes
    end

    to label_bytes_are_valid(raw)
        give back hostname_label_bytes_are_valid(raw)
    end

    // Fail-closed conversion of untrusted text to UTF-8 bytes. Rejects
    // non-text values, host encoding exceptions (including malformed UTF-8 or
    // lone surrogates), non-byte list entries, and lossy round-trips.
    to safe_text_to_bytes(value)
        if not is_text(value) then
            give back nothing
        end
        set sttb_bytes to nothing
        try
            set sttb_bytes to bytes_from_text(value)
            if not is_list(sttb_bytes) then
                give back nothing
            end
            for each sttb_byte in sttb_bytes
                if not is_number(sttb_byte) then
                    give back nothing
                end
                if not (sttb_byte >= 0 and sttb_byte <= 255) then
                    give back nothing
                end
                if not (floor(sttb_byte) is sttb_byte) then
                    give back nothing
                end
            end
            set sttb_roundtrip to bytes_text(sttb_bytes)
            if not is_text(sttb_roundtrip) or not (sttb_roundtrip is value) then
                give back nothing
            end
        catch problem
            give back nothing
        end
        give back sttb_bytes
    end

    to label_is_valid(label)
        set label_raw to safe_text_to_bytes(label)
        if label_raw is nothing then
            give back no
        end
        give back label_bytes_are_valid(label_raw)
    end

    to wire_length_of(domain)
        if not is_text(domain) then
            give back nothing
        end
        set labels to split(domain, ".")
        set total to 1
        for each label in labels
            set label_raw to safe_text_to_bytes(label)
            if label_raw is nothing then
                give back nothing
            end
            set total to total + length(label_raw) + 1
        end
        give back total
    end

    to validate_domain(domain)
        if not is_text(domain) then
            give back no
        end
        if length(domain) is 0 then
            give back no
        end
        if domain is "." then
            give back yes
        end
        // Validate the complete UTF-8 byte representation before any
        // character-length shortcut so malformed Unicode or multibyte text can
        // never pass by character count.
        set domain_bytes to safe_text_to_bytes(domain)
        if domain_bytes is nothing then
            give back no
        end
        if length(domain_bytes) > 254 then
            give back no
        end
        if length(domain) > 254 then
            give back no
        end
        set body to domain
        if ends_with(body, ".") then
            set body to text.slice(body, 0, length(body) - 1)
        end
        if length(body) is 0 then
            give back no
        end
        set body_bytes to safe_text_to_bytes(body)
        if body_bytes is nothing then
            give back no
        end
        if length(body_bytes) > 253 or length(body) > 253 then
            give back no
        end
        if starts_with(body, ".") then
            give back no
        end
        if ends_with(body, ".") then
            give back no
        end
        if contains(body, "..") then
            give back no
        end
        set labels to split(body, ".")
        set label_position to 0
        for each label in labels
            if not label_is_valid(label) then
                give back no
            end
            if label is "*" and label_position > 0 then
                give back no
            end
            set label_position to label_position + 1
        end
        set body_wire_length to wire_length_of(body)
        if body_wire_length is nothing or body_wire_length > 255 then
            give back no
        end
        give back yes
    end

    to encode_qname(domain)
        if not validate_domain(domain) then
            give back nothing
        end
        if domain is "." then
            give back [0]
        end
        set body to domain
        if ends_with(body, ".") then
            set body to text.slice(body, 0, length(body) - 1)
        end
        set output to []
        set labels to split(body, ".")
        for each label in labels
            set raw to safe_text_to_bytes(label)
            if raw is nothing then
                give back nothing
            end
            set output to push(output, length(raw))
            for each value in raw
                set output to push(output, value)
            end
        end
        give back push(output, 0)
    end

    to wire_byte_is_valid(value)
        if not is_number(value) then
            give back no
        end
        if not (value >= 0 and value <= 255) then
            give back no
        end
        if not (floor(value) is value) then
            give back no
        end
        give back yes
    end

    to slice_bytes(wire, start, count)
        if not is_list(wire) then
            give back nothing
        end
        if not is_finite_number(start) or not is_finite_number(count) then
            give back nothing
        end
        if not (floor(start) is start) or not (floor(count) is count) then
            give back nothing
        end
        set slice_start to floor(start)
        set slice_count to floor(count)
        if slice_start < 0 or slice_count < 0 then
            give back nothing
        end
        if slice_count > DNS_MAX_WIRE_BYTES then
            give back nothing
        end
        if slice_start > length(wire) or slice_start + slice_count > length(wire) then
            give back nothing
        end
        set slice_output to []
        set slice_index to 0
        while slice_index < slice_count
            set slice_byte to wire[slice_start + slice_index]
            if not wire_byte_is_valid(slice_byte) then
                give back nothing
            end
            set slice_output to push(slice_output, floor(slice_byte))
            set slice_index to slice_index + 1
        end
        give back slice_output
    end

    to canonical_wire(wire)
        if not is_list(wire) then
            give back nothing
        end
        if length(wire) > DNS_MAX_WIRE_BYTES then
            give back nothing
        end
        // Values in Redblue are immutable/persistent and integral numbers
        // canonicalize by value, so validated byte lists can be reused
        // directly without rebuilding a fresh list.
        for each cw_check_byte in wire
            if not is_number(cw_check_byte) then
                give back nothing
            end
            if not (cw_check_byte >= 0 and cw_check_byte <= 255) then
                give back nothing
            end
            if not (floor(cw_check_byte) is cw_check_byte) then
                give back nothing
            end
        end
        give back wire
    end

    to wire_bytes_are_valid(wire)
        give back not (canonical_wire(wire) is nothing)
    end

    to field_of(record, name, fallback)
        if not is_record(record) then
            give back fallback
        end
        set lookup_names to keys(record)
        set lookup_values to values(record)
        set lookup_index to 0
        while lookup_index < length(lookup_names)
            if lookup_names[lookup_index] is name then
                give back lookup_values[lookup_index]
            end
            set lookup_index to lookup_index + 1
        end
        give back fallback
    end

    to record_has_field(record, name)
        if not is_record(record) then
            give back no
        end
        set has_names to keys(record)
        set has_index to 0
        while has_index < length(has_names)
            if has_names[has_index] is name then
                give back yes
            end
            set has_index to has_index + 1
        end
        give back no
    end

    to field_any(record, names, fallback)
        set alias_index to 0
        while alias_index < length(names)
            set alias_name to names[alias_index]
            if record_has_field(record, alias_name) then
                give back field_of(record, alias_name, nothing)
            end
            set alias_index to alias_index + 1
        end
        give back fallback
    end

    to wire_is_canonical_bytes(wire)
        if not is_list(wire) then
            give back no
        end
        if length(wire) > DNS_MAX_WIRE_BYTES then
            give back no
        end
        for each wcb_byte in wire
            if not is_number(wcb_byte) then
                give back no
            end
            if not (wcb_byte >= 0 and wcb_byte <= 255) then
                give back no
            end
            if not (floor(wcb_byte) is wcb_byte) then
                give back no
            end
        end
        give back yes
    end

    to wire_lists_equal(left, right)
        if not is_list(left) or not is_list(right) then
            give back no
        end
        if not (length(left) is length(right)) then
            give back no
        end
        set wle_index to 0
        while wle_index < length(left)
            if not (left[wle_index] is right[wle_index]) then
                give back no
            end
            set wle_index to wle_index + 1
        end
        give back yes
    end

    to parse_canonical_offset_key(key)
        if not is_text(key) then
            give back nothing
        end
        set pco_raw to safe_text_to_bytes(key)
        if pco_raw is nothing then
            give back nothing
        end
        if length(pco_raw) < 1 or length(pco_raw) > 5 then
            give back nothing
        end
        set pco_value to 0
        set pco_index to 0
        while pco_index < length(pco_raw)
            set pco_byte to pco_raw[pco_index]
            if not is_digit_byte(pco_byte) then
                give back nothing
            end
            set pco_value to pco_value * 10 + (pco_byte - 48)
            if pco_value > DNS_MAX_WIRE_BYTES then
                give back nothing
            end
            set pco_index to pco_index + 1
        end
        if not (to_text(pco_value) is key) then
            give back nothing
        end
        give back pco_value
    end

    to offset_list_has(items, value)
        set olh_index to 0
        while olh_index < length(items)
            if items[olh_index] is value then
                give back yes
            end
            set olh_index to olh_index + 1
        end
        give back no
    end

    // Persistent 16-way nibble trie (4 levels) for offset sets. Path copying
    // copies four 16-slot child lists per insertion, making membership four
    // O(1) steps while preserving copy-on-write isolation for cached sealed
    // contexts and enforcing a hard range/count bound at registration.
    to offset_trie_has(node, value)
        if not is_finite_number(value) then
            give back no
        end
        if value < 0 or value > DNS_MAX_WIRE_BYTES then
            give back no
        end
        if not (floor(value) is value) then
            give back no
        end
        set oth_current to node
        set oth_depth to 0
        while oth_depth < 4
            if not is_record(oth_current) then
                give back no
            end
            if not is_list(oth_current.children) then
                give back no
            end
            if not (length(oth_current.children) is 16) then
                give back no
            end
            set oth_shift to DNS_OFFSET_TRIE_SHIFTS[oth_depth]
            set oth_nibble to floor(value / oth_shift) % 16
            set oth_current to oth_current.children[oth_nibble]
            set oth_depth to oth_depth + 1
        end
        if not is_record(oth_current) then
            give back no
        end
        if oth_current.present is yes then
            give back oth_current.value is value
        end
        give back no
    end

    // Iterative persistent insertion: Redblue function variables are
    // dynamically scoped across recursive calls, so recursive path copying
    // would clobber caller state. Build the path, then copy four nodes
    // bottom-up with 16-slot child lists.
    to offset_trie_insert(root, value)
        if offset_trie_has(root, value) then
            give back root
        end
        give back offset_trie_insert_absent(root, value)
    end

    to offset_trie_insert_absent(root, value)
        set oti_nodes to []
        set oti_dirs to []
        set oti_current to root
        set oti_depth to 0
        while oti_depth < 4
            append("oti_nodes", oti_current)
            set oti_shift to DNS_OFFSET_TRIE_SHIFTS[oti_depth]
            set oti_dir to floor(value / oti_shift) % 16
            append("oti_dirs", oti_dir)
            if is_record(oti_current) then
                if is_list(oti_current.children) and length(oti_current.children) is 16 then
                    set oti_current to oti_current.children[oti_dir]
                else
                    set oti_current to nothing
                end
            else
                set oti_current to nothing
            end
            set oti_depth to oti_depth + 1
        end
        set oti_child to {present: yes, value: value, children: []}
        set oti_index to 3
        while oti_index >= 0
            set oti_parent to oti_nodes[oti_index]
            set oti_parent_children to nothing
            if is_record(oti_parent) then
                if is_list(oti_parent.children) and length(oti_parent.children) is 16 then
                    set oti_parent_children to oti_parent.children
                end
            end
            set oti_target_dir to oti_dirs[oti_index]
            set oti_new_children to []
            set oti_slot to 0
            while oti_slot < 16
                if oti_slot is oti_target_dir then
                    set oti_new_children to push(oti_new_children, oti_child)
                else
                    if oti_parent_children is nothing then
                        set oti_new_children to push(oti_new_children, nothing)
                    else
                        set oti_new_children to push(oti_new_children, oti_parent_children[oti_slot])
                    end
                end
                set oti_slot to oti_slot + 1
            end
            set oti_child to {present: no, value: -1, children: oti_new_children}
            set oti_index to oti_index - 1
        end
        give back oti_child
    end

    // Fast fixed-depth validation of the 4-level persistent nibble trie.
    // Returns the exact leaf count and a canonical comma-terminated leaf text
    // for seal binding. Avoids queue/record allocation and arbitrary graph
    // walks because the trie depth is fixed at four.
    to offset_trie_collect_valid(root, allowed_low, allowed_high)
        if not is_finite_number(allowed_low) or not is_finite_number(allowed_high) then
            give back {ok: no, count: 0, leaves: ""}
        end
        if not (floor(allowed_low) is allowed_low) or not (floor(allowed_high) is allowed_high) then
            give back {ok: no, count: 0, leaves: ""}
        end
        if allowed_low < 0 or allowed_high < allowed_low then
            give back {ok: no, count: 0, leaves: ""}
        end
        if root is nothing then
            give back {ok: yes, count: 0, leaves: ""}
        end
        set col_max_nodes to DNS_MAX_BOUNDARY_COUNT * 4 + 1
        set col_nodes to 0
        set col_count to 0
        set col_leaf_values to []
        if not is_record(root) then
            give back {ok: no, count: 0, leaves: ""}
        end
        if not (root.present is no) then
            give back {ok: no, count: 0, leaves: ""}
        end
        if not is_number(root.value) then
            give back {ok: no, count: 0, leaves: ""}
        end
        if not (floor(root.value) is root.value) then
            give back {ok: no, count: 0, leaves: ""}
        end
        if not (root.value is -1) then
            give back {ok: no, count: 0, leaves: ""}
        end
        if not is_list(root.children) then
            give back {ok: no, count: 0, leaves: ""}
        end
        if not (length(root.children) is 16) then
            give back {ok: no, count: 0, leaves: ""}
        end
        set col_nodes to col_nodes + 1
        if col_nodes > col_max_nodes then
            give back {ok: no, count: 0, leaves: ""}
        end
        set col_root_children to root.children
        set col_s0 to 0
        while col_s0 < 16
            set col_n1 to col_root_children[col_s0]
            if col_n1 is not nothing then
                if not is_record(col_n1) then
                    give back {ok: no, count: 0, leaves: ""}
                end
                if not (col_n1.present is no) then
                    give back {ok: no, count: 0, leaves: ""}
                end
                if not is_number(col_n1.value) then
                    give back {ok: no, count: 0, leaves: ""}
                end
                if not (floor(col_n1.value) is col_n1.value) then
                    give back {ok: no, count: 0, leaves: ""}
                end
                if not (col_n1.value is -1) then
                    give back {ok: no, count: 0, leaves: ""}
                end
                if not is_list(col_n1.children) then
                    give back {ok: no, count: 0, leaves: ""}
                end
                if not (length(col_n1.children) is 16) then
                    give back {ok: no, count: 0, leaves: ""}
                end
                set col_nodes to col_nodes + 1
                if col_nodes > col_max_nodes then
                    give back {ok: no, count: 0, leaves: ""}
                end
                set col_n1_children to col_n1.children
                set col_prefix1 to col_s0 * 4096
                set col_s1 to 0
                while col_s1 < 16
                    set col_n2 to col_n1_children[col_s1]
                    if col_n2 is not nothing then
                        if not is_record(col_n2) then
                            give back {ok: no, count: 0, leaves: ""}
                        end
                        if not (col_n2.present is no) then
                            give back {ok: no, count: 0, leaves: ""}
                        end
                        if not is_number(col_n2.value) then
                            give back {ok: no, count: 0, leaves: ""}
                        end
                        if not (floor(col_n2.value) is col_n2.value) then
                            give back {ok: no, count: 0, leaves: ""}
                        end
                        if not (col_n2.value is -1) then
                            give back {ok: no, count: 0, leaves: ""}
                        end
                        if not is_list(col_n2.children) then
                            give back {ok: no, count: 0, leaves: ""}
                        end
                        if not (length(col_n2.children) is 16) then
                            give back {ok: no, count: 0, leaves: ""}
                        end
                        set col_nodes to col_nodes + 1
                        if col_nodes > col_max_nodes then
                            give back {ok: no, count: 0, leaves: ""}
                        end
                        set col_n2_children to col_n2.children
                        set col_prefix2 to col_prefix1 + col_s1 * 256
                        set col_s2 to 0
                        while col_s2 < 16
                            set col_n3 to col_n2_children[col_s2]
                            if col_n3 is not nothing then
                                if not is_record(col_n3) then
                                    give back {ok: no, count: 0, leaves: ""}
                                end
                                if not (col_n3.present is no) then
                                    give back {ok: no, count: 0, leaves: ""}
                                end
                                if not is_number(col_n3.value) then
                                    give back {ok: no, count: 0, leaves: ""}
                                end
                                if not (floor(col_n3.value) is col_n3.value) then
                                    give back {ok: no, count: 0, leaves: ""}
                                end
                                if not (col_n3.value is -1) then
                                    give back {ok: no, count: 0, leaves: ""}
                                end
                                if not is_list(col_n3.children) then
                                    give back {ok: no, count: 0, leaves: ""}
                                end
                                if not (length(col_n3.children) is 16) then
                                    give back {ok: no, count: 0, leaves: ""}
                                end
                                set col_nodes to col_nodes + 1
                                if col_nodes > col_max_nodes then
                                    give back {ok: no, count: 0, leaves: ""}
                                end
                                set col_n3_children to col_n3.children
                                set col_prefix3 to col_prefix2 + col_s2 * 16
                                set col_s3 to 0
                                while col_s3 < 16
                                    set col_leaf to col_n3_children[col_s3]
                                    if col_leaf is not nothing then
                                        if not is_record(col_leaf) then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        if not (col_leaf.present is yes) then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        if not is_list(col_leaf.children) then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        if not (length(col_leaf.children) is 0) then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        if not is_number(col_leaf.value) then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        if not (floor(col_leaf.value) is col_leaf.value) then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        set col_leaf_prefix to col_prefix3 + col_s3
                                        if not (col_leaf.value is col_leaf_prefix) then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        if col_leaf.value < allowed_low or col_leaf.value > allowed_high then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        set col_nodes to col_nodes + 1
                                        if col_nodes > col_max_nodes then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        set col_count to col_count + 1
                                        if col_count > DNS_MAX_BOUNDARY_COUNT then
                                            give back {ok: no, count: 0, leaves: ""}
                                        end
                                        set col_leaf_values to push(col_leaf_values, to_text(floor(col_leaf.value)))
                                    end
                                    set col_s3 to col_s3 + 1
                                end
                            end
                            set col_s2 to col_s2 + 1
                        end
                    end
                    set col_s1 to col_s1 + 1
                end
            end
            set col_s0 to col_s0 + 1
        end
        set col_leaves to ""
        if length(col_leaf_values) > 0 then
            set col_leaves to join(col_leaf_values, ",") + ","
        end
        give back {ok: yes, count: col_count, leaves: col_leaves}
    end

    // Deep validation of the complete persistent nibble trie: every internal
    // node must have its exact 16-slot shape, every leaf must live at its
    // path-derived offset inside [allowed_low, allowed_high], and the number
    // of present leaves is returned for count-consistency checks.
    to offset_trie_count_valid(root, allowed_low, allowed_high)
        if not is_finite_number(allowed_low) or not is_finite_number(allowed_high) then
            give back nothing
        end
        if not (floor(allowed_low) is allowed_low) or not (floor(allowed_high) is allowed_high) then
            give back nothing
        end
        if allowed_low < 0 or allowed_high < allowed_low then
            give back nothing
        end
        if root is nothing then
            give back 0
        end
        set otv_queue to [{node: root, depth: 0, prefix: 0}]
        set otv_index to 0
        set otv_leaves to 0
        set otv_nodes to 0
        while otv_index < length(otv_queue)
            set otv_entry to otv_queue[otv_index]
            set otv_index to otv_index + 1
            set otv_nodes to otv_nodes + 1
            if otv_nodes > DNS_MAX_BOUNDARY_COUNT * 4 + 1 then
                give back nothing
            end
            set otv_node to otv_entry.node
            set otv_depth to otv_entry.depth
            set otv_prefix to otv_entry.prefix
            if otv_node is nothing then
                // Absent child slots are permitted.
            else
                if not is_record(otv_node) then
                    give back nothing
                end
                if not record_has_field(otv_node, "present") or not record_has_field(otv_node, "value") or not record_has_field(otv_node, "children") then
                    give back nothing
                end
                if not is_list(otv_node.children) then
                    give back nothing
                end
                if otv_depth is 4 then
                    if not (otv_node.present is yes) then
                        give back nothing
                    end
                    if not (length(otv_node.children) is 0) then
                        give back nothing
                    end
                    if not is_finite_number(otv_node.value) then
                        give back nothing
                    end
                    if not (floor(otv_node.value) is otv_node.value) then
                        give back nothing
                    end
                    if not (otv_node.value is otv_prefix) then
                        give back nothing
                    end
                    if otv_node.value < allowed_low or otv_node.value > allowed_high then
                        give back nothing
                    end
                    set otv_leaves to otv_leaves + 1
                    if otv_leaves > DNS_MAX_BOUNDARY_COUNT then
                        give back nothing
                    end
                else
                    if otv_depth > 4 then
                        give back nothing
                    end
                    if not (otv_node.present is no) then
                        give back nothing
                    end
                    if not is_finite_number(otv_node.value) then
                        give back nothing
                    end
                    if not (floor(otv_node.value) is otv_node.value) then
                        give back nothing
                    end
                    if not (otv_node.value is -1) then
                        give back nothing
                    end
                    if not (length(otv_node.children) is 16) then
                        give back nothing
                    end
                    set otv_shift to DNS_OFFSET_TRIE_SHIFTS[otv_depth]
                    set otv_slot to 0
                    while otv_slot < 16
                        set otv_child to otv_node.children[otv_slot]
                        if otv_child is not nothing then
                            set otv_queue to push(otv_queue, {node: otv_child, depth: otv_depth + 1, prefix: otv_prefix + otv_slot * otv_shift})
                        end
                        set otv_slot to otv_slot + 1
                    end
                end
            end
        end
        give back otv_leaves
    end

    to offset_trie_validate(root, allowed_low, allowed_high)
        set otval_count to offset_trie_count_valid(root, allowed_low, allowed_high)
        if otval_count is nothing then
            give back no
        end
        give back yes
    end

    // Deterministic keyed digest binding canonical wire bytes, bounds, and
    // every offset leaf of the boundary trie. Sealed contexts carry this token
    // so forged boundary registries cannot pass validation.
    to seal_digest_text(payload)
        if not is_text(payload) then
            give back nothing
        end
        // Standard HMAC-SHA256 with explicit domain separation over the
        // canonical payload and a process-private CSPRNG-derived key.
        set seal_message to safe_text_to_bytes("net_dns_packet|context-seal|hmac-sha256|v2|payload|" + payload)
        if seal_message is nothing then
            give back nothing
        end
        give back _NDP_HMAC_SHA256_HEX(_NDP_CONTEXT_SEAL_KEY_BYTES, seal_message)
    end

    // Equality check without early returns or per-byte mismatch branches.
    // Actual seal values are fixed-width 64-character SHA-256 hex digests, so
    // their comparison walks a fixed byte count. Pure Redblue cannot guarantee
    // branchless or truly constant-time execution at the interpreter/runtime
    // level; see docs/ledger/net_dns_packet.md [BLOCKED_BY_CORE].
    to constant_time_text_equal(left, right)
        set ctte_left_valid to is_text(left)
        set ctte_right_valid to is_text(right)
        set ctte_left to []
        set ctte_right to []
        if ctte_left_valid then
            set ctte_left_candidate to safe_text_to_bytes(left)
            if ctte_left_candidate is nothing then
                set ctte_left_valid to no
            else
                set ctte_left to ctte_left_candidate
            end
        end
        if ctte_right_valid then
            set ctte_right_candidate to safe_text_to_bytes(right)
            if ctte_right_candidate is nothing then
                set ctte_right_valid to no
            else
                set ctte_right to ctte_right_candidate
            end
        end
        set ctte_diff to 0
        if not ctte_left_valid then
            set ctte_diff to 1
        end
        if not ctte_right_valid then
            set ctte_diff to 1
        end
        set ctte_left_length to length(ctte_left)
        set ctte_right_length to length(ctte_right)
        if not (ctte_left_length is ctte_right_length) then
            set ctte_diff to 1
        end
        set ctte_compare_length to ctte_left_length
        if ctte_right_length < ctte_compare_length then
            set ctte_compare_length to ctte_right_length
        end
        set ctte_index to 0
        while ctte_index < ctte_compare_length
            set ctte_byte_diff to _NDP_BYTE_XOR8(ctte_left[ctte_index], ctte_right[ctte_index])
            set ctte_diff to ctte_diff + ctte_byte_diff
            set ctte_index to ctte_index + 1
        end
        give back ctte_diff is 0
    end

    to context_seal_digest(wire, boundaries, min_offset)
        // Fail closed before hashing anything: canonical bounded wire, bounded
        // integer bounds, and one bounded structural traversal that validates
        // the complete trie while collecting leaves. This prevents unbounded
        // graph walks, huge leaf string concatenation, and forged-count seals.
        if not is_list(wire) or length(wire) > DNS_MAX_WIRE_BYTES then
            give back nothing
        end
        if not wire_is_canonical_bytes(wire) then
            give back nothing
        end
        give back context_seal_digest_prevalidated(wire, boundaries, min_offset)
    end

    to context_seal_digest_prevalidated(wire, boundaries, min_offset)
        if not is_record(boundaries) then
            give back nothing
        end
        if not record_has_field(boundaries, "root") or not record_has_field(boundaries, "count") then
            give back nothing
        end
        if not valid_offset_value(min_offset, length(wire)) then
            give back nothing
        end
        set csd_min to floor(min_offset)
        if not is_finite_number(boundaries.count) then
            give back nothing
        end
        if not (floor(boundaries.count) is boundaries.count) then
            give back nothing
        end
        set csd_count to floor(boundaries.count)
        if csd_count < 0 or csd_count > DNS_MAX_BOUNDARY_COUNT then
            give back nothing
        end
        set csd_collected to offset_trie_collect_valid(boundaries.root, csd_min, length(wire))
        if not csd_collected.ok then
            give back nothing
        end
        if not (csd_collected.count is csd_count) then
            give back nothing
        end
        set csd_leaves to csd_collected.leaves
        // Bind the complete validated leaf set through a fixed-size SHA-256
        // digest so HMAC-SHA256 stays O(1) message length while preserving
        // full leaf/trie validation and collision-resistant binding.
        set csd_payload to to_text(csd_min) + "|" + to_text(csd_count) + "|" + hash.sha256(wire) + "|" + hash.sha256(csd_leaves)
        give back seal_digest_text(csd_payload)
    end

    to context_runtime_is_valid(ctx)
        if not is_record(ctx) then
            give back no
        end
        set ctx_rv_wire to ctx.wire
        set ctx_rv_boundaries to ctx.boundaries
        set ctx_rv_work to ctx.work
        set ctx_rv_expanded to ctx.expanded
        set ctx_rv_min to ctx.min_offset
        set ctx_rv_strict to ctx.strict
        set ctx_rv_collect to ctx.collect_boundaries
        set ctx_rv_sealed to ctx.boundaries_sealed
        if ctx_rv_wire is nothing or ctx_rv_boundaries is nothing or ctx_rv_work is nothing or ctx_rv_expanded is nothing or ctx_rv_min is nothing or ctx_rv_strict is nothing or ctx_rv_collect is nothing or ctx_rv_sealed is nothing then
            give back no
        end
        if not is_list(ctx_rv_wire) then
            give back no
        end
        if not is_record(ctx_rv_boundaries) then
            give back no
        end
        if not record_has_field(ctx_rv_boundaries, "root") or not record_has_field(ctx_rv_boundaries, "count") then
            give back no
        end
        if not is_finite_number(ctx.work) then
            give back no
        end
        if not (floor(ctx.work) is ctx.work) then
            give back no
        end
        if ctx.work < 0 or ctx.work > DNS_MAX_DECODE_WORK then
            give back no
        end
        if not is_finite_number(ctx.expanded) then
            give back no
        end
        if not (floor(ctx.expanded) is ctx.expanded) then
            give back no
        end
        if ctx.expanded < 0 or ctx.expanded > DNS_MAX_EXPANDED_BYTES then
            give back no
        end
        if not is_finite_number(ctx.min_offset) then
            give back no
        end
        if not (floor(ctx.min_offset) is ctx.min_offset) then
            give back no
        end
        if ctx.min_offset < 0 or ctx.min_offset > length(ctx.wire) then
            give back no
        end
        if not (ctx.strict is yes or ctx.strict is no) then
            give back no
        end
        if not (ctx.collect_boundaries is yes or ctx.collect_boundaries is no) then
            give back no
        end
        if not (ctx.boundaries_sealed is yes or ctx.boundaries_sealed is no) then
            give back no
        end
        give back yes
    end

    to context_is_valid(ctx)
        if not context_runtime_is_valid(ctx) then
            give back no
        end
        if not (ctx.strict is yes) then
            give back no
        end
        if not (ctx.collect_boundaries is no) then
            give back no
        end
        if not (ctx.boundaries_sealed is yes) then
            give back no
        end
        give back context_boundaries_are_valid(ctx)
    end

    to valid_offset_value(offset, maximum)
        if not is_finite_number(offset) then
            give back no
        end
        if not (floor(offset) is offset) then
            give back no
        end
        if offset < 0 or offset > maximum then
            give back no
        end
        give back yes
    end

    to new_decode_context(wire, min_offset)
        set ndc_canonical to canonical_wire(wire)
        if ndc_canonical is nothing then
            give back nothing
        end
        if not valid_offset_value(min_offset, length(ndc_canonical)) then
            give back nothing
        end
        set ndc_safe_min to 0
        if not (min_offset is 0) then
            set ndc_safe_min to floor(min_offset)
        end
        give back {
            wire: ndc_canonical,
            boundaries: {root: nothing, count: 0},
            work: DNS_MAX_DECODE_WORK,
            expanded: DNS_MAX_EXPANDED_BYTES,
            min_offset: ndc_safe_min,
            strict: yes,
            collect_boundaries: yes,
            boundaries_sealed: no
        }
    end

    to context_with_bounds(ctx, boundaries, work, expanded)
        give back {
            wire: ctx.wire,
            boundaries: boundaries,
            work: work,
            expanded: expanded,
            min_offset: ctx.min_offset,
            strict: ctx.strict,
            collect_boundaries: ctx.collect_boundaries,
            boundaries_sealed: ctx.boundaries_sealed,
            boundary_seal: field_of(ctx, "boundary_seal", nothing)
        }
    end

    to context_register(ctx, offset)
        if ctx.work < 1 then
            note_decode_budget_limit("work")
            give back context_with_bounds(ctx, ctx.boundaries, -1, ctx.expanded)
        end
        // Sealed/cached decode contexts are read-only: never learn boundaries during decode.
        if ctx.boundaries_sealed or not ctx.collect_boundaries then
            give back context_with_bounds(ctx, ctx.boundaries, ctx.work - 1, ctx.expanded)
        end
        set cr_root to ctx.boundaries.root
        if offset_trie_has(cr_root, offset) then
            give back context_with_bounds(ctx, ctx.boundaries, ctx.work - 1, ctx.expanded)
        end
        if ctx.boundaries.count >= DNS_MAX_BOUNDARY_COUNT then
            note_decode_budget_limit("boundary")
            give back context_with_bounds(ctx, ctx.boundaries, -1, ctx.expanded)
        end
        // Copy-on-write registration: persistent trie insertion returns new
        // path nodes so no existing/cached/sealed context is ever mutated.
        set cr_next_root to offset_trie_insert_absent(cr_root, offset)
        set cr_next_boundaries to {root: cr_next_root, count: ctx.boundaries.count + 1}
        give back context_with_bounds(ctx, cr_next_boundaries, ctx.work - 1, ctx.expanded)
    end

    to context_is_boundary(ctx, offset)
        if not valid_offset_value(offset, length(ctx.wire)) then
            give back no
        end
        if offset < ctx.min_offset then
            give back no
        end
        if not is_record(ctx.boundaries) then
            give back no
        end
        if not record_has_field(ctx.boundaries, "root") then
            give back no
        end
        if offset_trie_has(ctx.boundaries.root, offset) then
            give back yes
        end
        give back no
    end

    to context_spend_work(ctx, units)
        if ctx.work < units then
            note_decode_budget_limit("work")
            give back context_with_bounds(ctx, ctx.boundaries, -1, ctx.expanded)
        end
        give back context_with_bounds(ctx, ctx.boundaries, ctx.work - units, ctx.expanded)
    end

    to context_spend_expanded(ctx, units)
        if ctx.expanded < units then
            note_decode_budget_limit("expanded")
            give back context_with_bounds(ctx, ctx.boundaries, ctx.work, -1)
        end
        give back context_with_bounds(ctx, ctx.boundaries, ctx.work, ctx.expanded - units)
    end

    to decode_name_ctx_canonical(wire, start, ctx)
        // Hardened entry point: never trust raw wire, context fields, or start.
        if not is_list(wire) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if length(wire) > DNS_MAX_WIRE_BYTES then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not wire_is_canonical_bytes(wire) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not context_is_valid(ctx) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not wire_lists_equal(ctx.wire, wire) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not valid_offset_value(start, length(wire)) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        set dec_safe_start to floor(start)
        if dec_safe_start < ctx.min_offset then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not context_is_boundary(ctx, dec_safe_start) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        give back decode_name_ctx_canonical_unchecked(wire, dec_safe_start, ctx)
    end

    to decode_name_ctx_canonical_unchecked(wire, start, ctx)
        set dec_position to start
        set dec_labels to []
        set dec_next_offset to nothing
        set dec_ok to yes
        set dec_visited_root to nothing
        set dec_visited_list to []
        set dec_visited_use_trie to no
        set dec_done to no
        set dec_expanded_length to 1
        set dec_pointer_hops to 0
        set dec_work to ctx.work
        set dec_expanded to ctx.expanded
        set dec_boundaries to ctx.boundaries
        set dec_collect to ctx.collect_boundaries and not ctx.boundaries_sealed
        set dec_steps to 0
        set dec_limit_kind to ""
        while dec_ok and not dec_done
            set dec_steps to dec_steps + 1
            if dec_work < 1 then
                set dec_limit_kind to "work"
                set dec_ok to no
            else
                set dec_work to dec_work - 1
                if dec_position < 0 or dec_position >= length(wire) then
                    set dec_ok to no
                else
                    set dec_position_seen to no
                    if dec_visited_use_trie then
                        set dec_position_seen to offset_trie_has(dec_visited_root, dec_position)
                    else
                        set dec_position_seen to offset_list_has(dec_visited_list, dec_position)
                    end
                    if dec_position_seen then
                        set dec_ok to no
                    else
                        if dec_visited_use_trie then
                            set dec_visited_root to offset_trie_insert_absent(dec_visited_root, dec_position)
                        else
                            if length(dec_visited_list) < 64 then
                                set dec_visited_list to push(dec_visited_list, dec_position)
                            else
                                // Bounded linear prefix for ordinary names, then O(1)
                                // persistent nibble-trie membership for long chains.
                                set dec_visited_root to nothing
                                set dec_convert_index to 0
                                while dec_convert_index < length(dec_visited_list)
                                    set dec_visited_root to offset_trie_insert_absent(dec_visited_root, dec_visited_list[dec_convert_index])
                                    set dec_convert_index to dec_convert_index + 1
                                end
                                set dec_visited_root to offset_trie_insert_absent(dec_visited_root, dec_position)
                                set dec_visited_use_trie to yes
                            end
                        end
                        if dec_work < 1 then
                            set dec_work to -1
                            set dec_limit_kind to "work"
                            set dec_ok to no
                        else
                            if dec_collect and not offset_trie_has(dec_boundaries.root, dec_position) then
                                if dec_boundaries.count >= DNS_MAX_BOUNDARY_COUNT then
                                    set dec_work to -1
                                    set dec_limit_kind to "boundary"
                                    set dec_ok to no
                                else
                                    set dec_boundaries to {root: offset_trie_insert_absent(dec_boundaries.root, dec_position), count: dec_boundaries.count + 1}
                                end
                            end
                            set dec_work to dec_work - 1
                            set dec_marker to wire[dec_position]
                            if dec_marker is 0 then
                                if dec_next_offset is nothing then
                                    set dec_next_offset to dec_position + 1
                                end
                                set dec_done to yes
                            else
                                if dec_marker >= 192 then
                                    if dec_pointer_hops >= DNS_MAX_POINTER_HOPS then
                                        set dec_limit_kind to "pointer"
                                        set dec_ok to no
                                    else
                                        if dec_position + 1 >= length(wire) then
                                            set dec_ok to no
                                        else
                                            set dec_target to (dec_marker - 192) * 256 + wire[dec_position + 1]
                                            if dec_target >= dec_position then
                                                set dec_ok to no
                                            else
                                                if dec_target < ctx.min_offset then
                                                    set dec_ok to no
                                                else
                                                    if dec_target >= length(wire) then
                                                        set dec_ok to no
                                                    else
                                                        if not offset_trie_has(dec_boundaries.root, dec_target) then
                                                            set dec_ok to no
                                                        else
                                                            set dec_target_seen to no
                                                            if dec_visited_use_trie then
                                                                set dec_target_seen to offset_trie_has(dec_visited_root, dec_target)
                                                            else
                                                                set dec_target_seen to offset_list_has(dec_visited_list, dec_target)
                                                            end
                                                            if dec_target_seen then
                                                                set dec_ok to no
                                                            else
                                                                set dec_pointer_hops to dec_pointer_hops + 1
                                                                if dec_next_offset is nothing then
                                                                    set dec_next_offset to dec_position + 2
                                                                end
                                                                set dec_position to dec_target
                                                            end
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                else
                                    if dec_marker > 63 then
                                        set dec_ok to no
                                    else
                                        if dec_position + 1 + dec_marker > length(wire) then
                                            set dec_ok to no
                                        else
                                            set dec_label_size to 1 + dec_marker
                                            if dec_expanded_length + dec_label_size > 255 then
                                                set dec_ok to no
                                            else
                                                set dec_label to slice_bytes(wire, dec_position + 1, dec_marker)
                                                if not wire_label_bytes_are_valid(dec_label) then
                                                    set dec_ok to no
                                                else
                                                    if length(dec_label) is 1 and dec_label[0] is 42 and length(dec_labels) > 0 then
                                                        set dec_ok to no
                                                    else
                                                        if dec_expanded < dec_label_size then
                                                            set dec_expanded to -1
                                                            set dec_limit_kind to "expanded"
                                                            set dec_ok to no
                                                        else
                                                            set dec_expanded to dec_expanded - dec_label_size
                                                            set dec_expanded_length to dec_expanded_length + dec_label_size
                                                            set dec_labels to push(dec_labels, dec_label)
                                                            set dec_position to dec_position + dec_label_size
                                                        end
                                                    end
                                                end
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
        note_decode_work(dec_steps)
        if dec_limit_kind is not "" then
            note_decode_budget_limit(dec_limit_kind)
        end
        if dec_ok and not (dec_next_offset is nothing) then
            give back {ok: yes, labels: dec_labels, next_offset: dec_next_offset, ctx: context_with_bounds(ctx, dec_boundaries, dec_work, dec_expanded)}
        end
        give back {ok: no, labels: [], next_offset: start, ctx: ctx}
    end

    to decode_name_ctx(wire, start, ctx)
        set dname_canonical to canonical_wire(wire)
        if dname_canonical is nothing then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not context_is_valid(ctx) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not wire_lists_equal(ctx.wire, dname_canonical) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not valid_offset_value(start, length(dname_canonical)) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        set dname_start to 0
        if not (start is 0) then
            set dname_start to floor(start)
        end
        if dname_start < ctx.min_offset then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        if not context_is_boundary(ctx, dname_start) then
            give back {ok: no, labels: [], next_offset: 0, ctx: ctx}
        end
        give back decode_name_ctx_canonical_unchecked(dname_canonical, dname_start, ctx)
    end

    to scan_name_sequence_checked(wire, base, ctx)
        if not valid_offset_value(base, length(wire)) then
            give back nothing
        end
        if floor(base) < ctx.min_offset then
            give back nothing
        end
        set scan_ctx to ctx
        set scan_pos to floor(base)
        set scan_steps to 0
        while scan_pos >= 0 and scan_pos < length(wire) and scan_steps < DNS_MAX_NAME_COUNT
            set scan_result to decode_name_ctx_canonical_unchecked(wire, scan_pos, scan_ctx)
            if not scan_result.ok then
                give back nothing
            end
            set scan_ctx to scan_result.ctx
            if scan_result.next_offset <= scan_pos then
                give back nothing
            end
            set scan_pos to scan_result.next_offset
            set scan_steps to scan_steps + 1
        end
        if scan_pos < length(wire) then
            if scan_steps >= DNS_MAX_NAME_COUNT then
                note_decode_budget_limit("name_count")
            end
            give back nothing
        end
        give back context_register(scan_ctx, scan_pos)
    end

    to scan_name_sequence_checked_with_trailing(wire, base, ctx, allow_trailing)
        if not valid_offset_value(base, length(wire)) then
            give back nothing
        end
        if floor(base) < ctx.min_offset then
            give back nothing
        end
        set scan_ctx to ctx
        set scan_pos to floor(base)
        set scan_steps to 0
        while scan_pos >= 0 and scan_pos < length(wire) and scan_steps < DNS_MAX_NAME_COUNT
            set scan_result to decode_name_ctx_canonical_unchecked(wire, scan_pos, scan_ctx)
            if not scan_result.ok then
                if allow_trailing and scan_steps > 0 then
                    give back scan_ctx
                end
                give back nothing
            end
            set scan_ctx to scan_result.ctx
            if scan_result.next_offset <= scan_pos then
                give back nothing
            end
            set scan_pos to scan_result.next_offset
            set scan_steps to scan_steps + 1
        end
        if scan_pos < length(wire) then
            if scan_steps >= DNS_MAX_NAME_COUNT then
                note_decode_budget_limit("name_count")
            end
            if allow_trailing and scan_steps > 0 then
                give back scan_ctx
            end
            give back nothing
        end
        give back context_register(scan_ctx, scan_pos)
    end

    to scan_name_sequence(wire, base, ctx)
        set sns_canonical to canonical_wire(wire)
        if sns_canonical is nothing then
            give back nothing
        end
        if not context_runtime_is_valid(ctx) then
            give back nothing
        end
        if not wire_lists_equal(ctx.wire, sns_canonical) then
            give back nothing
        end
        if not valid_offset_value(base, length(sns_canonical)) then
            give back nothing
        end
        if floor(base) < ctx.min_offset then
            give back nothing
        end
        give back scan_name_sequence_checked(sns_canonical, floor(base), ctx)
    end

    // Canonical mode allowlist at every API boundary: aliases are normalized
    // before validation and before LRU cache lookup so "raw"/"name" and
    // "packet"/"header" share one canonical key and unknown modes fail closed.
    to normalize_mode(mode)
        if mode is nothing then
            give back "auto"
        end
        if not is_text(mode) then
            give back "invalid"
        end
        if mode is "auto" then
            give back "auto"
        end
        if mode is "header" or mode is "packet" then
            give back "header"
        end
        if mode is "name" or mode is "raw" then
            give back "name"
        end
        give back "invalid"
    end

    to context_accepts_mode(mode, wanted)
        set normalized to normalize_mode(mode)
        set normalized_wanted to normalize_mode(wanted)
        if normalized is "invalid" or normalized_wanted is "invalid" then
            give back no
        end
        if normalized_wanted is "auto" then
            give back no
        end
        if normalized is "auto" then
            give back yes
        end
        give back normalized is normalized_wanted
    end

    to context_boundaries_are_valid(ctx)
        if not context_runtime_is_valid(ctx) then
            give back no
        end
        if not wire_is_canonical_bytes(ctx.wire) then
            give back no
        end
        if not is_record(ctx.boundaries) then
            give back no
        end
        if not record_has_field(ctx.boundaries, "root") or not record_has_field(ctx.boundaries, "count") then
            give back no
        end
        set cbv_count to ctx.boundaries.count
        if not is_finite_number(cbv_count) then
            give back no
        end
        if not (floor(cbv_count) is cbv_count) then
            give back no
        end
        if cbv_count < 0 or cbv_count > DNS_MAX_BOUNDARY_COUNT then
            give back no
        end
        if cbv_count is 0 and ctx.boundaries.root is not nothing then
            give back no
        end
        if cbv_count > 0 and ctx.boundaries.root is nothing then
            give back no
        end
        if ctx.boundaries_sealed is yes then
            if not record_has_field(ctx, "boundary_seal") then
                give back no
            end
            if not is_text(ctx.boundary_seal) then
                give back no
            end
            set cbv_expected_seal to context_seal_digest_prevalidated(ctx.wire, ctx.boundaries, ctx.min_offset)
            if cbv_expected_seal is nothing then
                give back no
            end
            if not constant_time_text_equal(ctx.boundary_seal, cbv_expected_seal) then
                give back no
            end
            give back yes
        end
        if cbv_count is 0 then
            give back yes
        end
        set cbv_leaf_count to offset_trie_count_valid(ctx.boundaries.root, ctx.min_offset, length(ctx.wire))
        if cbv_leaf_count is nothing then
            give back no
        end
        if not (cbv_leaf_count is cbv_count) then
            give back no
        end
        give back yes
    end

    to context_reset_budgets(ctx)
        if not context_runtime_is_valid(ctx) then
            give back nothing
        end
        if not context_boundaries_are_valid(ctx) then
            give back nothing
        end
        // Sealed contexts are used by cached decodes: fresh budgets, but boundaries
        // remain the immutable scan-built persistent trie and are never mutated
        // during decode; persistent path-copy insertion keeps shared cached views
        // isolated.
        set reset_ctx to context_with_bounds(ctx, ctx.boundaries, DNS_MAX_DECODE_WORK, DNS_MAX_EXPANDED_BYTES)
        set reset_seal to context_seal_digest(reset_ctx.wire, reset_ctx.boundaries, reset_ctx.min_offset)
        if reset_seal is nothing then
            give back nothing
        end
        give back {
            wire: reset_ctx.wire,
            boundaries: reset_ctx.boundaries,
            work: reset_ctx.work,
            expanded: reset_ctx.expanded,
            min_offset: reset_ctx.min_offset,
            strict: yes,
            collect_boundaries: no,
            boundaries_sealed: yes,
            boundary_seal: reset_seal
        }
    end

    to context_seal_preserving_budgets(ctx)
        if not context_runtime_is_valid(ctx) then
            give back nothing
        end
        if not context_boundaries_are_valid(ctx) then
            give back nothing
        end
        set seal_seal to context_seal_digest(ctx.wire, ctx.boundaries, ctx.min_offset)
        if seal_seal is nothing then
            give back nothing
        end
        give back {
            wire: ctx.wire,
            boundaries: ctx.boundaries,
            work: ctx.work,
            expanded: ctx.expanded,
            min_offset: ctx.min_offset,
            strict: yes,
            collect_boundaries: no,
            boundaries_sealed: yes,
            boundary_seal: seal_seal
        }
    end

    to escape_wire_label(raw)
        set escaped_bytes to []
        set escape_index to 0
        while escape_index < length(raw)
            set escape_byte to raw[escape_index]
            if escape_byte is 46 or escape_byte is 92 or escape_byte is 34 or escape_byte is 36 or escape_byte is 40 or escape_byte is 41 or escape_byte is 59 or escape_byte is 64 then
                // Escape all RFC 1035 master-file specials so presentation text
                // cannot terminate tokens/comments or inject directives.
                set escaped_bytes to push(escaped_bytes, 92)
                set escaped_bytes to push(escaped_bytes, escape_byte)
            else
                if escape_byte >= 33 and escape_byte <= 126 then
                    set escaped_bytes to push(escaped_bytes, escape_byte)
                else
                    set escaped_bytes to push(escaped_bytes, 92)
                    set escaped_bytes to push(escaped_bytes, 48 + floor(escape_byte / 100))
                    set escaped_bytes to push(escaped_bytes, 48 + floor(escape_byte / 10) % 10)
                    set escaped_bytes to push(escaped_bytes, 48 + escape_byte % 10)
                end
            end
            set escape_index to escape_index + 1
        end
        give back bytes_text(escaped_bytes)
    end

    to name_text_from_labels(labels)
        if not is_list(labels) then
            give back nothing
        end
        set ntfl_parts to []
        set ntfl_used_wire to 1
        set ntfl_label_index to 0
        for each ntfl_label in labels
            if not is_list(ntfl_label) then
                give back nothing
            end
            set ntfl_raw to canonical_wire(ntfl_label)
            if ntfl_raw is nothing then
                give back nothing
            end
            if not wire_label_bytes_are_valid(ntfl_raw) then
                give back nothing
            end
            if length(ntfl_raw) is 1 and ntfl_raw[0] is 42 and ntfl_label_index > 0 then
                give back nothing
            end
            set ntfl_used_wire to ntfl_used_wire + length(ntfl_raw) + 1
            if ntfl_used_wire > 255 then
                give back nothing
            end
            set ntfl_parts to push(ntfl_parts, escape_wire_label(ntfl_raw))
            set ntfl_label_index to ntfl_label_index + 1
        end
        if length(ntfl_parts) is 0 then
            give back "."
        end
        give back join(ntfl_parts, ".")
    end

    to read_u16(wire, offset)
        if not is_list(wire) then
            give back nothing
        end
        if not valid_offset_value(offset, length(wire)) then
            give back nothing
        end
        set r16_offset to floor(offset)
        if r16_offset + 1 >= length(wire) then
            give back nothing
        end
        if not wire_byte_is_valid(wire[r16_offset]) or not wire_byte_is_valid(wire[r16_offset + 1]) then
            give back nothing
        end
        give back floor(wire[r16_offset]) * 256 + floor(wire[r16_offset + 1])
    end

    to read_u32(wire, offset)
        if not is_list(wire) then
            give back nothing
        end
        if not valid_offset_value(offset, length(wire)) then
            give back nothing
        end
        set r32_offset to floor(offset)
        if r32_offset + 3 >= length(wire) then
            give back nothing
        end
        if not wire_byte_is_valid(wire[r32_offset]) or not wire_byte_is_valid(wire[r32_offset + 1]) or not wire_byte_is_valid(wire[r32_offset + 2]) or not wire_byte_is_valid(wire[r32_offset + 3]) then
            give back nothing
        end
        give back floor(wire[r32_offset]) * 16777216 + floor(wire[r32_offset + 1]) * 65536 + floor(wire[r32_offset + 2]) * 256 + floor(wire[r32_offset + 3])
    end

    to rdata_type_is(record_type, candidates)
        set candidate_index to 0
        while candidate_index < length(candidates)
            if record_type is candidates[candidate_index] then
                give back yes
            end
            set candidate_index to candidate_index + 1
        end
        give back no
    end

    to parse_rdata_name(wire, position, data_end, ctx)
        if position < 0 or position >= data_end then
            give back nothing
        end
        set result to decode_name_ctx_canonical_unchecked(wire, position, ctx)
        if not result.ok then
            give back nothing
        end
        if result.next_offset <= position or result.next_offset > data_end then
            give back nothing
        end
        set parsed_name_text to name_text_from_labels(result.labels)
        if parsed_name_text is nothing then
            give back nothing
        end
        give back {
            name: parsed_name_text,
            labels: result.labels,
            next_offset: result.next_offset,
            ctx: result.ctx
        }
    end

    to skip_character_string(wire, position, limit)
        if position < 0 or position >= limit then
            give back nothing
        end
        set string_length to wire[position]
        if position + 1 + string_length > limit then
            give back nothing
        end
        give back position + 1 + string_length
    end

    to parse_uncompressed_rdata_name(wire, position, data_end, ctx)
        if position < 0 or position >= data_end then
            give back nothing
        end
        set check_pos to position
        set check_done to no
        set check_valid to no
        while check_pos < data_end and not check_done
            set check_marker to wire[check_pos]
            if check_marker is 0 then
                set check_valid to yes
                set check_done to yes
            else
                if check_marker > 63 then
                    give back nothing
                end
                set check_pos to check_pos + 1 + check_marker
                if check_pos > data_end then
                    give back nothing
                end
            end
        end
        if not check_valid then
            give back nothing
        end
        give back parse_rdata_name(wire, position, data_end, ctx)
    end

    to validate_nxt_bitmap(wire, position, data_end)
        if position < 0 or position >= data_end then
            give back no
        end
        set bitmap_length to data_end - position
        if bitmap_length < 1 then
            give back no
        end
        if bitmap_length > 16 then
            give back no
        end
        if wire[data_end - 1] is 0 then
            give back no
        end
        set bitmap_index to position
        set has_bit to no
        while bitmap_index < data_end
            if not (wire[bitmap_index] is 0) then
                set has_bit to yes
            end
            set bitmap_index to bitmap_index + 1
        end
        if not has_bit then
            give back no
        end
        give back yes
    end

    to validate_nsec_bitmap(wire, position, data_end)
        if position < 0 or position >= data_end then
            give back no
        end
        set nsec_pos to position
        set previous_window to -1
        while nsec_pos < data_end
            if nsec_pos + 2 > data_end then
                give back no
            end
            set nsec_window to wire[nsec_pos]
            set nsec_length to wire[nsec_pos + 1]
            if nsec_length < 1 or nsec_length > 32 then
                give back no
            end
            if nsec_pos + 2 + nsec_length > data_end then
                give back no
            end
            if nsec_window <= previous_window then
                give back no
            end
            set bitmap_end to nsec_pos + 2 + nsec_length
            if wire[bitmap_end - 1] is 0 then
                give back no
            end
            set bitmap_index to nsec_pos + 2
            set has_bit to no
            while bitmap_index < bitmap_end
                if not (wire[bitmap_index] is 0) then
                    set has_bit to yes
                end
                set bitmap_index to bitmap_index + 1
            end
            if not has_bit then
                give back no
            end
            set previous_window to nsec_window
            set nsec_pos to bitmap_end
        end
        if not (nsec_pos is data_end) then
            give back no
        end
        give back yes
    end

    to parse_svcb_mandatory_keys(wire, position, data_end)
        set value_length to data_end - position
        if value_length < 2 or not (value_length % 2 is 0) then
            give back nothing
        end
        set keys to []
        set pos to position
        set previous to -1
        while pos < data_end
            if pos + 2 > data_end then
                give back nothing
            end
            set key to read_u16(wire, pos)
            if key is nothing then
                give back nothing
            end
            if key is 0 or key <= previous then
                give back nothing
            end
            set keys to push(keys, key)
            set previous to key
            set pos to pos + 2
        end
        if not (pos is data_end) then
            give back nothing
        end
        give back keys
    end

    to validate_svcb_alpn(wire, position, data_end)
        if position >= data_end then
            give back no
        end
        set pos to position
        while pos < data_end
            set id_length to wire[pos]
            if id_length < 1 then
                give back no
            end
            if pos + 1 + id_length > data_end then
                give back no
            end
            set pos to pos + 1 + id_length
        end
        if not (pos is data_end) then
            give back no
        end
        give back yes
    end

    to validate_svcb_ech_config_list(wire, value_start, value_end)
        // Iterative BFS worklist with a read cursor and explicit node/work
        // bounds: no whole-list copies or unbounded nested-span expansion.
        set ech_queue to [[value_start, value_end, 0]]
        set ech_read to 0
        set ech_nodes to 0
        set ech_work to 0
        while ech_read < length(ech_queue)
            set ech_span to ech_queue[ech_read]
            set ech_read to ech_read + 1
            set ech_nodes to ech_nodes + 1
            if ech_nodes > DNS_MAX_ECH_NODES then
                give back no
            end
            set ech_span_start to ech_span[0]
            set ech_span_end to ech_span[1]
            set ech_span_depth to ech_span[2]
            if ech_span_depth < 0 or ech_span_depth > DNS_MAX_ECH_NESTING_DEPTH then
                give back no
            end
            set ech_list_length to ech_span_end - ech_span_start
            if ech_list_length < 2 then
                give back no
            end
            set ech_declared_length to read_u16(wire, ech_span_start)
            if ech_declared_length is nothing then
                give back no
            end
            if not (ech_declared_length + 2 is ech_list_length) then
                give back no
            end
            if ech_declared_length < 1 then
                give back no
            end
            set ech_work to ech_work + ech_list_length
            if ech_work > DNS_MAX_ECH_WORK then
                give back no
            end
            set ech_pos to ech_span_start + 2
            while ech_pos < ech_span_end
                set ech_work to ech_work + 1
                if ech_work > DNS_MAX_ECH_WORK then
                    give back no
                end
                if ech_pos + 4 > ech_span_end then
                    give back no
                end
                set ech_config_version to read_u16(wire, ech_pos)
                set ech_entry_length to read_u16(wire, ech_pos + 2)
                if ech_config_version is nothing or ech_entry_length is nothing then
                    give back no
                end
                if not (ech_config_version is 65037) then
                    give back no
                end
                if ech_entry_length < 1 then
                    give back no
                end
                set ech_nodes to ech_nodes + 1
                if ech_nodes > DNS_MAX_ECH_NODES then
                    give back no
                end
                set ech_contents_start to ech_pos + 4
                set ech_next_pos to ech_contents_start + ech_entry_length
                if ech_next_pos > ech_span_end then
                    give back no
                end
                set ech_ep to ech_contents_start
                set ech_ee to ech_next_pos
                // config_id (uint8)
                set ech_ep to ech_ep + 1
                if ech_ep + 2 > ech_ee then
                    give back no
                end
                set ech_kem_id to read_u16(wire, ech_ep)
                if ech_kem_id is nothing then
                    give back no
                end
                if ech_kem_id < 1 then
                    give back no
                end
                set ech_ep to ech_ep + 2
                // public_key: uint16 length-prefixed non-empty opaque vector
                if ech_ep + 2 > ech_ee then
                    give back no
                end
                set ech_public_key_length to read_u16(wire, ech_ep)
                if ech_public_key_length is nothing then
                    give back no
                end
                if ech_public_key_length < 1 then
                    give back no
                end
                set ech_ep to ech_ep + 2 + ech_public_key_length
                if ech_ep > ech_ee then
                    give back no
                end
                // cipher_suites: uint16 length-prefixed vector of 2x uint16 suites
                if ech_ep + 2 > ech_ee then
                    give back no
                end
                set ech_suites_length to read_u16(wire, ech_ep)
                if ech_suites_length is nothing then
                    give back no
                end
                if ech_suites_length < 4 or not (ech_suites_length % 4 is 0) then
                    give back no
                end
                set ech_ep to ech_ep + 2
                if ech_ep + ech_suites_length > ech_ee then
                    give back no
                end
                set ech_suites_end to ech_ep + ech_suites_length
                while ech_ep < ech_suites_end
                    set ech_work to ech_work + 1
                    if ech_work > DNS_MAX_ECH_WORK then
                        give back no
                    end
                    set ech_kdf_id to read_u16(wire, ech_ep)
                    set ech_aead_id to read_u16(wire, ech_ep + 2)
                    if ech_kdf_id is nothing or ech_aead_id is nothing then
                        give back no
                    end
                    if ech_kdf_id < 1 or ech_aead_id < 1 then
                        give back no
                    end
                    set ech_ep to ech_ep + 4
                end
                // maximum_name_length (uint8)
                if ech_ep + 1 > ech_ee then
                    give back no
                end
                set ech_ep to ech_ep + 1
                // extensions: uint16 length-prefixed vector of extension TLVs
                if ech_ep + 2 > ech_ee then
                    give back no
                end
                set ech_extensions_length to read_u16(wire, ech_ep)
                if ech_extensions_length is nothing then
                    give back no
                end
                set ech_ep to ech_ep + 2
                set ech_extensions_end to ech_ep + ech_extensions_length
                if ech_extensions_end > ech_ee then
                    give back no
                end
                set ech_last_type to nothing
                while ech_ep < ech_extensions_end
                    set ech_work to ech_work + 1
                    if ech_work > DNS_MAX_ECH_WORK then
                        give back no
                    end
                    if ech_ep + 4 > ech_extensions_end then
                        give back no
                    end
                    set ech_extension_type to read_u16(wire, ech_ep)
                    set ech_extension_length to read_u16(wire, ech_ep + 2)
                    if ech_extension_type is nothing or ech_extension_length is nothing then
                        give back no
                    end
                    if ech_last_type is not nothing then
                        if ech_extension_type <= ech_last_type then
                            give back no
                        end
                    end
                    set ech_extension_next to ech_ep + 4 + ech_extension_length
                    if ech_extension_next > ech_extensions_end then
                        give back no
                    end
                    if ech_extension_type is 65037 then
                        // ECHConfig extension bodies must be well-formed ECHConfigList vectors.
                        if ech_span_depth + 1 > DNS_MAX_ECH_NESTING_DEPTH then
                            give back no
                        end
                        set ech_nodes to ech_nodes + 1
                        if ech_nodes > DNS_MAX_ECH_NODES then
                            give back no
                        end
                        set ech_queue to push(ech_queue, [ech_ep + 4, ech_extension_next, ech_span_depth + 1])
                    end
                    set ech_last_type to ech_extension_type
                    set ech_ep to ech_extension_next
                end
                if not (ech_ep is ech_extensions_end) then
                    give back no
                end
                set ech_ep to ech_extensions_end
                if not (ech_ep is ech_next_pos) then
                    give back no
                end
                set ech_pos to ech_next_pos
            end
            if not (ech_pos is ech_span_end) then
                give back no
            end
        end
        give back yes
    end

    to validate_svcb_param_value(wire, key, value_start, value_end)
        set value_length to value_end - value_start
        if key is 1 then
            give back validate_svcb_alpn(wire, value_start, value_end)
        end
        if key is 2 then
            give back value_length is 0
        end
        if key is 3 then
            if not (value_length is 2) then
                give back no
            end
            set vsp_port to read_u16(wire, value_start)
            if vsp_port is nothing then
                give back no
            end
            give back vsp_port > 0
        end
        if key is 4 then
            if value_length < 4 or not (value_length % 4 is 0) then
                give back no
            end
            give back yes
        end
        if key is 5 then
            give back validate_svcb_ech_config_list(wire, value_start, value_end)
        end
        if key is 6 then
            if value_length < 16 or not (value_length % 16 is 0) then
                give back no
            end
            give back yes
        end
        give back yes
    end

    to validate_svcb_params(wire, position, data_end, priority, target_is_root)
        if position < 0 or position > data_end then
            give back no
        end
        if priority is 0 then
            // RFC 9460 AliasMode: root TargetName is only meaningful in
            // ServiceMode and AliasMode SvcParams MUST be empty.
            if target_is_root then
                give back no
            end
            if not (position is data_end) then
                give back no
            end
            give back yes
        end
        set svcb_pos to position
        set previous_key to -1
        set present_keys to collections.defaultdict(no)
        set mandatory_keys to []
        while svcb_pos < data_end
            if svcb_pos + 4 > data_end then
                give back no
            end
            set svcb_key to read_u16(wire, svcb_pos)
            set svcb_length to read_u16(wire, svcb_pos + 2)
            if svcb_key is nothing or svcb_length is nothing then
                give back no
            end
            if svcb_key <= previous_key then
                give back no
            end
            set value_start to svcb_pos + 4
            set value_end to value_start + svcb_length
            if value_end > data_end then
                give back no
            end
            if svcb_key is 0 then
                set parsed_mandatory to parse_svcb_mandatory_keys(wire, value_start, value_end)
                if parsed_mandatory is nothing then
                    give back no
                end
                set mandatory_keys to parsed_mandatory
            else
                if not validate_svcb_param_value(wire, svcb_key, value_start, value_end) then
                    give back no
                end
            end
            set present_keys to collections.put(present_keys, to_text(svcb_key), yes)
            set previous_key to svcb_key
            set svcb_pos to value_end
        end
        if not (svcb_pos is data_end) then
            give back no
        end
        if collections.get(present_keys, "2").value is yes then
            if not (collections.get(present_keys, "1").value is yes) then
                give back no
            end
        end
        for each mandatory_key in mandatory_keys
            if not (collections.get(present_keys, to_text(mandatory_key)).value is yes) then
                give back no
            end
        end
        give back yes
    end

    to validate_tkey_tail(wire, position, data_end)
        if position < 0 or position + 14 > data_end then
            give back no
        end
        set key_length to read_u16(wire, position + 12)
        if key_length is nothing then
            give back no
        end
        set key_end to position + 14 + key_length
        if key_end > data_end or key_end + 2 > data_end then
            give back no
        end
        set other_length to read_u16(wire, key_end)
        if other_length is nothing then
            give back no
        end
        if not (key_end + 2 + other_length is data_end) then
            give back no
        end
        give back yes
    end

    to validate_tsig_tail(wire, position, data_end)
        if position < 0 or position + 10 > data_end then
            give back no
        end
        set mac_length to read_u16(wire, position + 8)
        if mac_length is nothing then
            give back no
        end
        set mac_end to position + 10 + mac_length
        if mac_end > data_end or mac_end + 6 > data_end then
            give back no
        end
        set other_length to read_u16(wire, mac_end + 4)
        if other_length is nothing then
            give back no
        end
        if not (mac_end + 6 + other_length is data_end) then
            give back no
        end
        give back yes
    end

    to rdata_type_has_name_fields(record_type)
        give back rdata_type_is(record_type, [2, 3, 4, 5, 6, 7, 8, 9, 12, 14, 15, 17, 18, 21, 23, 24, 26, 30, 33, 35, 36, 38, 39, 45, 46, 47, 55, 58, 64, 65, 66, 107, 249, 250, 260])
    end

    to rdata_type_requires_validation(record_type)
        give back rdata_type_is(record_type, [1, 2, 3, 4, 5, 6, 7, 8, 9, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 23, 24, 25, 26, 27, 28, 29, 30, 33, 35, 36, 37, 38, 39, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 55, 56, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 99, 104, 105, 106, 107, 108, 109, 249, 250, 256, 257, 258, 260, 261, 32768, 32769])
    end

    to validate_character_string_sequence(wire, position, data_end, min_count, max_count)
        if position < 0 or position > data_end then
            give back no
        end
        set vcss_pos to position
        set vcss_count to 0
        while vcss_pos < data_end
            set vcss_next to skip_character_string(wire, vcss_pos, data_end)
            if vcss_next is nothing then
                give back no
            end
            set vcss_pos to vcss_next
            set vcss_count to vcss_count + 1
        end
        if not (vcss_pos is data_end) then
            give back no
        end
        if vcss_count < min_count then
            give back no
        end
        if max_count >= 0 and vcss_count > max_count then
            give back no
        end
        give back yes
    end

    to validate_opt_options(wire, position, data_end)
        if position < 0 or position > data_end then
            give back no
        end
        set voo_pos to position
        while voo_pos < data_end
            if voo_pos + 4 > data_end then
                give back no
            end
            set voo_code to read_u16(wire, voo_pos)
            set voo_length to read_u16(wire, voo_pos + 2)
            if voo_code is nothing or voo_length is nothing then
                give back no
            end
            set voo_end to voo_pos + 4 + voo_length
            if voo_end > data_end then
                give back no
            end
            // RFC 6891 section 6.1.2: defined option codes carry non-empty
            // option data; zero-length option data is only defined for PADDING.
            if voo_code >= 1 and voo_code <= 10 and voo_length is 0 then
                give back no
            end
            // RFC 7871 EDNS Client Subnet: family/source/scope bounds, exact
            // address length, scope<=source, and zero host bits.
            if voo_code is 8 and not validate_opt_ecs(wire, voo_pos + 4, voo_end) then
                give back no
            end
            // RFC 7873 COOKIE: 8-byte client cookie or 16-40 byte client+server.
            if voo_code is 10 then
                if not (voo_length is 8 or (voo_length >= 16 and voo_length <= 40)) then
                    give back no
                end
            end
            // RFC 7828 TCP Keepalive: empty request or 2-byte timeout value.
            if voo_code is 11 then
                if not (voo_length is 0 or voo_length is 2) then
                    give back no
                end
            end
            if voo_code is 12 and voo_length > 0 then
                set voo_pad_index to 0
                while voo_pad_index < voo_length
                    if not (wire[voo_pos + 4 + voo_pad_index] is 0) then
                        give back no
                    end
                    set voo_pad_index to voo_pad_index + 1
                end
            end
            set voo_pos to voo_end
        end
        if not (voo_pos is data_end) then
            give back no
        end
        give back yes
    end

    to validate_nsec3_rdata(wire, position, data_end)
        if position < 0 or position + 5 > data_end then
            give back no
        end
        // RFC 5155: only hash algorithm 1 (SHA-1) is defined; its hashed
        // owner name is always exactly 20 octets and only the Opt-Out flag
        // bit (0x01) is defined.
        if not (wire[position] is 1) then
            give back no
        end
        if not (wire[position + 1] is 0 or wire[position + 1] is 1) then
            give back no
        end
        set vn3_salt_length to wire[position + 4]
        set vn3_pos to position + 5 + vn3_salt_length
        if vn3_pos >= data_end then
            give back no
        end
        set vn3_hash_length to wire[vn3_pos]
        if not (vn3_hash_length is 20) then
            give back no
        end
        set vn3_hash_start to vn3_pos + 1
        if vn3_hash_start + 20 >= data_end then
            give back no
        end
        set vn3_pos to vn3_hash_start + 20
        give back validate_nsec_bitmap(wire, vn3_pos, data_end)
    end

    to validate_nsec3param_rdata(wire, position, data_end)
        if position < 0 or position + 5 > data_end then
            give back no
        end
        // RFC 5155: NSEC3PARAM supports only hash algorithm 1 (SHA-1) and
        // requires the flags field to be zero.
        if not (wire[position] is 1) then
            give back no
        end
        if not (wire[position + 1] is 0) then
            give back no
        end
        set vn3p_salt_length to wire[position + 4]
        if not (position + 5 + vn3p_salt_length is data_end) then
            give back no
        end
        give back yes
    end

    to apl_host_bits_are_zero(wire, address_start, prefix_length, address_length)
        if address_length < 1 or prefix_length % 8 is 0 then
            give back yes
        end
        set host_bits to 8 - (prefix_length % 8)
        set modulus to 1
        set bit_index to 0
        while bit_index < host_bits
            set modulus to modulus * 2
            set bit_index to bit_index + 1
        end
        set last_byte to wire[address_start + address_length - 1]
        give back last_byte % modulus is 0
    end

    to validate_opt_ecs(wire, start, data_end)
        if start < 0 or data_end - start < 4 then
            give back no
        end
        set voe_family to read_u16(wire, start)
        if voe_family is nothing then
            give back no
        end
        set voe_max_prefix to 0
        if voe_family is 1 then
            set voe_max_prefix to 32
        else
            if voe_family is 2 then
                set voe_max_prefix to 128
            else
                give back no
            end
        end
        set voe_source to wire[start + 2]
        set voe_scope to wire[start + 3]
        if voe_source < 0 or voe_source > voe_max_prefix then
            give back no
        end
        if voe_scope < 0 or voe_scope > voe_max_prefix then
            give back no
        end
        if voe_scope > voe_source then
            give back no
        end
        set voe_address_len to floor((voe_source + 7) / 8)
        set voe_expected_len to 4 + voe_address_len
        if not (data_end - start is voe_expected_len) then
            give back no
        end
        if voe_address_len > 0 then
            if not apl_host_bits_are_zero(wire, start + 4, voe_source, voe_address_len) then
                give back no
            end
        end
        give back yes
    end

    to validate_apl_rdata(wire, position, data_end)
        if position < 0 or position > data_end then
            give back no
        end
        set vapl_pos to position
        while vapl_pos < data_end
            if vapl_pos + 4 > data_end then
                give back no
            end
            set vapl_family to read_u16(wire, vapl_pos)
            if vapl_family is nothing then
                give back no
            end
            set vapl_prefix to wire[vapl_pos + 2]
            set vapl_length_byte to wire[vapl_pos + 3]
            if not is_finite_number(vapl_length_byte) then
                give back no
            end
            if not (floor(vapl_length_byte) is vapl_length_byte) then
                give back no
            end
            if vapl_length_byte < 0 or vapl_length_byte > 255 then
                give back no
            end
            set vapl_negated to no
            if vapl_length_byte >= 128 then
                set vapl_negated to yes
            end
            set vapl_length to 0
            if vapl_negated then
                set vapl_length to vapl_length_byte - 128
            else
                set vapl_length to vapl_length_byte
            end
            if vapl_length < 0 or vapl_length > 127 then
                give back no
            end
            set vapl_max_prefix to 0
            if vapl_family is 1 then
                set vapl_max_prefix to 32
            else
                if vapl_family is 2 then
                    set vapl_max_prefix to 128
                else
                    give back no
                end
            end
            if vapl_prefix > vapl_max_prefix then
                give back no
            end
            set expected_octets to floor((vapl_prefix + 7) / 8)
            if not (vapl_length is expected_octets) then
                give back no
            end
            set vapl_address_start to vapl_pos + 4
            if vapl_address_start + vapl_length > data_end then
                give back no
            end
            if not apl_host_bits_are_zero(wire, vapl_address_start, vapl_prefix, vapl_length) then
                give back no
            end
            set vapl_pos to vapl_address_start + vapl_length
        end
        if not (vapl_pos is data_end) then
            give back no
        end
        give back yes
    end

    to dnssec_algorithm_is_valid(algorithm)
        if not is_finite_number(algorithm) then
            give back no
        end
        if not (floor(algorithm) is algorithm) then
            give back no
        end
        give back rdata_type_is(algorithm, [1, 2, 3, 5, 6, 7, 8, 10, 12, 13, 14, 15, 16, 17, 23, 252, 253, 254])
    end

    to rsa_dnssec_algorithm_is_valid(algorithm)
        give back rdata_type_is(algorithm, [1, 5, 7, 8, 10])
    end

    to validate_rsa_public_key(wire, start, data_end)
        // RFC 3110: exponent length is one octet, or zero followed by a
        // 16-bit big-endian length, then exponent and modulus bytes.
        if start < 0 or data_end - start < 4 then
            give back no
        end
        set vrpk_pos to start
        set vrpk_exp_len to 0
        set vrpk_first to wire[start]
        if vrpk_first is 0 then
            if data_end - start < 3 then
                give back no
            end
            set vrpk_exp_len to wire[start + 1] * 256 + wire[start + 2]
            set vrpk_pos to start + 3
            if vrpk_exp_len < 256 then
                give back no
            end
        else
            set vrpk_exp_len to vrpk_first
            set vrpk_pos to start + 1
        end
        if vrpk_exp_len < 1 then
            give back no
        end
        set vrpk_exp_start to vrpk_pos
        set vrpk_mod_start to vrpk_exp_start + vrpk_exp_len
        if vrpk_mod_start >= data_end then
            give back no
        end
        // RSA public exponent must be an odd integer >= 3.
        set vrpk_last to wire[vrpk_mod_start - 1]
        if vrpk_last % 2 is 0 then
            give back no
        end
        if vrpk_exp_len is 1 and vrpk_last < 3 then
            give back no
        end
        if vrpk_exp_len > 1 then
            set vrpk_nonzero to no
            set vrpk_ei to 0
            while vrpk_ei < vrpk_exp_len - 1
                if wire[vrpk_exp_start + vrpk_ei] is not 0 then
                    set vrpk_nonzero to yes
                end
                set vrpk_ei to vrpk_ei + 1
            end
            if not vrpk_nonzero and vrpk_last < 3 then
                give back no
            end
        end
        give back yes
    end

    to validate_dh_public_key(wire, start, data_end)
        // RFC 2539: 16-bit prime length (or special table flag), prime or
        // 16-bit index, 16-bit generator length, generator, 16-bit public
        // value length, and public value, consuming the key exactly.
        if start < 0 or data_end - start < 4 then
            give back no
        end
        set vdh_p_len to read_u16(wire, start)
        if vdh_p_len is nothing then
            give back no
        end
        set vdh_pos to start + 2
        if vdh_p_len is 1 or vdh_p_len is 2 then
            if vdh_pos + 2 > data_end then
                give back no
            end
            set vdh_index to read_u16(wire, vdh_pos)
            if vdh_index is nothing then
                give back no
            end
            set vdh_pos to vdh_pos + 2
        else
            if vdh_p_len < 16 then
                give back no
            end
            if vdh_pos + vdh_p_len > data_end then
                give back no
            end
            set vdh_pos to vdh_pos + vdh_p_len
        end
        if vdh_pos + 2 > data_end then
            give back no
        end
        set vdh_g_len to read_u16(wire, vdh_pos)
        if vdh_g_len is nothing then
            give back no
        end
        set vdh_pos to vdh_pos + 2
        if vdh_p_len is 1 or vdh_p_len is 2 then
            if not (vdh_g_len is 0) then
                give back no
            end
        else
            if vdh_g_len < 1 then
                give back no
            end
        end
        if vdh_pos + vdh_g_len > data_end then
            give back no
        end
        set vdh_pos to vdh_pos + vdh_g_len
        if vdh_pos + 2 > data_end then
            give back no
        end
        set vdh_y_len to read_u16(wire, vdh_pos)
        if vdh_y_len is nothing then
            give back no
        end
        if vdh_y_len < 1 then
            give back no
        end
        set vdh_pos to vdh_pos + 2
        if vdh_pos + vdh_y_len > data_end then
            give back no
        end
        give back vdh_pos + vdh_y_len is data_end
    end

    to dnssec_key_minimum_bytes(algorithm)
        if algorithm is 1 or algorithm is 5 or algorithm is 7 or algorithm is 8 or algorithm is 10 or algorithm is 12 or algorithm is 13 or algorithm is 17 or algorithm is 23 then
            give back 64
        end
        if algorithm is 2 then
            // Structural DH validation enforces a 16+ byte prime (or a
            // special table index), generator, public value and exact framing.
            give back 9
        end
        if algorithm is 3 or algorithm is 6 then
            give back 213
        end
        if algorithm is 14 then
            give back 96
        end
        if algorithm is 15 then
            give back 32
        end
        if algorithm is 16 then
            give back 57
        end
        // Algorithms 252-254 are indirect/private formats: at least one byte
        // is required and their key format is defined by the private profile.
        give back 1
    end

    to dnssec_key_length_is_valid(algorithm, key_length)
        if not is_finite_number(key_length) then
            give back no
        end
        if not (floor(key_length) is key_length) then
            give back no
        end
        set key_len to floor(key_length)
        if key_len < 0 then
            give back no
        end
        // Fixed-format public keys must match exactly (no truncated or trailing
        // garbage bytes): DSA 213, ECDSA/GOST/SM2 64, P-384 96, Ed25519 32, Ed448 57.
        if algorithm is 3 or algorithm is 6 then
            give back key_len is 213
        end
        if algorithm is 12 or algorithm is 13 or algorithm is 17 or algorithm is 23 then
            give back key_len is 64
        end
        if algorithm is 14 then
            give back key_len is 96
        end
        if algorithm is 15 then
            give back key_len is 32
        end
        if algorithm is 16 then
            give back key_len is 57
        end
        if key_len < dnssec_key_minimum_bytes(algorithm) then
            give back no
        end
        give back yes
    end

    to validate_dnssec_key_rdata(wire, position, data_end, record_type)
        if position < 0 or position + 4 > data_end then
            give back no
        end
        set vdk_flags to read_u16(wire, position)
        if vdk_flags is nothing then
            give back no
        end
        set vdk_protocol to wire[position + 2]
        set vdk_algorithm to wire[position + 3]
        set vdk_no_key to no
        if record_type is 48 or record_type is 60 then
            if not (vdk_protocol is 3) then
                give back no
            end
        else
            // RFC 2535 KEY/RKEY protocol registry: TLS, email, DNSSEC, IPSEC, ALL.
            if not rdata_type_is(vdk_protocol, [1, 2, 3, 4, 255]) then
                give back no
            end
        end
        if not dnssec_algorithm_is_valid(vdk_algorithm) then
            give back no
        end
        if record_type is 48 or record_type is 60 then
            // RFC 4034 defines Zone Key (0x0100) and SEP (0x0001); RFC 5011 adds REVOKE (0x0080),
            // which is only valid together with the Zone Key bit.
            set vdk_allowed to 0
            set vdk_zone_key to no
            if (floor(vdk_flags / 256) % 2) is 1 then
                set vdk_allowed to vdk_allowed + 256
                set vdk_zone_key to yes
            end
            if (floor(vdk_flags / 128) % 2) is 1 then
                if not vdk_zone_key then
                    give back no
                end
                set vdk_allowed to vdk_allowed + 128
            end
            if (vdk_flags % 2) is 1 then
                if not vdk_zone_key then
                    give back no
                end
                set vdk_allowed to vdk_allowed + 1
            end
            if not (vdk_allowed is vdk_flags) then
                give back no
            end
        else
            // RFC 2535 KEY/RKEY flags: bits 2, 4-7, and 8-11 are reserved
            // zero, bit 3 is an undefined flag-extension bit, and name-type
            // 11 is reserved. Bits 0-1 select the A/C type (11 = NOKEY) and
            // bits 12-15 are the unconstrained signatory field.
            if (floor(vdk_flags / 8192) % 2) is 1 then
                give back no
            end
            if (floor(vdk_flags / 4096) % 2) is 1 then
                give back no
            end
            if (floor(vdk_flags / 256) % 16) is not 0 then
                give back no
            end
            if (vdk_flags % 16) > 3 then
                give back no
            end
            if (floor(vdk_flags / 16) % 16) is not 0 then
                give back no
            end
            if (floor(vdk_flags / 16384) % 4) is 3 then
                set vdk_no_key to yes
            end
        end
        set vdk_key_length to data_end - (position + 4)
        if vdk_no_key then
            if not (vdk_key_length is 0) then
                give back no
            end
        else
            if not dnssec_key_length_is_valid(vdk_algorithm, vdk_key_length) then
                give back no
            end
            if rsa_dnssec_algorithm_is_valid(vdk_algorithm) then
                if not validate_rsa_public_key(wire, position + 4, data_end) then
                    give back no
                end
            end
            if vdk_algorithm is 2 then
                if not validate_dh_public_key(wire, position + 4, data_end) then
                    give back no
                end
            end
        end
        give back yes
    end

    to dnssec_signature_minimum_bytes(algorithm)
        if algorithm is 1 or algorithm is 5 or algorithm is 7 or algorithm is 8 or algorithm is 10 or algorithm is 12 or algorithm is 17 or algorithm is 23 then
            give back 64
        end
        if algorithm is 3 or algorithm is 6 then
            give back 41
        end
        if algorithm is 13 then
            give back 64
        end
        if algorithm is 14 then
            give back 96
        end
        if algorithm is 15 then
            give back 64
        end
        if algorithm is 16 then
            give back 114
        end
        give back 1
    end

    to dnssec_signature_length_is_valid(algorithm, signature_length)
        if not is_finite_number(signature_length) then
            give back no
        end
        if not (floor(signature_length) is signature_length) then
            give back no
        end
        // RFC 2539 defines no algorithm=2 signature format.
        if algorithm is 2 then
            give back no
        end
        // Fixed-size signature encodings must match exactly (no trailing garbage).
        if algorithm is 3 or algorithm is 6 then
            give back signature_length is 41
        end
        if algorithm is 12 or algorithm is 13 or algorithm is 17 or algorithm is 23 then
            give back signature_length is 64
        end
        if algorithm is 14 then
            give back signature_length is 96
        end
        if algorithm is 15 then
            give back signature_length is 64
        end
        if algorithm is 16 then
            give back signature_length is 114
        end
        if signature_length < dnssec_signature_minimum_bytes(algorithm) then
            give back no
        end
        give back yes
    end

    to rrsig_labels_match_owner(wire, position, owner_labels)
        if position < 0 or not is_list(owner_labels) then
            give back no
        end
        set rlmo_labels to wire[position + 3]
        set rlmo_owner_count to length(owner_labels)
        if rlmo_owner_count is 0 then
            give back rlmo_labels is 0
        end
        set rlmo_first_label to owner_labels[0]
        set rlmo_owner_is_wildcard to no
        if is_list(rlmo_first_label) then
            if length(rlmo_first_label) is 1 and rlmo_first_label[0] is 42 then
                set rlmo_owner_is_wildcard to yes
            end
        end
        if rlmo_owner_is_wildcard then
            // RFC 4034 3.1.3: wildcard owners omit the wildcard label from Labels.
            give back rlmo_labels is rlmo_owner_count - 1
        end
        if rlmo_labels < 1 or rlmo_labels > rlmo_owner_count then
            give back no
        end
        give back yes
    end

    to validate_rrsig_fixed_fields(wire, position, data_end)
        if position < 0 or position + 18 > data_end then
            give back no
        end
        set vrff_type_covered to read_u16(wire, position)
        if vrff_type_covered is nothing then
            give back no
        end
        if rdata_type_is(vrff_type_covered, [0, 41, 46, 249, 250, 251, 252, 253, 254, 255]) then
            give back no
        end
        set vrff_algorithm to wire[position + 2]
        if not dnssec_algorithm_is_valid(vrff_algorithm) then
            give back no
        end
        set vrff_labels to wire[position + 3]
        if vrff_labels > 127 then
            give back no
        end
        set vrff_ttl to read_u32(wire, position + 4)
        set vrff_expiration to read_u32(wire, position + 8)
        set vrff_inception to read_u32(wire, position + 12)
        set vrff_key_tag to read_u16(wire, position + 16)
        if vrff_ttl is nothing or vrff_expiration is nothing or vrff_inception is nothing or vrff_key_tag is nothing then
            give back no
        end
        // RFC 1982 serial arithmetic: expiration must be strictly after
        // inception in the 32-bit serial space (wrapping timestamps allowed).
        set vrff_delta to (vrff_expiration - vrff_inception + 4294967296) % 4294967296
        if vrff_delta <= 0 or vrff_delta >= 2147483648 then
            give back no
        end
        give back yes
    end

    to ds_digest_length(digest_type)
        if digest_type is 1 then
            give back 20
        end
        if digest_type is 2 then
            give back 32
        end
        if digest_type is 3 then
            give back 32
        end
        if digest_type is 4 then
            give back 48
        end
        give back nothing
    end

    to validate_ds_rdata(wire, position, data_end)
        if position < 0 or position + 4 > data_end then
            give back no
        end
        set vds_algorithm to wire[position + 2]
        if not dnssec_algorithm_is_valid(vds_algorithm) then
            give back no
        end
        set vds_digest_length to ds_digest_length(wire[position + 3])
        if vds_digest_length is nothing then
            give back no
        end
        if not (position + 4 + vds_digest_length is data_end) then
            give back no
        end
        give back yes
    end

    to validate_caa_rdata(wire, position, data_end)
        if position < 0 or position + 2 > data_end then
            give back no
        end
        set vcaa_flags to wire[position]
        if not (vcaa_flags is 0 or vcaa_flags is 128) then
            give back no
        end
        set vcaa_tag_length to wire[position + 1]
        if vcaa_tag_length < 1 or vcaa_tag_length > 15 then
            give back no
        end
        if position + 2 + vcaa_tag_length > data_end then
            give back no
        end
        set vcaa_tag_index to 0
        while vcaa_tag_index < vcaa_tag_length
            set vcaa_tag_byte to wire[position + 2 + vcaa_tag_index]
            if not (is_digit_byte(vcaa_tag_byte) or is_upper_byte(vcaa_tag_byte) or is_lower_byte(vcaa_tag_byte)) then
                give back no
            end
            set vcaa_tag_index to vcaa_tag_index + 1
        end
        give back yes
    end

    to validate_zonemd_rdata(wire, position, data_end)
        if position < 0 or position + 6 > data_end then
            give back no
        end
        if not (wire[position + 4] is 1) then
            give back no
        end
        set vzm_hash_algorithm to wire[position + 5]
        set vzm_digest_length to nothing
        if vzm_hash_algorithm is 1 then
            set vzm_digest_length to 48
        end
        if vzm_hash_algorithm is 2 then
            set vzm_digest_length to 64
        end
        if vzm_digest_length is nothing then
            give back no
        end
        if not (position + 6 + vzm_digest_length is data_end) then
            give back no
        end
        give back yes
    end

    to sshfp_fingerprint_length(fingerprint_type)
        if fingerprint_type is 1 then
            give back 20
        end
        if fingerprint_type is 2 then
            give back 32
        end
        give back nothing
    end

    to validate_sshfp_rdata(wire, position, data_end)
        if position < 0 or position + 2 > data_end then
            give back no
        end
        set vssh_algorithm to wire[position]
        if vssh_algorithm < 1 or vssh_algorithm > 6 then
            give back no
        end
        set vssh_fp_length to sshfp_fingerprint_length(wire[position + 1])
        if vssh_fp_length is nothing then
            give back no
        end
        if not (position + 2 + vssh_fp_length is data_end) then
            give back no
        end
        give back yes
    end

    to validate_tlsa_rdata(wire, position, data_end)
        if position < 0 or position + 4 > data_end then
            give back no
        end
        set vtlsa_usage to wire[position]
        set vtlsa_selector to wire[position + 1]
        set vtlsa_matching_type to wire[position + 2]
        if vtlsa_usage > 3 then
            give back no
        end
        if vtlsa_selector > 1 then
            give back no
        end
        if vtlsa_matching_type > 2 then
            give back no
        end
        set vtlsa_data_length to data_end - (position + 3)
        if vtlsa_data_length < 1 then
            give back no
        end
        if vtlsa_matching_type is 1 and not (vtlsa_data_length is 32) then
            give back no
        end
        if vtlsa_matching_type is 2 and not (vtlsa_data_length is 64) then
            give back no
        end
        give back yes
    end

    to validate_wks_rdata(wire, position, data_end)
        // RFC 1035 WKS: 4-byte IPv4 address, 1-byte protocol, then a non-empty
        // bit map with no trailing all-zero octets.
        if position < 0 or position + 6 > data_end then
            give back no
        end
        if wire[data_end - 1] is 0 then
            give back no
        end
        give back yes
    end

    to der_unused_bit_mask(unused)
        set dubm_mask to 1
        set dubm_i to 0
        while dubm_i < unused
            set dubm_mask to dubm_mask * 2
            set dubm_i to dubm_i + 1
        end
        give back dubm_mask - 1
    end

    to validate_der_oid_content(wire, start, content_end)
        if start < 0 or start >= content_end then
            give back no
        end
        // Every subidentifier is a base-128 big-endian unsigned integer with
        // no leading 0x80 continuation octet and a terminating <128 octet.
        // The first subidentifier 40*arc0+arc1 is unbounded when arc0=2.
        set vdoc_pos to start
        set vdoc_last_terminated to yes
        while vdoc_pos < content_end
            set vdoc_byte to wire[vdoc_pos]
            if vdoc_last_terminated and vdoc_byte is 128 then
                give back no
            end
            if vdoc_byte < 128 then
                set vdoc_last_terminated to yes
            else
                set vdoc_last_terminated to no
            end
            set vdoc_pos to vdoc_pos + 1
        end
        give back vdoc_last_terminated
    end

    to validate_der_integer_content(wire, start, content_end)
        if start < 0 or start >= content_end then
            give back no
        end
        if content_end - start > 1 then
            if wire[start] is 0 and wire[start + 1] < 128 then
                give back no
            end
            if wire[start] is 255 and wire[start + 1] >= 128 then
                give back no
            end
        end
        give back yes
    end

    to der_is_printable_ascii(byte)
        give back byte >= 32 and byte <= 126
    end

    to der_is_printable_string_byte(byte)
        if byte >= 65 and byte <= 90 then
            give back yes
        end
        if byte >= 97 and byte <= 122 then
            give back yes
        end
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        give back rdata_type_is(byte, [32, 39, 40, 41, 43, 44, 45, 46, 47, 58, 61, 63])
    end

    to validate_der_string_ascii(wire, start, content_end, tag_number)
        if start < 0 or content_end < start then
            give back no
        end
        set vdsa_pos to start
        while vdsa_pos < content_end
            set vdsa_byte to wire[vdsa_pos]
            if tag_number is 18 then
                if not (vdsa_byte is 32 or (vdsa_byte >= 48 and vdsa_byte <= 57)) then
                    give back no
                end
            else
                if tag_number is 19 then
                    if not der_is_printable_string_byte(vdsa_byte) then
                        give back no
                    end
                else
                    // IA5String (22), Teletex/Videotex/Graphic/Visible/
                    // GeneralString: reject non-ASCII and control bytes.
                    if not der_is_printable_ascii(vdsa_byte) then
                        give back no
                    end
                end
            end
            set vdsa_pos to vdsa_pos + 1
        end
        give back yes
    end

    to der_two_digits(wire, position)
        give back (wire[position] - 48) * 10 + (wire[position + 1] - 48)
    end

    to der_four_digits(wire, position)
        give back (wire[position] - 48) * 1000 + (wire[position + 1] - 48) * 100 + (wire[position + 2] - 48) * 10 + (wire[position + 3] - 48)
    end

    to der_digits_valid(wire, start, content_end)
        if start < 0 or content_end - start < 12 then
            give back no
        end
        set vdd_pos to start
        while vdd_pos < content_end
            set vdd_byte to wire[vdd_pos]
            if vdd_byte < 48 or vdd_byte > 57 then
                give back no
            end
            set vdd_pos to vdd_pos + 1
        end
        give back yes
    end

    to der_days_in_month(year, month)
        if month is 2 then
            if year % 400 is 0 or (year % 4 is 0 and year % 100 is not 0) then
                give back 29
            end
            give back 28
        end
        if month is 4 or month is 6 or month is 9 or month is 11 then
            give back 30
        end
        give back 31
    end

    to der_date_fields_are_valid(year, month, day, hour, minute, second)
        if month < 1 or month > 12 then
            give back no
        end
        if hour > 23 or minute > 59 or second > 59 then
            give back no
        end
        if day < 1 or day > der_days_in_month(year, month) then
            give back no
        end
        give back yes
    end

    to validate_der_utctime(wire, start, content_end)
        if content_end - start is not 13 then
            give back no
        end
        if not der_digits_valid(wire, start, start + 12) then
            give back no
        end
        if not (wire[start + 12] is 90) then
            give back no
        end
        set vdu_yy to der_two_digits(wire, start)
        set vdu_year to 2000 + vdu_yy
        if vdu_yy >= 50 then
            set vdu_year to 1900 + vdu_yy
        end
        set vdu_month to der_two_digits(wire, start + 2)
        set vdu_day to der_two_digits(wire, start + 4)
        set vdu_hour to der_two_digits(wire, start + 6)
        set vdu_minute to der_two_digits(wire, start + 8)
        set vdu_second to der_two_digits(wire, start + 10)
        give back der_date_fields_are_valid(vdu_year, vdu_month, vdu_day, vdu_hour, vdu_minute, vdu_second)
    end

    to validate_der_generalizedtime(wire, start, content_end)
        if content_end - start is not 15 then
            give back no
        end
        if not der_digits_valid(wire, start, start + 14) then
            give back no
        end
        if not (wire[start + 14] is 90) then
            give back no
        end
        set vdg_year to der_four_digits(wire, start)
        set vdg_month to der_two_digits(wire, start + 4)
        set vdg_day to der_two_digits(wire, start + 6)
        set vdg_hour to der_two_digits(wire, start + 8)
        set vdg_minute to der_two_digits(wire, start + 10)
        set vdg_second to der_two_digits(wire, start + 12)
        give back der_date_fields_are_valid(vdg_year, vdg_month, vdg_day, vdg_hour, vdg_minute, vdg_second)
    end

    to validate_der_utf8(wire, start, content_end)
        set vdu8_pos to start
        while vdu8_pos < content_end
            set vdu8_b to wire[vdu8_pos]
            if vdu8_b < 128 then
                set vdu8_pos to vdu8_pos + 1
            else
                if vdu8_b >= 194 and vdu8_b <= 223 then
                    if vdu8_pos + 1 >= content_end then
                        give back no
                    end
                    set vdu8_c1 to wire[vdu8_pos + 1]
                    if vdu8_c1 < 128 or vdu8_c1 > 191 then
                        give back no
                    end
                    set vdu8_pos to vdu8_pos + 2
                else
                    if vdu8_b >= 224 and vdu8_b <= 239 then
                        if vdu8_pos + 2 >= content_end then
                            give back no
                        end
                        set vdu8_c1 to wire[vdu8_pos + 1]
                        set vdu8_c2 to wire[vdu8_pos + 2]
                        if vdu8_c1 < 128 or vdu8_c1 > 191 or vdu8_c2 < 128 or vdu8_c2 > 191 then
                            give back no
                        end
                        if vdu8_b is 224 and vdu8_c1 < 160 then
                            give back no
                        end
                        if vdu8_b is 237 and vdu8_c1 > 159 then
                            give back no
                        end
                        set vdu8_pos to vdu8_pos + 3
                    else
                        if vdu8_b >= 240 and vdu8_b <= 244 then
                            if vdu8_pos + 3 >= content_end then
                                give back no
                            end
                            set vdu8_c1 to wire[vdu8_pos + 1]
                            set vdu8_c2 to wire[vdu8_pos + 2]
                            set vdu8_c3 to wire[vdu8_pos + 3]
                            if vdu8_c1 < 128 or vdu8_c1 > 191 or vdu8_c2 < 128 or vdu8_c2 > 191 or vdu8_c3 < 128 or vdu8_c3 > 191 then
                                give back no
                            end
                            if vdu8_b is 240 and vdu8_c1 < 144 then
                                give back no
                            end
                            if vdu8_b is 244 and vdu8_c1 > 143 then
                                give back no
                            end
                            set vdu8_pos to vdu8_pos + 4
                        else
                            give back no
                        end
                    end
                end
            end
        end
        give back yes
    end

    to validate_der_universal_string(wire, start, content_end)
        if (content_end - start) % 4 is not 0 then
            give back no
        end
        set vdus_pos to start
        while vdus_pos < content_end
            set vdus_value to wire[vdus_pos] * 16777216 + wire[vdus_pos + 1] * 65536 + wire[vdus_pos + 2] * 256 + wire[vdus_pos + 3]
            if vdus_value > 1114111 then
                give back no
            end
            if vdus_value >= 55296 and vdus_value <= 57343 then
                give back no
            end
            set vdus_pos to vdus_pos + 4
        end
        give back yes
    end

    to validate_der_bmp_string(wire, start, content_end)
        if (content_end - start) % 2 is not 0 then
            give back no
        end
        set vdbs_pos to start
        while vdbs_pos < content_end
            set vdbs_value to wire[vdbs_pos] * 256 + wire[vdbs_pos + 1]
            if vdbs_value >= 55296 and vdbs_value <= 57343 then
                give back no
            end
            set vdbs_pos to vdbs_pos + 2
        end
        give back yes
    end

    to validate_der_primitive(wire, start, content_end, tag_number)
        if start < 0 or content_end < start then
            give back no
        end
        if tag_number is 1 then
            if not (content_end - start is 1) then
                give back no
            end
            give back wire[start] is 0 or wire[start] is 255
        end
        if tag_number is 2 or tag_number is 10 then
            give back validate_der_integer_content(wire, start, content_end)
        end
        if tag_number is 3 then
            if start >= content_end then
                give back no
            end
            set vdp_unused to wire[start]
            if vdp_unused < 0 or vdp_unused > 7 then
                give back no
            end
            if content_end - start is 1 then
                give back vdp_unused is 0
            end
            if vdp_unused > 0 then
                set vdp_mask to der_unused_bit_mask(vdp_unused)
                if not (wire[content_end - 1] % (vdp_mask + 1) is 0) then
                    give back no
                end
            end
            give back yes
        end
        if tag_number is 4 then
            give back yes
        end
        if tag_number is 5 then
            give back start is content_end
        end
        if tag_number is 6 or tag_number is 13 then
            give back validate_der_oid_content(wire, start, content_end)
        end
        if tag_number is 12 then
            give back validate_der_utf8(wire, start, content_end)
        end
        if tag_number is 18 or tag_number is 19 or tag_number is 20 or tag_number is 21 or tag_number is 22 or tag_number is 25 or tag_number is 26 or tag_number is 27 then
            give back validate_der_string_ascii(wire, start, content_end, tag_number)
        end
        if tag_number is 23 then
            give back validate_der_utctime(wire, start, content_end)
        end
        if tag_number is 24 then
            give back validate_der_generalizedtime(wire, start, content_end)
        end
        if tag_number is 28 then
            give back validate_der_universal_string(wire, start, content_end)
        end
        if tag_number is 30 then
            give back validate_der_bmp_string(wire, start, content_end)
        end
        give back no
    end

    to parse_der_header(wire, position, limit)
        if position < 0 or position + 2 > limit then
            give back nothing
        end
        set pdh_tag_byte to wire[position]
        set pdh_pos to position + 1
        set pdh_tag_number to pdh_tag_byte % 32
        if pdh_tag_number is 31 then
            set pdh_done to no
            set pdh_count to 0
            set pdh_tag_number to 0
            while not pdh_done
                if pdh_pos >= limit then
                    give back nothing
                end
                set pdh_b to wire[pdh_pos]
                if pdh_count is 0 and pdh_b is 128 then
                    give back nothing
                end
                set pdh_tag_number to pdh_tag_number * 128 + (pdh_b % 128)
                set pdh_count to pdh_count + 1
                if pdh_count > 5 then
                    give back nothing
                end
                set pdh_pos to pdh_pos + 1
                if pdh_b < 128 then
                    set pdh_done to yes
                end
            end
            if pdh_tag_number < 31 then
                give back nothing
            end
        end
        if pdh_pos >= limit then
            give back nothing
        end
        set pdh_len_byte to wire[pdh_pos]
        set pdh_pos to pdh_pos + 1
        set pdh_length to 0
        if pdh_len_byte < 128 then
            set pdh_length to pdh_len_byte
        else
            set pdh_len_count to pdh_len_byte - 128
            if pdh_len_count < 1 or pdh_len_count > 4 then
                give back nothing
            end
            if pdh_pos + pdh_len_count > limit then
                give back nothing
            end
            if wire[pdh_pos] is 0 then
                give back nothing
            end
            set pdh_i to 0
            while pdh_i < pdh_len_count
                set pdh_length to pdh_length * 256 + wire[pdh_pos + pdh_i]
                set pdh_i to pdh_i + 1
            end
            if pdh_length < 128 then
                give back nothing
            end
            set pdh_pos to pdh_pos + pdh_len_count
        end
        set pdh_end to pdh_pos + pdh_length
        if pdh_end > limit then
            give back nothing
        end
        give back {
            tag_byte: pdh_tag_byte,
            tag_number: pdh_tag_number,
            constructed: floor(pdh_tag_byte / 32) % 2 is 1,
            content_start: pdh_pos,
            content_end: pdh_end,
            next_offset: pdh_end,
            length: pdh_length
        }
    end

    to validate_der_tree(wire, position, data_end, expected_tag, require_nonempty)
        if position < 0 or data_end - position < 2 then
            give back no
        end
        set vdt_root to parse_der_header(wire, position, data_end)
        if vdt_root is nothing then
            give back no
        end
        if not (vdt_root.tag_byte is expected_tag) then
            give back no
        end
        if not (vdt_root.next_offset is data_end) then
            give back no
        end
        if require_nonempty and vdt_root.length < 1 then
            give back no
        end
        if not vdt_root.constructed then
            give back validate_der_primitive(wire, vdt_root.content_start, vdt_root.content_end, vdt_root.tag_number)
        end
        set vdt_queue to [[vdt_root.content_start, vdt_root.content_end, 0]]
        set vdt_read to 0
        set vdt_nodes to 1
        while vdt_read < length(vdt_queue)
            set vdt_span to vdt_queue[vdt_read]
            set vdt_read to vdt_read + 1
            set vdt_pos to vdt_span[0]
            set vdt_end to vdt_span[1]
            set vdt_depth to vdt_span[2]
            if vdt_depth > 24 then
                give back no
            end
            while vdt_pos < vdt_end
                set vdt_child to parse_der_header(wire, vdt_pos, vdt_end)
                if vdt_child is nothing then
                    give back no
                end
                set vdt_nodes to vdt_nodes + 1
                if vdt_nodes > 512 then
                    give back no
                end
                set vdt_class to floor(vdt_child.tag_byte / 64)
                if vdt_class is 0 then
                    if vdt_child.constructed then
                        if not (vdt_child.tag_number is 16 or vdt_child.tag_number is 17) then
                            give back no
                        end
                    else
                        if vdt_child.tag_number is 16 or vdt_child.tag_number is 17 then
                            give back no
                        end
                        if not validate_der_primitive(wire, vdt_child.content_start, vdt_child.content_end, vdt_child.tag_number) then
                            give back no
                        end
                    end
                end
                if vdt_child.constructed and vdt_child.content_start < vdt_child.content_end then
                    set vdt_queue to push(vdt_queue, [vdt_child.content_start, vdt_child.content_end, vdt_depth + 1])
                end
                if vdt_child.next_offset <= vdt_pos then
                    give back no
                end
                set vdt_pos to vdt_child.next_offset
            end
        end
        give back yes
    end

    to validate_cert_rdata(wire, position, data_end)
        if position < 0 or position + 6 > data_end then
            give back no
        end
        set vcert_type to read_u16(wire, position)
        if vcert_type is nothing then
            give back no
        end
        if not rdata_type_is(vcert_type, [1, 2, 3, 4, 5, 6, 7, 8, 253, 254]) then
            give back no
        end
        set vcert_algorithm to wire[position + 4]
        if not dnssec_algorithm_is_valid(vcert_algorithm) then
            give back no
        end
        set vcert_body_start to position + 5
        if vcert_body_start >= data_end then
            give back no
        end
        // PKIX/SPKI/IPKIX/ISPKI/ACPKIX/IACPKIX bodies are DER SEQUENCE values;
        // OID uses a DER OBJECT IDENTIFIER TLV, and URI uses printable ASCII.
        if rdata_type_is(vcert_type, [1, 2, 4, 5, 6, 7, 8]) then
            give back validate_der_tree(wire, vcert_body_start, data_end, 48, yes)
        end
        if vcert_type is 254 then
            give back validate_der_tree(wire, vcert_body_start, data_end, 6, yes)
        end
        if vcert_type is 253 then
            set vcert_body_index to vcert_body_start
            while vcert_body_index < data_end
                set vcert_body_byte to wire[vcert_body_index]
                if vcert_body_byte < 33 or vcert_body_byte > 126 then
                    give back no
                end
                set vcert_body_index to vcert_body_index + 1
            end
            give back yes
        end
        give back yes
    end

    to validate_loc_nibble_byte(value)
        set vln_mantissa to floor(value / 16)
        set vln_exponent to value % 16
        if vln_mantissa > 9 or vln_exponent > 9 then
            give back no
        end
        give back yes
    end

    to validate_loc_rdata(wire, position, data_end)
        if position < 0 then
            give back no
        end
        if not (data_end - position is 16) then
            give back no
        end
        if not (wire[position] is 0) then
            give back no
        end
        if not validate_loc_nibble_byte(wire[position + 1]) then
            give back no
        end
        if not validate_loc_nibble_byte(wire[position + 2]) then
            give back no
        end
        if not validate_loc_nibble_byte(wire[position + 3]) then
            give back no
        end
        set vloc_latitude to read_u32(wire, position + 4)
        set vloc_longitude to read_u32(wire, position + 8)
        set vloc_altitude to read_u32(wire, position + 12)
        if vloc_latitude is nothing or vloc_longitude is nothing or vloc_altitude is nothing then
            give back no
        end
        // RFC 1876: 2^31 is the equator/prime meridian; latitude is bounded by
        // +/-90 degrees and longitude by +/-180 degrees in thousandths of an
        // arc-second. Altitude is an unsigned 32-bit centimeter offset from
        // 100,000m below the reference spheroid.
        if vloc_latitude < 1823483648 or vloc_latitude > 2471483648 then
            give back no
        end
        if vloc_longitude < 1499483648 or vloc_longitude > 2795483648 then
            give back no
        end
        give back yes
    end

    to validate_dhcid_rdata(wire, position, data_end)
        if position < 0 or position + 4 > data_end then
            give back no
        end
        set vdhcid_identifier_type to read_u16(wire, position)
        if vdhcid_identifier_type is nothing then
            give back no
        end
        // RFC 4701 defines client identifier (1) and DUID (2) identifier types.
        if not rdata_type_is(vdhcid_identifier_type, [1, 2]) then
            give back no
        end
        set vdhcid_digest_type to wire[position + 2]
        set vdhcid_digest_length to data_end - (position + 3)
        // RFC 4701 currently defines digest type 1 as SHA-256 (32 octets).
        if vdhcid_digest_type is 1 then
            give back vdhcid_digest_length is 32
        end
        give back no
    end

    to parse_rdata_for_type(wire, record_class, record_type, data_start, data_end, ctx, owner_labels, record_ttl, record_section)
        set rd_ctx to ctx
        set rd_names to []
        set rd_ok to yes
        set rd_handled to no
        // Known but unsupported/advertised RR types fail closed rather than
        // accepting arbitrary opaque bytes. Unknown types remain opaque.
        if rdata_type_is(record_type, [0, 10, 22, 31, 32, 34, 40, 100, 101, 102, 103, 251, 252, 253, 254, 255, 259, 262, 263, 264]) then
            give back nothing
        end
        // RFC 1035 classes CH (3) and HS (4) share class-independent RDATA
        // formats such as TXT, while IN-specific address/service formats
        // (A, WKS, AAAA, A6, APL) must fail closed outside IN. OPT carries
        // UDP payload size in CLASS; TKEY/TSIG are meta records valid in any
        // class. Other classes remain unsupported.
        if not (record_class is 1) then
            if not (record_type is 41 or record_type is 249 or record_type is 250) then
                if not (record_class is 3 or record_class is 4) then
                    give back nothing
                end
                if rdata_type_is(record_type, [1, 11, 28, 38, 42]) then
                    give back nothing
                end
            end
        end
        if rdata_type_is(record_type, [2, 3, 4, 5, 7, 8, 9, 12]) then
            set rd_handled to yes
            set parsed to parse_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed.ctx
                set rd_names to push(rd_names, parsed.name)
                if not (parsed.next_offset is data_end) then
                    set rd_ok to no
                end
            end
        end
        if rd_ok and rdata_type_is(record_type, [23, 39]) then
            set rd_handled to yes
            set parsed to parse_uncompressed_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed.ctx
                set rd_names to push(rd_names, parsed.name)
                if not (parsed.next_offset is data_end) then
                    set rd_ok to no
                end
            end
        end
        if rd_ok and rdata_type_is(record_type, [30, 47, 249, 250]) then
            set rd_handled to yes
            set parsed to parse_uncompressed_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed.ctx
                set rd_names to push(rd_names, parsed.name)
                if record_type is 30 then
                    if not validate_nxt_bitmap(wire, parsed.next_offset, data_end) then
                        set rd_ok to no
                    end
                end
                if rd_ok and record_type is 47 then
                    if not validate_nsec_bitmap(wire, parsed.next_offset, data_end) then
                        set rd_ok to no
                    end
                end
                if rd_ok and record_type is 249 then
                    if not validate_tkey_tail(wire, parsed.next_offset, data_end) then
                        set rd_ok to no
                    end
                end
                if rd_ok and record_type is 250 then
                    if not validate_tsig_tail(wire, parsed.next_offset, data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 14 then
            set rd_handled to yes
            set parsed_one to parse_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed_one is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed_one.ctx
                set rd_names to push(rd_names, parsed_one.name)
                set parsed_two to parse_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                if parsed_two is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_two.ctx
                    set rd_names to push(rd_names, parsed_two.name)
                    if not (parsed_two.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 17 then
            set rd_handled to yes
            set parsed_one to parse_uncompressed_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed_one is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed_one.ctx
                set rd_names to push(rd_names, parsed_one.name)
                set parsed_two to parse_uncompressed_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                if parsed_two is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_two.ctx
                    set rd_names to push(rd_names, parsed_two.name)
                    if not (parsed_two.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 15 then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set parsed to parse_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and rdata_type_is(record_type, [18, 21, 36]) then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 26 then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set parsed_one to parse_uncompressed_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                if parsed_one is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_one.ctx
                    set rd_names to push(rd_names, parsed_one.name)
                    set parsed_two to parse_uncompressed_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                    if parsed_two is nothing then
                        set rd_ok to no
                    else
                        set rd_ctx to parsed_two.ctx
                        set rd_names to push(rd_names, parsed_two.name)
                        if not (parsed_two.next_offset is data_end) then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 6 then
            set rd_handled to yes
            set parsed_one to parse_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed_one is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed_one.ctx
                set rd_names to push(rd_names, parsed_one.name)
                set parsed_two to parse_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                if parsed_two is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_two.ctx
                    set rd_names to push(rd_names, parsed_two.name)
                    if not (parsed_two.next_offset + 20 is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 33 then
            set rd_handled to yes
            if data_start + 6 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 6, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 35 then
            set rd_handled to yes
            if data_start + 4 > data_end then
                set rd_ok to no
            else
                set naptr_pos to data_start + 4
                set naptr_index to 0
                while rd_ok and naptr_index < 3
                    set next_naptr_pos to skip_character_string(wire, naptr_pos, data_end)
                    if next_naptr_pos is nothing then
                        set rd_ok to no
                    else
                        set naptr_pos to next_naptr_pos
                    end
                    set naptr_index to naptr_index + 1
                end
                if rd_ok then
                    set parsed to parse_uncompressed_rdata_name(wire, naptr_pos, data_end, rd_ctx)
                    if parsed is nothing then
                        set rd_ok to no
                    else
                        set rd_ctx to parsed.ctx
                        set rd_names to push(rd_names, parsed.name)
                        if not (parsed.next_offset is data_end) then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and (record_type is 24 or record_type is 46) then
            set rd_handled to yes
            if not validate_rrsig_fixed_fields(wire, data_start, data_end) then
                set rd_ok to no
            else
                if not rrsig_labels_match_owner(wire, data_start, owner_labels) then
                    set rd_ok to no
                end
            end
            if rd_ok then
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 18, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rrsig_algorithm to wire[data_start + 2]
                    set rrsig_length to data_end - parsed.next_offset
                    if not dnssec_signature_length_is_valid(rrsig_algorithm, rrsig_length) then
                        set rd_ok to no
                    else
                        set rd_ctx to parsed.ctx
                        set rd_names to push(rd_names, parsed.name)
                    end
                end
            end
        end
        if rd_ok and record_type is 58 then
            set rd_handled to yes
            set parsed_one to parse_uncompressed_rdata_name(wire, data_start, data_end, rd_ctx)
            if parsed_one is nothing then
                set rd_ok to no
            else
                set rd_ctx to parsed_one.ctx
                set rd_names to push(rd_names, parsed_one.name)
                set parsed_two to parse_uncompressed_rdata_name(wire, parsed_one.next_offset, data_end, rd_ctx)
                if parsed_two is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed_two.ctx
                    set rd_names to push(rd_names, parsed_two.name)
                    if not (parsed_two.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 66 then
            set rd_handled to yes
            if data_start + 5 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 5, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 107 then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set parsed to parse_uncompressed_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                if parsed is nothing then
                    set rd_ok to no
                else
                    set rd_ctx to parsed.ctx
                    set rd_names to push(rd_names, parsed.name)
                    if not (parsed.next_offset is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and (record_type is 64 or record_type is 65) then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set svcb_priority to read_u16(wire, data_start)
                if svcb_priority is nothing then
                    set rd_ok to no
                end
                if rd_ok then
                    // RFC 9460: TargetName is an uncompressed name. AliasMode
                    // (SvcPriority 0) requires a non-root alias target and empty
                    // SvcParams. ServiceMode allows root TargetName (the owner
                    // name is the effective target, Section 2.5.2).
                    set parsed to parse_uncompressed_rdata_name(wire, data_start + 2, data_end, rd_ctx)
                    if parsed is nothing then
                        set rd_ok to no
                    else
                        if rd_ok and not validate_svcb_params(wire, parsed.next_offset, data_end, svcb_priority, length(parsed.labels) is 0) then
                            set rd_ok to no
                        end
                        if rd_ok then
                            set rd_ctx to parsed.ctx
                            set rd_names to push(rd_names, parsed.name)
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 38 then
            set rd_handled to yes
            if data_start + 1 > data_end then
                set rd_ok to no
            else
                set a6_prefix to wire[data_start]
                if a6_prefix > 128 then
                    set rd_ok to no
                else
                    set a6_suffix_bytes to floor((128 - a6_prefix + 7) / 8)
                    set a6_pos to data_start + 1 + a6_suffix_bytes
                    if a6_pos > data_end then
                        set rd_ok to no
                    else
                        if a6_prefix > 0 then
                            set parsed to parse_uncompressed_rdata_name(wire, a6_pos, data_end, rd_ctx)
                            if parsed is nothing then
                                set rd_ok to no
                            else
                                set rd_ctx to parsed.ctx
                                set rd_names to push(rd_names, parsed.name)
                                if not (parsed.next_offset is data_end) then
                                    set rd_ok to no
                                end
                            end
                        else
                            if not (a6_pos is data_end) then
                                set rd_ok to no
                            end
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 55 then
            set rd_handled to yes
            if data_start + 4 > data_end then
                set rd_ok to no
            else
                set hip_hit_length to wire[data_start]
                set hip_pk_algorithm to wire[data_start + 1]
                set hip_pk_length to read_u16(wire, data_start + 2)
                if hip_pk_length is nothing then
                    set rd_ok to no
                else
                    if not (hip_hit_length is 16) then
                        set rd_ok to no
                    end
                    if hip_pk_algorithm < 1 or hip_pk_algorithm > 3 then
                        set rd_ok to no
                    end
                    if hip_pk_length < 1 then
                        set rd_ok to no
                    end
                    if rd_ok then
                        set hip_pos to data_start + 4 + hip_hit_length + hip_pk_length
                        if hip_pos > data_end then
                            set rd_ok to no
                        end
                        while rd_ok and hip_pos < data_end
                            set parsed to parse_uncompressed_rdata_name(wire, hip_pos, data_end, rd_ctx)
                            if parsed is nothing then
                                set rd_ok to no
                            else
                                set rd_ctx to parsed.ctx
                                set rd_names to push(rd_names, parsed.name)
                                set hip_pos to parsed.next_offset
                            end
                        end
                        if rd_ok and not (hip_pos is data_end) then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 45 then
            set rd_handled to yes
            if data_start + 3 > data_end then
                set rd_ok to no
            else
                set ipseckey_gateway_type to wire[data_start + 1]
                set ipseckey_algorithm to wire[data_start + 2]
                set ipseckey_pos to data_start + 3
                if ipseckey_algorithm > 2 then
                    set rd_ok to no
                end
                if rd_ok and ipseckey_gateway_type is 0 then
                    set ipseckey_pos to ipseckey_pos
                end
                if rd_ok and ipseckey_gateway_type is 1 then
                    if ipseckey_pos + 4 > data_end then
                        set rd_ok to no
                    else
                        set ipseckey_pos to ipseckey_pos + 4
                    end
                end
                if rd_ok and ipseckey_gateway_type is 2 then
                    if ipseckey_pos + 16 > data_end then
                        set rd_ok to no
                    else
                        set ipseckey_pos to ipseckey_pos + 16
                    end
                end
                if rd_ok and ipseckey_gateway_type is 3 then
                    set parsed to parse_uncompressed_rdata_name(wire, ipseckey_pos, data_end, rd_ctx)
                    if parsed is nothing then
                        set rd_ok to no
                    else
                        set rd_ctx to parsed.ctx
                        set rd_names to push(rd_names, parsed.name)
                        set ipseckey_pos to parsed.next_offset
                    end
                end
                if rd_ok and not (ipseckey_gateway_type is 0) and not (ipseckey_gateway_type is 1) and not (ipseckey_gateway_type is 2) and not (ipseckey_gateway_type is 3) then
                    set rd_ok to no
                end
                if rd_ok then
                    if ipseckey_algorithm is 0 then
                        if not (ipseckey_pos is data_end) then
                            set rd_ok to no
                        end
                    else
                        if ipseckey_pos >= data_end then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 260 then
            set rd_handled to yes
            if data_start + 2 > data_end then
                set rd_ok to no
            else
                set amt_flags to wire[data_start + 1]
                set amt_relay_type to amt_flags % 128
                if amt_flags >= 128 and not (amt_relay_type is 0) then
                    set rd_ok to no
                end
                set amt_pos to data_start + 2
                if rd_ok then
                    if amt_relay_type is 0 then
                        set amt_pos to amt_pos
                    else
                        if amt_relay_type is 1 then
                            set amt_pos to amt_pos + 4
                        else
                            if amt_relay_type is 2 then
                                set amt_pos to amt_pos + 16
                            else
                                if amt_relay_type is 3 then
                                    set parsed to parse_uncompressed_rdata_name(wire, amt_pos, data_end, rd_ctx)
                                    if parsed is nothing then
                                        set rd_ok to no
                                    else
                                        set rd_ctx to parsed.ctx
                                        set rd_names to push(rd_names, parsed.name)
                                        set amt_pos to parsed.next_offset
                                    end
                                else
                                    set rd_ok to no
                                end
                            end
                        end
                    end
                    if rd_ok and not (amt_pos is data_end) then
                        set rd_ok to no
                    end
                end
            end
        end
        if rd_ok and record_type is 1 then
            set rd_handled to yes
            if not (data_end - data_start is 4) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 28 then
            set rd_handled to yes
            if not (data_end - data_start is 16) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 11 then
            set rd_handled to yes
            if not validate_wks_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 13 then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 2, 2) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [16, 56, 99, 258, 261]) then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 1, -1) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 19 then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 1, 1) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 20 then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 1, 2) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 27 then
            set rd_handled to yes
            if not validate_character_string_sequence(wire, data_start, data_end, 3, 3) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 41 then
            set rd_handled to yes
            // RFC 6891: OPT is root-owned, additional-section-only, carries a
            // sane UDP payload size in CLASS, version 0, reserved Z bits zero,
            // and only the DO bit may be set in the low 16 TTL bits.
            if not (record_section is 2) then
                set rd_ok to no
            end
            if not is_list(owner_labels) or not (length(owner_labels) is 0) then
                set rd_ok to no
            end
            if record_class < 512 then
                set rd_ok to no
            end
            if record_ttl is nothing then
                set rd_ok to no
            else
                if not ((floor(record_ttl / 65536) % 256) is 0) then
                    set rd_ok to no
                end
                if not ((floor(record_ttl) % 32768) is 0) then
                    set rd_ok to no
                end
            end
            if rd_ok and not validate_opt_options(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 42 then
            set rd_handled to yes
            if not validate_apl_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [25, 48, 57, 60]) then
            set rd_handled to yes
            if not validate_dnssec_key_rdata(wire, data_start, data_end, record_type) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [43, 59, 32768, 32769]) then
            set rd_handled to yes
            if not validate_ds_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 44 then
            set rd_handled to yes
            if not validate_sshfp_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [52, 53]) then
            set rd_handled to yes
            if not validate_tlsa_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 50 then
            set rd_handled to yes
            if not validate_nsec3_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 51 then
            set rd_handled to yes
            if not validate_nsec3param_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 62 then
            set rd_handled to yes
            if data_start + 6 > data_end then
                set rd_ok to no
            else
                // RFC 7477 CSYNC RDATA: 32-bit SOA serial, 16-bit flags, then
                // the type bitmap. Only the immediate bit 0 is defined; bits
                // 1-15 are reserved and must be zero.
                if not (wire[data_start + 4] is 0) then
                    set rd_ok to no
                else
                    if wire[data_start + 5] > 1 then
                        set rd_ok to no
                    else
                        if not validate_nsec_bitmap(wire, data_start + 6, data_end) then
                            set rd_ok to no
                        end
                    end
                end
            end
        end
        if rd_ok and record_type is 63 then
            set rd_handled to yes
            if not validate_zonemd_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 37 then
            set rd_handled to yes
            if not validate_cert_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 29 then
            set rd_handled to yes
            if not validate_loc_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 49 then
            set rd_handled to yes
            if not validate_dhcid_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 61 then
            set rd_handled to yes
            if data_end - data_start < 1 then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 256 then
            set rd_handled to yes
            if data_end - data_start < 5 then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 257 then
            set rd_handled to yes
            if not validate_caa_rdata(wire, data_start, data_end) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_is(record_type, [104, 106]) then
            set rd_handled to yes
            if not (data_end - data_start is 10) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 105 then
            set rd_handled to yes
            if not (data_end - data_start is 6) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 108 then
            set rd_handled to yes
            if not (data_end - data_start is 6) then
                set rd_ok to no
            end
        end
        if rd_ok and record_type is 109 then
            set rd_handled to yes
            if not (data_end - data_start is 8) then
                set rd_ok to no
            end
        end
        if rd_ok and rdata_type_requires_validation(record_type) and not rd_handled then
            set rd_ok to no
        end
        if not rd_ok then
            give back nothing
        end
        give back {ok: yes, names: rd_names, ctx: rd_ctx}
    end

    to section_counts_exceed_wire_feasibility(wire_length, qd, an, ns, ar)
        // Section counts are bounded by the wire and decode work/boundary
        // budgets, not an artificial 1024-record total: RFC 1035 allows up to
        // 65535 entries per section. Preserve the explicit name-count fast
        // fail policy for declarations that cannot possibly fit in the wire.
        set total_entries to qd + an + ns + ar
        if total_entries <= DNS_MAX_NAME_COUNT then
            give back no
        end
        set minimum_wire to 12 + qd * 5 + (an + ns + ar) * 11
        give back wire_length < minimum_wire
    end

    to scan_dns_sections_checked(wire, ctx, allow_trailing)
        set scan_ctx to ctx
        set qd to read_u16(wire, 4)
        set an to read_u16(wire, 6)
        set ns to read_u16(wire, 8)
        set ar to read_u16(wire, 10)
        if qd is nothing or an is nothing or ns is nothing or ar is nothing then
            give back nothing
        end
        if section_counts_exceed_wire_feasibility(length(wire), qd, an, ns, ar) then
            note_decode_budget_limit("name_count")
            give back nothing
        end
        set scan_pos to 12
        set question_index to 0
        while question_index < qd
            if scan_pos < 0 or scan_pos >= length(wire) then
                give back nothing
            end
            set question_result to decode_name_ctx_canonical_unchecked(wire, scan_pos, scan_ctx)
            set scan_ctx to question_result.ctx
            if not question_result.ok then
                give back nothing
            end
            set scan_pos to question_result.next_offset
            if scan_pos < 0 or scan_pos + 4 > length(wire) then
                give back nothing
            end
            set scan_pos to scan_pos + 4
            set question_index to question_index + 1
        end
        set section_counts to [an, ns, ar]
        set scan_section_index to 0
        set scan_opt_count to 0
        set scan_tsig_seen to no
        while scan_section_index < 3
            set section_count to section_counts[scan_section_index]
            set record_index to 0
            while record_index < section_count
                if scan_pos < 0 or scan_pos >= length(wire) then
                    give back nothing
                end
                set record_result to decode_name_ctx_canonical_unchecked(wire, scan_pos, scan_ctx)
                set scan_ctx to record_result.ctx
                if not record_result.ok then
                    give back nothing
                end
                set scan_pos to record_result.next_offset
                if scan_pos < 0 or scan_pos + 10 > length(wire) then
                    give back nothing
                end
                set rdlength to read_u16(wire, scan_pos + 8)
                if rdlength is nothing then
                    give back nothing
                end
                set data_end to scan_pos + 10 + rdlength
                if data_end > length(wire) then
                    give back nothing
                end
                set rdata_type to read_u16(wire, scan_pos)
                set rdata_class to read_u16(wire, scan_pos + 2)
                set rdata_ttl to read_u32(wire, scan_pos + 4)
                if rdata_type is nothing or rdata_class is nothing or rdata_ttl is nothing then
                    give back nothing
                end
                if rdata_type is 41 then
                    set scan_opt_count to scan_opt_count + 1
                    if scan_opt_count > 1 then
                        give back nothing
                    end
                end
                set scanned_rdata to parse_rdata_for_type(wire, rdata_class, rdata_type, scan_pos + 10, data_end, scan_ctx, record_result.labels, rdata_ttl, scan_section_index)
                if scanned_rdata is nothing then
                    give back nothing
                end
                set scan_ctx to scanned_rdata.ctx
                set scan_pos to data_end
                set record_index to record_index + 1
            end
            set scan_section_index to scan_section_index + 1
        end
        if scan_pos is length(wire) then
            give back context_register(scan_ctx, scan_pos)
        end
        if allow_trailing then
            give back scan_ctx
        end
        give back nothing
    end

    // Cached decode-context builders live after scan_dns_sections_checked and
    // parse_rdata_for_type so their lexical scope contains every scan helper;
    // this keeps direct calls to build_decode_context safe for every mode.
    to decode_cache_key(canonical, high_flag, canonical_mode, allow_trailing)
        // Key on canonical bytes + effective shaping flags as a compact digest.
        // Hash the canonical byte list directly to avoid per-byte string
        // amplification. Name-mode scans always start at offset 0 and consume
        // the full wire, so offset class and trailing policy do not shape their
        // context and must not split cache entries.
        set dck_high_part to "na"
        set dck_trail_part to "na"
        if canonical_mode is "name" then
            set dck_high_part to "single"
        else
            if high_flag then
                set dck_high_part to "high"
            else
                set dck_high_part to "low"
            end
        end
        if allow_trailing then
            set dck_trail_part to "trail"
        else
            set dck_trail_part to "strict"
        end
        give back canonical_mode + "|" + dck_high_part + "|" + dck_trail_part + "|" + to_text(length(canonical)) + "|" + hash.sha256(canonical)
    end

    to build_decode_context_miss(canonical, high_flag, canonical_mode, allow_trailing)
        if canonical_mode is "auto" then
            give back build_auto_context(canonical, high_flag, allow_trailing)
        end
        if canonical_mode is "header" then
            if length(canonical) < 12 or not high_flag then
                give back nothing
            end
            set bdcm_header_base to new_decode_context(canonical, 12)
            if bdcm_header_base is nothing then
                give back nothing
            end
            // Strict context builders fail closed when the section scan does not
            // consume the full wire; callers must opt in explicitly to tolerate
            // trailing bytes.
            set bdcm_header_scanned to scan_dns_sections_checked(canonical, bdcm_header_base, allow_trailing)
            if bdcm_header_scanned is nothing then
                give back nothing
            end
            give back context_reset_budgets(bdcm_header_scanned)
        end
        if canonical_mode is "name" then
            set bdcm_raw_base to new_decode_context(canonical, 0)
            if bdcm_raw_base is nothing then
                give back nothing
            end
            set bdcm_raw_scanned to scan_name_sequence_checked_with_trailing(canonical, 0, bdcm_raw_base, allow_trailing)
            if bdcm_raw_scanned is nothing then
                give back nothing
            end
            give back context_reset_budgets(bdcm_raw_scanned)
        end
        give back nothing
    end

    to build_decode_context_canonical(canonical, high_start, canonical_mode, allow_trailing)
        set bdcc_high_flag to no
        if high_start then
            set bdcc_high_flag to yes
        end
        set bdcc_allow_trailing to no
        if allow_trailing then
            set bdcc_allow_trailing to yes
        end
        set bdcc_cache_key to decode_cache_key(canonical, bdcc_high_flag, canonical_mode, bdcc_allow_trailing)
        set bdcc_lookup_fn to _NDP_DECODE_CACHE.get
        set bdcc_cached_lookup to bdcc_lookup_fn(bdcc_cache_key)
        if bdcc_cached_lookup.hit then
            // The key binds canonical length and SHA-256 wire digest, and the
            // cache hit path fully revalidates the sealed trie and seal.
            give back bdcc_cached_lookup.value
        end
        set bdcc_built_context to build_decode_context_miss(canonical, bdcc_high_flag, canonical_mode, bdcc_allow_trailing)
        if bdcc_built_context is not nothing then
            set bdcc_put_fn to _NDP_DECODE_CACHE.put
            set bdcc_ignored to bdcc_put_fn(bdcc_cache_key, bdcc_built_context)
        end
        give back bdcc_built_context
    end

    to build_decode_context(wire, high_start, mode, allow_trailing)
        set bdc_canonical to canonical_wire(wire)
        if bdc_canonical is nothing then
            give back nothing
        end
        set bdc_canonical_mode to normalize_mode(mode)
        if bdc_canonical_mode is "invalid" then
            give back nothing
        end
        give back build_decode_context_canonical(bdc_canonical, high_start, bdc_canonical_mode, allow_trailing)
    end

    to select_decode_context(wire, start, canonical_mode, allow_trailing)
        if canonical_mode is "invalid" then
            give back nothing
        end
        set sdc_high_start to no
        if start >= 12 then
            set sdc_high_start to yes
        end
        // Auto mode at header-shaped offsets fails closed when the header/section
        // scan fails: raw fallback requires explicit "name"/"raw" mode.
        give back build_decode_context_canonical(wire, sdc_high_start, canonical_mode, allow_trailing)
    end

    to build_auto_context(wire, high_start, allow_trailing)
        if length(wire) >= 12 and high_start then
            set bac_header_base to new_decode_context(wire, 12)
            if bac_header_base is nothing then
                give back nothing
            end
            set bac_header_scanned to scan_dns_sections_checked(wire, bac_header_base, allow_trailing)
            if not (bac_header_scanned is nothing) then
                give back context_reset_budgets(bac_header_scanned)
            end
            give back nothing
        end
        if high_start then
            give back nothing
        end
        set bac_raw_base to new_decode_context(wire, 0)
        if bac_raw_base is nothing then
            give back nothing
        end
        set bac_raw_scanned to scan_name_sequence_checked_with_trailing(wire, 0, bac_raw_base, allow_trailing)
        if bac_raw_scanned is nothing then
            give back nothing
        end
        give back context_reset_budgets(bac_raw_scanned)
    end

    to name_from_labels(labels)
        if not is_list(labels) then
            give back nothing
        end
        set safe_labels to []
        set used_wire to 1
        set label_index to 0
        for each label in labels
            if not is_list(label) then
                give back nothing
            end
            set raw_label to canonical_wire(label)
            if raw_label is nothing then
                give back nothing
            end
            if not wire_label_bytes_are_valid(raw_label) then
                give back nothing
            end
            if length(raw_label) is 1 and raw_label[0] is 42 and label_index > 0 then
                give back nothing
            end
            set used_wire to used_wire + length(raw_label) + 1
            if used_wire > 255 then
                give back nothing
            end
            set safe_labels to push(safe_labels, raw_label)
            set label_index to label_index + 1
        end
        give back name_text_from_labels(safe_labels)
    end

    to decode_qname_result(wire, start, mode, allow_trailing)
        set canonical to canonical_wire(wire)
        if canonical is nothing then
            give back nothing
        end
        set canonical_mode to normalize_mode(mode)
        if canonical_mode is "invalid" then
            give back nothing
        end
        if start is nothing then
            set start to 0
        end
        if not is_finite_number(start) then
            give back nothing
        end
        if not (floor(start) is start) then
            give back nothing
        end
        set allow_trailing_flag to no
        if allow_trailing is yes then
            set allow_trailing_flag to yes
        else
            if not (allow_trailing is no or allow_trailing is nothing) then
                give back nothing
            end
        end
        set start_offset to 0
        if not (start is 0) then
            set start_offset to floor(start)
        end
        if start_offset < 0 or start_offset >= length(canonical) then
            give back nothing
        end
        set ctx to select_decode_context(canonical, start_offset, canonical_mode, allow_trailing_flag)
        if ctx is nothing then
            give back nothing
        end
        if not ctx.strict or not context_is_boundary(ctx, start_offset) then
            give back nothing
        end
        set result to decode_name_ctx_canonical_unchecked(canonical, start_offset, ctx)
        if not result.ok then
            give back nothing
        end
        set result_name to name_text_from_labels(result.labels)
        if result_name is nothing then
            give back nothing
        end
        give back {ok: yes, name: result_name, labels: result.labels, next_offset: result.next_offset}
    end

    to decode_qname(wire, start, mode, allow_trailing)
        set result to decode_qname_result(wire, start, mode, allow_trailing)
        if result is nothing then
            give back nothing
        end
        give back result.name
    end

    to decode_qname_sequence(wire, start, count, mode, allow_trailing)
        set canonical to canonical_wire(wire)
        if canonical is nothing then
            give back nothing
        end
        set canonical_mode to normalize_mode(mode)
        if canonical_mode is "invalid" then
            give back nothing
        end
        set allow_trailing_flag to no
        if allow_trailing is yes then
            set allow_trailing_flag to yes
        else
            if not (allow_trailing is no or allow_trailing is nothing) then
                give back nothing
            end
        end
        if start is nothing then
            set start to 0
        end
        if not is_finite_number(start) then
            give back nothing
        end
        if not (floor(start) is start) then
            give back nothing
        end
        set offset to 0
        if not (start is 0) then
            set offset to floor(start)
        end
        if offset < 0 then
            give back nothing
        end
        if not is_finite_number(count) then
            give back nothing
        end
        if not (floor(count) is count) then
            give back nothing
        end
        set total_count to floor(count)
        if total_count < 0 then
            give back nothing
        end
        if total_count > DNS_MAX_NAME_COUNT then
            note_decode_budget_limit("name_count")
            give back nothing
        end
        if total_count is 0 then
            if offset > length(canonical) then
                give back nothing
            end
            if canonical_mode is "header" then
                if length(canonical) < 12 or offset < 12 then
                    give back nothing
                end
            end
            set zero_ctx to select_decode_context(canonical, offset, canonical_mode, allow_trailing_flag)
            if zero_ctx is nothing then
                give back nothing
            end
            if not zero_ctx.strict or not context_is_boundary(zero_ctx, offset) then
                give back nothing
            end
            give back {ok: yes, names: [], next_offset: offset}
        end
        if offset >= length(canonical) then
            give back nothing
        end
        set names to []
        set sequence_index to 0
        set sequence_start to offset
        set seq_ctx to select_decode_context(canonical, offset, canonical_mode, allow_trailing_flag)
        if seq_ctx is nothing then
            give back nothing
        end
        if not seq_ctx.strict or not context_is_boundary(seq_ctx, offset) then
            give back nothing
        end
        while sequence_index < total_count
            if not seq_ctx.strict or not context_is_boundary(seq_ctx, offset) then
                give back nothing
            end
            set result to decode_name_ctx_canonical_unchecked(canonical, offset, seq_ctx)
            if not result.ok then
                give back nothing
            end
            set seq_ctx to result.ctx
            set sequence_name to name_text_from_labels(result.labels)
            if sequence_name is nothing then
                give back nothing
            end
            set names to push(names, sequence_name)
            set offset to result.next_offset
            set sequence_index to sequence_index + 1
        end
        // Strict raw/name sequence decoding must consume the complete canonical
        // wire when a positive count is requested; otherwise extra names or
        // trailing bytes would be silently ignored. Header-mode sequence calls
        // remain bounded lookups inside an already fully validated packet scan.
        set sequence_is_raw to canonical_mode is "name"
        if canonical_mode is "auto" and sequence_start < 12 then
            set sequence_is_raw to yes
        end
        if not allow_trailing_flag and sequence_is_raw and total_count > 0 then
            if not (offset is length(canonical)) then
                give back nothing
            end
        end
        give back {ok: yes, names: names, next_offset: offset}
    end

    to type_name_for(number)
        set number to floor(number)
        if number is 0 then
            give back "TYPE0"
        end
        if number is 1 then
            give back "A"
        end
        if number is 2 then
            give back "NS"
        end
        if number is 3 then
            give back "MD"
        end
        if number is 4 then
            give back "MF"
        end
        if number is 5 then
            give back "CNAME"
        end
        if number is 6 then
            give back "SOA"
        end
        if number is 7 then
            give back "MB"
        end
        if number is 8 then
            give back "MG"
        end
        if number is 9 then
            give back "MR"
        end
        if number is 10 then
            give back "NULL"
        end
        if number is 11 then
            give back "WKS"
        end
        if number is 12 then
            give back "PTR"
        end
        if number is 13 then
            give back "HINFO"
        end
        if number is 14 then
            give back "MINFO"
        end
        if number is 15 then
            give back "MX"
        end
        if number is 16 then
            give back "TXT"
        end
        if number is 17 then
            give back "RP"
        end
        if number is 18 then
            give back "AFSDB"
        end
        if number is 19 then
            give back "X25"
        end
        if number is 20 then
            give back "ISDN"
        end
        if number is 21 then
            give back "RT"
        end
        if number is 22 then
            give back "NSAP"
        end
        if number is 23 then
            give back "NSAP-PTR"
        end
        if number is 24 then
            give back "SIG"
        end
        if number is 25 then
            give back "KEY"
        end
        if number is 26 then
            give back "PX"
        end
        if number is 27 then
            give back "GPOS"
        end
        if number is 28 then
            give back "AAAA"
        end
        if number is 29 then
            give back "LOC"
        end
        if number is 30 then
            give back "NXT"
        end
        if number is 31 then
            give back "EID"
        end
        if number is 32 then
            give back "NIMLOC"
        end
        if number is 33 then
            give back "SRV"
        end
        if number is 34 then
            give back "ATMA"
        end
        if number is 35 then
            give back "NAPTR"
        end
        if number is 36 then
            give back "KX"
        end
        if number is 37 then
            give back "CERT"
        end
        if number is 38 then
            give back "A6"
        end
        if number is 39 then
            give back "DNAME"
        end
        if number is 40 then
            give back "SINK"
        end
        if number is 41 then
            give back "OPT"
        end
        if number is 42 then
            give back "APL"
        end
        if number is 43 then
            give back "DS"
        end
        if number is 44 then
            give back "SSHFP"
        end
        if number is 45 then
            give back "IPSECKEY"
        end
        if number is 46 then
            give back "RRSIG"
        end
        if number is 47 then
            give back "NSEC"
        end
        if number is 48 then
            give back "DNSKEY"
        end
        if number is 49 then
            give back "DHCID"
        end
        if number is 50 then
            give back "NSEC3"
        end
        if number is 51 then
            give back "NSEC3PARAM"
        end
        if number is 52 then
            give back "TLSA"
        end
        if number is 53 then
            give back "SMIMEA"
        end
        if number is 55 then
            give back "HIP"
        end
        if number is 56 then
            give back "NINFO"
        end
        if number is 57 then
            give back "RKEY"
        end
        if number is 58 then
            give back "TALINK"
        end
        if number is 59 then
            give back "CDS"
        end
        if number is 60 then
            give back "CDNSKEY"
        end
        if number is 61 then
            give back "OPENPGPKEY"
        end
        if number is 62 then
            give back "CSYNC"
        end
        if number is 63 then
            give back "ZONEMD"
        end
        if number is 64 then
            give back "SVCB"
        end
        if number is 65 then
            give back "HTTPS"
        end
        if number is 66 then
            give back "DSYNC"
        end
        if number is 99 then
            give back "SPF"
        end
        if number is 100 then
            give back "UINFO"
        end
        if number is 101 then
            give back "UID"
        end
        if number is 102 then
            give back "GID"
        end
        if number is 103 then
            give back "UNSPEC"
        end
        if number is 104 then
            give back "NID"
        end
        if number is 105 then
            give back "L32"
        end
        if number is 106 then
            give back "L64"
        end
        if number is 107 then
            give back "LP"
        end
        if number is 108 then
            give back "EUI48"
        end
        if number is 109 then
            give back "EUI64"
        end
        if number is 249 then
            give back "TKEY"
        end
        if number is 250 then
            give back "TSIG"
        end
        if number is 251 then
            give back "IXFR"
        end
        if number is 252 then
            give back "AXFR"
        end
        if number is 253 then
            give back "MAILB"
        end
        if number is 254 then
            give back "MAILA"
        end
        if number is 255 then
            give back "ANY"
        end
        if number is 256 then
            give back "URI"
        end
        if number is 257 then
            give back "CAA"
        end
        if number is 258 then
            give back "AVC"
        end
        if number is 259 then
            give back "DOA"
        end
        if number is 260 then
            give back "AMTRELAY"
        end
        if number is 261 then
            give back "RESINFO"
        end
        if number is 262 then
            give back "WALLET"
        end
        if number is 263 then
            give back "CLA"
        end
        if number is 264 then
            give back "IPN"
        end
        if number is 32768 then
            give back "TA"
        end
        if number is 32769 then
            give back "DLV"
        end
        give back "TYPE" + to_text(number)
    end

    to is_known_type_name(name)
        set known_names to ["A", "NS", "MD", "MF", "CNAME", "SOA", "MB", "MG", "MR", "NULL", "WKS", "PTR", "HINFO", "MINFO", "MX", "TXT", "RP", "AFSDB", "X25", "ISDN", "RT", "NSAP", "NSAP-PTR", "SIG", "KEY", "PX", "GPOS", "AAAA", "LOC", "NXT", "EID", "NIMLOC", "SRV", "ATMA", "NAPTR", "KX", "CERT", "A6", "DNAME", "SINK", "OPT", "APL", "DS", "SSHFP", "IPSECKEY", "RRSIG", "NSEC", "DNSKEY", "DHCID", "NSEC3", "NSEC3PARAM", "TLSA", "SMIMEA", "HIP", "NINFO", "RKEY", "TALINK", "CDS", "CDNSKEY", "OPENPGPKEY", "CSYNC", "ZONEMD", "SVCB", "HTTPS", "DSYNC", "SPF", "UINFO", "UID", "GID", "UNSPEC", "NID", "L32", "L64", "LP", "EUI48", "EUI64", "TKEY", "TSIG", "IXFR", "AXFR", "MAILB", "MAILA", "ANY", "URI", "CAA", "AVC", "DOA", "AMTRELAY", "RESINFO", "WALLET", "CLA", "IPN", "TA", "DLV"]
        for each known in known_names
            if name is known then
                give back yes
            end
        end
        give back no
    end

    to is_type_name_byte(value)
        if is_upper_byte(value) then
            give back yes
        end
        if is_lower_byte(value) then
            give back yes
        end
        if is_digit_byte(value) then
            give back yes
        end
        if value is 45 then
            give back yes
        end
        give back no
    end

    to type_name_for_text(name)
        if not is_text(name) then
            give back ""
        end
        if length(name) > 36 then
            give back ""
        end
        set raw_name_bytes to safe_text_to_bytes(name)
        if raw_name_bytes is nothing then
            give back ""
        end
        if length(raw_name_bytes) > 36 then
            give back ""
        end
        for each raw_byte in raw_name_bytes
            if not is_type_name_byte(raw_byte) then
                give back ""
            end
        end
        set upper to uppercase(name)
        if length(upper) > 36 then
            give back ""
        end
        if is_known_type_name(upper) then
            give back upper
        end
        if starts_with(upper, "TYPE") then
            set suffix to text.slice(upper, 4, length(upper) - 4)
            if length(suffix) < 1 then
                give back ""
            end
            set suffix_bytes to safe_text_to_bytes(suffix)
            if suffix_bytes is nothing then
                give back ""
            end
            if length(suffix_bytes) > 32 then
                give back ""
            end
            set parsed_type to 0
            for each digit in suffix_bytes
                if not is_digit_byte(digit) then
                    give back ""
                end
                set parsed_type to parsed_type * 10 + (digit - 48)
                if parsed_type > 65535 then
                    give back ""
                end
            end
            give back "TYPE" + to_text(parsed_type)
        end
        give back ""
    end

    to record_type_name(record_type)
        if is_number(record_type) then
            if not is_finite_number(record_type) then
                give back ""
            end
            if record_type < 0 or record_type > 65535 then
                give back ""
            end
            if not (floor(record_type) is record_type) then
                give back ""
            end
            set normalized_type to 0
            if not (record_type is 0) then
                set normalized_type to floor(record_type)
            end
            give back type_name_for(normalized_type)
        end
        if is_text(record_type) then
            give back type_name_for_text(record_type)
        end
        give back ""
    end


    to flag_on(value)
        if value is 1 then
            give back yes
        end
        if value is yes then
            give back yes
        end
        if value is 0 then
            give back no
        end
        if value is no then
            give back no
        end
        give back nothing
    end

    to small_uint_field(value, modulus)
        if not is_finite_number(value) then
            give back nothing
        end
        if not (floor(value) is value) then
            give back nothing
        end
        if value < 0 then
            give back nothing
        end
        if value >= modulus then
            give back nothing
        end
        if value is 0 then
            give back 0
        end
        give back floor(value)
    end

    to flags_from_record(record)
        if not is_record(record) then
            give back nothing
        end
        set flags to 0
        set qr_flag to flag_on(field_of(record, "qr", 0))
        if qr_flag is nothing then
            give back nothing
        end
        if qr_flag then
            set flags to flags + 32768
        end
        set opcode_value to small_uint_field(field_of(record, "opcode", 0), 16)
        if opcode_value is nothing then
            give back nothing
        end
        set flags to flags + opcode_value * 2048
        set aa_flag to flag_on(field_of(record, "aa", 0))
        if aa_flag is nothing then
            give back nothing
        end
        if aa_flag then
            set flags to flags + 1024
        end
        set tc_flag to flag_on(field_of(record, "tc", 0))
        if tc_flag is nothing then
            give back nothing
        end
        if tc_flag then
            set flags to flags + 512
        end
        set rd_flag to flag_on(field_of(record, "rd", 0))
        if rd_flag is nothing then
            give back nothing
        end
        if rd_flag then
            set flags to flags + 256
        end
        set ra_flag to flag_on(field_of(record, "ra", 0))
        if ra_flag is nothing then
            give back nothing
        end
        if ra_flag then
            set flags to flags + 128
        end
        set z_value to small_uint_field(field_of(record, "z", 0), 8)
        if z_value is nothing then
            give back nothing
        end
        set flags to flags + z_value * 16
        set rcode_value to small_uint_field(field_of(record, "rcode", 0), 16)
        if rcode_value is nothing then
            give back nothing
        end
        set flags to flags + rcode_value
        give back flags
    end

    to to_u16(value)
        if not is_finite_number(value) then
            give back nothing
        end
        if value < 0 or value > 65535 then
            give back nothing
        end
        if not (floor(value) is value) then
            give back nothing
        end
        if value is 0 then
            give back 0
        end
        set normalized to floor(value)
        if normalized is 0 then
            give back 0
        end
        give back normalized
    end

    to header_bytes(id, flags, qdcount, ancount, nscount, arcount)
        set words to [to_u16(id), to_u16(flags), to_u16(qdcount), to_u16(ancount), to_u16(nscount), to_u16(arcount)]
        set output to []
        for each word in words
            if word is nothing then
                give back nothing
            end
            set output to push(output, floor(word / 256))
            set output to push(output, word % 256)
        end
        give back output
    end

    to to_u16_legacy(value)
        give back to_u16(value)
    end

    to build_header(id, flags, qdcount, ancount, nscount, arcount)
        if is_record(id) then
            set header to id
            set header_id to field_any(header, ["id", "transaction_id"], 0)
            if to_u16(header_id) is nothing then
                give back nothing
            end
            set header_flags to 0
            if record_has_field(header, "flags") then
                set raw_flags to field_of(header, "flags", nothing)
                if raw_flags is nothing then
                    give back nothing
                end
                if is_record(raw_flags) then
                    set header_flags to flags_from_record(raw_flags)
                else
                    set header_flags to to_u16(raw_flags)
                end
            else
                set header_flags to flags_from_record(header)
            end
            if header_flags is nothing then
                give back nothing
            end
            set header_qd to field_any(header, ["qdcount", "qd", "questions"], 0)
            set header_an to field_any(header, ["ancount", "an", "answers"], 0)
            set header_ns to field_any(header, ["nscount", "ns", "authority"], 0)
            set header_ar to field_any(header, ["arcount", "ar", "additional"], 0)
            give back header_bytes(header_id, header_flags, header_qd, header_an, header_ns, header_ar)
        end
        if is_record(flags) then
            set flags to flags_from_record(flags)
            if flags is nothing then
                give back nothing
            end
        end
        give back header_bytes(id, flags, qdcount, ancount, nscount, arcount)
    end

    to decode_resource_records(wire, start, record_count, ctx, section_index)
        set records to []
        set position to start
        set record_index to 0
        set rec_ctx to ctx
        while record_index < record_count
            if not rec_ctx.strict then
                give back nothing
            end
            if not context_is_boundary(rec_ctx, position) then
                if rec_ctx.boundaries_sealed or not rec_ctx.collect_boundaries then
                    give back nothing
                end
                set rec_ctx to context_register(rec_ctx, position)
                if rec_ctx is nothing or rec_ctx.work < 0 then
                    give back nothing
                end
                if not context_is_boundary(rec_ctx, position) then
                    give back nothing
                end
            end
            set name_result to decode_name_ctx_canonical_unchecked(wire, position, rec_ctx)
            if not name_result.ok then
                give back nothing
            end
            set rec_ctx to name_result.ctx
            set position to name_result.next_offset
            if position < 0 or position + 10 > length(wire) then
                give back nothing
            end
            set record_type to read_u16(wire, position)
            set record_class to read_u16(wire, position + 2)
            set record_ttl to read_u32(wire, position + 4)
            set record_rdlength to read_u16(wire, position + 8)
            if record_type is nothing or record_class is nothing or record_ttl is nothing or record_rdlength is nothing then
                give back nothing
            end
            set data_start to position + 10
            if data_start + record_rdlength > length(wire) then
                give back nothing
            end
            set record_rdata to slice_bytes(wire, data_start, record_rdlength)
            set parsed_rdata to parse_rdata_for_type(wire, record_class, record_type, data_start, data_start + record_rdlength, rec_ctx, name_result.labels, record_ttl, section_index)
            if parsed_rdata is nothing then
                give back nothing
            end
            set rec_ctx to parsed_rdata.ctx
            set record_rdata_name to nothing
            if length(parsed_rdata.names) > 0 then
                set record_rdata_name to parsed_rdata.names[0]
            end
            set record_name to name_text_from_labels(name_result.labels)
            if record_name is nothing then
                give back nothing
            end
            set records to push(records, {
                name: record_name,
                labels: name_result.labels,
                type: record_type,
                record_type: record_type,
                type_name: record_type_name(record_type),
                class: record_class,
                record_class: record_class,
                ttl: record_ttl,
                rdlength: record_rdlength,
                rdata: record_rdata,
                rdata_name: record_rdata_name,
                rdata_names: parsed_rdata.names
            })
            set position to data_start + record_rdlength
            set record_index to record_index + 1
        end
        give back {ok: yes, records: records, next_offset: position, ctx: rec_ctx}
    end

    to record_start_is_packet_boundary(wire, ctx, wanted)
        if not context_is_valid(ctx) then
            give back nothing
        end
        if not valid_offset_value(wanted, length(wire)) then
            give back nothing
        end
        set rsip_qd to read_u16(wire, 4)
        set rsip_an to read_u16(wire, 6)
        set rsip_ns to read_u16(wire, 8)
        set rsip_ar to read_u16(wire, 10)
        if rsip_qd is nothing or rsip_an is nothing or rsip_ns is nothing or rsip_ar is nothing then
            give back nothing
        end
        if section_counts_exceed_wire_feasibility(length(wire), rsip_qd, rsip_an, rsip_ns, rsip_ar) then
            note_decode_budget_limit("name_count")
            give back nothing
        end
        set rsip_ctx to ctx
        set rsip_pos to 12
        set rsip_idx to 0
        while rsip_idx < rsip_qd
            if rsip_pos < 0 or rsip_pos >= length(wire) then
                give back nothing
            end
            set rsip_qname to decode_name_ctx_canonical_unchecked(wire, rsip_pos, rsip_ctx)
            if not rsip_qname.ok then
                give back nothing
            end
            set rsip_ctx to rsip_qname.ctx
            if rsip_ctx.work < 0 or rsip_ctx.expanded < 0 then
                give back nothing
            end
            set rsip_pos to rsip_qname.next_offset
            if rsip_pos < 0 or rsip_pos + 4 > length(wire) then
                give back nothing
            end
            set rsip_pos to rsip_pos + 4
            set rsip_idx to rsip_idx + 1
        end
        set rsip_sections to [rsip_an, rsip_ns, rsip_ar]
        set rsip_section_index to 0
        while rsip_section_index < 3
            set rsip_count to rsip_sections[rsip_section_index]
            set rsip_idx to 0
            while rsip_idx < rsip_count
                if rsip_pos < 0 or rsip_pos >= length(wire) then
                    give back nothing
                end
                if rsip_pos is wanted then
                    give back {ok: yes, ctx: rsip_ctx, section: rsip_section_index}
                end
                set rsip_owner to decode_name_ctx_canonical_unchecked(wire, rsip_pos, rsip_ctx)
                if not rsip_owner.ok then
                    give back nothing
                end
                set rsip_ctx to rsip_owner.ctx
                if rsip_ctx.work < 0 or rsip_ctx.expanded < 0 then
                    give back nothing
                end
                set rsip_pos to rsip_owner.next_offset
                if rsip_pos < 0 or rsip_pos + 10 > length(wire) then
                    give back nothing
                end
                set rsip_rdlength to read_u16(wire, rsip_pos + 8)
                set rsip_rtype to read_u16(wire, rsip_pos)
                set rsip_rclass to read_u16(wire, rsip_pos + 2)
                set rsip_ttl to read_u32(wire, rsip_pos + 4)
                if rsip_rdlength is nothing or rsip_rtype is nothing or rsip_rclass is nothing or rsip_ttl is nothing then
                    give back nothing
                end
                set rsip_data_start to rsip_pos + 10
                set rsip_data_end to rsip_data_start + rsip_rdlength
                if rsip_data_end > length(wire) then
                    give back nothing
                end
                set rsip_rdata to parse_rdata_for_type(wire, rsip_rclass, rsip_rtype, rsip_data_start, rsip_data_end, rsip_ctx, rsip_owner.labels, rsip_ttl, rsip_section_index)
                if rsip_rdata is nothing then
                    give back nothing
                end
                set rsip_ctx to rsip_rdata.ctx
                if rsip_ctx.work < 0 or rsip_ctx.expanded < 0 then
                    give back nothing
                end
                set rsip_pos to rsip_data_end
                set rsip_idx to rsip_idx + 1
            end
            set rsip_section_index to rsip_section_index + 1
        end
        give back nothing
    end

    to decode_resource_records_at(wire, start, record_count)
        set drra_canonical to canonical_wire(wire)
        if drra_canonical is nothing then
            give back nothing
        end
        if start is nothing then
            set start to 0
        end
        if not valid_offset_value(start, length(drra_canonical)) then
            give back nothing
        end
        if not is_finite_number(record_count) then
            give back nothing
        end
        if not (floor(record_count) is record_count) then
            give back nothing
        end
        set drra_count to floor(record_count)
        if drra_count < 0 or drra_count > DNS_MAX_NAME_COUNT then
            note_decode_budget_limit("name_count")
            give back nothing
        end
        set drra_offset to 0
        if not (start is 0) then
            set drra_offset to floor(start)
        end
        // Require a full validated header/section scan and only allow starts at
        // real resource-record boundaries from that scan. This rejects forged
        // interior or EOF starts, including zero-count queries. The scan,
        // boundary verification, and final record decode all share one budget.
        if drra_offset >= length(drra_canonical) then
            give back nothing
        end
        if length(drra_canonical) < 12 then
            give back nothing
        end
        set drra_base_ctx to new_decode_context(drra_canonical, 12)
        if drra_base_ctx is nothing then
            give back nothing
        end
        set drra_scanned_ctx to scan_dns_sections_checked(drra_canonical, drra_base_ctx, no)
        if drra_scanned_ctx is nothing then
            give back nothing
        end
        set drra_sealed_ctx to context_seal_preserving_budgets(drra_scanned_ctx)
        if drra_sealed_ctx is nothing then
            give back nothing
        end
        if not drra_sealed_ctx.strict or not drra_sealed_ctx.boundaries_sealed or drra_sealed_ctx.collect_boundaries then
            give back nothing
        end
        if not context_is_boundary(drra_sealed_ctx, drra_offset) then
            give back nothing
        end
        // Boundary verification re-walks the packet structure; give it a fresh
        // sealed budget so near-limit packets accepted by the section scan are
        // not asymmetrically rejected just because validation scanned twice.
        set drra_verify_ctx to context_reset_budgets(drra_sealed_ctx)
        if drra_verify_ctx is nothing then
            give back nothing
        end
        set drra_boundary_check to record_start_is_packet_boundary(drra_canonical, drra_verify_ctx, drra_offset)
        if drra_boundary_check is nothing then
            give back nothing
        end
        if drra_boundary_check.ctx.work < 0 or drra_boundary_check.ctx.expanded < 0 then
            give back nothing
        end
        // The final record decode likewise gets its own bounded sealed budget,
        // independent of how much work boundary discovery consumed.
        set drra_decode_ctx to context_reset_budgets(drra_boundary_check.ctx)
        if drra_decode_ctx is nothing then
            give back nothing
        end
        set drra_result to decode_resource_records(drra_canonical, drra_offset, drra_count, drra_decode_ctx, drra_boundary_check.section)
        if drra_result is nothing then
            give back nothing
        end
        // Never expose the internal decode context through the public API.
        give back {ok: yes, records: drra_result.records, next_offset: drra_result.next_offset}
    end

    to decode_query_sections(wire, allow_trailing)
        set canonical to canonical_wire(wire)
        if canonical is nothing then
            give back nothing
        end
        if length(canonical) < 12 then
            give back nothing
        end
        set qsec_allow_trailing to no
        if allow_trailing is yes then
            set qsec_allow_trailing to yes
        else
            if not (allow_trailing is no or allow_trailing is nothing) then
                give back nothing
            end
        end
        set header_id to read_u16(canonical, 0)
        set header_flags to read_u16(canonical, 2)
        set question_count to read_u16(canonical, 4)
        set answer_count to read_u16(canonical, 6)
        set authority_count to read_u16(canonical, 8)
        set additional_count to read_u16(canonical, 10)
        if header_id is nothing or header_flags is nothing or question_count is nothing or answer_count is nothing or authority_count is nothing or additional_count is nothing then
            give back nothing
        end
        if section_counts_exceed_wire_feasibility(length(canonical), question_count, answer_count, authority_count, additional_count) then
            note_decode_budget_limit("name_count")
            give back nothing
        end
        set q_ctx to build_decode_context_canonical(canonical, yes, "header", qsec_allow_trailing)
        if q_ctx is nothing then
            give back nothing
        end
        if not q_ctx.strict then
            give back nothing
        end
        set position to 12
        set questions to []
        set question_index to 0
        while question_index < question_count
            if not q_ctx.strict or not context_is_boundary(q_ctx, position) then
                give back nothing
            end
            set question_name to decode_name_ctx_canonical_unchecked(canonical, position, q_ctx)
            if not question_name.ok then
                give back nothing
            end
            set q_ctx to question_name.ctx
            set position to question_name.next_offset
            if position < 0 or position + 4 > length(canonical) then
                give back nothing
            end
            set question_type to read_u16(canonical, position)
            set question_class to read_u16(canonical, position + 2)
            if question_type is nothing or question_class is nothing then
                give back nothing
            end
            set position to position + 4
            set question_name_text to name_text_from_labels(question_name.labels)
            if question_name_text is nothing then
                give back nothing
            end
            set questions to push(questions, {
                name: question_name_text,
                labels: question_name.labels,
                type: question_type,
                record_type: question_type,
                type_name: record_type_name(question_type),
                class: question_class,
                record_class: question_class,
                qtype: question_type,
                qclass: question_class
            })
            set question_index to question_index + 1
        end
        set answer_section to decode_resource_records(canonical, position, answer_count, q_ctx, 0)
        if answer_section is nothing then
            give back nothing
        end
        set authority_section to decode_resource_records(canonical, answer_section.next_offset, authority_count, answer_section.ctx, 1)
        if authority_section is nothing then
            give back nothing
        end
        set additional_section to decode_resource_records(canonical, authority_section.next_offset, additional_count, authority_section.ctx, 2)
        if additional_section is nothing then
            give back nothing
        end
        if additional_section.next_offset > length(canonical) then
            give back nothing
        end
        if additional_section.next_offset < length(canonical) and not qsec_allow_trailing then
            give back nothing
        end
        give back {
            ok: yes,
            id: header_id,
            flags: header_flags,
            qdcount: question_count,
            ancount: answer_count,
            nscount: authority_count,
            arcount: additional_count,
            questions: questions,
            answers: answer_section.records,
            authority: authority_section.records,
            additional: additional_section.records,
            next_offset: additional_section.next_offset,
            wire: canonical
        }
    end


    // Public export surface: export decode_qname_result, export decode_qname_sequence,
    // export decode_query_sections, export name_from_labels (plus the other public
    // entrypoints listed on the single comma-separated export directive below).
    export encode_qname, decode_qname, decode_qname_result, decode_qname_sequence, decode_query_sections, decode_resource_records_at, name_from_labels, build_header, record_type_name, validate_domain, decode_cache_stats, clear_decode_cache
end
