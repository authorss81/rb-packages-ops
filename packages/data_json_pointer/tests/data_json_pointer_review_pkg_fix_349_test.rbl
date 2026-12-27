// Review fixes for pkg-fix-349: complete Unicode diagnostic sanitization,
// assertion-independent fail-closed refusal guards, bounded parsing, and
// refusal (never sentinel) for out-of-range array helper calls.

test "refusal previews sanitize Unicode controls line separators bidi format and quotes"
    import data_json_pointer as pointer
    set unsafe_scalars to [
        "\u0000",
        "\u001f",
        "\u007f",
        "\u0080",
        "\u0085",
        "\u009f",
        "\u00ad",
        "\u034f",
        "\u061c",
        "\u115f",
        "\u180b",
        "\u180c",
        "\u180d",
        "\u180e",
        "\u200b",
        "\u200e",
        "\u2028",
        "\u2029",
        "\u202a",
        "\u202e",
        "\u2066",
        "\u2069",
        "\u3164",
        "\ufe0f",
        "\ufeff",
        "\uffa9",
        "\ufff9",
        "'",
        "\"",
        "\\",
        bytes.text([243, 160, 128, 129]),
        bytes.text([243, 160, 132, 128]),
        bytes.text([243, 160, 135, 175])
    ]
    set hostile_token to ""
    set index to 0
    while index is less than length(unsafe_scalars)
        set hostile_token to hostile_token + unsafe_scalars[index]
        set index to index + 1
    end
    expect length(hostile_token) is less than 48 to be yes

    set probes to [
        to pointer.parse_json_pointer("/a" + hostile_token + "~2") end,
        to pointer.resolve_json_pointer({}, "/" + hostile_token) end,
        to pointer.resolve_json_pointer([1], "/" + hostile_token) end,
        to pointer.resolve_json_pointer(1, "/" + hostile_token) end,
        to pointer._djp_refuse(hostile_token) end
    ]
    set position to 0
    while position is less than length(probes)
        set caught to no
        set message to ""
        set probe to probes[position]
        try
            probe()
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "data_json_pointer:") to be yes
        expect length(message) is less than 220 to be yes
        expect contains(message, hostile_token) to be no
        set forbidden_index to 0
        while forbidden_index is less than length(unsafe_scalars)
            set scalar to unsafe_scalars[forbidden_index]
            if scalar is not "'" and scalar is not "\"" then
                expect contains(message, scalar) to be no
            end
            set forbidden_index to forbidden_index + 1
        end
        set position to position + 1
    end

    set direct_preview to pointer._djp_token_preview(hostile_token)
    set forbidden_index to 0
    while forbidden_index is less than length(unsafe_scalars)
        expect contains(direct_preview, unsafe_scalars[forbidden_index]) to be no
        set forbidden_index to forbidden_index + 1
    end
    // Derived diagnostics retain only their fixed framing quotes, never the
    // attacker's quote characters.
    set quote_token to "a'\"b~2"
    set quote_message to ""
    try
        pointer.parse_json_pointer("/" + quote_token)
    catch error of Runtime problem
        set quote_message to to_text(problem.message)
    end
    expect contains(quote_message, "a'") to be no
    expect contains(quote_message, "\"b") to be no
    set slash_message to ""
    try
        pointer.parse_json_pointer("/a\\b~2")
    catch error of Runtime problem
        set slash_message to to_text(problem.message)
    end
    expect contains(slash_message, "data_json_pointer:") to be yes
    expect contains(slash_message, "\\") to be no
end

