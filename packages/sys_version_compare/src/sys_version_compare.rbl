module sys_version_compare
    constant SVC_ZERO to 48
    constant SVC_COLON to 58
    constant SVC_HYPHEN to 45
    constant SVC_TILDE to 126
    constant SVC_DIGITS_TEXT to "0123456789"
    constant SVC_MAX_SORT_ITEMS to 1000
    constant SVC_MAX_VERSION_LENGTH to 4096
    constant SVC_MAX_SORT_TOTAL_BYTES to 65536
    constant SVC_MAX_SORT_WORK to 500000
    constant SVC_MAX_NORMALIZE_RUNS to 4096

    to _svc_fail(kind, reason)
        assert(no, "sys_version_compare: " + kind + ": " + reason)
        // Defense in depth: assertions can be disabled by a host. Keep a
        // non-elidable failure on the rejected path so guards never fall
        // through into partial results or confusing later operations.
        set svc_fail_guard to [][0]
        give back svc_fail_guard
    end

    to _svc_to_bytes(value, label)
        try
            give back bytes.from_text(value)
        catch problem
            give back _svc_fail("ValueError", label + " is not valid Unicode text")
        end
    end

    to _svc_is_ascii_space(character)
        if character is " " then
            give back yes
        end
        if character is "\t" or character is "\n" or character is "\r" then
            give back yes
        end
        if character is "\u000b" or character is "\u000c" then
            give back yes
        end
        give back no
    end

    to _svc_trim_ascii(value)
        set svc_ta_start to 0
        set svc_ta_end to length(value)
        while svc_ta_start < svc_ta_end
            if not _svc_is_ascii_space(text.slice(value, svc_ta_start, 1)) then
                break
            end
            set svc_ta_start to svc_ta_start + 1
        end
        while svc_ta_end > svc_ta_start
            if not _svc_is_ascii_space(text.slice(value, svc_ta_end - 1, 1)) then
                break
            end
            set svc_ta_end to svc_ta_end - 1
        end
        give back text.slice(value, svc_ta_start, svc_ta_end - svc_ta_start)
    end

    to _svc_require_text(value, label)
        if not is_text(value) then
            give back _svc_fail("TypeError", label + " must be text")
        end
        give back value
    end

    to _svc_check_length(value, label)
        if length(value) > SVC_MAX_VERSION_LENGTH then
            give back _svc_fail("LimitError", label + " exceeds limit of " + to_text(SVC_MAX_VERSION_LENGTH) + " bytes")
        end
        set svc_cl_data to _svc_to_bytes(value, label)
        if length(svc_cl_data) > SVC_MAX_VERSION_LENGTH then
            give back _svc_fail("LimitError", label + " exceeds limit of " + to_text(SVC_MAX_VERSION_LENGTH) + " bytes")
        end
        give back length(svc_cl_data)
    end

    to _svc_is_digit(byte)
        if byte >= 48 and byte <= 57 then
            give back yes
        end
        give back no
    end

    to _svc_is_digit_text(character)
        if length(character) is not 1 then
            give back no
        end
        set svc_idt_data to _svc_to_bytes(character, "character")
        if length(svc_idt_data) is not 1 then
            give back no
        end
        give back _svc_is_digit(svc_idt_data[0])
    end

    to _svc_is_ascii_digits(value)
        if length(value) is 0 then
            give back no
        end
        set svc_iad_index to 0
        while svc_iad_index < length(value)
            if not _svc_is_digit_text(text.slice(value, svc_iad_index, 1)) then
                give back no
            end
            set svc_iad_index to svc_iad_index + 1
        end
        give back yes
    end

    to _svc_is_digit_at(data, index)
        if index < 0 then
            give back no
        end
        if index >= length(data) then
            give back no
        end
        give back _svc_is_digit(data[index])
    end

    to _svc_is_non_digit_at(data, index)
        if index < 0 then
            give back no
        end
        if index >= length(data) then
            give back no
        end
        if _svc_is_digit(data[index]) then
            give back no
        end
        give back yes
    end

    to _svc_is_zero_at(data, index)
        if index < 0 then
            give back no
        end
        if index >= length(data) then
            give back no
        end
        if data[index] is SVC_ZERO then
            give back yes
        end
        give back no
    end

    to _svc_byte_order(byte)
        if byte is SVC_TILDE then
            give back 0 - 1
        end
        if _svc_is_digit(byte) then
            give back 0
        end
        if byte >= 65 and byte <= 90 then
            give back byte
        end
        if byte >= 97 and byte <= 122 then
            give back byte
        end
        give back byte + 256
    end

    to _svc_compare_fragment_data(svc_cf_left, svc_cf_right)
        set svc_cf_i to 0
        set svc_cf_j to 0
        set svc_cf_left_length to length(svc_cf_left)
        set svc_cf_right_length to length(svc_cf_right)
        while svc_cf_i < svc_cf_left_length or svc_cf_j < svc_cf_right_length
            while _svc_is_non_digit_at(svc_cf_left, svc_cf_i) or _svc_is_non_digit_at(svc_cf_right, svc_cf_j)
                set svc_cf_left_order to 0
                if svc_cf_i < svc_cf_left_length then
                    set svc_cf_left_order to _svc_byte_order(svc_cf_left[svc_cf_i])
                end
                set svc_cf_right_order to 0
                if svc_cf_j < svc_cf_right_length then
                    set svc_cf_right_order to _svc_byte_order(svc_cf_right[svc_cf_j])
                end
                if svc_cf_left_order < svc_cf_right_order then
                    give back 0 - 1
                end
                if svc_cf_left_order > svc_cf_right_order then
                    give back 1
                end
                set svc_cf_i to svc_cf_i + 1
                set svc_cf_j to svc_cf_j + 1
            end
            while _svc_is_zero_at(svc_cf_left, svc_cf_i)
                set svc_cf_i to svc_cf_i + 1
            end
            while _svc_is_zero_at(svc_cf_right, svc_cf_j)
                set svc_cf_j to svc_cf_j + 1
            end
            set svc_cf_first_diff to 0
            while _svc_is_digit_at(svc_cf_left, svc_cf_i) and _svc_is_digit_at(svc_cf_right, svc_cf_j)
                if svc_cf_left[svc_cf_i] < svc_cf_right[svc_cf_j] then
                    if svc_cf_first_diff is 0 then
                        set svc_cf_first_diff to 0 - 1
                    end
                end
                if svc_cf_left[svc_cf_i] > svc_cf_right[svc_cf_j] then
                    if svc_cf_first_diff is 0 then
                        set svc_cf_first_diff to 1
                    end
                end
                set svc_cf_i to svc_cf_i + 1
                set svc_cf_j to svc_cf_j + 1
            end
            if _svc_is_digit_at(svc_cf_left, svc_cf_i) then
                give back 1
            end
            if _svc_is_digit_at(svc_cf_right, svc_cf_j) then
                give back 0 - 1
            end
            if svc_cf_first_diff is not 0 then
                give back svc_cf_first_diff
            end
        end
        give back 0
    end

    to _svc_compare_epochs_data(svc_ce_left, svc_ce_right)
        set svc_ce_i to 0
        set svc_ce_j to 0
        while _svc_is_zero_at(svc_ce_left, svc_ce_i)
            set svc_ce_i to svc_ce_i + 1
        end
        while _svc_is_zero_at(svc_ce_right, svc_ce_j)
            set svc_ce_j to svc_ce_j + 1
        end
        set svc_ce_left_length to length(svc_ce_left) - svc_ce_i
        set svc_ce_right_length to length(svc_ce_right) - svc_ce_j
        if svc_ce_left_length < svc_ce_right_length then
            give back 0 - 1
        end
        if svc_ce_left_length > svc_ce_right_length then
            give back 1
        end
        while svc_ce_i < length(svc_ce_left)
            if svc_ce_left[svc_ce_i] < svc_ce_right[svc_ce_j] then
                give back 0 - 1
            end
            if svc_ce_left[svc_ce_i] > svc_ce_right[svc_ce_j] then
                give back 1
            end
            set svc_ce_i to svc_ce_i + 1
            set svc_ce_j to svc_ce_j + 1
        end
        give back 0
    end

    to _svc_parse_version(value)
        set svc_pv_source to _svc_trim_ascii(value)
        set svc_pv_epoch to "0"
        set svc_pv_rest to svc_pv_source
        set svc_pv_colon to text.index_of(svc_pv_source, ":")
        if svc_pv_colon is not nothing then
            if svc_pv_colon > 0 then
                set svc_pv_candidate to text.slice(svc_pv_source, 0, svc_pv_colon)
                if _svc_is_ascii_digits(svc_pv_candidate) then
                    set svc_pv_epoch to svc_pv_candidate
                    set svc_pv_rest to text.slice(svc_pv_source, svc_pv_colon + 1, length(svc_pv_source) - svc_pv_colon - 1)
                end
            end
        end
        set svc_pv_hyphen to text.last_index_of(svc_pv_rest, "-")
        set svc_pv_upstream to svc_pv_rest
        set svc_pv_revision to ""
        if svc_pv_hyphen is not nothing then
            set svc_pv_upstream to text.slice(svc_pv_rest, 0, svc_pv_hyphen)
            set svc_pv_revision to text.slice(svc_pv_rest, svc_pv_hyphen + 1, length(svc_pv_rest) - svc_pv_hyphen - 1)
        end
        give back {epoch: svc_pv_epoch, upstream: svc_pv_upstream, revision: svc_pv_revision}
    end

    to _svc_normalize_fragment(value)
        set svc_nf_length to length(value)
        set svc_nf_parts to []
        set svc_nf_index to 0
        set svc_nf_runs to 0
        while svc_nf_index < svc_nf_length
            set svc_nf_runs to svc_nf_runs + 1
            if svc_nf_runs > SVC_MAX_NORMALIZE_RUNS then
                give back _svc_fail("LimitError", "normalized fragment exceeds run limit of " + to_text(SVC_MAX_NORMALIZE_RUNS))
            end
            set svc_nf_char to text.slice(value, svc_nf_index, 1)
            if _svc_is_digit_text(svc_nf_char) then
                set svc_nf_start to svc_nf_index
                set svc_nf_index to svc_nf_index + 1
                while svc_nf_index < svc_nf_length
                    if not _svc_is_digit_text(text.slice(value, svc_nf_index, 1)) then
                        break
                    end
                    set svc_nf_index to svc_nf_index + 1
                end
                set svc_nf_digit to svc_nf_start
                while svc_nf_digit < svc_nf_index
                    if text.slice(value, svc_nf_digit, 1) is not "0" then
                        break
                    end
                    set svc_nf_digit to svc_nf_digit + 1
                end
                if svc_nf_digit >= svc_nf_index then
                    set svc_nf_parts to push(svc_nf_parts, "0")
                else
                    set svc_nf_parts to push(svc_nf_parts, text.slice(value, svc_nf_digit, svc_nf_index - svc_nf_digit))
                end
            else
                set svc_nf_start to svc_nf_index
                set svc_nf_index to svc_nf_index + 1
                while svc_nf_index < svc_nf_length
                    if _svc_is_digit_text(text.slice(value, svc_nf_index, 1)) then
                        break
                    end
                    set svc_nf_index to svc_nf_index + 1
                end
                set svc_nf_parts to push(svc_nf_parts, text.slice(value, svc_nf_start, svc_nf_index - svc_nf_start))
            end
        end
        if length(svc_nf_parts) is 0 then
            give back "0"
        end
        if length(svc_nf_parts) > 1 then
            set svc_nf_last_part to svc_nf_parts[length(svc_nf_parts) - 1]
            if svc_nf_last_part is "0" then
                set svc_nf_prev_part to svc_nf_parts[length(svc_nf_parts) - 2]
                set svc_nf_prev_last to text.slice(svc_nf_prev_part, length(svc_nf_prev_part) - 1, 1)
                if svc_nf_prev_last is "-" then
                    set svc_nf_trimmed to []
                    set svc_nf_trim_index to 0
                    while svc_nf_trim_index < length(svc_nf_parts) - 1
                        set svc_nf_trimmed to push(svc_nf_trimmed, svc_nf_parts[svc_nf_trim_index])
                        set svc_nf_trim_index to svc_nf_trim_index + 1
                    end
                    set svc_nf_parts to svc_nf_trimmed
                end
            end
        end
        set svc_nf_last_part to svc_nf_parts[length(svc_nf_parts) - 1]
        set svc_nf_last_char to text.slice(svc_nf_last_part, length(svc_nf_last_part) - 1, 1)
        if not _svc_is_digit_text(svc_nf_last_char) then
            if svc_nf_last_char is not "-" then
                set svc_nf_parts to push(svc_nf_parts, "0")
            end
        end
        give back text.join(svc_nf_parts, "")
    end

    to _svc_needs_zero_epoch_prefix(fragment)
        set svc_nz_data to _svc_to_bytes(fragment, "normalized fragment")
        set svc_nz_index to 0
        while svc_nz_index < length(svc_nz_data)
            if not _svc_is_digit(svc_nz_data[svc_nz_index]) then
                break
            end
            set svc_nz_index to svc_nz_index + 1
        end
        if svc_nz_index > 0 and svc_nz_index < length(svc_nz_data) then
            if svc_nz_data[svc_nz_index] is SVC_COLON then
                give back yes
            end
        end
        give back no
    end

    to _svc_prepare_version(value)
        set svc_pp_parsed to _svc_parse_version(value)
        give back {epoch: svc_pp_parsed.epoch, epoch_data: _svc_to_bytes(svc_pp_parsed.epoch, "epoch"), upstream: svc_pp_parsed.upstream, upstream_data: _svc_to_bytes(svc_pp_parsed.upstream, "upstream"), revision: svc_pp_parsed.revision, revision_data: _svc_to_bytes(svc_pp_parsed.revision, "revision")}
    end

    to _svc_prepare_checked(value, label)
        set svc_pc_text to _svc_require_text(value, label)
        set svc_pc_bytes to _svc_check_length(svc_pc_text, label)
        set svc_pc_prepared to _svc_prepare_version(svc_pc_text)
        set svc_pc_prepared.size to svc_pc_bytes
        give back svc_pc_prepared
    end

    to _svc_compare_prepared(first, second)
        set svc_cp_epoch to _svc_compare_epochs_data(first.epoch_data, second.epoch_data)
        if svc_cp_epoch is not 0 then
            give back svc_cp_epoch
        end
        set svc_cp_upstream to _svc_compare_fragment_data(first.upstream_data, second.upstream_data)
        if svc_cp_upstream is not 0 then
            give back svc_cp_upstream
        end
        give back _svc_compare_fragment_data(first.revision_data, second.revision_data)
    end

    to compare_versions(first, second)
        set svc_cv_first to _svc_prepare_checked(first, "first version")
        set svc_cv_second to _svc_prepare_checked(second, "second version")
        give back _svc_compare_prepared(svc_cv_first, svc_cv_second)
    end

    to cmp_equal(first, second)
        if compare_versions(first, second) is 0 then
            give back yes
        end
        give back no
    end

    to cmp_less(first, second)
        if compare_versions(first, second) < 0 then
            give back yes
        end
        give back no
    end

    to cmp_greater(first, second)
        if compare_versions(first, second) > 0 then
            give back yes
        end
        give back no
    end

    to normalize_version(value)
        set svc_nv_text to _svc_require_text(value, "version")
        _svc_check_length(svc_nv_text, "version")
        set svc_nv_parsed to _svc_parse_version(svc_nv_text)
        set svc_nv_epoch to _svc_normalize_fragment(svc_nv_parsed.epoch)
        set svc_nv_upstream to _svc_normalize_fragment(svc_nv_parsed.upstream)
        set svc_nv_revision to _svc_normalize_fragment(svc_nv_parsed.revision)
        set svc_nv_out to svc_nv_upstream
        set svc_nv_upstream_bytes to _svc_to_bytes(svc_nv_upstream, "upstream")
        set svc_nv_upstream_has_hyphen to no
        set svc_nv_index to 0
        while svc_nv_index < length(svc_nv_upstream_bytes)
            if svc_nv_upstream_bytes[svc_nv_index] is SVC_HYPHEN then
                set svc_nv_upstream_has_hyphen to yes
                break
            end
            set svc_nv_index to svc_nv_index + 1
        end
        if svc_nv_revision is not "0" or svc_nv_upstream_has_hyphen then
            set svc_nv_out to svc_nv_out + "-" + svc_nv_revision
        end
        if svc_nv_epoch is not "0" then
            set svc_nv_out to svc_nv_epoch + ":" + svc_nv_out
        else if _svc_needs_zero_epoch_prefix(svc_nv_upstream) then
            set svc_nv_out to "0:" + svc_nv_out
        end
        _svc_check_length(svc_nv_out, "normalized version")
        give back svc_nv_out
    end

    to _svc_sorted_values(entries)
        set svc_svv_out to []
        set svc_svv_index to 0
        while svc_svv_index < length(entries)
            set svc_svv_out to push(svc_svv_out, entries[svc_svv_index].value)
            set svc_svv_index to svc_svv_index + 1
        end
        give back svc_svv_out
    end

    to sort_versions(values)
        if not is_list(values) then
            give back _svc_fail("TypeError", "versions must be a list")
        end
        set svc_sv_count to length(values)
        if svc_sv_count > SVC_MAX_SORT_ITEMS then
            give back _svc_fail("LimitError", "versions list exceeds limit of " + to_text(SVC_MAX_SORT_ITEMS) + " items")
        end
        set svc_sv_current to []
        set svc_sv_total_bytes to 0
        set svc_sv_index to 0
        while svc_sv_index < svc_sv_count
            set svc_sv_label to "version at index " + to_text(svc_sv_index)
            set svc_sv_prepared to _svc_prepare_checked(values[svc_sv_index], svc_sv_label)
            set svc_sv_total_bytes to svc_sv_total_bytes + svc_sv_prepared.size
            if svc_sv_total_bytes > SVC_MAX_SORT_TOTAL_BYTES then
                give back _svc_fail("LimitError", "versions list exceeds aggregate limit of " + to_text(SVC_MAX_SORT_TOTAL_BYTES) + " bytes")
            end
            set svc_sv_current to push(svc_sv_current, {value: values[svc_sv_index], prepared: svc_sv_prepared})
            set svc_sv_index to svc_sv_index + 1
        end
        if svc_sv_count < 2 then
            give back _svc_sorted_values(svc_sv_current)
        end
        set svc_sv_work to 0
        set svc_sv_width to 1
        while svc_sv_width < svc_sv_count
            set svc_sv_merged to []
            set svc_sv_start to 0
            while svc_sv_start < svc_sv_count
                set svc_sv_middle to svc_sv_start + svc_sv_width
                if svc_sv_middle > svc_sv_count then
                    set svc_sv_middle to svc_sv_count
                end
                set svc_sv_stop to svc_sv_start + svc_sv_width + svc_sv_width
                if svc_sv_stop > svc_sv_count then
                    set svc_sv_stop to svc_sv_count
                end
                set svc_sv_left to svc_sv_start
                set svc_sv_right to svc_sv_middle
                while svc_sv_left < svc_sv_middle and svc_sv_right < svc_sv_stop
                    set svc_sv_work to svc_sv_work + svc_sv_current[svc_sv_left].prepared.size + svc_sv_current[svc_sv_right].prepared.size
                    if svc_sv_work > SVC_MAX_SORT_WORK then
                        give back _svc_fail("LimitError", "versions list exceeds sort work limit of " + to_text(SVC_MAX_SORT_WORK) + " bytes")
                    end
                    if _svc_compare_prepared(svc_sv_current[svc_sv_left].prepared, svc_sv_current[svc_sv_right].prepared) <= 0 then
                        set svc_sv_merged to push(svc_sv_merged, svc_sv_current[svc_sv_left])
                        set svc_sv_left to svc_sv_left + 1
                    else
                        set svc_sv_merged to push(svc_sv_merged, svc_sv_current[svc_sv_right])
                        set svc_sv_right to svc_sv_right + 1
                    end
                end
                while svc_sv_left < svc_sv_middle
                    set svc_sv_merged to push(svc_sv_merged, svc_sv_current[svc_sv_left])
                    set svc_sv_left to svc_sv_left + 1
                end
                while svc_sv_right < svc_sv_stop
                    set svc_sv_merged to push(svc_sv_merged, svc_sv_current[svc_sv_right])
                    set svc_sv_right to svc_sv_right + 1
                end
                set svc_sv_start to svc_sv_stop
            end
            set svc_sv_current to svc_sv_merged
            set svc_sv_width to svc_sv_width * 2
        end
        give back _svc_sorted_values(svc_sv_current)
    end
end
