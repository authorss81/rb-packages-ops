test "parse_json_pointer preserves empty tokens and unicode"
    import data_json_pointer as pointer
    expect pointer.parse_json_pointer("/foo/") to be ["foo", ""]
    expect pointer.parse_json_pointer("///") to be ["", "", ""]
    expect pointer.parse_json_pointer("/é/~0ü") to be ["é", "~ü"]
    expect pointer.parse_json_pointer("/~01/~10/~00") to be ["~1", "/0", "~0"]
end

test "parse_json_pointer and resolver handle astral, combining and control scalars"
    import data_json_pointer as pointer
    set emoji to "😀"
    set combining to "e\u0301"
    set standalone_mark to "\u0301"
    set family to "👨‍👩‍👧‍👦"
    set controls to "a\u0000b\tc\nd\u007fe"
    expect length(emoji) to be 1
    expect length(combining) to be 2
    expect length(standalone_mark) to be 1
    expect pointer.parse_json_pointer("/" + emoji + "/" + family) to be [emoji, family]
    expect pointer.parse_json_pointer("/" + combining + "/" + standalone_mark) to be [combining, standalone_mark]
    expect pointer.parse_json_pointer("/" + controls) to be [controls]
    expect pointer.parse_json_pointer("/~0" + emoji + "~1" + combining) to be ["~" + emoji + "/" + combining]
    set document to json.parse("{\"😀\": {\"👨‍👩‍👧‍👦\": [\"e\\u0301\", {\"a\\u0000b\\tc\\nd\": \"ok\"}]}, \"e\\u0301\": 5, \"\\u0301\": 6}")
    expect pointer.resolve_json_pointer(document, "/" + emoji + "/" + family + "/0") to be combining
    expect pointer.resolve_json_pointer(document, "/" + emoji + "/" + family + "/1/a\u0000b\tc\nd") to be "ok"
    expect pointer.resolve_json_pointer(document, "/" + combining) to be 5
    expect pointer.resolve_json_pointer(document, "/" + standalone_mark) to be 6
    expect pointer.resolve_json_pointer(document, ["😀", family, "1", "a\u0000b\tc\nd"]) to be "ok"
end

test "array indexes reject non-ASCII and multi-character tokens without byte slicing"
    import data_json_pointer as pointer
    set document to ["zero", "one"]
    set bad_tokens to ["😀", "e\u0301", "\u0301", "１", "١", "²", "0\u0000", "\u00000", "-0", "+1", "1 ", " 1", "1.0", "1e0", "0x1", "1_0"]
    set position to 0
    while position is less than length(bad_tokens)
        set caught_index to no
        set index_message to ""
        try
            pointer.resolve_json_pointer(document, [bad_tokens[position]])
        catch error of Runtime problem
            set caught_index to yes
            set index_message to to_text(problem.message)
        end
        expect caught_index to be yes
        expect contains(index_message, "data_json_pointer:") to be yes
        expect contains(index_message, "is not a valid array index") to be yes
        set position to position + 1
    end
    expect pointer.resolve_json_pointer(document, "/0") to be "zero"
    expect pointer.resolve_json_pointer(document, "/1") to be "one"
end

test "escape_pointer_token round-trips every combined escape"
    import data_json_pointer as pointer
    set tokens to ["", "~", "/", "~0", "~1", "a/b~c", "~/~0~1", "é/~", "😀/~\u0000e\u0301", "👨‍👩‍👧‍👦/a\u007fb\tc\nd"]
    set position to 0
    while position is less than length(tokens)
        set token to tokens[position]
        expect pointer.parse_json_pointer("/" + pointer.escape_pointer_token(token)) to be [token]
        set position to position + 1
    end
    expect pointer.escape_pointer_token("~1") to be "~01"
    expect pointer.escape_pointer_token("a/b~c") to be "a~1b~0c"
    expect pointer.escape_pointer_token("😀/~\u0000e\u0301") to be "😀~1~0\u0000e\u0301"
end