test "refusal helper fails closed without assertion and rejects permissive sentinels"
    import data_json_pointer as pointer

    // The direct refusal path raises a package-prefixed Runtime failure on
    // every rejection. It does not depend on assert or on a chain of coercions
    // whose sentinel results could be returned.
    set caught to no
    set message to ""
    try
        pointer._djp_refuse("probe\u0000\n\u202e'")
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "data_json_pointer:") to be yes
    expect contains(message, "probe") to be yes
    expect contains(message, "\u0000") to be no
    expect contains(message, "\n") to be no
    expect contains(message, "\u202e") to be no
    // The runtime's field-error wrapper adds only its own fixed framing
    // quotes; the attacker's apostrophe is sanitized away before lookup.
    expect contains(message, "probe'") to be no
    expect contains(message, "probe?") to be yes

    // Public refusal paths have no assert gate, so every call below executes
    // the assertion-free fallback directly even in this normal build. Each
    // probe must throw and leave the marker untouched rather than return any
    // value or sentinel.
    set refusal_probes to [
        to pointer.parse_json_pointer(7) end,
        to pointer.parse_json_pointer("not-a-pointer") end,
        to pointer.parse_json_pointer("/a~2") end,
        to pointer.escape_pointer_token(7) end,
        to pointer.resolve_json_pointer({}, "/missing") end,
        to pointer.resolve_json_pointer({}, [7]) end,
        to pointer.resolve_json_pointer({}, ["ok", "missing"]) end,
        to pointer._djp_refuse("public refusal probe") end
    ]
    set probe_index to 0
    while probe_index is less than length(refusal_probes)
        set probe_caught to no
        set probe_returned to "unset"
        set probe_message to ""
        set probe to refusal_probes[probe_index]
        try
            set probe_returned to probe()
        catch error of Runtime problem
            set probe_caught to yes
            set probe_message to to_text(problem.message)
        end
        expect probe_caught to be yes
        expect probe_returned to be "unset"
        expect contains(probe_message, "data_json_pointer:") to be yes
        set probe_index to probe_index + 1
    end

    // Direct assertion-free fallback probe: verify it refuses every public
    // refusal reason with a catchable package-prefixed Runtime failure and
    // never returns a sentinel value.
    set stripped_reasons to [
        "pointer must be text",
        "pointer must be empty or start with '/'",
        "invalid escape sequence in token '~2'",
        "record has no key 'missing'",
        "array index '9' is out of range",
        "cannot descend into number with token 'a'",
        "token at position 0 must be valid UTF-8 text"
    ]
    set reason_index to 0
    while reason_index is less than length(stripped_reasons)
        set stripped_message to ""
        set stripped_caught to no
        set stripped_returned to nothing
        try
            set stripped_returned to pointer._djp_fail_closed("data_json_pointer: " + stripped_reasons[reason_index])
            set stripped_message to "returned: " + to_text(stripped_returned)
        catch error of Runtime problem
            set stripped_caught to yes
            set stripped_message to to_text(problem.message)
        end
        expect stripped_caught to be yes
        expect contains(stripped_message, "data_json_pointer:") to be yes
        set sanitized_reason to pointer._djp_sanitize_prefix(stripped_reasons[reason_index], 256)
        expect contains(stripped_message, sanitized_reason) to be yes
        expect stripped_returned to be nothing
        set reason_index to reason_index + 1
    end

    // Non-text and permissive-host sentinel inputs must still refuse rather
    // than return any sentinel value.
    set bad_fallback_inputs to [nothing, 0, 0 - 999, yes, no, [], [1], {}, {value: 1}]
    set special_kinds to ["nan", "pos_inf", "neg_inf"]
    set special_index to 0
    while special_index is less than length(special_kinds)
        set built to no
        set special to nothing
        try
            if special_kinds[special_index] is "nan" then
                set special to 0.0 / 0.0
            else if special_kinds[special_index] is "pos_inf" then
                set special to 1.0 / 0.0
            else
                set special to (0 - 1.0) / 0.0
            end
            set built to yes
        catch problem
            set built to no
        end
        if built then
            set bad_fallback_inputs to push(bad_fallback_inputs, special)
        end
        set special_index to special_index + 1
    end
    set fallback_index to 0
    while fallback_index is less than length(bad_fallback_inputs)
        set fallback_caught to no
        set fallback_message to ""
        set fallback_returned to "unset"
        try
            set fallback_returned to pointer._djp_fail_closed(bad_fallback_inputs[fallback_index])
        catch error of Runtime problem
            set fallback_caught to yes
            set fallback_message to to_text(problem.message)
        end
        expect fallback_caught to be yes
        expect fallback_returned to be "unset"
        expect contains(fallback_message, "data_json_pointer:") to be yes
        set fallback_index to fallback_index + 1
    end

    expect pointer._djp_parse_array_index("0", 1) to be 0
    expect pointer._djp_parse_array_index("9", 10) to be 9
    expect pointer._djp_parse_array_index("24", 25.0) to be 24
    expect pointer._djp_parse_array_index("4095", 4096) to be 4095

    set out_of_range to [
        ["10", 10],
        ["11", 10],
        ["25", 25.0],
        ["0", 0],
        ["0", 0.0],
        ["99", 10],
        ["1", 1],
        ["4096", 4096],
        ["999999999999999999999999", 10],
        ["9007199254740993", 9007199254740994]
    ]
    set position to 0
    while position is less than length(out_of_range)
        set pair to out_of_range[position]
        set refused to no
        set refused_message to ""
        try
            set sentinel to pointer._djp_parse_array_index(pair[0], pair[1])
        catch error of Runtime problem
            set refused to yes
            set refused_message to to_text(problem.message)
        end
        expect refused to be yes
        expect contains(refused_message, "data_json_pointer:") to be yes
        set position to position + 1
    end
end

test "pointer token and token-list size caps reject oversized attacker input"
    import data_json_pointer as pointer
    to djp_repeat(chunk, count)
        set out to ""
        set remaining to count
        set unit to chunk
        while remaining > 0
            if remaining % 2 is 1 then
                set out to out + unit
            end
            set remaining to floor(remaining / 2)
            if remaining > 0 then
                set unit to unit + unit
            end
        end
        give back out
    end

    set max_token to djp_repeat("a", 4096)
    expect length(max_token) to be 4096
    expect pointer.parse_json_pointer("/" + max_token) to be [max_token]
    expect pointer.escape_pointer_token(max_token) to be max_token
    expect pointer._djp_valid_escape(max_token) to be yes
    expect pointer._djp_decode_token(max_token) to be max_token
    expect pointer._djp_is_array_index(djp_repeat("9", 4096)) to be yes
    set boundary_resolved to no
    set boundary_message to ""
    try
        pointer._djp_resolve_tokens({}, [max_token])
    catch error of Runtime problem
        set boundary_resolved to yes
        set boundary_message to to_text(problem.message)
    end
    expect boundary_resolved to be yes
    expect contains(boundary_message, "record has no key") to be yes
    expect contains(boundary_message, "maximum length") to be no

    set over_token to max_token + "a"
    expect length(over_token) to be 4097
    set token_probes to [
        to pointer.parse_json_pointer("/" + over_token) end,
        to pointer._djp_decode_token(over_token) end,
        to pointer.escape_pointer_token(over_token) end,
        to pointer._djp_parse_array_index(over_token, 10) end,
        to pointer._djp_resolve_tokens({}, [over_token]) end
    ]
    set position to 0
    while position is less than length(token_probes)
        set caught to no
        set message to ""
        set probe to token_probes[position]
        try
            probe()
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "data_json_pointer:") to be yes
        set position to position + 1
    end
    expect pointer._djp_valid_escape(over_token) to be no
    expect pointer._djp_is_array_index(over_token) to be no

    // Pointer cap: 16 tokens of 4095 chars plus separators = 65536 chars.
    set unit_token to djp_repeat("b", 4095)
    set max_pointer_parts to []
    set index to 0
    while index < 16
        set max_pointer_parts to push(max_pointer_parts, unit_token)
        set index to index + 1
    end
    set max_pointer to "/" + text.join(max_pointer_parts, "/")
    expect length(max_pointer) to be 65536
    set parsed to pointer.parse_json_pointer(max_pointer)
    expect length(parsed) to be 16
    set over_pointer to max_pointer + "/"
    expect length(over_pointer) to be 65537
    set caught to no
    set message to ""
    try
        pointer.parse_json_pointer(over_pointer)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "data_json_pointer:") to be yes
    expect contains(message, "maximum length") to be yes

    // Token count cap: 4096 empty tokens parse; 4097 are refused.
    set cap_pointer to djp_repeat("/", 4096)
    set cap_tokens to pointer.parse_json_pointer(cap_pointer)
    expect length(cap_tokens) to be 4096
    set over_pointer_tokens to djp_repeat("/", 4097)
    set caught to no
    set message to ""
    try
        pointer.parse_json_pointer(over_pointer_tokens)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "data_json_pointer:") to be yes
    expect contains(message, "maximum") to be yes

    set many_tokens to []
    set index to 0
    while index < 4097
        set many_tokens to push(many_tokens, "")
        set index to index + 1
    end
    set caught to no
    set message to ""
    try
        pointer._djp_resolve_tokens({}, many_tokens)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "data_json_pointer:") to be yes
    expect contains(message, "4096") to be yes
