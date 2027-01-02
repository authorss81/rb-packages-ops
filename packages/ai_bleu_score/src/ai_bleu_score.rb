// ai_bleu_score — pure Redblue BLEU (Bilingual Evaluation Understudy) metric.
//
// The public surface is ngram_counts, modified_precision, brevity_penalty,
// bleu_score, and sentence_bleu. BLEU semantics follow Papineni et al. (2002)
// and the conventions used by NLTK nltk.translate.bleu_score (Apache-2.0) and
// sacrebleu (Apache-2.0). Every helper local is prefixed so a nested call
// cannot overwrite a caller binding.
//
// Hardening:
//   * All numeric inputs are checked for finiteness before any comparison,
//     division, logarithm, or exponentiation, so NaN and infinity are rejected
//     instead of leaking through the metric.
//   * n-gram orders and lists are bounded so a single call cannot drive an
//     unbounded allocation.
//   * Internal n-gram matching uses length-prefixed canonical keys, so token
//     lists whose tokens contain the display separator cannot collide and
//     produce a false precision match.
//   * Empty or malformed references fail through Redblue's try/catch path
//     rather than silently degrading a score.
//   * Unknown option keys are rejected. Option aliases have documented,
//     record-order-independent precedence. When one record supplies multiple
//     aliases for the same option group, every supplied alias is validated
//     fail-closed and the canonical alias wins: lowercase > lower,
//     separator > joiner > sep, max_n > max_order > n, smoothing > smooth,
//     weights > weight. When modified_precision receives both base options and
//     a record-valued n, fields in the n record override base-option aliases
//     of the same group after both records are validated.
//   * Option text trimming uses the same explicit Unicode whitespace class as
//     tokenization, and weights/smoothing values have tight length caps.
//   * n-gram generation is bounded by cumulative work, token, character, and
//     key-byte budgets instead of a fixed distinct-key cap, so valid BLEU
//     scoring can use more than 4096 unique tokens or n-grams.
module ai_bleu_score
    constant WHITESPACE_CLASS to "[\\u0009-\\u000D\\u0020\\u0085\\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000]"
    constant SPLIT_PATTERN to "[\\u0009-\\u000D\\u0020\\u0085\\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000]+"
    constant BLANK_TOKEN_PATTERN to "^[\\u0009-\\u000D\\u0020\\u0085\\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000]+$"
    constant TRIM_LEADING_PATTERN to "^[\\u0009-\\u000D\\u0020\\u0085\\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000]+"
    constant TRIM_TRAILING_PATTERN to "[\\u0009-\\u000D\\u0020\\u0085\\u00A0\\u1680\\u2000-\\u200A\\u2028\\u2029\\u202F\\u205F\\u3000]+$"
    constant DEFAULT_MAX_N to 4
    constant DEFAULT_SEPARATOR to " "
    constant DEFAULT_SMOOTHING to "none"
    constant FLOOR_EPSILON to 0.000000001
    constant MAX_ORDER to 1024
    constant MAX_TOKENS to 1000000
    constant MAX_TEXT_CHARS to 1000000
    constant MAX_REFERENCES to 100000
    constant MAX_NGRAM_WORK to 50000000
    constant MAX_TOTAL_TOKENS to 500000
    constant MAX_TOTAL_CHARS to 1000000
    constant MAX_NGRAM_KEY_CHARS to 64000000
    constant MAX_RECORD_FIELDS to 4096
    constant MAX_SPLIT_SCAN_WORK to 50000000
    constant MAX_PUBLIC_FIELDS to 8192
    constant MAX_PUBLIC_KEY_CHARS to 256
    constant MAX_NUMBER_TOKEN_CHARS to 64
    constant MAX_WEIGHTS_CHARS to 66560
    constant MAX_SMOOTHING_CHARS to 64
    constant DECIMAL_PATTERN to "^-?([0-9]+(\\.[0-9]+)?|\\.[0-9]+)([eE][+-]?[0-9]+)?$"
    constant PUBLIC_NGRAM_PREFIX to "__ai_bleu_ngram__"
    constant RESERVED_FIELD_LE2 to ["or", "is", "in", "if", "as"]
    constant RESERVED_FIELD_L3 to ["key", "NaN", "dup", "tap", "cls", "and", "not", "def", "for", "try", "del"]
    constant RESERVED_FIELD_L4 to ["keys", "text", "then", "null", "send", "eval", "to_s", "to_i", "to_f", "to_a", "to_h", "to_r", "to_c", "hash", "eql?", "nil?", "None", "True", "self", "else", "elif", "with", "pass", "from", "case", "type"]
    constant RESERVED_FIELD_L57 to ["values", "entries", "factory", "value", "items", "length", "valueOf", "toJSON", "inspect", "caller", "callee", "count", "index", "class", "method", "binding", "freeze", "frozen?", "clone", "itself", "to_sym", "to_str", "to_ary", "to_hash", "to_proc", "to_io", "equal?", "is_a?", "methods", "False", "return", "while", "except", "finally", "raise", "break", "import", "global", "lambda", "yield", "assert", "async", "await", "match", "super"]
    constant RESERVED_FIELD_L812 to ["constructor", "prototype", "toString", "arguments", "undefined", "Infinity", "public_send", "class_eval", "module_eval", "object_id", "respond_to?", "initialize", "allocate", "kind_of?", "instance_of?", "const_get", "const_set", "remove_const", "continue", "nonlocal", "property", "classmethod", "staticmethod"]
    constant RESERVED_FIELD_LONG to ["toLocaleString", "hasOwnProperty", "isPrototypeOf", "propertyIsEnumerable", "method_missing", "respond_to_missing?", "instance_eval", "instance_exec", "define_method", "define_singleton_method", "singleton_class", "public_method", "instance_variable_get", "instance_variable_set", "instance_variables", "instance_variable_defined?", "remove_instance_variable", "caller_locations", "initialize_copy", "public_methods", "private_methods", "protected_methods", "singleton_methods", "method_defined?", "public_method_defined?", "private_method_defined?", "class_variable_get", "class_variable_set"]
    // Explicit cross-runtime union for kernel/builtin/global entry points
    // whose names do not fit the length-bucketed core lists above.
    constant RESERVED_FIELD_EXTRA to ["this", "const", "function", "var", "new", "default", "switch", "end", "module", "begin", "rescue", "true", "false", "abstract", "boolean", "byte", "char", "double", "enum", "export", "extends", "final", "implements", "instanceof", "interface", "let", "native", "package", "private", "protected", "public", "short", "static", "synchronized", "throws", "transient", "volatile", "goto", "delete", "typeof", "void", "debugger", "then", "do", "elsif", "unless", "until", "when", "ensure", "next", "redo", "retry", "undef", "alias", "defined?", "BEGIN", "END", "nil", "catch", "loop", "open", "format", "printf", "sprintf", "puts", "print", "system", "exec", "spawn", "fork", "sleep", "exit", "abort", "warn", "select", "require", "load", "trap", "at_exit", "call", "apply", "bind", "name", "test", "require_relative", "readlines", "readline", "global_variables", "local_variables", "block_given?", "iterator?", "autoload", "terminate", "trace_var", "untrace_var", "proc", "lambda", "throw", "fail", "raise", "gets", "putc", "p", "pp", "rand", "srand", "syscall", "gsub", "sub", "chomp", "chop", "abs", "aiter", "all", "anext", "any", "ascii", "bin", "bool", "breakpoint", "bytearray", "bytes", "callable", "chr", "compile", "complex", "delattr", "dict", "dir", "divmod", "enumerate", "filter", "float", "frozenset", "getattr", "globals", "hasattr", "help", "hex", "id", "input", "int", "isinstance", "issubclass", "iter", "len", "list", "locals", "map", "max", "memoryview", "min", "next", "object", "oct", "ord", "pow", "range", "repr", "reversed", "round", "set", "setattr", "slice", "sorted", "staticmethod", "str", "sum", "super", "tuple", "type", "vars", "zip", "__import__", "isFinite", "isNaN", "parseFloat", "parseInt", "decodeURI", "decodeURIComponent", "encodeURI", "encodeURIComponent", "escape", "unescape", "Object", "Function", "Array", "String", "Number", "Boolean", "Symbol", "BigInt", "Math", "Date", "RegExp", "Error", "JSON", "Map", "Set", "WeakMap", "WeakSet", "Promise", "Proxy", "Reflect", "console", "globalThis", "window", "document", "fetch", "setTimeout", "setInterval", "clearTimeout", "clearInterval", "setImmediate", "clearImmediate", "queueMicrotask", "process", "Buffer", "module", "exports", "structuredClone", "atob", "btoa", "alert", "confirm", "prompt", "Kernel", "Hash", "Integer", "Float", "Numeric", "Proc", "Method", "Module", "Class", "Time", "File", "Dir", "IO", "Thread", "Fiber", "Ractor", "GC", "Marshal", "ENV", "ARGV", "STDIN", "STDOUT", "STDERR", "TRUE", "FALSE", "NIL"]
    constant RESERVED_FIELD_EXTRA2 to ["func", "chan", "map", "struct", "defer", "crate", "fn", "impl", "use", "mod", "mut", "pub", "ref", "trait", "unsafe", "where", "dyn", "extern", "long", "union", "typedef", "auto", "register", "signed", "unsigned", "sizeof", "size", "get", "set", "put", "append", "push", "pop", "clear", "copy", "update", "remove", "attr_reader", "class_variable_defined?", "go", "fallthrough", "range", "move", "Self", "become", "box", "macro", "override", "priv", "unsized", "virtual", "base", "bool", "checked", "decimal", "delegate", "event", "explicit", "fixed", "foreach", "implicit", "internal", "lock", "namespace", "operator", "out", "params", "readonly", "sbyte", "sealed", "stackalloc", "string", "uint", "ulong", "unchecked", "ushort", "using", "attr", "attr_writer", "attr_accessor", "attr_reader", "class_variable_defined?", "class_variable_get", "class_variable_set", "const_defined?", "method_defined?", "autoload?", "block_given?", "iterator?", "lambda?", "proc", "lambda", "binding", "local_variable_get", "local_variable_set", "instance_method", "instance_methods", "public_instance_method", "public_instance_methods", "private_instance_methods", "protected_instance_methods", "singleton_method", "singleton_methods", "__send__", "__id__", "__callee__", "__method__", "__FILE__", "__LINE__", "__ENCODING__", "_asdict", "_replace", "_fields", "_make", "_field_defaults", "to_text", "to_number", "to_record", "is_text", "is_number", "is_record", "is_list", "append", "length", "join", "split", "trim", "display", "extend", "deconstruct", "constants", "ancestors", "refine", "using", "included", "extended", "prepended", "inherited", "taint", "trust", "untaint", "untrust", "method", "methods", "insert", "reverse", "sort", "find", "fill", "flat", "at", "some", "every", "parse", "stringify"]

    to _bleu_fail(reason)
        set bleu_f_message to "ai_bleu_score: " + reason
        // Assert-independent fail-closed path: even if assertions are
        // disabled or shadowed, the non-numeric conversion, missing record
        // field, and out-of-bounds index all raise unconditionally.
        assert(no, bleu_f_message)
        set bleu_f_number to to_number(bleu_f_message)
        set bleu_f_field to collections.field({}, bleu_f_message)
        set bleu_f_empty to []
        give back bleu_f_empty[length(bleu_f_empty) + 1]
    end

    to _bleu_is_finite(value)
        if not is_number(value) then
            give back no
        end
        if value is not value then
            give back no
        end
        if value - value is not 0 then
            give back no
        end
        give back yes
    end

    to _bleu_trim_option_text(value)
        set bleu_to_leading to regex.replace(value, TRIM_LEADING_PATTERN, "")
        give back regex.replace(bleu_to_leading, TRIM_TRAILING_PATTERN, "")
    end

    to _bleu_number(value, label)
        if is_number(value) then
            if not _bleu_is_finite(value) then
                _bleu_fail(label + " must be a finite number")
            end
            give back value
        end
        if is_text(value) then
            if length(value) > MAX_NUMBER_TOKEN_CHARS + 64 then
                _bleu_fail(label + " must be a finite number")
            end
            set bleu_n_text to _bleu_trim_option_text(value)
            if length(bleu_n_text) > MAX_NUMBER_TOKEN_CHARS then
                _bleu_fail(label + " must be a finite number")
            end
            if bleu_n_text is "" or not regex.is_match(bleu_n_text, DECIMAL_PATTERN) then
                _bleu_fail(label + " must be a finite number")
            end
            set bleu_n_ok to no
            set bleu_n_out to 0
            try
                set bleu_n_out to to_number(bleu_n_text)
                set bleu_n_ok to yes
            catch problem
                set bleu_n_ok to no
            end
            if bleu_n_ok then
                if _bleu_is_finite(bleu_n_out) then
                    give back bleu_n_out
                end
            end
            _bleu_fail(label + " must be a finite number")
        end
        _bleu_fail(label + " must be a number")
        give back 0
    end

    to _bleu_options(value)
        if value is nothing then
            give back {}
        end
        if not is_record(value) then
            _bleu_fail("options must be a record when provided")
        end
        // Reject unbounded option records up front so every later alias probe
        // scans a bounded number of fields instead of turning a large record
        // into quadratic work across references.
        set bleu_options_keys to keys(value)
        if length(bleu_options_keys) > MAX_RECORD_FIELDS then
            _bleu_fail("options must have at most " + to_text(MAX_RECORD_FIELDS) + " fields")
        end
        for each bleu_options_key in bleu_options_keys
            if not _bleu_is_known_option(bleu_options_key) then
                _bleu_fail("options contains unknown option " + to_text(bleu_options_key))
            end
        end
        give back value
    end

    to _bleu_option_group(name)
        if name is "lowercase" or name is "lower" then
            give back "lowercase"
        end
        if name is "separator" or name is "joiner" or name is "sep" then
            give back "separator"
        end
        if name is "smoothing" or name is "smooth" then
            give back "smoothing"
        end
        if name is "n" or name is "max_n" or name is "max_order" then
            give back "n"
        end
        if name is "weights" or name is "weight" then
            give back "weights"
        end
        give back name
    end

    to _bleu_is_known_option(name)
        if name is "lowercase" or name is "lower" then
            give back yes
        end
        if name is "separator" or name is "joiner" or name is "sep" then
            give back yes
        end
        if name is "smoothing" or name is "smooth" then
            give back yes
        end
        if name is "n" or name is "max_n" or name is "max_order" then
            give back yes
        end
        if name is "weights" or name is "weight" then
            give back yes
        end
        give back no
    end

    to _bleu_merge_records(base, extra)
        set bleu_mr_names to []
        set bleu_mr_seen to collections.defaultdict(no)
        set bleu_mr_values to collections.defaultdict(nothing)
        set bleu_mr_extra_groups to collections.defaultdict(no)
        set bleu_mr_extra_keys to []
        set bleu_mr_base_keys to []
        if is_record(extra) then
            set bleu_mr_extra_keys to keys(extra)
            if length(bleu_mr_extra_keys) > MAX_RECORD_FIELDS then
                _bleu_fail("options must have at most " + to_text(MAX_RECORD_FIELDS) + " fields")
            end
            for each bleu_mr_name in bleu_mr_extra_keys
                if not _bleu_is_known_option(bleu_mr_name) then
                    _bleu_fail("options contains unknown option " + to_text(bleu_mr_name))
                end
                set bleu_mr_group to _bleu_option_group(bleu_mr_name)
                set bleu_mr_extra_groups to collections.put(bleu_mr_extra_groups, bleu_mr_group, yes)
            end
        end
        if is_record(base) then
            set bleu_mr_base_keys to keys(base)
            if length(bleu_mr_base_keys) > MAX_RECORD_FIELDS then
                _bleu_fail("options must have at most " + to_text(MAX_RECORD_FIELDS) + " fields")
            end
            for each bleu_mr_name in bleu_mr_base_keys
                if not _bleu_is_known_option(bleu_mr_name) then
                    _bleu_fail("options contains unknown option " + to_text(bleu_mr_name))
                end
                set bleu_mr_group to _bleu_option_group(bleu_mr_name)
                if collections.get(bleu_mr_extra_groups, bleu_mr_group).value is no then
                    if collections.get(bleu_mr_seen, bleu_mr_name).value is no then
                        append("bleu_mr_names", bleu_mr_name)
                        set bleu_mr_seen to collections.put(bleu_mr_seen, bleu_mr_name, yes)
                    end
                    set bleu_mr_values to collections.put(bleu_mr_values, bleu_mr_name, collections.field(base, bleu_mr_name))
                end
            end
        end
        if is_record(extra) then
            for each bleu_mr_name in bleu_mr_extra_keys
                if not _bleu_is_known_option(bleu_mr_name) then
                    _bleu_fail("options contains unknown option " + to_text(bleu_mr_name))
                end
                if collections.get(bleu_mr_seen, bleu_mr_name).value is no then
                    append("bleu_mr_names", bleu_mr_name)
                    set bleu_mr_seen to collections.put(bleu_mr_seen, bleu_mr_name, yes)
                end
                set bleu_mr_values to collections.put(bleu_mr_values, bleu_mr_name, collections.field(extra, bleu_mr_name))
            end
        end
        set bleu_mr_out to []
        for each bleu_mr_name in bleu_mr_names
            append("bleu_mr_out", collections.get(bleu_mr_values, bleu_mr_name).value)
        end
        give back collections.namedtuple(bleu_mr_names, bleu_mr_out)
    end

    to _bleu_option(options, names, fallback)
        if is_record(options) then
            set bleu_o_keys to keys(options)
            for each bleu_o_name in names
                if bleu_o_name is in bleu_o_keys then
                    give back collections.field(options, bleu_o_name)
                end
            end
        end
        give back fallback
    end

    to _bleu_yes_no(value, label)
        if value is yes then
            give back yes
        end
        if value is no then
            give back no
        end
        _bleu_fail(label + " must be yes or no")
        give back no
    end

    to _bleu_lowercase(options)
        give back _bleu_yes_no(_bleu_option(options, ["lowercase", "lower"], no), "lowercase")
    end

    to _bleu_validate_separator_value(value)
        if not is_text(value) then
            _bleu_fail("separator must be text")
        end
        if length(value) > MAX_TOTAL_CHARS then
            _bleu_fail("separator must be at most " + to_text(MAX_TOTAL_CHARS) + " characters")
        end
        give back value
    end

    to _bleu_separator(options)
        set bleu_sep_value to _bleu_option(options, ["separator", "joiner", "sep"], DEFAULT_SEPARATOR)
        give back _bleu_validate_separator_value(bleu_sep_value)
    end

    to _bleu_order(value, label)
        if not _bleu_is_finite(value) then
            _bleu_fail(label + " must be a finite whole number")
        end
        if value % 1 is not 0 then
            _bleu_fail(label + " must be a whole number")
        end
        if value < 1 then
            _bleu_fail(label + " must be at least 1")
        end
        if value > MAX_ORDER then
            _bleu_fail(label + " must be at most " + to_text(MAX_ORDER))
        end
        give back math.round(value)
    end

    to _bleu_length(value, label)
        if not _bleu_is_finite(value) then
            _bleu_fail(label + " must be a finite number")
        end
        if value % 1 is not 0 then
            _bleu_fail(label + " must be a whole number")
        end
        if value < 0 then
            _bleu_fail(label + " must not be negative")
        end
        give back value
    end

    to _bleu_mul_capped(a, b, cap)
        if a <= 0 or b <= 0 then
            give back 0
        end
        // Compare by division before multiplying so 32-bit integer runtimes
        // cannot wrap a product past a budget check.
        if a > cap / b then
            give back cap + 1
        end
        give back a * b
    end

    to _bleu_add_capped(a, b, cap)
        if a > cap or b > cap then
            give back cap + 1
        end
        if a > cap - b then
            give back cap + 1
        end
        give back a + b
    end

    to _bleu_guard_work(total, size)
        if size < 1 or size > total then
            give back nothing
        end
        set bleu_gw_windows to total - size + 1
        set bleu_gw_work to _bleu_mul_capped(bleu_gw_windows, size, MAX_NGRAM_WORK)
        if bleu_gw_work > MAX_NGRAM_WORK then
            _bleu_fail("n-gram generation exceeds the work limit of " + to_text(MAX_NGRAM_WORK))
        end
        // Key construction assembles fixed fragments per token before one
        // join; charge that intermediate construction against the same
        // budget so repeated windows cannot amplify allocation work.
        set bleu_gw_work to _bleu_mul_capped(bleu_gw_work, 4, MAX_NGRAM_WORK)
        if bleu_gw_work > MAX_NGRAM_WORK then
            _bleu_fail("n-gram generation exceeds the work limit of " + to_text(MAX_NGRAM_WORK))
        end
        give back nothing
    end

    to _bleu_range_work(total, first_order, last_order, weights)
        set bleu_rg_work to 0
        set bleu_rg_stop to last_order
        if total < bleu_rg_stop then
            set bleu_rg_stop to total
        end
        if bleu_rg_stop < first_order then
            give back 0
        end
        set bleu_rg_order to first_order
        while bleu_rg_order <= bleu_rg_stop
            if weights[bleu_rg_order - first_order] > 0 then
                set bleu_rg_term to _bleu_mul_capped(total - bleu_rg_order + 1, bleu_rg_order, MAX_NGRAM_WORK)
                if bleu_rg_term > MAX_NGRAM_WORK then
                    _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
                end
                set bleu_rg_term to _bleu_mul_capped(bleu_rg_term, 4, MAX_NGRAM_WORK)
                set bleu_rg_work to _bleu_add_capped(bleu_rg_work, bleu_rg_term, MAX_NGRAM_WORK)
                if bleu_rg_work > MAX_NGRAM_WORK then
                    _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
                end
            end
            set bleu_rg_order to bleu_rg_order + 1
        end
        give back bleu_rg_work
    end

    to _bleu_planned_work(total, max_n, weights)
        give back _bleu_range_work(total, 1, max_n, weights)
    end

    to _bleu_weighted_orders(first_order, last_order, weights)
        set bleu_wo_out to []
        set bleu_wo_order to first_order
        while bleu_wo_order <= last_order
            if weights[bleu_wo_order - first_order] > 0 then
                append("bleu_wo_out", bleu_wo_order)
            end
            set bleu_wo_order to bleu_wo_order + 1
        end
        give back bleu_wo_out
    end

    to _bleu_reference_work(reference_tokens_list, candidate_length, first_order, last_order, weights)
        set bleu_rw_work to 0
        set bleu_rw_stop to last_order
        if candidate_length < bleu_rw_stop then
            set bleu_rw_stop to candidate_length
        end
        if bleu_rw_stop < first_order then
            give back 0
        end
        set bleu_rw_orders to _bleu_weighted_orders(first_order, last_order, weights)
        set bleu_rw_relevant to []
        for each bleu_rw_order in bleu_rw_orders
            if bleu_rw_order <= bleu_rw_stop then
                append("bleu_rw_relevant", bleu_rw_order)
            end
        end
        // Every reference is visited once per relevant positive-weight order,
        // even when it is too short for that order. Charge that loop overhead
        // up front so many short references across many orders cannot bypass
        // the cumulative budget.
        set bleu_rw_work to _bleu_mul_capped(length(reference_tokens_list), length(bleu_rw_relevant), MAX_NGRAM_WORK)
        if bleu_rw_work > MAX_NGRAM_WORK then
            _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
        end
        set bleu_rw_work to _bleu_mul_capped(bleu_rw_work, 4, MAX_NGRAM_WORK)
        if bleu_rw_work > MAX_NGRAM_WORK then
            _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
        end
        for each bleu_rw_ref in reference_tokens_list
            set bleu_rw_total to length(bleu_rw_ref)
            for each bleu_rw_order in bleu_rw_relevant
                if bleu_rw_order <= bleu_rw_total then
                    set bleu_rw_term to _bleu_mul_capped(bleu_rw_total - bleu_rw_order + 1, bleu_rw_order, MAX_NGRAM_WORK)
                    if bleu_rw_term > MAX_NGRAM_WORK then
                        _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
                    end
                    set bleu_rw_term to _bleu_mul_capped(bleu_rw_term, 4, MAX_NGRAM_WORK)
                    set bleu_rw_work to _bleu_add_capped(bleu_rw_work, bleu_rw_term, MAX_NGRAM_WORK)
                    if bleu_rw_work > MAX_NGRAM_WORK then
                        _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
                    end
                end
            end
        end
        give back bleu_rw_work
    end

    to _bleu_guard_total_work(candidate_length, reference_tokens_list, first_order, last_order, weights)
        set bleu_tw_candidate to _bleu_range_work(candidate_length, first_order, last_order, weights)
        set bleu_tw_reference to _bleu_reference_work(reference_tokens_list, candidate_length, first_order, last_order, weights)
        set bleu_tw_total to _bleu_add_capped(bleu_tw_candidate, bleu_tw_reference, MAX_NGRAM_WORK)
        if bleu_tw_total > MAX_NGRAM_WORK then
            _bleu_fail("cumulative n-gram work exceeds the limit of " + to_text(MAX_NGRAM_WORK))
        end
        give back bleu_tw_total
    end

    to _bleu_trim_token(token)
        set bleu_tt_leading to regex.replace(token, TRIM_LEADING_PATTERN, "")
        give back regex.replace(bleu_tt_leading, TRIM_TRAILING_PATTERN, "")
    end

    to _bleu_is_blank_token(token)
        if token is "" then
            give back yes
        end
        give back regex.is_match(token, BLANK_TOKEN_PATTERN)
    end

    to _bleu_tokens_with_lower(value, bleu_t_lower, label)
        set bleu_t_raw to []
        set bleu_t_is_list_input to no
        if is_text(value) then
            if length(value) > MAX_TEXT_CHARS then
                _bleu_fail(label + " must be at most " + to_text(MAX_TEXT_CHARS) + " characters")
            end
            // Non-empty whitespace-separated tokens need at least one character
            // plus one delimiter per token, so this bounds the split allocation
            // before regex.split can materialize it.
            if (length(value) / 2) + 1 > MAX_TOKENS then
                _bleu_fail(label + " must contain at most " + to_text(MAX_TOKENS) + " tokens")
            end
            set bleu_t_raw to regex.split(value, SPLIT_PATTERN)
        else if is_list(value) then
            set bleu_t_is_list_input to yes
            if length(value) > MAX_TOKENS then
                _bleu_fail(label + " must contain at most " + to_text(MAX_TOKENS) + " tokens")
            end
            set bleu_t_chars to 0
            for each bleu_t_item in value
                if not is_text(bleu_t_item) then
                    _bleu_fail(label + " must be text or a list of text tokens")
                end
                if length(bleu_t_item) > MAX_TEXT_CHARS then
                    _bleu_fail(label + " tokens must be at most " + to_text(MAX_TEXT_CHARS) + " characters")
                end
                set bleu_t_chars to bleu_t_chars + length(bleu_t_item)
                if bleu_t_chars > MAX_TOTAL_CHARS then
                    _bleu_fail(label + " exceeds the total character budget of " + to_text(MAX_TOTAL_CHARS))
                end
            end
            for each bleu_t_item in value
                append("bleu_t_raw", bleu_t_item)
            end
        else
            _bleu_fail(label + " must be text or a list of text tokens")
        end
        if length(bleu_t_raw) > MAX_TOKENS then
            _bleu_fail(label + " must contain at most " + to_text(MAX_TOKENS) + " tokens")
        end
        set bleu_t_out to []
        set bleu_t_out_chars to 0
        for each bleu_t_token in bleu_t_raw
            set bleu_t_trimmed to _bleu_trim_token(bleu_t_token)
            if _bleu_is_blank_token(bleu_t_trimmed) then
                if bleu_t_is_list_input then
                    _bleu_fail(label + " tokens must not be blank")
                end
            else
                if bleu_t_lower then
                    set bleu_t_trimmed to lowercase(bleu_t_trimmed)
                end
                set bleu_t_out_chars to bleu_t_out_chars + length(bleu_t_trimmed)
                if bleu_t_out_chars > MAX_TOTAL_CHARS then
                    _bleu_fail(label + " exceeds the total character budget of " + to_text(MAX_TOTAL_CHARS))
                end
                append("bleu_t_out", bleu_t_trimmed)
            end
        end
        give back bleu_t_out
    end

    to _bleu_tokens(value, options, label)
        set bleu_t_opts to _bleu_options(options)
        set bleu_t_lower to _bleu_lowercase(bleu_t_opts)
        give back _bleu_tokens_with_lower(value, bleu_t_lower, label)
    end

    to _bleu_text_bytes(value)
        give back length(bytes.from_text(value))
    end

    to _bleu_token_chars(tokens)
        set bleu_tc_total to 0
        for each bleu_tc_token in tokens
            set bleu_tc_total to bleu_tc_total + length(bleu_tc_token)
        end
        give back bleu_tc_total
    end

    to _bleu_references(value, options, base_tokens, base_chars)
        set bleu_r_opts to _bleu_options(options)
        if is_text(value) then
            if length(value) + base_chars > MAX_TOTAL_CHARS then
                _bleu_fail("references exceed the total character budget of " + to_text(MAX_TOTAL_CHARS))
            end
            set bleu_r_lower to _bleu_lowercase(bleu_r_opts)
            set bleu_r_tokens to _bleu_tokens_with_lower(value, bleu_r_lower, "reference")
            if length(bleu_r_tokens) is 0 then
                _bleu_fail("reference must not be empty")
            end
            if base_tokens + length(bleu_r_tokens) > MAX_TOTAL_TOKENS then
                _bleu_fail("references exceed the total token budget of " + to_text(MAX_TOTAL_TOKENS))
            end
            if base_chars + _bleu_token_chars(bleu_r_tokens) > MAX_TOTAL_CHARS then
                _bleu_fail("references exceed the total character budget of " + to_text(MAX_TOTAL_CHARS))
            end
            give back [bleu_r_tokens]
        end
        if not is_list(value) then
            _bleu_fail("references must be text or a list of references")
        end
        if length(value) is 0 then
            _bleu_fail("references must not be empty")
        end
        if length(value) > MAX_REFERENCES then
            _bleu_fail("references must contain at most " + to_text(MAX_REFERENCES) + " entries")
        end
        set bleu_r_has_list to no
        set bleu_r_has_text to no
        set bleu_r_scan_tokens to base_tokens
        set bleu_r_scan_chars to base_chars
        for each bleu_r_probe in value
            if is_list(bleu_r_probe) then
                set bleu_r_has_list to yes
                if length(bleu_r_probe) > MAX_TOKENS then
                    _bleu_fail("reference must contain at most " + to_text(MAX_TOKENS) + " tokens")
                end
                set bleu_r_scan_tokens to bleu_r_scan_tokens + length(bleu_r_probe)
                if bleu_r_scan_tokens > MAX_TOTAL_TOKENS then
                    _bleu_fail("references exceed the total token budget of " + to_text(MAX_TOTAL_TOKENS))
                end
                for each bleu_r_leaf in bleu_r_probe
                    if not is_text(bleu_r_leaf) then
                        _bleu_fail("references must contain text or token lists")
                    end
                    if length(bleu_r_leaf) > MAX_TEXT_CHARS then
                        _bleu_fail("reference tokens must be at most " + to_text(MAX_TEXT_CHARS) + " characters")
                    end
                    set bleu_r_scan_chars to bleu_r_scan_chars + length(bleu_r_leaf)
                    if bleu_r_scan_chars > MAX_TOTAL_CHARS then
                        _bleu_fail("references exceed the total character budget of " + to_text(MAX_TOTAL_CHARS))
                    end
                end
            else if is_text(bleu_r_probe) then
                set bleu_r_has_text to yes
                if length(bleu_r_probe) > MAX_TEXT_CHARS then
                    _bleu_fail("reference must be at most " + to_text(MAX_TEXT_CHARS) + " characters")
                end
                set bleu_r_scan_chars to bleu_r_scan_chars + length(bleu_r_probe)
                if bleu_r_scan_chars > MAX_TOTAL_CHARS then
                    _bleu_fail("references exceed the total character budget of " + to_text(MAX_TOTAL_CHARS))
                end
            else
                _bleu_fail("references must contain text or token lists")
            end
        end
        if bleu_r_has_list and bleu_r_has_text then
            _bleu_fail("references must not mix text and token lists")
        end
        set bleu_r_running_tokens to base_tokens
        set bleu_r_running_chars to base_chars
        set bleu_r_out to []
        set bleu_r_lower to _bleu_lowercase(bleu_r_opts)
        for each bleu_r_item in value
            set bleu_r_tokens to _bleu_tokens_with_lower(bleu_r_item, bleu_r_lower, "reference")
            if length(bleu_r_tokens) is 0 then
                _bleu_fail("reference must not be empty")
            end
            set bleu_r_running_tokens to bleu_r_running_tokens + length(bleu_r_tokens)
            if bleu_r_running_tokens > MAX_TOTAL_TOKENS then
                _bleu_fail("references exceed the total token budget of " + to_text(MAX_TOTAL_TOKENS))
            end
            set bleu_r_running_chars to bleu_r_running_chars + _bleu_token_chars(bleu_r_tokens)
            if bleu_r_running_chars > MAX_TOTAL_CHARS then
                _bleu_fail("references exceed the total character budget of " + to_text(MAX_TOTAL_CHARS))
            end
            append("bleu_r_out", bleu_r_tokens)
        end
        give back bleu_r_out
    end

    to _bleu_ngram_key(parts)
        set bleu_k_fragments to []
        for each bleu_k_part in parts
            append("bleu_k_fragments", to_text(length(bleu_k_part)))
            append("bleu_k_fragments", ":")
            append("bleu_k_fragments", bleu_k_part)
            append("bleu_k_fragments", "|")
        end
        give back join(bleu_k_fragments, "")
    end

    to _bleu_ngram_key_at(tokens, start, size)
        set bleu_ka_fragments to []
        set bleu_ka_offset to 0
        while bleu_ka_offset < size
            set bleu_ka_part to tokens[start + bleu_ka_offset]
            append("bleu_ka_fragments", to_text(length(bleu_ka_part)))
            append("bleu_ka_fragments", ":")
            append("bleu_ka_fragments", bleu_ka_part)
            append("bleu_ka_fragments", "|")
            set bleu_ka_offset to bleu_ka_offset + 1
        end
        give back join(bleu_ka_fragments, "")
    end

    to _bleu_token_byte_total(tokens)
        set bleu_tb_total to 0
        for each bleu_tb_token in tokens
            set bleu_tb_total to _bleu_add_capped(bleu_tb_total, _bleu_text_bytes(bleu_tb_token), MAX_NGRAM_KEY_CHARS)
            if bleu_tb_total > MAX_NGRAM_KEY_CHARS then
                _bleu_fail("n-gram key generation exceeds the byte limit of " + to_text(MAX_NGRAM_KEY_CHARS))
            end
        end
        give back bleu_tb_total
    end

    to _bleu_reference_byte_totals(reference_tokens_list)
        set bleu_rbt_out to []
        for each bleu_rbt_ref in reference_tokens_list
            append("bleu_rbt_out", _bleu_token_byte_total(bleu_rbt_ref))
        end
        give back bleu_rbt_out
    end

    to _bleu_key_bound_from_bytes(token_count, token_bytes, size, separator_bytes)
        if size < 1 or size > token_count then
            give back 0
        end
        set bleu_kb_windows to token_count - size + 1
        set bleu_kb_bound to 0
        set bleu_kb_bound to _bleu_add_capped(bleu_kb_bound, _bleu_mul_capped(token_bytes, size, MAX_NGRAM_KEY_CHARS), MAX_NGRAM_KEY_CHARS)
        set bleu_kb_bound to _bleu_add_capped(bleu_kb_bound, _bleu_mul_capped(_bleu_mul_capped(bleu_kb_windows, size, MAX_NGRAM_KEY_CHARS), 16, MAX_NGRAM_KEY_CHARS), MAX_NGRAM_KEY_CHARS)
        set bleu_kb_bound to _bleu_add_capped(bleu_kb_bound, _bleu_mul_capped(bleu_kb_windows, length(PUBLIC_NGRAM_PREFIX), MAX_NGRAM_KEY_CHARS), MAX_NGRAM_KEY_CHARS)
        set bleu_kb_bound to _bleu_add_capped(bleu_kb_bound, _bleu_mul_capped(_bleu_mul_capped(bleu_kb_windows, size - 1, MAX_NGRAM_KEY_CHARS), separator_bytes, MAX_NGRAM_KEY_CHARS), MAX_NGRAM_KEY_CHARS)
        give back bleu_kb_bound
    end

    to _bleu_guard_key_chars(tokens, size, separator_bytes, token_bytes)
        set bleu_gk_total to length(tokens)
        if size < 1 or size > bleu_gk_total then
            give back nothing
        end
        if token_bytes > MAX_NGRAM_KEY_CHARS then
            _bleu_fail("n-gram key generation exceeds the byte limit of " + to_text(MAX_NGRAM_KEY_CHARS))
        end
        set bleu_gk_windows to bleu_gk_total - size + 1
        set bleu_gk_bound to _bleu_key_bound_from_bytes(bleu_gk_total, token_bytes, size, separator_bytes)
        if bleu_gk_bound > MAX_NGRAM_KEY_CHARS then
            _bleu_fail("n-gram key generation exceeds the byte limit of " + to_text(MAX_NGRAM_KEY_CHARS))
        end
        if size > 1 and separator_bytes > 0 then
            // Every non-empty separator performs split verification on each
            // joined raw window, including single-character separators.
            // Bound the actual raw-window bytes scanned across all windows
            // (rather than the looser key-construction bound) and multiply
            // by the separator length so both one-byte and huge separators
            // charge the same split-scan budget without rejecting valid
            // single-window boundaries.
            set bleu_gk_window_tokens to size
            if bleu_gk_windows < bleu_gk_window_tokens then
                set bleu_gk_window_tokens to bleu_gk_windows
            end
            set bleu_gk_raw_scan to _bleu_mul_capped(token_bytes, bleu_gk_window_tokens, MAX_SPLIT_SCAN_WORK)
            set bleu_gk_raw_scan to _bleu_add_capped(bleu_gk_raw_scan, _bleu_mul_capped(bleu_gk_windows, _bleu_mul_capped(size - 1, separator_bytes, MAX_SPLIT_SCAN_WORK), MAX_SPLIT_SCAN_WORK), MAX_SPLIT_SCAN_WORK)
            if _bleu_mul_capped(bleu_gk_raw_scan, separator_bytes, MAX_SPLIT_SCAN_WORK) > MAX_SPLIT_SCAN_WORK then
                _bleu_fail("separator scanning exceeds the work limit of " + to_text(MAX_SPLIT_SCAN_WORK))
            end
        end
        give back nothing
    end

    to _bleu_range_key_chars(tokens, token_bytes, first_order, last_order, weights, separator_bytes)
        set bleu_rkc_total to length(tokens)
        set bleu_rkc_stop to last_order
        if bleu_rkc_total < bleu_rkc_stop then
            set bleu_rkc_stop to bleu_rkc_total
        end
        if bleu_rkc_stop < first_order then
            give back 0
        end
        set bleu_rkc_work to 0
        set bleu_rkc_order to first_order
        while bleu_rkc_order <= bleu_rkc_stop
            if weights[bleu_rkc_order - first_order] > 0 then
                set bleu_rkc_term to _bleu_key_bound_from_bytes(bleu_rkc_total, token_bytes, bleu_rkc_order, separator_bytes)
                set bleu_rkc_work to _bleu_add_capped(bleu_rkc_work, bleu_rkc_term, MAX_NGRAM_KEY_CHARS)
                if bleu_rkc_work > MAX_NGRAM_KEY_CHARS then
                    _bleu_fail("cumulative n-gram key generation exceeds the byte limit of " + to_text(MAX_NGRAM_KEY_CHARS))
                end
            end
            set bleu_rkc_order to bleu_rkc_order + 1
        end
        give back bleu_rkc_work
    end

    to _bleu_reference_key_chars(reference_tokens_list, reference_bytes_list, candidate_length, first_order, last_order, weights, separator_bytes)
        set bleu_rkf_work to 0
        set bleu_rkf_stop to last_order
        if candidate_length < bleu_rkf_stop then
            set bleu_rkf_stop to candidate_length
        end
        if bleu_rkf_stop < first_order then
            give back 0
        end
        set bleu_rkf_orders to _bleu_weighted_orders(first_order, last_order, weights)
        set bleu_rkf_index to 0
        while bleu_rkf_index < length(reference_tokens_list)
            set bleu_rkf_ref to reference_tokens_list[bleu_rkf_index]
            set bleu_rkf_bytes to reference_bytes_list[bleu_rkf_index]
            set bleu_rkf_total to length(bleu_rkf_ref)
            for each bleu_rkf_order in bleu_rkf_orders
                if bleu_rkf_order > bleu_rkf_stop then
                    break
                end
                if bleu_rkf_order > bleu_rkf_total then
                    break
                end
                set bleu_rkf_term to _bleu_key_bound_from_bytes(bleu_rkf_total, bleu_rkf_bytes, bleu_rkf_order, separator_bytes)
                set bleu_rkf_work to _bleu_add_capped(bleu_rkf_work, bleu_rkf_term, MAX_NGRAM_KEY_CHARS)
                if bleu_rkf_work > MAX_NGRAM_KEY_CHARS then
                    _bleu_fail("cumulative n-gram key generation exceeds the byte limit of " + to_text(MAX_NGRAM_KEY_CHARS))
                end
            end
            set bleu_rkf_index to bleu_rkf_index + 1
        end
        give back bleu_rkf_work
    end

    to _bleu_guard_total_key_chars(candidate_tokens, reference_tokens_list, candidate_bytes, reference_bytes_list, first_order, last_order, weights)
        set bleu_tk_candidate to _bleu_range_key_chars(candidate_tokens, candidate_bytes, first_order, last_order, weights, 0)
        set bleu_tk_reference to _bleu_reference_key_chars(reference_tokens_list, reference_bytes_list, length(candidate_tokens), first_order, last_order, weights, 0)
        set bleu_tk_total to _bleu_add_capped(bleu_tk_candidate, bleu_tk_reference, MAX_NGRAM_KEY_CHARS)
        if bleu_tk_total > MAX_NGRAM_KEY_CHARS then
            _bleu_fail("cumulative n-gram key generation exceeds the byte limit of " + to_text(MAX_NGRAM_KEY_CHARS))
        end
        give back bleu_tk_total
    end

    to _bleu_is_reserved_field(name)
        if starts_with(name, "_") then
            give back yes
        end
        if name is in RESERVED_FIELD_EXTRA or name is in RESERVED_FIELD_EXTRA2 then
            give back yes
        end
        set bleu_rf_len to length(name)
        if bleu_rf_len <= 2 then
            if name is in RESERVED_FIELD_LE2 then
                give back yes
            end
        else if bleu_rf_len is 3 then
            if name is in RESERVED_FIELD_L3 then
                give back yes
            end
        else if bleu_rf_len is 4 then
            if name is in RESERVED_FIELD_L4 then
                give back yes
            end
        else if bleu_rf_len >= 5 and bleu_rf_len <= 7 then
            if name is in RESERVED_FIELD_L57 then
                give back yes
            end
        else if bleu_rf_len >= 8 and bleu_rf_len <= 12 then
            if name is in RESERVED_FIELD_L812 then
                give back yes
            end
        else if bleu_rf_len >= 13 then
            if name is in RESERVED_FIELD_LONG then
                give back yes
            end
        end
        give back no
    end

    to _bleu_encoded_key(parts)
        set bleu_ek_fragments to [PUBLIC_NGRAM_PREFIX]
        for each bleu_ek_part in parts
            append("bleu_ek_fragments", to_text(length(bleu_ek_part)))
            append("bleu_ek_fragments", ":")
            append("bleu_ek_fragments", bleu_ek_part)
            append("bleu_ek_fragments", "|")
        end
        give back join(bleu_ek_fragments, "")
    end

    to _bleu_token_map_key(token)
        give back "t" + to_text(length(token)) + ":" + token
    end

    to _bleu_is_safe_public_key(value)
        if not is_text(value) then
            give back no
        end
        set bleu_sk_len to length(value)
        if bleu_sk_len < 1 or bleu_sk_len > MAX_PUBLIC_KEY_CHARS then
            give back no
        end
        // Raw record field names are restricted to ASCII identifiers. Every
        // other key (punctuation, whitespace, numeric-leading, keywords, long
        // strings) is length-prefix encoded with PUBLIC_NGRAM_PREFIX.
        if not regex.is_match(value, "^[A-Za-z][A-Za-z0-9_]*$") then
            give back no
        end
        // Structural method-name guard: snake_case identifiers longer than
        // three characters and camelCase identifiers are treated as runtime
        // API-shaped and encoded by default. This avoids having to enumerate
        // newly added host/reflection methods such as to_enum or enum_for.
        if text.contains(value, "_") then
            if length(value) > 3 and not regex.is_match(value, "^[A-Z]") then
                give back no
            end
        end
        if regex.is_match(value, "[a-z][A-Z]") then
            give back no
        end
        if _bleu_is_reserved_field(value) then
            give back no
        end
        give back yes
    end

    to _bleu_public_ngram_key(parts, separator, parts_safe)
        set bleu_pk_safe to yes
        if length(parts) > 1 then
            if separator is "" then
                set bleu_pk_safe to no
            else if parts_safe is no then
                set bleu_pk_safe to no
            end
        end
        if bleu_pk_safe then
            set bleu_pk_raw to join(parts, separator)
            if not _bleu_is_safe_public_key(bleu_pk_raw) then
                set bleu_pk_safe to no
            else if length(parts) > 1 then
                // Verify that splitting the joined raw key reproduces these
                // exact parts for every separator length, including a single
                // character. This makes the canonical parse unique even on
                // runtimes whose split drops trailing empty fields.
                if text.split(bleu_pk_raw, separator) is not parts then
                    set bleu_pk_safe to no
                end
            end
        end
        if bleu_pk_safe then
            give back join(parts, separator)
        end
        give back _bleu_encoded_key(parts)
    end

    to _bleu_ngram_list(tokens, size, joiner)
        set bleu_ng_out to []
        set bleu_ng_total to length(tokens)
        if size < 1 then
            give back bleu_ng_out
        end
        if size > bleu_ng_total then
            give back bleu_ng_out
        end
        _bleu_guard_work(bleu_ng_total, size)
        set bleu_ng_token_bytes to _bleu_token_byte_total(tokens)
        _bleu_guard_key_chars(tokens, size, _bleu_text_bytes(joiner), bleu_ng_token_bytes)
        set bleu_ng_scan to size > 1 and joiner is not ""
        set bleu_ng_seen to collections.defaultdict(no)
        set bleu_ng_memo to collections.defaultdict(yes)
        set bleu_ng_scan_work to 0
        set bleu_ng_index to 0
        while bleu_ng_index + size <= bleu_ng_total
            set bleu_ng_parts to []
            set bleu_ng_parts_safe to yes
            set bleu_ng_offset to 0
            while bleu_ng_offset < size
                set bleu_ng_tok to tokens[bleu_ng_index + bleu_ng_offset]
                append("bleu_ng_parts", bleu_ng_tok)
                if bleu_ng_scan then
                    set bleu_ng_tok_key to _bleu_token_map_key(bleu_ng_tok)
                    set bleu_ng_known to collections.get(bleu_ng_seen, bleu_ng_tok_key)
                    if bleu_ng_known.value is no then
                        set bleu_ng_seen to collections.put(bleu_ng_seen, bleu_ng_tok_key, yes)
                        set bleu_ng_flag to yes
                        if text.contains(bleu_ng_tok, joiner) then
                            set bleu_ng_flag to no
                        end
                        set bleu_ng_memo to collections.put(bleu_ng_memo, bleu_ng_tok_key, bleu_ng_flag)
                        set bleu_ng_scan_work to _bleu_add_capped(bleu_ng_scan_work, _bleu_mul_capped(length(bleu_ng_tok) + 1, length(joiner) + 1, MAX_SPLIT_SCAN_WORK), MAX_SPLIT_SCAN_WORK)
                        if bleu_ng_scan_work > MAX_SPLIT_SCAN_WORK then
                            _bleu_fail("separator scanning exceeds the work limit of " + to_text(MAX_SPLIT_SCAN_WORK))
                        end
                    end
                    if collections.get(bleu_ng_memo, bleu_ng_tok_key).value is no then
                        set bleu_ng_parts_safe to no
                    end
                end
                set bleu_ng_offset to bleu_ng_offset + 1
            end
            append("bleu_ng_out", _bleu_public_ngram_key(bleu_ng_parts, joiner, bleu_ng_parts_safe))
            set bleu_ng_index to bleu_ng_index + 1
        end
        give back bleu_ng_out
    end

    to _bleu_ngram_counts(tokens, size, joiner)
        set bleu_nc_counts to collections.defaultdict(0)
        set bleu_nc_total to length(tokens)
        if size < 1 then
            give back bleu_nc_counts
        end
        if size > bleu_nc_total then
            give back bleu_nc_counts
        end
        _bleu_guard_work(bleu_nc_total, size)
        set bleu_nc_token_bytes to _bleu_token_byte_total(tokens)
        _bleu_guard_key_chars(tokens, size, _bleu_text_bytes(joiner), bleu_nc_token_bytes)
        set bleu_nc_scan to size > 1 and joiner is not ""
        set bleu_nc_seen to collections.defaultdict(no)
        set bleu_nc_memo to collections.defaultdict(yes)
        set bleu_nc_scan_work to 0
        set bleu_nc_distinct to 0
        set bleu_nc_index to 0
        while bleu_nc_index + size <= bleu_nc_total
            set bleu_nc_parts to []
            set bleu_nc_parts_safe to yes
            set bleu_nc_offset to 0
            while bleu_nc_offset < size
                set bleu_nc_tok to tokens[bleu_nc_index + bleu_nc_offset]
                append("bleu_nc_parts", bleu_nc_tok)
                if bleu_nc_scan then
                    set bleu_nc_tok_key to _bleu_token_map_key(bleu_nc_tok)
                    set bleu_nc_known to collections.get(bleu_nc_seen, bleu_nc_tok_key)
                    if bleu_nc_known.value is no then
                        set bleu_nc_seen to collections.put(bleu_nc_seen, bleu_nc_tok_key, yes)
                        set bleu_nc_flag to yes
                        if text.contains(bleu_nc_tok, joiner) then
                            set bleu_nc_flag to no
                        end
                        set bleu_nc_memo to collections.put(bleu_nc_memo, bleu_nc_tok_key, bleu_nc_flag)
                        set bleu_nc_scan_work to _bleu_add_capped(bleu_nc_scan_work, _bleu_mul_capped(length(bleu_nc_tok) + 1, length(joiner) + 1, MAX_SPLIT_SCAN_WORK), MAX_SPLIT_SCAN_WORK)
                        if bleu_nc_scan_work > MAX_SPLIT_SCAN_WORK then
                            _bleu_fail("separator scanning exceeds the work limit of " + to_text(MAX_SPLIT_SCAN_WORK))
                        end
                    end
                    if collections.get(bleu_nc_memo, bleu_nc_tok_key).value is no then
                        set bleu_nc_parts_safe to no
                    end
                end
                set bleu_nc_offset to bleu_nc_offset + 1
            end
            set bleu_nc_key to _bleu_public_ngram_key(bleu_nc_parts, joiner, bleu_nc_parts_safe)
            set bleu_nc_found to collections.get(bleu_nc_counts, bleu_nc_key)
            if bleu_nc_found.value is 0 then
                set bleu_nc_distinct to bleu_nc_distinct + 1
                if bleu_nc_distinct > MAX_PUBLIC_FIELDS then
                    _bleu_fail("ngram_counts exceeds the public output limit of " + to_text(MAX_PUBLIC_FIELDS) + " fields")
                end
            end
            set bleu_nc_counts to collections.put(bleu_nc_counts, bleu_nc_key, bleu_nc_found.value + 1)
            set bleu_nc_index to bleu_nc_index + 1
        end
        give back bleu_nc_counts
    end

    to _bleu_internal_count_map(tokens, size, token_bytes)
        set bleu_ic_total to length(tokens)
        if size < 1 or size > bleu_ic_total then
            give back collections.defaultdict(0)
        end
        _bleu_guard_work(bleu_ic_total, size)
        _bleu_guard_key_chars(tokens, size, 0, token_bytes)
        set bleu_ic_counts to collections.defaultdict(0)
        set bleu_ic_index to 0
        while bleu_ic_index + size <= bleu_ic_total
            set bleu_ic_key to _bleu_ngram_key_at(tokens, bleu_ic_index, size)
            set bleu_ic_found to collections.get(bleu_ic_counts, bleu_ic_key)
            set bleu_ic_counts to collections.put(bleu_ic_counts, bleu_ic_key, bleu_ic_found.value + 1)
            set bleu_ic_index to bleu_ic_index + 1
        end
        give back bleu_ic_counts
    end

    to _bleu_max_reference_counts(reference_tokens_list, reference_bytes_list, size)
        set bleu_mr_max to collections.defaultdict(0)
        set bleu_mr_index to 0
        while bleu_mr_index < length(reference_tokens_list)
            set bleu_mr_ref to reference_tokens_list[bleu_mr_index]
            set bleu_mr_bytes to reference_bytes_list[bleu_mr_index]
            if length(bleu_mr_ref) >= size then
                set bleu_mr_counts to _bleu_internal_count_map(bleu_mr_ref, size, bleu_mr_bytes)
                for each bleu_mr_entry in bleu_mr_counts.entries
                    set bleu_mr_existing to collections.get(bleu_mr_max, bleu_mr_entry[0])
                    if bleu_mr_entry[1] > bleu_mr_existing.value then
                        set bleu_mr_max to collections.put(bleu_mr_max, bleu_mr_entry[0], bleu_mr_entry[1])
                    end
                end
            end
            set bleu_mr_index to bleu_mr_index + 1
        end
        give back bleu_mr_max
    end

    to _bleu_precision_counts(candidate_tokens, reference_tokens_list, candidate_bytes, reference_bytes_list, size)
        set bleu_pc_total_tokens to length(candidate_tokens)
        set bleu_pc_total to 0
        if size >= 1 and size <= bleu_pc_total_tokens then
            set bleu_pc_total to bleu_pc_total_tokens - size + 1
        end
        if bleu_pc_total is 0 then
            give back {matches: 0, total: 0}
        end
        set bleu_pc_counts to _bleu_internal_count_map(candidate_tokens, size, candidate_bytes)
        set bleu_pc_max to _bleu_max_reference_counts(reference_tokens_list, reference_bytes_list, size)
        set bleu_pc_matches to 0
        for each bleu_pc_entry in bleu_pc_counts.entries
            set bleu_pc_cap to collections.get(bleu_pc_max, bleu_pc_entry[0]).value
            if bleu_pc_entry[1] < bleu_pc_cap then
                set bleu_pc_matches to bleu_pc_matches + bleu_pc_entry[1]
            else
                set bleu_pc_matches to bleu_pc_matches + bleu_pc_cap
            end
        end
        give back {matches: bleu_pc_matches, total: bleu_pc_total}
    end

    to _bleu_reference_length(candidate_length, reference_tokens_list)
        if length(reference_tokens_list) is 0 then
            give back 0
        end
        set bleu_rl_best to length(reference_tokens_list[0])
        set bleu_rl_best_distance to math.abs(candidate_length - bleu_rl_best)
        for each bleu_rl_ref in reference_tokens_list
            set bleu_rl_candidate to length(bleu_rl_ref)
            set bleu_rl_distance to math.abs(candidate_length - bleu_rl_candidate)
            if bleu_rl_distance < bleu_rl_best_distance then
                set bleu_rl_best to bleu_rl_candidate
                set bleu_rl_best_distance to bleu_rl_distance
            else if bleu_rl_distance is bleu_rl_best_distance then
                if bleu_rl_candidate < bleu_rl_best then
                    set bleu_rl_best to bleu_rl_candidate
                end
            end
        end
        give back bleu_rl_best
    end

    to _bleu_bp(candidate_length, reference_length)
        set bleu_bp_c to _bleu_length(candidate_length, "candidate_length")
        set bleu_bp_r to _bleu_length(reference_length, "reference_length")
        if bleu_bp_c is 0 then
            give back 0
        end
        if bleu_bp_c >= bleu_bp_r then
            give back 1
        end
        set bleu_bp_ok to no
        set bleu_bp_value to 0
        try
            set bleu_bp_ratio to bleu_bp_r / bleu_bp_c
            if _bleu_is_finite(bleu_bp_ratio) then
                set bleu_bp_value to math.exp(1 - bleu_bp_ratio)
                if _bleu_is_finite(bleu_bp_value) then
                    set bleu_bp_ok to yes
                end
            end
        catch problem
            set bleu_bp_ok to no
        end
        if not bleu_bp_ok then
            give back 0
        end
        give back bleu_bp_value
    end

    to _bleu_max_n(options)
        set bleu_mn_value to _bleu_option(options, ["max_n", "max_order", "n"], DEFAULT_MAX_N)
        if bleu_mn_value is nothing then
            give back DEFAULT_MAX_N
        end
        give back _bleu_order(bleu_mn_value, "max_n")
    end

    to _bleu_weights(options, max_n)
        set bleu_w_raw to _bleu_option(options, ["weights", "weight"], nothing)
        set bleu_w_out to []
        if bleu_w_raw is nothing then
            set bleu_w_index to 0
            while bleu_w_index < max_n
                append("bleu_w_out", 1 / max_n)
                set bleu_w_index to bleu_w_index + 1
            end
            give back bleu_w_out
        end
        give back _bleu_parse_weights(bleu_w_raw, max_n)
    end

    to _bleu_parse_weights(bleu_w_raw, max_n)
        set bleu_w_out to []
        if bleu_w_raw is nothing then
            give back bleu_w_out
        end
        if is_text(bleu_w_raw) then
            if length(bleu_w_raw) > MAX_WEIGHTS_CHARS then
                _bleu_fail("weights must be at most " + to_text(MAX_WEIGHTS_CHARS) + " characters")
            end
            // Exactly max_n comma-separated fields may contain only max_n - 1
            // commas. Count delimiters with a bounded scan before splitting so
            // a huge comma-only string cannot allocate a million list entries
            // before the arity check rejects it.
            set bleu_w_scan to 0
            set bleu_w_commas to 0
            set bleu_w_scan_len to length(bleu_w_raw)
            while bleu_w_scan < bleu_w_scan_len
                if text.slice(bleu_w_raw, bleu_w_scan, 1) is "," then
                    set bleu_w_commas to bleu_w_commas + 1
                    if bleu_w_commas >= max_n then
                        _bleu_fail("weights must have exactly max_n entries")
                    end
                end
                set bleu_w_scan to bleu_w_scan + 1
            end
            set bleu_w_raw to text.split(bleu_w_raw, ",")
        end
        if not is_list(bleu_w_raw) then
            _bleu_fail("weights must be a list or comma-separated numbers")
        end
        if length(bleu_w_raw) is not max_n then
            _bleu_fail("weights must have exactly max_n entries")
        end
        set bleu_w_total to 0
        set bleu_w_max to 0
        for each bleu_w_item in bleu_w_raw
            set bleu_w_value to _bleu_number(bleu_w_item, "weights")
            if bleu_w_value < 0 then
                _bleu_fail("weights must not be negative")
            end
            append("bleu_w_out", bleu_w_value)
            if bleu_w_value > bleu_w_max then
                set bleu_w_max to bleu_w_value
            end
        end
        if bleu_w_max <= 0 then
            _bleu_fail("weights must sum to a positive value")
        end
        for each bleu_w_value in bleu_w_out
            set bleu_w_total to bleu_w_total + bleu_w_value / bleu_w_max
        end
        if not _bleu_is_finite(bleu_w_total) then
            _bleu_fail("weights must sum to a finite positive value")
        end
        if bleu_w_total <= 0 then
            _bleu_fail("weights must sum to a positive value")
        end
        set bleu_w_scaled to []
        for each bleu_w_value in bleu_w_out
            append("bleu_w_scaled", (bleu_w_value / bleu_w_max) / bleu_w_total)
        end
        give back bleu_w_scaled
    end

    to _bleu_smoothing_value(value)
        if is_text(value) then
            if length(value) > MAX_SMOOTHING_CHARS then
                _bleu_fail("smoothing must be at most " + to_text(MAX_SMOOTHING_CHARS) + " characters")
            end
            set bleu_sm_mode to lowercase(_bleu_trim_option_text(value))
            if length(bleu_sm_mode) > MAX_SMOOTHING_CHARS then
                _bleu_fail("smoothing must be at most " + to_text(MAX_SMOOTHING_CHARS) + " characters")
            end
            if bleu_sm_mode is "none" or bleu_sm_mode is "no" or bleu_sm_mode is "method0" or bleu_sm_mode is "0" then
                give back "none"
            end
            if bleu_sm_mode is "floor" or bleu_sm_mode is "method2" or bleu_sm_mode is "2" then
                give back "floor"
            end
            if bleu_sm_mode is "add_one" or bleu_sm_mode is "addone" or bleu_sm_mode is "method1" or bleu_sm_mode is "1" then
                give back "add_one"
            end
        end
        _bleu_fail("smoothing must be none, floor, or add_one")
        give back "none"
    end

    to _bleu_smoothing(options)
        set bleu_sm_raw to _bleu_option(options, ["smoothing", "smooth"], DEFAULT_SMOOTHING)
        give back _bleu_smoothing_value(bleu_sm_raw)
    end

    to _bleu_validate_options(options)
        set bleu_vo_opts to _bleu_options(options)
        set bleu_vo_keys to keys(bleu_vo_opts)
        // Validate every supplied alias, including aliases shadowed by a
        // higher-precedence alias in the same record.
        for each bleu_vo_name in bleu_vo_keys
            if _bleu_option_group(bleu_vo_name) is "n" then
                set bleu_vo_order_value to collections.field(bleu_vo_opts, bleu_vo_name)
                if bleu_vo_order_value is not nothing then
                    _bleu_order(bleu_vo_order_value, "max_n")
                end
            end
        end
        set bleu_vo_max_n to _bleu_max_n(bleu_vo_opts)
        for each bleu_vo_name in bleu_vo_keys
            set bleu_vo_group to _bleu_option_group(bleu_vo_name)
            set bleu_vo_value to collections.field(bleu_vo_opts, bleu_vo_name)
            if bleu_vo_group is "lowercase" then
                _bleu_yes_no(bleu_vo_value, "lowercase")
            else if bleu_vo_group is "separator" then
                _bleu_validate_separator_value(bleu_vo_value)
            else if bleu_vo_group is "smoothing" then
                _bleu_smoothing_value(bleu_vo_value)
            else if bleu_vo_group is "weights" then
                _bleu_parse_weights(bleu_vo_value, bleu_vo_max_n)
            end
        end
        _bleu_lowercase(bleu_vo_opts)
        _bleu_separator(bleu_vo_opts)
        _bleu_weights(bleu_vo_opts, bleu_vo_max_n)
        _bleu_smoothing(bleu_vo_opts)
        give back bleu_vo_opts
    end

    to ngram_counts(value, n, options)
        set bleu_nc_opts to _bleu_validate_options(options)
        set bleu_nc_separator to _bleu_separator(bleu_nc_opts)
        set bleu_nc_size to 1
        if n is not nothing then
            set bleu_nc_size to _bleu_order(n, "n")
        end
        if is_list(value) then
            if length(value) > MAX_TOTAL_TOKENS then
                _bleu_fail("value exceeds the total token budget of " + to_text(MAX_TOTAL_TOKENS))
            end
        end
        set bleu_nc_tokens to _bleu_tokens(value, bleu_nc_opts, "value")
        if length(bleu_nc_tokens) > MAX_TOTAL_TOKENS then
            _bleu_fail("value exceeds the total token budget of " + to_text(MAX_TOTAL_TOKENS))
        end
        set bleu_nc_counts to _bleu_ngram_counts(bleu_nc_tokens, bleu_nc_size, bleu_nc_separator)
        set bleu_nc_names to []
        set bleu_nc_values to []
        for each bleu_nc_entry in bleu_nc_counts.entries
            append("bleu_nc_names", bleu_nc_entry[0])
            append("bleu_nc_values", bleu_nc_entry[1])
        end
        give back collections.namedtuple(bleu_nc_names, bleu_nc_values)
    end

    to modified_precision(candidate, references, n, options)
        set bleu_mp_opts to options
        set bleu_mp_order to nothing
        if is_record(n) then
            set bleu_mp_opts to _bleu_merge_records(_bleu_validate_options(bleu_mp_opts), _bleu_validate_options(n))
        else if n is not nothing then
            set bleu_mp_order to _bleu_order(n, "n")
        end
        set bleu_mp_opts to _bleu_validate_options(bleu_mp_opts)
        _bleu_separator(bleu_mp_opts)
        if bleu_mp_order is nothing then
            set bleu_mp_n to _bleu_option(bleu_mp_opts, ["max_n", "max_order", "n"], 1)
            if bleu_mp_n is nothing then
                set bleu_mp_order to 1
            else
                set bleu_mp_order to _bleu_order(bleu_mp_n, "n")
            end
        end
        set bleu_mp_candidate to _bleu_tokens(candidate, bleu_mp_opts, "candidate")
        set bleu_mp_refs to _bleu_references(references, bleu_mp_opts, length(bleu_mp_candidate), _bleu_token_chars(bleu_mp_candidate))
        _bleu_guard_total_work(length(bleu_mp_candidate), bleu_mp_refs, bleu_mp_order, bleu_mp_order, [1])
        set bleu_mp_candidate_bytes to _bleu_token_byte_total(bleu_mp_candidate)
        set bleu_mp_reference_bytes to _bleu_reference_byte_totals(bleu_mp_refs)
        _bleu_guard_total_key_chars(bleu_mp_candidate, bleu_mp_refs, bleu_mp_candidate_bytes, bleu_mp_reference_bytes, bleu_mp_order, bleu_mp_order, [1])
        set bleu_mp_counts to _bleu_precision_counts(bleu_mp_candidate, bleu_mp_refs, bleu_mp_candidate_bytes, bleu_mp_reference_bytes, bleu_mp_order)
        if bleu_mp_counts.total is 0 then
            give back 0
        end
        give back bleu_mp_counts.matches / bleu_mp_counts.total
    end

    to brevity_penalty(candidate_length, reference_length, options)
        set bleu_bp_opts to _bleu_validate_options(options)
        set bleu_bp_max_n to _bleu_max_n(bleu_bp_opts)
        _bleu_weights(bleu_bp_opts, bleu_bp_max_n)
        _bleu_smoothing(bleu_bp_opts)
        if is_number(candidate_length) and is_number(reference_length) then
            give back _bleu_bp(candidate_length, reference_length)
        end
        set bleu_bp_candidate to _bleu_tokens(candidate_length, bleu_bp_opts, "candidate")
        set bleu_bp_refs to _bleu_references(reference_length, bleu_bp_opts, length(bleu_bp_candidate), _bleu_token_chars(bleu_bp_candidate))
        set bleu_bp_ref_length to _bleu_reference_length(length(bleu_bp_candidate), bleu_bp_refs)
        give back _bleu_bp(length(bleu_bp_candidate), bleu_bp_ref_length)
    end

    to bleu_score(candidate, references, options)
        set bleu_b_opts to _bleu_validate_options(options)
        set bleu_b_max_n to _bleu_max_n(bleu_b_opts)
        set bleu_b_weights to _bleu_weights(bleu_b_opts, bleu_b_max_n)
        set bleu_b_mode to _bleu_smoothing(bleu_b_opts)
        set bleu_b_candidate to _bleu_tokens(candidate, bleu_b_opts, "candidate")
        set bleu_b_refs to _bleu_references(references, bleu_b_opts, length(bleu_b_candidate), _bleu_token_chars(bleu_b_candidate))
        set bleu_b_candidate_length to length(bleu_b_candidate)
        _bleu_guard_total_work(bleu_b_candidate_length, bleu_b_refs, 1, bleu_b_max_n, bleu_b_weights)
        set bleu_b_candidate_bytes to _bleu_token_byte_total(bleu_b_candidate)
        set bleu_b_reference_bytes to _bleu_reference_byte_totals(bleu_b_refs)
        _bleu_guard_total_key_chars(bleu_b_candidate, bleu_b_refs, bleu_b_candidate_bytes, bleu_b_reference_bytes, 1, bleu_b_max_n, bleu_b_weights)
        set bleu_b_reference_length to _bleu_reference_length(bleu_b_candidate_length, bleu_b_refs)
        set bleu_b_penalty to _bleu_bp(bleu_b_candidate_length, bleu_b_reference_length)
        if bleu_b_candidate_length is 0 then
            give back 0
        end
        set bleu_b_log_sum to 0
        set bleu_b_order to 1
        while bleu_b_order <= bleu_b_max_n
            set bleu_b_weight to bleu_b_weights[bleu_b_order - 1]
            if bleu_b_weight > 0 then
                set bleu_b_counts to _bleu_precision_counts(bleu_b_candidate, bleu_b_refs, bleu_b_candidate_bytes, bleu_b_reference_bytes, bleu_b_order)
                set bleu_b_matches to bleu_b_counts.matches
                set bleu_b_total to bleu_b_counts.total
                if bleu_b_mode is "add_one" then
                    // Standard add-one smoothing applies (matches + 1) /
                    // (total + 1) to every positive-weight order, including
                    // zero-total orders (1 / 1).
                    set bleu_b_matches to bleu_b_matches + 1
                    set bleu_b_total to bleu_b_total + 1
                end
                if bleu_b_mode is "floor" then
                    if bleu_b_matches is 0 then
                        // NLTK/sacrebleu floor smoothing substitutes the
                        // numerator with epsilon and keeps the denominator
                        // unchanged (zero-total orders use a unit denominator).
                        set bleu_b_matches to FLOOR_EPSILON
                        if bleu_b_total is 0 then
                            set bleu_b_total to 1
                        end
                    end
                end
                set bleu_b_precision to 0
                if bleu_b_total > 0 then
                    set bleu_b_precision to bleu_b_matches / bleu_b_total
                end
                if bleu_b_precision <= 0 then
                    give back 0
                end
                set bleu_b_log_sum to bleu_b_log_sum + bleu_b_weight * math.log(bleu_b_precision)
            end
            set bleu_b_order to bleu_b_order + 1
        end
        set bleu_b_score to bleu_b_penalty * math.exp(bleu_b_log_sum)
        if not _bleu_is_finite(bleu_b_score) then
            give back 0
        end
        give back bleu_b_score
    end

    to sentence_bleu(candidate, references, options)
        give back bleu_score(candidate, references, options)
    end

    export ngram_counts, modified_precision, brevity_penalty, bleu_score, sentence_bleu
end
