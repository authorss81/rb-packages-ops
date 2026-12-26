module net_ipv4_cidr
    constant NCID_WHITESPACE to " \t\n\r"
    constant NCID_MAX_RAW_TEXT to 256
    constant NCID_MAX_TEXT to 64
    constant NCID_MAX_PREFIX_TEXT to 64
    constant NCID_MAX_DEPTH to 55
    constant NCID_MAX_WORK to 65536
    constant NCID_MAX_RECORD_FIELDS to 32
    constant NCID_EMBEDDED_FIELD_NAMES to ["prefix", "prefix_len", "prefix_length", "bits", "ip", "address", "octets", "addr", "host", "network", "network_addr", "cidr"]
    constant NCID_MAX_WILDCARD_TEXT to 64
    // Text limits are measured in Redblue Unicode scalar values (code points),
    // because length() and text.slice() operate on characters rather than
    // UTF-8 bytes. Any accepted text is ASCII-only and therefore at most
    // four UTF-8 bytes per character, so the character cap also bounds bytes.
    constant NCID_MAX_MEMO to 512
    constant NCID_MAX_MEMO_BUDGET to 65536
    constant NCID_MAX_COMPARE_LIST to 256
    constant NCID_MAX_COMPARE_DEPTH to 130
    constant NCID_EXHAUSTED to {ncid_exhausted: yes}
    constant NCID_NOT_CANONICAL to {ncid_not_canonical: yes}
    constant NCID_HOST_COUNTS to [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096, 8192, 16384, 32768, 65536, 131072, 262144, 524288, 1048576, 2097152, 4194304, 8388608, 16777216, 33554432, 67108864, 134217728, 268435456, 536870912, 1073741824, 2147483648, 4294967296]
    to ncid_work_spend(work)
        if work is nothing then
            give back no
        end
        if is_record(work) then
            set ncid_ws_spend to work.spend
            if ncid_ws_spend is nothing then
                give back no
            end
            give back ncid_ws_spend()
        end
        give back work()
    end

    to ncid_work_spend_many(work, count)
        set ncid_wsm_index to 0
        while ncid_wsm_index < count
            if not ncid_work_spend(work) then
                give back no
            end
            set ncid_wsm_index to ncid_wsm_index + 1
        end
        give back yes
    end

    to ncid_work_memo_get(work, key)
        if not is_record(work) then
            give back {found: no, exhausted: no, value: nothing}
        end
        set ncid_wmg_fn to work.memo_get
        if ncid_wmg_fn is nothing then
            give back {found: no, exhausted: no, value: nothing}
        end
        give back ncid_wmg_fn(key)
    end

    to ncid_work_memo_put(work, key, value)
        if not is_record(work) then
            give back no
        end
        set ncid_wmp_fn to work.memo_put
        if ncid_wmp_fn is nothing then
            give back no
        end
        give back ncid_wmp_fn(key, value)
    end

    to ncid_exhausted_marker()
        give back NCID_EXHAUSTED
    end

    to ncid_is_exhausted_marker(value)
        if value is NCID_EXHAUSTED then
            give back yes
        end
        give back no
    end

    to ncid_bounded_value_equal(left, right, cache_spend)
        // Bounded structural equality for memo keys. Never calls the runtime's
        // deep container equality on attacker-shaped DAGs; every node and key
        // comparison spends cache budget and over-deep/oversized input falls
        // back to a cache miss, leaving main validation bounded separately.
        if not is_list(left) and not is_record(left) and not is_list(right) and not is_record(right) then
            if is_number(left) and is_number(right) then
                if left == right then
                    give back yes
                end
                give back no
            end
            if left is right then
                give back yes
            end
            give back no
        end
        if not is_list(left) and not is_record(left) then
            give back no
        end
        if not is_list(right) and not is_record(right) then
            give back no
        end
        if not cache_spend() then
            give back no
        end
        set ncid_bve_tasks to [[left, right, 0]]
        set ncid_bve_cursor to 0
        while ncid_bve_cursor < length(ncid_bve_tasks)
            if not cache_spend() then
                give back no
            end
            if length(ncid_bve_tasks) > 4096 then
                give back no
            end
            set ncid_bve_task to ncid_bve_tasks[ncid_bve_cursor]
            set ncid_bve_cursor to ncid_bve_cursor + 1
            set ncid_bve_l to ncid_bve_task[0]
            set ncid_bve_r to ncid_bve_task[1]
            set ncid_bve_depth to ncid_bve_task[2]
            if ncid_bve_depth > NCID_MAX_COMPARE_DEPTH then
                give back no
            end
            if is_list(ncid_bve_l) or is_list(ncid_bve_r) then
                if not is_list(ncid_bve_l) or not is_list(ncid_bve_r) then
                    give back no
                end
                if length(ncid_bve_l) != length(ncid_bve_r) then
                    give back no
                end
                if length(ncid_bve_l) > NCID_MAX_COMPARE_LIST then
                    give back no
                end
                set ncid_bve_index to 0
                while ncid_bve_index < length(ncid_bve_l)
                    if not cache_spend() then
                        give back no
                    end
                    set ncid_bve_tasks to push(ncid_bve_tasks, [ncid_bve_l[ncid_bve_index], ncid_bve_r[ncid_bve_index], ncid_bve_depth + 1])
                    set ncid_bve_index to ncid_bve_index + 1
                end
            else if is_record(ncid_bve_l) or is_record(ncid_bve_r) then
                // Memo keys never include attacker-controlled records directly:
                // unequal or uncached record-shaped keys simply miss the cache,
                // so no unbounded keys(record) work happens during comparisons.
                give back no
            else
                if is_number(ncid_bve_l) and is_number(ncid_bve_r) then
                    if ncid_bve_l != ncid_bve_r then
                        give back no
                    end
                else
                    if not (ncid_bve_l is ncid_bve_r) then
                        give back no
                    end
                end
            end
        end
        give back yes
    end

    to ncid_is_whitespace(character)
        if character is "" then
            give back no
        end
        if text.index_of(NCID_WHITESPACE, character) is nothing then
            give back no
        end
        give back yes
    end

    to ncid_trim_ascii(value)
        set ncid_ta_start to 0
        set ncid_ta_end to length(value)
        while ncid_ta_start < ncid_ta_end
            if not ncid_is_whitespace(text.slice(value, ncid_ta_start, 1)) then
                break
            end
            set ncid_ta_start to ncid_ta_start + 1
        end
        while ncid_ta_end > ncid_ta_start
            if not ncid_is_whitespace(text.slice(value, ncid_ta_end - 1, 1)) then
                break
            end
            set ncid_ta_end to ncid_ta_end - 1
        end
        give back text.slice(value, ncid_ta_start, ncid_ta_end - ncid_ta_start)
    end

    to ncid_wildcard_enabled(flag)
        if flag is yes then
            give back yes
        end
        if is_text(flag) then
            if length(flag) > NCID_MAX_WILDCARD_TEXT then
                give back no
            end
            set ncid_we_word to lowercase(ncid_trim_ascii(flag))
            if ncid_we_word is "yes" or ncid_we_word is "true" or ncid_we_word is "wildcard" or ncid_we_word is "hostmask" then
                give back yes
            end
        end
        give back no
    end

    to ncid_is_integer(value)
        if not is_number(value) then
            give back no
        end
        if value != value then
            give back no
        end
        if not (value >= -9007199254740992) then
            give back no
        end
        if not (value <= 9007199254740992) then
            give back no
        end
        if not (value == math.floor(value)) then
            give back no
        end
        give back yes
    end

    to is_integer(value)
        give back ncid_is_integer(value)
    end

    to ncid_octet_value(value)
        if not is_text(value) then
            give back nothing
        end
        set ncid_octet_length to length(value)
        if ncid_octet_length < 1 or ncid_octet_length > 3 then
            give back nothing
        end
        if ncid_octet_length > 1 and text.slice(value, 0, 1) is "0" then
            give back nothing
        end
        set ncid_octet_index to 0
        set ncid_octet_number to 0
        while ncid_octet_index < ncid_octet_length
            set ncid_octet_character to text.slice(value, ncid_octet_index, 1)
            set ncid_octet_digit to text.index_of("0123456789", ncid_octet_character)
            if ncid_octet_digit is nothing then
                give back nothing
            end
            set ncid_octet_number to ncid_octet_number * 10 + ncid_octet_digit
            set ncid_octet_index to ncid_octet_index + 1
        end
        if ncid_octet_number > 255 then
            give back nothing
        end
        give back math.floor(ncid_octet_number)
    end

    to ncid_parse_ipv4_text(value)
        if not is_text(value) then
            give back nothing
        end
        if length(value) > NCID_MAX_RAW_TEXT then
            give back nothing
        end
        set ncid_parse_text to ncid_trim_ascii(value)
        if length(ncid_parse_text) == 0 then
            give back nothing
        end
        if length(ncid_parse_text) > NCID_MAX_TEXT then
            give back nothing
        end
        set ncid_parse_parts to split(ncid_parse_text, ".")
        if length(ncid_parse_parts) != 4 then
            give back nothing
        end
        set ncid_parse_octets to []
        for each ncid_parse_part in ncid_parse_parts
            set ncid_parse_octet to ncid_octet_value(ncid_parse_part)
            if ncid_parse_octet is nothing then
                give back nothing
            end
            set ncid_parse_octets to push(ncid_parse_octets, ncid_parse_octet)
        end
        give back ncid_parse_octets
    end

    to ncid_octets_to_u32(value)
        if not is_list(value) then
            give back nothing
        end
        if length(value) != 4 then
            give back nothing
        end
        set ncid_octets_result to 0
        set ncid_octets_index to 0
        while ncid_octets_index < 4
            set ncid_octets_octet to value[ncid_octets_index]
            if not ncid_is_integer(ncid_octets_octet) then
                give back nothing
            end
            if ncid_octets_octet < 0 or ncid_octets_octet > 255 then
                give back nothing
            end
            set ncid_octets_result to ncid_octets_result * 256 + math.floor(ncid_octets_octet)
            set ncid_octets_index to ncid_octets_index + 1
        end
        give back math.floor(ncid_octets_result)
    end

    to ncid_u32_to_octets(value)
        if not ncid_is_integer(value) then
            give back nothing
        end
        if value < 0 or value > 4294967295 then
            give back nothing
        end
        set ncid_u32_value to math.floor(value)
        set ncid_u32_octets to []
        set ncid_u32_octets to push(ncid_u32_octets, math.floor(ncid_u32_value / 16777216) % 256)
        set ncid_u32_octets to push(ncid_u32_octets, math.floor(ncid_u32_value / 65536) % 256)
        set ncid_u32_octets to push(ncid_u32_octets, math.floor(ncid_u32_value / 256) % 256)
        set ncid_u32_octets to push(ncid_u32_octets, math.floor(ncid_u32_value % 256))
        give back ncid_u32_octets
    end

    to ncid_copy_octets(value)
        if not is_list(value) then
            give back nothing
        end
        if length(value) != 4 then
            give back nothing
        end
        set ncid_copy_result to []
        for each ncid_copy_octet in value
            set ncid_copy_result to push(ncid_copy_result, ncid_copy_octet)
        end
        give back ncid_copy_result
    end

    to ncid_octets_to_text(value)
        if not is_list(value) then
            give back nothing
        end
        if length(value) != 4 then
            give back nothing
        end
        set ncid_octets_text_parts to []
        set ncid_octets_text_index to 0
        while ncid_octets_text_index < 4
            set ncid_octets_text_octet to value[ncid_octets_text_index]
            if not ncid_is_integer(ncid_octets_text_octet) then
                give back nothing
            end
            if ncid_octets_text_octet < 0 or ncid_octets_text_octet > 255 then
                give back nothing
            end
            set ncid_octets_text_parts to push(ncid_octets_text_parts, to_text(math.floor(ncid_octets_text_octet)))
            set ncid_octets_text_index to ncid_octets_text_index + 1
        end
        give back join(ncid_octets_text_parts, ".")
    end

    to ncid_u32_text_fast(value)
        // Caller guarantees value is an integer in 0..4294967295.
        set ncid_utf_value to math.floor(value)
        set ncid_utf_a to math.floor(ncid_utf_value / 16777216) % 256
        set ncid_utf_b to math.floor(ncid_utf_value / 65536) % 256
        set ncid_utf_c to math.floor(ncid_utf_value / 256) % 256
        set ncid_utf_d to math.floor(ncid_utf_value % 256)
        give back to_text(ncid_utf_a) + "." + to_text(ncid_utf_b) + "." + to_text(ncid_utf_c) + "." + to_text(ncid_utf_d)
    end

    to ncid_u32_to_text(value)
        if not ncid_is_integer(value) then
            give back nothing
        end
        if value < 0 or value > 4294967295 then
            give back nothing
        end
        give back ncid_u32_text_fast(value)
    end

    to ncid_prefix_value(value)
        if ncid_is_integer(value) then
            if value < 0 or value > 32 then
                give back nothing
            end
            give back math.floor(value)
        end
        if not is_text(value) then
            give back nothing
        end
        if length(value) > NCID_MAX_PREFIX_TEXT then
            give back nothing
        end
        set ncid_prefix_text to ncid_trim_ascii(value)
        set ncid_prefix_length to length(ncid_prefix_text)
        if ncid_prefix_length < 1 or ncid_prefix_length > 2 then
            give back nothing
        end
        if ncid_prefix_length > 1 and text.slice(ncid_prefix_text, 0, 1) is "0" then
            give back nothing
        end
        set ncid_prefix_number to 0
        set ncid_prefix_index to 0
        while ncid_prefix_index < ncid_prefix_length
            set ncid_prefix_character to text.slice(ncid_prefix_text, ncid_prefix_index, 1)
            set ncid_prefix_digit to text.index_of("0123456789", ncid_prefix_character)
            if ncid_prefix_digit is nothing then
                give back nothing
            end
            set ncid_prefix_number to ncid_prefix_number * 10 + ncid_prefix_digit
            set ncid_prefix_index to ncid_prefix_index + 1
        end
        if ncid_prefix_number > 32 then
            give back nothing
        end
        give back math.floor(ncid_prefix_number)
    end

    to ncid_prefix_from_mask(mask)
        if not ncid_is_integer(mask) then
            give back nothing
        end
        if mask < 0 or mask > 4294967295 then
            give back nothing
        end
        set ncid_pfm_remaining to math.floor(mask)
        set ncid_pfm_seen_zero to no
        set ncid_pfm_count to 0
        set ncid_pfm_bit to 2147483648
        set ncid_pfm_index to 0
        while ncid_pfm_index < 32
            if ncid_pfm_remaining >= ncid_pfm_bit then
                if ncid_pfm_seen_zero then
                    give back nothing
                end
                set ncid_pfm_remaining to ncid_pfm_remaining - ncid_pfm_bit
                set ncid_pfm_count to ncid_pfm_count + 1
            else
                set ncid_pfm_seen_zero to yes
            end
            set ncid_pfm_bit to math.floor(ncid_pfm_bit / 2)
            set ncid_pfm_index to ncid_pfm_index + 1
        end
        if ncid_pfm_remaining != 0 then
            give back nothing
        end
        give back ncid_pfm_count
    end

    to ncid_prefix_from_mask_or_host(mask)
        set ncid_pmoh_prefix to ncid_prefix_from_mask(mask)
        if not (ncid_pmoh_prefix is nothing) then
            give back ncid_pmoh_prefix
        end
        give back ncid_prefix_from_mask(4294967295 - mask)
    end

    to ncid_prefix_or_mask_value(value, wildcard)
        set ncid_pom_prefix to ncid_prefix_value(value)
        if not (ncid_pom_prefix is nothing) then
            give back ncid_pom_prefix
        end
        if not is_text(value) then
            give back nothing
        end
        set ncid_pom_mask_octets to ncid_parse_ipv4_text(value)
        if ncid_pom_mask_octets is nothing then
            give back nothing
        end
        set ncid_pom_mask_u32 to ncid_octets_to_u32(ncid_pom_mask_octets)
        if ncid_pom_mask_u32 is nothing then
            give back nothing
        end
        if ncid_wildcard_enabled(wildcard) then
            set ncid_pom_wildcard_prefix to ncid_prefix_from_mask(4294967295 - ncid_pom_mask_u32)
            if not (ncid_pom_wildcard_prefix is nothing) then
                give back ncid_pom_wildcard_prefix
            end
        end
        give back ncid_prefix_from_mask_or_host(ncid_pom_mask_u32)
    end

    to ncid_record_snapshot(record, work)
        // The runtime exposes no constant-time record field count, so keys()
        // is still required to detect records wider than 32 fields. Once the
        // width is accepted, every name and value is copied into an immutable
        // per-call snapshot exactly once; later checks only read the snapshot.
        if not is_record(record) then
            give back {present: no, too_wide: no, exhausted: no, names: [], values: [], count: 0, record: record}
        end
        if not ncid_work_spend(work) then
            give back {present: yes, too_wide: yes, exhausted: yes, names: [], values: [], count: 0, record: record}
        end
        set ncid_rs_names to keys(record)
        set ncid_rs_count to length(ncid_rs_names)
        // Charge the work budget for every materialized key. Once a wide record
        // exhausts the budget, later calls fail before keys() is reached, so
        // repeated wide-record access cannot multiply keys() work arbitrarily.
        if not ncid_work_spend_many(work, ncid_rs_count) then
            give back {present: yes, too_wide: yes, exhausted: yes, names: [], values: [], count: ncid_rs_count, record: record}
        end
        if ncid_rs_count > NCID_MAX_RECORD_FIELDS then
            give back {present: yes, too_wide: yes, exhausted: no, names: [], values: [], count: ncid_rs_count, record: record}
        end
        set ncid_rs_values to []
        set ncid_rs_index to 0
        while ncid_rs_index < ncid_rs_count
            set ncid_rs_values to push(ncid_rs_values, collections.field(record, ncid_rs_names[ncid_rs_index]))
            set ncid_rs_index to ncid_rs_index + 1
        end
        give back {present: yes, too_wide: no, exhausted: no, names: ncid_rs_names, values: ncid_rs_values, count: ncid_rs_count, record: record}
    end

    to ncid_record_too_wide(record)
        if not is_record(record) then
            give back no
        end
        set ncid_rtw_snap to ncid_record_snapshot(record, ncid_local_work())
        if ncid_rtw_snap.too_wide then
            give back yes
        end
        give back no
    end

    to ncid_snapshot_field_of(snap, name, fallback, work)
        if snap is nothing then
            give back fallback
        end
        if not snap.present or snap.too_wide then
            give back fallback
        end
        if not ncid_work_spend(work) then
            give back NCID_EXHAUSTED
        end
        set ncid_sfo_index to 0
        while ncid_sfo_index < snap.count
            if snap.names[ncid_sfo_index] is name then
                give back snap.values[ncid_sfo_index]
            end
            set ncid_sfo_index to ncid_sfo_index + 1
        end
        give back fallback
    end

    to ncid_field_of(record, name, fallback, work)
        if not is_record(record) then
            give back fallback
        end
        set ncid_field_snap to ncid_record_snapshot(record, work)
        give back ncid_snapshot_field_of(ncid_field_snap, name, fallback, work)
    end

    to ncid_snapshot_has_field(snap, name, work)
        // Membership queries fail closed: absent, too-wide, and work-exhausted
        // snapshots all report no.
        if snap is nothing then
            give back no
        end
        if not snap.present or snap.too_wide then
            give back no
        end
        if not ncid_work_spend(work) then
            give back no
        end
        set ncid_shf_index to 0
        while ncid_shf_index < snap.count
            if snap.names[ncid_shf_index] is name then
                give back yes
            end
            set ncid_shf_index to ncid_shf_index + 1
        end
        give back no
    end

    to ncid_record_has_field(record, name, work)
        if not is_record(record) then
            give back no
        end
        set ncid_rhf_snap to ncid_record_snapshot(record, work)
        give back ncid_snapshot_has_field(ncid_rhf_snap, name, work)
    end

    to ncid_snapshot_field_any(snap, names, fallback, work)
        if snap is nothing then
            give back fallback
        end
        if not snap.present or snap.too_wide then
            give back fallback
        end
        if not ncid_work_spend(work) then
            give back NCID_EXHAUSTED
        end
        set ncid_sfa_best_rank to length(names)
        set ncid_sfa_best to nothing
        set ncid_sfa_field_index to 0
        while ncid_sfa_field_index < snap.count
            set ncid_sfa_field_name to snap.names[ncid_sfa_field_index]
            set ncid_sfa_rank to 0
            while ncid_sfa_rank < ncid_sfa_best_rank
                if ncid_sfa_field_name is names[ncid_sfa_rank] then
                    set ncid_sfa_candidate to snap.values[ncid_sfa_field_index]
                    if not (ncid_sfa_candidate is nothing) then
                        set ncid_sfa_best_rank to ncid_sfa_rank
                        set ncid_sfa_best to ncid_sfa_candidate
                    end
                    break
                end
                set ncid_sfa_rank to ncid_sfa_rank + 1
            end
            if ncid_sfa_best_rank == 0 then
                break
            end
            set ncid_sfa_field_index to ncid_sfa_field_index + 1
        end
        if ncid_sfa_best_rank < length(names) then
            give back ncid_sfa_best
        end
        give back fallback
    end

    to ncid_field_any(record, names, fallback, work)
        if not is_record(record) then
            give back fallback
        end
        set ncid_fa_snap to ncid_record_snapshot(record, work)
        give back ncid_snapshot_field_any(ncid_fa_snap, names, fallback, work)
    end

    to ncid_value_ip_u32(value, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back nothing
        end
        if not ncid_work_spend(work) then
            give back nothing
        end
        if is_record(value) then
            set ncid_viu_snap to ncid_record_snapshot(value, work)
            if not ncid_viu_snap.present or ncid_viu_snap.too_wide then
                give back nothing
            end
            set ncid_viu_field to ncid_snapshot_field_any(ncid_viu_snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_viu_field) then
                give back nothing
            end
            if ncid_viu_field is nothing then
                set ncid_viu_field to ncid_snapshot_field_any(ncid_viu_snap, ["cidr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_viu_field) then
                    give back nothing
                end
                if ncid_viu_field is nothing then
                    give back nothing
                end
                if ncid_is_integer(ncid_viu_field) then
                    give back nothing
                end
            end
            give back ncid_value_ip_u32(ncid_viu_field, wildcard, depth + 1, work)
        end
        if is_list(value) then
            if length(value) == 2 then
                give back ncid_value_ip_u32(value[0], wildcard, depth + 1, work)
            end
            if length(value) == 4 then
                give back ncid_octets_to_u32(value)
            end
            give back nothing
        end
        if is_text(value) then
            if length(value) > NCID_MAX_RAW_TEXT then
                give back nothing
            end
            set ncid_viu_text to ncid_trim_ascii(value)
            if length(ncid_viu_text) == 0 or length(ncid_viu_text) > NCID_MAX_TEXT then
                give back nothing
            end
            set ncid_viu_slash to text.index_of(ncid_viu_text, "/")
            if ncid_viu_slash is not nothing then
                set ncid_viu_text to text.slice(ncid_viu_text, 0, ncid_viu_slash)
                set ncid_viu_text to ncid_trim_ascii(ncid_viu_text)
            end
            give back ncid_octets_to_u32(ncid_parse_ipv4_text(ncid_viu_text))
        end
        if ncid_is_integer(value) then
            if value < 0 or value > 4294967295 then
                give back nothing
            end
            give back math.floor(value)
        end
        give back nothing
    end

    to ncid_prefix_sentinel_merge(left, right)
        if left == -2 or right == -2 then
            give back -2
        end
        if left == -1 then
            give back right
        end
        if right == -1 then
            give back left
        end
        if left == right then
            give back left
        end
        give back -2
    end

    to ncid_value_embedded_prefix_direct(value, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back -2
        end
        if not ncid_work_spend(work) then
            give back -2
        end
        if is_list(value) then
            if length(value) == 2 then
                set ncid_vep_inner to -1
                if is_list(value[0]) or is_text(value[0]) or is_record(value[0]) then
                    set ncid_vep_inner to ncid_value_embedded_prefix_direct(value[0], wildcard, depth + 1, work)
                    if ncid_vep_inner == -2 then
                        give back -2
                    end
                end
                set ncid_vep_prefix to ncid_prefix_or_mask_value(value[1], wildcard)
                if ncid_vep_prefix is nothing then
                    give back -2
                end
                give back ncid_prefix_sentinel_merge(ncid_vep_inner, ncid_vep_prefix)
            end
            if length(value) == 4 then
                give back -1
            end
            give back -2
        end
        if is_text(value) then
            if length(value) > NCID_MAX_RAW_TEXT then
                give back -2
            end
            set ncid_vep_text to ncid_trim_ascii(value)
            if length(ncid_vep_text) == 0 or length(ncid_vep_text) > NCID_MAX_TEXT then
                give back -2
            end
            if text.index_of(ncid_vep_text, "/") is nothing then
                give back -1
            end
            set ncid_vep_prefix to ncid_cidr_field_prefix(value, wildcard, depth + 1, work)
            if ncid_vep_prefix is nothing then
                give back -2
            end
            give back ncid_vep_prefix
        end
        if is_record(value) then
            set ncid_vep_snap to ncid_record_snapshot(value, work)
            if not ncid_vep_snap.present or ncid_vep_snap.too_wide then
                give back -2
            end
            set ncid_vep_seen to -1
            set ncid_vep_index to 0
            while ncid_vep_index < ncid_vep_snap.count
                set ncid_vep_name to ncid_vep_snap.names[ncid_vep_index]
                set ncid_vep_known to no
                if ncid_vep_name is in NCID_EMBEDDED_FIELD_NAMES then
                    set ncid_vep_known to yes
                end
                if ncid_vep_known then
                    set ncid_vep_raw to ncid_vep_snap.values[ncid_vep_index]
                    if not (ncid_vep_raw is nothing) then
                        set ncid_vep_kind to 0
                        if ncid_vep_name is "prefix" or ncid_vep_name is "prefix_len" or ncid_vep_name is "prefix_length" or ncid_vep_name is "bits" then
                            set ncid_vep_kind to 1
                        end
                        if ncid_vep_name is "ip" or ncid_vep_name is "address" or ncid_vep_name is "octets" or ncid_vep_name is "addr" or ncid_vep_name is "host" or ncid_vep_name is "network" or ncid_vep_name is "network_addr" then
                            set ncid_vep_kind to 2
                        end
                        if ncid_vep_name is "cidr" then
                            set ncid_vep_kind to 3
                        end
                        if ncid_vep_kind == 1 then
                            set ncid_vep_prefix to ncid_prefix_or_mask_value(ncid_vep_raw, wildcard)
                            if ncid_vep_prefix is nothing then
                                give back -2
                            end
                            set ncid_vep_seen to ncid_prefix_sentinel_merge(ncid_vep_seen, ncid_vep_prefix)
                            if ncid_vep_seen == -2 then
                                give back -2
                            end
                        end
                        if ncid_vep_kind == 2 then
                            set ncid_vep_prefix to ncid_value_embedded_prefix_direct(ncid_vep_raw, wildcard, depth + 1, work)
                            if ncid_vep_prefix == -2 then
                                give back -2
                            end
                            set ncid_vep_seen to ncid_prefix_sentinel_merge(ncid_vep_seen, ncid_vep_prefix)
                            if ncid_vep_seen == -2 then
                                give back -2
                            end
                        end
                        if ncid_vep_kind == 3 then
                            if is_record(ncid_vep_raw) then
                                set ncid_vep_prefix to ncid_value_embedded_prefix_direct(ncid_vep_raw, wildcard, depth + 1, work)
                                if ncid_vep_prefix == -2 then
                                    give back -2
                                end
                                set ncid_vep_seen to ncid_prefix_sentinel_merge(ncid_vep_seen, ncid_vep_prefix)
                                if ncid_vep_seen == -2 then
                                    give back -2
                                end
                            else
                                set ncid_vep_prefix to ncid_cidr_field_prefix(ncid_vep_raw, wildcard, depth + 1, work)
                                if ncid_vep_prefix is nothing then
                                    if is_list(ncid_vep_raw) then
                                        if length(ncid_vep_raw) != 4 then
                                            give back -2
                                        end
                                        if ncid_octets_to_u32(ncid_vep_raw) is nothing then
                                            give back -2
                                        end
                                    else
                                        if is_text(ncid_vep_raw) then
                                            if length(ncid_vep_raw) > NCID_MAX_RAW_TEXT then
                                                give back -2
                                            end
                                            set ncid_vep_text to ncid_trim_ascii(ncid_vep_raw)
                                            if length(ncid_vep_text) == 0 or length(ncid_vep_text) > NCID_MAX_TEXT then
                                                give back -2
                                            end
                                            if text.index_of(ncid_vep_text, "/") is not nothing then
                                                give back -2
                                            end
                                            if ncid_parse_ipv4_text(ncid_vep_text) is nothing then
                                                give back -2
                                            end
                                        else
                                            give back -2
                                        end
                                    end
                                else
                                    set ncid_vep_seen to ncid_prefix_sentinel_merge(ncid_vep_seen, ncid_vep_prefix)
                                    if ncid_vep_seen == -2 then
                                        give back -2
                                    end
                                end
                            end
                        end
                    end
                end
                set ncid_vep_index to ncid_vep_index + 1
            end
            give back ncid_vep_seen
        end
        if ncid_is_integer(value) then
            give back -1
        end
        give back -2
    end

    to ncid_record_alias_conflict_with(record, snap, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back yes
        end
        if not ncid_work_spend(work) then
            give back yes
        end
        if not is_record(record) then
            give back yes
        end
        if snap.too_wide then
            give back yes
        end
        // Fast path for the common wrapper shape: a record with at most one
        // populated recognized alias cannot contain a conflicting alias pair.
        // Defer value validation to the single parse pass that follows.
        set ncid_rac_known to 0
        set ncid_rac_scan to 0
        while ncid_rac_scan < snap.count
            set ncid_rac_scan_name to snap.names[ncid_rac_scan]
            if not (snap.values[ncid_rac_scan] is nothing) then
                if ncid_rac_scan_name is "ip" or ncid_rac_scan_name is "address" or ncid_rac_scan_name is "octets" or ncid_rac_scan_name is "addr" or ncid_rac_scan_name is "host" or ncid_rac_scan_name is "network" or ncid_rac_scan_name is "network_addr" or ncid_rac_scan_name is "prefix" or ncid_rac_scan_name is "prefix_len" or ncid_rac_scan_name is "prefix_length" or ncid_rac_scan_name is "bits" or ncid_rac_scan_name is "cidr" then
                    set ncid_rac_known to ncid_rac_known + 1
                end
            end
            set ncid_rac_scan to ncid_rac_scan + 1
        end
        if ncid_rac_known <= 1 then
            give back no
        end
        set ncid_rac_address_seen to nothing
        set ncid_rac_network_seen to nothing
        set ncid_rac_prefix_seen to nothing
        set ncid_rac_embedded_seen to no
        set ncid_rac_fields to snap.names
        set ncid_rac_count to snap.count
        set ncid_rac_index to 0
        while ncid_rac_index < ncid_rac_count
            set ncid_rac_name to ncid_rac_fields[ncid_rac_index]
            set ncid_rac_raw to snap.values[ncid_rac_index]
            if not (ncid_rac_raw is nothing) then
                set ncid_rac_is_address to no
                if ncid_rac_name is "ip" or ncid_rac_name is "address" or ncid_rac_name is "octets" or ncid_rac_name is "addr" or ncid_rac_name is "host" then
                    set ncid_rac_is_address to yes
                end
                if ncid_rac_is_address then
                    set ncid_rac_address_u32 to ncid_value_ip_u32(ncid_rac_raw, wildcard, depth + 1, work)
                    if ncid_rac_address_u32 is nothing then
                        give back yes
                    end
                    if not (ncid_rac_address_seen is nothing) then
                        if ncid_rac_address_seen != ncid_rac_address_u32 then
                            give back yes
                        end
                    end
                    set ncid_rac_address_seen to ncid_rac_address_u32
                end
                if ncid_rac_name is "network" or ncid_rac_name is "network_addr" then
                    set ncid_rac_network_u32 to ncid_value_ip_u32(ncid_rac_raw, wildcard, depth + 1, work)
                    if ncid_rac_network_u32 is nothing then
                        give back yes
                    end
                    if not (ncid_rac_network_seen is nothing) then
                        if ncid_rac_network_seen != ncid_rac_network_u32 then
                            give back yes
                        end
                    end
                    set ncid_rac_network_seen to ncid_rac_network_u32
                end
                if ncid_rac_name is "prefix" or ncid_rac_name is "prefix_len" or ncid_rac_name is "prefix_length" or ncid_rac_name is "bits" then
                    set ncid_rac_prefix_value to ncid_prefix_or_mask_value(ncid_rac_raw, wildcard)
                    if ncid_rac_prefix_value is nothing then
                        give back yes
                    end
                    if not (ncid_rac_prefix_seen is nothing) then
                        if ncid_rac_prefix_seen != ncid_rac_prefix_value then
                            give back yes
                        end
                    end
                    set ncid_rac_prefix_seen to ncid_rac_prefix_value
                end
                set ncid_rac_check_embedded to no
                if ncid_rac_name is "ip" or ncid_rac_name is "address" or ncid_rac_name is "octets" or ncid_rac_name is "addr" or ncid_rac_name is "host" or ncid_rac_name is "network" or ncid_rac_name is "network_addr" then
                    set ncid_rac_check_embedded to yes
                end
                if ncid_rac_check_embedded then
                    set ncid_rac_embedded to ncid_value_embedded_prefix_direct(ncid_rac_raw, wildcard, depth + 1, work)
                    if ncid_rac_embedded == -2 then
                        give back yes
                    end
                    if not (ncid_rac_embedded == -1) then
                        set ncid_rac_embedded_seen to yes
                        if not (ncid_rac_prefix_seen is nothing) then
                            if ncid_rac_prefix_seen != ncid_rac_embedded then
                                give back yes
                            end
                        end
                        set ncid_rac_prefix_seen to ncid_rac_embedded
                    end
                end
            end
            set ncid_rac_index to ncid_rac_index + 1
        end
        if ncid_rac_embedded_seen then
            set ncid_rac_embedded_cidr to ncid_snapshot_field_any(snap, ["cidr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_rac_embedded_cidr) then
                give back yes
            end
            if not (ncid_rac_embedded_cidr is nothing) then
                set ncid_rac_embedded_cidr_prefix to ncid_cidr_field_prefix(ncid_rac_embedded_cidr, wildcard, depth + 1, work)
                if not (ncid_rac_embedded_cidr_prefix is nothing) then
                    if not (ncid_rac_prefix_seen is nothing) then
                        if ncid_rac_prefix_seen != ncid_rac_embedded_cidr_prefix then
                            give back yes
                        end
                    end
                end
            end
        end
        if not (ncid_rac_address_seen is nothing) then
            if not (ncid_rac_network_seen is nothing) then
                if ncid_rac_prefix_seen is nothing then
                    set ncid_rac_cidr_raw to ncid_snapshot_field_any(snap, ["cidr"], nothing, work)
                    if ncid_is_exhausted_marker(ncid_rac_cidr_raw) then
                        give back yes
                    end
                    if not (ncid_rac_cidr_raw is nothing) then
                        set ncid_rac_cidr_prefix to ncid_cidr_field_prefix(ncid_rac_cidr_raw, wildcard, depth + 1, work)
                        if not (ncid_rac_cidr_prefix is nothing) then
                            set ncid_rac_prefix_seen to ncid_rac_cidr_prefix
                            set ncid_rac_addr_field to ncid_snapshot_field_any(snap, ["ip", "address", "octets", "addr", "host"], nothing, work)
                            set ncid_rac_net_field to ncid_snapshot_field_any(snap, ["network", "network_addr"], nothing, work)
                            if ncid_is_exhausted_marker(ncid_rac_addr_field) or ncid_is_exhausted_marker(ncid_rac_net_field) then
                                give back yes
                            end
                            set ncid_rac_address_seen to ncid_value_ip_u32(ncid_rac_addr_field, wildcard, depth + 1, work)
                            set ncid_rac_network_seen to ncid_value_ip_u32(ncid_rac_net_field, wildcard, depth + 1, work)
                        end
                    end
                end
                if ncid_rac_address_seen is nothing or ncid_rac_network_seen is nothing then
                    give back yes
                end
                if ncid_rac_prefix_seen is nothing then
                    if ncid_rac_address_seen != ncid_rac_network_seen then
                        give back yes
                    end
                else
                    set ncid_rac_host_count to ncid_host_count(ncid_rac_prefix_seen)
                    set ncid_rac_expected_network to math.floor(ncid_rac_address_seen - (ncid_rac_address_seen % ncid_rac_host_count))
                    if ncid_rac_network_seen != ncid_rac_expected_network then
                        give back yes
                    end
                end
            end
        end
        give back no
    end

    to ncid_record_cidr_wellformed_with(record, snap, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back no
        end
        if not ncid_work_spend(work) then
            give back no
        end
        if snap.too_wide then
            give back no
        end
        set ncid_rcw_found to no
        set ncid_rcw_field to nothing
        set ncid_rcw_index to 0
        while ncid_rcw_index < snap.count
            if snap.names[ncid_rcw_index] is "cidr" then
                set ncid_rcw_found to yes
                set ncid_rcw_field to snap.values[ncid_rcw_index]
                break
            end
            set ncid_rcw_index to ncid_rcw_index + 1
        end
        if not ncid_rcw_found then
            give back yes
        end
        if ncid_rcw_field is nothing then
            // A cidr key holding nothing is treated as absent, matching the
            // prefix-alias convention and snapshot_field_any presence checks.
            give back yes
        end
        if is_text(ncid_rcw_field) then
            if length(ncid_rcw_field) > NCID_MAX_RAW_TEXT then
                give back no
            end
            set ncid_rcw_trimmed to ncid_trim_ascii(ncid_rcw_field)
            if length(ncid_rcw_trimmed) == 0 then
                give back no
            end
            if length(ncid_rcw_trimmed) > NCID_MAX_TEXT then
                give back no
            end
            if text.index_of(ncid_rcw_trimmed, "/") is not nothing then
                if ncid_parse_cidr_value(ncid_rcw_field, wildcard, depth + 1, work) is nothing then
                    give back no
                end
                give back yes
            end
            if not (ncid_prefix_or_mask_value(ncid_rcw_field, wildcard) is nothing) then
                give back yes
            end
            if not (ncid_parse_ipv4_text(ncid_rcw_field) is nothing) then
                give back yes
            end
            give back no
        end
        if is_list(ncid_rcw_field) then
            if length(ncid_rcw_field) == 2 then
                if ncid_parse_cidr_value(ncid_rcw_field, wildcard, depth + 1, work) is nothing then
                    give back no
                end
                give back yes
            end
            if length(ncid_rcw_field) == 4 then
                if ncid_octets_to_u32(ncid_rcw_field) is nothing then
                    give back no
                end
                give back yes
            end
            give back no
        end
        if ncid_is_integer(ncid_rcw_field) then
            if ncid_prefix_value(ncid_rcw_field) is nothing then
                give back no
            end
            give back yes
        end
        if is_record(ncid_rcw_field) then
            // Nested record validation is performed by the single parse/resolve
            // pass that consumes this field; avoid repeating it here.
            give back yes
        end
        give back no
    end

    to ncid_record_cidr_conflicts_with(record, snap, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back yes
        end
        if not ncid_work_spend(work) then
            give back yes
        end
        if snap.too_wide then
            give back yes
        end
        set ncid_rcc_cidr to ncid_snapshot_field_any(snap, ["cidr"], nothing, work)
        if ncid_is_exhausted_marker(ncid_rcc_cidr) then
            give back yes
        end
        if ncid_rcc_cidr is nothing then
            give back no
        end
        set ncid_rcc_ip to ncid_snapshot_field_any(snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
        if ncid_is_exhausted_marker(ncid_rcc_ip) then
            give back yes
        end
        if ncid_rcc_ip is nothing then
            give back no
        end
        set ncid_rcc_ip_u32 to ncid_value_ip_u32(ncid_rcc_ip, wildcard, depth + 1, work)
        if ncid_rcc_ip_u32 is nothing then
            give back yes
        end
        if is_text(ncid_rcc_cidr) then
            if length(ncid_rcc_cidr) > NCID_MAX_RAW_TEXT then
                give back yes
            end
            if text.index_of(ncid_rcc_cidr, "/") is nothing then
                give back no
            end
            set ncid_rcc_block to ncid_parse_cidr_value(ncid_rcc_cidr, wildcard, depth + 1, work)
            if ncid_rcc_block is nothing then
                give back yes
            end
            if ncid_rcc_ip_u32 < ncid_rcc_block.network_u32 or ncid_rcc_ip_u32 > ncid_rcc_block.broadcast_u32 then
                give back yes
            end
            give back no
        end
        if is_list(ncid_rcc_cidr) then
            if length(ncid_rcc_cidr) == 2 then
                set ncid_rcc_pair_ip to ncid_value_ip_u32(ncid_rcc_cidr[0], wildcard, depth + 1, work)
                if ncid_rcc_pair_ip is nothing then
                    give back yes
                end
                set ncid_rcc_pair_prefix to ncid_prefix_or_mask_value(ncid_rcc_cidr[1], wildcard)
                if ncid_rcc_pair_prefix is nothing then
                    give back yes
                end
                set ncid_rcc_pair_block to ncid_build_cidr(ncid_rcc_pair_ip, ncid_rcc_pair_prefix)
                if ncid_rcc_pair_block is nothing then
                    give back yes
                end
                if ncid_rcc_ip_u32 < ncid_rcc_pair_block.network_u32 or ncid_rcc_ip_u32 > ncid_rcc_pair_block.broadcast_u32 then
                    give back yes
                end
                give back no
            end
            if length(ncid_rcc_cidr) == 4 then
                set ncid_rcc_list_u32 to ncid_octets_to_u32(ncid_rcc_cidr)
                if ncid_rcc_list_u32 is nothing then
                    give back yes
                end
                if ncid_rcc_list_u32 != ncid_rcc_ip_u32 then
                    give back yes
                end
                give back no
            end
            give back yes
        end
        if ncid_is_integer(ncid_rcc_cidr) then
            give back no
        end
        if is_record(ncid_rcc_cidr) then
            set ncid_rcc_nested_block to ncid_parse_cidr_value(ncid_rcc_cidr, wildcard, depth + 1, work)
            if ncid_rcc_nested_block is nothing then
                give back yes
            end
            set ncid_rcc_ip_field to ncid_snapshot_field_any(snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_rcc_ip_field) then
                give back yes
            end
            set ncid_rcc_ip_u32 to ncid_value_ip_u32(ncid_rcc_ip_field, wildcard, depth + 1, work)
            if ncid_rcc_ip_u32 is nothing then
                give back yes
            end
            if ncid_rcc_ip_u32 < ncid_rcc_nested_block.network_u32 or ncid_rcc_ip_u32 > ncid_rcc_nested_block.broadcast_u32 then
                give back yes
            end
            give back no
        end
        give back yes
    end

    to ncid_record_fields_consistent_with(record, snap, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back no
        end
        if not is_record(record) then
            give back no
        end
        if not ncid_work_spend(work) then
            give back no
        end
        if snap.too_wide then
            give back no
        end
        if snap is nothing then
            give back no
        end
        if not snap.present or snap.too_wide then
            give back no
        end
        set ncid_rfcm_key to {kind: "record_fields", depth: depth, wildcard: ncid_wildcard_enabled(wildcard), value: [snap.names, snap.values]}
        set ncid_rfcm_hit to ncid_work_memo_get(work, ncid_rfcm_key)
        if ncid_rfcm_hit.found then
            give back ncid_rfcm_hit.value
        end
        set ncid_rfcm_result to ncid_record_fields_consistent_core(record, snap, wildcard, depth, work)
        ncid_work_memo_put(work, ncid_rfcm_key, ncid_rfcm_result)
        give back ncid_rfcm_result
    end

    to ncid_record_fields_consistent_core(record, snap, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back no
        end
        if not ncid_work_spend(work) then
            give back no
        end
        if snap.too_wide then
            give back no
        end
        if ncid_record_alias_conflict_with(record, snap, wildcard, depth, work) then
            give back no
        end
        if not ncid_record_cidr_wellformed_with(record, snap, wildcard, depth, work) then
            give back no
        end
        if ncid_record_cidr_conflicts_with(record, snap, wildcard, depth, work) then
            give back no
        end
        set ncid_rfc_prefix to ncid_snapshot_field_any(snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
        set ncid_rfc_cidr to ncid_snapshot_field_any(snap, ["cidr"], nothing, work)
        set ncid_rfc_address to ncid_snapshot_field_any(snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
        if ncid_is_exhausted_marker(ncid_rfc_prefix) or ncid_is_exhausted_marker(ncid_rfc_cidr) or ncid_is_exhausted_marker(ncid_rfc_address) then
            give back no
        end
        if ncid_rfc_prefix is nothing then
            if ncid_rfc_cidr is nothing then
                give back yes
            end
            if is_list(ncid_rfc_cidr) then
                if length(ncid_rfc_cidr) == 4 then
                    if not (ncid_rfc_address is nothing) then
                        give back no
                    end
                    give back yes
                end
            end
            if is_text(ncid_rfc_cidr) then
                if text.index_of(ncid_rfc_cidr, "/") is nothing then
                    set ncid_rfc_cidr_mask_prefix to ncid_prefix_or_mask_value(ncid_rfc_cidr, wildcard)
                    if ncid_rfc_cidr_mask_prefix is nothing then
                        if not (ncid_rfc_address is nothing) then
                            give back no
                        end
                        if ncid_parse_ipv4_text(ncid_rfc_cidr) is nothing then
                            give back no
                        end
                    end
                    give back yes
                end
            end
            if ncid_cidr_field_prefix(ncid_rfc_cidr, wildcard, depth + 1, work) is nothing then
                give back no
            end
            give back yes
        end
        set ncid_rfc_prefix_value to ncid_prefix_or_mask_value(ncid_rfc_prefix, wildcard)
        if ncid_rfc_prefix_value is nothing then
            give back no
        end
        if ncid_rfc_cidr is nothing then
            give back yes
        end
        if is_text(ncid_rfc_cidr) then
            if text.index_of(ncid_rfc_cidr, "/") is nothing then
                set ncid_rfc_cidr_mask_prefix to ncid_prefix_or_mask_value(ncid_rfc_cidr, wildcard)
                if ncid_rfc_cidr_mask_prefix is nothing then
                    if ncid_parse_ipv4_text(ncid_rfc_cidr) is nothing then
                        give back no
                    end
                    if not (ncid_rfc_address is nothing) then
                        give back no
                    end
                    give back yes
                end
            end
        end
        set ncid_rfc_cidr_prefix to ncid_cidr_field_prefix(ncid_rfc_cidr, wildcard, depth + 1, work)
        if ncid_rfc_cidr_prefix is nothing then
            give back no
        end
        set ncid_rfc_prefix to ncid_snapshot_field_any(snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
        if ncid_is_exhausted_marker(ncid_rfc_prefix) then
            give back no
        end
        set ncid_rfc_prefix_value to ncid_prefix_or_mask_value(ncid_rfc_prefix, wildcard)
        if ncid_rfc_prefix_value is nothing then
            give back no
        end
        if ncid_rfc_cidr_prefix != ncid_rfc_prefix_value then
            give back no
        end
        give back yes
    end

    to ncid_ip_to_u32(value, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back nothing
        end
        if not ncid_work_spend(work) then
            give back nothing
        end
        if is_record(value) then
            set ncid_ipu_snap to ncid_record_snapshot(value, work)
            if not ncid_ipu_snap.present or ncid_ipu_snap.too_wide then
                give back nothing
            end
            set ncid_ipu_fast to ncid_fast_canonical_block(value, ncid_ipu_snap)
            if not (ncid_ipu_fast is NCID_NOT_CANONICAL) then
                if ncid_ipu_fast is nothing then
                    give back nothing
                end
                give back ncid_octets_to_u32(ncid_ipu_fast.ip)
            end
            if not ncid_record_fields_consistent_with(value, ncid_ipu_snap, wildcard, depth, work) then
                give back nothing
            end
            set ncid_record_ip to ncid_snapshot_field_any(ncid_ipu_snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_record_ip) then
                give back nothing
            end
            if ncid_record_ip is nothing then
                set ncid_record_cidr_fallback to ncid_snapshot_field_any(ncid_ipu_snap, ["cidr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_record_cidr_fallback) then
                    give back nothing
                end
                if is_list(ncid_record_cidr_fallback) or is_record(ncid_record_cidr_fallback) or is_text(ncid_record_cidr_fallback) then
                    set ncid_record_ip to ncid_record_cidr_fallback
                end
            end
            if ncid_record_ip is nothing then
                give back nothing
            end
            if is_list(ncid_record_ip) then
                if length(ncid_record_ip) == 2 then
                    set ncid_record_block to ncid_parse_cidr_value(ncid_record_ip, wildcard, depth + 1, work)
                    if ncid_record_block is nothing then
                        give back nothing
                    end
                    set ncid_record_ip to ncid_record_block.ip
                end
            end
            if is_text(ncid_record_ip) then
                if length(ncid_record_ip) <= NCID_MAX_RAW_TEXT then
                    if text.index_of(ncid_record_ip, "/") is not nothing then
                        set ncid_record_block to ncid_parse_cidr_value(ncid_record_ip, wildcard, depth + 1, work)
                        if ncid_record_block is nothing then
                            give back nothing
                        end
                        set ncid_record_ip to ncid_record_block.ip
                    end
                end
            end
            give back ncid_ip_to_u32(ncid_record_ip, wildcard, depth + 1, work)
        end
        if is_text(value) then
            give back ncid_octets_to_u32(ncid_parse_ipv4_text(value))
        end
        if is_list(value) then
            give back ncid_octets_to_u32(value)
        end
        if ncid_is_integer(value) then
            if value < 0 or value > 4294967295 then
                give back nothing
            end
            give back math.floor(value)
        end
        give back nothing
    end

    to ncid_cidr_field_prefix(cidr_field, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back nothing
        end
        if not ncid_work_spend(work) then
            give back nothing
        end
        if is_text(cidr_field) then
            if length(cidr_field) <= NCID_MAX_RAW_TEXT then
                if text.index_of(cidr_field, "/") is not nothing then
                    set ncid_cfp_block to ncid_parse_cidr_value(cidr_field, wildcard, depth + 1, work)
                    if ncid_cfp_block is nothing then
                        give back nothing
                    end
                    give back ncid_cfp_block.prefix
                end
            end
        end
        if is_list(cidr_field) then
            if length(cidr_field) == 2 then
                give back ncid_prefix_or_mask_value(cidr_field[1], wildcard)
            end
        end
        if is_record(cidr_field) then
            set ncid_cfp_record_block to ncid_parse_cidr_value(cidr_field, wildcard, depth + 1, work)
            if ncid_cfp_record_block is nothing then
                give back nothing
            end
            give back ncid_cfp_record_block.prefix
        end
        give back ncid_prefix_or_mask_value(cidr_field, wildcard)
    end

    to ncid_cidr_field_agrees(cidr_field, prefix, wildcard, depth, work)
        if not ncid_work_spend(work) then
            give back no
        end
        set ncid_cfa_derived to ncid_cidr_field_prefix(cidr_field, wildcard, depth, work)
        if ncid_cfa_derived is nothing then
            give back no
        end
        if ncid_cfa_derived == prefix then
            give back yes
        end
        give back no
    end

    to ncid_host_count(prefix)
        if not ncid_is_integer(prefix) then
            give back 0
        end
        if prefix < 0 or prefix > 32 then
            give back 0
        end
        give back NCID_HOST_COUNTS[32 - math.floor(prefix)]
    end

    to ncid_mask_u32(prefix)
        set ncid_mask_hosts to ncid_host_count(prefix)
        give back math.floor(4294967295 - (ncid_mask_hosts - 1))
    end

    to ncid_build_cidr(ip_value, prefix)
        if not ncid_is_integer(ip_value) then
            give back nothing
        end
        if ip_value < 0 or ip_value > 4294967295 then
            give back nothing
        end
        set ip_value to math.floor(ip_value)
        set ncid_build_prefix to ncid_prefix_value(prefix)
        if ncid_build_prefix is nothing then
            give back nothing
        end
        set prefix to ncid_build_prefix
        set ncid_build_hosts to ncid_host_count(prefix)
        set ncid_build_network to math.floor(ip_value - (ip_value % ncid_build_hosts))
        set ncid_build_broadcast to math.floor(ncid_build_network + ncid_build_hosts - 1)
        set ncid_build_mask to ncid_mask_u32(prefix)
        set ncid_build_hostmask to math.floor(4294967295 - ncid_build_mask)
        set ncid_build_ip_octets to [math.floor(ip_value / 16777216) % 256, math.floor(ip_value / 65536) % 256, math.floor(ip_value / 256) % 256, math.floor(ip_value % 256)]
        set ncid_build_network_octets to [math.floor(ncid_build_network / 16777216) % 256, math.floor(ncid_build_network / 65536) % 256, math.floor(ncid_build_network / 256) % 256, math.floor(ncid_build_network % 256)]
        set ncid_build_broadcast_octets to [math.floor(ncid_build_broadcast / 16777216) % 256, math.floor(ncid_build_broadcast / 65536) % 256, math.floor(ncid_build_broadcast / 256) % 256, math.floor(ncid_build_broadcast % 256)]
        set ncid_build_mask_octets to [math.floor(ncid_build_mask / 16777216) % 256, math.floor(ncid_build_mask / 65536) % 256, math.floor(ncid_build_mask / 256) % 256, math.floor(ncid_build_mask % 256)]
        set ncid_build_hostmask_octets to [math.floor(ncid_build_hostmask / 16777216) % 256, math.floor(ncid_build_hostmask / 65536) % 256, math.floor(ncid_build_hostmask / 256) % 256, math.floor(ncid_build_hostmask % 256)]
        set ncid_build_ip_text to ncid_u32_text_fast(ip_value)
        set ncid_build_network_text to ncid_u32_text_fast(ncid_build_network)
        set ncid_build_broadcast_text to ncid_u32_text_fast(ncid_build_broadcast)
        set ncid_build_mask_text to ncid_u32_text_fast(ncid_build_mask)
        set ncid_build_hostmask_text to ncid_u32_text_fast(ncid_build_hostmask)
        set ncid_build_canonical to no
        if ncid_build_network == ip_value then
            set ncid_build_canonical to yes
        end
        give back {
            ip: ncid_build_ip_octets,
            octets: ncid_copy_octets(ncid_build_ip_octets),
            address: ncid_build_ip_text,
            prefix: prefix,
            prefix_len: prefix,
            network: ncid_build_network_text,
            network_addr: ncid_build_network_text,
            network_octets: ncid_build_network_octets,
            network_u32: ncid_build_network,
            broadcast: ncid_build_broadcast_text,
            broadcast_addr: ncid_build_broadcast_text,
            broadcast_octets: ncid_build_broadcast_octets,
            broadcast_u32: ncid_build_broadcast,
            mask: ncid_build_mask_text,
            netmask: ncid_build_mask_text,
            mask_octets: ncid_build_mask_octets,
            mask_u32: ncid_build_mask,
            host_mask: ncid_build_hostmask_text,
            hostmask: ncid_build_hostmask_text,
            host_mask_octets: ncid_build_hostmask_octets,
            host_mask_u32: ncid_build_hostmask,
            size: ncid_build_hosts,
            num_addresses: ncid_build_hosts,
            canonical: ncid_build_canonical,
            cidr: ncid_build_network_text + "/" + to_text(prefix)
        }
    end

    to ncid_fast_match(actual, expected)
        if is_text(actual) then
            if not is_text(expected) then
                give back no
            end
            if length(actual) != length(expected) then
                give back no
            end
        end
        if is_list(actual) then
            if not is_list(expected) then
                give back no
            end
            if length(actual) != length(expected) then
                give back no
            end
        end
        if actual is expected then
            give back yes
        end
        give back no
    end

    to ncid_fast_canonical_block(record, snap)
        // Recognizes the exact 25-field block shape returned by parse_cidr.
        // Every derived field is checked against a fresh computation, so a
        // forged record with the same key set but any corrupted alias or
        // computed value is rejected rather than trusted. Width comes from the
        // already-charged snapshot instead of another unbounded keys() call.
        if not is_record(record) then
            give back NCID_NOT_CANONICAL
        end
        if snap is nothing then
            give back NCID_NOT_CANONICAL
        end
        if not snap.present or snap.too_wide then
            give back nothing
        end
        if snap.count != 25 then
            give back NCID_NOT_CANONICAL
        end
        if record.ip is nothing or record.octets is nothing or record.address is nothing or record.prefix is nothing or record.prefix_len is nothing or record.network is nothing or record.network_addr is nothing or record.network_octets is nothing or record.network_u32 is nothing or record.broadcast is nothing or record.broadcast_addr is nothing or record.broadcast_octets is nothing or record.broadcast_u32 is nothing or record.mask is nothing or record.netmask is nothing or record.mask_octets is nothing or record.mask_u32 is nothing or record.host_mask is nothing or record.hostmask is nothing or record.host_mask_octets is nothing or record.host_mask_u32 is nothing or record.size is nothing or record.num_addresses is nothing or record.cidr is nothing then
            give back NCID_NOT_CANONICAL
        end
        if record.canonical is nothing then
            give back NCID_NOT_CANONICAL
        end
        set ncid_fcb_ip_u32 to ncid_octets_to_u32(record.ip)
        if ncid_fcb_ip_u32 is nothing then
            give back nothing
        end
        set ncid_fcb_prefix to ncid_prefix_value(record.prefix)
        if ncid_fcb_prefix is nothing then
            give back nothing
        end
        set ncid_fcb_expected to ncid_build_cidr(ncid_fcb_ip_u32, ncid_fcb_prefix)
        if ncid_fcb_expected is nothing then
            give back nothing
        end
        if not ncid_fast_match(record.ip, ncid_fcb_expected.ip) then
            give back nothing
        end
        if not ncid_fast_match(record.octets, ncid_fcb_expected.octets) then
            give back nothing
        end
        if not ncid_fast_match(record.address, ncid_fcb_expected.address) then
            give back nothing
        end
        if not ncid_fast_match(record.prefix, ncid_fcb_expected.prefix) then
            give back nothing
        end
        if not ncid_fast_match(record.prefix_len, ncid_fcb_expected.prefix_len) then
            give back nothing
        end
        if not ncid_fast_match(record.network, ncid_fcb_expected.network) then
            give back nothing
        end
        if not ncid_fast_match(record.network_addr, ncid_fcb_expected.network_addr) then
            give back nothing
        end
        if not ncid_fast_match(record.network_octets, ncid_fcb_expected.network_octets) then
            give back nothing
        end
        if not ncid_fast_match(record.network_u32, ncid_fcb_expected.network_u32) then
            give back nothing
        end
        if not ncid_fast_match(record.broadcast, ncid_fcb_expected.broadcast) then
            give back nothing
        end
        if not ncid_fast_match(record.broadcast_addr, ncid_fcb_expected.broadcast_addr) then
            give back nothing
        end
        if not ncid_fast_match(record.broadcast_octets, ncid_fcb_expected.broadcast_octets) then
            give back nothing
        end
        if not ncid_fast_match(record.broadcast_u32, ncid_fcb_expected.broadcast_u32) then
            give back nothing
        end
        if not ncid_fast_match(record.mask, ncid_fcb_expected.mask) then
            give back nothing
        end
        if not ncid_fast_match(record.netmask, ncid_fcb_expected.netmask) then
            give back nothing
        end
        if not ncid_fast_match(record.mask_octets, ncid_fcb_expected.mask_octets) then
            give back nothing
        end
        if not ncid_fast_match(record.mask_u32, ncid_fcb_expected.mask_u32) then
            give back nothing
        end
        if not ncid_fast_match(record.host_mask, ncid_fcb_expected.host_mask) then
            give back nothing
        end
        if not ncid_fast_match(record.hostmask, ncid_fcb_expected.hostmask) then
            give back nothing
        end
        if not ncid_fast_match(record.host_mask_octets, ncid_fcb_expected.host_mask_octets) then
            give back nothing
        end
        if not ncid_fast_match(record.host_mask_u32, ncid_fcb_expected.host_mask_u32) then
            give back nothing
        end
        if not ncid_fast_match(record.size, ncid_fcb_expected.size) then
            give back nothing
        end
        if not ncid_fast_match(record.num_addresses, ncid_fcb_expected.num_addresses) then
            give back nothing
        end
        if not ncid_fast_match(record.canonical, ncid_fcb_expected.canonical) then
            give back nothing
        end
        if not ncid_fast_match(record.cidr, ncid_fcb_expected.cidr) then
            give back nothing
        end
        give back ncid_fcb_expected
    end

    to ncid_parse_cidr_value(value, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back nothing
        end
        if not ncid_work_spend(work) then
            give back nothing
        end
        if is_record(value) then
            set ncid_pcv_snap to ncid_record_snapshot(value, work)
            if not ncid_pcv_snap.present or ncid_pcv_snap.too_wide then
                give back nothing
            end
            set ncid_pcv_key to {kind: "parse_cidr", depth: depth, wildcard: ncid_wildcard_enabled(wildcard), value: [ncid_pcv_snap.names, ncid_pcv_snap.values]}
            set ncid_pcv_hit to ncid_work_memo_get(work, ncid_pcv_key)
            if ncid_pcv_hit.found then
                give back ncid_pcv_hit.value
            end
            set ncid_pcv_result to ncid_parse_cidr_value_core(value, wildcard, depth, work, ncid_pcv_snap)
            ncid_work_memo_put(work, ncid_pcv_key, ncid_pcv_result)
            give back ncid_pcv_result
        end
        give back ncid_parse_cidr_value_core(value, wildcard, depth, work, nothing)
    end

    to ncid_parse_cidr_value_core(value, wildcard, depth, work, snap)
        if is_record(value) then
            if snap is nothing then
                give back nothing
            end
            set ncid_cv_snap to snap
            if not ncid_cv_snap.present or ncid_cv_snap.too_wide then
                give back nothing
            end
            set ncid_cv_fast to ncid_fast_canonical_block(value, ncid_cv_snap)
            if not (ncid_cv_fast is NCID_NOT_CANONICAL) then
                if ncid_cv_fast is nothing then
                    give back nothing
                end
                give back ncid_cv_fast
            end
            if not ncid_record_fields_consistent_with(value, ncid_cv_snap, wildcard, depth, work) then
                give back nothing
            end
            set ncid_cv_ip to ncid_snapshot_field_any(ncid_cv_snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_cv_ip) then
                give back nothing
            end
            if ncid_cv_ip is nothing then
                set ncid_cv_cidr_only to ncid_snapshot_field_any(ncid_cv_snap, ["cidr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_cv_cidr_only) then
                    give back nothing
                end
                if ncid_cv_cidr_only is nothing then
                    give back nothing
                end
                if ncid_is_integer(ncid_cv_cidr_only) then
                    give back nothing
                end
                set ncid_cv_only_prefix to ncid_snapshot_field_any(ncid_cv_snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
                if ncid_is_exhausted_marker(ncid_cv_only_prefix) then
                    give back nothing
                end
                if ncid_cv_only_prefix is nothing then
                    give back ncid_parse_cidr_value(ncid_cv_cidr_only, wildcard, depth + 1, work)
                end
                set ncid_cv_only_prefix_value to ncid_prefix_or_mask_value(ncid_cv_only_prefix, wildcard)
                if ncid_cv_only_prefix_value is nothing then
                    give back nothing
                end
                give back ncid_resolve_cidr(ncid_cv_cidr_only, ncid_cv_only_prefix_value, wildcard, depth + 1, work)
            end
            set ncid_cv_prefix to ncid_snapshot_field_any(ncid_cv_snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
            if ncid_is_exhausted_marker(ncid_cv_prefix) then
                give back nothing
            end
            if ncid_cv_prefix is nothing then
                set ncid_cv_cidr_field to ncid_snapshot_field_any(ncid_cv_snap, ["cidr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_cv_cidr_field) then
                    give back nothing
                end
                if ncid_cv_cidr_field is nothing then
                    give back ncid_parse_cidr_value(ncid_cv_ip, wildcard, depth + 1, work)
                end
                set ncid_cv_cidr_field_prefix to ncid_cidr_field_prefix(ncid_cv_cidr_field, wildcard, depth + 1, work)
                if ncid_cv_cidr_field_prefix is nothing then
                    give back nothing
                end
                set ncid_cv_prefix to ncid_cv_cidr_field_prefix
            end
            set ncid_cv_prefix_value to ncid_prefix_or_mask_value(ncid_cv_prefix, wildcard)
            if ncid_cv_prefix_value is nothing then
                give back nothing
            end
            set ncid_cv_record_cidr to ncid_snapshot_field_any(ncid_cv_snap, ["cidr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_cv_record_cidr) then
                give back nothing
            end
            if not (ncid_cv_record_cidr is nothing) then
                if not ncid_cidr_field_agrees(ncid_cv_record_cidr, ncid_cv_prefix_value, wildcard, depth + 1, work) then
                    give back nothing
                end
            end
            set ncid_cv_prefix_fresh to ncid_snapshot_field_any(ncid_cv_snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
            if ncid_is_exhausted_marker(ncid_cv_prefix_fresh) then
                give back nothing
            end
            if ncid_cv_prefix_fresh is nothing then
                set ncid_cv_cidr_fresh to ncid_snapshot_field_any(ncid_cv_snap, ["cidr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_cv_cidr_fresh) then
                    give back nothing
                end
                set ncid_cv_prefix_fresh to ncid_cidr_field_prefix(ncid_cv_cidr_fresh, wildcard, depth + 1, work)
                if ncid_cv_prefix_fresh is nothing then
                    give back nothing
                end
            end
            set ncid_cv_prefix_value to ncid_prefix_or_mask_value(ncid_cv_prefix_fresh, wildcard)
            if ncid_cv_prefix_value is nothing then
                give back nothing
            end
            set ncid_cv_resolved to ncid_resolve_cidr(ncid_cv_ip, ncid_cv_prefix_value, wildcard, depth + 1, work)
            if ncid_cv_resolved is nothing then
                give back nothing
            end
            give back ncid_cv_resolved
        end
        if is_list(value) then
            if length(value) == 4 then
                set ncid_cv_list_u32 to ncid_octets_to_u32(value)
                if ncid_cv_list_u32 is nothing then
                    give back nothing
                end
                give back ncid_build_cidr(ncid_cv_list_u32, 32)
            end
            if length(value) == 2 then
                set ncid_cv_list_prefix to ncid_prefix_or_mask_value(value[1], wildcard)
                if ncid_cv_list_prefix is nothing then
                    give back nothing
                end
                give back ncid_resolve_cidr(value[0], ncid_cv_list_prefix, wildcard, depth + 1, work)
            end
            give back nothing
        end
        if ncid_is_integer(value) then
            if value < 0 or value > 4294967295 then
                give back nothing
            end
            give back ncid_build_cidr(value, 32)
        end
        if not is_text(value) then
            give back nothing
        end
        if length(value) > NCID_MAX_RAW_TEXT then
            give back nothing
        end
        set ncid_cv_text to ncid_trim_ascii(value)
        if length(ncid_cv_text) == 0 then
            give back nothing
        end
        if length(ncid_cv_text) > NCID_MAX_TEXT then
            give back nothing
        end
        set ncid_cv_slash to text.index_of(ncid_cv_text, "/")
        if ncid_cv_slash is nothing then
            set ncid_cv_plain_u32 to ncid_ip_to_u32(ncid_cv_text, wildcard, depth + 1, work)
            if ncid_cv_plain_u32 is nothing then
                give back nothing
            end
            give back ncid_build_cidr(ncid_cv_plain_u32, 32)
        end
        set ncid_cv_ip_text to text.slice(ncid_cv_text, 0, ncid_cv_slash)
        set ncid_cv_prefix_text to text.slice(ncid_cv_text, ncid_cv_slash + 1, length(ncid_cv_text) - ncid_cv_slash - 1)
        set ncid_cv_prefix_text to ncid_trim_ascii(ncid_cv_prefix_text)
        if length(ncid_cv_prefix_text) == 0 then
            give back nothing
        end
        if text.index_of(ncid_cv_prefix_text, "/") is not nothing then
            give back nothing
        end
        set ncid_cv_slash_u32 to ncid_ip_to_u32(ncid_cv_ip_text, wildcard, depth + 1, work)
        if ncid_cv_slash_u32 is nothing then
            give back nothing
        end
        set ncid_cv_slash_prefix to ncid_prefix_value(ncid_cv_prefix_text)
        if ncid_cv_slash_prefix is nothing then
            set ncid_cv_mask_octets to ncid_parse_ipv4_text(ncid_cv_prefix_text)
            if ncid_cv_mask_octets is nothing then
                give back nothing
            end
            set ncid_cv_mask_u32 to ncid_octets_to_u32(ncid_cv_mask_octets)
            if ncid_cv_mask_u32 is nothing then
                give back nothing
            end
            if ncid_wildcard_enabled(wildcard) then
                set ncid_cv_slash_prefix to ncid_prefix_from_mask(4294967295 - ncid_cv_mask_u32)
                if ncid_cv_slash_prefix is nothing then
                    set ncid_cv_slash_prefix to ncid_prefix_from_mask(ncid_cv_mask_u32)
                end
            else
                set ncid_cv_slash_prefix to ncid_prefix_from_mask_or_host(ncid_cv_mask_u32)
            end
            if ncid_cv_slash_prefix is nothing then
                give back nothing
            end
        end
        give back ncid_build_cidr(ncid_cv_slash_u32, ncid_cv_slash_prefix)
    end

    to ncid_resolve_cidr(value, prefix, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back nothing
        end
        if not ncid_work_spend(work) then
            give back nothing
        end
        if not (prefix is nothing) then
            set ncid_rc_prefix to ncid_prefix_or_mask_value(prefix, wildcard)
            if ncid_rc_prefix is nothing then
                give back nothing
            end
            if is_record(value) then
                set ncid_rc_snap to ncid_record_snapshot(value, work)
                if not ncid_rc_snap.present or ncid_rc_snap.too_wide then
                    give back nothing
                end
                set ncid_rc_fast to ncid_fast_canonical_block(value, ncid_rc_snap)
                if not (ncid_rc_fast is NCID_NOT_CANONICAL) then
                    if ncid_rc_fast is nothing then
                        give back nothing
                    end
                    if ncid_rc_fast.prefix != ncid_rc_prefix then
                        give back nothing
                    end
                    give back ncid_rc_fast
                end
                if not ncid_record_fields_consistent_with(value, ncid_rc_snap, wildcard, depth, work) then
                    give back nothing
                end
                set ncid_rc_record_ip to ncid_snapshot_field_any(ncid_rc_snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_rc_record_ip) then
                    give back nothing
                end
                if ncid_rc_record_ip is nothing then
                    set ncid_rc_record_cidr to ncid_snapshot_field_any(ncid_rc_snap, ["cidr"], nothing, work)
                    if ncid_is_exhausted_marker(ncid_rc_record_cidr) then
                        give back nothing
                    end
                    if ncid_rc_record_cidr is nothing then
                        give back nothing
                    end
                    if ncid_is_integer(ncid_rc_record_cidr) then
                        give back nothing
                    end
                    set ncid_rc_only_prefix to ncid_snapshot_field_any(ncid_rc_snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
                    if ncid_is_exhausted_marker(ncid_rc_only_prefix) then
                        give back nothing
                    end
                    if not (ncid_rc_only_prefix is nothing) then
                        set ncid_rc_only_prefix_value to ncid_prefix_or_mask_value(ncid_rc_only_prefix, wildcard)
                        if ncid_rc_only_prefix_value is nothing then
                            give back nothing
                        end
                        set ncid_rc_prefix to ncid_prefix_or_mask_value(prefix, wildcard)
                        if ncid_rc_only_prefix_value != ncid_rc_prefix then
                            give back nothing
                        end
                    end
                    set ncid_rc_prefix to ncid_prefix_or_mask_value(prefix, wildcard)
                    if ncid_rc_prefix is nothing then
                        give back nothing
                    end
                    give back ncid_resolve_cidr(ncid_rc_record_cidr, ncid_rc_prefix, wildcard, depth + 1, work)
                end
                set ncid_rc_record_prefix to ncid_snapshot_field_any(ncid_rc_snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
                if ncid_is_exhausted_marker(ncid_rc_record_prefix) then
                    give back nothing
                end
                if ncid_rc_record_prefix is nothing then
                    set ncid_rc_record_cidr_field to ncid_snapshot_field_any(ncid_rc_snap, ["cidr"], nothing, work)
                    if ncid_is_exhausted_marker(ncid_rc_record_cidr_field) then
                        give back nothing
                    end
                    if not (ncid_rc_record_cidr_field is nothing) then
                        set ncid_rc_record_prefix to ncid_cidr_field_prefix(ncid_rc_record_cidr_field, wildcard, depth + 1, work)
                        if ncid_rc_record_prefix is nothing then
                            give back nothing
                        end
                    end
                end
                if not (ncid_rc_record_prefix is nothing) then
                    set ncid_rc_record_prefix_value to ncid_prefix_or_mask_value(ncid_rc_record_prefix, wildcard)
                    if ncid_rc_record_prefix_value is nothing then
                        give back nothing
                    end
                    set ncid_rc_prefix to ncid_prefix_or_mask_value(prefix, wildcard)
                    if ncid_rc_prefix is nothing then
                        give back nothing
                    end
                    if ncid_rc_record_prefix_value != ncid_rc_prefix then
                        give back nothing
                    end
                end
                set ncid_rc_record_cidr_value to ncid_snapshot_field_any(ncid_rc_snap, ["cidr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_rc_record_cidr_value) then
                    give back nothing
                end
                if not (ncid_rc_record_cidr_value is nothing) then
                    set ncid_rc_prefix to ncid_prefix_or_mask_value(prefix, wildcard)
                    if ncid_rc_prefix is nothing then
                        give back nothing
                    end
                    if not ncid_cidr_field_agrees(ncid_rc_record_cidr_value, ncid_rc_prefix, wildcard, depth + 1, work) then
                        give back nothing
                    end
                end
                set ncid_rc_prefix to ncid_prefix_or_mask_value(prefix, wildcard)
                if ncid_rc_prefix is nothing then
                    give back nothing
                end
                give back ncid_resolve_cidr(ncid_rc_record_ip, ncid_rc_prefix, wildcard, depth + 1, work)
            end
            if is_list(value) then
                if length(value) == 2 then
                    set ncid_rc_list_prefix to ncid_prefix_or_mask_value(value[1], wildcard)
                    if ncid_rc_list_prefix is nothing then
                        give back nothing
                    end
                    if ncid_rc_list_prefix != ncid_rc_prefix then
                        give back nothing
                    end
                    give back ncid_resolve_cidr(value[0], ncid_rc_prefix, wildcard, depth + 1, work)
                end
            end
            if is_text(value) then
                if length(value) > NCID_MAX_RAW_TEXT then
                    give back nothing
                end
                set ncid_rc_text to ncid_trim_ascii(value)
                if length(ncid_rc_text) > NCID_MAX_TEXT then
                    give back nothing
                end
                if text.index_of(ncid_rc_text, "/") is not nothing then
                    set ncid_rc_embedded to ncid_parse_cidr_value(ncid_rc_text, wildcard, depth + 1, work)
                    if ncid_rc_embedded is nothing then
                        give back nothing
                    end
                    set ncid_rc_prefix to ncid_prefix_or_mask_value(prefix, wildcard)
                    if ncid_rc_prefix is nothing then
                        give back nothing
                    end
                    if ncid_rc_embedded.prefix != ncid_rc_prefix then
                        give back nothing
                    end
                    give back ncid_rc_embedded
                end
            end
            set ncid_rc_ip to ncid_ip_to_u32(value, wildcard, depth + 1, work)
            if ncid_rc_ip is nothing then
                give back nothing
            end
            give back ncid_build_cidr(ncid_rc_ip, ncid_rc_prefix)
        end
        give back ncid_parse_cidr_value(value, wildcard, depth, work)
    end

    to ncid_parse_ip_value(value, wildcard, depth, work)
        if depth > NCID_MAX_DEPTH then
            give back nothing
        end
        if not ncid_work_spend(work) then
            give back nothing
        end
        if is_record(value) then
            set ncid_pip_snap to ncid_record_snapshot(value, work)
            if not ncid_pip_snap.present or ncid_pip_snap.too_wide then
                give back nothing
            end
            set ncid_pip_fast to ncid_fast_canonical_block(value, ncid_pip_snap)
            if not (ncid_pip_fast is NCID_NOT_CANONICAL) then
                if ncid_pip_fast is nothing then
                    give back nothing
                end
                give back ncid_copy_octets(ncid_pip_fast.ip)
            end
            if not ncid_record_fields_consistent_with(value, ncid_pip_snap, wildcard, depth, work) then
                give back nothing
            end
            set ncid_pip_record to ncid_snapshot_field_any(ncid_pip_snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_pip_record) then
                give back nothing
            end
            if ncid_pip_record is nothing then
                set ncid_pip_record to ncid_snapshot_field_any(ncid_pip_snap, ["cidr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_pip_record) then
                    give back nothing
                end
                if ncid_pip_record is nothing then
                    give back nothing
                end
                if ncid_is_integer(ncid_pip_record) then
                    give back nothing
                end
            end
            give back ncid_parse_ip_value(ncid_pip_record, wildcard, depth + 1, work)
        end
        if is_list(value) then
            if length(value) == 2 then
                set ncid_pip_block to ncid_parse_cidr_value(value, wildcard, depth + 1, work)
                if ncid_pip_block is nothing then
                    give back nothing
                end
                give back ncid_pip_block.ip
            end
        end
        if not is_text(value) then
            set ncid_pip_u32 to ncid_ip_to_u32(value, wildcard, depth + 1, work)
            if ncid_pip_u32 is nothing then
                give back nothing
            end
            give back ncid_u32_to_octets(ncid_pip_u32)
        end
        if length(value) > NCID_MAX_RAW_TEXT then
            give back nothing
        end
        set ncid_pip_text to ncid_trim_ascii(value)
        if length(ncid_pip_text) == 0 then
            give back nothing
        end
        if length(ncid_pip_text) > NCID_MAX_TEXT then
            give back nothing
        end
        set ncid_pip_slash to text.index_of(ncid_pip_text, "/")
        if ncid_pip_slash is nothing then
            give back ncid_parse_ipv4_text(ncid_pip_text)
        end
        set ncid_pip_cidr to ncid_parse_cidr_value(ncid_pip_text, wildcard, depth + 1, work)
        if ncid_pip_cidr is nothing then
            give back nothing
        end
        give back ncid_pip_cidr.ip
    end

    to ncid_parse_ip_entry(value, prefix, wildcard, work)
        to ncid_pi_cache_spend()
            give back ncid_work_spend(work)
        end
        if not ncid_work_spend(work) then
            give back nothing
        end
        set ncid_pi_record_prefix_value to nothing
        set ncid_pi_record_cidr_values to []
        set ncid_pi_depth to 0
        while is_record(value)
            set ncid_pi_depth to ncid_pi_depth + 1
            if ncid_pi_depth > NCID_MAX_DEPTH then
                give back nothing
            end
            if not ncid_work_spend(work) then
                give back nothing
            end
            set ncid_pi_snap to ncid_record_snapshot(value, work)
            if not ncid_record_fields_consistent_with(value, ncid_pi_snap, wildcard, ncid_pi_depth, work) then
                give back nothing
            end
            set ncid_pi_record_ip to ncid_snapshot_field_any(ncid_pi_snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_pi_record_ip) then
                give back nothing
            end
            if ncid_pi_record_ip is nothing then
                set ncid_pi_record_ip to ncid_snapshot_field_any(ncid_pi_snap, ["cidr"], nothing, work)
                if ncid_is_exhausted_marker(ncid_pi_record_ip) then
                    give back nothing
                end
                if ncid_pi_record_ip is nothing then
                    give back nothing
                end
                if ncid_is_integer(ncid_pi_record_ip) then
                    give back nothing
                end
            end
            set ncid_pi_record_cidr_field to ncid_snapshot_field_any(ncid_pi_snap, ["cidr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_pi_record_cidr_field) then
                give back nothing
            end
            if not (ncid_pi_record_cidr_field is nothing) then
                set ncid_pi_cidr_container to no
                if is_record(ncid_pi_record_cidr_field) or is_list(ncid_pi_record_cidr_field) or is_record(ncid_pi_record_ip) or is_list(ncid_pi_record_ip) then
                    set ncid_pi_cidr_container to yes
                end
                if ncid_pi_cidr_container then
                    if not ncid_bounded_value_equal(ncid_pi_record_cidr_field, ncid_pi_record_ip, ncid_pi_cache_spend) then
                        set ncid_pi_record_cidr_values to push(ncid_pi_record_cidr_values, ncid_pi_record_cidr_field)
                    end
                else
                    if ncid_pi_record_cidr_field != ncid_pi_record_ip then
                        set ncid_pi_record_cidr_values to push(ncid_pi_record_cidr_values, ncid_pi_record_cidr_field)
                    end
                end
            end
            set ncid_pi_record_prefix to ncid_snapshot_field_any(ncid_pi_snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
            if ncid_is_exhausted_marker(ncid_pi_record_prefix) then
                give back nothing
            end
            if not (ncid_pi_record_prefix is nothing) then
                set ncid_pi_record_prefix_candidate to ncid_prefix_or_mask_value(ncid_pi_record_prefix, wildcard)
                if ncid_pi_record_prefix_candidate is nothing then
                    give back nothing
                end
                if not (ncid_pi_record_prefix_value is nothing) then
                    if ncid_pi_record_prefix_value != ncid_pi_record_prefix_candidate then
                        give back nothing
                    end
                end
                set ncid_pi_record_prefix_value to ncid_pi_record_prefix_candidate
            end
            set value to ncid_pi_record_ip
        end
        set ncid_pi_effective_prefix to nothing
        if not (prefix is nothing) then
            set ncid_pi_prefix to ncid_prefix_or_mask_value(prefix, wildcard)
            if ncid_pi_prefix is nothing then
                give back nothing
            end
            if not (ncid_pi_record_prefix_value is nothing) then
                if ncid_pi_record_prefix_value != ncid_pi_prefix then
                    give back nothing
                end
            end
            set ncid_pi_effective_prefix to ncid_pi_prefix
        end
        if ncid_pi_effective_prefix is nothing then
            set ncid_pi_effective_prefix to ncid_pi_record_prefix_value
        end
        if ncid_pi_effective_prefix is nothing then
            if is_text(value) then
                if length(value) <= NCID_MAX_RAW_TEXT then
                    set ncid_pi_embedded_text to ncid_trim_ascii(value)
                    if length(ncid_pi_embedded_text) <= NCID_MAX_TEXT then
                        if text.index_of(ncid_pi_embedded_text, "/") is not nothing then
                            set ncid_pi_embedded_cidr to ncid_parse_cidr_value(ncid_pi_embedded_text, wildcard, ncid_pi_depth + 1, work)
                            if ncid_pi_embedded_cidr is nothing then
                                give back nothing
                            end
                            set ncid_pi_effective_prefix to ncid_pi_embedded_cidr.prefix
                        end
                    end
                end
            end
        end
        if ncid_pi_effective_prefix is nothing then
            if is_list(value) then
                if length(value) == 2 then
                    set ncid_pi_effective_prefix to ncid_prefix_or_mask_value(value[1], wildcard)
                end
            end
        end
        if ncid_pi_effective_prefix is nothing then
            for each ncid_pi_plain_cidr_value in ncid_pi_record_cidr_values
                if not ncid_work_spend(work) then
                    give back nothing
                end
                if ncid_cidr_field_prefix(ncid_pi_plain_cidr_value, wildcard, ncid_pi_depth + 1, work) is nothing then
                    give back nothing
                end
            end
        end
        if not (ncid_pi_effective_prefix is nothing) then
            for each ncid_pi_record_cidr_value in ncid_pi_record_cidr_values
                if not ncid_work_spend(work) then
                    give back nothing
                end
                if not ncid_cidr_field_agrees(ncid_pi_record_cidr_value, ncid_pi_effective_prefix, wildcard, ncid_pi_depth + 1, work) then
                    give back nothing
                end
            end
            if is_text(value) then
                if length(value) > NCID_MAX_RAW_TEXT then
                    give back nothing
                end
                set ncid_pi_text to ncid_trim_ascii(value)
                if length(ncid_pi_text) > NCID_MAX_TEXT then
                    give back nothing
                end
                if text.index_of(ncid_pi_text, "/") is not nothing then
                    set ncid_pi_cidr to ncid_parse_cidr_value(ncid_pi_text, wildcard, ncid_pi_depth + 1, work)
                    if ncid_pi_cidr is nothing then
                        give back nothing
                    end
                    if ncid_pi_cidr.prefix != ncid_pi_effective_prefix then
                        give back nothing
                    end
                    give back ncid_pi_cidr.ip
                end
            end
            if is_list(value) then
                if length(value) == 2 then
                    set ncid_pi_list_prefix to ncid_prefix_or_mask_value(value[1], wildcard)
                    if ncid_pi_list_prefix is nothing then
                        give back nothing
                    end
                    if ncid_pi_list_prefix != ncid_pi_effective_prefix then
                        give back nothing
                    end
                end
            end
        end
        give back ncid_parse_ip_value(value, wildcard, ncid_pi_depth + 1, work)
    end

    to ncid_record_explicit_block(record, snap, wildcard, depth, work)
        // Helpers accept a record as a block when it carries a non-nothing cidr
        // field, a prefix alias field, or an address field that embeds a CIDR
        // or pair block. Bare address records stay rejected, while every
        // explicit block form resolves through parse_cidr_value so bare prefix,
        // mask, hostmask, and integer cidr fields agree across all helpers.
        if not is_record(record) then
            give back nothing
        end
        set ncid_reb_cidr to ncid_snapshot_field_any(snap, ["cidr"], nothing, work)
        if ncid_is_exhausted_marker(ncid_reb_cidr) then
            give back nothing
        end
        set ncid_reb_explicit to no
        if not (ncid_reb_cidr is nothing) then
            set ncid_reb_explicit to yes
        end
        set ncid_reb_addr to ncid_snapshot_field_any(snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
        if ncid_is_exhausted_marker(ncid_reb_addr) then
            give back nothing
        end
        if not (ncid_reb_addr is nothing) then
            set ncid_reb_prefix to ncid_snapshot_field_any(snap, ["prefix", "prefix_len", "prefix_length", "bits"], nothing, work)
            if ncid_is_exhausted_marker(ncid_reb_prefix) then
                give back nothing
            end
            if not (ncid_reb_prefix is nothing) then
                set ncid_reb_explicit to yes
            end
            if is_record(ncid_reb_addr) then
                set ncid_reb_explicit to yes
            end
            if is_list(ncid_reb_addr) then
                if length(ncid_reb_addr) == 2 then
                    set ncid_reb_explicit to yes
                end
            end
            if is_text(ncid_reb_addr) then
                if length(ncid_reb_addr) <= NCID_MAX_RAW_TEXT then
                    if text.index_of(ncid_reb_addr, "/") is not nothing then
                        set ncid_reb_explicit to yes
                    end
                end
            end
        end
        if not ncid_reb_explicit then
            give back nothing
        end
        give back ncid_parse_cidr_value(record, wildcard, depth + 1, work)
    end

    to ncid_u32_to_ip_entry(value, wildcard, work)
        if not ncid_work_spend(work) then
            give back nothing
        end
        if is_record(value) then
            set ncid_u32ip_snap to ncid_record_snapshot(value, work)
            if not ncid_u32ip_snap.present or ncid_u32ip_snap.too_wide then
                give back nothing
            end
            set ncid_u32ip_fast to ncid_fast_canonical_block(value, ncid_u32ip_snap)
            if not (ncid_u32ip_fast is NCID_NOT_CANONICAL) then
                if ncid_u32ip_fast is nothing then
                    give back nothing
                end
                give back ncid_u32ip_fast.address
            end
            if not ncid_record_fields_consistent_with(value, ncid_u32ip_snap, wildcard, 0, work) then
                give back nothing
            end
            set ncid_u32ip_explicit to ncid_record_explicit_block(value, ncid_u32ip_snap, wildcard, 0, work)
            if ncid_u32ip_explicit is nothing then
                give back nothing
            end
            set ncid_u32ip_record_ip to ncid_snapshot_field_any(ncid_u32ip_snap, ["ip", "address", "octets", "addr", "host", "network", "network_addr"], nothing, work)
            if ncid_is_exhausted_marker(ncid_u32ip_record_ip) then
                give back nothing
            end
            if ncid_u32ip_record_ip is nothing then
                give back ncid_u32ip_explicit.address
            end
            if is_list(ncid_u32ip_record_ip) then
                if length(ncid_u32ip_record_ip) == 2 then
                    set ncid_u32ip_pair_block to ncid_parse_cidr_value(ncid_u32ip_record_ip, wildcard, 2, work)
                    if ncid_u32ip_pair_block is nothing then
                        give back nothing
                    end
                    set ncid_u32ip_record_ip to ncid_u32ip_pair_block.ip
                end
            end
            if is_text(ncid_u32ip_record_ip) then
                if length(ncid_u32ip_record_ip) <= NCID_MAX_RAW_TEXT then
                    if text.index_of(ncid_u32ip_record_ip, "/") is not nothing then
                        set ncid_u32ip_text_block to ncid_parse_cidr_value(ncid_u32ip_record_ip, wildcard, 2, work)
                        if ncid_u32ip_text_block is nothing then
                            give back nothing
                        end
                        set ncid_u32ip_record_ip to ncid_u32ip_text_block.ip
                    end
                end
            end
            set ncid_u32ip_u32 to ncid_ip_to_u32(ncid_u32ip_record_ip, wildcard, 2, work)
            if ncid_u32ip_u32 is nothing then
                give back nothing
            end
            give back ncid_u32_to_text(ncid_u32ip_u32)
        end
        give back ncid_u32_to_text(value)
    end

    to ncid_prefix_to_mask_entry(value, wildcard, work)
        if not ncid_work_spend(work) then
            give back nothing
        end
        if is_record(value) then
            set ncid_ptm_snap to ncid_record_snapshot(value, work)
            if not ncid_ptm_snap.present or ncid_ptm_snap.too_wide then
                give back nothing
            end
            set ncid_ptm_fast to ncid_fast_canonical_block(value, ncid_ptm_snap)
            if not (ncid_ptm_fast is NCID_NOT_CANONICAL) then
                if ncid_ptm_fast is nothing then
                    give back nothing
                end
                give back ncid_ptm_fast.mask
            end
            if not ncid_record_fields_consistent_with(value, ncid_ptm_snap, wildcard, 0, work) then
                give back nothing
            end
            set ncid_ptm_explicit to ncid_record_explicit_block(value, ncid_ptm_snap, wildcard, 0, work)
            if ncid_ptm_explicit is nothing then
                give back nothing
            end
            give back ncid_u32_to_text(ncid_mask_u32(ncid_ptm_explicit.prefix))
        end
        set ncid_ptm_prefix to ncid_prefix_value(value)
        if ncid_ptm_prefix is nothing then
            give back nothing
        end
        give back ncid_u32_to_text(ncid_mask_u32(ncid_ptm_prefix))
    end

    to ncid_local_work(limit)
        set ncid_local_budget to NCID_MAX_WORK
        set ncid_local_memo to []
        set ncid_local_memo_budget to NCID_MAX_MEMO_BUDGET
        if not (limit is nothing) then
            if not ncid_is_integer(limit) then
                set ncid_local_budget to 0
            else
                if limit < 0 then
                    set ncid_local_budget to 0
                else
                    if limit < ncid_local_budget then
                        set ncid_local_budget to math.floor(limit)
                    end
                end
            end
        end
        to ncid_local_spend()
            if ncid_local_budget <= 0 then
                give back no
            end
            set ncid_local_budget to ncid_local_budget - 1
            give back yes
        end
        to ncid_local_memo_spend()
            if ncid_local_memo_budget <= 0 then
                give back no
            end
            set ncid_local_memo_budget to ncid_local_memo_budget - 1
            give back yes
        end
        to ncid_local_memo_get(key)
            if not is_record(key) then
                give back {found: no, exhausted: no, value: nothing}
            end
            set ncid_lmg_index to length(ncid_local_memo) - 1
            while ncid_lmg_index >= 0
                if not ncid_local_memo_spend() then
                    give back {found: no, exhausted: yes, value: nothing}
                end
                set ncid_lmg_entry to ncid_local_memo[ncid_lmg_index]
                set ncid_lmg_key to ncid_lmg_entry.key
                if ncid_lmg_key.kind is key.kind then
                    if ncid_lmg_key.depth == key.depth then
                        if ncid_lmg_key.wildcard is key.wildcard then
                            if ncid_bounded_value_equal(ncid_lmg_key.value, key.value, ncid_local_memo_spend) then
                                give back {found: yes, exhausted: no, value: ncid_lmg_entry.value}
                            end
                        end
                    end
                end
                set ncid_lmg_index to ncid_lmg_index - 1
            end
            give back {found: no, exhausted: no, value: nothing}
        end
        to ncid_local_memo_put(key, value)
            if length(ncid_local_memo) >= NCID_MAX_MEMO then
                give back no
            end
            set ncid_local_memo to push(ncid_local_memo, {key: key, value: value})
            give back yes
        end
        give back {spend: ncid_local_spend, memo_get: ncid_local_memo_get, memo_put: ncid_local_memo_put}
    end

    to ncid_local_spend_work(limit)
        set ncid_lsw_budget to NCID_MAX_WORK
        if not (limit is nothing) then
            if not ncid_is_integer(limit) then
                set ncid_lsw_budget to 0
            else
                if limit < 0 then
                    set ncid_lsw_budget to 0
                else
                    if limit < ncid_lsw_budget then
                        set ncid_lsw_budget to math.floor(limit)
                    end
                end
            end
        end
        to ncid_lsw_spend()
            if ncid_lsw_budget <= 0 then
                give back no
            end
            set ncid_lsw_budget to ncid_lsw_budget - 1
            give back yes
        end
        give back ncid_lsw_spend
    end

    to ncid_default_work(value)
        if is_record(value) then
            give back ncid_local_work()
        end
        if is_list(value) then
            if length(value) == 2 then
                if is_record(value[0]) or is_record(value[1]) then
                    give back ncid_local_work()
                end
            end
        end
        give back ncid_local_spend_work()
    end

    to ncid_record_alias_conflict(record, wildcard, depth, work)
        if not ncid_work_spend(work) then
            give back yes
        end
        if not is_record(record) then
            give back yes
        end
        set ncid_rac_snap to ncid_record_snapshot(record, work)
        give back ncid_record_alias_conflict_with(record, ncid_rac_snap, wildcard, depth, work)
    end

    to ncid_record_cidr_wellformed(record, wildcard, depth, work)
        if not ncid_work_spend(work) then
            give back no
        end
        if not is_record(record) then
            give back yes
        end
        set ncid_rcw_snap to ncid_record_snapshot(record, work)
        give back ncid_record_cidr_wellformed_with(record, ncid_rcw_snap, wildcard, depth, work)
    end

    to ncid_record_cidr_conflicts(record, wildcard, depth, work)
        if not ncid_work_spend(work) then
            give back yes
        end
        if not is_record(record) then
            give back no
        end
        set ncid_rcc_snap to ncid_record_snapshot(record, work)
        give back ncid_record_cidr_conflicts_with(record, ncid_rcc_snap, wildcard, depth, work)
    end

    to ncid_record_fields_consistent(record, wildcard, depth, work)
        if not ncid_work_spend(work) then
            give back no
        end
        if not is_record(record) then
            give back yes
        end
        set ncid_rfc_snap to ncid_record_snapshot(record, work)
        give back ncid_record_fields_consistent_with(record, ncid_rfc_snap, wildcard, depth, work)
    end

    to parse_ip(value, prefix, wildcard)
        set ncid_pip_work to ncid_default_work(value)
        set ncid_parse_ip_result to ncid_parse_ip_entry(value, prefix, wildcard, ncid_pip_work)
        give back ncid_parse_ip_result
    end

    to parse_cidr(value, prefix, wildcard)
        set ncid_pc_work to ncid_default_work(value)
        set ncid_parse_cidr_result to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_pc_work)
        give back ncid_parse_cidr_result
    end

    to format_ip(value, wildcard)
        set ncid_fi_work to ncid_default_work(value)
        set ncid_format_u32 to ncid_ip_to_u32(value, wildcard, 0, ncid_fi_work)
        if ncid_format_u32 is nothing then
            give back nothing
        end
        give back ncid_u32_to_text(ncid_format_u32)
    end

    to ip_to_u32(value, wildcard)
        set ncid_iu_work to ncid_default_work(value)
        set ncid_ipu32_result to ncid_ip_to_u32(value, wildcard, 0, ncid_iu_work)
        give back ncid_ipu32_result
    end

    to u32_to_ip(value, wildcard)
        set ncid_ui_work to ncid_default_work(value)
        set ncid_u32ip_result to ncid_u32_to_ip_entry(value, wildcard, ncid_ui_work)
        give back ncid_u32ip_result
    end

    to prefix_to_mask(value, wildcard)
        set ncid_pm_work to ncid_default_work(value)
        set ncid_ptm_result to ncid_prefix_to_mask_entry(value, wildcard, ncid_pm_work)
        give back ncid_ptm_result
    end

    to mask_to_prefix(value, wildcard)
        // Uniform mask-value rule: for every input representation (text,
        // integer, four-octet list, or record), the address value must itself
        // be a contiguous netmask (or hostmask under wildcard) whose prefix is
        // returned. A block's declared prefix is never used as a shortcut, so
        // block-shaped records and plain mask values agree across forms.
        set ncid_mp_work to ncid_default_work(value)
        set ncid_mtp_u32 to ncid_ip_to_u32(value, wildcard, 0, ncid_mp_work)
        if ncid_mtp_u32 is nothing then
            give back nothing
        end
        if ncid_wildcard_enabled(wildcard) then
            set ncid_mtp_wildcard_prefix to ncid_prefix_from_mask(4294967295 - ncid_mtp_u32)
            if not (ncid_mtp_wildcard_prefix is nothing) then
                give back ncid_mtp_wildcard_prefix
            end
        end
        give back ncid_prefix_from_mask_or_host(ncid_mtp_u32)
    end

    to network_addr(value, prefix, wildcard)
        set ncid_na_work to ncid_default_work(value)
        set ncid_na_cidr to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_na_work)
        if ncid_na_cidr is nothing then
            give back nothing
        end
        give back ncid_na_cidr.network
    end

    to broadcast_addr(value, prefix, wildcard)
        set ncid_ba_work to ncid_default_work(value)
        set ncid_ba_cidr to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_ba_work)
        if ncid_ba_cidr is nothing then
            give back nothing
        end
        give back ncid_ba_cidr.broadcast
    end

    to network_addr_u32(value, prefix, wildcard)
        set ncid_nau_work to ncid_default_work(value)
        set ncid_nau_cidr to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_nau_work)
        if ncid_nau_cidr is nothing then
            give back nothing
        end
        give back ncid_nau_cidr.network_u32
    end

    to broadcast_addr_u32(value, prefix, wildcard)
        set ncid_bau_work to ncid_default_work(value)
        set ncid_bau_cidr to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_bau_work)
        if ncid_bau_cidr is nothing then
            give back nothing
        end
        give back ncid_bau_cidr.broadcast_u32
    end

    to network_addr_octets(value, prefix, wildcard)
        set ncid_nao_work to ncid_default_work(value)
        set ncid_nao_cidr to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_nao_work)
        if ncid_nao_cidr is nothing then
            give back nothing
        end
        give back ncid_nao_cidr.network_octets
    end

    to broadcast_addr_octets(value, prefix, wildcard)
        set ncid_bao_work to ncid_default_work(value)
        set ncid_bao_cidr to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_bao_work)
        if ncid_bao_cidr is nothing then
            give back nothing
        end
        give back ncid_bao_cidr.broadcast_octets
    end

    to cidr_to_text(value, prefix, wildcard)
        set ncid_ctt_work to ncid_default_work(value)
        set ncid_ctt_cidr to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_ctt_work)
        if ncid_ctt_cidr is nothing then
            give back nothing
        end
        give back ncid_ctt_cidr.cidr
    end

    to is_valid_cidr(value, prefix, wildcard)
        set ncid_ivc_work to ncid_default_work(value)
        set ncid_ivc_result to ncid_resolve_cidr(value, prefix, wildcard, 0, ncid_ivc_work)
        if ncid_ivc_result is nothing then
            give back no
        end
        give back yes
    end

    to ncid_contains_entry(cidr, address, prefix, wildcard, work)
        if not ncid_work_spend(work) then
            give back no
        end
        set ncid_contains_cidr to ncid_resolve_cidr(cidr, prefix, wildcard, 0, work)
        if ncid_contains_cidr is nothing then
            give back no
        end
        set ncid_contains_is_block to no
        if is_record(address) then
            set ncid_contains_is_block to yes
        end
        if is_list(address) then
            if length(address) == 2 then
                set ncid_contains_is_block to yes
            end
        end
        if is_text(address) then
            if length(address) <= NCID_MAX_RAW_TEXT then
                if text.index_of(address, "/") is not nothing then
                    set ncid_contains_is_block to yes
                end
            end
        end
        if ncid_contains_is_block then
            set ncid_contains_other to ncid_parse_cidr_value(address, wildcard, 0, work)
            if ncid_contains_other is nothing then
                give back no
            end
            if ncid_contains_other.network_u32 >= ncid_contains_cidr.network_u32 and ncid_contains_other.broadcast_u32 <= ncid_contains_cidr.broadcast_u32 then
                give back yes
            end
            give back no
        end
        set ncid_contains_address to ncid_ip_to_u32(address, wildcard, 0, work)
        if ncid_contains_address is nothing then
            give back no
        end
        if ncid_contains_address >= ncid_contains_cidr.network_u32 and ncid_contains_address <= ncid_contains_cidr.broadcast_u32 then
            give back yes
        end
        give back no
    end

    to contains(cidr, address, prefix, wildcard)
        set ncid_co_work to ncid_default_work(cidr)
        if not is_record(ncid_co_work) then
            if is_record(address) then
                set ncid_co_work to ncid_local_work()
            end
        end
        set ncid_contains_result to ncid_contains_entry(cidr, address, prefix, wildcard, ncid_co_work)
        give back ncid_contains_result
    end

    export parse_ip, parse_cidr, contains, network_addr, broadcast_addr
    export format_ip, ip_to_u32, u32_to_ip, prefix_to_mask, mask_to_prefix
    export network_addr_u32, broadcast_addr_u32, network_addr_octets, broadcast_addr_octets
    export cidr_to_text, is_valid_cidr, is_integer
end