end

test "well-formed scalar validation rejects surrogate ranges and malformed host text"
    import data_json_pointer as pointer

    expect pointer._djp_is_surrogate_codepoint(55295) to be no
    expect pointer._djp_is_surrogate_codepoint(55296) to be yes
    expect pointer._djp_is_surrogate_codepoint(56319) to be yes
    expect pointer._djp_is_surrogate_codepoint(56320) to be yes
    expect pointer._djp_is_surrogate_codepoint(57343) to be yes
    expect pointer._djp_is_surrogate_codepoint(57344) to be no
    expect pointer._djp_is_surrogate_codepoint(0 - 1) to be no
    expect pointer._djp_is_surrogate_codepoint(55296.5) to be no
    expect pointer._djp_is_surrogate_codepoint("55296") to be no
    expect pointer._djp_is_surrogate_codepoint(nothing) to be no

    set good_texts to ["", "a", "é", "😀", "👨‍👩‍👧‍👦", "\u0000", "\u202e", "\ufffd", "a\u0000b\tc\nd", "e\u0301"]
    set position to 0
    while position is less than length(good_texts)
        expect pointer._djp_is_well_formed_text(good_texts[position]) to be yes
        set position to position + 1
    end
    set bad_texts to [nothing, 7, yes, no, [], {}]
    set position to 0
    while position is less than length(bad_texts)
        expect pointer._djp_is_well_formed_text(bad_texts[position]) to be no
        set position to position + 1
    end

    // Malformed byte sequences either cannot be materialized as host text or
    // must be rejected by the scalar validator and never echoed in diagnostics.
    set malformed_raws to [[192, 128], [224, 128, 128], [237, 160, 128], [237, 191, 191], [244, 144, 128, 128], [255]]
    set constructed_count to 0
    set unconstructible_count to 0
    set position to 0
    while position is less than length(malformed_raws)
        set constructed to no
        set malformed to ""
        set construction_message to ""
        try
            set malformed to bytes.text(malformed_raws[position])
            set constructed to yes
        catch error of Runtime problem
            set constructed to no
            set construction_message to to_text(problem.message)
            expect length(construction_message) is greater than 0 to be yes
        end
        if constructed then
            set constructed_count to constructed_count + 1
            expect pointer._djp_is_well_formed_text(malformed) to be no
            set preview to pointer._djp_token_preview(malformed)
            expect contains(preview, malformed) to be no
            set refused to no
            set refusal_message to ""
            try
                pointer.parse_json_pointer("/" + malformed)
            catch error of Runtime problem
                set refused to yes
                set refusal_message to to_text(problem.message)
            end
            expect refused to be yes
            expect contains(refusal_message, "data_json_pointer:") to be yes
            expect contains(refusal_message, "valid UTF-8 text") to be yes
            expect contains(refusal_message, malformed) to be no
            // Direct and public token-list paths validate every raw token
            // before any text.replace mutation or document traversal.
            set malformed_lists to [[malformed], ["ok", malformed]]
            set list_index to 0
            while list_index < length(malformed_lists)
                set bad_tokens to malformed_lists[list_index]
                set direct_list_refused to no
                set direct_list_message to ""
                try
                    pointer._djp_resolve_tokens({ok: 1}, bad_tokens)
                catch error of Runtime problem
                    set direct_list_refused to yes
                    set direct_list_message to to_text(problem.message)
                end
                expect direct_list_refused to be yes
                expect contains(direct_list_message, "data_json_pointer:") to be yes
                expect contains(direct_list_message, "valid UTF-8 text") to be yes
                expect contains(direct_list_message, malformed) to be no
                set public_list_refused to no
                set public_list_message to ""
                try
                    pointer.resolve_json_pointer({ok: 1}, bad_tokens)
                catch error of Runtime problem
                    set public_list_refused to yes
                    set public_list_message to to_text(problem.message)
                end
                expect public_list_refused to be yes
                expect contains(public_list_message, "data_json_pointer:") to be yes
                expect contains(public_list_message, "valid UTF-8 text") to be yes
                expect contains(public_list_message, malformed) to be no
                set list_index to list_index + 1
            end
        else
            set unconstructible_count to unconstructible_count + 1
        end
        set position to position + 1
    end
    expect constructed_count + unconstructible_count to be length(malformed_raws)
    expect constructed_count + unconstructible_count is greater than 0 to be yes
    if constructed_count is 0 then
        expect unconstructible_count to be length(malformed_raws)
    end
end