test "escaped token and pointer budgets round-trip at expanded boundaries"
    import data_json_pointer as pointer
    to djp_edge_repeat(chunk, count)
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

    // Tokens above 2048 chars can double under escaping; both ~ and / must
    // round-trip through escape_pointer_token and parse_json_pointer.
    set sizes to [2049, 3072, 4096]
    set chunks to ["~", "/"]
    set size_index to 0
    while size_index < length(sizes)
        set chunk_index to 0
        while chunk_index < length(chunks)
            set token to djp_edge_repeat(chunks[chunk_index], sizes[size_index])
            set escaped to pointer.escape_pointer_token(token)
            expect length(escaped) to be sizes[size_index] * 2
            expect pointer.parse_json_pointer("/" + escaped) to be [token]
            set chunk_index to chunk_index + 1
        end
        set size_index to size_index + 1
    end

    set mixed to "~/" + djp_edge_repeat("/~", 2047)
    expect length(mixed) to be 4096
    set mixed_escaped to pointer.escape_pointer_token(mixed)
    expect length(mixed_escaped) to be 8192
    expect pointer.parse_json_pointer("/" + mixed_escaped) to be [mixed]

    // Aggregate budget uses serialized escaped size: 8 tokens of 4095 "~"
    // encode to 8*8190 chars plus 8 separators = 65528 <= 65536.
    set tilde_token to djp_edge_repeat("~", 4095)
    set tilde_escaped to pointer.escape_pointer_token(tilde_token)
    expect length(tilde_escaped) to be 8190
    set eight_tokens to []
    set eight_escaped to []
    set count_index to 0
    while count_index < 8
        set eight_tokens to push(eight_tokens, tilde_token)
        set eight_escaped to push(eight_escaped, tilde_escaped)
        set count_index to count_index + 1
    end
    set eight_pointer to "/" + text.join(eight_escaped, "/")
    expect length(eight_pointer) to be 65528
    set parsed_eight to pointer.parse_json_pointer(eight_pointer)
    expect length(parsed_eight) to be 8
    expect parsed_eight[0] to be tilde_token

    set eight_accepted to no
    set eight_message to ""
    try
        pointer._djp_resolve_tokens({}, eight_tokens)
    catch error of Runtime problem
        set eight_accepted to yes
        set eight_message to to_text(problem.message)
    end
    expect eight_accepted to be yes
    expect contains(eight_message, "data_json_pointer:") to be yes
    expect contains(eight_message, "record has no key") to be yes
    expect contains(eight_message, "aggregate") to be no

    // A 9th escaped token pushes the serialized aggregate over 65536.
    set nine_tokens to push(eight_tokens, tilde_token)
    set nine_message to ""
    try
        pointer._djp_resolve_tokens({}, nine_tokens)
    catch error of Runtime problem
        set nine_message to to_text(problem.message)
    end
    expect contains(nine_message, "data_json_pointer:") to be yes
    expect contains(nine_message, "aggregate") to be yes
    expect contains(nine_message, "65536") to be yes

    // Concrete repro: 16 x 4095 "~" stays within decoded+budget arithmetic
    // only if escapes are ignored; serialized size is 131056 and must fail.
    set sixteen_tokens to []
    set count_index to 0
    while count_index < 16
        set sixteen_tokens to push(sixteen_tokens, tilde_token)
        set count_index to count_index + 1
    end
    set sixteen_message to ""
    try
        pointer._djp_resolve_tokens({}, sixteen_tokens)
    catch error of Runtime problem
        set sixteen_message to to_text(problem.message)
    end
    expect contains(sixteen_message, "data_json_pointer:") to be yes
    expect contains(sixteen_message, "aggregate") to be yes
    expect contains(sixteen_message, "65536") to be yes

    // Largest single escaped token round-trips and stays within aggregate cap.
    set max_tilde to djp_edge_repeat("~", 4096)
    set max_tilde_escaped to pointer.escape_pointer_token(max_tilde)
    expect length(max_tilde_escaped) to be 8192
    expect pointer.parse_json_pointer("/" + max_tilde_escaped) to be [max_tilde]
    set max_token_message to ""
    try
        pointer._djp_resolve_tokens({}, [max_tilde])
    catch error of Runtime problem
        set max_token_message to to_text(problem.message)
    end
    expect contains(max_token_message, "data_json_pointer:") to be yes
    expect contains(max_token_message, "record has no key") to be yes
    expect contains(max_token_message, "maximum length") to be no
    expect contains(max_token_message, "aggregate") to be no
end

test "resolve_json_pointer handles trailing empty keys and root scalars"
    import data_json_pointer as pointer
    set document to json.parse("{\"a\": {\"\": 9}, \"\": {\"\": [7]}, \"-\": 3}")
    expect pointer.resolve_json_pointer(document, "/a/") to be 9
    expect pointer.resolve_json_pointer(document, "///0") to be 7
    expect pointer.resolve_json_pointer(document, "/-") to be 3
    expect pointer.resolve_json_pointer("scalar", "") to be "scalar"
    expect pointer.resolve_json_pointer(42, []) to be 42
    expect pointer.resolve_json_pointer(document, ["a", ""]) to be 9
