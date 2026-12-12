// cli_fuzzy_match - pure Redblue fuzzy subsequence matching and ranking.
//
// A pattern matches when its case-folded code points appear in order inside a
// candidate. Scores reward matches at the start of the candidate, at word
// boundaries, in camelCase transitions, and in consecutive runs. Gaps are
// penalized so a compact match always beats a scattered one.
//
// Positions are reported as UTF-8 byte offsets into the original candidate,
// never into the folded text. Empty patterns are neutral matches with score 0
// and no positions. Non-subsequence patterns are answered as a non-match and
// never raise. Invalid argument types raise Redblue's normal catchable error.
//
// Scoring conventions are informed by fzf (MIT), the SkimMatcherV2 matcher in
// fuzzy-matcher (MIT), and the VS Code fuzzy scorer (MIT). Full case-folding
// expansions follow Unicode CaseFolding.txt (Unicode License v3).

module cli_fuzzy_match
    constant CFM_START_BONUS to 5
    constant CFM_BOUNDARY_BONUS to 3
    constant CFM_CONSECUTIVE_BONUS to 5
    constant CFM_MAX_GAP_PENALTY to 3
    constant CFM_EXACT_BONUS to 20
    constant CFM_MAX_CELLS to 2000000
    constant CFM_MAX_INPUT_LENGTH to 500000
    constant CFM_MAX_WORK to 10000000
    constant CFM_SEPARATORS to " \t\n\r\u000b\u000c-_/\\.,:;|+&()[]{}<>\"'="

    to _cfm_fail(reason)
        assert(no, "cli_fuzzy_match: " + reason)
        give back nothing
    end

    to _cfm_text(value, label)
        if not is_text(value) then
            _cfm_fail(label + " must be text")
        end
        give back value
    end

    to _cfm_fold_char(character)
        if character is "ß" or character is "ẞ" then
            give back "ss"
        end
        if character is "İ" then
            give back "i\u0307"
        end
        if character is "K" then
            give back "k"
        end
        if character is "Å" then
            give back "å"
        end
        if character is "ς" then
            give back "σ"
        end
        if character is "ſ" then
            give back "s"
        end
        if character is "µ" then
            give back "μ"
        end
        if character is "ﬀ" then
            give back "ff"
        end
        if character is "ﬁ" then
            give back "fi"
        end
        if character is "ﬂ" then
            give back "fl"
        end
        if character is "ﬃ" then
            give back "ffi"
        end
        if character is "ﬄ" then
            give back "ffl"
        end
        if character is "ﬅ" or character is "ﬆ" then
            give back "st"
        end
        if character is "ﬓ" then
            give back "մն"
        end
        if character is "ﬔ" then
            give back "մե"
        end
        if character is "ﬕ" then
            give back "մի"
        end
        if character is "ﬖ" then
            give back "վն"
        end
        if character is "ﬗ" then
            give back "մխ"
        end
        if character is "և" then
            give back "եւ"
        end
        if character is "ŉ" then
            give back "ʼn"
        end
        if character is "ǰ" then
            give back "ǰ"
        end
        if character is "ΐ" then
            give back "ΐ"
        end
        if character is "ΰ" then
            give back "ΰ"
        end
        if character is "ͅ" then
            give back "ι"
        end
        if character is "ϐ" then
            give back "β"
        end
        if character is "ϑ" then
            give back "θ"
        end
        if character is "ϕ" then
            give back "φ"
        end
        if character is "ϖ" then
            give back "π"
        end
        if character is "ϰ" then
            give back "κ"
        end
        if character is "ϱ" then
            give back "ρ"
        end
        if character is "ϵ" then
            give back "ε"
        end
        if character is "ϲ" or character is "Ϲ" then
            give back "σ"
        end
        if character is "ᲀ" then
            give back "в"
        end
        if character is "ᲁ" then
            give back "д"
        end
        if character is "ᲂ" then
            give back "о"
        end
        if character is "ᲃ" then
            give back "с"
        end
        if character is "ᲄ" or character is "ᲅ" then
            give back "т"
        end
        if character is "ᲆ" then
            give back "ъ"
        end
        if character is "ᲇ" then
            give back "ѣ"
        end
        if character is "ᲈ" then
            give back "ꙋ"
        end
        if character is "ẖ" then
            give back "h\u0331"
        end
        if character is "ẗ" then
            give back "t\u0308"
        end
        if character is "ẘ" then
            give back "w\u030a"
        end
        if character is "ẙ" then
            give back "y\u030a"
        end
        if character is "ẚ" then
            give back "a\u02be"
        end
        if character is "ẛ" then
            give back "ṡ"
        end
        if character is "ι" then
            give back "ι"
        end
        give back lowercase(character)
    end

    to _cfm_codepoints(value)
        set cfm_cp_source to bytes.from_text(value)
        set cfm_cp_count to length(cfm_cp_source)
        set cfm_cp_codes to []
        set cfm_cp_index to 0
        while cfm_cp_index < cfm_cp_count
            set cfm_cp_lead to cfm_cp_source[cfm_cp_index]
            if cfm_cp_lead < 128 then
                append("cfm_cp_codes", cfm_cp_lead)
                set cfm_cp_index to cfm_cp_index + 1
            else if cfm_cp_lead < 224 then
                set cfm_cp_code to (cfm_cp_lead - 192) * 64 + (cfm_cp_source[cfm_cp_index + 1] - 128)
                append("cfm_cp_codes", cfm_cp_code)
                set cfm_cp_index to cfm_cp_index + 2
            else if cfm_cp_lead < 240 then
                set cfm_cp_code to (cfm_cp_lead - 224) * 4096 + (cfm_cp_source[cfm_cp_index + 1] - 128) * 64 + (cfm_cp_source[cfm_cp_index + 2] - 128)
                append("cfm_cp_codes", cfm_cp_code)
                set cfm_cp_index to cfm_cp_index + 3
            else
                set cfm_cp_code to (cfm_cp_lead - 240) * 262144 + (cfm_cp_source[cfm_cp_index + 1] - 128) * 4096 + (cfm_cp_source[cfm_cp_index + 2] - 128) * 64 + (cfm_cp_source[cfm_cp_index + 3] - 128)
                append("cfm_cp_codes", cfm_cp_code)
                set cfm_cp_index to cfm_cp_index + 4
            end
        end
        give back cfm_cp_codes
    end

    to _cfm_codepoint_text(codepoint)
        set cfm_ct_bytes to []
        if codepoint < 128 then
            append("cfm_ct_bytes", codepoint)
        else if codepoint < 2048 then
            append("cfm_ct_bytes", 192 + math.floor(codepoint / 64))
            append("cfm_ct_bytes", 128 + codepoint % 64)
        else if codepoint < 65536 then
            append("cfm_ct_bytes", 224 + math.floor(codepoint / 4096))
            append("cfm_ct_bytes", 128 + math.floor(codepoint / 64) % 64)
            append("cfm_ct_bytes", 128 + codepoint % 64)
        else
            append("cfm_ct_bytes", 240 + math.floor(codepoint / 262144))
            append("cfm_ct_bytes", 128 + math.floor(codepoint / 4096) % 64)
            append("cfm_ct_bytes", 128 + math.floor(codepoint / 64) % 64)
            append("cfm_ct_bytes", 128 + codepoint % 64)
        end
        give back bytes.text(cfm_ct_bytes)
    end

    to _cfm_fold_codepoint(codepoint)
        if codepoint < 128 then
            if codepoint >= 65 and codepoint <= 90 then
                give back [codepoint + 32]
            end
            give back [codepoint]
        end
        if codepoint >= 5024 and codepoint <= 5109 then
            give back [codepoint]
        end
        if codepoint >= 5112 and codepoint <= 5117 then
            give back [codepoint - 8]
        end
        if codepoint >= 43888 and codepoint <= 43967 then
            give back [codepoint - 38864]
        end
        if codepoint is 8016 then
            give back [965, 787]
        end
        if codepoint is 8018 then
            give back [965, 787, 768]
        end
        if codepoint is 8020 then
            give back [965, 787, 769]
        end
        if codepoint is 8022 then
            give back [965, 787, 834]
        end
        if codepoint >= 8064 and codepoint <= 8071 then
            give back [codepoint - 128, 953]
        end
        if codepoint >= 8072 and codepoint <= 8079 then
            give back [codepoint - 136, 953]
        end
        if codepoint >= 8080 and codepoint <= 8087 then
            give back [codepoint - 112, 953]
        end
        if codepoint >= 8088 and codepoint <= 8095 then
            give back [codepoint - 120, 953]
        end
        if codepoint >= 8096 and codepoint <= 8103 then
            give back [codepoint - 64, 953]
        end
        if codepoint >= 8104 and codepoint <= 8111 then
            give back [codepoint - 72, 953]
        end
        if codepoint is 8114 then
            give back [8048, 953]
        end
        if codepoint is 8115 or codepoint is 8124 then
            give back [945, 953]
        end
        if codepoint is 8116 then
            give back [940, 953]
        end
        if codepoint is 8118 then
            give back [945, 834]
        end
        if codepoint is 8119 then
            give back [945, 834, 953]
        end
        if codepoint is 8130 then
            give back [8052, 953]
        end
        if codepoint is 8131 or codepoint is 8140 then
            give back [951, 953]
        end
        if codepoint is 8132 then
            give back [942, 953]
        end
        if codepoint is 8134 then
            give back [951, 834]
        end
        if codepoint is 8135 then
            give back [951, 834, 953]
        end
        if codepoint is 8146 then
            give back [953, 776, 768]
        end
        if codepoint is 8147 then
            give back [953, 776, 769]
        end
        if codepoint is 8150 then
            give back [953, 834]
        end
        if codepoint is 8151 then
            give back [953, 776, 834]
        end
        if codepoint is 8162 then
            give back [965, 776, 768]
        end
        if codepoint is 8163 then
            give back [965, 776, 769]
        end
        if codepoint is 8164 then
            give back [961, 787]
        end
        if codepoint is 8166 then
            give back [965, 834]
        end
        if codepoint is 8167 then
            give back [965, 776, 834]
        end
        if codepoint is 8178 then
            give back [8060, 953]
        end
        if codepoint is 8179 or codepoint is 8188 then
            give back [969, 953]
        end
        if codepoint is 8180 then
            give back [974, 953]
        end
        if codepoint is 8182 then
            give back [969, 834]
        end
        if codepoint is 8183 then
            give back [969, 834, 953]
        end
        set cfm_fcp_piece to _cfm_fold_char(_cfm_codepoint_text(codepoint))
        give back _cfm_codepoints(cfm_fcp_piece)
    end

    to _cfm_fold_codes(value)
        set cfm_fc_codes to _cfm_codepoints(value)
        set cfm_fc_result to []
        set cfm_fc_index to 0
        while cfm_fc_index < length(cfm_fc_codes)
            set cfm_fc_piece to _cfm_fold_codepoint(cfm_fc_codes[cfm_fc_index])
            set cfm_fc_piece_index to 0
            while cfm_fc_piece_index < length(cfm_fc_piece)
                append("cfm_fc_result", cfm_fc_piece[cfm_fc_piece_index])
                set cfm_fc_piece_index to cfm_fc_piece_index + 1
            end
            set cfm_fc_index to cfm_fc_index + 1
        end
        give back cfm_fc_result
    end

    to _cfm_same_codes(first, second)
        if length(first) is not length(second) then
            give back no
        end
        set cfm_sc_index to 0
        while cfm_sc_index < length(first)
            if first[cfm_sc_index] is not second[cfm_sc_index] then
                give back no
            end
            set cfm_sc_index to cfm_sc_index + 1
        end
        give back yes
    end

    to _cfm_is_separator(character)
        if character is "" then
            give back no
        end
        if text.index_of(CFM_SEPARATORS, character) is not nothing then
            give back yes
        end
        if text.trim(character) is "" then
            give back yes
        end
        give back no
    end

    to _cfm_is_upper(character)
        if character is "" then
            give back no
        end
        if uppercase(character) is character and lowercase(character) is not character then
            give back yes
        end
        give back no
    end

    to _cfm_is_lower(character)
        if character is "" then
            give back no
        end
        if lowercase(character) is character and uppercase(character) is not character then
            give back yes
        end
        give back no
    end

    to _cfm_is_separator_code(code)
        if code is 32 or (code >= 9 and code <= 13) then
            give back yes
        end
        if code is 45 or code is 95 or code is 47 or code is 92 or code is 46 or code is 44 then
            give back yes
        end
        if code is 58 or code is 59 or code is 124 or code is 43 or code is 38 then
            give back yes
        end
        if code is 40 or code is 41 or code is 91 or code is 93 or code is 123 or code is 125 then
            give back yes
        end
        if code is 60 or code is 62 or code is 34 or code is 39 or code is 61 then
            give back yes
        end
        if code < 128 then
            give back no
        end
        give back _cfm_is_separator(_cfm_codepoint_text(code))
    end

    to _cfm_is_lower_code(code)
        if code < 128 then
            if code >= 97 and code <= 122 then
                give back yes
            end
            give back no
        end
        give back _cfm_is_lower(_cfm_codepoint_text(code))
    end

    to _cfm_is_upper_code(code)
        if code < 128 then
            if code >= 65 and code <= 90 then
                give back yes
            end
            give back no
        end
        give back _cfm_is_upper(_cfm_codepoint_text(code))
    end

    to _cfm_boundary_bonus(prev_code, current_code, index)
        if index is 0 then
            give back CFM_START_BONUS
        end
        if _cfm_is_separator_code(prev_code) then
            give back CFM_BOUNDARY_BONUS
        end
        if _cfm_is_lower_code(prev_code) and _cfm_is_upper_code(current_code) then
            give back CFM_BOUNDARY_BONUS
        end
        give back 0
    end

    to _cfm_prepare(candidate)
        set cfm_prep_source to bytes.from_text(candidate)
        set cfm_prep_count to length(cfm_prep_source)
        set cfm_prep_folded_codes to []
        set cfm_prep_original to []
        set cfm_prep_bytes to []
        set cfm_prep_bonuses to []
        set cfm_prep_scan to 0
        set cfm_prep_index to 0
        set cfm_prep_prev to nothing
        while cfm_prep_scan < cfm_prep_count
            set cfm_prep_lead to cfm_prep_source[cfm_prep_scan]
            set cfm_prep_size to 1
            if cfm_prep_lead < 128 then
                set cfm_prep_code to cfm_prep_lead
            else if cfm_prep_lead < 224 then
                set cfm_prep_code to (cfm_prep_lead - 192) * 64 + (cfm_prep_source[cfm_prep_scan + 1] - 128)
                set cfm_prep_size to 2
            else if cfm_prep_lead < 240 then
                set cfm_prep_code to (cfm_prep_lead - 224) * 4096 + (cfm_prep_source[cfm_prep_scan + 1] - 128) * 64 + (cfm_prep_source[cfm_prep_scan + 2] - 128)
                set cfm_prep_size to 3
            else
                set cfm_prep_code to (cfm_prep_lead - 240) * 262144 + (cfm_prep_source[cfm_prep_scan + 1] - 128) * 4096 + (cfm_prep_source[cfm_prep_scan + 2] - 128) * 64 + (cfm_prep_source[cfm_prep_scan + 3] - 128)
                set cfm_prep_size to 4
            end

            if cfm_prep_code < 128 then
                if cfm_prep_index is 0 then
                    set cfm_prep_bonus to CFM_START_BONUS
                else if cfm_prep_prev >= 128 then
                    set cfm_prep_bonus to _cfm_boundary_bonus(cfm_prep_prev, cfm_prep_code, cfm_prep_index)
                else
                    set cfm_prep_bonus to 0
                    set cfm_prep_prev_code to cfm_prep_prev
                    if cfm_prep_prev_code is 32 or (cfm_prep_prev_code >= 9 and cfm_prep_prev_code <= 13) then
                        set cfm_prep_bonus to CFM_BOUNDARY_BONUS
                    else if cfm_prep_prev_code is 45 or cfm_prep_prev_code is 95 or cfm_prep_prev_code is 47 or cfm_prep_prev_code is 92 then
                        set cfm_prep_bonus to CFM_BOUNDARY_BONUS
                    else if cfm_prep_prev_code is 46 or cfm_prep_prev_code is 44 or cfm_prep_prev_code is 58 or cfm_prep_prev_code is 59 then
                        set cfm_prep_bonus to CFM_BOUNDARY_BONUS
                    else if cfm_prep_prev_code is 124 or cfm_prep_prev_code is 43 or cfm_prep_prev_code is 38 then
                        set cfm_prep_bonus to CFM_BOUNDARY_BONUS
                    else if cfm_prep_prev_code is 40 or cfm_prep_prev_code is 41 or cfm_prep_prev_code is 91 or cfm_prep_prev_code is 93 then
                        set cfm_prep_bonus to CFM_BOUNDARY_BONUS
                    else if cfm_prep_prev_code is 123 or cfm_prep_prev_code is 125 or cfm_prep_prev_code is 60 or cfm_prep_prev_code is 62 then
                        set cfm_prep_bonus to CFM_BOUNDARY_BONUS
                    else if cfm_prep_prev_code is 34 or cfm_prep_prev_code is 39 or cfm_prep_prev_code is 61 then
                        set cfm_prep_bonus to CFM_BOUNDARY_BONUS
                    else if cfm_prep_prev_code >= 97 and cfm_prep_prev_code <= 122 and cfm_prep_code >= 65 and cfm_prep_code <= 90 then
                        set cfm_prep_bonus to CFM_BOUNDARY_BONUS
                    end
                end
                if cfm_prep_code >= 65 and cfm_prep_code <= 90 then
                    set cfm_prep_folded to cfm_prep_code + 32
                else
                    set cfm_prep_folded to cfm_prep_code
                end
                append("cfm_prep_folded_codes", cfm_prep_folded)
                append("cfm_prep_original", cfm_prep_index)
                append("cfm_prep_bytes", cfm_prep_scan)
                append("cfm_prep_bonuses", cfm_prep_bonus)
            else
                set cfm_prep_bonus to _cfm_boundary_bonus(cfm_prep_prev, cfm_prep_code, cfm_prep_index)
                set cfm_prep_piece to _cfm_fold_codepoint(cfm_prep_code)
                set cfm_prep_piece_index to 0
                while cfm_prep_piece_index < length(cfm_prep_piece)
                    append("cfm_prep_folded_codes", cfm_prep_piece[cfm_prep_piece_index])
                    append("cfm_prep_original", cfm_prep_index)
                    append("cfm_prep_bytes", cfm_prep_scan)
                    if cfm_prep_piece_index is 0 then
                        append("cfm_prep_bonuses", cfm_prep_bonus)
                    else
                        append("cfm_prep_bonuses", 0)
                    end
                    set cfm_prep_piece_index to cfm_prep_piece_index + 1
                end
            end
            set cfm_prep_prev to cfm_prep_code
            set cfm_prep_scan to cfm_prep_scan + cfm_prep_size
            set cfm_prep_index to cfm_prep_index + 1
        end
        give back {
            folded_codes: cfm_prep_folded_codes,
            original_indexes: cfm_prep_original,
            byte_positions: cfm_prep_bytes,
            boundary_bonuses: cfm_prep_bonuses
        }
    end

    to _cfm_no_match(pattern, candidate)
        give back {
            matched: no,
            pattern: pattern,
            candidate: candidate,
            score: 0,
            positions: [],
            byte_positions: [],
            char_positions: [],
            indices: [],
            matched_positions: [],
            base_score: 0,
            start_bonus: 0,
            boundary_bonus: 0,
            consecutive_bonus: 0,
            gap_penalty: 0,
            exact_bonus: 0,
            start: 0,
            boundary: 0,
            consecutive: 0,
            match_length: 0
        }
    end

    to _cfm_greedy_positions(pattern_chars, candidate_chars)
        set cfm_gp_positions to []
        set cfm_gp_search to 0
        set cfm_gp_index to 0
        set cfm_gp_candidate_length to length(candidate_chars)
        while cfm_gp_index < length(pattern_chars)
            set cfm_gp_char to pattern_chars[cfm_gp_index]
            set cfm_gp_found to nothing
            set cfm_gp_scan to cfm_gp_search
            while cfm_gp_scan < cfm_gp_candidate_length
                if candidate_chars[cfm_gp_scan] is cfm_gp_char then
                    set cfm_gp_found to cfm_gp_scan
                    set cfm_gp_scan to cfm_gp_candidate_length
                else
                    set cfm_gp_scan to cfm_gp_scan + 1
                end
            end
            if cfm_gp_found is nothing then
                give back nothing
            end
            append("cfm_gp_positions", cfm_gp_found)
            set cfm_gp_search to cfm_gp_found + 1
            set cfm_gp_index to cfm_gp_index + 1
        end
        give back cfm_gp_positions
    end

    to _cfm_dp_positions(pattern_chars, candidate_chars, prepared)
        set cfm_dp_m to length(pattern_chars)
        set cfm_dp_n to length(candidate_chars)
        set cfm_dp_choices to []

        set cfm_dp_prev to []
        set cfm_dp_first_choice to []
        set cfm_dp_first_char to pattern_chars[0]
        set cfm_dp_i to 0
        while cfm_dp_i < cfm_dp_n
            set cfm_dp_value to nothing
            if candidate_chars[cfm_dp_i] is cfm_dp_first_char then
                set cfm_dp_value to 1 + prepared.boundary_bonuses[cfm_dp_i]
            end
            append("cfm_dp_prev", cfm_dp_value)
            append("cfm_dp_first_choice", -1)
            set cfm_dp_i to cfm_dp_i + 1
        end
        append("cfm_dp_choices", cfm_dp_first_choice)

        set cfm_dp_j to 1
        while cfm_dp_j < cfm_dp_m
            set cfm_dp_prefix_score to []
            set cfm_dp_prefix_index to []
            set cfm_dp_prefix_best to nothing
            set cfm_dp_prefix_at to -1
            set cfm_dp_k to 0
            while cfm_dp_k < cfm_dp_n
                set cfm_dp_prev_value to cfm_dp_prev[cfm_dp_k]
                if cfm_dp_prev_value is not nothing then
                    if cfm_dp_prefix_best is nothing then
                        set cfm_dp_prefix_best to cfm_dp_prev_value
                        set cfm_dp_prefix_at to cfm_dp_k
                    else if cfm_dp_prev_value > cfm_dp_prefix_best then
                        set cfm_dp_prefix_best to cfm_dp_prev_value
                        set cfm_dp_prefix_at to cfm_dp_k
                    end
                end
                append("cfm_dp_prefix_score", cfm_dp_prefix_best)
                append("cfm_dp_prefix_index", cfm_dp_prefix_at)
                set cfm_dp_k to cfm_dp_k + 1
            end

            set cfm_dp_current to []
            set cfm_dp_current_choice to []
            set cfm_dp_pchar to pattern_chars[cfm_dp_j]
            set cfm_dp_i to 0
            while cfm_dp_i < cfm_dp_n
                set cfm_dp_best to nothing
                set cfm_dp_best_prev to -1
                if candidate_chars[cfm_dp_i] is cfm_dp_pchar then
                    set cfm_dp_char_bonus to 1 + prepared.boundary_bonuses[cfm_dp_i]

                    if cfm_dp_i > 0 then
                        if cfm_dp_prev[cfm_dp_i - 1] is not nothing then
                            set cfm_dp_best to cfm_dp_prev[cfm_dp_i - 1] + cfm_dp_char_bonus + CFM_CONSECUTIVE_BONUS
                            set cfm_dp_best_prev to cfm_dp_i - 1
                        end
                    end

                    if cfm_dp_i >= 2 then
                        if cfm_dp_prev[cfm_dp_i - 2] is not nothing then
                            set cfm_dp_candidate to cfm_dp_prev[cfm_dp_i - 2] + cfm_dp_char_bonus - 1
                            if cfm_dp_best is nothing then
                                set cfm_dp_best to cfm_dp_candidate
                                set cfm_dp_best_prev to cfm_dp_i - 2
                            else if cfm_dp_candidate > cfm_dp_best then
                                set cfm_dp_best to cfm_dp_candidate
                                set cfm_dp_best_prev to cfm_dp_i - 2
                            end
                        end
                    end

                    if cfm_dp_i >= 3 then
                        if cfm_dp_prev[cfm_dp_i - 3] is not nothing then
                            set cfm_dp_candidate to cfm_dp_prev[cfm_dp_i - 3] + cfm_dp_char_bonus - 2
                            if cfm_dp_best is nothing then
                                set cfm_dp_best to cfm_dp_candidate
                                set cfm_dp_best_prev to cfm_dp_i - 3
                            else if cfm_dp_candidate > cfm_dp_best then
                                set cfm_dp_best to cfm_dp_candidate
                                set cfm_dp_best_prev to cfm_dp_i - 3
                            end
                        end
                    end

                    if cfm_dp_i >= 4 then
                        if cfm_dp_prefix_score[cfm_dp_i - 4] is not nothing then
                            set cfm_dp_candidate to cfm_dp_prefix_score[cfm_dp_i - 4] + cfm_dp_char_bonus - 3
                            if cfm_dp_best is nothing then
                                set cfm_dp_best to cfm_dp_candidate
                                set cfm_dp_best_prev to cfm_dp_prefix_index[cfm_dp_i - 4]
                            else if cfm_dp_candidate > cfm_dp_best then
                                set cfm_dp_best to cfm_dp_candidate
                                set cfm_dp_best_prev to cfm_dp_prefix_index[cfm_dp_i - 4]
                            end
                        end
                    end
                end
                append("cfm_dp_current", cfm_dp_best)
                append("cfm_dp_current_choice", cfm_dp_best_prev)
                set cfm_dp_i to cfm_dp_i + 1
            end

            append("cfm_dp_choices", cfm_dp_current_choice)
            set cfm_dp_prev to cfm_dp_current
            set cfm_dp_j to cfm_dp_j + 1
        end

        set cfm_dp_best_end to -1
        set cfm_dp_best_score to nothing
        set cfm_dp_i to 0
        while cfm_dp_i < cfm_dp_n
            if cfm_dp_prev[cfm_dp_i] is not nothing then
                if cfm_dp_best_score is nothing then
                    set cfm_dp_best_score to cfm_dp_prev[cfm_dp_i]
                    set cfm_dp_best_end to cfm_dp_i
                else if cfm_dp_prev[cfm_dp_i] > cfm_dp_best_score then
                    set cfm_dp_best_score to cfm_dp_prev[cfm_dp_i]
                    set cfm_dp_best_end to cfm_dp_i
                end
            end
            set cfm_dp_i to cfm_dp_i + 1
        end

        if cfm_dp_best_end < 0 then
            give back nothing
        end

        set cfm_dp_reverse to []
        set cfm_dp_cur_j to cfm_dp_m - 1
        set cfm_dp_cur_i to cfm_dp_best_end
        while cfm_dp_cur_j >= 0
            append("cfm_dp_reverse", cfm_dp_cur_i)
            if cfm_dp_cur_j > 0 then
                set cfm_dp_cur_i to cfm_dp_choices[cfm_dp_cur_j][cfm_dp_cur_i]
            end
            set cfm_dp_cur_j to cfm_dp_cur_j - 1
        end

        set cfm_dp_positions to []
        set cfm_dp_position_index to length(cfm_dp_reverse) - 1
        while cfm_dp_position_index >= 0
            append("cfm_dp_positions", cfm_dp_reverse[cfm_dp_position_index])
            set cfm_dp_position_index to cfm_dp_position_index - 1
        end
        give back cfm_dp_positions
    end

    to _cfm_details_from_positions(pattern, candidate, folded_pattern_codes, prepared, positions)
        set cfm_det_char_positions to []
        set cfm_det_byte_positions to []
        set cfm_det_last_original to -1
        set cfm_det_start_bonus to 0
        set cfm_det_boundary_bonus to 0
        set cfm_det_consecutive_bonus to 0
        set cfm_det_gap_penalty to 0
        set cfm_det_index to 0
        while cfm_det_index < length(positions)
            set cfm_det_folded_position to positions[cfm_det_index]
            set cfm_det_original to prepared.original_indexes[cfm_det_folded_position]
            if cfm_det_original is not cfm_det_last_original then
                append("cfm_det_char_positions", cfm_det_original)
                append("cfm_det_byte_positions", prepared.byte_positions[cfm_det_folded_position])
                set cfm_det_last_original to cfm_det_original
            end

            set cfm_det_char_bonus to prepared.boundary_bonuses[cfm_det_folded_position]
            if cfm_det_index is 0 then
                if cfm_det_folded_position is 0 then
                    set cfm_det_start_bonus to cfm_det_char_bonus
                else
                    set cfm_det_boundary_bonus to cfm_det_boundary_bonus + cfm_det_char_bonus
                end
            else
                set cfm_det_boundary_bonus to cfm_det_boundary_bonus + cfm_det_char_bonus
                set cfm_det_previous to positions[cfm_det_index - 1]
                if cfm_det_folded_position is cfm_det_previous + 1 then
                    set cfm_det_consecutive_bonus to cfm_det_consecutive_bonus + CFM_CONSECUTIVE_BONUS
                else
                    set cfm_det_gap to cfm_det_folded_position - cfm_det_previous - 1
                    if cfm_det_gap > CFM_MAX_GAP_PENALTY then
                        set cfm_det_gap to CFM_MAX_GAP_PENALTY
                    end
                    set cfm_det_gap_penalty to cfm_det_gap_penalty + cfm_det_gap
                end
            end
            set cfm_det_index to cfm_det_index + 1
        end

        set cfm_det_exact_bonus to 0
        if _cfm_same_codes(folded_pattern_codes, prepared.folded_codes) then
            set cfm_det_exact_bonus to CFM_EXACT_BONUS
        end

        set cfm_det_base to length(folded_pattern_codes)
        set cfm_det_score to cfm_det_base + cfm_det_start_bonus + cfm_det_boundary_bonus + cfm_det_consecutive_bonus - cfm_det_gap_penalty + cfm_det_exact_bonus
        if cfm_det_score < 1 then
            set cfm_det_score to 1
        end

        give back {
            matched: yes,
            pattern: pattern,
            candidate: candidate,
            score: cfm_det_score,
            positions: cfm_det_byte_positions,
            byte_positions: cfm_det_byte_positions,
            char_positions: cfm_det_char_positions,
            indices: cfm_det_char_positions,
            matched_positions: cfm_det_byte_positions,
            base_score: cfm_det_base,
            start_bonus: cfm_det_start_bonus,
            boundary_bonus: cfm_det_boundary_bonus,
            consecutive_bonus: cfm_det_consecutive_bonus,
            gap_penalty: cfm_det_gap_penalty,
            exact_bonus: cfm_det_exact_bonus,
            start: cfm_det_start_bonus,
            boundary: cfm_det_boundary_bonus,
            consecutive: cfm_det_consecutive_bonus,
            match_length: length(positions)
        }
    end

    to _cfm_empty_match(pattern, candidate)
        give back {
            matched: yes,
            pattern: pattern,
            candidate: candidate,
            score: 0,
            positions: [],
            byte_positions: [],
            char_positions: [],
            indices: [],
            matched_positions: [],
            base_score: 0,
            start_bonus: 0,
            boundary_bonus: 0,
            consecutive_bonus: 0,
            gap_penalty: 0,
            exact_bonus: 0,
            start: 0,
            boundary: 0,
            consecutive: 0,
            match_length: 0
        }
    end

    to _cfm_match(pattern, candidate)
        set cfm_m_pattern to _cfm_text(pattern, "pattern")
        set cfm_m_candidate to _cfm_text(candidate, "candidate")

        if length(cfm_m_pattern) is 0 then
            give back _cfm_empty_match(cfm_m_pattern, cfm_m_candidate)
        end

        if length(cfm_m_pattern) > CFM_MAX_INPUT_LENGTH or length(cfm_m_candidate) > CFM_MAX_INPUT_LENGTH then
            _cfm_fail("pattern or candidate exceeds the maximum input length of " + to_text(CFM_MAX_INPUT_LENGTH) + " code points")
        end

        if length(cfm_m_pattern) * length(cfm_m_candidate) > CFM_MAX_WORK then
            _cfm_fail("pattern and candidate exceed the maximum matching work budget of " + to_text(CFM_MAX_WORK) + " cells")
        end

        set cfm_m_folded_pattern_codes to _cfm_fold_codes(cfm_m_pattern)
        set cfm_m_pattern_length to length(cfm_m_folded_pattern_codes)

        if cfm_m_pattern_length is 0 then
            give back _cfm_empty_match(cfm_m_pattern, cfm_m_candidate)
        end

        if cfm_m_pattern_length * length(cfm_m_candidate) > CFM_MAX_WORK then
            _cfm_fail("pattern and candidate exceed the maximum matching work budget of " + to_text(CFM_MAX_WORK) + " cells")
        end

        set cfm_m_prepared to _cfm_prepare(cfm_m_candidate)
        set cfm_m_folded_candidate_codes to cfm_m_prepared.folded_codes
        set cfm_m_candidate_length to length(cfm_m_folded_candidate_codes)

        if cfm_m_pattern_length > cfm_m_candidate_length then
            give back _cfm_no_match(cfm_m_pattern, cfm_m_candidate)
        end

        if cfm_m_pattern_length * cfm_m_candidate_length > CFM_MAX_WORK then
            _cfm_fail("pattern and candidate exceed the maximum matching work budget of " + to_text(CFM_MAX_WORK) + " cells")
        end

        set cfm_m_positions to nothing
        if cfm_m_pattern_length * cfm_m_candidate_length > CFM_MAX_CELLS then
            set cfm_m_positions to _cfm_greedy_positions(cfm_m_folded_pattern_codes, cfm_m_folded_candidate_codes)
        else
            set cfm_m_positions to _cfm_dp_positions(cfm_m_folded_pattern_codes, cfm_m_folded_candidate_codes, cfm_m_prepared)
        end

        if cfm_m_positions is nothing then
            give back _cfm_no_match(cfm_m_pattern, cfm_m_candidate)
        end

        give back _cfm_details_from_positions(cfm_m_pattern, cfm_m_candidate, cfm_m_folded_pattern_codes, cfm_m_prepared, cfm_m_positions)
    end

    to fuzzy_match(pattern, candidate)
        give back _cfm_match(pattern, candidate)
    end

    to fuzzy_score(pattern, candidate)
        set cfm_fs_details to _cfm_match(pattern, candidate)
        if cfm_fs_details.matched is no then
            give back nothing
        end
        give back cfm_fs_details.score
    end

    to match_positions(pattern, candidate)
        set cfm_mp_details to _cfm_match(pattern, candidate)
        if cfm_mp_details.matched is no then
            give back []
        end
        give back cfm_mp_details.positions
    end

    to _cfm_candidate_value(item, index)
        if is_text(item) then
            give back item
        end
        if is_record(item) then
            set cfm_cv_names to ["text", "value", "candidate", "label", "name"]
            for each cfm_cv_name in cfm_cv_names
                if cfm_cv_name is in keys(item) then
                    set cfm_cv_value to collections.field(item, cfm_cv_name)
                    if is_text(cfm_cv_value) then
                        give back cfm_cv_value
                    end
                end
            end
        end
        _cfm_fail("candidate at index " + to_text(index) + " must be text or a record with a text field")
        give back ""
    end

    to _cfm_result_before(first, second)
        if first.score > second.score then
            give back yes
        end
        if first.score < second.score then
            give back no
        end
        if first.index < second.index then
            give back yes
        end
        give back no
    end

    to _cfm_sort_results(results)
        set cfm_sort_values to results
        set cfm_sort_count to length(cfm_sort_values)
        if cfm_sort_count < 2 then
            give back cfm_sort_values
        end
        set cfm_sort_width to 1
        while cfm_sort_width < cfm_sort_count
            set cfm_sort_merged to []
            set cfm_sort_start to 0
            while cfm_sort_start < cfm_sort_count
                set cfm_sort_middle to cfm_sort_start + cfm_sort_width
                set cfm_sort_stop to cfm_sort_start + cfm_sort_width + cfm_sort_width
                if cfm_sort_middle > cfm_sort_count then
                    set cfm_sort_middle to cfm_sort_count
                end
                if cfm_sort_stop > cfm_sort_count then
                    set cfm_sort_stop to cfm_sort_count
                end
                set cfm_sort_left to cfm_sort_start
                set cfm_sort_right to cfm_sort_middle
                while cfm_sort_left < cfm_sort_middle and cfm_sort_right < cfm_sort_stop
                    if _cfm_result_before(cfm_sort_values[cfm_sort_right], cfm_sort_values[cfm_sort_left]) then
                        append("cfm_sort_merged", cfm_sort_values[cfm_sort_right])
                        set cfm_sort_right to cfm_sort_right + 1
                    else
                        append("cfm_sort_merged", cfm_sort_values[cfm_sort_left])
                        set cfm_sort_left to cfm_sort_left + 1
                    end
                end
                while cfm_sort_left < cfm_sort_middle
                    append("cfm_sort_merged", cfm_sort_values[cfm_sort_left])
                    set cfm_sort_left to cfm_sort_left + 1
                end
                while cfm_sort_right < cfm_sort_stop
                    append("cfm_sort_merged", cfm_sort_values[cfm_sort_right])
                    set cfm_sort_right to cfm_sort_right + 1
                end
                set cfm_sort_start to cfm_sort_stop
            end
            set cfm_sort_values to cfm_sort_merged
            set cfm_sort_width to cfm_sort_width + cfm_sort_width
        end
        give back cfm_sort_values
    end

    to _cfm_limit(options)
        if options is nothing then
            give back nothing
        end
        set cfm_l_value to options
        if is_record(options) then
            if not ("limit" is in keys(options)) then
                _cfm_fail("limit option record must contain a limit field")
            end
            set cfm_l_value to collections.field(options, "limit")
        end
        if cfm_l_value is nothing then
            _cfm_fail("limit must be a whole number")
        end
        if not is_number(cfm_l_value) then
            _cfm_fail("limit must be a whole number")
        end
        if cfm_l_value is not math.floor(cfm_l_value) then
            _cfm_fail("limit must be a whole number")
        end
        if cfm_l_value < 0 then
            _cfm_fail("limit must not be negative")
        end
        give back cfm_l_value
    end

    to fuzzy_filter(pattern, candidates, options)
        set cfm_filter_pattern to _cfm_text(pattern, "pattern")
        if not is_list(candidates) then
            _cfm_fail("candidates must be a list")
        end
        set cfm_filter_limit to _cfm_limit(options)

        if cfm_filter_limit is 0 then
            set cfm_filter_check to 0
            while cfm_filter_check < length(candidates)
                _cfm_candidate_value(candidates[cfm_filter_check], cfm_filter_check)
                set cfm_filter_check to cfm_filter_check + 1
            end
            give back []
        end

        set cfm_filter_results to []
        set cfm_filter_index to 0
        while cfm_filter_index < length(candidates)
            set cfm_filter_item to candidates[cfm_filter_index]
            set cfm_filter_text to _cfm_candidate_value(cfm_filter_item, cfm_filter_index)
            set cfm_filter_details to _cfm_match(cfm_filter_pattern, cfm_filter_text)
            if cfm_filter_details.matched is yes then
                set cfm_filter_result to {
                    index: cfm_filter_index,
                    value: cfm_filter_item,
                    candidate: cfm_filter_text,
                    text: cfm_filter_text,
                    matched: yes,
                    score: cfm_filter_details.score,
                    positions: cfm_filter_details.positions,
                    byte_positions: cfm_filter_details.byte_positions,
                    char_positions: cfm_filter_details.char_positions,
                    indices: cfm_filter_details.char_positions,
                    matched_positions: cfm_filter_details.byte_positions,
                    base_score: cfm_filter_details.base_score,
                    start_bonus: cfm_filter_details.start_bonus,
                    boundary_bonus: cfm_filter_details.boundary_bonus,
                    consecutive_bonus: cfm_filter_details.consecutive_bonus,
                    gap_penalty: cfm_filter_details.gap_penalty,
                    exact_bonus: cfm_filter_details.exact_bonus,
                    start: cfm_filter_details.start_bonus,
                    boundary: cfm_filter_details.boundary_bonus,
                    consecutive: cfm_filter_details.consecutive_bonus,
                    match_length: cfm_filter_details.match_length
                }
                append("cfm_filter_results", cfm_filter_result)
            end
            set cfm_filter_index to cfm_filter_index + 1
        end

        set cfm_filter_sorted to _cfm_sort_results(cfm_filter_results)
        if cfm_filter_limit is nothing then
            give back cfm_filter_sorted
        end
        if cfm_filter_limit >= length(cfm_filter_sorted) then
            give back cfm_filter_sorted
        end
        set cfm_filter_out to []
        set cfm_filter_position to 0
        while cfm_filter_position < cfm_filter_limit
            append("cfm_filter_out", cfm_filter_sorted[cfm_filter_position])
            set cfm_filter_position to cfm_filter_position + 1
        end
        give back cfm_filter_out
    end

    export fuzzy_match, fuzzy_score, fuzzy_filter, match_positions
end