test "hard caps run before UTF-8 validation and bound token-list aggregate size"
    import data_json_pointer as pointer
    to djp_rep(chunk, count)
        set out to ""
        set remaining to count
        set unit to chunk
        while remaining > 0
            if remaining % 2 is 1 then
                set out to out + unit
            end
            set remaining to floor(remaining / 2)
            if remaining > 0 then
                set unit to unit + unit
            end
        end
        give back out
    end

    set pointer_cap to 65536
    set at_cap to djp_rep("a", pointer_cap)
    set over_pointer_cap to djp_rep("a", pointer_cap + 1)
    expect length(at_cap) to be pointer_cap
    expect pointer._djp_is_well_formed_text(at_cap) to be yes
    expect pointer._djp_is_well_formed_text(over_pointer_cap) to be no
    expect pointer._djp_is_surrogate_codepoint(0) to be no
    expect pointer._djp_is_surrogate_codepoint(55296) to be yes

    // Oversized public inputs must be rejected by the cheap length cap with a
    // length diagnostic, not by a UTF-8 validation scan or a UTF-8 error.
    set oversize_pointer_message to ""
    try
        pointer.parse_json_pointer("/" + over_pointer_cap)
    catch error of Runtime problem
        set oversize_pointer_message to to_text(problem.message)
    end
    expect contains(oversize_pointer_message, "data_json_pointer:") to be yes
    expect contains(oversize_pointer_message, "maximum length") to be yes
    expect contains(oversize_pointer_message, "UTF-8") to be no

    set over_token to djp_rep("a", 4097)
    set token_probes to [
        to pointer.parse_json_pointer("/" + over_token) end,
        to pointer.escape_pointer_token(over_token) end,
        to pointer._djp_decode_token(over_token) end,
        to pointer._djp_parse_array_index(over_token, 10) end,
        to pointer._djp_resolve_tokens({}, [over_token]) end
    ]
    set position to 0
    while position is less than length(token_probes)
        set message to ""
        set probe to token_probes[position]
        try
            probe()
        catch error of Runtime problem
            set message to to_text(problem.message)
        end
        expect contains(message, "data_json_pointer:") to be yes
        expect contains(message, "maximum length") to be yes
        expect contains(message, "UTF-8") to be no
        set position to position + 1
    end
    expect pointer._djp_valid_escape(over_token) to be no
    expect pointer._djp_is_array_index(over_token) to be no

    // 16 tokens of 4095 chars plus 16 separators exactly fill 65536 pointer
    // chars; 17 tokens exceed the aggregate budget even though each token is
    // individually within the 4096-char cap.
    set unit_token to djp_rep("b", 4095)
    set boundary_tokens to []
    set index to 0
    while index < 16
        set boundary_tokens to push(boundary_tokens, unit_token)
        set index to index + 1
    end
    set boundary_message to ""
    try
        pointer._djp_resolve_tokens({}, boundary_tokens)
    catch error of Runtime problem
        set boundary_message to to_text(problem.message)
    end
    expect contains(boundary_message, "data_json_pointer:") to be yes
    expect contains(boundary_message, "record has no key") to be yes
    expect contains(boundary_message, "aggregate") to be no

    set over_budget_tokens to push(boundary_tokens, unit_token)
    set aggregate_message to ""
    try
        pointer._djp_resolve_tokens({}, over_budget_tokens)
    catch error of Runtime problem
        set aggregate_message to to_text(problem.message)
    end
    expect contains(aggregate_message, "data_json_pointer:") to be yes
    expect contains(aggregate_message, "aggregate") to be yes
    expect contains(aggregate_message, "65536") to be yes
    expect contains(aggregate_message, "record has no key") to be no

    // The public resolve_json_pointer list path applies the same aggregate cap.
    set public_aggregate_message to ""
    try
        pointer.resolve_json_pointer({}, over_budget_tokens)
    catch error of Runtime problem
        set public_aggregate_message to to_text(problem.message)
    end
    expect contains(public_aggregate_message, "data_json_pointer:") to be yes
    expect contains(public_aggregate_message, "aggregate") to be yes
end

test "valid escape seam validates max_chars limits and caps at pointer budget"
    import data_json_pointer as pointer
    to djp_fix_repeat(chunk, count)
        set out to ""
        set remaining to count
        set unit to chunk
        while remaining > 0
            if remaining % 2 is 1 then
                set out to out + unit
            end
            set remaining to floor(remaining / 2)
            if remaining > 0 then
                set unit to unit + unit
            end
        end
        give back out
    end

    expect pointer._djp_valid_escape_up_to("", 0) to be yes
    expect pointer._djp_valid_escape_up_to("a", 0) to be no
    expect pointer._djp_valid_escape_up_to("a~0b", 4) to be yes
    expect pointer._djp_valid_escape_up_to("a~0b", 3) to be no
    expect pointer._djp_valid_escape_up_to("~", 1) to be no
    expect pointer._djp_valid_escape_up_to(7, 10) to be no
    expect pointer._djp_valid_escape_up_to("a", 65537) to be yes
    expect pointer._djp_valid_escape_up_to("a", 65536) to be yes
    expect pointer._djp_valid_escape_up_to("a", 65536.0) to be yes
    expect pointer._djp_valid_escape_up_to("a", 65536.5) to be no
    expect pointer._djp_valid_escape_up_to("", 65536.5) to be no
    expect pointer._djp_valid_escape_up_to("", 999999999.5) to be no
    expect pointer._djp_valid_escape_up_to("a", 0 - 1) to be no
    expect pointer._djp_valid_escape_up_to("a", 2.5) to be no

    // Limits above the package pointer budget are clamped to 65536.
    set over_pointer_budget to djp_fix_repeat("a", 65537)
    expect length(over_pointer_budget) to be 65537
    expect pointer._djp_valid_escape_up_to(over_pointer_budget, 999999999) to be no

    set bad_limits to [nothing, "10", yes, no, [], {}, 0 - 1, 2.5]
    set special_kinds to ["nan", "pos_inf", "neg_inf"]
    set special_index to 0
    while special_index is less than length(special_kinds)
        set built to no
        set special to nothing
        try
            if special_kinds[special_index] is "nan" then
                set special to 0.0 / 0.0
            else if special_kinds[special_index] is "pos_inf" then
                set special to 1.0 / 0.0
            else
                set special to (0 - 1.0) / 0.0
            end
            set built to yes
        catch problem
            set built to no
        end
        if built then
            set bad_limits to push(bad_limits, special)
        end
        set special_index to special_index + 1
    end
    set limit_index to 0
    while limit_index is less than length(bad_limits)
        expect pointer._djp_valid_escape_up_to("a", bad_limits[limit_index]) to be no
        set limit_index to limit_index + 1
    end
end