end

test "resolve_json_pointer handles JSON null values and refuses descent past null"
    import data_json_pointer as pointer
    set document to json.parse("{\"a\": null, \"nested\": {\"b\": null}, \"arr\": [null, 1], \"\": null}")
    expect "a" is in keys(document) to be yes
    expect pointer.resolve_json_pointer(document, "") to be document
    expect pointer.resolve_json_pointer(document, "/a") to be nothing
    expect pointer.resolve_json_pointer(document, "/nested/b") to be nothing
    expect pointer.resolve_json_pointer(document, "/arr/0") to be nothing
    expect pointer.resolve_json_pointer(document, "/arr/1") to be 1
    expect pointer.resolve_json_pointer(document, "/") to be nothing
    expect pointer.resolve_json_pointer(nothing, "") to be nothing
    expect pointer.resolve_json_pointer(nothing, []) to be nothing
    set cases to ["/a/x", "/a/0", "/nested/b/x", "/missing", "/arr/0/x", "/arr/2"]
    set case_causes to ["cannot descend into", "cannot descend into", "cannot descend into", "record has no key", "cannot descend into", "is out of range"]
    set position to 0
    while position is less than length(cases)
        set caught to no
        set message to ""
        try
            pointer.resolve_json_pointer(document, cases[position])
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "data_json_pointer:") to be yes
        expect contains(message, case_causes[position]) to be yes
        set position to position + 1
    end
    set token_caught to no
    set token_message to ""
    try
        pointer.resolve_json_pointer(document, ["a", "x"])
    catch error of Runtime problem
        set token_caught to yes
        set token_message to to_text(problem.message)
    end
    expect token_caught to be yes
    expect contains(token_message, "data_json_pointer:") to be yes
    expect contains(token_message, "cannot descend into") to be yes
end

test "resolve_json_pointer treats builtin-like and escaped record keys as data"
    import data_json_pointer as pointer
    set document to json.parse("{\"keys\": 1, \"constructor\": 2, \"__proto__\": 3, \"~\": 4, \"/\": 5, \"\": 6, \"-\": 7, \"0\": 8, \"01\": 9, \"a\\u0000b\": 10}")
    expect pointer.resolve_json_pointer(document, "/keys") to be 1
    expect pointer.resolve_json_pointer(document, "/constructor") to be 2
    expect pointer.resolve_json_pointer(document, "/__proto__") to be 3
    expect pointer.resolve_json_pointer(document, "/~0") to be 4
    expect pointer.resolve_json_pointer(document, "/~1") to be 5
    expect pointer.resolve_json_pointer(document, "/") to be 6
    expect pointer.resolve_json_pointer(document, "/-") to be 7
    expect pointer.resolve_json_pointer(document, "/0") to be 8
    expect pointer.resolve_json_pointer(document, "/01") to be 9
    expect pointer.resolve_json_pointer(document, "/a\u0000b") to be 10
    expect pointer.resolve_json_pointer(document, ["__proto__"]) to be 3
    expect pointer.resolve_json_pointer(document, ["~"]) to be 4
    expect pointer.resolve_json_pointer(document, ["/"]) to be 5
    expect "keys" is in keys(document) to be yes
    expect "__proto__" is in keys(document) to be yes
end

test "resolve_json_pointer handles escaped unicode document keys"
    import data_json_pointer as pointer
    set document to json.parse("{\"é\": {\"~/\": [\"ü\", {\"a/b\": 11}]}}")
    expect pointer.resolve_json_pointer(document, "/é/~0~1/1/a~1b") to be 11
    expect pointer.resolve_json_pointer(document, "/é/~0~1/0") to be "ü"
end

test "resolve_json_pointer refuses malformed and oversized array indexes"
    import data_json_pointer as pointer
    set document to json.parse("{\"a\": [], \"b\": [\"x\"]}")
    set huge to "999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999999"

    set cases to ["/b/", "/b/+0", "/b/-1", "/b/ 0", "/b/0 ", "/b/1", "/b/" + huge, "/a/0", "/a/00"]
    set position to 0
    while position is less than length(cases)
        set caught to no
        set message to ""
        try
            pointer.resolve_json_pointer(document, cases[position])
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "data_json_pointer:") to be yes
        expect contains(message, "array index") to be yes
        set position to position + 1
    end
end

