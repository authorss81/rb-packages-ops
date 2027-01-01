// web_accept_language - pure Redblue Accept-Language parsing and negotiation.
//
// Implements a small, hardened negotiator inspired by RFC 9110 qvalues and
// RFC 4647 basic language-range matching. Public functions validate inputs,
// skip malformed entries where specified, and never depend on host FFI.
module web_accept_language
    export parse_accept_language, best_match, best_match_status, rank_languages, rank_languages_status, parse_quality, matches_language, normalize_language_tag

    set wal_max_header_length to 8192
    set wal_max_tag_length to 255
    set wal_max_parts to 256
    set wal_max_entries to 256
    set wal_max_available to 256
    set wal_max_q to 1000
    set wal_max_specificity to 1000
    set wal_max_order to 1000
    set wal_max_ows_padding to 64
    set wal_max_pad_width to 16
    set wal_max_record_fields to 256
    set wal_max_copy_depth to 32
    set wal_max_copy_nodes to 4096
    set wal_max_key_scans to 4096
    set wal_max_key_fields to 4352
    // Maximum comparison work under the public caps is below 256*(8192+256);
    // keep headroom so capped inputs never trigger a header-controlled fallback.
    set wal_max_match_work to 4194304

    to _field(record, key, fallback)
        if is_record(record) then
            // Direct guarded lookup avoids materializing keys(record) for every
            // field read; a missing field or hostile shape falls back safely.
            try
                give back collections.field(record, key)
            catch error
                give back fallback
            end
        end
        give back fallback
    end

    to _num_field_finite(value, fallback, maximum, self_equal, difference_zero)
        // Shared guard decision seam. Production passes the actual self-equality
        // and subtraction probes; tests can inject non-finite classifications
        // deterministically even on runtimes that cannot construct NaN/Inf.
        if not is_number(value) then
            give back fallback
        end
        if self_equal is not yes and self_equal is not no then
            give back fallback
        end
        if difference_zero is not yes and difference_zero is not no then
            give back fallback
        end
        if self_equal is no then
            give back fallback
        end
        if difference_zero is no then
            give back fallback
        end
        // All ranking numerics are bounded non-negative whole numbers:
        // q and specificity in 0..1000, order in 0..1000.
        if value % 1 is not 0 then
            give back fallback
        end
        if value < 0 then
            give back fallback
        end
        if value > maximum then
            give back fallback
        end
        // Normalize whole-valued numbers (for example 1.0) to true integers
        // before they are used in fixed-width sort keys.
        set integer_value to floor(value)
        if integer_value < 0 or integer_value > maximum then
            give back fallback
        end
        give back integer_value
    end

    to _num_field(record, key, fallback, maximum)
        set value to _field(record, key, fallback)
        if not is_number(value) then
            give back fallback
        end
        set self_equal to no
        if value is value then
            set self_equal to yes
        end
        set difference_zero to no
        if value - value is 0 then
            set difference_zero to yes
        end
        give back _num_field_finite(value, fallback, maximum, self_equal, difference_zero)
    end

    to _trim_text(value)
        if not is_text(value) then
            give back ""
        end
        set start to 0
        set finish to length(value)
        while start < finish
            set ch to text.slice(value, start, 1)
            if ch is not " " and ch is not "\t" then
                break
            end
            set start to start + 1
        end
        while finish > start
            set ch to text.slice(value, finish - 1, 1)
            if ch is not " " and ch is not "\t" then
                break
            end
            set finish to finish - 1
        end
        give back text.slice(value, start, finish - start)
    end

    to _pad_int(value, width)
        if not is_number(width) then
            give back ""
        end
        if width is not width then
            give back ""
        end
        if width - width is not 0 then
            give back ""
        end
        if width % 1 is not 0 then
            give back ""
        end
        if width < 1 then
            give back ""
        end
        if width > wal_max_pad_width then
            give back ""
        end
        set whole_width to floor(width)
        if whole_width < 1 or whole_width > wal_max_pad_width then
            give back ""
        end
        if not is_number(value) then
            give back ""
        end
        if value is not value then
            give back ""
        end
        if value - value is not 0 then
            give back ""
        end
        if value % 1 is not 0 then
            give back ""
        end
        if value < 0 then
            give back ""
        end
        // Normalize whole floats (including -0.0) to a true integer before
        // producing the fixed-width text segment.
        set integer_value to floor(value)
        if integer_value < 0 then
            give back ""
        end
        // Explicit magnitude bound: values above float-safe integer range or
        // beyond fixed-width decimal capacity must not be formatted/padded.
        if integer_value > 9007199254740991 then
            give back ""
        end
        set out to to_text(integer_value)
        if length(out) > whole_width then
            give back ""
        end
        set digit_idx to 0
        while digit_idx < length(out)
            set digit_ch to text.slice(out, digit_idx, 1)
            if digit_ch is not "0" and digit_ch is not "1" and digit_ch is not "2" and digit_ch is not "3" and digit_ch is not "4" and digit_ch is not "5" and digit_ch is not "6" and digit_ch is not "7" and digit_ch is not "8" and digit_ch is not "9" then
                give back ""
            end
            set digit_idx to digit_idx + 1
        end
        while length(out) < whole_width
            set out to "0" + out
        end
        if length(out) is not whole_width then
            give back ""
        end
        give back out
    end

    to _is_alpha(ch)
        if ch is nothing then
            give back no
        end
        // Compare the raw character against ASCII letters only. Do not use
        // lowercase() here: Unicode characters such as U+212A KELVIN SIGN
        // fold to ASCII and would otherwise bypass tag validation.
        if ch is "a" or ch is "b" or ch is "c" or ch is "d" or ch is "e" or ch is "f" or ch is "g" or ch is "h" or ch is "i" or ch is "j" or ch is "k" or ch is "l" or ch is "m" or ch is "n" or ch is "o" or ch is "p" or ch is "q" or ch is "r" or ch is "s" or ch is "t" or ch is "u" or ch is "v" or ch is "w" or ch is "x" or ch is "y" or ch is "z" then
            give back yes
        end
        if ch is "A" or ch is "B" or ch is "C" or ch is "D" or ch is "E" or ch is "F" or ch is "G" or ch is "H" or ch is "I" or ch is "J" or ch is "K" or ch is "L" or ch is "M" or ch is "N" or ch is "O" or ch is "P" or ch is "Q" or ch is "R" or ch is "S" or ch is "T" or ch is "U" or ch is "V" or ch is "W" or ch is "X" or ch is "Y" or ch is "Z" then
            give back yes
        end
        give back no
    end

    to _is_digit(ch)
        if ch is "0" or ch is "1" or ch is "2" or ch is "3" or ch is "4" or ch is "5" or ch is "6" or ch is "7" or ch is "8" or ch is "9" then
            give back yes
        end
        give back no
    end

    to _is_alnum(ch)
        if _is_alpha(ch) then
            give back yes
        end
        give back _is_digit(ch)
    end

    // Normalize a language tag for comparison: trim, lowercase, reject invalid chars.
    // Returns "" for invalid/empty tags. "*" is preserved as wildcard.
    to normalize_language_tag(tag)
        if not is_text(tag) then
            give back ""
        end
        // Bound the trim scan before touching attacker-controlled text.
        // Allow max tag length plus max OWS padding on both sides.
        if length(tag) > wal_max_tag_length + wal_max_ows_padding + wal_max_ows_padding then
            give back ""
        end
        set raw to _trim_text(tag)
        if raw is "" then
            give back ""
        end
        if length(raw) > wal_max_tag_length then
            give back ""
        end
        if raw is "*" then
            give back "*"
        end
        set out_parts to []
        set i to 0
        set part_len to 0
        set part_index to 0
        set has_alpha to no
        while i < length(raw)
            set ch to text.slice(raw, i, 1)
            if ch is "-" then
                if part_len is 0 then
                    give back ""
                end
                append("out_parts", "-")
                set part_len to 0
                set part_index to part_index + 1
            else if _is_alnum(ch) then
                if part_len >= 8 then
                    give back ""
                end
                // RFC 4647 language ranges start with an alphabetic primary subtag.
                if part_index is 0 and not _is_alpha(ch) then
                    give back ""
                end
                set lower_ch to lowercase(ch)
                append("out_parts", lower_ch)
                set part_len to part_len + 1
                if _is_alpha(ch) then
                    set has_alpha to yes
                end
            else
                give back ""
            end
            set i to i + 1
        end
        if part_len is 0 then
            give back ""
        end
        if has_alpha is no then
            give back ""
        end
        give back join(out_parts, "")
    end

    // Parse a qvalue string into a number scaled to thousandths (0..1000).
    // Returns -1 for invalid q. RFC 9110 allows 0, 1, 0., 1., 0.xxx, and 1.000
    // (at most three fractional digits; empty fractional part is valid).
    to parse_quality(value)
        if not is_text(value) then
            give back -1
        end
        // Bound the trim scan before touching attacker-controlled text.
        if length(value) > 5 + wal_max_ows_padding then
            give back -1
        end
        set s to _trim_text(value)
        if s is "" then
            give back -1
        end
        if length(s) > 5 then
            give back -1
        end
        set dot to text.index_of(s, ".")
        if dot is nothing then
            // integer form: "0" or "1" only
            if s is "0" then
                give back 0
            end
            if s is "1" then
                give back 1000
            end
            give back -1
        end
        // must have at most one dot and digits around appropriately
        set left to text.slice(s, 0, dot)
        set right_len to length(s) - dot - 1
        set right to text.slice(s, dot + 1, right_len)
        if length(left) is 0 then
            give back -1
        end
        if length(left) > 1 then
            // RFC 9110 qvalue does not allow leading zeroes ("00.5" is invalid).
            give back -1
        end
        if length(right) > 3 then
            give back -1
        end
        // validate digits
        set li to 0
        while li < length(left)
            if not _is_digit(text.slice(left, li, 1)) then
                give back -1
            end
            set li to li + 1
        end
        set ri to 0
        while ri < length(right)
            if not _is_digit(text.slice(right, ri, 1)) then
                give back -1
            end
            set ri to ri + 1
        end
        set int_part to 0
        if length(left) > 0 then
            set int_part to to_number(left)
        end
        if int_part > 1 then
            give back -1
        end
        if length(right) is 0 then
            if int_part is 1 then
                give back 1000
            end
            give back 0
        end
        if int_part is 1 then
            // only 1.0, 1.00, 1.000 allowed
            set rj to 0
            while rj < length(right)
                if text.slice(right, rj, 1) is not "0" then
                    give back -1
                end
                set rj to rj + 1
            end
            give back 1000
        end
        // int_part is 0
        // pad right to 3 digits
        set padded to right
        while length(padded) < 3
            set padded to padded + "0"
        end
        set frac to to_number(padded)
        if frac < 0 then
            give back -1
        end
        if frac > 999 then
            give back -1
        end
        give back frac
    end

    to _split_commas(text_value)
        set parts to []
        set total to length(text_value)
        set start to 0
        set i to 0
        set count to 0
        while i < total
            if text.slice(text_value, i, 1) is "," then
                append("parts", text.slice(text_value, start, i - start))
                set start to i + 1
                set count to count + 1
                if count >= wal_max_parts then
                    give back nothing
                end
            end
            set i to i + 1
        end
        append("parts", text.slice(text_value, start, total - start))
        give back parts
    end

    to _split_semis(text_value)
        set parts to []
        set total to length(text_value)
        set start to 0
        set i to 0
        set count to 0
        while i < total
            if text.slice(text_value, i, 1) is ";" then
                append("parts", text.slice(text_value, start, i - start))
                set start to i + 1
                set count to count + 1
                if count >= wal_max_parts then
                    give back nothing
                end
            end
            set i to i + 1
        end
        append("parts", text.slice(text_value, start, total - start))
        give back parts
    end

    // Count subtags (for specificity): "en-us" -> 2, "en" -> 1, "*" -> 0
    to _specificity(norm_tag)
        if norm_tag is "*" then
            give back 0
        end
        if norm_tag is "" then
            give back 0
        end
        set count to 1
        set i to 0
        while i < length(norm_tag)
            if text.slice(norm_tag, i, 1) is "-" then
                set count to count + 1
            end
            set i to i + 1
        end
        give back count
    end

    // RFC 4647 basic filtering: does a normalized range match a normalized tag?
    // range "*" matches any tag. Otherwise tag == range or tag starts with range + "-".
    to _matches_normalized(r, t)
        if r is "" then
            give back no
        end
        if t is "" then
            give back no
        end
        if r is "*" then
            if t is "*" then
                give back no
            end
            give back yes
        end
        if t is "*" then
            give back no
        end
        if t is r then
            give back yes
        end
        // Prefix match on subtag boundary without allocating a prefix copy.
        set rlen to length(r)
        if length(t) > rlen and starts_with(t, r) then
            set boundary to text.slice(t, rlen, 1)
            if boundary is "-" then
                give back yes
            end
        end
        give back no
    end

    to matches_language(range_tag, language_tag)
        set r to normalize_language_tag(range_tag)
        set t to normalize_language_tag(language_tag)
        give back _matches_normalized(r, t)
    end

    // Parse an Accept-Language header into a list of {tag, q, order, specificity}.
    // Rejects the whole header on CTL/DEL bytes (except HTAB in OWS positions)
    // and oversized byte length;
    // malformed entries are skipped. Each entry is either a language-range or a
    // language-range with exactly one valid q/Q weight parameter.
    // q is stored as thousandths (0..1000). Default q is 1000.
    to parse_accept_language(header)
        if not is_text(header) then
            give back []
        end
        if length(header) > wal_max_header_length then
            give back []
        end
        set header_bytes to nothing
        try
            set header_bytes to bytes.from_text(header)
        catch error
            give back []
        end
        if length(header_bytes) > wal_max_header_length then
            give back []
        end
        // Reject ASCII CTLs and DEL up front, keeping HTAB because RFC 9110
        // OWS = *( SP / HTAB ) is legal around list separators and weights.
        set bi to 0
        while bi < length(header_bytes)
            set b to header_bytes[bi]
            if b < 32 then
                if b is not 9 then
                    give back []
                end
            end
            if b is 127 then
                give back []
            end
            set bi to bi + 1
        end
        set trimmed to _trim_text(header)
        if trimmed is "" then
            give back []
        end
        set parts to _split_commas(trimmed)
        if parts is nothing then
            give back []
        end
        set result to []
        set order to 0
        for each part in parts
            set piece to _trim_text(part)
            if piece is not "" then
                set segs to _split_semis(piece)
                set ok to yes
                set qval to 1000
                if segs is nothing then
                    set ok to no
                else
                    set tag_raw to _trim_text(segs[0])
                    set norm to normalize_language_tag(tag_raw)
                    if norm is "" then
                        set ok to no
                    end
                    if ok then
                        if length(segs) > 1 then
                            // Reject unknown, bare, duplicate, or trailing
                            // parameters; only a single q/Q weight is valid.
                            if length(segs) is not 2 then
                                set ok to no
                            else
                                set param to _trim_text(segs[1])
                                if length(param) < 2 then
                                    set ok to no
                                else
                                    // Strict RFC 9110 weight: "q=" immediately
                                    // followed by qvalue, no OWS around "=".
                                    set pname to lowercase(text.slice(param, 0, 2))
                                    if pname is not "q=" then
                                        set ok to no
                                    else
                                        set pval to text.slice(param, 2, length(param) - 2)
                                        if pval is "" or _trim_text(pval) is not pval then
                                            set ok to no
                                        else
                                            set parsed_q to parse_quality(pval)
                                            if parsed_q < 0 then
                                                set ok to no
                                            else
                                                set qval to parsed_q
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
                if ok then
                    // keep entries with q==0? They are valid but never selected; include in parse result.
                    set entry to {tag: norm, q: qval, order: order, specificity: _specificity(norm)}
                    set result to push(result, entry)
                    set order to order + 1
                end
            end
        end
        give back result
    end

    to _value_in_ancestors(ancestors, value)
        set node to ancestors
        while node is not nothing
            if node.value is value then
                give back yes
            end
            set node to node.next
        end
        give back no
    end

    to _copy_budget_value(budget)
        // Clamp caller supplied copy budgets to the package-wide node ceiling;
        // malformed, non-finite, fractional, or negative budgets are rejected
        // with -1 instead of becoming an unbounded allowance.
        if not is_number(budget) then
            give back -1
        end
        if budget is not budget then
            give back -1
        end
        if budget - budget is not 0 then
            give back -1
        end
        if budget % 1 is not 0 then
            give back -1
        end
        if budget < 0 then
            give back -1
        end
        if budget > wal_max_copy_nodes then
            give back wal_max_copy_nodes
        end
        set whole_budget to floor(budget)
        if whole_budget < 0 then
            give back -1
        end
        if whole_budget > wal_max_copy_nodes then
            give back wal_max_copy_nodes
        end
        give back whole_budget
    end

    to _copy_value_fault_arg(fault_after)
        // Internal regression seam: a non-negative whole number injects one
        // caught failure after that many clone nodes; -1 disables injection.
        if not is_number(fault_after) then
            give back -1
        end
        if fault_after is not fault_after then
            give back -1
        end
        if fault_after - fault_after is not 0 then
            give back -1
        end
        if fault_after % 1 is not 0 then
            give back -1
        end
        if fault_after < 0 then
            give back -1
        end
        if fault_after > wal_max_copy_nodes then
            give back wal_max_copy_nodes
        end
        give back floor(fault_after)
    end

    to _copy_value_budget_core(root, budget, fault_after)
        // Explicit work stack avoids recursive-call state clobbering in
        // Redblue and deep-copies nested records, lists, and map records.
        // Ancestors track the current path for cycle rejection, and the
        // validated node budget bounds shared-reference / wide-value
        // amplification across an entire rank_languages call.
        set wal_cp_nodes to 0
        set wal_cp_reserved to 1
        set wal_cp_key_scans to 0
        set wal_cp_key_fields to 0
        try
            set wal_cp_work to collections.deque([["clone", root, 0, nothing]])
            set wal_cp_results to collections.deque([])
            while length(wal_cp_work) > 0
                set wal_cp_popped to collections.pop_right(wal_cp_work)
                set wal_cp_work to wal_cp_popped.deque
                set wal_cp_task to wal_cp_popped.value
                set wal_cp_kind to wal_cp_task[0]
                if wal_cp_kind is "clone" then
                    set wal_cp_reserved to wal_cp_reserved - 1
                    set wal_cp_nodes to wal_cp_nodes + 1
                    if wal_cp_nodes > budget then
                        give back {ok: no, value: nothing, used: wal_cp_nodes - 1, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                    end
                    if fault_after >= 0 and wal_cp_nodes > fault_after then
                        // Force an exception on the caught error path.
                        set wal_cp_forced_error to collections.field({}, "copy fault")
                        if wal_cp_forced_error is nothing then
                            give back {ok: no, value: nothing, used: wal_cp_nodes, failed: yes, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                        end
                    end
                    set wal_cp_value to wal_cp_task[1]
                    set wal_cp_depth to wal_cp_task[2]
                    set wal_cp_ancestors to wal_cp_task[3]
                    if wal_cp_depth > wal_max_copy_depth then
                        give back {ok: no, value: nothing, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                    end
                    set wal_cp_child_ancestors to wal_cp_ancestors
                    if is_record(wal_cp_value) or is_list(wal_cp_value) then
                        if _value_in_ancestors(wal_cp_ancestors, wal_cp_value) then
                            give back {ok: no, value: nothing, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                        end
                        set wal_cp_child_ancestors to {value: wal_cp_value, next: wal_cp_ancestors}
                    end
                    if is_record(wal_cp_value) then
                        // Reject without materializing keys when no child node
                        // can fit in the remaining copy budget or the call-wide
                        // key-scan allowance is exhausted.
                        if wal_cp_nodes >= budget and wal_cp_value is not {} then
                            give back {ok: no, value: nothing, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                        end
                        if wal_cp_key_scans >= wal_max_key_scans then
                            give back {ok: no, value: nothing, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                        end
                        // Conservative pre-scan guard: if even a minimal post-scan
                        // reservation cannot fit, fail closed before keys().
                        if wal_cp_nodes + wal_cp_reserved >= budget then
                            give back {ok: no, value: nothing, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                        end
                        set wal_cp_key_scans to wal_cp_key_scans + 1
                        set wal_cp_names to keys(wal_cp_value)
                        set wal_cp_count to length(wal_cp_names)
                        set wal_cp_key_fields to wal_cp_key_fields + wal_cp_count
                        if wal_cp_count > wal_max_record_fields or wal_cp_key_fields > wal_max_key_fields then
                            // Clamp reported key-field work to the call-wide
                            // ceiling; the copy fails closed on this scan and
                            // never rescan another distinct wide record.
                            set wal_cp_reported_fields to wal_cp_key_fields
                            if wal_cp_reported_fields > wal_max_key_fields then
                                set wal_cp_reported_fields to wal_max_key_fields
                            end
                            give back {ok: no, value: nothing, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_reported_fields}
                        end
                        if wal_cp_nodes + wal_cp_reserved + wal_cp_count > budget then
                            give back {ok: no, value: nothing, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                        end
                        set wal_cp_reserved to wal_cp_reserved + wal_cp_count
                        set wal_cp_work to collections.push_right(wal_cp_work, ["build_record", wal_cp_names, wal_cp_count])
                        set wal_cp_index to wal_cp_count - 1
                        while wal_cp_index >= 0
                            set wal_cp_name to wal_cp_names[wal_cp_index]
                            set wal_cp_child to collections.field(wal_cp_value, wal_cp_name)
                            set wal_cp_work to collections.push_right(wal_cp_work, ["clone", wal_cp_child, wal_cp_depth + 1, wal_cp_child_ancestors])
                            set wal_cp_index to wal_cp_index - 1
                        end
                    else if is_list(wal_cp_value) then
                        set wal_cp_count to length(wal_cp_value)
                        if wal_cp_nodes + wal_cp_reserved + wal_cp_count > budget then
                            give back {ok: no, value: nothing, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
                        end
                        set wal_cp_reserved to wal_cp_reserved + wal_cp_count
                        set wal_cp_work to collections.push_right(wal_cp_work, ["build_list", wal_cp_count])
                        set wal_cp_index to wal_cp_count - 1
                        while wal_cp_index >= 0
                            set wal_cp_work to collections.push_right(wal_cp_work, ["clone", wal_cp_value[wal_cp_index], wal_cp_depth + 1, wal_cp_child_ancestors])
                            set wal_cp_index to wal_cp_index - 1
                        end
                    else
                        set wal_cp_results to collections.push_right(wal_cp_results, wal_cp_value)
                    end
                else if wal_cp_kind is "build_record" then
                    set wal_cp_names to wal_cp_task[1]
                    set wal_cp_count to wal_cp_task[2]
                    set wal_cp_values to []
                    set wal_cp_index to 0
                    while wal_cp_index < wal_cp_count
                        set wal_cp_item to collections.pop_right(wal_cp_results)
                        set wal_cp_results to wal_cp_item.deque
                        set wal_cp_values to push(wal_cp_values, wal_cp_item.value)
                        set wal_cp_index to wal_cp_index + 1
                    end
                    set wal_cp_values to reverse(wal_cp_values)
                    if wal_cp_count is 0 then
                        set wal_cp_results to collections.push_right(wal_cp_results, {})
                    else
                        set wal_cp_results to collections.push_right(wal_cp_results, collections.namedtuple(wal_cp_names, wal_cp_values))
                    end
                else if wal_cp_kind is "build_list" then
                    set wal_cp_count to wal_cp_task[1]
                    set wal_cp_values to []
                    set wal_cp_index to 0
                    while wal_cp_index < wal_cp_count
                        set wal_cp_item to collections.pop_right(wal_cp_results)
                        set wal_cp_results to wal_cp_item.deque
                        set wal_cp_values to push(wal_cp_values, wal_cp_item.value)
                        set wal_cp_index to wal_cp_index + 1
                    end
                    set wal_cp_values to reverse(wal_cp_values)
                    set wal_cp_results to collections.push_right(wal_cp_results, wal_cp_values)
                end
            end
            set wal_cp_final to collections.pop_right(wal_cp_results)
            give back {ok: yes, value: wal_cp_final.value, used: wal_cp_nodes, failed: no, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
        catch error
            // Report only nodes actually consumed; never charge the whole
            // remaining budget for a single exception. rank_languages uses
            // `used` to drain its shared budget, so a failed entry must not
            // suppress unrelated later entries.
            set wal_cp_used to wal_cp_nodes
            if wal_cp_used < 0 then
                set wal_cp_used to 0
            end
            if wal_cp_used > budget then
                set wal_cp_used to budget
            end
            give back {ok: no, value: nothing, used: wal_cp_used, failed: yes, key_scans: wal_cp_key_scans, key_fields: wal_cp_key_fields}
        end
    end

    to _copy_value_budget_fault(root, budget, fault_after)
        set effective_budget to _copy_budget_value(budget)
        if effective_budget < 0 then
            give back {ok: no, value: nothing, used: 0, failed: yes, key_scans: 0, key_fields: 0}
        end
        set effective_fault to _copy_value_fault_arg(fault_after)
        give back _copy_value_budget_core(root, effective_budget, effective_fault)
    end

    to _copy_value_budget(root, budget)
        set effective_budget to _copy_budget_value(budget)
        if effective_budget < 0 then
            give back {ok: no, value: nothing, used: 0, failed: yes, key_scans: 0, key_fields: 0}
        end
        give back _copy_value_budget_core(root, effective_budget, 0 - 1)
    end

    to _copy_value(root)
        set result to _copy_value_budget(root, wal_max_copy_nodes)
        if result.ok then
            give back result.value
        end
        give back nothing
    end

    to _copy_record_budget(record, budget)
        if not is_record(record) then
            give back {ok: no, value: nothing, used: 0, failed: yes, key_scans: 0, key_fields: 0}
        end
        set effective_budget to _copy_budget_value(budget)
        if effective_budget < 0 then
            give back {ok: no, value: nothing, used: 0, failed: yes, key_scans: 0, key_fields: 0}
        end
        try
            give back _copy_value_budget_core(record, effective_budget, 0 - 1)
        catch error
            give back {ok: no, value: nothing, used: 0, failed: yes, key_scans: 0, key_fields: 0}
        end
    end

    to _copy_record(record)
        set result to _copy_record_budget(record, wal_max_copy_nodes)
        if result.ok then
            give back result.value
        end
        give back nothing
    end

    to _consume_copy_budget(remaining, copy_result)
        // Reduces a call-wide copy allowance by exactly the nodes actually
        // consumed, including caught exception paths.
        if not is_number(remaining) then
            give back 0
        end
        if remaining <= 0 then
            give back 0
        end
        set used to copy_result.used
        if not is_number(used) then
            give back remaining
        end
        if used <= 0 then
            give back remaining
        end
        if used >= remaining then
            give back 0
        end
        give back remaining - used
    end

    // Rank parsed entries: sort by q desc, specificity desc, order asc (stable).
    // Invalid or out-of-range numeric fields are coerced to safe defaults,
    // tags are validated/normalized, and invalid tags are skipped. Returns a
    // new list of deep-copied records with sanitized output fields; the raw
    // entry list is capped to avoid quadratic work on hostile input. Copy work
    // shares one call-wide node budget so shared DAGs across many entries
    // cannot multiply work. Caller records and nested lists/records/maps are
    // never aliased or mutated. Any copy failure fails closed with [] so the
    // caller never receives a silently truncated ranking.
    to _rank_error_status(message)
        give back {ok: no, entries: [], status: "error", truncated: no, error: message}
    end

    to _ranked_entry_fields(copied, norm_tag, qval, specval, ordval)
        // Build a fresh sanitized record with tag/q/specificity/order always
        // present, even when the caller supplied a partial record.
        if not is_record(copied) then
            give back nothing
        end
        try
            set existing_names to keys(copied)
            set out_names to []
            set out_values to []
            set saw_tag to no
            set saw_q to no
            set saw_spec to no
            set saw_order to no
            set field_idx to 0
            while field_idx < length(existing_names)
                set field_name to existing_names[field_idx]
                if field_name is "tag" then
                    set out_names to push(out_names, field_name)
                    set out_values to push(out_values, norm_tag)
                    set saw_tag to yes
                else if field_name is "q" then
                    set out_names to push(out_names, field_name)
                    set out_values to push(out_values, qval)
                    set saw_q to yes
                else if field_name is "specificity" then
                    set out_names to push(out_names, field_name)
                    set out_values to push(out_values, specval)
                    set saw_spec to yes
                else if field_name is "order" then
                    set out_names to push(out_names, field_name)
                    set out_values to push(out_values, ordval)
                    set saw_order to yes
                else
                    set out_names to push(out_names, field_name)
                    set out_values to push(out_values, collections.field(copied, field_name))
                end
                set field_idx to field_idx + 1
            end
            if saw_tag is no then
                set out_names to push(out_names, "tag")
                set out_values to push(out_values, norm_tag)
            end
            if saw_q is no then
                set out_names to push(out_names, "q")
                set out_values to push(out_values, qval)
            end
            if saw_spec is no then
                set out_names to push(out_names, "specificity")
                set out_values to push(out_values, specval)
            end
            if saw_order is no then
                set out_names to push(out_names, "order")
                set out_values to push(out_values, ordval)
            end
            give back collections.namedtuple(out_names, out_values)
        catch error
            give back nothing
        end
    end

    to _rank_languages_status(entries)
        if not is_list(entries) then
            give back _rank_error_status("invalid_input")
        end
        if length(entries) > wal_max_entries then
            give back _rank_error_status("too_many_entries")
        end
        set prepared to []
        set remaining to wal_max_copy_nodes
        set idx to 0
        while idx < length(entries)
            set e to entries[idx]
            if is_record(e) then
                set norm_tag to normalize_language_tag(_field(e, "tag", nothing))
                if norm_tag is not "" then
                    set qval to _num_field(e, "q", 0, wal_max_q)
                    set specval to _num_field(e, "specificity", 0, wal_max_specificity)
                    set ordval to _num_field(e, "order", wal_max_order, wal_max_order)
                    // Encode the total order as a fixed-width integer key and
                    // sort once (O(n log n)); idx preserves stable original
                    // order on ties. Reject any non-exact key segment.
                    set q_part to _pad_int(wal_max_q - qval, 4)
                    set spec_part to _pad_int(wal_max_specificity - specval, 4)
                    set order_part to _pad_int(ordval, 4)
                    set idx_part to _pad_int(idx, 4)
                    if length(q_part) is not 4 or length(spec_part) is not 4 or length(order_part) is not 4 or length(idx_part) is not 4 then
                        // Never silently skip an entry on key construction failure.
                        give back _rank_error_status("copy_failed")
                    end
                    if remaining <= 0 then
                        // Fail closed: never return a silently truncated ranking.
                        give back _rank_error_status("copy_budget_exhausted")
                    end
                    set copy_result to _copy_record_budget(e, remaining)
                    set remaining to _consume_copy_budget(remaining, copy_result)
                    if copy_result.ok is no then
                        // Depth, cycle, width, key-scan, or construction failure
                        // must not silently drop one entry and return a partial list.
                        give back _rank_error_status("copy_failed")
                    end
                    set copied to copy_result.value
                    // Materialize defaulted fields into a fresh record so partial
                    // caller records (for example tag-only) cannot trigger
                    // fixed-schema field assignment errors.
                    set out_fields to _ranked_entry_fields(copied, norm_tag, qval, specval, ordval)
                    if out_fields is nothing then
                        give back _rank_error_status("copy_failed")
                    end
                    set key to q_part + "-" + spec_part + "-" + order_part + "-" + idx_part
                    set prepared to push(prepared, {entry: out_fields, key: key})
                end
            end
            set idx to idx + 1
        end
        try
            set ordered to sort(prepared, "key")
            set ranked to []
            for each item in ordered
                append("ranked", item.entry)
            end
            give back {ok: yes, entries: ranked, status: "ok", truncated: no, error: ""}
        catch error
            give back _rank_error_status("copy_failed")
        end
    end

    // Explicit result contract for ranking. Copy-budget or copy failures are
    // reported as ok=no with an error code and never as a partial ranking.
    to rank_languages_status(entries)
        give back _rank_languages_status(entries)
    end

    to rank_languages(entries)
        set rank_result to _rank_languages_status(entries)
        if rank_result.ok then
            give back rank_result.entries
        end
        give back []
    end

    // Pick the best matching available language for an Accept-Language header.
    // available: list of language tags the server supports (at most 256 entries).
    // Returns the original available tag string that best matches, or "" if none.
    // Rules: highest q wins; on tie higher specificity of the matching range wins;
    // on tie earlier header order wins; on tie among available tags, first available wins.
    // q==0 means explicitly not acceptable. "*" ranges match any available tag;
    // "*" entries in available are not concrete server languages and are skipped.
    to _match_work_budget(limit)
        if not is_number(limit) then
            give back -1
        end
        if limit is not limit then
            give back -1
        end
        if limit - limit is not 0 then
            give back -1
        end
        if limit % 1 is not 0 then
            give back -1
        end
        if limit < 0 then
            give back -1
        end
        if limit > wal_max_match_work then
            give back wal_max_match_work
        end
        give back floor(limit)
    end

    to _best_match_status_budget(header, available, work_limit)
        if not is_list(available) then
            give back {tag: "", status: "invalid_input", exhausted: no, work: 0}
        end
        if length(available) > wal_max_available then
            give back {tag: "", status: "invalid_input", exhausted: no, work: 0}
        end
        set budget to _match_work_budget(work_limit)
        if budget < 0 then
            give back {tag: "", status: "invalid_input", exhausted: no, work: 0}
        end
        set parsed to parse_accept_language(header)
        if length(parsed) is 0 then
            give back {tag: "", status: "no_match", exhausted: no, work: 0}
        end
        // normalize available tags with original preserved
        set avail to []
        set ai to 0
        while ai < length(available)
            set orig to available[ai]
            if is_text(orig) then
                set norm to normalize_language_tag(orig)
                if norm is not "" then
                    // A literal "*" is a header wildcard, not a concrete
                    // available language, so it is ignored here.
                    if norm is not "*" then
                        set avail to push(avail, {original: orig, norm: norm, index: ai, first: text.slice(norm, 0, 1)})
                    end
                end
            end
            set ai to ai + 1
        end
        if length(avail) is 0 then
            give back {tag: "", status: "no_match", exhausted: no, work: 0}
        end

        // Pre-normalized header ranges (parse_accept_language already
        // normalized each tag) so the inner loop never re-normalizes.
        set ranges to []
        for each r in parsed
            set rtag to _field(r, "tag", "")
            if is_text(rtag) and rtag is not "" then
                set ranges to push(ranges, {tag: rtag, q: _field(r, "q", 0), specificity: _field(r, "specificity", 0), order: _field(r, "order", 0), first: text.slice(rtag, 0, 1)})
            end
        end
        if length(ranges) is 0 then
            give back {tag: "", status: "no_match", exhausted: no, work: 0}
        end

        set best_tag to ""
        set best_q to -1
        set best_spec to -1
        set best_order to 999999
        set best_avail_index to 999999
        set wal_bm_work to 0

        for each a in avail
            // Find the most specific matching range for this available tag.
            // RFC 4647: more specific ranges override less specific ones (so q=0 on
            // a specific tag blocks a wildcard match). Tie-break by earlier order.
            set match_q to -1
            set match_spec to -1
            set match_order to 999999
            set matched to no
            for each r in ranges
                set rq to r.q
                set rtag to r.tag
                set rspec to r.specificity
                set rorder to r.order
                // Quick mismatch rejection avoids expensive prefix checks for
                // incompatible ranges; a bounded work budget stops adversarial
                // same-prefix range/tag matrices.
                set compatible to no
                if r.first is "*" then
                    set compatible to yes
                else if r.first is a.first and length(rtag) <= length(a.norm) then
                    set compatible to yes
                end
                if compatible then
                    set wal_bm_work to wal_bm_work + length(rtag) + 1
                    if wal_bm_work > budget then
                        // Expose exhaustion distinctly instead of pretending
                        // the request simply had no matching language.
                        give back {tag: "", status: "exhausted", exhausted: yes, work: wal_bm_work}
                    end
                    if _matches_normalized(rtag, a.norm) then
                        set take to no
                        if matched is no then
                            set take to yes
                        else if rspec > match_spec then
                            set take to yes
                        else if rspec is match_spec then
                            if rq > match_q then
                                set take to yes
                            else if rq is match_q then
                                if rorder < match_order then
                                    set take to yes
                                end
                            end
                        end
                        if take then
                            set match_q to rq
                            set match_spec to rspec
                            set match_order to rorder
                            set matched to yes
                        end
                    end
                end
            end
            if matched then
                if match_q > 0 then
                    set take_best to no
                    if best_tag is "" then
                        set take_best to yes
                    else if match_q > best_q then
                        set take_best to yes
                    else if match_q is best_q then
                        if match_spec > best_spec then
                            set take_best to yes
                        else if match_spec is best_spec then
                            if match_order < best_order then
                                set take_best to yes
                            else if match_order is best_order then
                                if a.index < best_avail_index then
                                    set take_best to yes
                                end
                            end
                        end
                    end
                    if take_best then
                        set best_tag to a.original
                        set best_q to match_q
                        set best_spec to match_spec
                        set best_order to match_order
                        set best_avail_index to a.index
                    end
                end
            end
        end

        if best_tag is "" then
            give back {tag: "", status: "no_match", exhausted: no, work: wal_bm_work}
        end
        give back {tag: best_tag, status: "matched", exhausted: no, work: wal_bm_work}
    end

    // Structured result for callers that need to distinguish a legitimate
    // no-match from defensive work-budget exhaustion. Under the public header
    // and available-list caps the maximum legal comparison work is below the
    // budget, so exhaustion can only occur through the explicit test seam.
    to best_match_status(header, available)
        give back _best_match_status_budget(header, available, wal_max_match_work)
    end

    // Pick the best matching available language for an Accept-Language header.
    // available: list of language tags the server supports (at most 256 entries).
    // Returns the original available tag string that best matches, or "" if none.
    // Rules: highest q wins; on tie higher specificity of the matching range wins;
    // on tie earlier header order wins; on tie among available tags, first available wins.
    // q==0 means explicitly not acceptable. "*" ranges match any available tag;
    // "*" entries in available are not concrete server languages and are skipped.
    to best_match(header, available)
        set best_result to _best_match_status_budget(header, available, wal_max_match_work)
        give back best_result.tag
    end
end