test "raw aggregate token budget rejects before per-token validation work"
    import data_json_pointer as pointer
    to djp_fix_repeat(chunk, count)
        set out to ""
        set remaining to count
        set unit to chunk
        while remaining > 0
            if remaining % 2 is 1 then
                set out to out + unit
            end
            set remaining to floor(remaining / 2)
            if remaining > 0 then
                set unit to unit + unit
            end
        end
        give back out
    end

    // 64 tokens of 4096 chars are far over the 65536-char aggregate budget.
    // A non-text poison token after the budget is crossed proves the cheap
    // raw aggregate pass refuses before per-token type/UTF-8 validation can
    // report that poison token instead.
    set max_token to djp_fix_repeat("a", 4096)
    set huge_token_list to []
    set index to 0
    while index < 64
        set huge_token_list to push(huge_token_list, max_token)
        set index to index + 1
    end
    set huge_token_list to push(huge_token_list, 7)

    set direct_message to ""
    try
        pointer._djp_resolve_tokens({}, huge_token_list)
    catch error of Runtime problem
        set direct_message to to_text(problem.message)
    end
    expect contains(direct_message, "data_json_pointer:") to be yes
    expect contains(direct_message, "aggregate") to be yes
    expect contains(direct_message, "65536") to be yes
    expect contains(direct_message, "must be text") to be no
    expect contains(direct_message, "maximum length") to be no

    set public_message to ""
    try
        pointer.resolve_json_pointer({}, huge_token_list)
    catch error of Runtime problem
        set public_message to to_text(problem.message)
    end
    expect contains(public_message, "data_json_pointer:") to be yes
    expect contains(public_message, "aggregate") to be yes
    expect contains(public_message, "must be text") to be no

    // An individually oversized token after the raw budget is crossed must
    // also lose to the early aggregate refusal.
    set over_token to djp_fix_repeat("a", 4097)
    set mixed_poison to []
    set index to 0
    while index < 64
        set mixed_poison to push(mixed_poison, max_token)
        set index to index + 1
    end
    set mixed_poison to push(mixed_poison, over_token)
    set mixed_message to ""
    try
        pointer._djp_resolve_tokens({}, mixed_poison)
    catch error of Runtime problem
        set mixed_message to to_text(problem.message)
    end
    expect contains(mixed_message, "data_json_pointer:") to be yes
    expect contains(mixed_message, "aggregate") to be yes
    expect contains(mixed_message, "exceeds maximum length") to be no
end

test "encoded token length diagnostics distinguish 8192 encoded from 4096 decoded"
    import data_json_pointer as pointer
    to djp_fix_repeat(chunk, count)
        set out to ""
        set remaining to count
        set unit to chunk
        while remaining > 0
            if remaining % 2 is 1 then
                set out to out + unit
            end
            set remaining to floor(remaining / 2)
            if remaining > 0 then
                set unit to unit + unit
            end
        end
        give back out
    end

    set max_escaped_encoded to djp_fix_repeat("~0", 4096)
    expect length(max_escaped_encoded) to be 8192
    expect pointer._djp_decode_token(max_escaped_encoded) to be djp_fix_repeat("~", 4096)

    set over_encoded to djp_fix_repeat("a", 8193)
    expect length(over_encoded) to be 8193
    set decode_encoded_message to ""
    try
        pointer._djp_decode_token(over_encoded)
    catch error of Runtime problem
        set decode_encoded_message to to_text(problem.message)
    end
    expect contains(decode_encoded_message, "data_json_pointer:") to be yes
    expect contains(decode_encoded_message, "8192") to be yes
    expect contains(decode_encoded_message, "encoded") to be yes
    expect contains(decode_encoded_message, "4096") to be no

    set parse_encoded_message to ""
    try
        pointer.parse_json_pointer("/" + over_encoded)
    catch error of Runtime problem
        set parse_encoded_message to to_text(problem.message)
    end
    expect contains(parse_encoded_message, "data_json_pointer:") to be yes
    expect contains(parse_encoded_message, "8192") to be yes
    expect contains(parse_encoded_message, "encoded") to be yes
    expect contains(parse_encoded_message, "4096") to be no

    set over_decoded to djp_fix_repeat("a", 4097)
    set decode_decoded_message to ""
    try
        pointer._djp_decode_token(over_decoded)
    catch error of Runtime problem
        set decode_decoded_message to to_text(problem.message)
    end
    expect contains(decode_decoded_message, "data_json_pointer:") to be yes
    expect contains(decode_decoded_message, "4096") to be yes
    expect contains(decode_decoded_message, "encoded") to be no

    set parse_decoded_message to ""
    try
        pointer.parse_json_pointer("/" + over_decoded)
    catch error of Runtime problem
        set parse_decoded_message to to_text(problem.message)
    end
    expect contains(parse_decoded_message, "data_json_pointer:") to be yes
    expect contains(parse_decoded_message, "4096") to be yes
    expect contains(parse_decoded_message, "encoded") to be no
end

test "fail-closed choke point sanitizes direct hostile text and stays catchable"
    import data_json_pointer as pointer
    set hostile to "data_json_pointer: injected\u0000\n\r\t\u202e\ufeff'\"\\\u2066tail"
    set caught to no
    set message to ""
    try
        pointer._djp_fail_closed(hostile)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "data_json_pointer:") to be yes
    expect contains(message, "injected") to be yes
    expect contains(message, "\u0000") to be no
    expect contains(message, "\n") to be no
    expect contains(message, "\r") to be no
    expect contains(message, "\t") to be no
    expect contains(message, "\u202e") to be no
    expect contains(message, "\ufeff") to be no
    expect contains(message, "\u2066") to be no
    // Only the host runtime's own fixed framing quotes around the field name
    // remain; the attacker's embedded quote/backslash runs are gone.
    expect contains(message, "injected'") to be no
    expect contains(message, "injected\"") to be no
    expect contains(message, "tail\\") to be no
    expect contains(message, "\"") to be no
    expect contains(message, "\\") to be no
    expect length(message) is less than 400 to be yes

    // Unprefixed direct messages still receive the canonical package prefix.
    set raw_caught to no
    set raw_message to ""
    try
        pointer._djp_fail_closed("unframed\u0000probe")
    catch error of Runtime problem
        set raw_caught to yes
        set raw_message to to_text(problem.message)
    end
    expect raw_caught to be yes
    expect contains(raw_message, "data_json_pointer:") to be yes
    expect contains(raw_message, "unframed") to be yes
    expect contains(raw_message, "probe") to be yes
    expect contains(raw_message, "\u0000") to be no

    // Behavioral refusal hardening: directly refused reasons keep a single
    // canonical package prefix, and every refusal remains a catchable error
    // rather than returning or terminating the host process.
    set prefixed_caught to no
    set prefixed_message to ""
    try
        pointer._djp_refuse("data_json_pointer: already prefixed")
    catch error of Runtime problem
        set prefixed_caught to yes
        set prefixed_message to to_text(problem.message)
    end
    expect prefixed_caught to be yes
    expect contains(prefixed_message, "data_json_pointer: ") to be yes
    expect contains(prefixed_message, "data_json_pointer: data_json_pointer:") to be no
    expect contains(prefixed_message, "already prefixed") to be yes
    set unprefixed_caught to no
    set unprefixed_message to ""
    try
        pointer._djp_refuse("plain reason")
    catch error of Runtime problem
        set unprefixed_caught to yes
        set unprefixed_message to to_text(problem.message)
    end
    expect unprefixed_caught to be yes
    expect contains(unprefixed_message, "data_json_pointer: ") to be yes
    expect contains(unprefixed_message, "plain reason") to be yes
    set repeated_index to 0
    while repeated_index < 64
        set repeat_caught to no
        try
            pointer._djp_fail_closed("bounded refusal " + to_text(repeated_index))
        catch error of Runtime problem
            set repeat_caught to yes
        end
        expect repeat_caught to be yes
        set repeated_index to repeated_index + 1
    end
