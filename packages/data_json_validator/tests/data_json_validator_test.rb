test "define_rule builds a normalised rule with defaults"
    import data_json_validator as validator
    set rule to validator.define_rule("age", "int", {min: 0, max: 120})
    expect rule.name to be "age"
    expect rule.type to be "integer"
    expect rule.required to be yes
    expect rule.nullable to be no
    expect rule.min to be 0
    expect rule.max to be 120
end

test "define_rule accepts a record and aliases the expected kinds"
    import data_json_validator as validator
    set text_rule to validator.define_rule({name: "email", type: "string", required: no, min_length: 3})
    set list_rule to validator.define_rule("tags", "array")
    set flag_rule to validator.define_rule("active", "bool")
    expect text_rule.name to be "email"
    expect text_rule.type to be "text"
    expect text_rule.required to be no
    expect text_rule.min_length to be 3
    expect list_rule.type to be "list"
    expect flag_rule.type to be "boolean"
end

test "validate accepts a record that satisfies every rule"
    import data_json_validator as validator
    set rules to [validator.define_rule("name", "text"), validator.define_rule("age", "number", {min: 0, max: 120}), validator.define_rule("active", "boolean")]
    set data to {name: "Ada", age: 36, active: yes}
    set result to validator.validate(data, rules)
    expect result.valid to be yes
    expect result.count to be 0
    expect result.missing to be []
end

test "validate reports missing fields and type failures together"
    import data_json_validator as validator
    set rules to [validator.define_rule("name", "text"), validator.define_rule("age", "number", {min: 0, max: 120}), validator.define_rule("email", "text")]
    set data to {name: 7, age: 200}
    set result to validator.validate(data, rules)
    expect result.valid to be no
    expect result.count to be 3
    expect result.missing to be ["email"]
    expect result.errors[0].field to be "name"
    expect result.errors[0].code to be "type"
    expect result.errors[1].field to be "age"
    expect result.errors[1].code to be "range"
    expect result.errors[2].code to be "missing"
end

test "validate returns no errors when the rule list is empty"
    import data_json_validator as validator
    set result to validator.validate({name: "Ada"}, [])
    expect result.valid to be yes
    expect result.count to be 0
end

test "missing_fields ignores optional fields and reports required ones in rule order"
    import data_json_validator as validator
    set rules to [validator.define_rule("name", "text"), validator.define_rule("nickname", "text", no), validator.define_rule("age", "number"), validator.define_rule("email", "text")]
    set missing to validator.missing_fields({name: "Ada"}, rules)
    expect missing to be ["age", "email"]
end

test "check_range is inclusive at both ends and refuses non-numbers"
    import data_json_validator as validator
    expect validator.check_range(0, 0, 10) to be yes
    expect validator.check_range(10, 0, 10) to be yes
    expect validator.check_range(11, 0, 10) to be no
    expect validator.check_range("5", 0, 10) to be no
    expect validator.check_range(5, {min: 1, max: 4}) to be no
    expect validator.check_range(3, [1, 4]) to be yes
end

test "length limits cover text lists and records"
    import data_json_validator as validator
    set rules to [validator.define_rule("code", "text", {min_length: 3, max_length: 5}), validator.define_rule("tags", "list", {max_length: 2}), validator.define_rule("meta", "record", {min_length: 1})]
    set result to validator.validate({code: "ab", tags: ["a", "b", "c"], meta: {}}, rules)
    expect result.valid to be no
    expect result.count to be 3
    expect result.errors[0].code to be "length"
    expect result.errors[1].code to be "length"
    expect result.errors[2].code to be "length"
end

test "choice rules reject a value outside the allowed list"
    import data_json_validator as validator
    set rule to validator.define_rule("color", "text", {choices: ["red", "green"]})
    set good to validator.validate({color: "green"}, [rule])
    set bad to validator.validate({color: "blue"}, [rule])
    expect good.valid to be yes
    expect bad.valid to be no
    expect bad.errors[0].code to be "choice"
end

test "nullable rules accept nothing while ordinary rules do not"
    import data_json_validator as validator
    set optional to validator.define_rule("note", "text", {nullable: yes})
    set required to validator.define_rule("title", "text")
    set accepted to validator.validate({note: nothing, title: "x"}, [optional, required])
    set refused to validator.validate({note: nothing, title: nothing}, [optional, required])
    expect accepted.valid to be yes
    expect refused.valid to be no
    expect refused.errors[0].code to be "nothing"
end

test "pattern rules match text against a regular expression"
    import data_json_validator as validator
    set rule to validator.define_rule("username", "text", {pattern: "^[a-z]+$"})
    set good to validator.validate({username: "ada"}, [rule])
    set bad to validator.validate({username: "Ada1"}, [rule])
    expect good.valid to be yes
    expect bad.valid to be no
    expect bad.errors[0].code to be "pattern"
end

test "validate refuses a value that is not a record"
    import data_json_validator as validator
    set rules to [validator.define_rule("name", "text")]
    set result to validator.validate([1, 2], rules)
    expect result.valid to be no
    expect result.count to be 1
    expect result.errors[0].field to be ""
    expect result.errors[0].code to be "record"
    expect validator.missing_fields("not a record", rules) to be ["name"]
end

test "format_errors flattens validation results and error records"
    import data_json_validator as validator
    set rules to [validator.define_rule("name", "text"), validator.define_rule("age", "number", {min: 0, max: 10})]
    set result to validator.validate({name: 1, age: 20}, rules)
    set text to validator.format_errors(result)
    expect text to be "name must be text, not number\nage must be between 0 and 10"
    expect validator.format_errors([]) to be ""
    expect validator.format_errors([{field: "name", code: "missing", message: "name is required"}]) to be "name is required"
end

test "validate handles unknown kinds by comparing the reported kind"
    import data_json_validator as validator
    set rule to validator.define_rule("value", "function")
    set result to validator.validate({value: 1}, [rule])
    expect result.valid to be no
    expect result.errors[0].code to be "type"
end

test "validate accepts a field-to-kind schema map"
    import data_json_validator as validator
    set schema to {name: "text", age: {type: "int", min: 0, max: 120}, email: {type: "text", required: no}}
    set result to validator.validate({name: "Ada", age: 36}, schema)
    set invalid to validator.validate({name: "Ada", age: 200}, schema)
    expect result.valid to be yes
    expect result.missing to be []
    expect invalid.valid to be no
    expect invalid.count to be 1
    expect invalid.errors[0].code to be "range"
end