test "array index bounds compare digits before any overflow-prone arithmetic"
    import data_json_pointer as pointer
    set document to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9]
    expect pointer.resolve_json_pointer(document, "/9") to be 9
    set cases to ["/10", "/11", "/99", "/100", "/999999999999999999999999999999999999999999999999999999999999999999", "/" + "1" + "0"]
    set position to 0
    while position is less than length(cases)
        set caught to no
        set message to ""
        try
            pointer.resolve_json_pointer(document, cases[position])
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "data_json_pointer:") to be yes
        expect contains(message, "is out of range") to be yes
        set position to position + 1
    end
    set empty_document to []
    set empty_caught to no
    set empty_message to ""
    try
        pointer.resolve_json_pointer(empty_document, "/0")
    catch error of Runtime problem
        set empty_caught to yes
        set empty_message to to_text(problem.message)
    end
    expect empty_caught to be yes
    expect contains(empty_message, "data_json_pointer:") to be yes
    expect contains(empty_message, "is out of range") to be yes
end

test "array indexes resolve valid multi-digit in-range positions"
    import data_json_pointer as pointer
    set document to []
    set index to 0
    while index is less than 25
        set document to push(document, index)
        set index to index + 1
    end
    expect pointer.resolve_json_pointer(document, "/0") to be 0
    expect pointer.resolve_json_pointer(document, "/10") to be 10
    expect pointer.resolve_json_pointer(document, "/19") to be 19
    expect pointer.resolve_json_pointer(document, "/24") to be 24
    expect pointer.resolve_json_pointer(document, ["24"]) to be 24
    expect pointer.resolve_json_pointer(document, "/" + "1" + "0") to be 10
    set cases to ["/25", "/26", "/99", "/024", "/025"]
    set position to 0
    while position is less than length(cases)
        set caught to no
        set message to ""
        try
            pointer.resolve_json_pointer(document, cases[position])
        catch error of Runtime problem
            set caught to yes
            set message to to_text(problem.message)
        end
        expect caught to be yes
        expect contains(message, "data_json_pointer:") to be yes
        expect contains(message, "array index") to be yes
        set position to position + 1
    end
    // A multi-digit token numerically below a two-digit bound must succeed,
    // not merely be rejected by the same-length digit comparison.
    set small to [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]
    expect pointer.resolve_json_pointer(small, "/10") to be 10
    expect pointer.resolve_json_pointer(small, "/11") to be 11
end

test "resolve_json_pointer rejects non-text tokens and does not mutate inputs"
    import data_json_pointer as pointer
    set document to {a: ["x", "y"]}
    set tokens to ["a", "1"]
    expect pointer.resolve_json_pointer(document, tokens) to be "y"
    expect tokens to be ["a", "1"]
    expect document to be {a: ["x", "y"]}

    set bad_tokens to [["a"], "0"]
    set caught to no
    set message to ""
    try
        pointer.resolve_json_pointer(document, bad_tokens)
    catch error of Runtime problem
        set caught to yes
        set message to to_text(problem.message)
    end
    expect caught to be yes
    expect contains(message, "data_json_pointer:") to be yes
    expect contains(message, "token at position 0 must be text") to be yes
end