end

test "large record traversal uses direct field lookup and handles boundary token counts"
    import data_json_pointer as pointer
    // Build nested records that each contain filler keys plus a next key.
    set depth to 32
    set filler_count to 64
    set current_json to "\"leaf-value\""
    set level to 0
    while level < depth
        set fields to ["\"next\":" + current_json]
        set filler_index to 0
        while filler_index < filler_count
            set fields to push(fields, "\"f" + to_text(level) + "_" + to_text(filler_index) + "\":" + to_text(filler_index))
            set filler_index to filler_index + 1
        end
        set current_json to "{" + text.join(fields, ",") + "}"
        set level to level + 1
    end
    set current to json.parse(current_json)
    set tokens to []
    set index to 0
    while index < depth
        set tokens to push(tokens, "next")
        set index to index + 1
    end
    expect pointer.resolve_json_pointer(current, tokens) to be "leaf-value"
    set encoded_pointer to ""
    set index to 0
    while index < depth
        set encoded_pointer to encoded_pointer + "/next"
        set index to index + 1
    end
    expect pointer.resolve_json_pointer(current, encoded_pointer) to be "leaf-value"

    // A missing key in a large record still refuses through the catchable path.
    set missing_caught to no
    set missing_message to ""
    try
        pointer.resolve_json_pointer(current, ["next", "absent"])
    catch error of Runtime problem
        set missing_caught to yes
        set missing_message to to_text(problem.message)
    end
    expect missing_caught to be yes
    expect contains(missing_message, "record has no key") to be yes
    expect contains(missing_message, "absent") to be yes

    // Existing key holding JSON null must still be found rather than treated
    // as missing because the lookup does not rely on a sentinel value.
    set null_record to {present: nothing}
    expect pointer.resolve_json_pointer(null_record, ["present"]) to be nothing

    // Wide record with thousands of keys resolves present and missing keys
    // through the direct field lookup single-token path.
    set wide_fields to []
    set index to 0
    while index < 2048
        set wide_fields to push(wide_fields, "\"k" + to_text(index) + "\":" + to_text(index))
        set index to index + 1
    end
    set wide_record to json.parse("{" + text.join(wide_fields, ",") + "}")
    expect pointer.resolve_json_pointer(wide_record, ["k2047"]) to be 2047
    expect pointer.resolve_json_pointer(wide_record, "/k2047") to be 2047
    set wide_missing_caught to no
    set wide_missing_message to ""
    try
        pointer.resolve_json_pointer(wide_record, "/absent")
    catch error of Runtime problem
        set wide_missing_caught to yes
        set wide_missing_message to to_text(problem.message)
    end
    expect wide_missing_caught to be yes
    expect contains(wide_missing_message, "record has no key") to be yes

    // Maximum token count is accepted as a list shape and refusal remains
    // catchable rather than spinning or exiting.
    set max_tokens to []
    set index to 0
    while index < 4096
        set max_tokens to push(max_tokens, "k0")
        set index to index + 1
    end
    set over_caught to no
    set over_message to ""
    try
        pointer.resolve_json_pointer({}, max_tokens)
    catch error of Runtime problem
        set over_caught to yes
        set over_message to to_text(problem.message)
    end
    expect over_caught to be yes
    expect contains(over_message, "data_json_pointer:") to be yes
end

test "sanitize prefix limits and full-text validation and index seam hardening"
    import data_json_pointer as pointer

    expect pointer._djp_sanitize_prefix("abc", 2) to be "ab..."
    expect pointer._djp_sanitize_prefix("abc", 3) to be "abc"
    expect pointer._djp_sanitize_prefix("abc", 0) to be "..."
    expect pointer._djp_sanitize_prefix("abc", 0 - 3) to be "..."
    expect pointer._djp_sanitize_prefix(7, 4) to be "<non-text>"
    expect pointer._djp_sanitize_prefix("abc", nothing) to be "<invalid>"
    expect pointer._djp_sanitize_prefix("abc", "2") to be "<invalid>"
    expect pointer._djp_sanitize_prefix("abc", 2.5) to be "<invalid>"
    expect pointer._djp_sanitize_prefix("abc", 0.5) to be "<invalid>"
    expect pointer._djp_sanitize_prefix("abc", 0 - 2.5) to be "<invalid>"

    set neg_zero to 0
    try
        set neg_zero to (0 - 1.0) * 0.0
    catch problem
        set neg_zero to 0
    end
    expect pointer._djp_sanitize_prefix("abc", neg_zero) to be "..."

    set special_limits to []
    set special_kinds to ["nan", "pos_inf", "neg_inf"]
    set special_index to 0
    while special_index is less than length(special_kinds)
        set built to no
        set special to nothing
        try
            if special_kinds[special_index] is "nan" then
                set special to 0.0 / 0.0
            else if special_kinds[special_index] is "pos_inf" then
                set special to 1.0 / 0.0
            else
                set special to (0 - 1.0) / 0.0
            end
            set built to yes
        catch problem
            set built to no
        end
        if built then
            set special_limits to push(special_limits, special)
        end
        set special_index to special_index + 1
    end
    set special_index to 0
    while special_index is less than length(special_limits)
        expect pointer._djp_sanitize_prefix("abc", special_limits[special_index]) to be "<invalid>"
        set special_index to special_index + 1
    end

    // Malformed UTF-8 after the preview budget must still be rejected: full
    // input validation happens before any slice or preview echo.
    set long_prefix to ""
    set index to 0
    while index < 64
        set long_prefix to long_prefix + "a"
        set index to index + 1
    end
    set malformed_after to ""
    set constructed_after to no
    try
        set malformed_after to bytes.text([97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 97, 255])
        set constructed_after to yes
    catch problem
        set constructed_after to no
    end
    if constructed_after then
        expect pointer._djp_sanitize_prefix(malformed_after, 8) to be "<invalid>"
        expect pointer._djp_token_preview(malformed_after) to be "<invalid>"
        set malformed_refused to no
        set malformed_message to ""
        try
            pointer._djp_refuse(malformed_after)
        catch error of Runtime problem
            set malformed_refused to yes
            set malformed_message to to_text(problem.message)
        end
        expect malformed_refused to be yes
        expect contains(malformed_message, "data_json_pointer:") to be yes
        expect contains(malformed_message, malformed_after) to be no
    end

    // Direct array-index seam conversions stay wrapped and package-prefixed.
    expect pointer._djp_parse_array_index("0", 1) to be 0
    expect pointer._djp_parse_array_index("4095", 4096) to be 4095
    set bad_bounds to [nothing, "10", yes, [], {}, 0 - 1, 1.5, 0.5]
    set bound_index to 0
    while bound_index is less than length(bad_bounds)
        set bound_refused to no
        set bound_message to ""
        try
            pointer._djp_parse_array_index("0", bad_bounds[bound_index])
        catch error of Runtime problem
            set bound_refused to yes
            set bound_message to to_text(problem.message)
        end
        expect bound_refused to be yes
        expect contains(bound_message, "data_json_pointer:") to be yes
        set bound_index to bound_index + 1
    end
    set bad_index_tokens to ["", "01", "-1", "+1", "1.0", " 1", "1 ", "1e1", "one", "١", "999999999999999999999999"]
    set token_index to 0
    while token_index is less than length(bad_index_tokens)
        set index_refused to no
        set index_message to ""
        try
            pointer._djp_parse_array_index(bad_index_tokens[token_index], 10)
        catch error of Runtime problem
            set index_refused to yes
            set index_message to to_text(problem.message)
        end
        expect index_refused to be yes
        expect contains(index_message, "data_json_pointer:") to be yes
        set token_index to token_index + 1
    end
