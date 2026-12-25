module ai_prompt_tmpl
    constant DEFAULT_CHARS_PER_TOKEN to 4

    to _refuse(reason)
        set apt_refuse_ignored to to_number("ai_prompt_tmpl: " + reason)
        give back apt_refuse_ignored
    end

    to _option(options, key, fallback)
        if is_record(options) then
            if key is in keys(options) then
                give back collections.field(options, key)
            end
        end
        give back fallback
    end

    to _is_name_start(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_", character) is nothing then
            give back no
        end
        give back yes
    end

    to _is_name_part(character)
        if character is "" then
            give back no
        end
        if text.index_of("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_0123456789.-", character) is nothing then
            give back no
        end
        give back yes
    end

    to _valid_name(name)
        if not is_text(name) then
            give back no
        end
        if name is "" then
            give back no
        end
        if not _is_name_start(text.slice(name, 0, 1)) then
            give back no
        end
        set apt_name_index to 1
        while apt_name_index is less than length(name)
            if not _is_name_part(text.slice(name, apt_name_index, 1)) then
                give back no
            end
            set apt_name_index to apt_name_index + 1
        end
        give back yes
    end

    to _var_at(template, position)
        set apt_total to length(template)
        if position is greater than or equal to apt_total then
            give back nothing
        end

        set apt_first to text.slice(template, position, 1)

        if apt_first is "<" then
            if text.slice(template, position, 2) is "<<" then
                set apt_rest to text.slice(template, position + 2, apt_total - position - 2)
                set apt_close to text.index_of(apt_rest, ">>")
                if apt_close is not nothing then
                    set apt_raw to text.slice(apt_rest, 0, apt_close)
                    set apt_name to trim(apt_raw)
                    if _valid_name(apt_name) then
                        give back {start: position, stop: position + 2 + apt_close + 2, name: apt_name}
                    end
                end
            end
            give back nothing
        end

        if apt_first is "$" then
            if text.slice(template, position, 2) is "${" then
                set apt_rest to text.slice(template, position + 2, apt_total - position - 2)
                set apt_close to text.index_of(apt_rest, "}")
                if apt_close is not nothing then
                    set apt_raw to text.slice(apt_rest, 0, apt_close)
                    set apt_name to trim(apt_raw)
                    if _valid_name(apt_name) then
                        give back {start: position, stop: position + 2 + apt_close + 1, name: apt_name}
                    end
                end
            end
            give back nothing
        end

        if apt_first is "{" then
            if text.slice(template, position, 2) is "{{" then
                set apt_rest to text.slice(template, position + 2, apt_total - position - 2)
                set apt_close to text.index_of(apt_rest, "}}")
                if apt_close is not nothing then
                    set apt_raw to text.slice(apt_rest, 0, apt_close)
                    set apt_name to trim(apt_raw)
                    if _valid_name(apt_name) then
                        give back {start: position, stop: position + 2 + apt_close + 2, name: apt_name}
                    end
                end
                give back nothing
            end
            set apt_rest to text.slice(template, position + 1, apt_total - position - 1)
            set apt_close to text.index_of(apt_rest, "}")
            if apt_close is not nothing then
                set apt_raw to text.slice(apt_rest, 0, apt_close)
                set apt_name to trim(apt_raw)
                if _valid_name(apt_name) then
                    give back {start: position, stop: position + 1 + apt_close + 1, name: apt_name}
                end
            end
            give back nothing
        end

        give back nothing
    end

    to extract_vars(template)
        if not is_text(template) then
            _refuse("extract_vars expects template text")
        end

        set apt_vars to []
        set apt_index to 0
        set apt_total to length(template)
        while apt_index is less than apt_total
            set apt_var to _var_at(template, apt_index)
            if apt_var is nothing then
                set apt_index to apt_index + 1
            else
                if not (apt_var.name is in apt_vars) then
                    set apt_vars to push(apt_vars, apt_var.name)
                end
                set apt_index to apt_var.stop
            end
        end
        give back apt_vars
    end

    to _lookup(variables, name)
        set apt_parts to text.split(name, ".")
        set apt_current to variables
        for each apt_part in apt_parts
            if not is_record(apt_current) then
                give back {found: no, value: nothing}
            end
            if not (apt_part is in keys(apt_current)) then
                give back {found: no, value: nothing}
            end
            set apt_current to collections.field(apt_current, apt_part)
        end
        give back {found: yes, value: apt_current}
    end

    to _value_text(value)
        if value is nothing then
            give back ""
        end
        if is_text(value) then
            give back value
        end
        if is_list(value) or is_record(value) then
            give back json.stringify(value)
        end
        give back to_text(value)
    end

    to render(template, variables, options)
        if not is_text(template) then
            _refuse("render expects template text")
        end
        if variables is nothing then
            set apt_variables to {}
        else if is_record(variables) then
            set apt_variables to variables
        else
            _refuse("render expects a record of variables")
        end

        set apt_missing to "keep"
        if is_text(options) then
            set apt_missing to lowercase(options)
        else
            set apt_missing to lowercase(to_text(_option(options, "missing", "keep")))
        end

        set apt_output to ""
        set apt_index to 0
        set apt_total to length(template)
        while apt_index is less than apt_total
            set apt_var to _var_at(template, apt_index)
            if apt_var is nothing then
                set apt_output to apt_output + text.slice(template, apt_index, 1)
                set apt_index to apt_index + 1
            else
                set apt_output to apt_output + text.slice(template, apt_index, apt_var.start - apt_index)
                set apt_found to _lookup(apt_variables, apt_var.name)
                if apt_found.found is yes then
                    set apt_output to apt_output + _value_text(apt_found.value)
                else if apt_missing is "error" or apt_missing is "strict" then
                    _refuse("missing template variable: " + apt_var.name)
                else if apt_missing is "empty" then
                    set apt_output to apt_output + ""
                else
                    set apt_output to apt_output + text.slice(template, apt_var.start, apt_var.stop - apt_var.start)
                end
                set apt_index to apt_var.stop
            end
        end
        give back apt_output
    end

    to _chars_per_token(options)
        if is_record(options) then
            set apt_ratio to _option(options, "chars_per_token", DEFAULT_CHARS_PER_TOKEN)
            if is_number(apt_ratio) then
                if apt_ratio > 0 then
                    give back apt_ratio
                end
            end
        end
        if is_number(options) then
            if options > 0 then
                give back options
            end
        end
        give back DEFAULT_CHARS_PER_TOKEN
    end

    to _estimate_tokens(value, options)
        set apt_ratio to _chars_per_token(options)
        if value is nothing then
            give back 0
        end
        if is_text(value) then
            if value is "" then
                give back 0
            end
            give back ceil(length(value) / apt_ratio)
        end
        if is_list(value) then
            set apt_total_tokens to 0
            for each apt_item in value
                set apt_total_tokens to apt_total_tokens + _estimate_tokens(apt_item, options)
            end
            give back apt_total_tokens
        end
        if is_record(value) then
            if "content" is in keys(value) then
                give back _estimate_tokens(collections.field(value, "content"), options)
            end
            if "text" is in keys(value) then
                give back _estimate_tokens(collections.field(value, "text"), options)
            end
            give back _estimate_tokens(to_text(value), options)
        end
        give back _estimate_tokens(to_text(value), options)
    end

    to estimate_tokens(value, options)
        give back _estimate_tokens(value, options)
    end

    to _max_tokens(value)
        if is_number(value) then
            give back value
        end
        if is_record(value) then
            set apt_value to _option(value, "tokens", _option(value, "max_tokens", _option(value, "budget", nothing)))
            if is_number(apt_value) then
                give back apt_value
            end
        end
        give back nothing
    end

    to truncate_budget(value, max_tokens, options)
        if not is_text(value) then
            _refuse("truncate_budget expects text")
        end

        set apt_limit to _max_tokens(max_tokens)
        if apt_limit is nothing then
            _refuse("truncate_budget expects a token budget")
        end
        if apt_limit is less than or equal to 0 then
            give back ""
        end

        set apt_ratio to _chars_per_token(options)
        set apt_budget to floor(apt_limit * apt_ratio)
        if length(value) is less than or equal to apt_budget then
            give back value
        end

        set apt_suffix to ""
        if is_record(options) then
            if "suffix" is in keys(options) then
                set apt_suffix to to_text(collections.field(options, "suffix"))
            end
        end

        set apt_take to apt_budget
        if apt_suffix is not "" then
            if length(apt_suffix) is greater than or equal to apt_budget then
                give back text.slice(apt_suffix, 0, apt_budget)
            end
            set apt_take to apt_budget - length(apt_suffix)
        end

        set apt_keep to "start"
        if is_record(options) then
            set apt_keep to lowercase(to_text(_option(options, "keep", "start")))
        end

        if apt_keep is "end" then
            give back text.slice(value, length(value) - apt_take, apt_take) + apt_suffix
        end
        give back text.slice(value, 0, apt_take) + apt_suffix
    end

    to _message_parts(message)
        if is_text(message) then
            give back {role: "user", content: message}
        end
        if is_list(message) then
            if length(message) is less than 2 then
                _refuse("a chat message pair needs a role and content")
            end
            give back {role: to_text(message[0]), content: _value_text(message[1])}
        end
        if is_record(message) then
            set apt_role to _option(message, "role", _option(message, "from", _option(message, "author", "user")))
            set apt_content to _option(message, "content", _option(message, "text", _option(message, "message", "")))
            if apt_role is nothing then
                set apt_role to "user"
            end
            give back {role: to_text(apt_role), content: _value_text(apt_content)}
        end
        _refuse("a chat message must be text, a pair, or a record")
        give back {role: "user", content: ""}
    end

    to _message_list(messages)
        if is_text(messages) then
            give back [messages]
        end
        if is_record(messages) then
            if "messages" is in keys(messages) then
                set apt_inner to collections.field(messages, "messages")
                if is_list(apt_inner) then
                    give back apt_inner
                end
                give back [apt_inner]
            end
            give back [messages]
        end
        if is_list(messages) then
            give back messages
        end
        _refuse("format_chat expects a list of messages")
        give back []
    end

    to format_chat(messages, options)
        set apt_messages to _message_list(messages)

        set apt_style to "chatml"
        if is_text(options) then
            set apt_style to lowercase(options)
        else
            set apt_style to lowercase(to_text(_option(options, "style", "chatml")))
        end

        set apt_output to ""
        set apt_lines to []
        for each apt_message in apt_messages
            set apt_parts to _message_parts(apt_message)
            if apt_style is "chatml" then
                set apt_output to apt_output + "<|im_start|>" + apt_parts.role + "\n" + apt_parts.content + "<|im_end|>\n"
            else if apt_style is "plain" or apt_style is "text" or apt_style is "openai" then
                set apt_lines to push(apt_lines, apt_parts.role + ": " + apt_parts.content)
            else
                _refuse("unknown chat style: " + apt_style)
            end
        end

        if apt_style is not "chatml" then
            set apt_output to join(apt_lines, "\n")
        end

        set apt_generation to _option(options, "add_generation_prompt", no)
        if apt_generation is yes then
            if apt_style is "chatml" then
                set apt_output to apt_output + "<|im_start|>assistant\n"
            else
                if apt_output is not "" then
                    set apt_output to apt_output + "\n"
                end
                set apt_output to apt_output + "assistant:"
            end
        end
        give back apt_output
    end

    export all
end