test "refusal messages bound and sanitize attacker-controlled tokens"
    import data_json_pointer as pointer
    set huge to "x"
    set index to 0
    while index is less than 512
        set huge to huge + "x"
        set index to index + 1
    end
    set huge_control to "😀\u0000\n\t" + huge
    set document to {a: 1, list: [1]}
    set probes to ["/missing" + huge, "/list/" + huge, "/list/" + huge_control, "/a/" + huge, "/a\u0000\n\t~2" + huge]
    set position to 0
    while position is less than length(probes)
        set message to ""
        try
            pointer.resolve_json_pointer(document, probes[position])
        catch error of Runtime problem
            set message to to_text(problem.message)
        end
        expect message is not "" to be yes
        expect length(message) < 220 to be yes
        expect contains(message, "data_json_pointer:") to be yes
        expect contains(message, "\u0000") to be no
        expect contains(message, "\n") to be no
        expect contains(message, "\t") to be no
        set position to position + 1
    end
    set control_message to ""
    try
        pointer.parse_json_pointer("/a\u0000\n\t~2" + huge)
    catch error of Runtime problem
        set control_message to to_text(problem.message)
    end
    expect control_message is not "" to be yes
    expect length(control_message) < 220 to be yes
    expect contains(control_message, "data_json_pointer:") to be yes
    expect contains(control_message, "\u0000") to be no
    expect contains(control_message, "\n") to be no
    expect contains(control_message, "\t") to be no
    expect contains(control_message, "?") to be yes
    expect contains(control_message, "...") to be yes

    // Oversized attacker token mixing controls and astral Unicode: the preview
    // truncates, replaces control scalars, and never splits a multi-byte char.
    set huge_control_message to ""
    try
        pointer.resolve_json_pointer(document, "/list/" + huge_control)
    catch error of Runtime problem
        set huge_control_message to to_text(problem.message)
    end
    expect huge_control_message is not "" to be yes
    expect length(huge_control_message) < 220 to be yes
    expect contains(huge_control_message, "data_json_pointer:") to be yes
    expect contains(huge_control_message, "?") to be yes
    expect contains(huge_control_message, "...") to be yes
    expect contains(huge_control_message, "\u0000") to be no
    expect contains(huge_control_message, "\n") to be no
    expect contains(huge_control_message, "\t") to be no
    expect contains(huge_control_message, "\ufffd") to be no

    set emoji_boundary to ""
    set emoji_index to 0
    while emoji_index is less than 60
        set emoji_boundary to emoji_boundary + "😀"
        set emoji_index to emoji_index + 1
    end
    set expected_prefix to text.slice(emoji_boundary, 0, 48) + "..."
    set boundary_message to ""
    try
        pointer.resolve_json_pointer(document, "/list/" + emoji_boundary)
    catch error of Runtime problem
        set boundary_message to to_text(problem.message)
    end
    expect boundary_message is not "" to be yes
    expect length(boundary_message) < 220 to be yes
    expect contains(boundary_message, expected_prefix) to be yes
    expect contains(boundary_message, "\ufffd") to be no
end

test "malformed UTF-8 tokens fail closed at construction or parsing"
    import data_json_pointer as pointer
    set raws to [
        [192, 128],
        [193, 191],
        [237, 160, 128],
        [240, 141, 160, 128],
        [248, 136, 128, 128, 128],
        [252, 132, 128, 128, 128, 128],
        [244, 144, 128, 128],
        [255],
        [226, 130],
        [240, 159, 152],
        [226, 130, 65],
        [128],
        [224, 128, 128],
        [194, 65]
    ]
    set index to 0
    set constructed_count to 0
    set unconstructible_count to 0
    set host_rejections to 0
    while index is less than length(raws)
        set constructed to no
        set bad to ""
        set host_message to ""
        try
            set bad to bytes.text(raws[index])
            set constructed to yes
        catch error of Runtime problem
            set constructed to no
            set host_message to to_text(problem.message)
            set host_rejections to host_rejections + 1
            expect length(host_message) is greater than 0 to be yes
        end
        if constructed then
            set constructed_count to constructed_count + 1
            expect pointer._djp_is_well_formed_text(bad) to be no
            set refused to no
            set refusal_message to ""
            try
                pointer.parse_json_pointer("/" + bad)
            catch error of Runtime problem
                set refused to yes
                set refusal_message to to_text(problem.message)
            end
            expect refused to be yes
            expect contains(refusal_message, "data_json_pointer:") to be yes
            expect contains(refusal_message, "valid UTF-8 text") to be yes
            expect contains(refusal_message, bad) to be no
            // The direct token-list and public list-resolver paths must also
            // validate every raw token before any text.replace or traversal.
            set malformed_lists to [[bad], ["ok", bad]]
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
                expect contains(direct_list_message, bad) to be no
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
                expect contains(public_list_message, bad) to be no
                set list_index to list_index + 1
            end
        else
            set unconstructible_count to unconstructible_count + 1
        end
        set index to index + 1
    end
    // Every malformed fixture is either passed to the parser and refused with
    // a package-prefixed UTF-8 diagnostic or explicitly rejected by the host
    // text constructor with a Runtime error; the loop cannot pass vacuously.
    expect constructed_count + unconstructible_count to be length(raws)
    expect unconstructible_count is host_rejections to be yes
    expect constructed_count + unconstructible_count is greater than 0 to be yes
    if constructed_count is 0 then
        expect unconstructible_count to be length(raws)
        expect host_rejections to be length(raws)
    else
        expect constructed_count is greater than 0 to be yes
        expect pointer._djp_is_well_formed_text(bytes.text(raws[0])) to be no
    end
end

