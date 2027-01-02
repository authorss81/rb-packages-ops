module math_fft
    // Public entry points use a best-effort cooperative reentrancy guard to
    // catch accidental nested calls on a single-threaded Redblue host. It is
    // deliberately NOT a security boundary: module globals are shared and
    // unsynchronized, and helper functions are reachable to importers. The
    // guard rejects concurrent/reentrant calls and corrupted state on a
    // cooperative host, and must never be relied on for cross-thread isolation
    // or capability secrecy. Guard globals are created lazily by
    // _fft_guard_snapshot(); function assignments are module-global.
    //
    // Direct helper calls remain detached: they never claim or release the
    // guard, and a corrupted guard value fails closed instead of running.
    // Hoisted once instead of rebuilding a large reserved-name list for
    // every record key during deep cloning. Includes package keywords plus
    // host/Python/JavaScript/Java/C-family/Rust/Ruby keywords and hazardous
    // dynamic-record attribute/method names so accepted keys stay
    // reconstructible without shadowing host behavior. This deny list is a
    // defense-in-depth allow/deny filter for record reconstruction, not a
    // cross-host security guarantee: accepted keys are also restricted to
    // strict ASCII identifiers and reconstructed through the host namedtuple
    // constructor.
    set fft_reserved_record_keys to ["constructor", "prototype", "toString", "toLocaleString", "valueOf", "hasOwnProperty", "isPrototypeOf", "propertyIsEnumerable", "__defineGetter__", "__defineSetter__", "__lookupGetter__", "__lookupSetter__", "__proto__", "_fields", "_field_defaults", "_replace", "_asdict", "_make", "and", "as", "back", "break", "can", "catch", "constant", "each", "else", "end", "expect", "export", "extends", "fail", "finally", "for", "from", "give", "has", "if", "import", "in", "is", "might", "mod", "module", "no", "not", "nothing", "object", "or", "print", "repeat", "return", "say", "set", "skip", "test", "then", "this", "times", "to", "try", "unless", "until", "while", "yes", "true", "false", "null", "assert", "async", "await", "class", "continue", "def", "del", "elif", "except", "global", "lambda", "nonlocal", "pass", "raise", "with", "yield", "abstract", "boolean", "byte", "case", "char", "debugger", "default", "delete", "do", "double", "enum", "eval", "final", "float", "function", "goto", "implements", "instanceof", "int", "interface", "let", "long", "native", "new", "package", "private", "protected", "public", "short", "static", "super", "switch", "synchronized", "throw", "throws", "transient", "typeof", "var", "void", "volatile", "arguments", "undefined", "NaN", "Infinity", "nil", "self", "begin", "ensure", "next", "redo", "rescue", "retry", "undef", "when", "alias", "defined", "elsif", "const", "True", "False", "None", "type", "send", "initialize", "freeze", "getClass", "wait", "notify", "notifyAll", "clone", "finalize", "equals", "hashCode", "trusted", "display", "dup", "method", "method_missing", "public_send", "__send__", "instance_eval", "class_eval", "module_eval", "instance_variable_get", "instance_variable_set", "to_s", "inspect", "object_id", "__id__", "__send", "allocate", "extend", "include", "prepend", "taint", "untaint", "untrust", "fork", "exec", "system", "spawn", "exit", "abort", "at_exit", "binding", "caller", "local_variables", "global_variables", "constants", "methods", "private_methods", "protected_methods", "public_methods", "singleton_methods", "instance_variables", "class_variables", "const_get", "const_set", "remove_const", "autoload", "define_method", "method_added", "method_removed", "method_undefined", "singleton_class", "ancestors", "included_modules", "superclass", "tap", "itself", "initialize_copy", "initialize_dup", "initialize_clone", "respond_to", "respond_to_missing", "is_a", "kind_of", "instance_of", "equal", "eql", "hash", "yield_self", "proc", "loop", "open", "gets", "puts", "printf", "format", "sprintf", "require", "require_relative", "load", "strictfp", "auto", "register", "signed", "sizeof", "typedef", "union", "unsigned", "fn", "impl", "trait", "where", "unsafe", "extern", "crate", "dyn", "mut", "pub", "ref", "match", "move", "Self", "use", "func", "defer", "go", "map", "struct", "chan", "range", "select", "fallthrough", "count", "index", "get", "keys", "items", "values", "encode", "become", "box", "macro", "override", "priv", "unsized", "virtual", "gen", "alignas", "alignof", "and_eq", "asm", "bitand", "bitor", "bool", "compl", "concept", "consteval", "constexpr", "constinit", "const_cast", "co_await", "co_return", "co_yield", "decltype", "dynamic_cast", "explicit", "friend", "inline", "mutable", "namespace", "noexcept", "not_eq", "nullptr", "operator", "or_eq", "reinterpret_cast", "requires", "static_assert", "static_cast", "template", "thread_local", "typeid", "typename", "using", "wchar_t", "xor", "xor_eq", "restrict", "_Alignas", "_Alignof", "_Atomic", "_Bool", "_Complex", "_Generic", "_Imaginary", "_Noreturn", "_Static_assert", "_Thread_local", "local", "elseif"]
    // O(1) deny-list membership: a record lookup avoids scanning the whole
    // keyword list for every key of every deeply cloned record.
    set fft_reserved_record_key_lookup to collections.namedtuple(fft_reserved_record_keys, [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1])

    // Internal-only capability for guard claim mutation. Not exposed as a
    // function; external callers cannot read module locals.
    set _fft_claim_cap to uuid.generate()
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
        // the global node budget so a wide record cannot monopolize a call.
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
    to _fft_zero_pad_1024()
        // Return a fresh immutable-by-ownership zero template. Never expose a
        // shared cached list: a caller that aliases and mutates it must not be
        // able to perturb or crash later capability comparisons.
        set fft_zp_new to []
        while length(fft_zp_new) < 1024
            append("fft_zp_new", 0)
        end
        give back fft_zp_new
    end
    to _fft_secure_equal(first, second)
        // Bounded fixed-scan comparison for opaque tokens. Both inputs are
        // converted to bounded UTF-8 byte lists and the accumulation loop
        // always visits exactly 1024 positions with no early content exit.
        // Type/length/UTF-8 validation and bytes.from_text conversion are
        // variable-time prechecks (non-constant-time boundary); only the
        // final 1024-position accumulation is fixed-work. No shared mutable
        // padding state is read or exposed.
        set fft_se_a to []
        set fft_se_b to []
        set fft_se_ok to 1
        if is_text(first) then
            if length(first) <= 1024 then
                try
                    set fft_se_a to bytes.from_text(first)
                catch fft_se_problem
                    set fft_se_a to []
                    set fft_se_ok to 0
                end
            else
                set fft_se_ok to 0
            end
        else
            set fft_se_ok to 0
        end
        if is_text(second) then
            if length(second) <= 1024 then
                try
                    set fft_se_b to bytes.from_text(second)
                catch fft_se_problem
                    set fft_se_b to []
                    set fft_se_ok to 0
                end
            else
                set fft_se_ok to 0
            end
        else
            set fft_se_ok to 0
        end
        set fft_se_la to length(fft_se_a)
        set fft_se_lb to length(fft_se_b)
        if fft_se_la > 1024 then
            set fft_se_ok to 0
        end
        if fft_se_lb > 1024 then
            set fft_se_ok to 0
        end
        set fft_se_diff to fft_se_la - fft_se_lb
        set fft_se_acc to fft_se_diff * fft_se_diff
        set fft_se_invalid to 0
        if fft_se_ok is not 1 then
            set fft_se_invalid to 1
        end
        set fft_se_acc to fft_se_acc + fft_se_invalid
        set fft_se_index to 0
        while fft_se_index < 1024
            set fft_se_av to 0
            set fft_se_bv to 0
            if fft_se_index < fft_se_la then
                set fft_se_av to fft_se_a[fft_se_index]
            end
            if fft_se_index < fft_se_lb then
                set fft_se_bv to fft_se_b[fft_se_index]
            end
            set fft_se_delta to fft_se_av - fft_se_bv
            set fft_se_acc to fft_se_acc + fft_se_delta * fft_se_delta
            set fft_se_index to fft_se_index + 1
        end
        if fft_se_acc is 0 then
            give back yes
        end
        give back no
    end
    to _fft_is_strict_uuid_text(value)
        // Strict RFC-4122 textual UUID shape: 36 characters, dashes at
        // 8/13/18/23, and hexadecimal elsewhere. Both lowercase and uppercase
        // hex are accepted because host UUID generators differ in casing;
        // short, clock-derived, or non-UUID text is still rejected.
        if not is_text(value) then
            give back no
        end
        if length(value) is not 36 then
            give back no
        end
        set fft_isu_bytes to nothing
        try
            set fft_isu_bytes to bytes.from_text(value)
        catch fft_isu_problem
            give back no
        end
        if not is_list(fft_isu_bytes) then
            give back no
        end
        if length(fft_isu_bytes) is not 36 then
            give back no
        end
        set fft_isu_index to 0
        while fft_isu_index < 36
            set fft_isu_byte to fft_isu_bytes[fft_isu_index]
            set fft_isu_dash to no
            if fft_isu_index is 8 or fft_isu_index is 13 or fft_isu_index is 18 or fft_isu_index is 23 then
                set fft_isu_dash to yes
            end
            if fft_isu_dash is yes then
                if fft_isu_byte is not 45 then
                    give back no
                end
            else
                set fft_isu_hex to no
                if fft_isu_byte >= 48 and fft_isu_byte <= 57 then
                    set fft_isu_hex to yes
                else if fft_isu_byte >= 65 and fft_isu_byte <= 70 then
                    set fft_isu_hex to yes
                else if fft_isu_byte >= 97 and fft_isu_byte <= 102 then
                    set fft_isu_hex to yes
                end
                if fft_isu_hex is not yes then
                    give back no
                end
            end
            set fft_isu_index to fft_isu_index + 1
        end
        // RFC-4122 version 4 and variant 10xx are mandatory: all-zero,
        // version-1/v3/v5, clock-derived, or malformed hex strings are not
        // acceptable capability nonces even when their shape looks UUID-like.
        if fft_isu_bytes[14] is not 52 then
            give back no
        end
        set fft_isu_variant to fft_isu_bytes[19]
        set fft_isu_variant_ok to no
        if fft_isu_variant is 56 or fft_isu_variant is 57 or fft_isu_variant is 97 or fft_isu_variant is 98 then
            set fft_isu_variant_ok to yes
        else if fft_isu_variant is 65 or fft_isu_variant is 66 then
            set fft_isu_variant_ok to yes
        end
        if fft_isu_variant_ok is not yes then
            give back no
        end
        give back yes
    end
    to _fft_guard_new_nonce()
        // Capability nonce comes from a host UUID generator, never from clock
        // nanoseconds, so a failed/regressed clock cannot make it predictable.
        set fft_gnn_value to ""
        try
            set fft_gnn_value to uuid.generate()
        catch fft_gnn_problem
            set fft_gnn_value to ""
        end
        if not is_text(fft_gnn_value) then
            give back _fft_fail("single-flight guard nonce generation failed")
        end
        if not _fft_is_strict_uuid_text(fft_gnn_value) then
            give back _fft_fail("single-flight guard nonce generation failed: uniform UUID format required")
        end
        give back fft_gnn_value
    end
    to _fft_free_record_fields()
        // Small complex records with extra metadata (for example five-field
        // samples) are ordinary valid inputs. Only records wider than this
        // threshold are charged against the wide-record key budget, so a full
        // 4096-sample signal of small records never exhausts the cap merely
        // because it carries a few metadata fields.
        give back 16
    end
    to _fft_max_key_inspections()
        // Bound total wide-record key materialization per public invocation.
        // Narrow complex records (width <= _fft_free_record_fields) stay free:
        // their total cost is bounded by the 4096-sample length cap and only
        // real/imag are needed. Records above the threshold are charged their
        // full width, so repeating one aliased 1024-field record is rejected
        // after a bounded number of scans instead of O(signal_len * width).
        give back 16384
    end
    to _fft_key_budget_snapshot()
        // Returns the live per-invocation budget record ({remaining} only; the
        // owner capability is kept in a separate module global and is never
        // returned), or nothing when no invocation is active.
        try
            if is_record(fft_key_budget_state) and _fft_has(fft_key_budget_state, "remaining") then
                give back {remaining: fft_key_budget_state.remaining}
            end
            give back nothing
        catch fft_kbs_problem
            give back nothing
        end
    end
    to _fft_guard_owner_matches(candidate)
        // Capability check without disclosure: callers can prove they already
        // hold the live owner token, but this helper never returns it. A public
        // helper therefore cannot harvest a live claim and reap it later.
        // The nothing sentinel denotes an idle/no-owner state and matches only
        // while no live claim owns the guard.
        set fft_gom_live to no
        set fft_gom_owner to ""
        try
            if fft_busy is yes then
                set fft_gom_live to yes
                set fft_gom_owner to fft_busy_owner
            end
        catch fft_gom_problem
            set fft_gom_live to no
        end
        if candidate is nothing then
            if fft_gom_live is yes then
                give back no
            end
            give back yes
        end
        if fft_gom_live is yes then
            if _fft_secure_equal(fft_gom_owner, candidate) then
                give back yes
            end
        end
        give back no
    end
    to _fft_live_guard_owner()
        // Deprecated non-disclosing compatibility helper. It deliberately
        // returns no owner capability: exposing the live token would let any
        // public caller release or hijack an in-flight invocation.
        give back ""
    end
    to _fft_key_budget_scopes()
        // Non-disclosing compatibility view: never export live scope owner
        // capabilities, otherwise a caller could feed one to _fft_key_budget_end
        // and reset an in-flight budget. Internal code reads the bounded list
        // directly below.
        give back []
    end
    to _fft_key_budget_scope_add(owner)
        // Mutating scope helpers are not part of the public contract; scope
        // handles are created and retired only by begin_scoped/end_scoped.
        give back _fft_fail("record key inspection scope requires an internal invocation handle")
    end
    to _fft_key_budget_scope_remove(owner)
        give back _fft_fail("record key inspection scope requires an internal invocation handle")
    end
    to _fft_key_budget_scope_owns(owner)
        try
            if is_list(fft_key_budget_scope_owners) then
                if length(fft_key_budget_scope_owners) <= 64 then
                    for each fft_kbso_item in fft_key_budget_scope_owners
                        if _fft_secure_equal(fft_kbso_item, owner) then
                            give back yes
                        end
                    end
                end
            end
            give back no
        catch fft_kbso_problem
            give back no
        end
    end
    to _fft_key_budget_clear_stale()
        // No tokenless public reset. Reclaiming abandoned state happens inline
        // inside begin/begin_scoped after proving the owner is not live, so a
        // public helper can never erase an in-flight budget or its scope.
        give back _fft_fail("record key inspection budget cannot be cleared without an owning invocation handle")
    end
    to _fft_key_budget_begin(owner)
        // Fresh caller-owned budget for exactly one invocation. The owner
        // capability must match the live single-flight claim: arbitrary text
        // (or a self-generated UUID) can no longer install module-global state
        // and permanently deny every public entry point. A leftover budget from
        // an abandoned/forged invocation is reclaimed instead of being treated
        // as a permanent block.
        set fft_kbb_owner_key to owner
        if owner is nothing then
            set fft_kbb_owner_key to ""
        else
            if not is_text(owner) then
                give back _fft_fail("record key inspection budget requires an internal invocation token")
            end
            if length(owner) < 16 then
                give back _fft_fail("record key inspection budget requires an internal invocation token")
            end
            if _fft_guard_owner_matches(owner) is not yes then
                give back _fft_fail("record key inspection budget requires the live invocation token")
            end
        end
        set fft_kbb_existing to _fft_key_budget_snapshot()
        if is_record(fft_kbb_existing) then
            set fft_kbb_owner to ""
            try
                set fft_kbb_owner to fft_key_budget_owner
            catch fft_kbb_problem
                set fft_kbb_owner to ""
            end
            if _fft_secure_equal(fft_kbb_owner, fft_kbb_owner_key) then
                give back _fft_fail("record key inspection budget is already active; refusing to reset")
            end
            // Stale budget owned by nobody live: reclaim it inline so no
            // public tokenless helper is involved.
            set fft_key_budget_state to nothing
            set fft_key_budget_owner to ""
            set fft_key_budget_scope_owners to []
        end
        // A token whose budget already ended within the same live claim must
        // not be able to clear and reinstall a fresh allowance mid-invocation.
        set fft_kbb_spent to nothing
        try
            set fft_kbb_spent to fft_key_budget_spent_owner
        catch fft_kbb_spent_problem
            set fft_kbb_spent to nothing
        end
        if is_text(fft_kbb_spent) then
            if _fft_secure_equal(fft_kbb_spent, fft_kbb_owner_key) then
                give back _fft_fail("record key inspection budget already ended for this invocation; refusing to restart")
            end
        end
        set fft_key_budget_spent_owner to nothing
        set fft_key_budget_owner to fft_kbb_owner_key
        set fft_key_budget_state to {remaining: _fft_max_key_inspections()}
        give back yes
    end
    to _fft_key_budget_end(owner)
        // Only the owning capability can release the budget. A caller that
        // does not know the live random owner token cannot clear the cap.
        set fft_kbe_owner_key to owner
        if owner is nothing then
            set fft_kbe_owner_key to ""
        else
            if not is_text(owner) then
                give back _fft_fail("record key inspection budget release requires an internal invocation token")
            end
            if length(owner) < 16 then
                give back _fft_fail("record key inspection budget release requires an internal invocation token")
            end
        end
        set fft_kbe_existing to _fft_key_budget_snapshot()
        if not is_record(fft_kbe_existing) then
            give back yes
        end
        set fft_kbe_owner to ""
        try
            set fft_kbe_owner to fft_key_budget_owner
        catch fft_kbe_problem
            set fft_kbe_owner to ""
        end
        if not _fft_secure_equal(fft_kbe_owner, fft_kbe_owner_key) then
            give back _fft_fail("record key inspection budget release requires the owning invocation token")
        end
        set fft_key_budget_state to nothing
        set fft_key_budget_owner to ""
        if fft_kbe_owner_key is "" then
            set fft_key_budget_spent_owner to "tokenless-budget-ended"
        else
            set fft_key_budget_spent_owner to fft_kbe_owner_key
        end
        give back yes
    end
    to _fft_key_budget_begin_scoped()
        // Direct helper calls are themselves entry points: start a fresh
        // per-invocation budget only when no outer invocation already owns
        // one, so nested calls share the outer allowance instead of resetting
        // or double-charging it. The scoped owner is an unguessable nonce and
        // is registered as an internal scope, which is what lets nested scopes
        // be distinguished from a forged/abandoned activation.
        set fft_kbbs_existing to _fft_key_budget_snapshot()
        if is_record(fft_kbbs_existing) then
            set fft_kbbs_owner to ""
            try
                set fft_kbbs_owner to fft_key_budget_owner
            catch fft_kbbs_problem
                set fft_kbbs_owner to ""
            end
            if _fft_guard_owner_matches(fft_kbbs_owner) is yes then
                give back {owned: no}
            end
            // A scope-owned budget with no matching live guard is an abandoned
            // direct-helper scope: reclaim it instead of letting a caller that
            // opened a scope and never closed it exhaust or wedge later helper
            // calls. There is deliberately no public tokenless clear helper
            // that could reset an in-flight public invocation budget.
            set fft_key_budget_state to nothing
            set fft_key_budget_owner to ""
            set fft_key_budget_scope_owners to []
        end
        // If a live single-flight claim exists but its budget was cleared
        // early, direct helpers must fail closed instead of installing a fresh
        // allowance underneath the in-flight invocation.
        set fft_kbbs_busy to no
        try
            if fft_busy is yes then
                set fft_kbbs_busy to yes
            end
        catch fft_kbbs_busy_problem
            set fft_kbbs_busy to no
        end
        if fft_kbbs_busy is yes then
            give back _fft_fail("record key inspection budget is missing for a live invocation; refusing to install a replacement")
        end
        set fft_key_budget_spent_owner to nothing
        set fft_kbbs_nonce to _fft_guard_new_nonce()
        set fft_key_budget_owner to fft_kbbs_nonce
        set fft_key_budget_state to {remaining: _fft_max_key_inspections()}
        set fft_kbbs_next_scopes to []
        try
            if is_list(fft_key_budget_scope_owners) then
                if length(fft_key_budget_scope_owners) < 64 then
                    for each fft_kbbs_item in fft_key_budget_scope_owners
                        append("fft_kbbs_next_scopes", fft_kbbs_item)
                    end
                end
            end
        catch fft_kbbs_problem
            set fft_kbbs_next_scopes to []
        end
        append("fft_kbbs_next_scopes", fft_kbbs_nonce)
        set fft_key_budget_scope_owners to fft_kbbs_next_scopes
        give back {owned: yes, owner: fft_kbbs_nonce}
    end
    to _fft_key_budget_end_scoped(scope)
        if is_record(scope) then
            if _fft_has(scope, "owned") then
                if scope.owned is yes then
                    if _fft_has(scope, "owner") then
                        if is_text(scope.owner) then
                            if _fft_key_budget_scope_owns(scope.owner) is not yes then
                                give back _fft_fail("scoped record key inspection budget release requires an internal invocation token")
                            end
                            _fft_key_budget_end(scope.owner)
                            set fft_kbse_next_scopes to []
                            try
                                if is_list(fft_key_budget_scope_owners) then
                                    for each fft_kbse_item in fft_key_budget_scope_owners
                                        if not _fft_secure_equal(fft_kbse_item, scope.owner) then
                                            append("fft_kbse_next_scopes", fft_kbse_item)
                                        end
                                    end
                                end
                            catch fft_kbse_problem
                                set fft_kbse_next_scopes to []
                            end
                            set fft_key_budget_scope_owners to fft_kbse_next_scopes
                        else
                            give back _fft_fail("scoped record key inspection budget release requires an internal invocation token")
                        end
                    else
                        give back _fft_fail("scoped record key inspection budget release requires an internal invocation token")
                    end
                end
            end
        end
        give back yes
    end
    to _fft_key_budget_charge(count)
        if not _fft_is_nonneg_integer(count) then
            give back _fft_fail("record key inspection budget requires a non-negative integer charge")
        end
        set fft_kbc_state to _fft_key_budget_snapshot()
        if not is_record(fft_kbc_state) then
            // If a live invocation exists without a budget (for example after
            // a forbidden early end), fail closed instead of falling back to
            // an uncapped per-record allowance.
            set fft_kbc_busy to no
            try
                if fft_busy is yes then
                    set fft_kbc_busy to yes
                end
            catch fft_kbc_busy_problem
                set fft_kbc_busy to no
            end
            if fft_kbc_busy is yes then
                give back _fft_fail("record key inspection budget is not active during a live invocation; refusing to continue")
            end
            // Direct helper call with no active budget: one bounded record
            // inspection is allowed, never more than the global budget.
            if count > _fft_max_key_inspections() then
                give back _fft_fail("record key inspection budget exceeded; maximum " + to_text(_fft_max_key_inspections()) + " keys per invocation")
            end
            give back yes
        end
        set fft_kbc_remaining to fft_kbc_state.remaining
        if not _fft_is_nonneg_integer(fft_kbc_remaining) then
            give back _fft_fail("record key inspection budget state is corrupted; refusing to continue")
        end
        if count > fft_kbc_remaining then
            give back _fft_fail("record key inspection budget exceeded; maximum " + to_text(_fft_max_key_inspections()) + " keys per invocation (possible repeated wide-record aliasing)")
        end
        set fft_key_budget_state to {remaining: fft_kbc_remaining - count}
        give back yes
    end
    to _fft_key_budget_refund(count)
        // Refunds require a reservation handle issued by the owner. Without
        // one, a public caller could inflate or reset an in-flight budget.
        if not _fft_is_nonneg_integer(count) then
            give back _fft_fail("record key inspection budget refund requires a non-negative integer amount")
        end
        if count is 0 then
            give back yes
        end
        give back _fft_fail("record key inspection budget refund requires an internal reservation handle")
    end
    to _fft_key_budget_reserve_record_width()
        // Reserve the full accepted record width before host enumeration when
        // the live budget can cover it. A zero remaining allowance returns no
        // so callers use the bounded-width fallback that keeps narrow records
        // free after a wide-record sequence consumes the budget. Positive
        // partial allowances cannot safely reserve the full width and reject
        // before any host enumeration instead of downgrading to an unbounded
        // probe.
        set fft_kbrw_state to _fft_key_budget_snapshot()
        if not is_record(fft_kbrw_state) then
            if _fft_key_budget_charge(_fft_max_record_fields()) is not yes then
                give back _fft_fail("record key inspection budget validation failed")
            end
            give back yes
        end
        if not _fft_is_nonneg_integer(fft_kbrw_state.remaining) then
            give back _fft_fail("record key inspection budget state is corrupted; refusing to continue")
        end
        if fft_kbrw_state.remaining is 0 then
            give back no
        end
        if _fft_key_budget_charge(_fft_max_record_fields()) is not yes then
            give back _fft_fail("record key inspection budget validation failed")
        end
        give back yes
    end
    to _fft_key_budget_settle_reserved(charge)
        // Internal settlement for a pre-enumeration reservation of the full
        // accepted record width. Callers reserve _fft_max_record_fields()
        // before any host enumeration; after a safely bounded width is known,
        // unused reservation is released atomically here. This helper is not
        // a public refund: it only returns the difference between the fixed
        // reservation and a validated non-negative charge, so it can never
        // inflate remaining budget above the reserved allowance.
        set fft_kbsr_max to _fft_max_record_fields()
        if not _fft_is_nonneg_integer(charge) then
            give back _fft_fail("record key inspection budget validation failed")
        end
        if charge > fft_kbsr_max then
            give back _fft_fail("record key inspection budget validation failed")
        end
        set fft_kbsr_state to _fft_key_budget_snapshot()
        if not is_record(fft_kbsr_state) then
            give back yes
        end
        if not _fft_is_nonneg_integer(fft_kbsr_state.remaining) then
            give back _fft_fail("record key inspection budget state is corrupted; refusing to continue")
        end
        set fft_kbsr_release to fft_kbsr_max - charge
        set fft_kbsr_next to fft_kbsr_state.remaining + fft_kbsr_release
        if fft_kbsr_next > _fft_max_key_inspections() then
            give back _fft_fail("record key inspection budget state is corrupted; refusing to continue")
        end
        set fft_key_budget_state to {remaining: fft_kbsr_next}
        give back yes
    end
    to _fft_record_field_count_precheck(record, label)
        // Bounded pre-cap probe: count fields before asking for the key list
        // so an over-limit record is rejected without keys(record) ever being
        // invoked. The caller must reserve the full field budget before this
        // probe so insufficient budgets reject before any host enumeration.
        set fft_rfc_fields to nothing
        try
            set fft_rfc_fields to values(record)
        catch fft_rfc_problem
            give back _fft_fail(label + " record fields could not be inspected safely")
        end
        if not is_list(fft_rfc_fields) then
            give back _fft_fail(label + " record fields could not be inspected safely")
        end
        give back length(fft_rfc_fields)
    end
    to _fft_preflight_key_budget(label)
        // Preflight any active budget state before host enumeration so a
        // corrupted/exhausted budget fails closed without materializing keys
        // or field values.
        set fft_pkb_budget to _fft_key_budget_snapshot()
        if is_record(fft_pkb_budget) then
            if not _fft_is_nonneg_integer(fft_pkb_budget.remaining) then
                give back _fft_fail("record key inspection budget state is corrupted; refusing to continue")
            end
        else
            set fft_pkb_busy to no
            try
                if fft_busy is yes then
                    set fft_pkb_busy to yes
                end
            catch fft_pkb_busy_problem
                set fft_pkb_busy to no
            end
            if fft_pkb_busy is yes then
                give back _fft_fail("record key inspection budget is not active during a live invocation; refusing to continue")
            end
        end
        give back yes
    end
    to _fft_check_record_width(record, label)
        // Bounded record-width validation with the same billing contract as
        // key inspection, without materializing the key list. Callers that
        // only need the field count (complex conversion, bin validation and
        // shape predicates) never pay for a full keys(record) allocation.
        if not is_record(record) then
            give back _fft_fail(label + " record width check requires a record")
        end
        if _fft_preflight_key_budget(label) is not yes then
            give back _fft_fail(label + " record key inspection budget validation failed")
        end
        set fft_crw_reserved to _fft_key_budget_reserve_record_width()
        set fft_crw_count to _fft_record_field_count_precheck(record, label)
        if fft_crw_count > _fft_max_record_fields() then
            give back _fft_fail(label + " record field count " + to_text(fft_crw_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
        end
        set fft_crw_charge to 0
        if fft_crw_count > _fft_free_record_fields() then
            set fft_crw_charge to fft_crw_count
        end
        if fft_crw_reserved is not yes then
            if fft_crw_charge > 0 then
                if _fft_key_budget_charge(fft_crw_charge) is not yes then
                    give back _fft_fail("record key inspection budget validation failed")
                end
            end
        else
            if _fft_key_budget_settle_reserved(fft_crw_charge) is not yes then
                give back _fft_fail("record key inspection budget validation failed")
            end
        end
        give back fft_crw_count
    end
    to _fft_inspect_record_keys(record, label)
        // Single bounded key materialization for one record. Narrow complex
        // records (width <= 2) stay free so output bins can still be
        // normalized when the wide-record allowance reaches zero. Wider
        // records are charged their full width before callers continue.
        if not is_record(record) then
            give back _fft_fail(label + " key inspection requires a record")
        end
        set fft_irk_count to _fft_check_record_width(record, label)
        set fft_irk_names to nothing
        try
            set fft_irk_names to keys(record)
        catch fft_irk_problem
            give back _fft_fail(label + " record keys could not be inspected safely")
        end
        set fft_irk_key_count to length(fft_irk_names)
        if fft_irk_key_count > _fft_max_record_fields() then
            give back _fft_fail(label + " record field count " + to_text(fft_irk_key_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
        end
        if fft_irk_key_count is not fft_irk_count then
            give back _fft_fail(label + " record field count changed during inspection")
        end
        give back fft_irk_names
    end
    to _fft_try_inspect_record_keys(record, label)
        // Non-raising key inspection for shape predicates: every validation
        // failure (non-record, over-wide record) and any record-key budget
        // exhaustion collapses to `nothing` so documented `yes`/`no`
        // predicates never throw. Uses a bare catch so no host failure class
        // escapes with an unlabeled message.
        set fft_tirk_names to nothing
        try
            set fft_tirk_names to _fft_inspect_record_keys(record, label)
        catch fft_tirk_problem
            give back nothing
        end
        give back fft_tirk_names
    end
    to _fft_try_check_record_width(record, label)
        // Non-raising width predicate helper: every validation or budget
        // failure collapses to `nothing` so shape predicates never throw.
        set fft_tcw_count to nothing
        try
            set fft_tcw_count to _fft_check_record_width(record, label)
        catch fft_tcw_problem
            give back nothing
        end
        give back fft_tcw_count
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
        set fft_icr_count to _fft_try_check_record_width(value, "complex record")
        if not _fft_is_nonneg_integer(fft_icr_count) then
            give back no
        end
        if fft_icr_count > _fft_max_record_fields() then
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
            set fft_ca_count to _fft_check_record_width(value, label)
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
        set fft_cl_scope to _fft_key_budget_begin_scoped()
        set fft_cl_out to []
        try
            if not is_list(value) then
                give back _fft_fail("signal must be a list")
            end
            if _fft_check_length(length(value), "signal") is not yes then
                give back _fft_fail("signal length validation failed")
            end
            set fft_cl_index to 0
            for each fft_cl_item in value
                if _fft_is_finite_number(fft_cl_item) then
                    append("fft_cl_out", {real: fft_cl_item, imag: 0})
                else
                    append("fft_cl_out", _fft_complex_at(fft_cl_item, "signal[" + to_text(fft_cl_index) + "]"))
                end
                set fft_cl_index to fft_cl_index + 1
            end
        finally
            _fft_key_budget_end_scoped(fft_cl_scope)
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
    to _fft_add_validated(first, second)
        // Scratch-free fast path: the operands are already normalized
        // {real, imag} records, so the sum is computed directly without any
        // module-level temporary that another caller could observe or clobber.
        try
            try
                give back _fft_make_bin(first.real + second.real, first.imag + second.imag, "add result")
            catch error of Runtime failure
                give back _fft_fail("add result is non-finite: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("add result is non-finite: unexpected host arithmetic failure")
        end
    end
    to _fft_add(first, second)
        set fft_add_first to _fft_complex_at(first, "add first operand")
        set fft_add_second to _fft_complex_at(second, "add second operand")
        give back _fft_add_validated(fft_add_first, fft_add_second)
    end
    to _fft_sub_validated(first, second)
        try
            try
                give back _fft_make_bin(first.real - second.real, first.imag - second.imag, "subtract result")
            catch error of Runtime failure
                give back _fft_fail("subtract result is non-finite: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("subtract result is non-finite: unexpected host arithmetic failure")
        end
    end
    to _fft_sub(first, second)
        set fft_sub_first to _fft_complex_at(first, "subtract first operand")
        set fft_sub_second to _fft_complex_at(second, "subtract second operand")
        give back _fft_sub_validated(fft_sub_first, fft_sub_second)
    end
    to _fft_mul_validated(first, second)
        try
            try
                give back _fft_make_bin(first.real * second.real - first.imag * second.imag, first.real * second.imag + first.imag * second.real, "multiply result")
            catch error of Runtime failure
                give back _fft_fail("multiply result is non-finite: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("multiply result is non-finite: unexpected host arithmetic failure")
        end
    end
    to _fft_mul(first, second)
        set fft_mul_first to _fft_complex_at(first, "multiply first operand")
        set fft_mul_second to _fft_complex_at(second, "multiply second operand")
        give back _fft_mul_validated(fft_mul_first, fft_mul_second)
    end
    to _fft_scale_validated(value, factor)
        if not _fft_is_finite_number(factor) then
            give back _fft_fail("scale factor must be a finite number")
        end
        try
            try
                give back _fft_make_bin(value.real * factor, value.imag * factor, "scale result")
            catch error of Runtime failure
                give back _fft_fail("scale result is non-finite: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("scale result is non-finite: unexpected host arithmetic failure")
        end
    end
    to _fft_scale(value, factor)
        set fft_scale_value to _fft_complex_at(value, "scale operand")
        give back _fft_scale_validated(fft_scale_value, factor)
    end
    to _fft_normalize_scalar(value)
        // Check boolean identities before numeric coercion: on hosts where
        // booleans are numeric subtypes, `no is 0` can be true and must not
        // turn a boolean leaf into the number 0.
        if value is yes or value is no then
            give back value
        end
        // Redblue's "is" comparison is numeric value equality; fold -0.0 to
        // the canonical zero so output equality is deterministic.
        if is_number(value) then
            if not _fft_is_finite_number(value) then
                give back _fft_fail("scalar leaf must be a finite number")
            end
            if value is 0 then
                give back 0
            end
        end
        give back value
    end
    to _fft_normalize_bin(value)
        set fft_nb_value to _fft_complex_at(value, "bin value")
        give back {real: _fft_normalize_scalar(fft_nb_value.real), imag: _fft_normalize_scalar(fft_nb_value.imag)}
    end
    to _fft_conjugate_validated(value)
        // Directly reachable helper: validate shape, width/budget parity, and
        // finite components and label every host failure with the package prefix.
        try
            if not is_record(value) then
                give back _fft_fail("conjugate operand must be a finite complex record")
            end
            if not _fft_has(value, "real") or not _fft_has(value, "imag") then
                give back _fft_fail("conjugate operand must be a finite complex record")
            end
            set fft_cjv_count to _fft_check_record_width(value, "conjugate operand")
            if fft_cjv_count > _fft_max_record_fields() then
                give back _fft_fail("conjugate operand record field count " + to_text(fft_cjv_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
            end
            if not _fft_is_finite_number(value.real) or not _fft_is_finite_number(value.imag) then
                give back _fft_fail("conjugate operand must be a finite complex record")
            end
            try
                give back _fft_make_bin(_fft_normalize_scalar(value.real), _fft_normalize_scalar(0 - value.imag), "conjugate result")
            catch error of Runtime failure
                give back _fft_fail("conjugate result is non-finite: " + to_text(failure.message))
            end
        catch error of Runtime failure
            give back _fft_fail(failure.message)
        end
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
            append("fft_fb_out", _fft_normalize_bin(fft_fb_bin))
            set fft_fb_index to fft_fb_index + 1
        end
        give back fft_fb_out
    end
    to _fft_max_clone_depth()
        give back 64
    end
    to _fft_max_clone_nodes()
        give back 100000
    end
    to _fft_is_clone_leaf(value)
        // Check booleans before numeric coercion: on hosts where booleans are
        // numeric subtypes they are still scalar leaves, but the explicit
        // identity check keeps clone normalization from treating them as 0/1.
        if value is yes then
            give back yes
        end
        if value is no then
            give back yes
        end
        if is_number(value) then
            give back yes
        end
        if is_text(value) then
            give back yes
        end
        if value is nothing then
            give back yes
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
        if _fft_has(fft_reserved_record_key_lookup, key) then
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
        // Preflight the exact host reconstruction constraint for every key
        // (leading underscores and host keywords vary by implementation) so an
        // accepted key never fails later after budget work is consumed.
        try
            set fft_ck_probe to collections.namedtuple([key], [0])
        catch fft_ck_problem
            give back _fft_fail("fft_shift record key is rejected by host record reconstruction")
        end
        give back yes
    end
    to _fft_clone_budget_acquire()
        // Direct compatibility helper: returns a detached handle only and
        // never activates, resets, or leaks shared budget state. Public
        // fft_shift calls keep their budget in a per-invocation record.
        give back "fft-budget-detached:" + to_text(_fft_max_clone_nodes())
    end
    to _fft_clone_budget_release(token)
        // Non-failing no-op: there is no shared budget handle to clear.
        give back yes
    end
    to _fft_clone_budget_begin(token)
        if not is_text(token) then
            give back _fft_fail("clone budget helper requires an internal invocation token")
        end
        if token is not _fft_clone_budget_acquire() then
            give back _fft_fail("clone budget helper requires an internal invocation token")
        end
        // A detached handle is accepted as an inert compatibility call and
        // cannot alter any in-flight per-invocation budget.
        give back yes
    end
    to _fft_clone_budget_end(token)
        if not is_text(token) then
            give back _fft_fail("clone budget helper requires an internal invocation token")
        end
        if token is not _fft_clone_budget_acquire() then
            give back _fft_fail("clone budget helper requires an internal invocation token")
        end
        give back yes
    end
    to _fft_deep_clone_budgeted_impl(value, state)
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
                        // Refuse before materializing any key list when even the
                        // base record node cannot fit the remaining budget.
                        if fft_dc_remaining < 1 then
                            give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                        end
                        // Reserve the full accepted-key budget BEFORE any
                        // host enumeration when possible; otherwise probe the
                        // width first so narrow records stay free and wide
                        // records still reject before keys() materialization.
                        if _fft_preflight_key_budget("fft_shift") is not yes then
                            give back _fft_fail("fft_shift record key inspection budget validation failed")
                        end
                        set fft_dc_reserved to _fft_key_budget_reserve_record_width()
                        set fft_dc_count to _fft_record_field_count_precheck(fft_dc_item, "fft_shift")
                        // Budget-check before per-key validation or enqueueing
                        // so oversized records win over key errors and no
                        // validation work runs until the field count is paid.
                        if fft_dc_remaining < fft_dc_count then
                            give back _fft_fail("fft_shift deep copy exceeds maximum node budget " + to_text(_fft_max_clone_nodes()) + " (possible cycle or shared-alias blowup)")
                        end
                        if fft_dc_count > _fft_max_record_fields() then
                            give back _fft_fail("fft_shift record field count " + to_text(fft_dc_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
                        end
                        // Record-backed mutable collections (defaultdict and
                        // counter) are indistinguishable from plain records
                        // by is_record but carry hidden mutable state that a
                        // namedtuple reconstruction would silently drop.
                        // Refuse their exact two-field shapes before cloning.
                        if fft_dc_count is 2 then
                            if _fft_has(fft_dc_item, "entries") and _fft_has(fft_dc_item, "factory") then
                                give back _fft_fail("fft_shift record uses a reserved or dangerous mutable collection shape")
                            end
                            if _fft_has(fft_dc_item, "counts") and _fft_has(fft_dc_item, "missing") then
                                give back _fft_fail("fft_shift record uses a reserved or dangerous mutable collection shape")
                            end
                        end
                        // Charge wide-record key materialization against the
                        // per-invocation budget. The scan above is the only
                        // unbounded one and is capped by the field-count check;
                        // every repeat of an aliased wide record pays here, so
                        // total work stays bounded instead of growing with
                        // signal_len * record_width.
                        set fft_dc_chargeable to no
                        if fft_dc_count > _fft_free_record_fields() then
                            set fft_dc_chargeable to yes
                        end
                        // Arbitrary metadata records with neither real nor imag
                        // are still bounded, but allow a modest metadata width
                        // before charging so repeated plain metadata records do
                        // not exhaust the complex-sample key budget.
                        if fft_dc_chargeable is yes and fft_dc_count <= 64 then
                            if not _fft_has(fft_dc_item, "real") and not _fft_has(fft_dc_item, "imag") then
                                set fft_dc_chargeable to no
                            end
                        end
                        set fft_dc_charge to 0
                        if fft_dc_chargeable is yes then
                            set fft_dc_charge to fft_dc_count
                        end
                        if fft_dc_reserved is not yes then
                            if fft_dc_charge > 0 then
                                if _fft_key_budget_charge(fft_dc_charge) is not yes then
                                    give back _fft_fail("record key inspection budget validation failed")
                                end
                            end
                        end
                        set fft_dc_names to nothing
                        try
                            set fft_dc_names to keys(fft_dc_item)
                        catch fft_dc_key_problem
                            give back _fft_fail("fft_shift could not inspect record keys safely")
                        end
                        set fft_dc_key_count to length(fft_dc_names)
                        if fft_dc_key_count > _fft_max_record_fields() then
                            give back _fft_fail("fft_shift record field count " + to_text(fft_dc_key_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
                        end
                        if fft_dc_key_count is not fft_dc_count then
                            give back _fft_fail("fft_shift record field count changed during inspection")
                        end
                        if fft_dc_reserved is yes then
                            if _fft_key_budget_settle_reserved(fft_dc_charge) is not yes then
                                give back _fft_fail("record key inspection budget validation failed")
                            end
                        end
                        set fft_dc_remaining to fft_dc_remaining - fft_dc_count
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
    to _fft_deep_clone_budgeted(value, state)
        set fft_dc_scope to _fft_key_budget_begin_scoped()
        set fft_dc_scoped_result to nothing
        try
            set fft_dc_scoped_result to _fft_deep_clone_budgeted_impl(value, state)
        finally
            _fft_key_budget_end_scoped(fft_dc_scope)
        end
        give back fft_dc_scoped_result
    end
    to _fft_deep_clone(value)
        set fft_dc_fresh_state to {remaining: _fft_max_clone_nodes()}
        set fft_dc_fresh_clone to _fft_deep_clone_budgeted(value, fft_dc_fresh_state)
        give back fft_dc_fresh_clone.value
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
        // reachable through the module import. Every record pays the same
        // bounded key inspection, width cap, and per-invocation key budget as
        // _fft_complex_list; narrow canonical bins (real/imag) remain free so
        // transform internals never double-charge. The global length cap is
        // enforced here as well so no direct helper can bypass it.
        if not is_text(label) then
            give back _fft_fail("validated bins label must be text")
        end
        if not is_list(values) then
            give back _fft_fail(label + " input must be a list")
        end
        if _fft_check_length(length(values), label + " input") is not yes then
            give back _fft_fail(label + " input length validation failed")
        end
        set fft_cvb_scope to _fft_key_budget_begin_scoped()
        set fft_cvb_ok to no
        try
            for each fft_cvb_item in values
                if not is_record(fft_cvb_item) then
                    give back _fft_fail(label + " input must contain complex records with real and imag fields")
                end
                if not _fft_has(fft_cvb_item, "real") or not _fft_has(fft_cvb_item, "imag") then
                    give back _fft_fail(label + " input must contain complex records with real and imag fields")
                end
                set fft_cvb_count to _fft_check_record_width(fft_cvb_item, label + " input")
                if fft_cvb_count > _fft_max_record_fields() then
                    give back _fft_fail(label + " input record field count " + to_text(fft_cvb_count) + " exceeds maximum supported field count " + to_text(_fft_max_record_fields()))
                end
                if not _fft_is_finite_number(fft_cvb_item.real) or not _fft_is_finite_number(fft_cvb_item.imag) then
                    give back _fft_fail(label + " input must contain finite real and imag values")
                end
            end
            set fft_cvb_ok to yes
        finally
            _fft_key_budget_end_scoped(fft_cvb_scope)
        end
        if fft_cvb_ok is not yes then
            give back _fft_fail(label + " input element validation failed")
        end
        give back yes
    end
    to _fft_radix2_validated(values)
        // Fast internal radix-2 path for already-validated complex records.
        // The path is also directly reachable through the module import, so it
        // self-validates list shape, length cap, power-of-two length, and
        // element finiteness before doing any transform work. Intermediate
        // stages keep parallel real/imag scalar lists so hot butterfly loops
        // allocate far fewer records and finish within the timing bound.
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
        set fft_r2v_work_r to []
        set fft_r2v_work_i to []
        set fft_r2v_index to 0
        while fft_r2v_index < fft_r2v_n
            set fft_r2v_source to _fft_bit_reverse(fft_r2v_index, fft_r2v_bits)
            set fft_r2v_src_bin to values[fft_r2v_source]
            append("fft_r2v_work_r", fft_r2v_src_bin.real)
            append("fft_r2v_work_i", fft_r2v_src_bin.imag)
            set fft_r2v_index to fft_r2v_index + 1
        end
        set fft_r2v_size to 2
        try
            while fft_r2v_size <= fft_r2v_n
                set fft_r2v_half to math.floor(fft_r2v_size / 2)
                set fft_r2v_angle_step to (0 - 2) * _fft_pi() / fft_r2v_size
                set fft_r2v_tw_r to []
                set fft_r2v_tw_i to []
                set fft_r2v_k to 0
                while fft_r2v_k < fft_r2v_half
                    set fft_r2v_angle to fft_r2v_angle_step * fft_r2v_k
                    append("fft_r2v_tw_r", math.cos(fft_r2v_angle))
                    append("fft_r2v_tw_i", math.sin(fft_r2v_angle))
                    set fft_r2v_k to fft_r2v_k + 1
                end
                set fft_r2v_next_r to []
                set fft_r2v_next_i to []
                set fft_r2v_start to 0
                while fft_r2v_start < fft_r2v_n
                    set fft_r2v_prod_r to []
                    set fft_r2v_prod_i to []
                    set fft_r2v_k to 0
                    while fft_r2v_k < fft_r2v_half
                        set fft_r2v_twr to fft_r2v_tw_r[fft_r2v_k]
                        set fft_r2v_twi to fft_r2v_tw_i[fft_r2v_k]
                        set fft_r2v_wr to fft_r2v_work_r[fft_r2v_start + fft_r2v_k]
                        set fft_r2v_wi to fft_r2v_work_i[fft_r2v_start + fft_r2v_k]
                        set fft_r2v_br to fft_r2v_work_r[fft_r2v_start + fft_r2v_k + fft_r2v_half]
                        set fft_r2v_bi to fft_r2v_work_i[fft_r2v_start + fft_r2v_k + fft_r2v_half]
                        set fft_r2v_pr to fft_r2v_twr * fft_r2v_br - fft_r2v_twi * fft_r2v_bi
                        set fft_r2v_pi to fft_r2v_twr * fft_r2v_bi + fft_r2v_twi * fft_r2v_br
                        append("fft_r2v_prod_r", fft_r2v_pr)
                        append("fft_r2v_prod_i", fft_r2v_pi)
                        set fft_r2v_sr to fft_r2v_wr + fft_r2v_pr
                        set fft_r2v_si to fft_r2v_wi + fft_r2v_pi
                        append("fft_r2v_next_r", fft_r2v_sr)
                        append("fft_r2v_next_i", fft_r2v_si)
                        set fft_r2v_k to fft_r2v_k + 1
                    end
                    set fft_r2v_k to 0
                    while fft_r2v_k < fft_r2v_half
                        set fft_r2v_wr to fft_r2v_work_r[fft_r2v_start + fft_r2v_k]
                        set fft_r2v_wi to fft_r2v_work_i[fft_r2v_start + fft_r2v_k]
                        set fft_r2v_dr to fft_r2v_wr - fft_r2v_prod_r[fft_r2v_k]
                        set fft_r2v_di to fft_r2v_wi - fft_r2v_prod_i[fft_r2v_k]
                        append("fft_r2v_next_r", fft_r2v_dr)
                        append("fft_r2v_next_i", fft_r2v_di)
                        set fft_r2v_k to fft_r2v_k + 1
                    end
                    set fft_r2v_start to fft_r2v_start + fft_r2v_size
                end
                set fft_r2v_work_r to fft_r2v_next_r
                set fft_r2v_work_i to fft_r2v_next_i
                set fft_r2v_size to fft_r2v_size * 2
            end
        catch error of Runtime failure
            if starts_with(failure.message, "math_fft: ") then
                give back _fft_fail(failure.message)
            end
            give back _fft_fail("radix2 transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
        end
        set fft_r2v_out to []
        set fft_r2v_index to 0
        while fft_r2v_index < fft_r2v_n
            set fft_r2v_or to fft_r2v_work_r[fft_r2v_index]
            set fft_r2v_oi to fft_r2v_work_i[fft_r2v_index]
            if (fft_r2v_or - fft_r2v_or) is not 0 or (fft_r2v_oi - fft_r2v_oi) is not 0 then
                give back _fft_fail("radix2 transform failed with a non-finite result or arithmetic overflow")
            end
            if fft_r2v_or is 0 then
                set fft_r2v_or to 0
            end
            if fft_r2v_oi is 0 then
                set fft_r2v_oi to 0
            end
            append("fft_r2v_out", {real: fft_r2v_or, imag: fft_r2v_oi})
            set fft_r2v_index to fft_r2v_index + 1
        end
        give back fft_r2v_out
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
        // global length cap, the quadratic work budget, and element
        // finiteness before any twiddle table or O(n^2) work begins.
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
            give back _fft_fail("direct transform produced a non-finite result or arithmetic overflow: " + to_text(failure.message))
        end
        catch fft_host_problem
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
            set fft_cgv_real to fft_cgv_item.real
            set fft_cgv_imag to 0 - fft_cgv_item.imag
            if fft_cgv_real is 0 then
                set fft_cgv_real to 0
            end
            if fft_cgv_imag is 0 then
                set fft_cgv_imag to 0
            end
            append("fft_cgv_out", {real: fft_cgv_real, imag: fft_cgv_imag})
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
    to _fft_max_clock_seconds()
        // Absolute ceiling for a trustworthy host timestamp (year 2100 in
        // Unix seconds). This also rejects millisecond-style epoch timestamps
        // (~1.7e12) mislabeled as seconds instead of silently treating them as
        // a far-future trusted reading.
        give back 4102444800
    end
    to _fft_max_clock_advance_seconds()
        // Maximum forward jump accepted between consecutive readings. A host
        // timestamp a week ahead of the last observation is treated as poison
        // (or a broken clock) instead of permanently advancing the marker.
        give back 604800
    end
    to _fft_host_clock_skew_seconds()
        // Maximum tolerated skew between a caller-supplied clock reading and
        // the trusted host clock. Caller-supplied timestamps outside this
        // window are rejected before any guard or marker mutation.
        give back 1
    end
    to _fft_clock_seconds_from(clock)
        // Validate a host timestamp snapshot before using it for guard health.
        // Malformed or non-finite clock data fails explicitly instead of
        // collapsing to 0 (which would make leases and nonces predictable).
        if not is_record(clock) then
            give back _fft_fail("monotonic clock returned a malformed timestamp")
        end
        if not _fft_has(clock, "seconds") or not _fft_has(clock, "nanoseconds") then
            give back _fft_fail("monotonic clock timestamp is missing seconds or nanoseconds")
        end
        set fft_csf_seconds to collections.field(clock, "seconds")
        set fft_csf_nanos to collections.field(clock, "nanoseconds")
        if not _fft_is_finite_number(fft_csf_seconds) or not _fft_is_finite_number(fft_csf_nanos) then
            give back _fft_fail("monotonic clock timestamp is not finite")
        end
        if fft_csf_seconds < 0 or fft_csf_nanos < 0 or fft_csf_nanos >= 1000000000 then
            give back _fft_fail("monotonic clock timestamp is out of range")
        end
        if fft_csf_seconds > _fft_max_clock_seconds() then
            give back _fft_fail("monotonic clock timestamp is too large to be trusted")
        end
        if fft_csf_seconds - math.floor(fft_csf_seconds) > 0 or fft_csf_nanos - math.floor(fft_csf_nanos) > 0 then
            give back _fft_fail("monotonic clock timestamp requires integer seconds and nanoseconds")
        end
        set fft_csf_total to fft_csf_seconds + fft_csf_nanos / 1000000000
        if not _fft_is_finite_number(fft_csf_total) then
            give back _fft_fail("monotonic clock timestamp is not finite")
        end
        give back fft_csf_total
    end
    to _fft_host_clock_seconds_or_nothing()
        // Trusted host reading used only to decide whether a shared marker is
        // future-poisoned. Never raises: callers fall back to fail-closed.
        set fft_hc_clock to nothing
        try
            set fft_hc_clock to time.now()
        catch fft_hc_problem
            give back nothing
        end
        set fft_hc_value to nothing
        try
            set fft_hc_value to _fft_clock_seconds_from(fft_hc_clock)
        catch fft_hc_problem
            give back nothing
        end
        if not _fft_is_finite_number(fft_hc_value) then
            give back nothing
        end
        give back fft_hc_value
    end
    to _fft_monotonic_seconds_from(clock)
        // Monotonic clock wrapper: time.now can be reserved or fail; genuine
        // regressions are rejected explicitly so leases cannot be rewound.
        // The marker is self-healing: a marker left far in the future by an
        // earlier accepted advance cannot permanently poison real host reads,
        // and a rejected step-back re-anchors so the next sane reading works.
        set fft_msf_raw to _fft_clock_seconds_from(clock)
        if not _fft_is_finite_number(fft_msf_raw) then
            give back _fft_fail("monotonic clock value is not finite")
        end
        // Trusted host anchor: reject any caller-supplied reading that jumps
        // ahead of the host clock by more than the tolerated forward advance.
        // This prevents repeated forged clock calls from ratcheting the shared
        // marker into the future and poisoning the guard.
        set fft_msf_host_anchor to _fft_host_clock_seconds_or_nothing()
        if _fft_is_finite_number(fft_msf_host_anchor) then
            if fft_msf_raw > fft_msf_host_anchor + _fft_max_clock_advance_seconds() then
                give back _fft_fail("monotonic clock reading " + to_text(fft_msf_raw) + " is ahead of the trusted host clock " + to_text(fft_msf_host_anchor) + "; refusing to poison single-flight guard")
            end
        end
        set fft_msf_initialized to no
        try
            set fft_msf_marker to fft_clock_last_seconds
            set fft_msf_initialized to yes
        catch fft_msf_problem
            set fft_msf_initialized to no
        end
        if fft_msf_initialized is not yes then
            set fft_clock_last_seconds to fft_msf_raw
            give back fft_msf_raw
        end
        if not _fft_is_finite_number(fft_clock_last_seconds) then
            // Corrupt shared state is recoverable: re-anchor to this validated
            // reading instead of wedging every future call.
            set fft_clock_last_seconds to fft_msf_raw
            give back fft_msf_raw
        end
        if fft_msf_raw >= fft_clock_last_seconds + _fft_max_clock_advance_seconds() then
            give back _fft_fail("monotonic clock jumped forward from " + to_text(fft_clock_last_seconds) + " to " + to_text(fft_msf_raw) + "; refusing to evaluate single-flight guard")
        end
        if fft_msf_raw < fft_clock_last_seconds then
            set fft_msf_host to _fft_host_clock_seconds_or_nothing()
            if _fft_is_finite_number(fft_msf_host) then
                if fft_clock_last_seconds > fft_msf_host + _fft_max_clock_advance_seconds() then
                    // The marker itself was pushed into the future by earlier
                    // incremental advances; trust the validated host reading
                    // and self-heal instead of rejecting forever.
                    set fft_clock_last_seconds to fft_msf_raw
                    give back fft_msf_raw
                end
                if fft_msf_raw >= fft_msf_host - _fft_max_clock_advance_seconds() then
                    // A plausible step-back: reject this reading but re-anchor
                    // to it so the next sane reading recovers immediately.
                    set fft_clock_last_seconds to fft_msf_raw
                else
                    // Implausibly ancient value: keep recovery anchored to the
                    // trusted host clock so later real readings still work.
                    set fft_clock_last_seconds to fft_msf_host
                end
            end
            give back _fft_fail("monotonic clock regressed from " + to_text(fft_msf_marker) + " to " + to_text(fft_msf_raw) + "; refusing to evaluate single-flight guard")
        end
        if fft_msf_raw > fft_clock_last_seconds then
            set fft_clock_last_seconds to fft_msf_raw
        end
        give back fft_msf_raw
    end
    to _fft_now_seconds()
        set fft_now_clock to nothing
        try
            set fft_now_clock to time.now()
        catch fft_now_problem
            give back _fft_fail("monotonic clock unavailable: host clock failure")
        end
        give back _fft_monotonic_seconds_from(fft_now_clock)
    end
    to _fft_guard_lease_seconds()
        // Lease keeps a crashed/abandoned claim from wedging the module forever
        // while still rejecting genuine concurrent/reentrant invocations.
        give back 30
    end
    to _fft_guard_snapshot_at(now)
        // Single source of truth for the single-flight guard. Returns "busy"
        // when a live claim exists (never the live owner token), "" when free,
        // "expired" for a lapsed lease, or "corrupted" for any unexpected
        // value. The first call also creates the guard globals: module-level
        // bindings would shadow function writes and make the guard read-only.
        if not _fft_is_finite_number(now) then
            give back _fft_fail("single-flight guard timestamp must be a non-negative finite number")
        end
        if now < 0 then
            give back _fft_fail("single-flight guard timestamp must be a non-negative finite number")
        end
        set fft_gsa_initialized to no
        try
            set fft_gsa_marker to fft_busy_generation
            set fft_gsa_initialized to yes
        catch fft_gsa_problem
            set fft_gsa_initialized to no
        end
        if fft_gsa_initialized is not yes then
            set fft_busy to no
            set fft_busy_owner to ""
            set fft_busy_generation to 0
            set fft_busy_expires to 0
            set fft_busy_issued to 0
            give back ""
        end
        if not _fft_is_nonneg_integer(fft_busy_generation) then
            // Free-state corruption is safe to self-heal: no live owner can
            // exist when the busy flag is clear and the owner field is empty.
            if fft_busy is no then
                if is_text(fft_busy_owner) then
                    if length(fft_busy_owner) is 0 then
                        set fft_busy_generation to 0
                        set fft_busy_expires to 0
                        set fft_busy_issued to 0
                        give back ""
                    end
                end
            end
            give back "corrupted"
        end
        if fft_busy is yes then
            if not is_text(fft_busy_owner) then
                give back "corrupted"
            end
            if length(fft_busy_owner) is 0 then
                give back "corrupted"
            end
            if not _fft_is_finite_number(fft_busy_expires) then
                give back "corrupted"
            end
            if not _fft_is_finite_number(fft_busy_issued) then
                give back "corrupted"
            end
            // Reject/self-heal lease metadata inconsistent with the lease cap
            // (future-poisoned expiration) so a forged expiry cannot pin the
            // guard past the trusted clock horizon.
            if fft_busy_expires > fft_busy_issued + _fft_guard_lease_seconds() then
                set fft_gsa_exp_host to _fft_host_clock_seconds_or_nothing()
                if _fft_is_finite_number(fft_gsa_exp_host) then
                    if fft_busy_expires > fft_gsa_exp_host + _fft_max_clock_advance_seconds() then
                        set fft_busy to no
                        set fft_busy_owner to ""
                        set fft_busy_generation to 0
                        set fft_busy_expires to 0
                        set fft_busy_issued to 0
                        give back ""
                    end
                end
                give back "corrupted"
            end
            if now < fft_busy_issued then
                // A timestamp earlier than the claim itself is either clock
                // regression or a future-poisoned issued marker. Validate the
                // marker against the trusted host clock and self-heal when the
                // claim timestamp is impossibly far in the future so a single
                // poisoned write cannot permanently deny every public API.
                set fft_gsa_host to _fft_host_clock_seconds_or_nothing()
                if _fft_is_finite_number(fft_gsa_host) then
                    if fft_busy_issued > fft_gsa_host + _fft_max_clock_advance_seconds() then
                        set fft_busy to no
                        set fft_busy_owner to ""
                        set fft_busy_generation to 0
                        set fft_busy_expires to 0
                        set fft_busy_issued to 0
                        give back ""
                    end
                end
                if not _fft_is_finite_number(fft_busy_expires) then
                    give back "corrupted"
                end
                if fft_busy_expires > fft_busy_issued + _fft_guard_lease_seconds() then
                    // Expiry inconsistent with the issued marker: future
                    // corruption, self-heal instead of wedging forever.
                    set fft_busy to no
                    set fft_busy_owner to ""
                    set fft_busy_generation to 0
                    set fft_busy_expires to 0
                    set fft_busy_issued to 0
                    give back ""
                end
                // A timestamp earlier than the claim itself is a clock
                // regression; fail closed rather than trusting the lease.
                give back "corrupted"
            end
            if now > fft_busy_expires then
                give back "expired"
            end
            give back "busy"
        end
        if fft_busy is no then
            if is_text(fft_busy_owner) then
                if length(fft_busy_owner) is 0 then
                    // Idle guard: repair stale auxiliary fields instead of
                    // making a single bad write permanently disable entries.
                    if not _fft_is_finite_number(fft_busy_expires) then
                        set fft_busy_expires to 0
                    else if fft_busy_expires is not 0 then
                        set fft_busy_expires to 0
                    end
                    if not _fft_is_finite_number(fft_busy_issued) then
                        set fft_busy_issued to 0
                    else if fft_busy_issued is not 0 then
                        set fft_busy_issued to 0
                    end
                    give back ""
                end
            end
            give back "corrupted"
        end
        give back "corrupted"
    end
    to _fft_guard_snapshot()
        set fft_gs_now to _fft_now_seconds()
        give back _fft_guard_snapshot_at(fft_gs_now)
    end
    to _fft_guard_claim_confirm(token)
        // Verifies that this invocation still owns the live guard. Used both as
        // the read-back half of the optimistic claim and as an end-of-call
        // check so a clobbered invocation fails closed instead of returning
        // results computed from shared scratch state another caller mutated.
        if not is_text(token) then
            give back no
        end
        try
            if fft_busy is yes then
                if is_text(fft_busy_owner) then
                    if _fft_secure_equal(fft_busy_owner, token) then
                        give back yes
                    end
                end
            end
            give back no
        catch fft_gcc_problem
            give back no
        end
    end
    to _fft_busy_claim_at_internal(label, now, nonce, cap)
        // Internal-only: requires module capability token.
        if not _fft_secure_equal(cap, _fft_claim_cap) then
            give back _fft_fail("busy guard claim helper is internal-only; use public fft/ifft/fft_shift/magnitude_spectrum entry points")
        end
        if nonce is not nothing then
            give back _fft_fail("busy guard claim rejects caller-supplied nonce capabilities; an internal nonce is required")
        end
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        if length(label) > 128 then
            give back _fft_fail("busy guard label exceeds maximum supported length 128")
        end
        if not _fft_is_finite_number(now) then
            give back _fft_fail("busy guard claim requires a non-negative finite timestamp")
        end
        if now < 0 then
            give back _fft_fail("busy guard claim requires a non-negative finite timestamp")
        end
        // The claim function always generates its own fresh UUIDv4 nonce.
        // Caller-supplied nonce capabilities are rejected (only the internal
        // nothing sentinel is accepted), so weak, predictable, or attacker-
        // chosen capability values can never become live owner tokens.
        // Optimistic claim with bounded retry: snapshot, write our owner token,
        // then read it back. If another writer interleaved, the last write wins
        // and only that writer observes its own token, so the loser retries
        // (and then fails closed) instead of both callers entering the critical
        // section. This is the strongest CAS emulation available without a host
        // atomic primitive; end-of-call ownership verification below makes any
        // remaining interleaving fail closed rather than corrupt results.
        set fft_claim_attempts to 0
        while fft_claim_attempts < 4
            set fft_claim_holder to _fft_guard_snapshot_at(now)
            if fft_claim_holder is "corrupted" then
                give back _fft_fail("single-flight guard state is corrupted; refusing to start " + label)
            end
            if fft_claim_holder is "expired" then
                // A caller-supplied timestamp can say "expired" while the real
                // host clock has not reached the lease end. Reaping a live
                // claim that way is a concurrent hijack, so only the trusted
                // host clock may expire a live lease.
                if not _fft_is_finite_number(fft_busy_expires) then
                    give back _fft_fail("single-flight guard state is corrupted; refusing to start " + label)
                end
                set fft_claim_reap_now to _fft_host_clock_seconds_or_nothing()
                if not _fft_is_finite_number(fft_claim_reap_now) then
                    give back _fft_fail("single-flight guard lease expiry requires a trusted host clock; refusing to start " + label)
                end
                if fft_claim_reap_now <= fft_busy_expires then
                    give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; the live claim lease has not expired by the host clock")
                end
                // Inline the expired-state reset so no tokenless clear helper is
                // exposed on the module surface.
                set fft_busy to no
                set fft_busy_owner to ""
                set fft_busy_expires to 0
                set fft_busy_issued to 0
                set fft_claim_holder to ""
            end
            if fft_claim_holder is not "" then
                give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; calls must be serialized")
            end
            // Caller-supplied timestamps must agree with the trusted host
            // clock before an idle guard can be mutated. A far-future claim
            // could otherwise pin the guard for an unbounded duration.
            set fft_claim_host_now to _fft_host_clock_seconds_or_nothing()
            if not _fft_is_finite_number(fft_claim_host_now) then
                give back _fft_fail("single-flight guard claim requires a trusted host clock; refusing to start " + label)
            end
            if now > fft_claim_host_now + _fft_host_clock_skew_seconds() then
                give back _fft_fail("single-flight guard claim timestamp is ahead of the trusted host clock; refusing to start " + label)
            end
            if now < fft_claim_host_now - _fft_host_clock_skew_seconds() then
                give back _fft_fail("single-flight guard claim timestamp is behind the trusted host clock; refusing to start " + label)
            end
            if nonce is not nothing then
                give back _fft_fail("busy guard claim rejects caller-supplied nonce capabilities; an internal nonce is required")
            end
            set fft_claim_nonce_internal to _fft_guard_new_nonce()
            set fft_claim_generation to fft_busy_generation + 1
            set fft_claim_token to label + "#" + to_text(fft_claim_generation) + "#" + fft_claim_nonce_internal
            set fft_busy_generation to fft_claim_generation
            set fft_busy_owner to fft_claim_token
            set fft_busy to yes
            set fft_busy_issued to now
            set fft_busy_expires to now + _fft_guard_lease_seconds()
            if _fft_guard_claim_confirm(fft_claim_token) is yes then
                if fft_busy_generation is fft_claim_generation then
                    if _fft_guard_claim_confirm(fft_claim_token) is yes then
                        give back fft_busy_owner
                    end
                end
            end
            set fft_claim_attempts to fft_claim_attempts + 1
        end
        give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; calls must be serialized")
    end
    to _fft_busy_claim_from_clock_internal(label, clock, cap)
        // Internal clock claim path used only by public entry points.
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        // Validate the caller-supplied clock snapshot read-only first, then
        // require it to agree with the trusted host clock so a forged clock
        // cannot advance the shared marker or hijack an idle guard.
        set fft_cfc_pre to _fft_clock_seconds_from(clock)
        if not _fft_is_finite_number(fft_cfc_pre) then
            give back _fft_fail("monotonic clock value is not finite")
        end
        set fft_cfc_host to _fft_host_clock_seconds_or_nothing()
        if not _fft_is_finite_number(fft_cfc_host) then
            give back _fft_fail("monotonic clock unavailable: trusted host clock failure while claiming " + label)
        end
        if fft_cfc_pre > fft_cfc_host + _fft_host_clock_skew_seconds() then
            give back _fft_fail("monotonic clock reading is ahead of the trusted host clock; refusing to start " + label)
        end
        if fft_cfc_pre < fft_cfc_host - _fft_host_clock_skew_seconds() then
            give back _fft_fail("monotonic clock reading is behind the trusted host clock; refusing to start " + label)
        end
        set fft_cfc_now to _fft_monotonic_seconds_from(clock)
        give back _fft_busy_claim_at_internal(label, fft_cfc_now, nothing, cap)
    end
    to _fft_busy_claim_internal(label, cap)
        // Internal fail-closed claim used only by public entry points.
        if not _fft_secure_equal(cap, _fft_claim_cap) then
            give back _fft_fail("busy guard claim helper is internal-only; use public fft/ifft/fft_shift/magnitude_spectrum entry points")
        end
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        set fft_claim_clock to nothing
        try
            set fft_claim_clock to time.now()
        catch fft_claim_problem
            give back _fft_fail("monotonic clock unavailable: host clock failure")
        end
        give back _fft_busy_claim_from_clock_internal(label, fft_claim_clock, cap)
    end
    to _fft_busy_claim_at(label, now, nonce)
        // Sealed: direct/public callers must not be able to mutate the live
        // guard and deny service. Public transforms use internal claim paths.
        give back _fft_fail("busy guard claim helper is internal-only; use public fft/ifft/fft_shift/magnitude_spectrum entry points")
    end
    to _fft_busy_claim_from_clock(label, clock)
        // Sealed: direct/public callers must not be able to mutate the live
        // guard and deny service. Public transforms use internal claim paths.
        give back _fft_fail("busy guard claim helper is internal-only; use public fft/ifft/fft_shift/magnitude_spectrum entry points")
    end
    to _fft_busy_claim(label)
        // Sealed: direct/public callers must not be able to mutate the live
        // guard and deny service. Public transforms use internal claim paths.
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        give back _fft_fail("busy guard claim helper is internal-only; use public fft/ifft/fft_shift/magnitude_spectrum entry points")
    end
    to _fft_busy_unclaim(token)
        // Release only the exact owner capability. Matching the stored owner
        // token releases even if the lease expired or auxiliary guard fields
        // were damaged, giving a token-authenticated recovery path without a
        // tokenless clear. Lease expiry on release is always non-fatal.
        if token is nothing then
            set fft_unclaim_idle_busy to no
            try
                if fft_busy is yes then
                    set fft_unclaim_idle_busy to yes
                end
            catch fft_unclaim_idle_problem
                set fft_unclaim_idle_busy to no
            end
            if fft_unclaim_idle_busy is yes then
                give back _fft_fail("busy guard release requires the owning invocation token")
            end
            give back yes
        end
        if not is_text(token) then
            give back _fft_fail("busy guard release requires an internal invocation token")
        end
        set fft_unclaim_initialized to no
        try
            set fft_unclaim_marker to fft_busy_generation
            set fft_unclaim_initialized to yes
        catch fft_unclaim_problem
            set fft_unclaim_initialized to no
        end
        if fft_unclaim_initialized is not yes then
            set fft_busy to no
            set fft_busy_owner to ""
            set fft_busy_generation to 0
            set fft_busy_expires to 0
            set fft_busy_issued to 0
            give back _fft_fail("busy guard release requires a live invocation token")
        end
        if fft_busy is yes then
            if not is_text(fft_busy_owner) then
                give back _fft_fail("single-flight guard state is corrupted; refusing to release")
            end
            if length(fft_busy_owner) is 0 then
                give back _fft_fail("single-flight guard state is corrupted; refusing to release")
            end
            if _fft_secure_equal(fft_busy_owner, token) then
                set fft_busy to no
                set fft_busy_owner to ""
                set fft_busy_expires to 0
                set fft_busy_issued to 0
                if not _fft_is_nonneg_integer(fft_busy_generation) then
                    set fft_busy_generation to 0
                end
                give back yes
            end
            give back _fft_fail("busy guard release requires the owning invocation token")
        end
        if fft_busy is no then
            if not is_text(fft_busy_owner) then
                give back _fft_fail("single-flight guard state is corrupted; refusing to release")
            end
            if length(fft_busy_owner) is not 0 then
                give back _fft_fail("single-flight guard state is corrupted; refusing to release")
            end
            if not _fft_is_nonneg_integer(fft_busy_generation) then
                set fft_busy_generation to 0
            end
            if not _fft_is_finite_number(fft_busy_expires) then
                set fft_busy_expires to 0
            else if fft_busy_expires is not 0 then
                set fft_busy_expires to 0
            end
            if not _fft_is_finite_number(fft_busy_issued) then
                set fft_busy_issued to 0
            else if fft_busy_issued is not 0 then
                set fft_busy_issued to 0
            end
            give back _fft_fail("busy guard release requires a live invocation token")
        end
        give back _fft_fail("single-flight guard state is corrupted; refusing to release")
    end
    to _fft_busy_check_at(label, now)
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        if length(label) > 128 then
            give back _fft_fail("busy guard label exceeds maximum supported length 128")
        end
        set fft_check_holder to _fft_guard_snapshot_at(now)
        if fft_check_holder is "corrupted" then
            give back _fft_fail("single-flight guard state is corrupted; refusing to run " + label)
        end
        if fft_check_holder is "expired" then
            // Only the trusted host clock may reap a live lease; a public
            // helper passing a future timestamp must not clear an active claim.
            if not _fft_is_finite_number(fft_busy_expires) then
                give back _fft_fail("single-flight guard state is corrupted; refusing to run " + label)
            end
            set fft_check_reap_now to _fft_host_clock_seconds_or_nothing()
            if not _fft_is_finite_number(fft_check_reap_now) then
                give back _fft_fail("single-flight guard lease expiry requires a trusted host clock; refusing to run " + label)
            end
            if fft_check_reap_now <= fft_busy_expires then
                give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; the live claim lease has not expired by the host clock")
            end
            set fft_busy to no
            set fft_busy_owner to ""
            set fft_busy_expires to 0
            set fft_busy_issued to 0
            give back yes
        end
        if fft_check_holder is not "" then
            give back _fft_fail("concurrent or reentrant " + label + " invocation is not supported; calls must be serialized")
        end
        give back yes
    end
    to _fft_busy_check(label)
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        set fft_check_now to _fft_now_seconds()
        give back _fft_busy_check_at(label, fft_check_now)
    end
    to _fft_busy_acquire(label)
        // Direct compatibility helper: returns a detached descriptive handle
        // and never mutates the shared busy flag. Public wrappers claim the real
        // single-flight guard through _fft_busy_claim.
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        give back "fft-invoke-detached:" + label
    end
    to _fft_busy_release(token)
        // Non-failing no-op: detached handles never own shared busy state.
        give back yes
    end
    to _fft_busy_enter(label, token)
        if not is_text(label) then
            give back _fft_fail("busy guard label must be text")
        end
        if not is_text(token) then
            give back _fft_fail("busy guard helper requires an internal invocation token")
        end
        // Detached tokens from direct acquire calls are not live public
        // invocation capabilities and cannot toggle or wedge the guard.
        give back _fft_fail("busy guard helper requires an internal invocation token")
    end
    to _fft_busy_exit(token)
        if not is_text(token) then
            give back _fft_fail("busy guard helper requires an internal invocation token")
        end
        give back _fft_fail("busy guard helper requires an internal invocation token")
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
        try
            try
                if fft_is_radix then
                    set fft_result to _fft_radix2_validated(fft_values)
                else
                    set fft_result to _fft_direct_validated(fft_values)
                end
            catch error of Runtime failure
                give back _fft_fail("transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
            end
        catch fft_host_problem
            give back _fft_fail("transform failed with a non-finite result or arithmetic overflow: unexpected host failure")
        end
        give back fft_result
    end
    to fft(signal)
        set fft_claim_token to _fft_busy_claim_internal("transform", _fft_claim_cap)
        set fft_budget_active to no
        try
            _fft_key_budget_begin(fft_claim_token)
            set fft_budget_active to yes
        catch fft_budget_start_error
            _fft_busy_unclaim(fft_claim_token)
            give back _fft_fail("record key inspection budget is already active; refusing to continue")
        end
        set fft_guard_result to []
        set fft_guard_failed to no
        set fft_guard_error to ""
        try
            try
                try
                    set fft_guard_result to _fft_core(signal)
                catch error of Runtime failure
                    set fft_guard_failed to yes
                    set fft_guard_error to failure.message
                end
            catch fft_host_problem
                set fft_guard_failed to yes
                set fft_guard_error to "transform failed with an unexpected host failure"
            end
        catch fft_g_caught_error
            set fft_guard_failed to yes
            set fft_guard_error to "transform failed with an unexpected runtime error"
        finally
            if fft_budget_active is yes then
                try
                    _fft_key_budget_end(fft_claim_token)
                catch fft_budget_end_error
                    set fft_guard_failed to yes
                    set fft_guard_error to "single-flight guard ownership was lost during transform; concurrent invocation detected"
                end
            end
            if _fft_guard_claim_confirm(fft_claim_token) is yes then
                _fft_busy_unclaim(fft_claim_token)
            else
                // Never return results built from scratch state another caller
                // may have clobbered, and never clear a claim we no longer own.
                set fft_guard_failed to yes
                set fft_guard_error to "single-flight guard ownership was lost during transform; concurrent invocation detected"
            end
        end
        if fft_guard_failed is yes then
            give back _fft_fail(fft_guard_error)
        end
        give back fft_guard_result
    end
    to ifft(spectrum)
        // Validate once; pre-scale conjugated inputs by 1/N before
        // transforming so finite near-max spectra never overflow intermediate
        // sums, then normalize signed zero on every output bin.
        set fft_if_claim_token to _fft_busy_claim_internal("inverse transform", _fft_claim_cap)
        set fft_if_budget_active to no
        try
            _fft_key_budget_begin(fft_if_claim_token)
            set fft_if_budget_active to yes
        catch fft_budget_start_error
            _fft_busy_unclaim(fft_if_claim_token)
            give back _fft_fail("record key inspection budget is already active; refusing to continue")
        end
        set fft_if_guard_result to []
        set fft_if_guard_failed to no
        set fft_if_guard_error to ""
        try
            try
                try
                    if not is_list(spectrum) then
                        give back _fft_fail("signal must be a list")
                    end
                    set fft_if_n to length(spectrum)
                    if _fft_check_length(fft_if_n, "signal") is not yes then
                        give back _fft_fail("signal length validation failed")
                    end
                    if fft_if_n is 0 then
                        set fft_if_guard_result to []
                    else
                        set fft_if_is_radix to _fft_is_power_of_two(fft_if_n)
                        if not fft_if_is_radix then
                            if _fft_check_direct_work(fft_if_n) is not yes then
                                give back _fft_fail("direct transform work budget validation failed")
                            end
                        end
                        set fft_if_values to _fft_complex_list(spectrum)
                        set fft_if_out to []
                        try
                            try
                                set fft_if_transformed to []
                                set fft_if_conjugated to _fft_conjugated_validated(fft_if_values)
                                set fft_if_scale to 1 / fft_if_n
                                // Normal path: transform unscaled and post-scale by
                                // 1/N so tiny finite inputs do not lose precision to
                                // denormal underflow during pre-scaling.
                                set fft_if_overflowed to no
                                try
                                    if fft_if_is_radix then
                                        set fft_if_transformed to _fft_radix2_validated(fft_if_conjugated)
                                    else
                                        set fft_if_transformed to _fft_direct_validated(fft_if_conjugated)
                                    end
                                catch fft_if_host_problem
                                    set fft_if_overflowed to yes
                                end
                                if fft_if_overflowed is yes then
                                    // Overflow-safe fallback for near-max spectra:
                                    // pre-scale conjugated inputs by 1/N so finite
                                    // near-max sums never overflow, then only
                                    // conjugate the already-scaled output.
                                    set fft_if_scaled to []
                                    for each fft_if_item in fft_if_conjugated
                                        append("fft_if_scaled", {real: fft_if_item.real * fft_if_scale, imag: fft_if_item.imag * fft_if_scale})
                                    end
                                    if fft_if_is_radix then
                                        set fft_if_transformed to _fft_radix2_validated(fft_if_scaled)
                                    else
                                        set fft_if_transformed to _fft_direct_validated(fft_if_scaled)
                                    end
                                    for each fft_if_item in fft_if_transformed
                                        set fft_if_or to fft_if_item.real
                                        set fft_if_oi to 0 - fft_if_item.imag
                                        if fft_if_or is 0 then
                                            set fft_if_or to 0
                                        end
                                        if fft_if_oi is 0 then
                                            set fft_if_oi to 0
                                        end
                                        append("fft_if_out", {real: fft_if_or, imag: fft_if_oi})
                                    end
                                else
                                    for each fft_if_item in fft_if_transformed
                                        set fft_if_or to fft_if_item.real * fft_if_scale
                                        set fft_if_oi to (0 - fft_if_item.imag) * fft_if_scale
                                        if fft_if_or is 0 then
                                            set fft_if_or to 0
                                        end
                                        if fft_if_oi is 0 then
                                            set fft_if_oi to 0
                                        end
                                        append("fft_if_out", {real: fft_if_or, imag: fft_if_oi})
                                    end
                                end
                            catch error of Runtime failure
                                give back _fft_fail("inverse transform failed with a non-finite result or arithmetic overflow: " + to_text(failure.message))
                            end
                        catch fft_host_problem
                            give back _fft_fail("inverse transform failed with a non-finite result or arithmetic overflow: unexpected host failure")
                        end
                        set fft_if_guard_result to fft_if_out
                    end
                catch error of Runtime failure
                    set fft_if_guard_failed to yes
                    set fft_if_guard_error to failure.message
                end
            catch fft_host_problem
                set fft_if_guard_failed to yes
                set fft_if_guard_error to "inverse transform failed with an unexpected host failure"
            end
        catch fft_if_caught_error
            set fft_if_guard_failed to yes
            set fft_if_guard_error to "inverse transform failed with an unexpected runtime error"
        finally
            if fft_if_budget_active is yes then
                try
                    _fft_key_budget_end(fft_if_claim_token)
                catch fft_if_budget_end_error
                    set fft_if_guard_failed to yes
                    set fft_if_guard_error to "single-flight guard ownership was lost during inverse transform; concurrent invocation detected"
                end
            end
            if _fft_guard_claim_confirm(fft_if_claim_token) is yes then
                _fft_busy_unclaim(fft_if_claim_token)
            else
                set fft_if_guard_failed to yes
                set fft_if_guard_error to "single-flight guard ownership was lost during inverse transform; concurrent invocation detected"
            end
        end
        if fft_if_guard_failed is yes then
            give back _fft_fail(fft_if_guard_error)
        end
        give back fft_if_guard_result
    end
    to fft_shift(spectrum)
        set fft_s_claim_token to _fft_busy_claim_internal("fft_shift", _fft_claim_cap)
        set fft_s_budget_active to no
        try
            _fft_key_budget_begin(fft_s_claim_token)
            set fft_s_budget_active to yes
        catch fft_budget_start_error
            _fft_busy_unclaim(fft_s_claim_token)
            give back _fft_fail("record key inspection budget is already active; refusing to continue")
        end
        set fft_s_budget_state to {remaining: _fft_max_clone_nodes()}
        set fft_s_guard_result to []
        set fft_s_guard_failed to no
        set fft_s_guard_error to ""
        try
            try
                try
                    if not is_list(spectrum) then
                        give back _fft_fail("spectrum must be a list")
                    end
                    set fft_s_n to length(spectrum)
                    if _fft_check_length(fft_s_n, "spectrum") is not yes then
                        give back _fft_fail("spectrum length validation failed")
                    end
                    if fft_s_n is 0 then
                        set fft_s_guard_result to []
                    else
                        set fft_s_shift to math.floor(fft_s_n / 2)
                        set fft_s_out to []
                        set fft_s_index to 0
                        while fft_s_index < fft_s_n
                            set fft_s_source to fft_s_index - fft_s_shift
                            while fft_s_source < 0
                                set fft_s_source to fft_s_source + fft_s_n
                            end
                            set fft_s_source to fft_s_source % fft_s_n
                            set fft_s_cloned to _fft_deep_clone_budgeted_impl(spectrum[fft_s_source], fft_s_budget_state)
                            set fft_s_budget_state to {remaining: fft_s_cloned.remaining}
                            append("fft_s_out", fft_s_cloned.value)
                            set fft_s_index to fft_s_index + 1
                        end
                        set fft_s_guard_result to fft_s_out
                    end
                catch error of Runtime failure
                    set fft_s_guard_failed to yes
                    set fft_s_guard_error to failure.message
                end
            catch fft_host_problem
                set fft_s_guard_failed to yes
                set fft_s_guard_error to "fft_shift failed with an unexpected host failure"
            end
        catch fft_s_caught_error
            set fft_s_guard_failed to yes
            set fft_s_guard_error to "fft_shift failed with an unexpected runtime error"
        finally
            if fft_s_budget_active is yes then
                try
                    _fft_key_budget_end(fft_s_claim_token)
                catch fft_s_budget_end_error
                    set fft_s_guard_failed to yes
                    set fft_s_guard_error to "single-flight guard ownership was lost during fft_shift; concurrent invocation detected"
                end
            end
            if _fft_guard_claim_confirm(fft_s_claim_token) is yes then
                _fft_busy_unclaim(fft_s_claim_token)
            else
                set fft_s_guard_failed to yes
                set fft_s_guard_error to "single-flight guard ownership was lost during fft_shift; concurrent invocation detected"
            end
        end
        if fft_s_guard_failed is yes then
            give back _fft_fail(fft_s_guard_error)
        end
        give back fft_s_guard_result
    end
    to magnitude_spectrum(signal)
        set fft_ms_claim_token to _fft_busy_claim_internal("magnitude spectrum", _fft_claim_cap)
        set fft_ms_budget_active to no
        try
            _fft_key_budget_begin(fft_ms_claim_token)
            set fft_ms_budget_active to yes
        catch fft_budget_start_error
            _fft_busy_unclaim(fft_ms_claim_token)
            give back _fft_fail("record key inspection budget is already active; refusing to continue")
        end
        set fft_ms_guard_result to []
        set fft_ms_guard_failed to no
        set fft_ms_guard_error to ""
        try
            try
                try
                    set fft_ms_values to _fft_core(signal)
                    set fft_ms_out to []
                    for each fft_ms_item in fft_ms_values
                        append("fft_ms_out", _fft_hypot(fft_ms_item.real, fft_ms_item.imag))
                    end
                    set fft_ms_guard_result to fft_ms_out
                catch error of Runtime failure
                    set fft_ms_guard_failed to yes
                    set fft_ms_guard_error to failure.message
                end
            catch fft_host_problem
                set fft_ms_guard_failed to yes
                set fft_ms_guard_error to "magnitude spectrum failed with an unexpected host failure"
            end
        catch fft_ms_caught_error
            set fft_ms_guard_failed to yes
            set fft_ms_guard_error to "magnitude spectrum failed with an unexpected runtime error"
        finally
            if fft_ms_budget_active is yes then
                try
                    _fft_key_budget_end(fft_ms_claim_token)
                catch fft_ms_budget_end_error
                    set fft_ms_guard_failed to yes
                    set fft_ms_guard_error to "single-flight guard ownership was lost during magnitude spectrum; concurrent invocation detected"
                end
            end
            if _fft_guard_claim_confirm(fft_ms_claim_token) is yes then
                _fft_busy_unclaim(fft_ms_claim_token)
            else
                set fft_ms_guard_failed to yes
                set fft_ms_guard_error to "single-flight guard ownership was lost during magnitude spectrum; concurrent invocation detected"
            end
        end
        if fft_ms_guard_failed is yes then
            give back _fft_fail(fft_ms_guard_error)
        end
        give back fft_ms_guard_result
    end
    export fft, ifft, fft_shift, magnitude_spectrum
end