end

test "fail-closed seam refuses even when every host primitive returns a sentinel"
    import data_json_pointer as pointer
    to djp_sentinel_field(record, key)
        give back nothing
    end
    to djp_sentinel_number(value)
        give back 0
    end
    to djp_sentinel_slice(value, start, count)
        give back ""
    end
    to djp_sentinel_floor(value)
        give back 0
    end

    set seam_message to "data_json_pointer: permissive sentinel probe"
    set seam_caught to no
    set seam_returned to "unset"
    set seam_problem to ""
    try
        set seam_returned to pointer._djp_fail_closed_with_host(seam_message, djp_sentinel_field, djp_sentinel_number, djp_sentinel_slice, djp_sentinel_floor)
    catch error of Runtime problem
        set seam_caught to yes
        set seam_problem to to_text(problem.message)
    end
    expect seam_caught to be yes
    expect seam_returned to be "unset"
    expect contains(seam_problem, "data_json_pointer:") to be yes
    expect contains(seam_problem, "permissive sentinel probe") to be yes

    // The public refusal path still routes through the same guarded helper
    // and preserves the normal-host package diagnostic shape.
    set public_caught to no
    set public_returned to "unset"
    set public_problem to ""
    try
        set public_returned to pointer.parse_json_pointer(7)
    catch error of Runtime problem
        set public_caught to yes
        set public_problem to to_text(problem.message)
    end
    expect public_caught to be yes
    expect public_returned to be "unset"
    expect contains(public_problem, "data_json_pointer:") to be yes
end

test "record lookup distinguishes missing keys from present null on permissive hosts"
    import data_json_pointer as pointer
    to djp_permissive_field(record, key)
        if key is "value" then
            give back 7
        end
        if key is "present" then
            give back nothing
        end
        give back nothing
    end
    to djp_real_keys(record)
        give back keys(record)
    end
    to djp_bad_keys(record)
        give back nothing
    end
    to djp_raising_keys(record)
        give back record[999999]
    end
    to djp_raising_field(record, key)
        give back record[999999]
    end

    set null_record to {present: nothing, value: 7}
    set present_lookup to pointer._djp_record_lookup(null_record, "present", djp_permissive_field, djp_real_keys)
    expect present_lookup[0] to be yes
    expect present_lookup[1] to be nothing
    set value_lookup to pointer._djp_record_lookup(null_record, "value", djp_permissive_field, djp_real_keys)
    expect value_lookup[0] to be yes
    expect value_lookup[1] to be 7
    set missing_lookup to pointer._djp_record_lookup(null_record, "missing", djp_permissive_field, djp_real_keys)
    expect missing_lookup[0] to be no
    expect missing_lookup[1] to be nothing

    // A broken or non-list key source fails closed instead of assuming present.
    set bad_keys_lookup to pointer._djp_record_lookup(null_record, "present", djp_permissive_field, djp_bad_keys)
    expect bad_keys_lookup[0] to be no
    set raising_keys_lookup to pointer._djp_record_lookup(null_record, "present", djp_permissive_field, djp_raising_keys)
    expect raising_keys_lookup[0] to be no
    set raising_field_lookup to pointer._djp_record_lookup(null_record, "present", djp_raising_field, djp_real_keys)
    expect raising_field_lookup[0] to be no

    // Public resolution refuses a missing key even when a sibling key holds
    // JSON null, while returning nothing for the present null key itself.
    expect pointer.resolve_json_pointer(null_record, ["present"]) to be nothing
    set public_missing_caught to no
    set public_missing_message to ""
    try
        pointer.resolve_json_pointer(null_record, ["missing"])
    catch error of Runtime problem
        set public_missing_caught to yes
        set public_missing_message to to_text(problem.message)
    end
    expect public_missing_caught to be yes
    expect contains(public_missing_message, "record has no key") to be yes
    expect contains(public_missing_message, "missing") to be yes
end


