module math_fft
    // Pure functional transforms with per-invocation state only: no module
    // global guard, clock marker, or shared key-inspection budget exists, so
    // a caller cannot claim, wedge, or drain shared state through helpers.
    // Rejected invocations leave no state behind and public transforms are
    // independently callable on every invocation.
    // Frozen cross-host key policy: accepted fft_shift record keys are
    // validated against this constant deny list (no per-key dynamic host
    // probes or record-class construction). It covers Redblue, Python,
    // JavaScript, Java, C/C++, Go, and Ruby keywords, soft keywords, and
    // dangerous record/attribute names so reconstructed keys stay safe on
    // every claimed host.
    constant fft_reserved_record_keys to [
        "constructor", "prototype", "toString", "toLocaleString", "valueOf", "hasOwnProperty",
        "isPrototypeOf", "propertyIsEnumerable", "__defineGetter__", "__defineSetter__", "__lookupGetter__", "__lookupSetter__",
        "__proto__", "_fields", "_field_defaults", "_replace", "_asdict", "_make",
        "and", "as", "back", "break", "can", "catch",
        "constant", "each", "else", "end", "expect", "export",
        "extends", "fail", "finally", "for", "from", "give",
        "has", "if", "import", "in", "is", "might",
        "mod", "module", "no", "not", "nothing", "object",
        "or", "print", "repeat", "return", "say", "set",
        "skip", "test", "then", "this", "times", "to",
        "try", "unless", "until", "while", "yes", "False",
        "None", "True", "assert", "async", "await", "class",
        "continue", "def", "del", "elif", "except", "global",
        "lambda", "nonlocal", "pass", "raise", "with", "yield",
        "match", "case", "_", "type", "self", "cls",
        "arguments", "debugger", "default", "delete", "do", "enum",
        "eval", "false", "function", "get", "implements", "instanceof",
        "interface", "let", "new", "null", "of", "package",
        "private", "protected", "public", "static", "super", "switch",
        "throw", "true", "typeof", "undefined", "var", "void",
        "NaN", "Infinity", "abstract", "alignas", "alignof", "and_eq",
        "asm", "atomic_cancel", "atomic_commit", "atomic_noexcept", "auto", "bitand",
        "bitor", "bool", "boolean", "byte", "char", "char8_t",
        "char16_t", "char32_t", "compl", "concept", "const", "const_cast",
        "consteval", "constexpr", "constinit", "co_await", "co_return", "co_yield",
        "decltype", "double", "dynamic_cast", "explicit", "extern", "final",
        "float", "friend", "goto", "inline", "int", "long",
        "mutable", "namespace", "native", "noexcept", "not_eq", "nullptr",
        "operator", "or_eq", "override", "permits", "record", "reflexpr",
        "register", "reinterpret_cast", "requires", "sealed", "short", "signed",
        "sizeof", "static_assert", "static_cast", "strictfp", "struct", "synchronized",
        "template", "thread_local", "throws", "transaction_safe", "transaction_safe_dynamic", "transient",
        "typeid", "typename", "union", "unsigned", "using", "virtual",
        "volatile", "wchar_t", "xor", "xor_eq", "func", "defer",
        "go", "map", "chan", "range", "select", "fallthrough",
        "complex64", "complex128", "error", "float32", "float64", "int8",
        "int16", "int32", "int64", "rune", "string", "uint",
        "uint8", "uint16", "uint32", "uint64", "uintptr", "iota",
        "nil", "append", "cap", "close", "complex", "copy",
        "len", "make", "panic", "println",
        "recover", "BEGIN", "END", "__ENCODING__", "__FILE__", "__LINE__",
        "alias", "begin", "defined", "elsif", "ensure", "next",
        "redo", "rescue", "retry", "undef", "when", "__method__"
    ]
    to _fft_pi()
        give back 3.141592653589793
    end
    to _fft_clean_failure_detail(message)
        // Caught package failures arrive wrapped in the runtime's
        // "Cannot read '...' as a number" text. Unwrap those layers (and any
        // embedded package prefix) so re-raising a caught failure never stacks
        // duplicate "math_fft:" prefixes or nested wrapper text. Every
        // operation here is index-free (starts_with/ends_with/contains plus
        // replace/split) so multi-byte failure text can never be mis-sliced by
        // a host that mixes codepoint lengths with byte offsets.
        set fft_cd_detail to message
        if not is_text(fft_cd_detail) then
            give back fft_cd_detail
        end
        set fft_cd_prefix to "Cannot read '"
        set fft_cd_suffix to "' as a number"
        set fft_cd_guard to 0
        while fft_cd_guard < 16
            if starts_with(fft_cd_detail, fft_cd_prefix) and ends_with(fft_cd_detail, fft_cd_suffix) then
                // Strip exactly one outer wrapper prefix/suffix by rebuilding
                // through split/join, preserving any identical text that is
                // part of the caller-supplied reason. No text.slice index is
                // used, so multi-byte text stays safe across runtimes.
                set fft_cd_prefix_parts to text.split(fft_cd_detail, fft_cd_prefix)
                if length(fft_cd_prefix_parts) > 1 then
                    set fft_cd_detail to text.join(skip(fft_cd_prefix_parts, 1), fft_cd_prefix)
                end
                set fft_cd_suffix_parts to text.split(fft_cd_detail, fft_cd_suffix)
                if length(fft_cd_suffix_parts) > 0 then
                    set fft_cd_detail to text.join(take(fft_cd_suffix_parts, length(fft_cd_suffix_parts) - 1), fft_cd_suffix)
                end
            else if contains(fft_cd_detail, "math_fft: ") and not starts_with(fft_cd_detail, "math_fft: ") then
                set fft_cd_parts to text.split(fft_cd_detail, "math_fft: ")
                set fft_cd_detail to "math_fft: " + fft_cd_parts[length(fft_cd_parts) - 1]
            else
                give back fft_cd_detail
            end
            set fft_cd_guard to fft_cd_guard + 1
        end
        give back fft_cd_detail
    end
    to _fft_fail_caught(caught_message, fallback_message)
        // Package failures already carry the caller-facing reason. Re-raise
        // them unchanged so nested catch blocks never mask real validation or
        // overflow causes as generic host failures or stack duplicate prefixes.
        set fft_fc_detail to _fft_clean_failure_detail(caught_message)
        if is_text(fft_fc_detail) and starts_with(fft_fc_detail, "math_fft: ") then
            give back _fft_fail(fft_fc_detail)
        end
        give back _fft_fail(fallback_message)
    end
    to _fft_fail(message)
        // Explicit failure contract: the primary path coerces non-numeric text
        // with to_number, raising a catchable Runtime failure whose message
        // carries the package prefix and the caller's reason. The assertion
        // below is only a fail-closed fallback for hosts that return NaN.
        set fft_fail_detail to _fft_clean_failure_detail(message)
        if not is_text(fft_fail_detail) then
            set fft_fail_detail to "transform failed with an invalid runtime failure"
        end
        if starts_with(fft_fail_detail, "math_fft: ") then
            set fft_fail_text to fft_fail_detail
        else
            set fft_fail_text to "math_fft: " + fft_fail_detail
        end
        // Primary failure contract: coercing a non-numeric text raises a
        // catchable Runtime failure carrying the package-prefixed reason.
        // Probe it inside a handler and re-trigger outside the handler so the
        // exact same failure propagates; hosts that return NaN from
        // to_number instead of raising fall through to the fail-closed
        // assertion below so a validator can never return a non-finite result.
        set fft_fail_coerce_raised to no
        try
            set fft_fail_ignored to to_number(fft_fail_text)
            set fft_fail_coerce_raised to no
        catch fft_host_problem
            set fft_fail_coerce_raised to yes
        end
        if fft_fail_coerce_raised is yes then
            set fft_fail_probe to to_number(fft_fail_text)
        end
        // Guaranteed non-returning fallback for hosts that return NaN from
        // to_number instead of raising. Assertions can be disabled in
        // production builds, so chain three independent host failure
        // primitives (explicit assertion, division by zero, empty index) that
        // cannot all degrade to a return value on a conforming Redblue host.
        // Every validator relies on _fft_fail never returning, so these lines
        // are load-bearing. Never self-recurse here: a host where all failure
        // primitives degrade to values would otherwise exhaust the stack.
        // Returning nothing is still a rejected result (never a valid value)
        // and is only reachable on a host violating every failure contract.
        assert(no, fft_fail_text)
        set fft_fail_zero_division to 1 / 0
        set fft_fail_guard to [][0]
        give back nothing
    end
    to _fft_max_length()
        give back 4096
    end
    to _fft_max_direct_work()
        // Tight real-work budget for the O(n^2) direct DFT path: 2_097_152
        // caps direct lengths at 512 (radix-2 handles powers of two), while
        // precomputed twiddles and scalar accumulators keep each pair cheap.
        // Lengths above the cap (for example 513, 997, and 1000) are rejected
        // before any quadratic work or allocation begins.
        give back 2097152
    end
    to _fft_direct_work_cost(size)
        // Charge one realistic unit per inner (k, j) multiply-add pair plus
        // transform setup overhead; the multiplier keeps the quadratic term
        // dominant as lengths grow.
        give back size * size * 8
    end
    to _fft_is_finite_number(value)
        if not is_number(value) then
            give back no
        end
        // Hosts that model booleans as numeric subtypes (Python/JS style)
        // report yes/no as numbers; reject them explicitly so booleans can
        // never pass as timestamps, lengths, or complex components.
        if value is yes or value is no then
            give back no
        end
        // Redblue `is` is numeric value equality (pinned by tests): NaN and
        // infinities both yield a non-zero (or NaN) self-difference, while
        // every finite value, including signed zero, subtracts to 0.
        if value - value is not 0 then
            give back no
        end
        give back yes
    end
    to _fft_is_nonneg_integer(value)
        if not _fft_is_finite_number(value) then
            give back no
        end
        if value < 0 then
            give back no
        end
        // Compare the fractional remainder numerically instead of relying on
        // `is` between an integer and a float such as 4 vs 4.0.
        if value - math.floor(value) > 0 then
            give back no
        end
        give back yes
    end
    to _fft_check_length(size, label)
        if not _fft_is_nonneg_integer(size) then
            give back _fft_fail(label + " length must be a non-negative integer")
        end
        if size > _fft_max_length() then
            give back _fft_fail(label + " length " + to_text(size) + " exceeds maximum supported length " + to_text(_fft_max_length()))
        end
        give back yes
    end
    to _fft_check_direct_work(size)
        if not _fft_is_nonneg_integer(size) then
            give back _fft_fail("direct transform length must be a non-negative integer")
        end
        // Prevent floating-point overflow in the quadratic work cost for
        // absurdly large lengths; any size above one million is far beyond
        // the budget regardless of exact cost.
        if size > 1000000 then
            give back _fft_fail("direct transform work budget exceeded for length " + to_text(size) + " (maximum work " + to_text(_fft_max_direct_work()) + ")")
        end
        if _fft_direct_work_cost(size) > _fft_max_direct_work() then
            give back _fft_fail("direct transform work budget exceeded for length " + to_text(size) + " with real work cost " + to_text(_fft_direct_work_cost(size)) + " (maximum work " + to_text(_fft_max_direct_work()) + ")")
        end
        give back yes
    end
    to _fft_max_record_fields()
        // Bound per-record key validation and reconstruction work well below
        // the per-invocation node budget so a wide record cannot monopolize a
        // call.
        give back 1024
    end
    to _fft_has(record, field)
        // Lightweight field probe: collections.field checks presence without
        // materializing a full key list for every probe on wide records.
        if not is_record(record) then
            give back no
        end
        if not is_text(field) then
            give back no
        end
        if length(field) > 1024 then
            give back no
        end
        try
            set fft_has_probe to collections.field(record, field)
            give back yes
        catch fft_has_problem
            // Catch every host failure class (not just Runtime failure) so a
            // probe never escapes unlabeled; callers turn "no" into a
            // package-prefixed validation reason.
            give back no
        end
    end
    to _fft_inspect_record_keys(record, label)
        // Single bounded key materialization for one record. The field-count
        // cap below bounds work per record with no shared cross-call state.
        if not is_record(record) then
            give back _fft_fail(label + " key inspection requires a record")
        end
        set fft_irk_names to nothing
        try
            set fft_irk_names to keys(record)
        catch fft_irk_problem
            give back _fft_fail(label + " record keys could not be inspected safely")
        end
        set fft_irk_count to length(fft_irk_names)
        if fft_irk_count > _fft_max_record_fields() then
            give back _fft_fail(label + " record field count " + to_text(fft_irk_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
        end
        give back fft_irk_names
    end
    to _fft_try_inspect_record_keys(record, label)
        // Non-raising key inspection for shape predicates: every validation
        // failure (non-record or over-wide record) collapses to `nothing` so
        // documented `yes`/`no` predicates never throw. Uses a bare catch so
        // no host failure class escapes with an unlabeled message.
        set fft_tirk_names to nothing
        try
            set fft_tirk_names to _fft_inspect_record_keys(record, label)
        catch fft_tirk_problem
            give back nothing
        end
        give back fft_tirk_names
    end
    to _fft_is_number_list(value)
        if not is_list(value) then
            give back no
        end
        if length(value) is not 2 then
            give back no
        end
        if not _fft_is_finite_number(value[0]) then
            give back no
        end
        if not _fft_is_finite_number(value[1]) then
            give back no
        end
        give back yes
    end
    to _fft_is_complex_record(value)
        if not is_record(value) then
            give back no
        end
        // Constant-time presence probes first: a record without both fields is
        // not a complex sample, so it never pays for a key list. Only accepted
        // shapes materialize keys, through the bounded inspection helper.
        if not _fft_has(value, "real") then
            give back no
        end
        if not _fft_has(value, "imag") then
            give back no
        end
        if not _fft_is_finite_number(value.real) then
            give back no
        end
        if not _fft_is_finite_number(value.imag) then
            give back no
        end
        set fft_icr_names to _fft_try_inspect_record_keys(value, "complex record")
        if not is_list(fft_icr_names) then
            give back no
        end
        if length(fft_icr_names) > _fft_max_record_fields() then
            give back no
        end
        give back yes
    end
    to _fft_is_complex(value)
        if _fft_is_finite_number(value) then
            give back yes
        end
        if _fft_is_number_list(value) then
            give back yes
        end
        if _fft_is_complex_record(value) then
            give back yes
        end
        give back no
    end
    to _fft_complex_at(value, label)
        if not is_text(label) then
            give back _fft_fail("complex value label must be text")
        end
        if _fft_is_finite_number(value) then
            give back {real: value, imag: 0}
        end
        if _fft_is_number_list(value) then
            give back {real: value[0], imag: value[1]}
        end
        if is_record(value) then
            // Probe the two required fields without materializing a key list.
            // Missing fields fail fast; only accepted records pay one bounded
            // key inspection for the width cap.
            if not _fft_has(value, "real") or not _fft_has(value, "imag") then
                give back _fft_fail(label + " must be a finite number, [real, imag] pair, or {real, imag} record")
            end
            set fft_ca_names to _fft_inspect_record_keys(value, label)
            set fft_ca_count to length(fft_ca_names)
            if fft_ca_count > _fft_max_record_fields() then
                give back _fft_fail(label + " record field count " + to_text(fft_ca_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
            end
            if not _fft_is_finite_number(value.real) or not _fft_is_finite_number(value.imag) then
                give back _fft_fail(label + " must be a finite number, [real, imag] pair, or {real, imag} record")
            end
            give back {real: value.real, imag: value.imag}
        end
        give back _fft_fail(label + " must be a finite number, [real, imag] pair, or {real, imag} record")
    end
    to _fft_complex(value)
        give back _fft_complex_at(value, "value")
    end
    to _fft_complex_list(value)
        if not is_list(value) then
            give back _fft_fail("signal must be a list")
        end
        if _fft_check_length(length(value), "signal") is not yes then
            give back _fft_fail("signal length validation failed")
        end
        set fft_cl_out to []
        set fft_cl_index to 0
        for each fft_cl_item in value
            // Inline fast path for the common finite scalar sample so a
            // long real-signal list avoids per-sample helper calls and
            // temporary label construction. Malformed or non-finite values
            // still fall through to the full validating path.
            set fft_cl_scalar_ok to no
            if is_number(fft_cl_item) then
                if fft_cl_item is not yes and fft_cl_item is not no then
                    if fft_cl_item - fft_cl_item is 0 then
                        set fft_cl_scalar_ok to yes
                    end
                end
            end
            if fft_cl_scalar_ok is yes then
                append("fft_cl_out", {real: fft_cl_item, imag: 0})
            else
                append("fft_cl_out", _fft_complex_at(fft_cl_item, "signal[" + to_text(fft_cl_index) + "]"))
            end
            set fft_cl_index to fft_cl_index + 1
        end
        give back fft_cl_out
    end
    to _fft_make_bin(real, imag, label)
        if not _fft_is_finite_number(real) then
            give back _fft_fail(label + " produced a non-finite real part")
        end
        if not _fft_is_finite_number(imag) then
            give back _fft_fail(label + " produced a non-finite imaginary part")
        end
        give back {real: real, imag: imag}
    end
    to _fft_require_bin(value, label)
        // Directly reachable validated helpers only accept finite complex
        // records. Probing presence without materializing keys keeps the hot
        // record path constant-time while ensuring malformed direct calls fail
        // with the package-prefixed Runtime contract instead of raw host text.
        if not is_text(label) then
            give back _fft_fail("complex operand label must be text")
        end
        if not is_record(value) then
            give back _fft_fail(label + " must be a complex record with finite real and imag fields")
        end
        if not _fft_has(value, "real") or not _fft_has(value, "imag") then
            give back _fft_fail(label + " must be a complex record with finite real and imag fields")
        end
        if not _fft_is_finite_number(value.real) or not _fft_is_finite_number(value.imag) then
            give back _fft_fail(label + " must be a complex record with finite real and imag fields")
        end
        give back yes
    end
    to _fft_add_validated(first, second)
        // Scratch-free fast path: the operands are already normalized
        // {real, imag} records, so the sum is computed directly without any
        // module-level temporary that another caller could observe or clobber.
        if _fft_require_bin(first, "add first operand") is not yes then
            give back _fft_fail("add first operand must be a complex record")
        end
        if _fft_require_bin(second, "add second operand") is not yes then
            give back _fft_fail("add second operand must be a complex record")
        end
        set fft_av_result to nothing
        set fft_av_failed to no
        set fft_av_message to ""
        try
            try
                set fft_av_result to _fft_make_bin(first.real + second.real, first.imag + second.imag, "add result")
            catch error of Runtime failure
                set fft_av_failed to yes
                set fft_av_message to failure.message
            end
        catch fft_av_host_problem
            set fft_av_failed to yes
            set fft_av_message to ""
        end
        if fft_av_failed is yes then
            if fft_av_message is not "" then
                give back _fft_fail_caught(fft_av_message, "add result is non-finite: unexpected host arithmetic failure")
            end
            give back _fft_fail("add result is non-finite: unexpected host arithmetic failure")
        end
        give back fft_av_result
    end
    to _fft_add(first, second)
        set fft_add_first to _fft_complex_at(first, "add first operand")
        set fft_add_second to _fft_complex_at(second, "add second operand")
        give back _fft_add_validated(fft_add_first, fft_add_second)
    end
    to _fft_sub_validated(first, second)
        if _fft_require_bin(first, "subtract first operand") is not yes then
            give back _fft_fail("subtract first operand must be a complex record")
        end
        if _fft_require_bin(second, "subtract second operand") is not yes then
            give back _fft_fail("subtract second operand must be a complex record")
        end
        set fft_sv_result to nothing
        set fft_sv_failed to no
        set fft_sv_message to ""
        try
            try
                set fft_sv_result to _fft_make_bin(first.real - second.real, first.imag - second.imag, "subtract result")
            catch error of Runtime failure
                set fft_sv_failed to yes
                set fft_sv_message to failure.message
            end
        catch fft_sv_host_problem
            set fft_sv_failed to yes
            set fft_sv_message to ""
        end
        if fft_sv_failed is yes then
            if fft_sv_message is not "" then
                give back _fft_fail_caught(fft_sv_message, "subtract result is non-finite: unexpected host arithmetic failure")
            end
            give back _fft_fail("subtract result is non-finite: unexpected host arithmetic failure")
        end
        give back fft_sv_result
    end
    to _fft_sub(first, second)
        set fft_sub_first to _fft_complex_at(first, "subtract first operand")
        set fft_sub_second to _fft_complex_at(second, "subtract second operand")
        give back _fft_sub_validated(fft_sub_first, fft_sub_second)
    end
    to _fft_mul_validated(first, second)
        if _fft_require_bin(first, "multiply first operand") is not yes then
            give back _fft_fail("multiply first operand must be a complex record")
        end
        if _fft_require_bin(second, "multiply second operand") is not yes then
            give back _fft_fail("multiply second operand must be a complex record")
        end
        set fft_mv_result to nothing
        set fft_mv_failed to no
        set fft_mv_message to ""
        try
            try
                set fft_mv_result to _fft_make_bin(first.real * second.real - first.imag * second.imag, first.real * second.imag + first.imag * second.real, "multiply result")
            catch error of Runtime failure
                set fft_mv_failed to yes
                set fft_mv_message to failure.message
            end
        catch fft_mv_host_problem
            set fft_mv_failed to yes
            set fft_mv_message to ""
        end
        if fft_mv_failed is yes then
            if fft_mv_message is not "" then
                give back _fft_fail_caught(fft_mv_message, "multiply result is non-finite: unexpected host arithmetic failure")
            end
            give back _fft_fail("multiply result is non-finite: unexpected host arithmetic failure")
        end
        give back fft_mv_result
    end
    to _fft_mul(first, second)
        set fft_mul_first to _fft_complex_at(first, "multiply first operand")
        set fft_mul_second to _fft_complex_at(second, "multiply second operand")
        give back _fft_mul_validated(fft_mul_first, fft_mul_second)
    end
    to _fft_scale_validated(value, factor)
        if _fft_require_bin(value, "scale operand") is not yes then
            give back _fft_fail("scale operand must be a complex record")
        end
        if not _fft_is_finite_number(factor) then
            give back _fft_fail("scale factor must be a finite number")
        end
        set fft_scv_result to nothing
        set fft_scv_failed to no
        set fft_scv_message to ""
        try
            try
                set fft_scv_result to _fft_make_bin(value.real * factor, value.imag * factor, "scale result")
            catch error of Runtime failure
                set fft_scv_failed to yes
                set fft_scv_message to failure.message
            end
        catch fft_scv_host_problem
            set fft_scv_failed to yes
            set fft_scv_message to ""
        end
        if fft_scv_failed is yes then
            if fft_scv_message is not "" then
                give back _fft_fail_caught(fft_scv_message, "scale result is non-finite: unexpected host arithmetic failure")
            end
            give back _fft_fail("scale result is non-finite: unexpected host arithmetic failure")
        end
        give back fft_scv_result
    end
    to _fft_scale(value, factor)
        set fft_scale_value to _fft_complex_at(value, "scale operand")
        give back _fft_scale_validated(fft_scale_value, factor)
    end
    to _fft_normalize_scalar(value)
        // Preserve non-numeric leaves (booleans, text, nothing) by identity.
        // On hosts where booleans are numeric subtypes, fold only true finite
        // numeric zero values and never coerce yes/no to 0 or 1. Non-finite
        // numeric scalars (or arithmetic that raises while probing finiteness)
        // fail closed instead of passing through unvalidated.
        if value is yes or value is no or value is nothing then
            give back value
        end
        if is_text(value) then
            give back value
        end
        if not is_number(value) then
            give back value
        end
        set fft_ns_finite to no
        try
            if value - value is 0 then
                set fft_ns_finite to yes
            end
        catch fft_ns_problem
            set fft_ns_finite to no
        end
        if fft_ns_finite is not yes then
            give back _fft_fail("numeric scalar must be a finite number")
        end
        if value is 0 then
            give back 0
        end
        give back value
    end
    to _fft_normalize_bin(value)
        set fft_nb_value to _fft_complex_at(value, "bin value")
        give back {real: _fft_normalize_scalar(fft_nb_value.real), imag: _fft_normalize_scalar(fft_nb_value.imag)}
    end
    to _fft_conjugate_validated(value)
        if _fft_require_bin(value, "conjugate operand") is not yes then
            give back _fft_fail("conjugate operand must be a complex record")
        end
        set fft_cjv_real to nothing
        set fft_cjv_imag to nothing
        set fft_cjv_failed to no
        set fft_cjv_message to ""
        try
            try
                set fft_cjv_real to _fft_normalize_scalar(value.real)
                set fft_cjv_imag to _fft_normalize_scalar(0 - value.imag)
            catch error of Runtime failure
                set fft_cjv_failed to yes
                set fft_cjv_message to failure.message
            end
        catch fft_cjv_host_problem
            set fft_cjv_failed to yes
            set fft_cjv_message to ""
        end
        if fft_cjv_failed is yes then
            if fft_cjv_message is not "" then
                give back _fft_fail_caught(fft_cjv_message, "conjugate result is non-finite: unexpected host arithmetic failure")
            end
            give back _fft_fail("conjugate result is non-finite: unexpected host arithmetic failure")
        end
        give back {real: fft_cjv_real, imag: fft_cjv_imag}
    end
    to _fft_conjugate(value)
        set fft_cj_value to _fft_complex_at(value, "conjugate operand")
        give back _fft_conjugate_validated(fft_cj_value)
    end
    to _fft_ensure_finite_bins(values, label)
        if not is_text(label) then
            give back _fft_fail("result label must be text")
        end
        if not is_list(values) then
            give back _fft_fail(label + " result must be a list")
        end
        if _fft_check_length(length(values), label + " result") is not yes then
            give back _fft_fail(label + " result length validation failed")
        end
        set fft_fb_out to []
        set fft_fb_index to 0
        for each fft_fb_bin in values
            if not is_record(fft_fb_bin) then
                give back _fft_fail(label + " result bin is malformed")
            end
            if not _fft_has(fft_fb_bin, "real") then
                give back _fft_fail(label + " result bin is malformed")
            end
            if not _fft_has(fft_fb_bin, "imag") then
                give back _fft_fail(label + " result bin is malformed")
            end
            if not _fft_is_finite_number(fft_fb_bin.real) then
                give back _fft_fail(label + " produced a non-finite real part at bin " + to_text(fft_fb_index) + "; input magnitude exceeds the supported finite range")
            end
            if not _fft_is_finite_number(fft_fb_bin.imag) then
                give back _fft_fail(label + " produced a non-finite imaginary part at bin " + to_text(fft_fb_index) + "; input magnitude exceeds the supported finite range")
            end
            // Shape and finiteness are already proven above, so normalize the
            // two scalar fields directly instead of re-validating the record
            // through _fft_complex_at (which would also materialize keys for
            // every output bin on the hot path).
            append("fft_fb_out", {real: _fft_normalize_scalar(fft_fb_bin.real), imag: _fft_normalize_scalar(fft_fb_bin.imag)})
            set fft_fb_index to fft_fb_index + 1
        end
        give back fft_fb_out
    end
    to _fft_max_clone_depth()
        give back 64
    end
    to _fft_max_clone_nodes()
        // Composite node/key work budget for fft_shift deep copies. It bounds
        // both record-key validation/copy work and container-node expansion
        // while preserving the supported 2048 x 17-field aliased record scale.
        give back 45056
    end
    to _fft_is_clone_leaf(value)
        // Booleans and nothing keep their exact types even on hosts where
        // boolean values also satisfy numeric predicates. Text (including
        // unicode) is always an immutable leaf. Finite numbers are leaves;
        // non-finite numerics and predicate arithmetic failures are rejected
        // so callers can distinguish them from unsupported mutable/opaque
        // values without ever misclassifying NaN/Infinity as finite leaves.
        if value is yes or value is no or value is nothing then
            give back yes
        end
        if is_text(value) then
            give back yes
        end
        if is_number(value) then
            try
                if value - value is 0 then
                    give back yes
                end
            catch fft_icl_problem
                give back no
            end
            give back no
        end
        give back no
    end
    to _fft_is_dangerous_record_key(key)
        // Dynamic record construction must never be able to shadow runtime,
        // class, or prototype attributes or collide with language keywords.
        // The helper is directly reachable through the module import, so a
        // non-text key fails closed with the package prefix instead of leaking
        // a raw host failure from starts_with.
        if not is_text(key) then
            give back _fft_fail("record key must be text")
        end
        if starts_with(key, "__") then
            give back yes
        end
        if ends_with(key, "__") then
            give back yes
        end
        if key is in fft_reserved_record_keys then
            give back yes
        end
        give back no
    end
    to _fft_check_record_key(key)
        if not is_text(key) then
            give back _fft_fail("fft_shift record key must be text")
        end
        set fft_ck_length to length(key)
        if fft_ck_length < 1 then
            give back _fft_fail("fft_shift record key must not be empty")
        end
        if fft_ck_length > 64 then
            give back _fft_fail("fft_shift record key exceeds maximum supported key length 64")
        end
        // Convert once: the 64-character cap bounds this to at most 256 bytes.
        // Control-character and strict identifier checks then share that one
        // bounded byte view instead of allocating twice per key.
        set fft_ck_bytes to nothing
        try
            set fft_ck_bytes to bytes.from_text(key)
        catch fft_ck_byte_problem
            give back _fft_fail("fft_shift record key must be valid UTF-8 text")
        end
        set fft_ck_byte_count to length(fft_ck_bytes)
        set fft_ck_index to 0
        while fft_ck_index < fft_ck_byte_count
            set fft_ck_byte to fft_ck_bytes[fft_ck_index]
            if fft_ck_byte < 32 or fft_ck_byte is 127 then
                give back _fft_fail("fft_shift record key contains unsupported control characters")
            end
            set fft_ck_allowed to no
            if fft_ck_index is 0 then
                if fft_ck_byte >= 65 and fft_ck_byte <= 90 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte >= 97 and fft_ck_byte <= 122 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte is 95 then
                    set fft_ck_allowed to yes
                end
            else
                if fft_ck_byte >= 48 and fft_ck_byte <= 57 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte >= 65 and fft_ck_byte <= 90 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte >= 97 and fft_ck_byte <= 122 then
                    set fft_ck_allowed to yes
                else if fft_ck_byte is 95 then
                    set fft_ck_allowed to yes
                end
            end
            if fft_ck_allowed is not yes then
                give back _fft_fail("fft_shift record key must be a valid ASCII identifier")
            end
            set fft_ck_index to fft_ck_index + 1
        end
        if _fft_is_dangerous_record_key(key) is yes then
            give back _fft_fail("fft_shift record key uses a reserved or dangerous name")
        end
        // Accepted ASCII identifiers outside the frozen cross-host deny list
        // are reconstructible by the host record constructor without invoking
        // any per-key dynamic class probe.
        give back yes
    end
    to _fft_hypot(real, imag)
        if not _fft_is_finite_number(real) then
            give back _fft_fail("hypot real part must be a finite number")
        end
        if not _fft_is_finite_number(imag) then
            give back _fft_fail("hypot imaginary part must be a finite number")
        end
        set fft_h_a to math.abs(real)
        set fft_h_b to math.abs(imag)
        set fft_h_scale to fft_h_a
        if fft_h_b > fft_h_scale then
            set fft_h_scale to fft_h_b
        end
        if fft_h_scale is 0 then
            give back 0
        end
        set fft_h_r to fft_h_a / fft_h_scale
        set fft_h_i to fft_h_b / fft_h_scale
        set fft_h_q to math.sqrt(fft_h_r * fft_h_r + fft_h_i * fft_h_i)
        set fft_h_limit to 1.7976931348623157e308
        if fft_h_q > 0 and fft_h_scale > fft_h_limit / fft_h_q then
            give back _fft_fail("hypot result is non-finite; input magnitude exceeds the supported finite range")
        end
        set fft_h_result to fft_h_scale * fft_h_q
        if not _fft_is_finite_number(fft_h_result) then
            give back _fft_fail("hypot result is non-finite; input magnitude exceeds the supported finite range")
        end
        give back _fft_normalize_scalar(fft_h_result)
    end
    to _fft_is_power_of_two(value)
        if not _fft_is_nonneg_integer(value) then
            give back no
        end
        if value < 1 then
            give back no
        end
        // The transform surface caps lengths at 4096, so larger values can
        // never be a supported radix-2 length; reject before the factoring
        // loop so absurdly large numeric inputs cannot burn iterations.
        if value > _fft_max_length() then
            give back no
        end
        set fft_p2_remaining to value
        while fft_p2_remaining % 2 is 0
            set fft_p2_remaining to math.floor(fft_p2_remaining / 2)
        end
        if fft_p2_remaining < 2 then
            give back yes
        end
        give back no
    end
    to _fft_log2(value)
        if not _fft_is_nonneg_integer(value) then
            give back _fft_fail("log2 value must be a non-negative integer")
        end
        if value < 1 then
            give back _fft_fail("log2 value must be at least 1")
        end
        if value > _fft_max_length() then
            give back _fft_fail("log2 value exceeds maximum supported length")
        end
        if not _fft_is_power_of_two(value) then
            give back _fft_fail("log2 value must be a power of two")
        end
        set fft_lg_remaining to value
        set fft_lg_bits to 0
        while fft_lg_remaining > 1
            set fft_lg_remaining to math.floor(fft_lg_remaining / 2)
            set fft_lg_bits to fft_lg_bits + 1
        end
        give back fft_lg_bits
    end
    to _fft_bit_reverse(index, bits)
        if not _fft_is_nonneg_integer(index) then
            give back _fft_fail("bit reverse index must be a non-negative integer")
        end
        if not _fft_is_nonneg_integer(bits) then
            give back _fft_fail("bit reverse width must be a non-negative integer")
        end
        set fft_br_cap to _fft_max_length()
        set fft_br_max_bits to _fft_log2(fft_br_cap)
        if bits > fft_br_max_bits then
            give back _fft_fail("bit reverse width exceeds maximum supported bit width " + to_text(fft_br_max_bits))
        end
        if index >= fft_br_cap then
            give back _fft_fail("bit reverse index exceeds maximum supported length " + to_text(fft_br_cap))
        end
        set fft_br_limit to math.pow(2, bits)
        if index >= fft_br_limit then
            give back _fft_fail("bit reverse index " + to_text(index) + " must be less than 2^" + to_text(bits) + " for bit width " + to_text(bits))
        end
        set fft_br_source to index
        set fft_br_result to 0
        set fft_br_position to 0
        while fft_br_position < bits
            set fft_br_result to fft_br_result * 2 + fft_br_source % 2
            set fft_br_source to math.floor(fft_br_source / 2)
            set fft_br_position to fft_br_position + 1
        end
        give back fft_br_result
    end
    to _fft_check_validated_bins(values, label)
        // Shape validation for the internal fast paths, which remain directly
        // reachable through the module import. Only real/imag are probed, so a
        // wide record costs O(1) per sample and never materializes key lists or
        // scans every field repeatedly. The length cap is enforced here as well
        // so no direct helper can bypass it.
        if not is_text(label) then
            give back _fft_fail("validated bins label must be text")
        end
        if not is_list(values) then
            give back _fft_fail(label + " input must be a list")
        end
        if _fft_check_length(length(values), label + " input") is not yes then
            give back _fft_fail(label + " input length validation failed")
        end
        for each fft_cvb_item in values
            if not is_record(fft_cvb_item) then
                give back _fft_fail(label + " input must contain complex records with real and imag fields")
            end
            if not _fft_has(fft_cvb_item, "real") or not _fft_has(fft_cvb_item, "imag") then
                give back _fft_fail(label + " input must contain complex records with real and imag fields")
            end
            if not _fft_is_finite_number(fft_cvb_item.real) or not _fft_is_finite_number(fft_cvb_item.imag) then
                give back _fft_fail(label + " input must contain finite real and imag values")
            end
        end
        give back yes
    end
    to _fft_radix2_validated(values)
        // Fast internal radix-2 path for already-validated complex records.
        // The path is also directly reachable through the module import, so it
        // self-validates list shape, length cap, power-of-two length, and
        // element finiteness before doing any transform work.
        if not is_list(values) then
            give back _fft_fail("radix2 input must be a list")
        end
        set fft_r2v_n to length(values)
        if _fft_check_length(fft_r2v_n, "radix2 input") is not yes then
            give back _fft_fail("radix2 input length validation failed")
        end
        if not _fft_is_power_of_two(fft_r2v_n) then
            give back _fft_fail("radix2 length must be a power of two")
        end
        if _fft_check_validated_bins(values, "radix2") is not yes then
            give back _fft_fail("radix2 input element validation failed")
        end
        set fft_r2v_bits to _fft_log2(fft_r2v_n)
        // Bit-reversed input stored in parallel real/imag scalar lists. The
        // butterfly stages stay scalar/inline (twiddles precomputed once per
        // stage, each product computed once and reused for both outputs)
        // instead of allocating a record and calling validated helpers per
        // operation; finiteness is verified once on the finished bins. This
        // keeps 4096-point transforms well inside the timing budget while
        // preserving overflow rejection at the result boundary.
        set fft_r2v_work to []
        set fft_r2v_failed to no
        set fft_r2v_message to ""
        try
            try
                set fft_r2v_re to []
                set fft_r2v_im to []
                set fft_r2v_index to 0
                while fft_r2v_index < fft_r2v_n
                    // Inline the already-validated bit reversal to avoid per-element
                    // helper validation and trig/pow setup for every index.
                    set fft_r2v_source to 0
                    set fft_r2v_temp to fft_r2v_index
                    set fft_r2v_pos to 0
                    while fft_r2v_pos < fft_r2v_bits
                        set fft_r2v_source to fft_r2v_source * 2 + fft_r2v_temp % 2
                        set fft_r2v_temp to math.floor(fft_r2v_temp / 2)
                        set fft_r2v_pos to fft_r2v_pos + 1
                    end
                    set fft_r2v_sample to values[fft_r2v_source]
                    append("fft_r2v_re", fft_r2v_sample.real)
                    append("fft_r2v_im", fft_r2v_sample.imag)
                    set fft_r2v_index to fft_r2v_index + 1
                end
                set fft_r2v_size to 2
                while fft_r2v_size <= fft_r2v_n
                    set fft_r2v_half to math.floor(fft_r2v_size / 2)
                    set fft_r2v_angle_step to (0 - 2) * _fft_pi() / fft_r2v_size
                    set fft_r2v_tw_re to []
                    set fft_r2v_tw_im to []
                    set fft_r2v_k to 0
                    while fft_r2v_k < fft_r2v_half
                        set fft_r2v_angle to fft_r2v_angle_step * fft_r2v_k
                        append("fft_r2v_tw_re", math.cos(fft_r2v_angle))
                        append("fft_r2v_tw_im", math.sin(fft_r2v_angle))
                        set fft_r2v_k to fft_r2v_k + 1
                    end
                    set fft_r2v_next_re to []
                    set fft_r2v_next_im to []
                    set fft_r2v_start to 0
                    while fft_r2v_start < fft_r2v_n
                        set fft_r2v_lo to fft_r2v_start
                        set fft_r2v_hi to fft_r2v_start + fft_r2v_half
                        set fft_r2v_k to 0
                        while fft_r2v_k < fft_r2v_half
                            set fft_r2v_ar to fft_r2v_re[fft_r2v_lo]
                            set fft_r2v_ai to fft_r2v_im[fft_r2v_lo]
                            set fft_r2v_br to fft_r2v_re[fft_r2v_hi]
                            set fft_r2v_bi to fft_r2v_im[fft_r2v_hi]
                            set fft_r2v_wr to fft_r2v_tw_re[fft_r2v_k]
                            set fft_r2v_wi to fft_r2v_tw_im[fft_r2v_k]
                            set fft_r2v_tr to fft_r2v_wr * fft_r2v_br - fft_r2v_wi * fft_r2v_bi
                            set fft_r2v_ti to fft_r2v_wr * fft_r2v_bi + fft_r2v_wi * fft_r2v_br
                            append("fft_r2v_next_re", fft_r2v_ar + fft_r2v_tr)
                            append("fft_r2v_next_im", fft_r2v_ai + fft_r2v_ti)
                            set fft_r2v_lo to fft_r2v_lo + 1
                            set fft_r2v_hi to fft_r2v_hi + 1
                            set fft_r2v_k to fft_r2v_k + 1
                        end
                        set fft_r2v_lo to fft_r2v_start
                        set fft_r2v_hi to fft_r2v_start + fft_r2v_half
                        set fft_r2v_k to 0
                        while fft_r2v_k < fft_r2v_half
                            set fft_r2v_ar to fft_r2v_re[fft_r2v_lo]
                            set fft_r2v_ai to fft_r2v_im[fft_r2v_lo]
                            set fft_r2v_br to fft_r2v_re[fft_r2v_hi]
                            set fft_r2v_bi to fft_r2v_im[fft_r2v_hi]
                            set fft_r2v_wr to fft_r2v_tw_re[fft_r2v_k]
                            set fft_r2v_wi to fft_r2v_tw_im[fft_r2v_k]
                            set fft_r2v_tr to fft_r2v_wr * fft_r2v_br - fft_r2v_wi * fft_r2v_bi
                            set fft_r2v_ti to fft_r2v_wr * fft_r2v_bi + fft_r2v_wi * fft_r2v_br
                            append("fft_r2v_next_re", fft_r2v_ar - fft_r2v_tr)
                            append("fft_r2v_next_im", fft_r2v_ai - fft_r2v_ti)
                            set fft_r2v_lo to fft_r2v_lo + 1
                            set fft_r2v_hi to fft_r2v_hi + 1
                            set fft_r2v_k to fft_r2v_k + 1
                        end
                        set fft_r2v_start to fft_r2v_start + fft_r2v_size
                    end
                    set fft_r2v_re to fft_r2v_next_re
                    set fft_r2v_im to fft_r2v_next_im
                    set fft_r2v_size to fft_r2v_size * 2
                end
                set fft_r2v_work to []
                set fft_r2v_index to 0
                while fft_r2v_index < fft_r2v_n
                    append("fft_r2v_work", {real: fft_r2v_re[fft_r2v_index], imag: fft_r2v_im[fft_r2v_index]})
                    set fft_r2v_index to fft_r2v_index + 1
                end
            catch error of Runtime failure
                set fft_r2v_failed to yes
                set fft_r2v_message to failure.message
            end
        catch fft_r2v_host_problem
            set fft_r2v_failed to yes
            set fft_r2v_message to ""
        end
        if fft_r2v_failed is yes then
            if fft_r2v_message is not "" then
                give back _fft_fail_caught(fft_r2v_message, "radix2 transform produced a non-finite result or arithmetic overflow: unexpected host failure")
            end
            give back _fft_fail("radix2 transform produced a non-finite result or arithmetic overflow: unexpected host failure")
        end
        give back _fft_ensure_finite_bins(fft_r2v_work, "radix2 transform")
    end
    to _fft_radix2_checked(values)
        // Self-validating radix-2 path: callable directly through the module
        // import, so never trust length, power-of-two, or element invariants.
        if not is_list(values) then
            give back _fft_fail("radix2 input must be a list")
        end
        set fft_r2_n to length(values)
        if _fft_check_length(fft_r2_n, "radix2 input") is not yes then
            give back _fft_fail("radix2 input length validation failed")
        end
        if not _fft_is_power_of_two(fft_r2_n) then
            give back _fft_fail("radix2 length must be a power of two")
        end
        set fft_r2_values to _fft_complex_list(values)
        give back _fft_radix2_validated(fft_r2_values)
    end
    to _fft_radix2(values)
        if not is_list(values) then
            give back _fft_fail("radix2 input must be a list")
        end
        set fft_r2_n to length(values)
        if _fft_check_length(fft_r2_n, "radix2 input") is not yes then
            give back _fft_fail("radix2 input length validation failed")
        end
        if not _fft_is_power_of_two(fft_r2_n) then
            give back _fft_fail("radix2 length must be a power of two")
        end
        set fft_r2_values to _fft_complex_list(values)
        give back _fft_radix2_validated(fft_r2_values)
    end
    to _fft_direct_validated(values)
        // Fast internal direct DFT for already-validated complex records.
        // Directly reachable, so enforce list shape, non-empty length, the
        // length cap, the quadratic work budget, and element finiteness before
        // any twiddle table or O(n^2) work begins.
        if not is_list(values) then
            give back _fft_fail("direct input must be a list")
        end
        set fft_dv_n to length(values)
        if fft_dv_n < 1 then
            give back _fft_fail("direct input must not be empty")
        end
        if _fft_check_length(fft_dv_n, "direct input") is not yes then
            give back _fft_fail("direct input length validation failed")
        end
        if _fft_check_direct_work(fft_dv_n) is not yes then
            give back _fft_fail("direct input work budget validation failed")
        end
        if _fft_check_validated_bins(values, "direct") is not yes then
            give back _fft_fail("direct input element validation failed")
        end
        // Twiddles are precomputed once and the phase index is reduced modulo
        // n before indexing them, keeping both work and angle precision tight.
        set fft_dv_result to []
        set fft_dv_failed to no
        set fft_dv_message to ""
        try
            try
                set fft_dv_twiddle_real to []
                set fft_dv_twiddle_imag to []
            set fft_dv_t to 0
            while fft_dv_t < fft_dv_n
                set fft_dv_angle to (0 - 2) * _fft_pi() * fft_dv_t / fft_dv_n
                append("fft_dv_twiddle_real", math.cos(fft_dv_angle))
                append("fft_dv_twiddle_imag", math.sin(fft_dv_angle))
                set fft_dv_t to fft_dv_t + 1
            end
            set fft_dv_k to 0
            while fft_dv_k < fft_dv_n
                set fft_dv_sum_real to 0
                set fft_dv_sum_imag to 0
                set fft_dv_phase_index to 0
                set fft_dv_j to 0
                while fft_dv_j < fft_dv_n
                    set fft_dv_sample to values[fft_dv_j]
                    set fft_dv_wr to fft_dv_twiddle_real[fft_dv_phase_index]
                    set fft_dv_wi to fft_dv_twiddle_imag[fft_dv_phase_index]
                    set fft_dv_sum_real to fft_dv_sum_real + fft_dv_sample.real * fft_dv_wr - fft_dv_sample.imag * fft_dv_wi
                    set fft_dv_sum_imag to fft_dv_sum_imag + fft_dv_sample.real * fft_dv_wi + fft_dv_sample.imag * fft_dv_wr
                    set fft_dv_phase_index to fft_dv_phase_index + fft_dv_k
                    if fft_dv_phase_index >= fft_dv_n then
                        set fft_dv_phase_index to fft_dv_phase_index - fft_dv_n
                    end
                    set fft_dv_j to fft_dv_j + 1
                end
                append("fft_dv_result", _fft_make_bin(fft_dv_sum_real, fft_dv_sum_imag, "direct transform"))
                set fft_dv_k to fft_dv_k + 1
            end
            set fft_dv_result to _fft_ensure_finite_bins(fft_dv_result, "direct transform")
            catch error of Runtime failure
                set fft_dv_failed to yes
                set fft_dv_message to failure.message
            end
        catch fft_dv_host_problem
            set fft_dv_failed to yes
            set fft_dv_message to ""
        end
        if fft_dv_failed is yes then
            if fft_dv_message is not "" then
                give back _fft_fail_caught(fft_dv_message, "direct transform produced a non-finite result or arithmetic overflow: unexpected host failure")
            end
            give back _fft_fail("direct transform produced a non-finite result or arithmetic overflow: unexpected host failure")
        end
        give back fft_dv_result
    end
    to _fft_direct_checked(values)
        // Self-validating direct path: callable directly through the module
        // import, so enforce length, work budget, and complex element checks.
        if not is_list(values) then
            give back _fft_fail("direct input must be a list")
        end
        set fft_d_n to length(values)
        if fft_d_n < 1 then
            give back _fft_fail("direct input must not be empty")
        end
        if _fft_check_length(fft_d_n, "direct input") is not yes then
            give back _fft_fail("direct input length validation failed")
        end
        if _fft_check_direct_work(fft_d_n) is not yes then
            give back _fft_fail("direct input work budget validation failed")
        end
        set fft_d_values to _fft_complex_list(values)
        give back _fft_direct_validated(fft_d_values)
    end
    to _fft_direct(values)
        if not is_list(values) then
            give back _fft_fail("direct input must be a list")
        end
        set fft_d_n to length(values)
        if fft_d_n < 1 then
            give back _fft_fail("direct input must not be empty")
        end
        if _fft_check_length(fft_d_n, "direct input") is not yes then
            give back _fft_fail("direct input length validation failed")
        end
        if _fft_check_direct_work(fft_d_n) is not yes then
            give back _fft_fail("direct input work budget validation failed")
        end
        set fft_d_values to _fft_complex_list(values)
        give back _fft_direct_validated(fft_d_values)
    end
    to _fft_conjugated_validated(values)
        // Directly reachable helper: self-validate list shape, length cap, and
        // element records before conjugating so oversized or malformed inputs
        // cannot bypass public entry checks.
        if not is_list(values) then
            give back _fft_fail("conjugated input must be a list")
        end
        if _fft_check_length(length(values), "conjugated input") is not yes then
            give back _fft_fail("conjugated input length validation failed")
        end
        if _fft_check_validated_bins(values, "conjugated") is not yes then
            give back _fft_fail("conjugated input element validation failed")
        end
        set fft_cgv_out to []
        for each fft_cgv_item in values
            append("fft_cgv_out", _fft_conjugate_validated(fft_cgv_item))
        end
        give back fft_cgv_out
    end
    to _fft_conjugated_checked(values)
        // Self-validating conjugated path: callable directly via module import.
        if not is_list(values) then
            give back _fft_fail("conjugated input must be a list")
        end
        if _fft_check_length(length(values), "conjugated input") is not yes then
            give back _fft_fail("conjugated input length validation failed")
        end
        set fft_cg_values to _fft_complex_list(values)
        give back _fft_conjugated_validated(fft_cg_values)
    end
    to _fft_conjugated(values)
        if not is_list(values) then
            give back _fft_fail("conjugated input must be a list")
        end
        if _fft_check_length(length(values), "conjugated input") is not yes then
            give back _fft_fail("conjugated input length validation failed")
        end
        set fft_cg_values to _fft_complex_list(values)
        give back _fft_conjugated_validated(fft_cg_values)
    end
    to _fft_core(signal)
        // Self-validating transform core; shared by fft and magnitude_spectrum.
        if not is_list(signal) then
            give back _fft_fail("signal must be a list")
        end
        set fft_n to length(signal)
        if _fft_check_length(fft_n, "signal") is not yes then
            give back _fft_fail("signal length validation failed")
        end
        if fft_n is 0 then
            give back []
        end
        set fft_is_radix to _fft_is_power_of_two(fft_n)
        if not fft_is_radix then
            // Budget validation stays ahead of element validation and outside
            // the arithmetic try block so an over-budget input is rejected
            // before any sample work or relabeling as overflow.
            if _fft_check_direct_work(fft_n) is not yes then
                give back _fft_fail("direct transform work budget validation failed")
            end
        end
        set fft_values to _fft_complex_list(signal)
        set fft_result to []
        set fft_core_failed to no
        set fft_core_message to ""
        try
            try
                if fft_is_radix then
                    set fft_result to _fft_radix2_validated(fft_values)
                else
                    set fft_result to _fft_direct_validated(fft_values)
                end
            catch error of Runtime failure
                set fft_core_failed to yes
                set fft_core_message to failure.message
            end
        catch fft_core_host_problem
            set fft_core_failed to yes
            set fft_core_message to ""
        end
        if fft_core_failed is yes then
            if fft_core_message is not "" then
                give back _fft_fail_caught(fft_core_message, "transform failed with a non-finite result or arithmetic overflow: unexpected host failure")
            end
            give back _fft_fail("transform failed with a non-finite result or arithmetic overflow: unexpected host failure")
        end
        // Both validated transform paths already enforce finiteness and
        // canonical signed-zero normalization on every output bin, so avoid
        // re-validating and re-allocating the result a second time.
        give back fft_result
    end
    to fft(signal)
        give back _fft_core(signal)
    end
    to ifft(spectrum)
        // Validate once; pre-scale conjugated inputs by 1/N before
        // transforming so finite near-max spectra never overflow intermediate
        // sums, then normalize signed zero on every output bin.
        if not is_list(spectrum) then
            give back _fft_fail("signal must be a list")
        end
        set fft_if_n to length(spectrum)
        if _fft_check_length(fft_if_n, "signal") is not yes then
            give back _fft_fail("signal length validation failed")
        end
        if fft_if_n is 0 then
            give back []
        end
        set fft_if_is_radix to _fft_is_power_of_two(fft_if_n)
        if not fft_if_is_radix then
            if _fft_check_direct_work(fft_if_n) is not yes then
                give back _fft_fail("direct transform work budget validation failed")
            end
        end
        set fft_if_values to _fft_complex_list(spectrum)
        set fft_if_out to []
        set fft_if_failed to no
        set fft_if_message to ""
        try
            try
                set fft_if_transformed to []
            set fft_if_conjugated to _fft_conjugated_validated(fft_if_values)
            set fft_if_scale to 1 / fft_if_n
            // Normal path: transform unscaled and post-scale by 1/N so
            // tiny finite inputs do not lose precision to denormal
            // underflow during pre-scaling.
            set fft_if_overflowed to no
            try
                if fft_if_is_radix then
                    set fft_if_transformed to _fft_radix2_validated(fft_if_conjugated)
                else
                    set fft_if_transformed to _fft_direct_validated(fft_if_conjugated)
                end
            catch fft_if_first_problem
                set fft_if_overflowed to yes
            end
            if fft_if_overflowed is yes then
                // Overflow-safe fallback for near-max spectra: pre-scale
                // conjugated inputs by 1/N so finite near-max sums never
                // overflow, then only conjugate the already-scaled output.
                set fft_if_scaled to []
                for each fft_if_item in fft_if_conjugated
                    append("fft_if_scaled", _fft_scale_validated(fft_if_item, fft_if_scale))
                end
                if fft_if_is_radix then
                    set fft_if_transformed to _fft_radix2_validated(fft_if_scaled)
                else
                    set fft_if_transformed to _fft_direct_validated(fft_if_scaled)
                end
                for each fft_if_item in fft_if_transformed
                    append("fft_if_out", _fft_conjugate_validated(fft_if_item))
                end
            else
                for each fft_if_item in fft_if_transformed
                    append("fft_if_out", _fft_scale_validated(_fft_conjugate_validated(fft_if_item), fft_if_scale))
                end
            end
            catch error of Runtime failure
                set fft_if_failed to yes
                set fft_if_message to failure.message
            end
        catch fft_if_host_problem
            set fft_if_failed to yes
            set fft_if_message to ""
        end
        if fft_if_failed is yes then
            if fft_if_message is not "" then
                give back _fft_fail_caught(fft_if_message, "inverse transform failed with a non-finite result or arithmetic overflow: unexpected host failure")
            end
            give back _fft_fail("inverse transform failed with a non-finite result or arithmetic overflow: unexpected host failure")
        end
        give back _fft_ensure_finite_bins(fft_if_out, "inverse transform")
    end
    to fft_shift(spectrum)
            to clone_budgeted_impl(value, state)
            // Iterative deep copy of arbitrary values for fft_shift output.
            // Redblue module variables are shared, so an explicit work stack is
            // used instead of recursion. Numbers normalize signed zero. Opaque or
            // mutable container values are rejected instead of being aliased.
            // The node budget lives in the caller-owned state record: public
            // fft_shift shares one fresh budget across its slots, while direct
            // calls receive a fresh local budget and can never reset another
            // invocation's allowance.
            if not is_record(state) or not _fft_has(state, "remaining") then
                give back _fft_fail("clone budget helper requires a per-invocation budget state")
            end
            set fft_dc_remaining to state.remaining
            if not _fft_is_nonneg_integer(fft_dc_remaining) then
                give back _fft_fail("clone budget helper requires a non-negative integer node budget")
            end
            if fft_dc_remaining > _fft_max_clone_nodes() then
                give back _fft_fail("clone budget helper budget exceeds maximum supported node budget " + to_text(_fft_max_clone_nodes()))
            end
            set fft_dc_result to nothing
            set fft_dc_work to collections.deque([["visit", value, 0]])
            set fft_dc_results to collections.deque([])
            set fft_dc_max_depth to _fft_max_clone_depth()
            try
                if fft_dc_remaining < 1 then
                    give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                end
                set fft_dc_remaining to fft_dc_remaining - 1
                while length(fft_dc_work) > 0
                    set fft_dc_popped to collections.pop_right(fft_dc_work)
                    set fft_dc_work to fft_dc_popped.deque
                    set fft_dc_task to fft_dc_popped.value
                    set fft_dc_kind to fft_dc_task[0]
                    if fft_dc_kind is "visit" then
                        set fft_dc_item to fft_dc_task[1]
                        set fft_dc_depth to fft_dc_task[2]
                        if fft_dc_depth > fft_dc_max_depth then
                            give back _fft_fail("fft_shift deep copy exceeds maximum nesting depth " + to_text(fft_dc_max_depth) + " (possible cycle)")
                        end
                        if is_list(fft_dc_item) then
                            set fft_dc_count to length(fft_dc_item)
                            if fft_dc_remaining < fft_dc_count then
                                give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                            end
                            set fft_dc_remaining to fft_dc_remaining - fft_dc_count
                            set fft_dc_work to collections.push_right(fft_dc_work, ["build_list", fft_dc_count])
                            set fft_dc_index to fft_dc_count - 1
                            while fft_dc_index >= 0
                                set fft_dc_work to collections.push_right(fft_dc_work, ["visit", fft_dc_item[fft_dc_index], fft_dc_depth + 1])
                                set fft_dc_index to fft_dc_index - 1
                            end
                        else if is_record(fft_dc_item) then
                            // Refuse before materializing any key list unless the
                            // remaining composite budget can cover a worst-case
                            // supported record (record node plus all fields).
                            if fft_dc_remaining < _fft_max_record_fields() + 1 then
                                give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                            end
                            set fft_dc_names to nothing
                            try
                                set fft_dc_names to keys(fft_dc_item)
                            catch fft_dc_key_problem
                                give back _fft_fail("fft_shift could not inspect record keys safely")
                            end
                            set fft_dc_count to length(fft_dc_names)
                            if fft_dc_count > _fft_max_record_fields() then
                                give back _fft_fail("fft_shift record field count " + to_text(fft_dc_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
                            end
                            // Budget-check before per-key validation or enqueueing
                            // so no validation work runs until every field key is
                            // paid from the composite budget.
                            if fft_dc_remaining < fft_dc_count + 1 then
                                give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                            end
                            set fft_dc_remaining to fft_dc_remaining - fft_dc_count - 1
                            set fft_dc_key_index to 0
                            while fft_dc_key_index < fft_dc_count
                                if _fft_check_record_key(fft_dc_names[fft_dc_key_index]) is not yes then
                                    give back _fft_fail("fft_shift record key validation failed")
                                end
                                set fft_dc_key_index to fft_dc_key_index + 1
                            end
                            set fft_dc_work to collections.push_right(fft_dc_work, ["build_record", fft_dc_names])
                            set fft_dc_index to fft_dc_count - 1
                            while fft_dc_index >= 0
                                set fft_dc_work to collections.push_right(fft_dc_work, ["visit", collections.field(fft_dc_item, fft_dc_names[fft_dc_index]), fft_dc_depth + 1])
                                set fft_dc_index to fft_dc_index - 1
                            end
                        else if _fft_is_clone_leaf(fft_dc_item) then
                            set fft_dc_results to collections.push_right(fft_dc_results, _fft_normalize_scalar(fft_dc_item))
                        else if is_number(fft_dc_item) then
                            give back _fft_fail("fft_shift deep copy does not support non-finite numbers")
                        else
                            give back _fft_fail("fft_shift deep copy does not support mutable or opaque values")
                        end
                    else if fft_dc_kind is "build_list" then
                        set fft_dc_count to fft_dc_task[1]
                        set fft_dc_values to []
                        set fft_dc_index to 0
                        while fft_dc_index < fft_dc_count
                            set fft_dc_result_popped to collections.pop_right(fft_dc_results)
                            set fft_dc_results to fft_dc_result_popped.deque
                            append("fft_dc_values", fft_dc_result_popped.value)
                            set fft_dc_index to fft_dc_index + 1
                        end
                        set fft_dc_results to collections.push_right(fft_dc_results, reverse(fft_dc_values))
                    else if fft_dc_kind is "build_record" then
                        set fft_dc_names to fft_dc_task[1]
                        if length(fft_dc_names) is 0 then
                            // Empty records {} have no fields to reconstruct; a
                            // literal keeps the clone valid on hosts where
                            // namedtuple([], []) is rejected.
                            set fft_dc_results to collections.push_right(fft_dc_results, {})
                        else
                            set fft_dc_values to []
                            set fft_dc_index to 0
                            while fft_dc_index < length(fft_dc_names)
                                set fft_dc_result_popped to collections.pop_right(fft_dc_results)
                                set fft_dc_results to fft_dc_result_popped.deque
                                append("fft_dc_values", fft_dc_result_popped.value)
                                set fft_dc_index to fft_dc_index + 1
                            end
                            set fft_dc_ordered_values to reverse(fft_dc_values)
                            set fft_dc_built to nothing
                            try
                                set fft_dc_built to collections.namedtuple(fft_dc_names, fft_dc_ordered_values)
                            catch fft_dc_problem
                                give back _fft_fail("fft_shift could not reconstruct record safely: record reconstruction rejected by host")
                            end
                            set fft_dc_results to collections.push_right(fft_dc_results, fft_dc_built)
                        end
                    end
                end
                set fft_dc_final to collections.pop_right(fft_dc_results)
                set fft_dc_result to fft_dc_final.value
            finally
                // Budget state is caller-owned; no shared cleanup is required.
                set fft_dc_cleanup to yes
            end
            give back {value: fft_dc_result, remaining: fft_dc_remaining}
        end
        to clone_budgeted(value, state)
            // Caller-owned budget state only; this helper is nested and not
            // importable from the module surface.
            give back clone_budgeted_impl(value, state)
        end
        if not is_list(spectrum) then
            give back _fft_fail("spectrum must be a list")
        end
        set fft_s_n to length(spectrum)
        if _fft_check_length(fft_s_n, "spectrum") is not yes then
            give back _fft_fail("spectrum length validation failed")
        end
        if fft_s_n is 0 then
            give back []
        end
        set fft_s_budget_state to {remaining: _fft_max_clone_nodes()}
        set fft_s_shift to math.floor(fft_s_n / 2)
        set fft_s_out to []
        set fft_s_index to 0
        while fft_s_index < fft_s_n
            set fft_s_source to fft_s_index - fft_s_shift
            while fft_s_source < 0
                set fft_s_source to fft_s_source + fft_s_n
            end
            set fft_s_source to fft_s_source % fft_s_n
            set fft_s_cloned to clone_budgeted(spectrum[fft_s_source], fft_s_budget_state)
            set fft_s_budget_state to {remaining: fft_s_cloned.remaining}
            append("fft_s_out", fft_s_cloned.value)
            set fft_s_index to fft_s_index + 1
        end
        give back fft_s_out
    end
    to magnitude_spectrum(signal)
        set fft_ms_values to _fft_core(signal)
        set fft_ms_out to []
        for each fft_ms_item in fft_ms_values
            append("fft_ms_out", _fft_hypot(fft_ms_item.real, fft_ms_item.imag))
        end
        give back fft_ms_out
    end
    export fft, ifft, fft_shift, magnitude_spectrum
end