test "export list is explicit and direct helper seams validate arguments"
    import data_json_pointer as pointer
    expect pointer.parse_json_pointer("/a") to be ["a"]
    expect pointer.resolve_json_pointer({a: 1}, "/a") to be 1
    expect pointer.escape_pointer_token("a/b~c") to be "a~1b~0c"
    // Constants remain private even though Redblue function export lists are
    // declarative. Reachable underscore helpers must validate their own input.
    set constant_hidden to no
    try
        set leaked to pointer.DJP_MAX_TOKEN_PREVIEW
    catch problem
        set constant_hidden to yes
    end
    expect constant_hidden to be yes
    expect pointer._djp_is_array_index("0") to be yes
    expect pointer._djp_is_array_index("01") to be no
    expect pointer._djp_is_array_index(0) to be no
    expect pointer._djp_is_array_index("😀") to be no
    expect pointer._djp_parse_array_index("9", 10) to be 9
    set rejected to 0
    try
        pointer._djp_parse_array_index("10", 10)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    try
        pointer._djp_parse_array_index("0", 0)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    try
        pointer._djp_parse_array_index("01", 10)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    try
        pointer._djp_parse_array_index("one", 10)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    try
        pointer._djp_parse_array_index("1", -1)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    try
        pointer._djp_parse_array_index("1", 1.5)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    try
        pointer._djp_parse_array_index("1", "2")
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    expect pointer._djp_parse_array_index("9", 10.0) to be 9
    expect pointer._djp_parse_array_index("24", 25.0) to be 24
    try
        pointer._djp_parse_array_index("25", 25.0)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    expect pointer._djp_parse_array_index("0", 1.0) to be 0
    // Whole-float bounds with negative zero are normalized before validation.
    try
        pointer._djp_parse_array_index("0", 0.0)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    try
        pointer._djp_parse_array_index("1", 2.5)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    // Non-finite bounds must be rejected both when constructible and when the
    // runtime refuses to construct them before the helper can be called.
    set nonfinite_checked to 0
    set nonfinite_unconstructible to 0
    set nonfinite_values to ["nan", "pos_inf", "neg_inf"]
    set nf_index to 0
    while nf_index is less than length(nonfinite_values)
        set bad_bound to 0
        set built to no
        try
            if nonfinite_values[nf_index] is "nan" then
                set bad_bound to 0.0 / 0.0
            else if nonfinite_values[nf_index] is "pos_inf" then
                set bad_bound to 1.0 / 0.0
            else
                set bad_bound to (0 - 1.0) / 0.0
            end
            set built to yes
        catch problem
            set built to no
        end
        if built then
            set nf_refused to no
            try
                pointer._djp_parse_array_index("0", bad_bound)
            catch problem
                set nf_refused to yes
            end
            expect nf_refused to be yes
            set nonfinite_checked to nonfinite_checked + 1
        else
            set nonfinite_unconstructible to nonfinite_unconstructible + 1
        end
        set nf_index to nf_index + 1
    end
    expect nonfinite_checked + nonfinite_unconstructible to be 3
    try
        pointer._djp_resolve_tokens({}, 42)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    try
        pointer._djp_decode_token(7)
    catch error of Runtime problem
        if contains(to_text(problem.message), "data_json_pointer:") then
            set rejected to rejected + 1
        end
    end
    expect pointer._djp_valid_escape(7) to be no
    expect rejected to be 12
end

test "all refusal paths raise without returning sentinel values"
    import data_json_pointer as pointer
    set attempts to 0
    set thrown to 0
    set probes to [
        to pointer.parse_json_pointer(nothing) end,
        to pointer.parse_json_pointer("no-leading-slash") end,
        to pointer.parse_json_pointer("/bad~x") end,
        to pointer.parse_json_pointer("/trailing~") end,
        to pointer.escape_pointer_token(nothing) end,
        to pointer.resolve_json_pointer({a: 1}, nothing) end,
        to pointer.resolve_json_pointer({a: 1}, "/missing") end,
        to pointer.resolve_json_pointer([1], "/2") end,
        to pointer.resolve_json_pointer([1], "/one") end,
        to pointer.resolve_json_pointer([1], "/-") end,
        to pointer.resolve_json_pointer(nothing, "/a") end,
        to pointer.resolve_json_pointer({a: 1}, [1]) end
    ]
    set position to 0
    while position is less than length(probes)
        set attempts to attempts + 1
        set probe to probes[position]
        try
            probe()
        catch error of Runtime problem
            set probe_message to to_text(problem.message)
            expect contains(probe_message, "data_json_pointer:") to be yes
            set thrown to thrown + 1
        end
        set position to position + 1
    end
    expect attempts to be length(probes)
    expect thrown to be attempts
end
