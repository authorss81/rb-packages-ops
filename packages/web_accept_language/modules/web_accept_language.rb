// web_accept_language - pure Redblue Accept-Language parsing and negotiation.
//
// Implements a small, hardened negotiator inspired by RFC 9110 qvalues and
// RFC 4647 basic language-range matching. Public functions validate inputs,
// skip malformed entries where specified, and never depend on host FFI.
module web_accept_language
    export parse_accept_language, best_match, rank_languages, parse_quality, matches_language, normalize_language_tag

    set wal_max_header_length to 8192
    set wal_max_tag_length to 255
    set wal_max_parts to 256

    to _field(record, key, fallback)
        if is_record(record) then
            if key is in keys(record) then
                give back collections.field(record, key)
            end
        end
        give back fallback
    end

    to _as_text(value, fallback)
        if value is nothing then
            give back fallback
        end
        if is_text(value) then
            give back value
        end
        give back to_text(value)
    end

    to _is_space(ch)
        if ch is " " then
            give back yes
        end
        if ch is "\t" then
            give back yes
        end
        if ch is "\n" then
            give back yes
        end
        if ch is "\r" then
            give back yes
        end
        give back no
    end

    to _trim_text(value)
        if not is_text(value) then
            give back ""
        end
        give back trim(value)
    end

    to _is_alpha(ch)
        if ch is nothing then
            give back no
        end
        set code to lowercase(ch)
        if code is "a" or code is "b" or code is "c" or code is "d" or code is "e" or code is "f" or code is "g" or code is "h" or code is "i" or code is "j" or code is "k" or code is "l" or code is "m" or code is "n" or code is "o" or code is "p" or code is "q" or code is "r" or code is "s" or code is "t" or code is "u" or code is "v" or code is "w" or code is "x" or code is "y" or code is "z" then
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
        set out to ""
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
                set out to out + "-"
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
                set out to out + lower_ch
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
        give back out
    end

    // Parse a qvalue string into a number scaled to thousandths (0..1000).
    // Returns -1 for invalid q. Accepts 0, 1, 0.xxx, 1.0, 1.000, .5? no (must have digit).
    to parse_quality(value)
        if not is_text(value) then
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
        if length(right) is 0 then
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
        set current to ""
        set i to 0
        set count to 0
        while i < length(text_value)
            set ch to text.slice(text_value, i, 1)
            if ch is "," then
                set parts to push(parts, current)
                set current to ""
                set count to count + 1
                if count >= wal_max_parts then
                    give back nothing
                end
            else
                set current to current + ch
            end
            set i to i + 1
        end
        set parts to push(parts, current)
        give back parts
    end

    to _split_semis(text_value)
        set parts to []
        set current to ""
        set i to 0
        while i < length(text_value)
            set ch to text.slice(text_value, i, 1)
            if ch is ";" then
                set parts to push(parts, current)
                set current to ""
            else
                set current to current + ch
            end
            set i to i + 1
        end
        set parts to push(parts, current)
        give back parts
    end

    to _find_char(text_value, needle)
        set i to 0
        while i < length(text_value)
            if text.slice(text_value, i, 1) is needle then
                give back i
            end
            set i to i + 1
        end
        give back -1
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
    to matches_language(range_tag, language_tag)
        set r to normalize_language_tag(range_tag)
        set t to normalize_language_tag(language_tag)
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
        // prefix match on subtag boundary
        set rlen to length(r)
        if length(t) > rlen then
            set prefix to text.slice(t, 0, rlen)
            if prefix is r then
                set boundary to text.slice(t, rlen, 1)
                if boundary is "-" then
                    give back yes
                end
            end
        end
        give back no
    end

    // Parse an Accept-Language header into a list of {tag, q, order, specificity}.
    // Skips malformed entries. Rejects invalid q (q>1,q<0,non-numeric) by skipping that entry.
    // q is stored as thousandths (0..1000). Default q is 1000.
    to parse_accept_language(header)
        if not is_text(header) then
            give back []
        end
        if length(header) > wal_max_header_length then
            give back []
        end
        set header_bytes to length(header)
        try
            set header_bytes to length(bytes.from_text(header))
        catch error
            give back []
        end
        if header_bytes > wal_max_header_length then
            give back []
        end
        set trimmed to _trim_text(header)
        if trimmed is "" then
            give back []
        end
        // Strip optional "Accept-Language:" label
        set lower to lowercase(trimmed)
        set prefix to "accept-language:"
        if length(lower) >= length(prefix) then
            set maybe to text.slice(lower, 0, length(prefix))
            if maybe is prefix then
                set trimmed to _trim_text(text.slice(trimmed, length(prefix), length(trimmed) - length(prefix)))
            end
        end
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
                set tag_raw to _trim_text(segs[0])
                set norm to normalize_language_tag(tag_raw)
                set ok to yes
                set qval to 1000
                if norm is "" then
                    set ok to no
                end
                if ok then
                    set si to 1
                    while si < length(segs)
                        set param to _trim_text(segs[si])
                        if param is not "" then
                            set eq to _find_char(param, "=")
                            if eq > 0 then
                                set pname to lowercase(_trim_text(text.slice(param, 0, eq)))
                                set pval to _trim_text(text.slice(param, eq + 1, length(param) - eq - 1))
                                if pname is "q" then
                                    set parsed_q to parse_quality(pval)
                                    if parsed_q < 0 then
                                        set ok to no
                                    else
                                        set qval to parsed_q
                                    end
                                end
                            else if eq < 0 then
                                // A bare "q" parameter has no value and is malformed.
                                if lowercase(_trim_text(param)) is "q" then
                                    set ok to no
                                end
                            end
                        end
                        set si to si + 1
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

    to _rank_better(a, b)
        set aq to _field(a, "q", 0)
        set bq to _field(b, "q", 0)
        if aq > bq then
            give back yes
        end
        if aq < bq then
            give back no
        end
        set aspec to _field(a, "specificity", 0)
        set bspec to _field(b, "specificity", 0)
        if aspec > bspec then
            give back yes
        end
        if aspec < bspec then
            give back no
        end
        set ao to _field(a, "order", 0)
        set bo to _field(b, "order", 0)
        if ao < bo then
            give back yes
        end
        give back no
    end

    // Rank parsed entries: sort by q desc, specificity desc, order asc (stable).
    // Returns a new list.
    to rank_languages(entries)
        if not is_list(entries) then
            give back []
        end
        set remaining to []
        for each e in entries
            if is_record(e) then
                set remaining to push(remaining, e)
            end
        end
        set ranked to []
        while length(remaining) > 0
            set best_idx to 0
            set best_item to remaining[0]
            set ri to 1
            while ri < length(remaining)
                set cand to remaining[ri]
                if _rank_better(cand, best_item) then
                    set best_item to cand
                    set best_idx to ri
                end
                set ri to ri + 1
            end
            set ranked to push(ranked, best_item)
            set next_remaining to []
            set rj to 0
            while rj < length(remaining)
                if rj is not best_idx then
                    set next_remaining to push(next_remaining, remaining[rj])
                end
                set rj to rj + 1
            end
            set remaining to next_remaining
        end
        give back ranked
    end

    // Pick the best matching available language for an Accept-Language header.
    // available: list of language tags the server supports.
    // Returns the original available tag string that best matches, or "" if none.
    // Rules: highest q wins; on tie higher specificity of the matching range wins;
    // on tie earlier header order wins; on tie among available tags, first available wins.
    // q==0 means explicitly not acceptable. "*" matches anything not otherwise matched.
    to best_match(header, available)
        if not is_list(available) then
            give back ""
        end
        set parsed to parse_accept_language(header)
        if length(parsed) is 0 then
            give back ""
        end
        // normalize available tags with original preserved
        set avail to []
        set ai to 0
        while ai < length(available)
            set orig to available[ai]
            if is_text(orig) then
                set norm to normalize_language_tag(orig)
                if norm is not "" then
                    set avail to push(avail, {original: orig, norm: norm, index: ai})
                end
            end
            set ai to ai + 1
        end
        if length(avail) is 0 then
            give back ""
        end

        set best_tag to ""
        set best_q to -1
        set best_spec to -1
        set best_order to 999999
        set best_avail_index to 999999

        for each a in avail
            // Find the most specific matching range for this available tag.
            // RFC 4647: more specific ranges override less specific ones (so q=0 on
            // a specific tag blocks a wildcard match). Tie-break by earlier order.
            set match_q to -1
            set match_spec to -1
            set match_order to 999999
            set matched to no
            for each r in parsed
                set rq to _field(r, "q", 0)
                set rtag to _field(r, "tag", "")
                set rspec to _field(r, "specificity", 0)
                set rorder to _field(r, "order", 0)
                if matches_language(rtag, a.norm) then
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

        give back best_tag
    end
end