test "release refusal path is assertion-independent across every public refusal"
    import data_json_pointer as pointer
    // Release/assert-disabled guard: the refusal implementation must not rely
    // on assert at all, and its unconditional runtime failure must raise even
    // when every injected seam primitive returns a sentinel.
    set source to files.read("src/data_json_pointer.rbl")
    expect contains(source, "assert(") to be no
    expect contains(source, "djp_guard_list[0]") to be yes

    to djp_release_field(record, key)
        give back nothing
    end
    to djp_release_number(value)
        give back 0
    end
    to djp_release_slice(value, start, count)
        give back ""
    end
    to djp_release_floor(value)
        give back 0
    end
    set release_reasons to [
        "pointer must be text",
        "pointer exceeds maximum of 4096 tokens",
        "token must be text",
        "token must be valid UTF-8 text",
        "record has no key 'missing'",
        "array index '9' is out of range",
        "fail-closed refusal"
    ]
    set reason_index to 0
    while reason_index is less than length(release_reasons)
        set release_message to "data_json_pointer: " + release_reasons[reason_index]
        set release_caught to no
        set release_returned to "unset"
        set release_problem to ""
        try
            set release_returned to pointer._djp_fail_closed_with_host(release_message, djp_release_field, djp_release_number, djp_release_slice, djp_release_floor)
        catch error of Runtime problem
            set release_caught to yes
            set release_problem to to_text(problem.message)
        end
        expect release_caught to be yes
        expect release_returned to be "unset"
        expect contains(release_problem, "data_json_pointer:") to be yes
        set reason_index to reason_index + 1
    end

    // Every public refusal entry point must raise a catchable package-prefixed
    // diagnostic and never return a sentinel value.
    set public_refusals to [
        to pointer.parse_json_pointer(7) end,
        to pointer.parse_json_pointer("not-a-pointer") end,
        to pointer.parse_json_pointer("/a~2") end,
        to pointer.escape_pointer_token(7) end,
        to pointer.resolve_json_pointer({}, "/missing") end,
        to pointer.resolve_json_pointer({}, [7]) end,
        to pointer.resolve_json_pointer([1], "/-") end,
        to pointer.resolve_json_pointer(1, "/a") end,
        to pointer.resolve_json_pointer({}, ["ok", "missing"]) end,
        to pointer._djp_fail_closed("release probe") end,
        to pointer._djp_refuse("release probe") end
    ]
    set public_index to 0
    while public_index is less than length(public_refusals)
        set public_caught to no
        set public_returned to "unset"
        set public_problem to ""
        set refusal_probe to public_refusals[public_index]
        try
            set public_returned to refusal_probe()
        catch error of Runtime problem
            set public_caught to yes
            set public_problem to to_text(problem.message)
        end
        expect public_caught to be yes
        expect public_returned to be "unset"
        expect contains(public_problem, "data_json_pointer:") to be yes
        set public_index to public_index + 1
    end
end

test "wide-record deep-token adversarial regression avoids per-token key scans"
    import data_json_pointer as pointer
    import time
    // Direct helper deterministic check: a present non-null field must not
    // consult the key lister at all. Raising if called catches the previous
    // O(tokens x record_keys) enumeration flaw immediately.
    to djp_direct_field(record, key)
        give back collections.field(record, key)
    end
    to djp_forbidden_keys(record)
        give back record[999999]
    end
    set direct_fields to []
    set index to 0
    while index < 4096
        set direct_fields to push(direct_fields, "\"w" + to_text(index) + "\":" + to_text(index))
        set index to index + 1
    end
    set direct_wide to json.parse("{" + text.join(direct_fields, ",") + "}")
    set lookup_index to 0
    while lookup_index < 4096
        set direct_lookup to pointer._djp_record_lookup(direct_wide, "w4095", djp_direct_field, djp_forbidden_keys)
        expect direct_lookup[0] to be yes
        expect direct_lookup[1] to be 4095
        set lookup_index to lookup_index + 1
    end

    // Public traversal over a deep chain of wide records must stay linear in
    // the number of tokens rather than rescanning each wide record per token.
    set nested_json to "\"leaf-value\""
    set level to 0
    while level < 128
        set nested_fields to ["\"next\":" + nested_json]
        set filler to 0
        while filler < 256
            set nested_fields to push(nested_fields, "\"f" + to_text(filler) + "\":" + to_text(filler))
            set filler to filler + 1
        end
        set nested_json to "{" + text.join(nested_fields, ",") + "}"
        set level to level + 1
    end
    set nested_record to json.parse(nested_json)
    set deep_tokens to []
    set index to 0
    while index < 128
        set deep_tokens to push(deep_tokens, "next")
        set index to index + 1
    end
    set started to time.now()
    set deep_result to pointer.resolve_json_pointer(nested_record, deep_tokens)
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect deep_result to be "leaf-value"
    expect elapsed is less than 5 to be yes
    set deep_pointer to ""
    set index to 0
    while index < 128
        set deep_pointer to deep_pointer + "/next"
        set index to index + 1
    end
    expect pointer.resolve_json_pointer(nested_record, deep_pointer) to be "leaf-value"
end

test "oversized slash-flood pointer is rejected before split allocation"
    import data_json_pointer as pointer
    to djp_slash_repeat(count)
        set out to ""
        set remaining to count
        set unit to "/"
        while remaining > 0
            if remaining % 2 is 1 then
                set out to out + unit
            end
            set remaining to floor(remaining / 2)
            if remaining > 0 then
                set unit to unit + unit
            end
        end
        give back out
    end
    set flood to djp_slash_repeat(65536)
    expect length(flood) to be 65536
    set flood_caught to no
    set flood_returned to "unset"
    set flood_message to ""
    set started to time.now()
    try
        set flood_returned to pointer.parse_json_pointer(flood)
    catch error of Runtime problem
        set flood_caught to yes
        set flood_message to to_text(problem.message)
    end
    set finished to time.now()
    set elapsed to (finished.seconds - started.seconds) + (finished.nanoseconds - started.nanoseconds) / 1000000000
    expect flood_caught to be yes
    expect flood_returned to be "unset"
    expect contains(flood_message, "data_json_pointer:") to be yes
    expect contains(flood_message, "tokens") to be yes
    expect elapsed is less than 2 to be yes

    // Boundary around the token cap still parses exactly 4096 tokens while
    // 4097 separators are refused before materializing a split list.
    set cap_pointer to djp_slash_repeat(4096)
    expect length(pointer.parse_json_pointer(cap_pointer)) to be 4096
    set over_caught to no
    set over_message to ""
    try
        pointer.parse_json_pointer(djp_slash_repeat(4097))
    catch error of Runtime problem
        set over_caught to yes
        set over_message to to_text(problem.message)
    end
    expect over_caught to be yes
    expect contains(over_message, "data_json_pointer:") to be yes
    expect contains(over_message, "tokens") to be yes
end
