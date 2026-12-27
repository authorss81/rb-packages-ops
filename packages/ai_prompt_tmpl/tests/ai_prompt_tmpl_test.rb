test "extract_vars finds native angle, brace and dollar placeholders in order"
    import ai_prompt_tmpl
    set open to "{"
    set close to "}"
    set double_open to "{{"
    set double_close to "}}"
    set template to "Hi <<name>>, " + open + "topic" + close + " for " + double_open + "user.name" + double_close + " and " + "$" + open + "extra" + close + " again <<name>>"
    expect ai_prompt_tmpl.extract_vars(template) to be ["name", "topic", "user.name", "extra"]
end

test "extract_vars ignores malformed and non-variable braces"
    import ai_prompt_tmpl
    set open to "{"
    set close to "}"
    set template to "{} " + open + "1bad" + close + " " + open + "\"key\": 1" + close + " <<>>"
    expect ai_prompt_tmpl.extract_vars(template) to be []
    expect ai_prompt_tmpl.extract_vars("no placeholders") to be []
end

test "extract_vars rejects a non-text template"
    import ai_prompt_tmpl
    set caught to no
    try
        set found to ai_prompt_tmpl.extract_vars(42)
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "render replaces every supported placeholder form"
    import ai_prompt_tmpl
    set open to "{"
    set close to "}"
    set template to "Hello <<name>>, welcome to " + open + "topic" + close + "!"
    set result to ai_prompt_tmpl.render(template, {name: "Ada", topic: "math"})
    expect result to be "Hello Ada, welcome to math!"
end

test "render follows dotted variable paths and formats values"
    import ai_prompt_tmpl
    set open to "{"
    set close to "}"
    set template to open + "user.name" + close + " has " + open + "count" + close + " items"
    set result to ai_prompt_tmpl.render(template, {user: {name: "Ada"}, count: 3})
    expect result to be "Ada has 3 items"
    expect ai_prompt_tmpl.render("<<value>>", {value: nothing}) to be ""
    expect ai_prompt_tmpl.render("<<value>>", {value: ["a", "b"]}) to be "[\"a\", \"b\"]"
end

test "render keeps missing placeholders by default and can empty or refuse them"
    import ai_prompt_tmpl
    expect ai_prompt_tmpl.render("Hi <<name>>", {}) to be "Hi <<name>>"
    expect ai_prompt_tmpl.render("Hi <<name>>", {}, {missing: "empty"}) to be "Hi "
    set caught to no
    try
        set result to ai_prompt_tmpl.render("Hi <<name>>", {}, {missing: "error"})
    catch problem
        set caught to yes
    end
    expect caught to be yes
end

test "render rejects non-text templates and non-record variables"
    import ai_prompt_tmpl
    set template_caught to no
    set variables_caught to no
    try
        set result to ai_prompt_tmpl.render(7, {})
    catch problem
        set template_caught to yes
    end
    try
        set result to ai_prompt_tmpl.render("<<name>>", ["Ada"])
    catch problem
        set variables_caught to yes
    end
    expect template_caught to be yes
    expect variables_caught to be yes
end

test "estimate_tokens uses a four-character approximation"
    import ai_prompt_tmpl
    expect ai_prompt_tmpl.estimate_tokens("") to be 0
    expect ai_prompt_tmpl.estimate_tokens("hello") to be 2
    expect ai_prompt_tmpl.estimate_tokens("hello world") to be 3
    expect ai_prompt_tmpl.estimate_tokens("café") to be 1
end

test "estimate_tokens handles lists, records and custom ratios"
    import ai_prompt_tmpl
    expect ai_prompt_tmpl.estimate_tokens(["hello", "world"]) to be 4
    expect ai_prompt_tmpl.estimate_tokens({content: "hello"}) to be 2
    expect ai_prompt_tmpl.estimate_tokens({text: "hello"}) to be 2
    expect ai_prompt_tmpl.estimate_tokens("hello", {chars_per_token: 2}) to be 3
    expect ai_prompt_tmpl.estimate_tokens("hello", 2) to be 3
    expect ai_prompt_tmpl.estimate_tokens(nothing) to be 0
end

test "truncate_budget leaves short text unchanged and cuts long text"
    import ai_prompt_tmpl
    expect ai_prompt_tmpl.truncate_budget("hello world", 3) to be "hello world"
    expect ai_prompt_tmpl.truncate_budget("hello world", 2) to be "hello wo"
    expect ai_prompt_tmpl.truncate_budget("hello world", 2, {chars_per_token: 2}) to be "hell"
end

test "truncate_budget supports zero budgets, suffixes and keeping the end"
    import ai_prompt_tmpl
    expect ai_prompt_tmpl.truncate_budget("hello world", 0) to be ""
    expect ai_prompt_tmpl.truncate_budget("hello world", -1) to be ""
    expect ai_prompt_tmpl.truncate_budget("hello world", 2, {suffix: "..."}) to be "hello..."
    expect ai_prompt_tmpl.truncate_budget("hello world", 2, {keep: "end"}) to be "lo world"
end

test "truncate_budget rejects bad text and bad budgets"
    import ai_prompt_tmpl
    set text_caught to no
    set budget_caught to no
    try
        set result to ai_prompt_tmpl.truncate_budget(42, 2)
    catch problem
        set text_caught to yes
    end
    try
        set result to ai_prompt_tmpl.truncate_budget("hello", "two")
    catch problem
        set budget_caught to yes
    end
    expect text_caught to be yes
    expect budget_caught to be yes
end

test "format_chat renders ChatML by default"
    import ai_prompt_tmpl
    set messages to [{role: "system", content: "Be nice."}, {role: "user", content: "Hello"}]
    expect ai_prompt_tmpl.format_chat(messages) to be "<|im_start|>system\nBe nice.<|im_end|>\n<|im_start|>user\nHello<|im_end|>\n"
end

test "format_chat renders plain transcripts and accepts aliases and pairs"
    import ai_prompt_tmpl
    set messages to [{author: "system", text: "Be nice."}, ["user", "Hello"]]
    expect ai_prompt_tmpl.format_chat(messages, {style: "plain"}) to be "system: Be nice.\nuser: Hello"
    expect ai_prompt_tmpl.format_chat("Hi", "plain") to be "user: Hi"
    expect ai_prompt_tmpl.format_chat({messages: [{role: "user", content: 7}]}, "plain") to be "user: 7"
end

test "format_chat can append a generation prompt"
    import ai_prompt_tmpl
    set messages to [{role: "user", content: "Hi"}]
    expect ai_prompt_tmpl.format_chat(messages, {add_generation_prompt: yes}) to be "<|im_start|>user\nHi<|im_end|>\n<|im_start|>assistant\n"
    expect ai_prompt_tmpl.format_chat(messages, {style: "plain", add_generation_prompt: yes}) to be "user: Hi\nassistant:"
end

test "format_chat rejects unknown styles and malformed messages"
    import ai_prompt_tmpl
    set style_caught to no
    set message_caught to no
    try
        set result to ai_prompt_tmpl.format_chat([{role: "user", content: "Hi"}], {style: "unknown"})
    catch problem
        set style_caught to yes
    end
    try
        set result to ai_prompt_tmpl.format_chat([42])
    catch problem
        set message_caught to yes
    end
    expect style_caught to be yes
    expect message_caught to be yes
end
